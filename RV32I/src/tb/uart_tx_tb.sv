module uart_tx_tb;

  // Parameters
  parameter int BAUD_CLK_BIT = 868;
  parameter int CLK_FREQ_HZ = 50_000_000;
  parameter int BAUD_RATE = CLK_FREQ_HZ / BAUD_CLK_BIT;
  parameter real CLK_PERIOD_NS = 1_000_000_000.0 / CLK_FREQ_HZ;

  // Signals
  logic clk;
  logic reset;
  logic start_tx;
  logic [7:0] data_in;
  logic transfer;
  logic finished;

  // Testbench internal signals
  int error_count;
  int test_count;
  logic [9:0] expected_frame;  // start(1) + data(8) + stop(1)
  logic [9:0] captured_frame;
  int bit_index;
  logic capturing;
  int cycles_per_bit;
  int cycle_count;

  // DUT instantiation
  uart_tx #(
    .baud_clk_bit(BAUD_CLK_BIT)
  ) dut (
    .clk      (clk),
    .start_tx (start_tx),
    .reset    (reset),
    .data_in  (data_in),
    .transfer (transfer),
    .finished (finished)
  );

  // Clock generation
  initial begin
    clk = 0;
    forever #(CLK_PERIOD_NS/2) clk = ~clk;
  end

  // Receiver/capture process - captures the transfer line during transmission
  initial begin
    bit_index = 0;
    capturing = 1'b0;
    cycles_per_bit = BAUD_CLK_BIT;
    cycle_count = 0;
    captured_frame = 10'h3FF; // All 1s (idle)

    forever begin
      @(posedge clk);
      
      // Detect start of transmission (falling edge on transfer)
      if (!capturing && transfer == 1'b0) begin
        capturing = 1'b1;
        bit_index = 0;
        cycle_count = 0;
        captured_frame = 10'h000;
        $display("Time %0t: Capture started", $time);
      end
      
      if (capturing) begin
        cycle_count++;
        if (cycle_count >= cycles_per_bit) begin
          cycle_count = 0;
          captured_frame[bit_index] = transfer;
          bit_index++;
          if (bit_index >= 10) begin
            capturing = 1'b0;
            $display("Time %0t: Capture complete, frame=0x%03h", $time, captured_frame);
          end
        end
      end
    end
  end

  // Task: Send a byte and verify the frame
  task automatic send_and_verify(input logic [7:0] byte_data, input string test_name);
    logic [9:0] expected;
    begin
      // Build expected frame: start(0) + 8 data bits (LSB first) + stop(1)
      expected = {1'b1, byte_data, 1'b0}; // stop, data[7:0], start
      
      // Wait for idle
      while (dut.state != dut.idle) @(posedge clk);
      
      // Send byte
      @(negedge clk);
      data_in = byte_data;
      start_tx = 1'b1;
      @(negedge clk);
      start_tx = 1'b0;
      
      // Wait for finished
      while (!finished) @(posedge clk);
      @(posedge clk); // One more cycle for frame to complete
      
      // Verify
      test_count++;
      if (captured_frame === expected) begin
        $display("PASS: %s - Expected: 0x%03h, Got: 0x%03h", test_name, expected, captured_frame);
      end else begin
        $display("FAIL: %s - Expected: 0x%03h, Got: 0x%03h", test_name, expected, captured_frame);
        $display("       Expected bits: start=%b, data=%b, stop=%b", expected[0], expected[8:1], expected[9]);
        $display("       Got bits:      start=%b, data=%b, stop=%b", captured_frame[0], captured_frame[8:1], captured_frame[9]);
        error_count++;
      end
    end
  endtask

  // Main test sequence
  initial begin
    // Initialize
    start_tx = 1'b0;
    data_in = 8'h00;
    reset = 1'b1;
    error_count = 0;
    test_count = 0;

    // Reset sequence
    repeat (5) @(posedge clk);
    reset = 1'b0;
    repeat (5) @(posedge clk);

    $display("Starting UART TX tests (CLK=%0d Hz, BAUD=%0d, BAUD_CLK_BIT=%0d)...", CLK_FREQ_HZ, BAUD_RATE, BAUD_CLK_BIT);

    // Test 1: Basic byte transmission (0x55 = 0b01010101)
    send_and_verify(8'h55, "Test 1: Basic byte 0x55");

    // Test 2: Another pattern (0xAA = 0b10101010)
    send_and_verify(8'hAA, "Test 2: Basic byte 0xAA");

    // Test 3: All zeros
    send_and_verify(8'h00, "Test 3: All zeros 0x00");

    // Test 4: All ones
    send_and_verify(8'hFF, "Test 4: All ones 0xFF");

    // Test 5: Walking 1 pattern
    send_and_verify(8'h01, "Test 5: Value 0x01");
    send_and_verify(8'h02, "Test 6: Value 0x02");
    send_and_verify(8'h04, "Test 7: Value 0x04");
    send_and_verify(8'h08, "Test 8: Value 0x08");
    send_and_verify(8'h10, "Test 9: Value 0x10");
    send_and_verify(8'h20, "Test 10: Value 0x20");
    send_and_verify(8'h40, "Test 11: Value 0x40");
    send_and_verify(8'h80, "Test 12: Value 0x80");

    // Test 13: Back-to-back bytes
    send_and_verify(8'h33, "Test 13a: Back-to-back 0x33");
    send_and_verify(8'hCC, "Test 13b: Back-to-back 0xCC");

    // Test 14: Random data pattern
    send_and_verify(8'hA5, "Test 14: Random pattern 0xA5");
    send_and_verify(8'h5A, "Test 15: Random pattern 0x5A");

    // Test 15: Verify line returns to idle (high) after transmission
    repeat (10) @(posedge clk);
    test_count++;
    if (transfer === 1'b1) begin
      $display("PASS: Test 16 - Line returns to idle (high) after transmission");
    end else begin
      $display("FAIL: Test 16 - Line should be high (idle), got %b", transfer);
      error_count++;
    end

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

  // Timeout watchdog
  initial begin
    #(20_000_000); // 20ms timeout
    $display("ERROR: Simulation timeout!");
    $finish;
  end

  // Optional: Waveform dumping
  initial begin
    $dumpfile("uart_tx_tb.vcd");
    $dumpvars(0, uart_tx_tb);
  end

endmodule