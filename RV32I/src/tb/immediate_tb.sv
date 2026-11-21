module immediate_tb;

    // Inputs
    logic [31:0] instruction;

    // Output
    logic [31:0] immediate_out;

    // Instantiate the Unit Under Test (UUT)
    immediate uut (
        .instruction(instruction),
        .immediate_out(immediate_out)
    );

    // Test tracking
    integer passed_tests = 0;
    integer failed_tests = 0;

    // Task to check output
    task check_output(input logic [31:0] expected, input string test_name);
        if (immediate_out === expected) begin
            $display("PASS: %s - Expected: 0x%h, Got: 0x%h", test_name, expected, immediate_out);
            passed_tests++;
        end else begin
            $display("FAIL: %s - Expected: 0x%h, Got: 0x%h", test_name, expected, immediate_out);
            failed_tests++;
        end
    endtask

    // Task to run a single test case
    task run_test(input logic [31:0] instr, input logic [31:0] exp, input string name);
        instruction = instr;
        #5;
        check_output(exp, name);
    endtask

    // ============================================================
    // Helper functions to construct instructions
    // ============================================================
    
    // I-type: instruction[31:20] = imm[11:0], opcode in [6:0]
    function logic [31:0] make_itype(input logic [11:0] imm, input logic [6:0] opcode, 
                                      input logic [2:0] funct3, input logic [4:0] rd, input logic [4:0] rs1);
        logic [31:0] instr;
        instr[31:20] = imm;
        instr[19:15] = rs1;
        instr[14:12] = funct3;
        instr[11:7]  = rd;
        instr[6:0]   = opcode;
        return instr;
    endfunction

    // S-type: instruction[31:25] = imm[11:5], instruction[11:7] = imm[4:0]
    function logic [31:0] make_stype(input logic [11:0] imm, input logic [6:0] opcode,
                                      input logic [2:0] funct3, input logic [4:0] rs1, input logic [4:0] rs2);
        logic [31:0] instr;
        instr[31:25] = imm[11:5];
        instr[24:20] = rs2;
        instr[19:15] = rs1;
        instr[14:12] = funct3;
        instr[11:7]  = imm[4:0];
        instr[6:0]   = opcode;
        return instr;
    endfunction

    // B-type: instruction[31] = imm[12], instruction[7] = imm[11], instruction[30:25] = imm[10:5], instruction[11:8] = imm[4:1]
    function logic [31:0] make_btype(input logic [12:0] imm, input logic [6:0] opcode,
                                      input logic [2:0] funct3, input logic [4:0] rs1, input logic [4:0] rs2);
        logic [31:0] instr;
        instr[31]     = imm[12];
        instr[30:25]  = imm[10:5];
        instr[24:20]  = rs2;
        instr[19:15]  = rs1;
        instr[14:12]  = funct3;
        instr[11:8]   = imm[4:1];
        instr[7]      = imm[11];
        instr[6:0]    = opcode;
        return instr;
    endfunction

    // U-type: instruction[31:12] = imm[31:12]
    function logic [31:0] make_utype(input logic [31:0] imm, input logic [6:0] opcode, input logic [4:0] rd);
        logic [31:0] instr;
        instr[31:12] = imm[31:12];
        instr[11:7]  = rd;
        instr[6:0]   = opcode;
        return instr;
    endfunction

    // J-type: instruction[31] = imm[20], instruction[19:12] = imm[19:12], instruction[20] = imm[11], instruction[30:21] = imm[10:1]
    function logic [31:0] make_jtype(input logic [20:0] imm, input logic [6:0] opcode, input logic [4:0] rd);
        logic [31:0] instr;
        instr[31]     = imm[20];
        instr[30:21]  = imm[10:1];
        instr[20]     = imm[11];
        instr[19:12]  = imm[19:12];
        instr[11:7]   = rd;
        instr[6:0]    = opcode;
        return instr;
    endfunction

    initial begin
        $display("============================================");
        $display("Starting Immediate Generator Testbench");
        $display("============================================\n");

        // Initialize inputs
        instruction = 32'b0;

        // Wait for initial settling
        #10;

        // ============================================================
        // Test Group 1: I-type immediates (opcode 7'b0010011, 7'b0000011, 7'b1100111)
        // Format: imm[11:0] = instruction[31:20], sign-extended to 32 bits
        // ============================================================
        $display("\n--- Test Group 1: I-type Immediates (OP-IMM, LOAD, JALR) ---");

        // OP-IMM (7'b0010011) - ADDI, SLTI, etc.
        // ADDI x1, x2, 0x123: imm = 0x123
        run_test(make_itype(12'h123, 7'b0010011, 3'b000, 5'd1, 5'd2), 32'h00000123, "I-type: ADDI, imm=0x123 (positive)");
        // ADDI x1, x2, -0x123: imm = 0xEDD (12-bit 2's complement of -0x123 = 0x1000 - 0x123 = 0xEDD)
        run_test(make_itype(12'hEDD, 7'b0010011, 3'b000, 5'd1, 5'd2), 32'hFFFFFEDD, "I-type: ADDI, imm=-0x123 (negative)");
        // ADDI: imm = 0x7FF (max positive 12-bit)
        run_test(make_itype(12'h7FF, 7'b0010011, 3'b000, 5'd1, 5'd2), 32'h000007FF, "I-type: ADDI, imm=0x7FF (max positive)");
        // ADDI: imm = -0x800 (min negative 12-bit = 0x800)
        run_test(make_itype(12'h800, 7'b0010011, 3'b000, 5'd1, 5'd2), 32'hFFFFF800, "I-type: ADDI, imm=-0x800 (min negative)");

        // LOAD (7'b0000011) - LB, LH, LW, LBU, LHU
        // LW x1, 0x123(x2): imm = 0x123
        run_test(make_itype(12'h123, 7'b0000011, 3'b010, 5'd1, 5'd2), 32'h00000123, "I-type: LW, imm=0x123");
        // LW x1, -0x123(x2): imm = 0xEDD
        run_test(make_itype(12'hEDD, 7'b0000011, 3'b010, 5'd1, 5'd2), 32'hFFFFFEDD, "I-type: LW, imm=-0x123");

        // JALR (7'b1100111) - JALR x1, x2, 0x123
        run_test(make_itype(12'h123, 7'b1100111, 3'b000, 5'd1, 5'd2), 32'h00000123, "I-type: JALR, imm=0x123");
        run_test(make_itype(12'hEDD, 7'b1100111, 3'b000, 5'd1, 5'd2), 32'hFFFFFEDD, "I-type: JALR, imm=-0x123");

        // ============================================================
        // Test Group 2: S-type immediates (opcode 7'b0100011)
        // Format: imm[11:5] = instruction[31:25], imm[4:0] = instruction[11:7], sign-extended
        // ============================================================
        $display("\n--- Test Group 2: S-type Immediates (STORE) ---");

        // SB x1, 0x123(x2): imm = 0x123 -> imm[11:5]=0x08, imm[4:0]=0x23
        run_test(make_stype(12'h123, 7'b0100011, 3'b000, 5'd2, 5'd1), 32'h00000123, "S-type: SB, imm=0x123 (positive)");
        // SB x1, -0x123(x2): imm = 0xEDD (12-bit), imm[11:5]=0x76, imm[4:0]=0x1D
        run_test(make_stype(12'hEDD, 7'b0100011, 3'b000, 5'd2, 5'd1), 32'hFFFFFEDD, "S-type: SB, imm=-0x123 (negative)");
        // SW: imm = 0x7FF (max positive)
        run_test(make_stype(12'h7FF, 7'b0100011, 3'b010, 5'd2, 5'd1), 32'h000007FF, "S-type: SW, imm=0x7FF (max positive)");
        // SW: imm = -0x800 (min negative = 0x800)
        run_test(make_stype(12'h800, 7'b0100011, 3'b010, 5'd2, 5'd1), 32'hFFFFF800, "S-type: SW, imm=-0x800 (min negative)");
        // SH: imm = 0x555
        run_test(make_stype(12'h555, 7'b0100011, 3'b001, 5'd2, 5'd1), 32'h00000555, "S-type: SH, imm=0x555");

        // ============================================================
        // Test Group 3: B-type immediates (opcode 7'b1100011)
        // Format: imm[12|10:5|4:1|11] = {instruction[31], instruction[7], instruction[30:25], instruction[11:8], 1'b0}
        // Note: B-type immediate is shifted left by 1 (LSB is always 0)
        // 13-bit signed range: -4096 to +4094 (even only)
        // ============================================================
        $display("\n--- Test Group 3: B-type Immediates (BRANCH) ---");

        // BEQ: offset = +0x100 (256 bytes forward)
        // imm = 0x100 (13-bit)
        run_test(make_btype(13'h100, 7'b1100011, 3'b000, 5'd1, 5'd2), 32'h00000100, "B-type: BEQ, offset=+0x100");

        // BEQ: offset = -0x100 (256 bytes backward)
        // -0x100 in 13-bit 2's complement = 0x1F00. 32-bit representation = 0xFFFFFF00
        run_test(make_btype(13'h1F00, 7'b1100011, 3'b000, 5'd1, 5'd2), 32'hFFFFFF00, "B-type: BEQ, offset=-0x100");

        // BLT: offset = +0x200 (512 bytes forward)
        run_test(make_btype(13'h200, 7'b1100011, 3'b100, 5'd1, 5'd2), 32'h00000200, "B-type: BLT, offset=+0x200");

        // BGE: offset = -0x200
        // -0x200 = 0x1E00 (13-bit)
        run_test(make_btype(13'h1E00, 7'b1100011, 3'b101, 5'd1, 5'd2), 32'hFFFFFE00, "B-type: BGE, offset=-0x200");

        // Max forward branch (+4094 = 0xFFE)
        run_test(make_btype(13'hFFE, 7'b1100011, 3'b000, 5'd1, 5'd2), 32'h00000FFE, "B-type: Max forward offset=+0xFFE");

        // Max backward branch (-4096 = 0x1000 in 13-bit 2's complement)
        run_test(make_btype(13'h1000, 7'b1100011, 3'b000, 5'd1, 5'd2), 32'hFFFFF000, "B-type: Max backward offset=-0x1000");

        // ============================================================
        // Test Group 4: U-type immediates (opcode 7'b0110111)
        // Format: imm[31:12] = instruction[31:12], imm[11:0] = 0
        // ============================================================
        $display("\n--- Test Group 4: U-type Immediates (LUI, AUIPC) ---");

        // LUI x1, 0x12345 -> imm = 0x12345000
        run_test(make_utype(32'h12345000, 7'b0110111, 5'd1), 32'h12345000, "U-type: LUI, imm=0x12345000");
        // LUI x1, 0xABCDE -> imm = 0xABCDE000
        run_test(make_utype(32'hABCDE000, 7'b0110111, 5'd1), 32'hABCDE000, "U-type: LUI, imm=0xABCDE000");
        // LUI x1, 0x00001 -> imm = 0x00001000
        run_test(make_utype(32'h00001000, 7'b0110111, 5'd1), 32'h00001000, "U-type: LUI, imm=0x00001000");
        // LUI x1, 0xFFFFF -> imm = 0xFFFFF000
        run_test(make_utype(32'hFFFFF000, 7'b0110111, 5'd1), 32'hFFFFF000, "U-type: LUI, imm=0xFFFFF000");
        // AUIPC x1, 0x12345 -> opcode 7'b0010111 not handled by module, returns 0
        run_test(make_utype(32'h12345000, 7'b0010111, 5'd1), 32'h00000000, "U-type: AUIPC, opcode not handled -> 0");

        // ============================================================
        // Test Group 5: J-type immediates (opcode 7'b1101111)
        // Format: imm[20|10:1|11|19:12] = {instruction[31], instruction[19:12], instruction[20], instruction[30:21], 1'b0}
        // Note: J-type immediate is shifted left by 1 (LSB is always 0)
        // ============================================================
        $display("\n--- Test Group 5: J-type Immediates (JAL) ---");

        // JAL: offset = +0x1000 (4KB forward)
        // imm = 0x1000 (21-bit), imm[20]=0, imm[19:12]=0x00, imm[11]=0, imm[10:1]=0x800
        run_test(make_jtype(21'h1000, 7'b1101111, 5'd1), 32'h00001000, "J-type: JAL, offset=+0x1000");

        // JAL: offset = -0x1000 (4KB backward)
        // -0x1000 in 21-bit 2's complement = 0x1FF000
        run_test(make_jtype(21'h1FF000, 7'b1101111, 5'd1), 32'hFFFFF000, "J-type: JAL, offset=-0x1000");

        // JAL: offset = +0x80000 (512KB forward, max positive 21-bit = 0xFFFFE)
        run_test(make_jtype(21'h080000, 7'b1101111, 5'd1), 32'h00080000, "J-type: JAL, offset=+0x80000");

        // JAL: offset = -0x80000 (512KB backward)
        run_test(make_jtype(21'h180000, 7'b1101111, 5'd1), 32'hFFF80000, "J-type: JAL, offset=-0x80000");

        // JAL: offset = +0x12344 (even, 2-byte aligned)
        run_test(make_jtype(21'h12344, 7'b1101111, 5'd1), 32'h00012344, "J-type: JAL, offset=+0x12344");

        // ============================================================
        // Test Group 6: Invalid/Unknown opcodes (default case)
        // ============================================================
        $display("\n--- Test Group 6: Invalid/Unknown Opcodes ---");

        run_test(32'h00000000, 32'h00000000, "DEFAULT: opcode=0x00");
        run_test(32'h00000013, 32'h00000000, "DEFAULT: opcode=0x03 (invalid)");
        run_test(32'h00000023, 32'h00000000, "DEFAULT: opcode=0x03 (invalid)");
        run_test(32'h00000033, 32'h00000000, "DEFAULT: opcode=0x03 (R-type, not handled)");
        run_test(32'hFFFFFFFF, 32'h00000000, "DEFAULT: all bits 1");

        // ============================================================
        // Test Group 7: Edge cases and sign extension verification
        // ============================================================
        $display("\n--- Test Group 7: Edge Cases & Sign Extension ---");

        // I-type sign extension boundary
        run_test(make_itype(12'h7FF, 7'b0010011, 3'b000, 5'd1, 5'd2), 32'h000007FF, "I-type: Max positive imm (0x7FF)");
        run_test(make_itype(12'h800, 7'b0010011, 3'b000, 5'd1, 5'd2), 32'hFFFFF800, "I-type: Min negative imm (0x800)");

        // S-type sign extension boundary
        run_test(make_stype(12'h7FF, 7'b0100011, 3'b010, 5'd2, 5'd1), 32'h000007FF, "S-type: Max positive imm (0x7FF)");
        run_test(make_stype(12'h800, 7'b0100011, 3'b010, 5'd2, 5'd1), 32'hFFFFF800, "S-type: Min negative imm (0x800)");

        // B-type offset boundary
        // Max forward: +4094 = 0xFFE (13-bit max positive)
        run_test(make_btype(13'hFFE, 7'b1100011, 3'b000, 5'd1, 5'd2), 32'h00000FFE, "B-type: Max forward offset (+4094)");
        // Max backward: -4096 = 0x1000 in 13-bit 2's complement
        run_test(make_btype(13'h1000, 7'b1100011, 3'b000, 5'd1, 5'd2), 32'hFFFFF000, "B-type: Max backward offset (-4096)");

        // U-type upper 20 bits
        run_test(make_utype(32'h00000000, 7'b0110111, 5'd1), 32'h00000000, "U-type: Zero immediate");
        run_test(make_utype(32'hFFFFF000, 7'b0110111, 5'd1), 32'hFFFFF000, "U-type: All ones in upper 20 bits");

        // J-type offset boundary (21-bit signed, shifted by 1)
        // Max forward: +0xFFFFE (1,048,574 bytes)
        run_test(make_jtype(21'hFFFFE, 7'b1101111, 5'd1), 32'h000FFFFE, "J-type: Max forward offset (+1MB-2)");
        // Max backward: -0x100000 (-1,048,576 bytes) = 0x100000 in 21-bit 2's complement
        run_test(make_jtype(21'h100000, 7'b1101111, 5'd1), 32'hFFF00000, "J-type: Max backward offset (-1MB)");

        // ============================================================
        // Test Group 8: X/Z propagation
        // Note: Module uses case(opcode) which goes to default for X/Z, returning 0
        // ============================================================
        $display("\n--- Test Group 8: X/Z Propagation ---");

        run_test(32'hXXXXXXXX, 32'h00000000, "EDGE: X input (default case -> 0)");
        run_test(32'hZZZZZZZZ, 32'h00000000, "EDGE: Z input (default case -> 0)");
        run_test(32'hXX000013, 32'hXXXXXXX0, "EDGE: Partial X input (upper bits, opcode=0x13 -> I-type, imm=X, LSB=0)");
        run_test(32'h000000XX, 32'h00000000, "EDGE: Partial X input (lower bits/opcode unknown -> default -> 0)");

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