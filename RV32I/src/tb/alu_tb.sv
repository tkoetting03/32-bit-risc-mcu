module alu_tb;

    // Inputs
    logic [31:0] in_1;
    logic [31:0] in_2;
    logic [3:0]  control;

    // Output
    logic [31:0] out;

    // Expected output for verification
    logic [31:0] expected_out;

    // Instantiate the Unit Under Test (UUT)
    alu uut (
        .in_1(in_1),
        .in_2(in_2),
        .control(control),
        .out(out)
    );

    // Test tracking
    integer passed_tests = 0;
    integer failed_tests = 0;

    // Task to check output
    task check_output(input logic [31:0] expected, input string test_name);
        if (out === expected) begin
            $display("PASS: %s - Expected: 0x%h, Got: 0x%h", test_name, expected, out);
            passed_tests++;
        end else begin
            $display("FAIL: %s - Expected: 0x%h, Got: 0x%h", test_name, expected, out);
            failed_tests++;
        end
    endtask

    // Task to run a single test case
    task run_test(input logic [31:0] a, input logic [31:0] b, input logic [3:0] ctrl, input logic [31:0] exp, input string name);
        in_1 = a;
        in_2 = b;
        control = ctrl;
        expected_out = exp;
        #5;
        check_output(exp, name);
    endtask

    initial begin
        $display("============================================");
        $display("Starting ALU Testbench");
        $display("============================================\n");

        // Initialize inputs
        in_1 = 32'b0;
        in_2 = 32'b0;
        control = 4'b0;

        // Wait for initial settling
        #10;

        // ============================================================
        // Test Group 1: ADD (4'b0000)
        // ============================================================
        $display("\n--- Test Group 1: ADD (4'b0000) ---");
        run_test(32'd0, 32'd0, 4'b0000, 32'd0, "ADD - Zero + Zero");
        run_test(32'd5, 32'd3, 4'b0000, 32'd8, "ADD - Positive + Positive");
        run_test(32'hFFFFFFFF, 32'd1, 4'b0000, 32'h00000000, "ADD - Max unsigned + 1 (wrap)");
        run_test(32'h80000000, 32'h80000000, 4'b0000, 32'h00000000, "ADD - Max negative + Max negative (wrap)");
        run_test(32'h7FFFFFFF, 32'd1, 4'b0000, 32'h80000000, "ADD - Max positive + 1 (signed overflow)");
        run_test(32'd100, 32'd200, 4'b0000, 32'd300, "ADD - Random values");

        // ============================================================
        // Test Group 2: SUB (4'b0001)
        // ============================================================
        $display("\n--- Test Group 2: SUB (4'b0001) ---");
        run_test(32'd0, 32'd0, 4'b0001, 32'd0, "SUB - Zero - Zero");
        run_test(32'd10, 32'd3, 4'b0001, 32'd7, "SUB - Positive - Positive");
        run_test(32'd3, 32'd10, 4'b0001, 32'hFFFFFFFF - 6, "SUB - Positive - Larger positive (wrap)");
        run_test(32'h80000000, 32'd1, 4'b0001, 32'h7FFFFFFF, "SUB - Min negative - 1 (signed overflow)");
        run_test(32'h7FFFFFFF, 32'hFFFFFFFF, 4'b0001, 32'h80000000, "SUB - Max positive - (-1)");
        run_test(32'd0, 32'hFFFFFFFF, 4'b0001, 32'd1, "SUB - Zero - (-1)");

        // ============================================================
        // Test Group 3: SLL - Shift Left Logical (4'b0010)
        // ============================================================
        $display("\n--- Test Group 3: SLL (4'b0010) ---");
        run_test(32'd1, 32'd0, 4'b0010, 32'd1, "SLL - Shift by 0");
        run_test(32'd1, 32'd1, 4'b0010, 32'd2, "SLL - Shift by 1");
        run_test(32'd1, 32'd5, 4'b0010, 32'd32, "SLL - Shift by 5");
        run_test(32'h00000001, 32'd31, 4'b0010, 32'h80000000, "SLL - Shift by 31 (MSB)");
        run_test(32'hFFFFFFFF, 32'd1, 4'b0010, 32'hFFFFFFFE, "SLL - All ones shift by 1");
        run_test(32'h80000000, 32'd1, 4'b0010, 32'h00000000, "SLL - MSB shift by 1 (becomes 0)");
        run_test(32'd12345, 32'd32, 4'b0010, 32'd12345, "SLL - Shift by 32 (same as 0, only lower 5 bits used)");
        run_test(32'd12345, 32'd33, 4'b0010, 32'd24690, "SLL - Shift by 33 (same as 1)");

        // ============================================================
        // Test Group 4: SLT - Set Less Than Signed (4'b0011)
        // ============================================================
        $display("\n--- Test Group 4: SLT Signed (4'b0011) ---");
        run_test(32'd5, 32'd10, 4'b0011, 32'd1, "SLT - 5 < 10 (positive)");
        run_test(32'd10, 32'd5, 4'b0011, 32'd0, "SLT - 10 !< 5 (positive)");
        run_test(32'd5, 32'd5, 4'b0011, 32'd0, "SLT - 5 !< 5 (equal)");
        run_test(32'hFFFFFFFF, 32'd0, 4'b0011, 32'd1, "SLT - -1 < 0 (negative < positive)");
        run_test(32'd0, 32'hFFFFFFFF, 4'b0011, 32'd0, "SLT - 0 !< -1 (positive !< negative)");
        run_test(32'h80000000, 32'h7FFFFFFF, 4'b0011, 32'd1, "SLT - Min negative < Max positive");
        run_test(32'h7FFFFFFF, 32'h80000000, 4'b0011, 32'd0, "SLT - Max positive !< Min negative");
        run_test(32'hFFFFFFFE, 32'hFFFFFFFF, 4'b0011, 32'd1, "SLT - -2 < -1");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFE, 4'b0011, 32'd0, "SLT - -1 !< -2");

        // ============================================================
        // Test Group 5: SLTU - Set Less Than Unsigned (4'b0100)
        // ============================================================
        $display("\n--- Test Group 5: SLTU Unsigned (4'b0100) ---");
        run_test(32'd5, 32'd10, 4'b0100, 32'd1, "SLTU - 5 < 10");
        run_test(32'd10, 32'd5, 4'b0100, 32'd0, "SLTU - 10 !< 5");
        run_test(32'hFFFFFFFF, 32'd0, 4'b0100, 32'd0, "SLTU - Max unsigned !< 0");
        run_test(32'd0, 32'hFFFFFFFF, 4'b0100, 32'd1, "SLTU - 0 < Max unsigned");
        run_test(32'h80000000, 32'h7FFFFFFF, 4'b0100, 32'd0, "SLTU - 0x80000000 !< 0x7FFFFFFF (unsigned)");
        run_test(32'h7FFFFFFF, 32'h80000000, 4'b0100, 32'd1, "SLTU - 0x7FFFFFFF < 0x80000000 (unsigned)");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFE, 4'b0100, 32'd0, "SLTU - Max !< Max-1");
        run_test(32'hFFFFFFFE, 32'hFFFFFFFF, 4'b0100, 32'd1, "SLTU - Max-1 < Max");

        // ============================================================
        // Test Group 6: XOR (4'b0101)
        // ============================================================
        $display("\n--- Test Group 6: XOR (4'b0101) ---");
        run_test(32'd0, 32'd0, 4'b0101, 32'd0, "XOR - 0 ^ 0");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFF, 4'b0101, 32'd0, "XOR - All ones ^ All ones");
        run_test(32'hFFFFFFFF, 32'd0, 4'b0101, 32'hFFFFFFFF, "XOR - All ones ^ 0");
        run_test(32'hAAAAAAAA, 32'h55555555, 4'b0101, 32'hFFFFFFFF, "XOR - Alternating patterns");
        run_test(32'h12345678, 32'h87654321, 4'b0101, 32'h95511559, "XOR - Random patterns");
        run_test(32'd12345, 32'd12345, 4'b0101, 32'd0, "XOR - Same value");

        // ============================================================
        // Test Group 7: OR (4'b0110)
        // ============================================================
        $display("\n--- Test Group 7: OR (4'b0110) ---");
        run_test(32'd0, 32'd0, 4'b0110, 32'd0, "OR - 0 | 0");
        run_test(32'hFFFFFFFF, 32'd0, 4'b0110, 32'hFFFFFFFF, "OR - All ones | 0");
        run_test(32'hAAAAAAAA, 32'h55555555, 4'b0110, 32'hFFFFFFFF, "OR - Alternating patterns");
        run_test(32'h12345678, 32'h00000000, 4'b0110, 32'h12345678, "OR - Value | 0");
        run_test(32'h0F0F0F0F, 32'hF0F0F0F0, 4'b0110, 32'hFFFFFFFF, "OR - Complementary nibbles");

        // ============================================================
        // Test Group 8: AND (4'b0111)
        // ============================================================
        $display("\n--- Test Group 8: AND (4'b0111) ---");
        run_test(32'd0, 32'd0, 4'b0111, 32'd0, "AND - 0 & 0");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFF, 4'b0111, 32'hFFFFFFFF, "AND - All ones & All ones");
        run_test(32'hFFFFFFFF, 32'd0, 4'b0111, 32'd0, "AND - All ones & 0");
        run_test(32'hAAAAAAAA, 32'h55555555, 4'b0111, 32'd0, "AND - Alternating patterns");
        run_test(32'h12345678, 32'hFFFFFFFF, 4'b0111, 32'h12345678, "AND - Value & All ones");
        run_test(32'h0F0F0F0F, 32'hF0F0F0F0, 4'b0111, 32'd0, "AND - Complementary nibbles");

        // ============================================================
        // Test Group 9: SRL - Shift Right Logical (4'b1000)
        // ============================================================
        $display("\n--- Test Group 9: SRL (4'b1000) ---");
        run_test(32'h80000000, 32'd0, 4'b1000, 32'h80000000, "SRL - Shift by 0");
        run_test(32'h80000000, 32'd1, 4'b1000, 32'h40000000, "SRL - Shift by 1");
        run_test(32'h80000000, 32'd31, 4'b1000, 32'd1, "SRL - Shift by 31 (LSB)");
        run_test(32'hFFFFFFFF, 32'd1, 4'b1000, 32'h7FFFFFFF, "SRL - All ones shift by 1");
        run_test(32'h00000001, 32'd1, 4'b1000, 32'd0, "SRL - LSB shift by 1 (becomes 0)");
        run_test(32'h12345678, 32'd4, 4'b1000, 32'h01234567, "SRL - Random shift by 4");
        run_test(32'h12345678, 32'd32, 4'b1000, 32'h12345678, "SRL - Shift by 32 (same as 0)");
        run_test(32'h12345678, 32'd33, 4'b1000, 32'h091A2B3C, "SRL - Shift by 33 (same as 1)");

        // ============================================================
        // Test Group 10: SRA - Shift Right Arithmetic (4'b1001)
        // ============================================================
        $display("\n--- Test Group 10: SRA (4'b1001) ---");
        run_test(32'h80000000, 32'd0, 4'b1001, 32'h80000000, "SRA - Negative, shift by 0");
        run_test(32'h80000000, 32'd1, 4'b1001, 32'hC0000000, "SRA - Negative, shift by 1 (sign extend)");
        run_test(32'h80000000, 32'd31, 4'b1001, 32'hFFFFFFFF, "SRA - Negative, shift by 31 (all ones)");
        run_test(32'hFFFFFFFF, 32'd1, 4'b1001, 32'hFFFFFFFF, "SRA - -1 shift by 1 (stays -1)");
        run_test(32'hFFFFFFFE, 32'd1, 4'b1001, 32'hFFFFFFFF, "SRA - -2 shift by 1 (becomes -1)");
        run_test(32'h7FFFFFFF, 32'd1, 4'b1001, 32'h3FFFFFFF, "SRA - Positive, shift by 1 (zero extend)");
        run_test(32'h7FFFFFFF, 32'd31, 4'b1001, 32'd0, "SRA - Max positive, shift by 31");
        run_test(32'h12345678, 32'd4, 4'b1001, 32'h01234567, "SRA - Positive random shift by 4");
        run_test(32'hF2345678, 32'd4, 4'b1001, 32'hFF234567, "SRA - Negative random shift by 4 (sign extend)");

        // ============================================================
        // Test Group 11: Default case
        // ============================================================
        $display("\n--- Test Group 11: Default case ---");
        run_test(32'd100, 32'd200, 4'b1111, 32'd0, "DEFAULT - Invalid control 4'b1111");
        run_test(32'd100, 32'd200, 4'b1010, 32'd0, "DEFAULT - Invalid control 4'b1010");
        run_test(32'd100, 32'd200, 4'b1011, 32'd0, "DEFAULT - Invalid control 4'b1011");
        run_test(32'd100, 32'd200, 4'b1100, 32'd0, "DEFAULT - Invalid control 4'b1100");
        run_test(32'd100, 32'd200, 4'b1101, 32'd0, "DEFAULT - Invalid control 4'b1101");
        run_test(32'd100, 32'd200, 4'b1110, 32'd0, "DEFAULT - Invalid control 4'b1110");

        // ============================================================
        // Test Group 12: Edge cases and combinations
        // ============================================================
        $display("\n--- Test Group 12: Edge cases ---");
        // Test with X/Z propagation (should not happen in normal operation)
        run_test(32'hXXXXXXXX, 32'hXXXXXXXX, 4'b0000, 32'hXXXXXXXX, "EDGE - X inputs ADD");
        // Test large shifts
        run_test(32'd1, 32'd63, 4'b0010, 32'h80000000, "EDGE - SLL shift by 63 (same as 31)");
        run_test(32'h80000000, 32'd63, 4'b1000, 32'd1, "EDGE - SRL shift by 63 (same as 31)");
        run_test(32'h80000000, 32'd63, 4'b1001, 32'hFFFFFFFF, "EDGE - SRA shift by 63 (same as 31)");

        // ============================================================
        // Summary
        // ============================================================
        $display("\n============================================");
        $display("Test Summary:");
        $display("  Passed: %0d", passed_tests);
        $display("  Failed: %0d", failed_tests);
        $display("  Total:  %0d", passed_tests + failed_tests);
        $display("============================================");

        if (failed_tests == 0) begin
            $display("ALL TESTS PASSED!");
        end else begin
            $display("SOME TESTS FAILED!");
        end

        $finish;
    end

endmodule