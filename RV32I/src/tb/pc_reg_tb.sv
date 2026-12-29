`timescale 1ns/1ps

module pc_reg_tb;
    logic clock = 1'b0;
    logic reset;
    logic [31:0] pc_in;
    logic [31:0] pc_out;

    pc_register uut (
        .clock  (clock),
        .reset  (reset),
        .pc_in  (pc_in),
        .pc_out (pc_out)
    );

    always #5 clock = ~clock;

    // Procedural equivalents of the original SVA concurrent assertions
    logic        prev_valid = 1'b0;
    logic        prev_reset = 1'b0;
    logic [31:0] prev_pc_in = 32'b0;
    int          errors = 0;

    always @(posedge clock) begin
        if (prev_valid) begin
            if (prev_reset) begin
                if (pc_out !== 32'b0) begin
                    $error("Reset does not work! PC Out is still %0d", pc_out);
                    errors++;
                end
            end else if (pc_out !== prev_pc_in) begin
                $error("pc_in (%0d) does not pass PC value to pc_out (%0d)", prev_pc_in, pc_out);
                errors++;
            end
        end
        prev_valid <= 1'b1;
        prev_reset <= reset;
        prev_pc_in <= pc_in;
    end

    task automatic check_pc(input [31:0] expected_pc, input string test_value);
        @(posedge clock);
        @(negedge clock);
        if (pc_out === expected_pc) begin
            $display("PASS: %s (pc_out=%0d)", test_value, pc_out);
        end else begin
            $error("FAIL: %s - pc_out is %0d, expected_pc is %0d", test_value, pc_out, expected_pc);
            errors++;
            $fatal(1);
        end
    endtask

    initial begin
        reset <= 1'b1;
        pc_in <= 32'd11;

        repeat (2) @(posedge clock);
        check_pc(32'd0, "Should have reset");

        @(negedge clock);
        reset <= 1'b0;
        pc_in <= 32'd4;
        check_pc(32'd4, "PC is now 4");

        reset <= 1'b0;
        pc_in <= 32'd8;
        check_pc(32'd8, "PC is now 8");

        reset <= 1'b0;
        pc_in <= 32'd12;
        check_pc(32'd12, "PC is now 12");

        reset <= 1'b0;
        pc_in <= 32'd100;
        check_pc(32'd100, "PC is now 100");

        reset <= 1'b0;
        pc_in <= 32'hFFFFFFFF;
        check_pc(32'hFFFFFFFF, "PC is now max (hypothetically)");

        reset <= 1'b1;
        pc_in <= 32'd16;
        check_pc(32'd0, "Reset overrides pc_in=16");

        reset <= 1'b0;
        pc_in <= 32'd20;
        check_pc(32'd20, "PC is now 20");

        if (errors == 0)
            $display("ALL TESTS PASSED!");
        else
            $fatal(1, "TESTS FAILED: %0d errors", errors);
        $finish;
    end

endmodule