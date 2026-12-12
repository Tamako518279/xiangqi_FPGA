`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/06 15:59:36
// Design Name: 
// Module Name: uart_top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module uart_tx_top(
    input  wire clk,
    input  wire rst,
    input  wire [3:0] key_direct,
    input  wire key_confirm,

    output wire uart_tx,
    output wire [7:0] red_seg,
    output wire [3:0] red_digit_en,
    output wire [7:0] black_seg,
    output wire [3:0] black_digit_en
    );

    wire stable_key;
    wire key_pulse;
    wire key;

    wire tx_start;
    wire tx_busy;
    wire tx_done;
    wire rst_active;

    wire [3:0] cursor_piece;
    wire result_valid;
    wire board_busy;
    wire clock_enable, side_to_move;
    wire timeout_valid, timeout_side;
    wire game_over, winner_side;
    wire [1:0] end_reason;
    wire [6:0] red_seconds, black_seconds;
    wire [1:0] result_code;
    wire [6:0] result_addr0;
    wire [6:0] result_addr1;

    reg [2:0] byte_index;
    reg [7:0] byte_data;
    reg [2:0] state;

    localparam IDLE  = 2'd0;
    localparam SEND  = 2'd1;
    localparam WAIT_DONE  = 2'd2;
    localparam WAIT_BOARD = 2'd3;
    localparam BOARD_ROWS = 8'hA;
    localparam BOARD_COLS = 8'h9;
    localparam type_confirm = 2'd2;
    localparam type_direct = 2'd1;
    localparam type_reset = 2'd3;
    localparam [2:0] type_clock = 3'd4;
    localparam [2:0] type_game_end = 3'd5;

    assign rst_active = ~rst;
    assign tx_start = !tx_busy && (state == SEND);
    assign key = key_confirm || key_direct[0] || key_direct[1]
                 || key_direct[2] || key_direct[3];
    reg [7:0] mem [0:7];
    reg [3:0] cursor_y;//对应row
    reg [3:0] cursor_x;//对应col
    reg [2:0] key_choosed;
    reg [1:0] requested_type;  // 待处理的按键或复位
    reg [2:0] type;            // 当前正在发送的帧类型

    // 锁存双方秒数和行棋方，保证整帧和校验和取自同一个时刻。
    wire [15:0] clock_now = {side_to_move, red_seconds, 1'b0, black_seconds};
    reg [15:0] clock_payload;
    reg clock_sent;
    wire clock_changed = !clock_sent || (clock_now != clock_payload);

initial begin
    cursor_y <= BOARD_ROWS - 4'd1;
    cursor_x <= 0;
end



always @(*) begin
    mem[0] = 8'hAA;
    mem[1] = 8'h55;
    mem[2] = {5'b0000,type};
    mem[3] = 8'h00;
    mem[4] = 8'h02;
    case (type)
        type_confirm: begin
            mem[5] = {result_code[1], result_addr0};
            mem[6] = {result_code[0], result_addr1};
        end
        type_clock: begin
            mem[5] = clock_payload[15:8];
            mem[6] = clock_payload[7:0];
        end
        type_game_end: begin
            mem[5] = {7'b0, winner_side};
            mem[6] = {6'b0, end_reason};
        end
        default: begin
            mem[5] = {4'b0, cursor_y};
            mem[6] = {4'b0, cursor_x};
        end
    endcase
    mem[7] = mem[2]+mem[3]+mem[4]+mem[5]+mem[6];
    byte_data = mem[byte_index];
end

    reg type_set = 1'b0;
    reg game_over_sent;
    wire reset_pending = type_set && (requested_type == type_reset);
    wire end_pending = game_over && !game_over_sent;

    // 复位帧先发。终局时先补发最终秒数，随后发胜负帧。
    wire send_clock = (state == IDLE) && !reset_pending && clock_changed &&
                      (!type_set || !clock_sent || end_pending);
    wire send_game_end = (state == IDLE) && !reset_pending && end_pending && !clock_changed;
    wire take_type = (state == IDLE) && type_set && !send_clock && !send_game_end;
    wire confirm_pulse = take_type && (requested_type == type_confirm);

    // 串口忙时保留一个按键，正在发送的帧继续使用原来的类型。
    always @(posedge clk or posedge rst_active) begin
        if (rst_active) begin
            requested_type <= type_reset;
            key_choosed <= 3'd0;
            type_set <= 1'b1;
        end else begin
            if (take_type)
                type_set <= 1'b0;
            if (key_pulse && (!type_set || take_type)) begin
                if (key_confirm) begin
                    requested_type <= type_confirm;
                    type_set <= 1'b1;
                end else if (|key_direct) begin
                    requested_type <= type_direct;
                    type_set <= 1'b1;
                    case (key_direct)
                        4'b0001: key_choosed <= 3'd1;
                        4'b0010: key_choosed <= 3'd2;
                        4'b0100: key_choosed <= 3'd3;
                        4'b1000: key_choosed <= 3'd4;
                        default: key_choosed <= 3'd0;
                    endcase
                end
            end
        end
    end

always @(posedge clk or posedge rst_active) begin
        if(rst_active) begin
            byte_index <= 0;
            state <= IDLE;
            type <= type_reset;
            clock_payload <= 16'd0;
            clock_sent <= 1'b0;
            game_over_sent <= 1'b0;
            cursor_y <= BOARD_ROWS - 4'd1;
            cursor_x <= 0;
        end

        else begin
            case(state)
              
              IDLE:begin
               
              if (send_clock) begin
                  clock_payload <= clock_now;
                  clock_sent <= 1'b1;
                  type <= type_clock;
                  byte_index <= 3'd0;
                  state <= SEND;
              end else if (send_game_end) begin
                  game_over_sent <= 1'b1;
                  type <= type_game_end;
                  byte_index <= 3'd0;
                  state <= SEND;
              end else if (take_type) begin
                   type <= {1'b0, requested_type};
                   byte_index <= 3'd0;
                    case(requested_type)
                        type_reset: begin
                          state <= SEND;
                        end

                        type_confirm: begin
                        state <= WAIT_BOARD;
                        end
                         
                         type_direct: begin
                            case(key_choosed)
                              3'b001:begin
                                if(cursor_x < BOARD_COLS - 1) begin
                                   cursor_x <= cursor_x + 1;
                                   state <= SEND;
                                end
                              end

                              3'b010:begin
                                if(cursor_x > 0) begin
                                   cursor_x <= cursor_x - 1;
                                   state <= SEND;
                                end
                              end

                              3'b011:begin
                                if(cursor_y < BOARD_ROWS - 1) begin
                                   cursor_y <= cursor_y + 1;
                                   state <= SEND;
                                end
                              end

                              3'b100:begin
                                 if(cursor_y > 0) begin
                                   cursor_y <= cursor_y - 1;
                                   state <= SEND;
                                 end
                              end
                            
 

                            endcase

                         end
        endcase
    end

              end

              WAIT_BOARD: begin
                 if (result_valid) begin
                    byte_index <= 3'd0;
                    state <= SEND;
                end else if (!board_busy) begin
                    state <= IDLE;
                end
            end
              
              SEND:begin

                 if(!tx_busy) begin
                     state <= WAIT_DONE;
                 end
              end
 
            WAIT_DONE: begin   //相当于一个缓冲区域
                 if(tx_done) begin
                    if(byte_index == 7) begin
                        state <= IDLE;
                    end
                    else begin
                    byte_index <= byte_index + 1;
                    state <= SEND;
                 end
              end
            end 
            
               default begin
                  state <= IDLE;
               end
           


            endcase
       end
    end
    

    
        


    Debounce debounce_inst(
        .clk(clk),
        .rst(rst_active),
        .key(key),
        .stable_key(stable_key)
    );

    Edge_test edge_test_inst(
        .clk(clk),
        .rst(rst_active),
        .stable_key(stable_key),
        .pulse(key_pulse)
    );

    uart_tx uart_tx_inst(
        .clk(clk),
        .rst(rst_active),
        .tx_start(tx_start),
        .tx_data(byte_data),
        .tx_busy(tx_busy),
        .tx_done(tx_done),
        .uart_tx(uart_tx)
    );

        Chess_Board Chess_board_inst (
        .clk(clk),
        .rst(rst_active),
        .cursor_y(cursor_y),
        .cursor_x(cursor_x),
        .confirm_pulse(confirm_pulse),
        .cursor_piece(cursor_piece),
        .board_busy(board_busy),
        .result_valid(result_valid),
        .result_code(result_code),
        .result_addr0(result_addr0),
        .result_addr1(result_addr1),
        .clock_enable(clock_enable),
        .side_to_move(side_to_move),
        .timeout_valid(timeout_valid),
        .timeout_side(timeout_side),
        .game_over(game_over),
        .winner_side(winner_side),
        .end_reason(end_reason)
    );

    Chess_clock chess_clock_inst (
    .clk(clk),
    .rst(rst_active),
    .clock_enable(clock_enable),
    .side_to_move(side_to_move),
    .red_seconds(red_seconds),
    .black_seconds(black_seconds),
    .timeout_valid(timeout_valid),
    .timeout_side(timeout_side)
);

    // 棋钟输出 0~127 秒，最大为 02:07。分秒转换在展开常量表时完成。
    wire [15:0] mmss_digits [0:127];
    genvar table_second;
    generate
        for (table_second = 0; table_second < 128; table_second = table_second + 1) begin : mmss_entry
            localparam [3:0] MINUTES = table_second / 60;
            localparam [3:0] SECONDS_TENS = (table_second % 60) / 10;
            localparam [3:0] SECONDS_ONES = table_second % 10;
            assign mmss_digits[table_second] = {4'd0, MINUTES, SECONDS_TENS, SECONDS_ONES};
        end
    endgenerate

    reg [15:0] red_mmss, black_mmss;
    wire [3:0] red_hex, black_hex;
    always @(posedge clk) begin
        red_mmss   <= mmss_digits[red_seconds];
        black_mmss <= mmss_digits[black_seconds];
    end

    // 每组的 digit_en[0] 对应该组最左边的分钟十位。
    sevenseg_scan red_scan (
        .clk(clk), .display_data(red_mmss),
        .digit_en(red_digit_en), .current_hex(red_hex)
    );
    hex7seg red_decoder (
        .hex(red_hex), .seg(red_seg)
    );

    sevenseg_scan black_scan (
        .clk(clk), .display_data(black_mmss),
        .digit_en(black_digit_en), .current_hex(black_hex)
    );
    hex7seg black_decoder (
        .hex(black_hex), .seg(black_seg)
    );

endmodule
