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

    output wire uart_tx
    );

    wire stable_key;
    wire key_pulse;
    wire key;

    wire tx_start;
    wire tx_busy;
    wire tx_done;
    wire rst_active;

    reg [2:0] byte_index;
    reg [7:0] byte_data;
    reg [2:0] state;

    localparam IDLE  = 2'd0;
    localparam SEND  = 2'd1;
    localparam WAIT_DONE  = 2'd2;
    localparam BOARD_ROWS = 8'hA;
    localparam BOARD_COLS = 8'h9;
    localparam type_confirm = 2'd2;
    localparam type_direct = 2'd1;
    localparam type_reset = 2'd3;

    assign rst_active = ~rst;
    assign tx_start = !tx_busy && (state == SEND);
    assign key = key_confirm || key_direct[0] || key_direct[1]
                 || key_direct[2] || key_direct[3];
    reg [7:0] mem [0:7];
    reg [3:0] cursor_y;//对应row
    reg [3:0] cursor_x;//对应col
    reg [3:0] key_choosed;
    reg [2:0] type;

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
    mem[5] = {4'b0000,cursor_y};
    mem[6] = {4'b0000,cursor_x};
    mem[7] = mem[2]+mem[3]+mem[4]+mem[5]+mem[6];
    byte_data = mem[byte_index];
end

reg type_set = 1'b0;  // 替换先前的 reg [1:0] type_set
wire take_type = (state == IDLE) && type_set;

always @(posedge clk or posedge rst_active) begin
    if (rst_active) begin
        type        <= type_reset;
        key_choosed <= 3'd0;
        type_set    <= 1'b1;  //S6松开后，IDLE 会取走这条复位命令
    end else if (take_type) begin
        type_set <= 1'b0;//控制take_type只持续一个周期
    end else if (state == IDLE && key_pulse) begin
        if (key_confirm) begin
            type        <= type_confirm;
            key_choosed <= 3'd0;
            type_set    <= 1'b1;
        end else if (|key_direct) begin
            type     <= type_direct;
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



always @(posedge clk or posedge rst_active) begin
        if(rst_active) begin
            byte_index <= 0;
            state <= IDLE;
            cursor_y <= BOARD_ROWS - 4'd1;
            cursor_x <= 0;
        end

        else begin
            case(state)
              
              IDLE:begin
               
                if(take_type) begin
                    byte_index <= 3'd0;

                    case(type)
                        type_reset: begin
                          state <= SEND;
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
                        type_confirm:begin
                            state <= SEND;
                        end
                   

                         
                        

                    endcase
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
endmodule
