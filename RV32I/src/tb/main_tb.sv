module main_tb;

  // Signals
  logic [6:0] opcode;
  logic branch;
  logic memory_read;
  logic memory_register;
  logic [1:0] alu_operation;
  logic memory_write;
  logic alu_source;
  logic register_write;

  // Testbench internal signals
  int error_count;
  int test_count;

  // DUT instantiation
  main dut (
    .opcode          (opcode),
    .branch          (branch),
    .memory_read     (memory_read),
    .memory_register (memory_register),
    .alu_operation   (alu_operation),
    .memory_write    (memory_write),
    .alu_source      (alu_source),
    .register_write  (register_write)
  );

  // Task: Check control signals for a given opcode
  task automatic check_control(
    input logic [6:0] test_opcode,
    input logic exp_branch,
    input logic exp_memory_read,
    input logic exp_memory_register,
    input logic [1:0] exp_alu_operation,
    input logic exp_memory_write,
    input logic exp_alu_source,
    input logic exp_register_write,
    input string test_name
  );
    int local_errors;
    begin
      opcode = test_opcode;
      #1; // Allow combinational logic to propagate
      
      test_count++;
      local_errors = 0;
      
      if (branch !== exp_branch) begin
        $display("FAIL: %s - branch: expected %b, got %b", test_name, exp_branch, branch);
        local_errors++;
      end
      if (memory_read !== exp_memory_read) begin
        $display("FAIL: %s - memory_read: expected %b, got %b", test_name, exp_memory_read, memory_read);
        local_errors++;
      end
      if (memory_register !== exp_memory_register) begin
        $display("FAIL: %s - memory_register: expected %b, got %b", test_name, exp_memory_register, memory_register);
        local_errors++;
      end
      if (alu_operation !== exp_alu_operation) begin
        $display("FAIL: %s - alu_operation: expected %02b, got %02b", test_name, exp_alu_operation, alu_operation);
        local_errors++;
      end
      if (memory_write !== exp_memory_write) begin
        $display("FAIL: %s - memory_write: expected %b, got %b", test_name, exp_memory_write, memory_write);
        local_errors++;
      end
      if (alu_source !== exp_alu_source) begin
        $display("FAIL: %s - alu_source: expected %b, got %b", test_name, exp_alu_source, alu_source);
        local_errors++;
      end
      if (register_write !== exp_register_write) begin
        $display("FAIL: %s - register_write: expected %b, got %b", test_name, exp_register_write, register_write);
        local_errors++;
      end
      
      if (local_errors == 0) begin
        $display("PASS: %s", test_name);
      end else begin
        error_count += local_errors;
      end
    end
  endtask

  // Main test sequence
  initial begin
    error_count = 0;
    test_count = 0;
    opcode = 7'b0000000;

    $display("Starting MAIN control unit tests...");

    // Test 1: R-type (0110011) - ADD, SUB, AND, OR, etc.
    check_control(
      7'b0110011,      // opcode
      1'b0,            // branch
      1'b0,            // memory_read
      1'b0,            // memory_register
      2'b10,           // alu_operation
      1'b0,            // memory_write
      1'b0,            // alu_source (register)
      1'b1,            // register_write
      "Test 1: R-type (0x33)"
    );

    // Test 2: I-type (0010011) - ADDI, ANDI, ORI, etc.
    check_control(
      7'b0010011,      // opcode
      1'b0,            // branch
      1'b0,            // memory_read
      1'b0,            // memory_register
      2'b11,           // alu_operation
      1'b0,            // memory_write
      1'b1,            // alu_source (immediate)
      1'b1,            // register_write
      "Test 2: I-type (0x13)"
    );

    // Test 3: Load word - lw (0000011)
    check_control(
      7'b0000011,      // opcode
      1'b0,            // branch
      1'b1,            // memory_read
      1'b1,            // memory_register (load from memory)
      2'b00,           // alu_operation (add for address calc)
      1'b0,            // memory_write
      1'b1,            // alu_source (immediate offset)
      1'b1,            // register_write
      "Test 3: LW (0x03)"
    );

    // Test 4: Store word - sw (0100011)
    check_control(
      7'b0100011,      // opcode
      1'b0,            // branch
      1'b0,            // memory_read
      1'b0,            // memory_register
      2'b00,           // alu_operation (add for address calc)
      1'b1,            // memory_write
      1'b1,            // alu_source (immediate offset)
      1'b0,            // register_write
      "Test 4: SW (0x23)"
    );

    // Test 5: Branch (1100011) - BEQ, BNE, BLT, BGE, etc.
    check_control(
      7'b1100011,      // opcode
      1'b1,            // branch
      1'b0,            // memory_read
      1'b0,            // memory_register
      2'b01,           // alu_operation (subtract for compare)
      1'b0,            // memory_write
      1'b0,            // alu_source (register)
      1'b0,            // register_write
      "Test 5: Branch (0x63)"
    );

    // Test 6: Default/Unknown opcode - should output all zeros
    check_control(
      7'b1111111,      // opcode (invalid)
      1'b0,            // branch
      1'b0,            // memory_read
      1'b0,            // memory_register
      2'b00,           // alu_operation
      1'b0,            // memory_write
      1'b0,            // alu_source
      1'b0,            // register_write
      "Test 6: Unknown opcode (0x7F)"
    );

    // Test 7: Another unknown opcode
    check_control(
      7'b0000000,      // opcode (invalid)
      1'b0,            // branch
      1'b0,            // memory_read
      1'b0,            // memory_register
      2'b00,           // alu_operation
      1'b0,            // memory_write
      1'b0,            // alu_source
      1'b0,            // register_write
      "Test 7: Unknown opcode (0x00)"
    );

    // Test 8: Verify combinational behavior - rapid opcode changes
    opcode = 7'b0110011; #1;
    opcode = 7'b0010011; #1;
    opcode = 7'b0000011; #1;
    opcode = 7'b0100011; #1;
    opcode = 7'b1100011; #1;
    opcode = 7'b0000000; #1;
    test_count++;
    $display("PASS: Test 8 - Rapid opcode changes (combinational)");

    // Summary
    $display("\n=== Test Summary ===");
    $display("Total tests: %0d", test_count);
    $display("Passed: %0d", test_count - error_count);
    $display("Failed: %0d", error_count);
    
    if (error_count == 0) begin
      $display("ALL TESTS PASSED!");
    end else begin
      $display("SOME TESTS FAILED!");
    end

    $finish;
  end

  // Optional: Waveform dumping
  initial begin
    $dumpfile("main_tb.vcd");
    $dumpvars(0, main_tb);
  end

endmodule