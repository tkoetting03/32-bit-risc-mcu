module i_memory_tb;

    // Inputs
    logic [31:0] pc_in;

    // Output
    logic [31:0] instruction;

    // Instantiate the Unit Under Test (UUT)
    i_memory uut (
        .pc_in(pc_in),
        .instruction(instruction)
    );

    // Test tracking
    integer passed_tests = 0;
    integer failed_tests = 0;

    // Task to check output
    task check_output(input logic [31:0] expected, input string test_name);
        if (instruction === expected) begin
            $display("PASS: %s - Expected: 0x%h, Got: 0x%h", test_name, expected, instruction);
            passed_tests++;
        end else begin
            $display("FAIL: %s - Expected: 0x%h, Got: 0x%h", test_name, expected, instruction);
            failed_tests++;
        end
    endtask

    // Task to run a single test case
    task run_test(input logic [31:0] pc, input logic [31:0] exp, input string name);
        pc_in = pc;
        #5;
        check_output(exp, name);
    endtask

    // Direct ROM access for verification
    logic [31:0] rom_ref [0:255];

    initial begin
        $display("============================================");
        $display("Starting I-Memory Testbench");
        $display("============================================\n");

        // Initialize reference ROM
        for (int i = 0; i < 256; i++) begin
            rom_ref[i] = 32'b0;
        end

        // Initialize inputs
        pc_in = 32'b0;

        // Wait for initial settling
        #10;

        // ============================================================
        // Test Group 1: Basic reads (ROM initialized to zeros)
        // ============================================================
        $display("\n--- Test Group 1: Basic Reads (Zero Initialized ROM) ---");
        run_test(32'h00000000, 32'h00000000, "Read address 0x00000000 (index 0)");
        run_test(32'h00000004, 32'h00000000, "Read address 0x00000004 (index 1)");
        run_test(32'h00000008, 32'h00000000, "Read address 0x00000008 (index 2)");
        run_test(32'h0000000C, 32'h00000000, "Read address 0x0000000C (index 3)");
        run_test(32'h000003FC, 32'h00000000, "Read address 0x000003FC (index 255, last valid)");
        run_test(32'h00000400, 32'hXXXXXXXX, "Read address 0x00000400 (index 256, out of bounds -> X)");
        run_test(32'hFFFFFFFF, 32'hXXXXXXXX, "Read address 0xFFFFFFFF (index 0x3FFFFFFF, out of bounds -> X)");

        // ============================================================
        // Test Group 2: Word-aligned addressing (PC[1:0] ignored)
        // ============================================================
        $display("\n--- Test Group 2: Word-Aligned Addressing ---");
        // Since instruction = rom[pc_in[31:2]], the lower 2 bits of PC are ignored
        run_test(32'h00000000, 32'h00000000, "PC=0x00000000 (aligned)");
        run_test(32'h00000001, 32'h00000000, "PC=0x00000001 (same as 0x0)");
        run_test(32'h00000002, 32'h00000000, "PC=0x00000002 (same as 0x0)");
        run_test(32'h00000003, 32'h00000000, "PC=0x00000003 (same as 0x0)");
        run_test(32'h00000004, 32'h00000000, "PC=0x00000004 (word 1)");
        run_test(32'h00000005, 32'h00000000, "PC=0x00000005 (same as 0x4)");
        run_test(32'h00000006, 32'h00000000, "PC=0x00000006 (same as 0x4)");
        run_test(32'h00000007, 32'h00000000, "PC=0x00000007 (same as 0x4)");

        // ============================================================
        // Test Group 3: Sequential access pattern
        // ============================================================
        $display("\n--- Test Group 3: Sequential Access ---");
        for (int i = 0; i < 10; i++) begin
            logic [31:0] addr;
            addr = i * 4;
            run_test(addr, 32'h00000000, $sformatf("Sequential read word %0d (addr 0x%h)", i, addr));
        end

        // ============================================================
        // Test Group 4: Edge addresses
        // ============================================================
        $display("\n--- Test Group 4: Edge Addresses ---");
        run_test(32'h000003FC, 32'h00000000, "Last valid word (index 255)");
        run_test(32'h000003FD, 32'h00000000, "Last word + 1 byte (index 255)");
        run_test(32'h000003FE, 32'h00000000, "Last word + 2 bytes (index 255)");
        run_test(32'h000003FF, 32'h00000000, "Last word + 3 bytes (index 255)");
        run_test(32'h00000400, 32'hXXXXXXXX, "Word 256 (index 256, out of bounds -> X)");

        // ============================================================
        // Test Group 5: X/Z propagation
        // ============================================================
        $display("\n--- Test Group 5: X/Z Propagation ---");
        run_test(32'hXXXXXXXX, 32'hXXXXXXXX, "X input (index unknown -> X)");
        run_test(32'hZZZZZZZZ, 32'hXXXXXXXX, "Z input (index unknown -> X)");
        run_test(32'hXX000000, 32'hXXXXXXXX, "Partial X input (upper bits, index unknown -> X)");
        run_test(32'h000000XX, 32'hXXXXXXXX, "Partial X input (lower bits, index unknown -> X)");

        // ============================================================
        // Test Group 6: Rapid random access
        // ============================================================
        $display("\n--- Test Group 6: Rapid Random Access ---");
        // Addresses with pc_in[31:10] == 0 (valid indices 0-255)
        run_test(32'h00000000, 32'h00000000, "Random access 0x00000000 (index 0)");
        run_test(32'h00000010, 32'h00000000, "Random access 0x00000010 (index 4)");
        run_test(32'h00000020, 32'h00000000, "Random access 0x00000020 (index 8)");
        run_test(32'h00000030, 32'h00000000, "Random access 0x00000030 (index 12)");
        run_test(32'h00000040, 32'h00000000, "Random access 0x00000040 (index 16)");
        run_test(32'h00000100, 32'h00000000, "Random access 0x00000100 (index 64)");
        run_test(32'h00000200, 32'h00000000, "Random access 0x00000200 (index 128)");
        run_test(32'h00000300, 32'h00000000, "Random access 0x00000300 (index 192)");
        run_test(32'h000003FC, 32'h00000000, "Random access 0x000003FC (index 255)");
        // Addresses with pc_in[31:10] != 0 (out of bounds -> X)
        run_test(32'h10000000, 32'hXXXXXXXX, "Random access 0x10000000 (index 0x4000000, OOB -> X)");
        run_test(32'h80000000, 32'hXXXXXXXX, "Random access 0x80000000 (index 0x20000000, OOB -> X)");
        run_test(32'hFFFF0000, 32'hXXXXXXXX, "Random access 0xFFFF0000 (index 0x3FFFC000, OOB -> X)");
        run_test(32'hDEADBEEF, 32'hXXXXXXXX, "Random access 0xDEADBEEF (index 0x376AF3BB, OOB -> X)");
        run_test(32'hCAFEBABE, 32'hXXXXXXXX, "Random access 0xCAFEBABE (index 0x32BFAAEB, OOB -> X)");
        run_test(32'h12345678, 32'hXXXXXXXX, "Random access 0x12345678 (index 0x48D159E, OOB -> X)");
        run_test(32'hABCDEF00, 32'hXXXXXXXX, "Random access 0xABCDEF00 (index 0x2AF77BC0, OOB -> X)");

        // ============================================================
        // Test Group 7: Verify ROM size mapping (256 words = 1KB)
        // ============================================================
        $display("\n--- Test Group 7: ROM Size Mapping ---");
        // ROM indexed by pc_in[31:2] (30 bits), but only 256 entries (8 bits)
        // Only pc_in[9:2] are used for valid access; pc_in[31:10] must be 0
        run_test(32'h00000000, 32'h00000000, "Base address (index 0)");
        run_test(32'h00000400, 32'hXXXXXXXX, "Base + 1KB (index 256, OOB -> X)");
        run_test(32'h00000800, 32'hXXXXXXXX, "Base + 2KB (index 512, OOB -> X)");
        run_test(32'h00001000, 32'hXXXXXXXX, "Base + 4KB (index 1024, OOB -> X)");
        run_test(32'hFFFFFC00, 32'hXXXXXXXX, "High address (index 0x3FFFFFFF, OOB -> X)");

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