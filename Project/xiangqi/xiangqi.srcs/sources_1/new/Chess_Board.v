`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/11/29 12:57:19
// Design Name: 
// Module Name: Chess_Board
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


module Chess_Board(
   input wire clk,
   input wire rst,
   input wire [3:0] cursor_y,//对应row
   input wire [3:0] cursor_x,//对应col
   input wire confirm_pulse,
   input wire timeout_valid,
   input wire timeout_side,

   output wire [3:0] cursor_piece,
   output wire board_busy,
   output wire clock_enable,
   output reg side_to_move,
   output reg result_valid,
   output reg [1:0] result_code,
   output reg [6:0] result_addr0,
   output reg [6:0] result_addr1,
   output reg  game_over,     // 0：对局进行中，1：对局结束
   output reg  winner_side,   // 0：红方胜，1：黑方胜
   output reg [1:0] end_reason      // 终局原因

);

  reg [3:0] board [0:89];//row*9+col,一行一行向下扫描
  integer col;
  integer row;
  localparam BOARD_ROWS = 8'hA;
  localparam BOARD_COLS = 8'h9;

 
 function [3:0] initial_piece;
    input [3:0] row;
    input [3:0] col;
    reg [2:0] kind;
    reg side;
    
    begin
        kind = 3'd0;  // 默认空格

        if (row == 4'd0 || row == 4'd9) begin
            case (col)
                4'd0, 4'd8: kind = 3'd5;// 车
                4'd1, 4'd7: kind = 3'd4;  // 马
                4'd2, 4'd6: kind = 3'd3;  // 象
                4'd3, 4'd5: kind = 3'd2;  // 士
                4'd4:       kind = 3'd1;  // 将帅
                default:    kind = 3'd0;
            endcase
        end else if ((row == 4'd2 || row == 4'd7) &&
                     (col == 4'd1 || col == 4'd7)) begin
            kind = 3'd6;  // 炮
        end else if ((row == 4'd3 || row == 4'd6) &&
                     col <= 4'd8 && col[0] == 1'b0) begin
            kind = 3'd7;  // 兵卒，放在偶数列
        end
            side = (row < 4'd5) ? 1 : 0;
        
        initial_piece = (kind == 3'd0) ? 4'h0 : {side, kind};
    end
endfunction



integer reset_row;
integer reset_col;
reg [3:0] selected_row;
reg [3:0] selected_col;
reg selected_valid;

localparam [2:0] BOARD_IDLE = 3'd0;
localparam [2:0] BOARD_CHECK = 3'd1;
localparam [2:0] BOARD_SCAN = 3'd2;
localparam [2:0] BOARD_COMMIT = 3'd3;
localparam [2:0] BOARD_FACE_PREP = 3'd4;
localparam [2:0] BOARD_FINISH = 3'd5;
localparam [1:0] END_NONE    = 2'd0;
localparam [1:0] END_TIMEOUT = 2'd1;
localparam [1:0] END_FACING  = 2'd2;
localparam [1:0] END_CAPTURE = 2'd3;  // 吃将或吃帅

reg [2:0] board_state = BOARD_IDLE;
reg [6:0] pending_from, pending_to;
reg [3:0] pending_row, pending_col;
reg [3:0] red_king_row, red_king_col;
reg [3:0] black_king_row, black_king_col;
reg [3:0] pending_piece, pending_target;

reg [BOARD_ROWS-1:0] scan_line;
reg [3:0] scan_pos, scan_end;
reg [1:0] path_count;

wire captures_king = (pending_target[2:0] == 3'd1);
wire [3:0] facing_lower = (red_king_row < black_king_row) ? red_king_row : black_king_row;
wire [3:0] facing_upper = (red_king_row < black_king_row) ? black_king_row : red_king_row;

wire [6:0] from_addr = selected_row * 7'd9 + selected_col;
wire [6:0] to_addr = cursor_y * 7'd9 + cursor_x;
assign cursor_piece = board[to_addr];
assign board_busy = (board_state != BOARD_IDLE);

wire can_select = (pending_target != 4'h0) &&
                  (pending_target[3] == side_to_move);
wire [3:0] row_dist = (pending_row >= selected_row)
                   ? pending_row - selected_row : selected_row - pending_row;
wire [3:0] col_dist = (pending_col >= selected_col)
                   ? pending_col - selected_col : selected_col - pending_col;

wire same_rank = (pending_row == selected_row);
wire same_file = (pending_col == selected_col);
wire is_line_piece = (pending_piece[2:0] == 3'd5) ||
                     (pending_piece[2:0] == 3'd6);
wire [3:0] line_from = same_rank ? selected_col : selected_row;
wire [3:0] line_to = same_rank ? pending_col : pending_row;
wire [3:0] line_lower = (line_from < line_to) ? line_from : line_to;
wire [3:0] line_upper = (line_from < line_to) ? line_to : line_from;
wire [1:0] required_count = (pending_piece[2:0] == 3'd6 && pending_target != 4'h0)
                          ? 2'd1 : 2'd0;

wire [BOARD_COLS-1:0] rank_occupied [0:BOARD_ROWS-1];
wire [BOARD_ROWS-1:0] file_occupied [0:BOARD_COLS-1];

genvar board_row, board_col;
generate
    for (board_row = 0; board_row < BOARD_ROWS; board_row = board_row + 1) begin : occupied_rows
        for (board_col = 0; board_col < BOARD_COLS; board_col = board_col + 1) begin : occupied_cols
            wire occupied;
            assign occupied = (board[board_row * BOARD_COLS + board_col] != 4'h0);
            assign rank_occupied[board_row][board_col] = occupied;
            assign file_occupied[board_col][board_row] = occupied;
        end
    end
endgenerate

// 兵、马、象、士、将的规则使用已锁存的候选数据。
reg move_legal;
reg scan_facing;  // 1：照面扫描，0：车炮路径扫描

assign clock_enable = !game_over &&
    ((board_state == BOARD_IDLE) ||
     (board_state == BOARD_CHECK) ||
     ((board_state == BOARD_SCAN) && !scan_facing));

  initial begin
    result_valid = 1'b0;
    selected_valid = 1'b0;
    side_to_move = 1'b0;
    game_over = 1'b0;
    winner_side = 1'b0;
    end_reason = END_NONE;
    red_king_row = 4'd9;
    red_king_col = 4'd4;
    black_king_row = 4'd0;
    black_king_col = 4'd4;
    for(row = 0;row < BOARD_ROWS; row = row + 1) begin
        for(col = 0;col < BOARD_COLS; col = col + 1) begin
            board[row * 9 + col] = initial_piece(row,col);
        end
    end

  end

always @(*) begin
    move_legal = 0;
    if(pending_piece[3] == side_to_move) begin
       case(pending_piece)
          4'd7://兵
          if(selected_row >= 4'd5) begin
              if(selected_row - pending_row == 1 && selected_col == pending_col &&
              (pending_target == 0 || (pending_target != 0 && pending_target[3] != side_to_move))) begin
               move_legal = 1;

end
          end else begin
              if(((selected_row - pending_row == 1 && selected_col == pending_col ) ||
              (selected_col - pending_col == 1 && selected_row == pending_row) || 
              (pending_col - selected_col == 1 && selected_row == pending_row)) && 
              (pending_target == 0 || (pending_target != 0 && pending_target[3] != side_to_move))) begin
               move_legal = 1;
              end
          end

          4'hF: if(selected_row < 4'd5) begin//卒
              if(pending_row - selected_row == 1 && selected_col == pending_col &&
              (pending_target == 0 || (pending_target != 0 && pending_target[3] != side_to_move))) begin
               move_legal = 1;

end
          end else begin
              if(((pending_row - selected_row == 1 && selected_col == pending_col ) ||
              (selected_col - pending_col == 1 && selected_row == pending_row) || 
              (pending_col - selected_col == 1 && selected_row == pending_row)) && 
              (pending_target == 0 || (pending_target != 0 && pending_target[3] != side_to_move))) begin
               move_legal = 1;
              end
          end
          
             4'h4, 4'hC: begin//马
             if ((pending_target == 4'h0) || (pending_target[3] != side_to_move)) begin
                  if (row_dist == 4'd2 && col_dist == 4'd1) begin
                       move_legal = (board[(pending_row > selected_row)
                              ? pending_from + 7'd9
                              : pending_from - 7'd9] == 4'h0);
                     end else if (row_dist == 4'd1 && col_dist == 4'd2) begin
                         move_legal = (board[(pending_col > selected_col)
                              ? pending_from + 7'd1
                              : pending_from - 7'd1] == 4'h0);
                           end
                 end
             end

                 4'h3, 4'hB: begin//象
                     if ((pending_target == 4'h0) || (pending_target[3] != side_to_move)) begin
                         if (row_dist == 4'd2 && col_dist == 4'd2) begin
                            if((pending_row < 4'd5) == pending_piece[3]) begin: elephant_rules
                                reg [3:0] step_row, step_col;
                                step_row = (pending_row > selected_row) ? selected_row + 1 : pending_row + 1;
                                step_col = (pending_col > selected_col) ? selected_col + 1 : pending_col + 1;
                                if(board[step_row * 7'd9 + step_col] == 4'h0) begin
                                    move_legal = 1;
                                end else begin
                                    move_legal = 0;
                                end
                         end
                     end
                 end
             end

                  4'h2, 4'hA: begin//士
                     if ((pending_target == 4'h0) || (pending_target[3] != side_to_move)) begin
                         if (row_dist == 4'd1 && col_dist == 4'd1) begin
                            if(pending_piece[3] == 4'h1 && pending_col >= 4'd3 && pending_col <= 4'd5 && pending_row >= 4'd0 && pending_row <= 4'd2) begin
                                move_legal = 1;
                            end else if(pending_piece[3] == 4'h0 && pending_col >= 4'd3 && pending_col <= 4'd5 && pending_row >= 4'd7 && pending_row <= 4'd9) begin
                                move_legal = 1;
                            end else begin
                                move_legal = 0;
                            end
                         end
                     end
                 end

                 4'h1, 4'h9: begin//将帅
                     if ((pending_target == 4'h0) || (pending_target[3] != side_to_move)) begin
                         if ((row_dist == 4'd1 && col_dist == 4'd0) || (row_dist == 4'd0 && col_dist == 4'd1)) begin
                            if(pending_piece[3] == 4'h1 && pending_col >= 4'd3 && pending_col <= 4'd5 && pending_row >= 4'd0 && pending_row <= 4'd2) begin
                                move_legal = 1;
                            end else if(pending_piece[3] == 4'h0 && pending_col >= 4'd3 && pending_col <= 4'd5 && pending_row >= 4'd7 && pending_row <= 4'd9) begin
                                move_legal = 1;
                            end else begin
                                move_legal = 0;
                            end
                         end
                     end
                 end

endcase
   end
end

always @(posedge clk) begin
    result_valid <= 1'b0;

    if (rst) begin
        selected_valid <= 1'b0;
        side_to_move <= 1'b0;
        scan_facing <= 1'b0;
        board_state <= BOARD_IDLE;
        game_over   <= 1'b0;
        winner_side <= 1'b0;
        end_reason  <= END_NONE;
        red_king_row   <= 4'd9;
        red_king_col   <= 4'd4;
        black_king_row <= 4'd0;
        black_king_col <= 4'd4;
        for (reset_row = 0; reset_row < BOARD_ROWS; reset_row = reset_row + 1) begin
            for (reset_col = 0; reset_col < BOARD_COLS; reset_col = reset_col + 1) begin
                board[reset_row * BOARD_COLS + reset_col] <= initial_piece(reset_row, reset_col);
            end
        end
       end else if (!game_over && timeout_valid) begin
        selected_valid <= 1'b0;
        board_state <= BOARD_IDLE;
        game_over <= 1'b1;
        winner_side <= ~timeout_side;
        end_reason <= END_TIMEOUT;
    end else begin
        case (board_state) //状态机拆分拍子,一拍用来锁存，下一拍用来判断
            BOARD_IDLE: begin //锁存数据
                if (!game_over && confirm_pulse &&
                    cursor_y < BOARD_ROWS && cursor_x < BOARD_COLS) begin
                    pending_row <= cursor_y;
                    pending_col <= cursor_x;
                    pending_from <= from_addr;
                    pending_to <= to_addr;
                    pending_piece <= board[from_addr];
                    pending_target <= cursor_piece;
                    board_state <= BOARD_CHECK;
                    scan_facing <= 1'b0;
                end
            end

            BOARD_CHECK: begin
                // 如果请求被拒绝，结束判断，保持 result_valid 为 0。
                board_state <= BOARD_IDLE;
                if (selected_valid && pending_from == pending_to) begin
                    selected_valid <= 1'b0;
                    result_code <= 2'b10;
                    result_addr0 <= 7'd0;
                    result_addr1 <= 7'd0;
                    result_valid <= 1'b1;
                end else if (can_select) begin
                    selected_valid <= 1'b1;
                    selected_row <= pending_row;
                    selected_col <= pending_col;
                    result_code <= 2'b01;
                    result_addr0 <= pending_to;
                    result_addr1 <= 7'd0;
                    result_valid <= 1'b1;
                end else if (selected_valid && pending_piece != 4'h0 &&
                             pending_piece[3] == side_to_move) begin
                    if (is_line_piece) begin //未判断的车炮
                        if (same_rank ^ same_file) begin
                            scan_line <= same_rank
                                       ? {1'b0, rank_occupied[selected_row]}
                                       : file_occupied[selected_col];
                            scan_pos <= line_lower + 4'd1;
                            scan_end <= line_upper;
                            path_count <= 2'd0;
                            board_state <= BOARD_SCAN;
                        end
                    end else if (move_legal) begin //兵、马、象、士、将等已经判断的棋子
                        board_state <= BOARD_COMMIT;
                    end
                end
            end

            BOARD_SCAN: begin
                // 扫描区间是两个端点之间，终点的棋子已锁存在pending_target。
                if (scan_pos == scan_end) begin
                    if (scan_facing)
                        board_state <= BOARD_FINISH;
                    else
                        board_state <= (path_count == required_count) ? BOARD_COMMIT : BOARD_IDLE;
                end else begin
                    if (scan_line[scan_pos] && path_count < 2'd2)
                        path_count <= path_count + 2'd1;
                    scan_pos <= scan_pos + 4'd1;
                end
            end

            BOARD_COMMIT: begin 
                board[pending_to] <= pending_piece;//同步棋盘，但要注意这里只是改变了FPGA存储的棋盘
                board[pending_from] <= 4'h0;

                if (pending_piece == 4'h1) begin //对将和帅再次判断，如果吃掉了对方的将帅，直接结束游戏
                    red_king_row <= pending_row;//如果不是，进入照面判断：FACE_PREP-SCAN-FINISH
                    red_king_col <= pending_col;
                end else if (pending_piece == 4'h9) begin
                    black_king_row <= pending_row;
                    black_king_col <= pending_col;
                end
                board_state <= captures_king ? BOARD_FINISH : BOARD_FACE_PREP;
            end

            BOARD_FACE_PREP: begin
                if (red_king_col == black_king_col) begin
                    scan_line <= file_occupied[red_king_col];
                    scan_pos <= facing_lower + 4'd1;
                    scan_end <= facing_upper;
                    path_count <= 2'd0;
                    scan_facing <= 1'b1;                        
                    board_state <= BOARD_SCAN;
                end else begin
                    board_state <= BOARD_FINISH;
                end                                               
            end

            BOARD_FINISH: begin
                // 合法落子都要回传，包括决定胜负的最后一步。
                selected_valid <= 1'b0;
                result_code <= 2'b11;
                result_addr0 <= pending_from;
                result_addr1 <= pending_to;
                result_valid <= 1'b1;
                board_state <= BOARD_IDLE;

                if (captures_king) begin
                    game_over <= 1'b1;
                    winner_side <= side_to_move;
                    end_reason <= END_CAPTURE;
                end else if (scan_facing && path_count == 2'd0) begin //有关照面的判断其实到这里才完成
                    game_over <= 1'b1;                //这里刚好根据照面的结果判断是否结束游戏，完成状态赋值
                    winner_side <= ~side_to_move;
                    end_reason <= END_FACING;
                end else begin
                    side_to_move <= ~side_to_move;
                end
            end

            default: board_state <= BOARD_IDLE;
        endcase
    end
end

endmodule
