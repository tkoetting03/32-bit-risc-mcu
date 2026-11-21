module branch_comparator_tb;

    // Inputs
    logic [31:0] data_1;
    logic [31:0] data_2;
    logic [31:0] instruction;
    logic        branch_control;

    // Output
    logic branch_decision;

    // Instantiate the Unit Under Test (UUT)
    branch_comparator uut (
        .data_1(data_1),
        .data_2(data_2),
        .instruction(instruction),
        .branch_control(branch_control),
        .branch_decision(branch_decision)
    );

    // Test tracking
    integer passed_tests = 0;
    integer failed_tests = 0;

    // Task to check output
    task check_output(input logic expected, input string test_name);
        if (branch_decision === expected) begin
            $display("PASS: %s - Expected: %b, Got: %b", test_name, expected, branch_decision);
            passed_tests++;
        end else begin
            $display("FAIL: %s - Expected: %b, Got: %b", test_name, expected, branch_decision);
            failed_tests++;
        end
    endtask

    // Task to set funct3 in instruction
    task set_funct3(input logic [2:0] funct3_val);
        instruction[14:12] = funct3_val;
    endtask

    // Task to run a single test case
    task run_test(input logic [31:0] d1, input logic [31:0] d2, input logic [2:0] funct3_val, 
                  input logic bc, input logic exp, input string name);
        data_1 = d1;
        data_2 = d2;
        set_funct3(funct3_val);
        branch_control = bc;
        #5;
        check_output(exp, name);
    endtask

    initial begin
        $display("============================================");
        $display("Starting Branch Comparator Testbench");
        $display("============================================\n");

        // Initialize inputs
        data_1 = 32'b0;
        data_2 = 32'b0;
        instruction = 32'b0;
        branch_control = 1'b0;

        // Wait for initial settling
        #10;

        // ============================================================
        // Test Group 1: Branch control disabled
        // ============================================================
        $display("\n--- Test Group 1: Branch Control Disabled ---");
        run_test(32'd0, 32'd0, 3'b000, 1'b0, 1'b0, "BEQ - Disabled, equal inputs");
        run_test(32'd5, 32'd3, 3'b001, 1'b0, 1'b0, "BNE - Disabled, unequal inputs");
        run_test(32'h80000000, 32'h7FFFFFFF, 3'b100, 1'b0, 1'b0, "BLT - Disabled");
        run_test(32'd10, 32'd20, 3'b110, 1'b0, 1'b0, "BLTU - Disabled");

        // ============================================================
        // Test Group 2: BEQ (funct3=000) - Branch if Equal
        // ============================================================
        $display("\n--- Test Group 2: BEQ (funct3=000) ---");
        run_test(32'd0, 32'd0, 3'b000, 1'b1, 1'b1, "BEQ - Zero == Zero");
        run_test(32'd12345, 32'd12345, 3'b000, 1'b1, 1'b1, "BEQ - Equal positive");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b000, 1'b1, 1'b1, "BEQ - Equal negative (-1)");
        run_test(32'h80000000, 32'h80000000, 3'b000, 1'b1, 1'b1, "BEQ - Equal min negative");
        run_test(32'd5, 32'd3, 3'b000, 1'b1, 1'b0, "BEQ - Not equal (5 != 3)");
        run_test(32'hFFFFFFFF, 32'd0, 3'b000, 1'b1, 1'b0, "BEQ - -1 != 0");
        run_test(32'h7FFFFFFF, 32'h80000000, 3'b000, 1'b1, 1'b0, "BEQ - Max pos != Min neg");

        // ============================================================
        // Test Group 3: BNE (funct3=001) - Branch if Not Equal
        // ============================================================
        $display("\n--- Test Group 3: BNE (funct3=001) ---");
        run_test(32'd0, 32'd0, 3'b001, 1'b1, 1'b0, "BNE - Zero != Zero (false)");
        run_test(32'd12345, 32'd12345, 3'b001, 1'b1, 1'b0, "BNE - Equal positive (false)");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b001, 1'b1, 1'b0, "BNE - Equal negative (false)");
        run_test(32'd5, 32'd3, 3'b001, 1'b1, 1'b1, "BNE - Not equal (5 != 3)");
        run_test(32'hFFFFFFFF, 32'd0, 3'b001, 1'b1, 1'b1, "BNE - -1 != 0");
        run_test(32'h7FFFFFFF, 32'h80000000, 3'b001, 1'b1, 1'b1, "BNE - Max pos != Min neg");

        // ============================================================
        // Test Group 4: BLT (funct3=100) - Branch if Less Than (Signed)
        // ============================================================
        $display("\n--- Test Group 4: BLT Signed (funct3=100) ---");
        run_test(32'd5, 32'd10, 3'b100, 1'b1, 1'b1, "BLT - 5 < 10 (positive)");
        run_test(32'd10, 32'd5, 3'b100, 1'b1, 1'b0, "BLT - 10 !< 5 (positive)");
        run_test(32'd5, 32'd5, 3'b100, 1'b1, 1'b0, "BLT - 5 !< 5 (equal)");
        run_test(32'hFFFFFFFF, 32'd0, 3'b100, 1'b1, 1'b1, "BLT - -1 < 0 (neg < pos)");
        run_test(32'd0, 32'hFFFFFFFF, 3'b100, 1'b1, 1'b0, "BLT - 0 !< -1 (pos !< neg)");
        run_test(32'h80000000, 32'h7FFFFFFF, 3'b100, 1'b1, 1'b1, "BLT - Min neg < Max pos");
        run_test(32'h7FFFFFFF, 32'h80000000, 3'b100, 1'b1, 1'b0, "BLT - Max pos !< Min neg");
        run_test(32'hFFFFFFFE, 32'hFFFFFFFF, 3'b100, 1'b1, 1'b1, "BLT - -2 < -1");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFE, 3'b100, 1'b1, 1'b0, "BLT - -1 !< -2");
        run_test(32'h80000000, 32'h80000000, 3'b100, 1'b1, 1'b0, "BLT - Min neg !< Min neg (equal)");
        run_test(32'h7FFFFFFF, 32'h7FFFFFFF, 3'b100, 1'b1, 1'b0, "BLT - Max pos !< Max pos (equal)");

        // ============================================================
        // Test Group 5: BGE (funct3=101) - Branch if Greater Than or Equal (Signed)
        // ============================================================
        $display("\n--- Test Group 5: BGE Signed (funct3=101) ---");
        run_test(32'd10, 32'd5, 3'b101, 1'b1, 1'b1, "BGE - 10 >= 5 (positive)");
        run_test(32'd5, 32'd10, 3'b101, 1'b1, 1'b0, "BGE - 5 !>= 10 (positive)");
        run_test(32'd5, 32'd5, 3'b101, 1'b1, 1'b1, "BGE - 5 >= 5 (equal)");
        run_test(32'd0, 32'hFFFFFFFF, 3'b101, 1'b1, 1'b1, "BGE - 0 >= -1 (pos >= neg)");
        run_test(32'hFFFFFFFF, 32'd0, 3'b101, 1'b1, 1'b0, "BGE - -1 !>= 0 (neg !>= pos)");
        run_test(32'h7FFFFFFF, 32'h80000000, 3'b101, 1'b1, 1'b1, "BGE - Max pos >= Min neg");
        run_test(32'h80000000, 32'h7FFFFFFF, 3'b101, 1'b1, 1'b0, "BGE - Min neg !>= Max pos");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFE, 3'b101, 1'b1, 1'b1, "BGE - -1 >= -2");
        run_test(32'hFFFFFFFE, 32'hFFFFFFFF, 3'b101, 1'b1, 1'b0, "BGE - -2 !>= -1");
        run_test(32'h80000000, 32'h80000000, 3'b101, 1'b1, 1'b1, "BGE - Min neg >= Min neg (equal)");
        run_test(32'h7FFFFFFF, 32'h7FFFFFFF, 3'b101, 1'b1, 1'b1, "BGE - Max pos >= Max pos (equal)");

        // ============================================================
        // Test Group 6: BLTU (funct3=110) - Branch if Less Than (Unsigned)
        // ============================================================
        $display("\n--- Test Group 6: BLTU Unsigned (funct3=110) ---");
        run_test(32'd5, 32'd10, 3'b110, 1'b1, 1'b1, "BLTU - 5 < 10");
        run_test(32'd10, 32'd5, 3'b110, 1'b1, 1'b0, "BLTU - 10 !< 5");
        run_test(32'hFFFFFFFF, 32'd0, 3'b110, 1'b1, 1'b0, "BLTU - Max unsigned !< 0");
        run_test(32'd0, 32'hFFFFFFFF, 3'b110, 1'b1, 1'b1, "BLTU - 0 < Max unsigned");
        run_test(32'h80000000, 32'h7FFFFFFF, 3'b110, 1'b1, 1'b0, "BLTU - 0x80000000 !< 0x7FFFFFFF (unsigned)");
        run_test(32'h7FFFFFFF, 32'h80000000, 3'b110, 1'b1, 1'b1, "BLTU - 0x7FFFFFFF < 0x80000000 (unsigned)");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFE, 3'b110, 1'b1, 1'b0, "BLTU - Max !< Max-1");
        run_test(32'hFFFFFFFE, 32'hFFFFFFFF, 3'b110, 1'b1, 1'b1, "BLTU - Max-1 < Max");
        run_test(32'd0, 32'd0, 3'b110, 1'b1, 1'b0, "BLTU - 0 !< 0 (equal)");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b110, 1'b1, 1'b0, "BLTU - Max !< Max (equal)");

        // ============================================================
        // Test Group 7: BGEU (funct3=111) - Branch if Greater Than or Equal (Unsigned)
        // ============================================================
        $display("\n--- Test Group 7: BGEU Unsigned (funct3=111) ---");
        run_test(32'd10, 32'd5, 3'b111, 1'b1, 1'b1, "BGEU - 10 >= 5");
        run_test(32'd5, 32'd10, 3'b111, 1'b1, 1'b0, "BGEU - 5 !>= 10");
        run_test(32'd0, 32'hFFFFFFFF, 3'b111, 1'b1, 1'b0, "BGEU - 0 !>= Max unsigned");
        run_test(32'hFFFFFFFF, 32'd0, 3'b111, 1'b1, 1'b1, "BGEU - Max unsigned >= 0");
        run_test(32'h7FFFFFFF, 32'h80000000, 3'b111, 1'b1, 1'b0, "BGEU - 0x7FFFFFFF !>= 0x80000000 (unsigned)");
        run_test(32'h80000000, 32'h7FFFFFFF, 3'b111, 1'b1, 1'b1, "BGEU - 0x80000000 >= 0x7FFFFFFF (unsigned)");
        run_test(32'hFFFFFFFE, 32'hFFFFFFFF, 3'b111, 1'b1, 1'b0, "BGEU - Max-1 !>= Max");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFE, 3'b111, 1'b1, 1'b1, "BGEU - Max >= Max-1");
        run_test(32'd0, 32'd0, 3'b111, 1'b1, 1'b1, "BGEU - 0 >= 0 (equal)");
        run_test(32'hFFFFFFFF, 32'hFFFFFFFF, 3'b111, 1'b1, 1'b1, "BGEU - Max >= Max (equal)");

        // ============================================================
        // Test Group 8: Invalid funct3 (default case)
        // ============================================================
        $display("\n--- Test Group 8: Invalid funct3 (Default) ---");
        run_test(32'd0, 32'd0, 3'b010, 1'b1, 1'b0, "DEFAULT - funct3=010 (invalid)");
        run_test(32'd5, 32'd3, 3'b011, 1'b1, 1'b0, "DEFAULT - funct3=011 (invalid)");
        run_test(32'hFFFFFFFF, 32'h7FFFFFFF, 3'b000, 1'b1, 1'b0, "DEFAULT - funct3=000 with branch_control=1 but invalid");

        // ============================================================
        // Test Group 9: Edge cases with X/Z
        // ============================================================
        $display("\n--- Test Group 9: Edge Cases ---");
        run_test(32'hXXXXXXXX, 32'hXXXXXXXX, 3'b000, 1'b1, 1'bx, "EDGE - X inputs BEQ");
        run_test(32'hXXXXXXXX, 32'hXXXXXXXX, 3'b100, 1'b1, 1'bx, "EDGE - X inputs BLT");
        run_test(32'hZZZZZZZZ, 32'hZZZZZZZZ, 3'b001, 1'b1, 1'bx, "EDGE - Z inputs BNE");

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