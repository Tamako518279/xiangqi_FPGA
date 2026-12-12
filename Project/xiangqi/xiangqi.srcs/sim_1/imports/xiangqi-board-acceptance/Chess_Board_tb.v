`timescale 1ns / 1ps

module Chess_Board_tb;
    // Set to 1 after implementing an active-high board reset.
    localparam CHECK_RESET = 1'b1;

        reg clk = 1'b0;
    reg rst = 1'b0;
    reg confirm_pulse = 1'b0;
    reg [3:0] cursor_y = 4'd0;
    reg [3:0] cursor_x = 4'd0;
    wire [3:0] cursor_piece;
    wire board_busy;

    Chess_Board dut (
        .clk(clk),
        .rst(rst),
        .cursor_y(cursor_y),
        .cursor_x(cursor_x),
        .confirm_pulse(confirm_pulse),
        .timeout_valid(1'b0),
        .timeout_side(1'b0),
        .cursor_piece(cursor_piece),
        .board_busy(board_busy)
    );
    always #5 clk = ~clk;

    // One hex digit per cell. The leftmost digit is column 0.
    function [35:0] opening_row;
        input integer row;
        begin
            case (row)
                0: opening_row = 36'hDCBA9ABCD;
                2: opening_row = 36'h0E00000E0;
                3: opening_row = 36'hF0F0F0F0F;
                6: opening_row = 36'h707070707;
                7: opening_row = 36'h060000060;
                9: opening_row = 36'h543212345;
                default: opening_row = 36'h000000000;
            endcase
        end
    endfunction

    task check_cell;
        input [3:0] row;
        input [3:0] col;
        input [3:0] expected;
        begin
            cursor_y = row;
            cursor_x = col;
            #1;
            if (cursor_piece !== expected)
                $fatal(1, "FAIL (row=%0d, col=%0d): expected %h, got %h",
                       row, col, expected, cursor_piece);
        end
    endtask

    task check_opening;
        integer row;
        integer col;
        reg [35:0] expected_pieces;
        begin
            for (row = 0; row < 10; row = row + 1) begin
                expected_pieces = opening_row(row);
                for (col = 0; col < 9; col = col + 1)
                    check_cell(row[3:0], col[3:0], expected_pieces[35 - 4 * col -: 4]);
            end
        end
    endtask

        task press_confirm;
        input [3:0] row;
        input [3:0] col;
        integer cycles;
        begin
            @(negedge clk);
            cursor_y = row;
            cursor_x = col;
            confirm_pulse = 1'b1;
            @(negedge clk);
            confirm_pulse = 1'b0;
            cycles = 0;
            while (board_busy && cycles < 32) begin
                @(negedge clk);
                cycles = cycles + 1;
            end
            if (board_busy !== 1'b0)
                $fatal(1, "Board did not leave the busy state");
        end
    endtask

    task check_selected;
        input       expected_valid;
        input [3:0] expected_row;
        input [3:0] expected_col;
        begin
            if (dut.selected_valid !== expected_valid)
                $fatal(1, "FAIL at cursor (%0d,%0d): expected valid=%b, got %b",
                       cursor_y, cursor_x, expected_valid, dut.selected_valid);

            if (expected_valid &&
                (dut.selected_row !== expected_row || dut.selected_col !== expected_col))
                $fatal(1, "FAIL: expected selection (%0d,%0d), got (%0d,%0d)",
                       expected_row, expected_col, dut.selected_row, dut.selected_col);
        end
    endtask

    initial begin
        #1;
        check_opening;
        $display("PASS: opening board (90 squares)");

        if (CHECK_RESET) begin
            // Simulation only: remove the rook at (9,0), address 81.
            @(negedge clk);
            dut.board[81] = 4'h0;
            check_cell(4'd9, 4'd0, 4'h0);

            $display("Checking reset after clearing (9,0)");
            @(negedge clk);
            rst = 1'b1;
            @(posedge clk);
            #1;
            rst = 1'b0;

            check_cell(4'd9, 4'd0, 4'h5);
            check_opening;
            $display("PASS: reset restored opening board (90 squares)");
        end

            // 确认空格、黑车，都应保持未选中
        press_confirm(4'd8, 4'd0);
        check_selected(1'b0, 4'd0, 4'd0);
        press_confirm(4'd0, 4'd0);
        check_selected(1'b0, 4'd0, 4'd0);

        // 选中红车，然后只移动光标到红马
        press_confirm(4'd9, 4'd0);
        check_selected(1'b1, 4'd9, 4'd0);
        @(negedge clk);
        cursor_x = 4'd1;
        @(negedge clk);
        check_selected(1'b1, 4'd9, 4'd0);

        // 在同一格连续确认，依次改选、取消、重新选中
        press_confirm(4'd9, 4'd1);
        check_selected(1'b1, 4'd9, 4'd1);
        press_confirm(4'd9, 4'd1);
        check_selected(1'b0, 4'd0, 4'd0);
        press_confirm(4'd9, 4'd1);
        check_selected(1'b1, 4'd9, 4'd1);

        // 光标回到红车，复位和确认同拍，预期清除选中
        @(negedge clk);
        cursor_x = 4'd0;
        rst = 1'b1;
        confirm_pulse = 1'b1;
        @(negedge clk);
        rst = 1'b0;
        confirm_pulse = 1'b0;
        check_selected(1'b0, 4'd0, 4'd0);

        $display("PASS: selection, reselection, cancellation and reset priority");

        $finish;
    end
endmodule
