module alu_control_tb;

    // Inputs
    logic [1:0] alu_operation;
    logic [31:0] instruction;

    // Output
    logic [3:0] alu_control_out;

    // Instantiate the Unit Under Test (UUT)
    alu_control uut (
        .alu_operation(alu_operation),
        .instruction(instruction),
        .alu_control_out(alu_control_out)
    );

    // Test tracking
    integer passed_tests = 0;
    integer failed_tests = 0;

    // Task to check output
    task check_output(input logic [3:0] expected, input string test_name);
        if (alu_control_out === expected) begin
            $display("PASS: %s - Expected: 4'b%b, Got: 4'b%b", test_name, expected, alu_control_out);
            passed_tests++;
        end else begin
            $display("FAIL: %s - Expected: 4'b%b, Got: 4'b%b", test_name, expected, alu_control_out);
            failed_tests++;
        end
    endtask

    // Task to set instruction fields for R-type (alu_operation=2'b10)
    task set_rtype_instruction(input logic [2:0] funct3, input logic funct7_30, input logic [4:0] rd, input logic [4:0] rs1, input logic [4:0] rs2);
        instruction = 32'b0;
        instruction[6:0]     = 7'b0110011; // R-type opcode
        instruction[14:12]   = funct3;
        instruction[11:7]    = rd;
        instruction[19:15]   = rs1;
        instruction[24:20]   = rs2;
        instruction[31:25]   = {1'b0, funct7_30, 5'b0}; // funct7[6]=0, funct7[5]=funct7_30, funct7[4:0]=0
    endtask

    // Task to set instruction fields for I-type (alu_operation=2'b11)
    task set_itype_instruction(input logic [2:0] funct3, input logic funct7_30, input logic [4:0] rd, input logic [4:0] rs1, input logic [11:0] imm);
        instruction = 32'b0;
        instruction[6:0]     = 7'b0010011; // I-type opcode (OP-IMM)
        instruction[14:12]   = funct3;
        instruction[11:7]    = rd;
        instruction[19:15]   = rs1;
        // For shift instructions (funct3=101), bit 30 (imm[10]) determines SRLI vs SRAI
        // For other instructions, funct7_30 is ignored
        if (funct3 == 3'b101) begin
            instruction[31:20] = {1'b0, funct7_30, 5'b0, imm[4:0]}; // imm[11:5] = {0, funct7_30, 5'b0}
        end else begin
            instruction[31:20] = imm;
        end
    endtask

    initial begin
        $display("============================================");
        $display("Starting ALU Control Testbench");
        $display("============================================\n");

        // Initialize inputs
        alu_operation = 2'b00;
        instruction = 32'b0;

        // Wait for initial settling
        #10;

        // ============================================================
        // Test Group 1: Memory Access Operations (alu_operation = 2'b00)
        // ============================================================
        $display("\n--- Test Group 1: Memory Access (alu_operation = 2'b00) ---");
        alu_operation = 2'b00;
        instruction = 32'h00000000; // Any instruction, should output ADD
        #5;
        check_output(4'b0000, "Memory Access - Default instruction");

        alu_operation = 2'b00;
        instruction = 32'h00108093; // Random instruction
        #5;
        check_output(4'b0000, "Memory Access - Random instruction (LB)");

        alu_operation = 2'b00;
        instruction = 32'h0010A023; // Random instruction
        #5;
        check_output(4'b0000, "Memory Access - Random instruction (SB)");

        // ============================================================
        // Test Group 2: Branching Operations (alu_operation = 2'b01)
        // ============================================================
        $display("\n--- Test Group 2: Branching (alu_operation = 2'b01) ---");
        alu_operation = 2'b01;
        instruction = 32'h00000000;
        #5;
        check_output(4'b0001, "Branching - Default instruction (SUB)");

        alu_operation = 2'b01;
        instruction = 32'hFE010CE3; // BEQ
        #5;
        check_output(4'b0001, "Branching - BEQ instruction");

        alu_operation = 2'b01;
        instruction = 32'hFE011CE3; // BNE
        #5;
        check_output(4'b0001, "Branching - BNE instruction");

        // ============================================================
        // Test Group 3: Arithmetic Operations (alu_operation = 2'b10)
        // ============================================================
        $display("\n--- Test Group 3: Arithmetic (alu_operation = 2'b10) ---");

        // ADD (funct3=000, funct7[5]=0)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b000, 1'b0, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b0000, "Arithmetic - ADD (funct3=000, funct7[5]=0)");

        // SUB (funct3=000, funct7[5]=1)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b000, 1'b1, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b0001, "Arithmetic - SUB (funct3=000, funct7[5]=1)");

        // SLL (funct3=001)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b001, 1'b0, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b0010, "Arithmetic - SLL (funct3=001)");

        // SLT (funct3=010)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b010, 1'b0, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b0011, "Arithmetic - SLT (funct3=010)");

        // SLTU (funct3=011)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b011, 1'b0, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b0100, "Arithmetic - SLTU (funct3=011)");

        // XOR (funct3=100)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b100, 1'b0, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b0101, "Arithmetic - XOR (funct3=100)");

        // SRL (funct3=101, funct7[5]=0)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b101, 1'b0, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b1000, "Arithmetic - SRL (funct3=101, funct7[5]=0)");

        // SRA (funct3=101, funct7[5]=1)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b101, 1'b1, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b1001, "Arithmetic - SRA (funct3=101, funct7[5]=1)");

        // OR (funct3=110)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b110, 1'b0, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b0110, "Arithmetic - OR (funct3=110)");

        // AND (funct3=111)
        alu_operation = 2'b10;
        set_rtype_instruction(3'b111, 1'b0, 5'd1, 5'd2, 5'd3);
        #5;
        check_output(4'b0111, "Arithmetic - AND (funct3=111)");

        // ============================================================
        // Test Group 4: Immediate Arithmetic Operations (alu_operation = 2'b11)
        // ============================================================
        $display("\n--- Test Group 4: Immediate Arithmetic (alu_operation = 2'b11) ---");

        // ADDI (funct3=000)
        alu_operation = 2'b11;
        set_itype_instruction(3'b000, 1'b0, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b0000, "Immediate - ADDI (funct3=000)");

        // SLLI (funct3=001)
        alu_operation = 2'b11;
        set_itype_instruction(3'b001, 1'b0, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b0010, "Immediate - SLLI (funct3=001)");

        // SLTI (funct3=010)
        alu_operation = 2'b11;
        set_itype_instruction(3'b010, 1'b0, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b0011, "Immediate - SLTI (funct3=010)");

        // SLTIU (funct3=011)
        alu_operation = 2'b11;
        set_itype_instruction(3'b011, 1'b0, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b0100, "Immediate - SLTIU (funct3=011)");

        // XORI (funct3=100)
        alu_operation = 2'b11;
        set_itype_instruction(3'b100, 1'b0, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b0101, "Immediate - XORI (funct3=100)");

        // SRLI (funct3=101, funct7[5]=0)
        alu_operation = 2'b11;
        set_itype_instruction(3'b101, 1'b0, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b1000, "Immediate - SRLI (funct3=101, funct7[5]=0)");

        // SRAI (funct3=101, funct7[5]=1)
        alu_operation = 2'b11;
        set_itype_instruction(3'b101, 1'b1, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b1001, "Immediate - SRAI (funct3=101, funct7[5]=1)");

        // ORI (funct3=110)
        alu_operation = 2'b11;
        set_itype_instruction(3'b110, 1'b0, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b0110, "Immediate - ORI (funct3=110)");

        // ANDI (funct3=111)
        alu_operation = 2'b11;
        set_itype_instruction(3'b111, 1'b0, 5'd1, 5'd2, 12'd0);
        #5;
        check_output(4'b0111, "Immediate - ANDI (funct3=111)");

        // ============================================================
        // Test Group 5: Default alu_operation
        // ============================================================
        $display("\n--- Test Group 5: Default alu_operation ---");
        alu_operation = 2'bXX; // Invalid (should default to 0000 in synthesis, but X propagation)
        instruction = 32'h00000000;
        #5;
        // Note: In simulation X will propagate, but default case handles it
        $display("INFO: Default alu_operation test (X propagation expected)");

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