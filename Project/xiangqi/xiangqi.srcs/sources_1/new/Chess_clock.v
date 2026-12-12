`timescale 1ns / 1ps

module Chess_clock #(
    parameter integer CLKS_PER_MS = 100_000,  // 100 MHz 下每毫秒 100000 拍
    parameter [6:0] INITIAL_SECONDS = 7'd60
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       clock_enable,
    input  wire       side_to_move,  // 0：红方，1：黑方
    output wire [6:0] red_seconds,
    output wire [6:0] black_seconds,
    output reg        timeout_valid, // 超时后保持为 1，直到复位
    output reg        timeout_side   // 0：红方超时，1：黑方超时
);

    localparam integer DIV_WIDTH = (CLKS_PER_MS > 1) ? $clog2(CLKS_PER_MS) : 1;
    localparam [DIV_WIDTH-1:0] DIV_LAST = CLKS_PER_MS - 1;

    reg [DIV_WIDTH-1:0] ms_divider;
    reg tick_1ms;

    reg [6:0] seconds_left [0:1];
    reg [9:0] milliseconds_left [0:1];

    assign red_seconds = seconds_left[0];
    assign black_seconds = seconds_left[1];

    always @(posedge clk) begin
        if (rst) begin
            ms_divider <= 0;
            tick_1ms <= 1'b0;
        end else if (ms_divider == DIV_LAST) begin
            ms_divider <= 0;
            tick_1ms <= 1'b1;
        end else begin
            ms_divider <= ms_divider + 1'b1;
            tick_1ms <= 1'b0;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            seconds_left[0] <= INITIAL_SECONDS;
            seconds_left[1] <= INITIAL_SECONDS;
            milliseconds_left[0] <= 10'd1000;
            milliseconds_left[1] <= 10'd1000;
            timeout_valid <= (INITIAL_SECONDS == 7'd0);
            timeout_side <= 1'b0;
        end else if (clock_enable && tick_1ms && !timeout_valid) begin
            if (milliseconds_left[side_to_move] == 10'd1) begin
                milliseconds_left[side_to_move] <= 10'd1000;
                seconds_left[side_to_move] <= seconds_left[side_to_move] - 7'd1;

                if (seconds_left[side_to_move] == 7'd1) begin
                    timeout_valid <= 1'b1;
                    timeout_side <= side_to_move;
                end
            end else begin
                milliseconds_left[side_to_move] <= milliseconds_left[side_to_move] - 10'd1;
            end
        end
    end

endmodule
