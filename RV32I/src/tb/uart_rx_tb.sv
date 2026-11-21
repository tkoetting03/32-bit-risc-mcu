module uart_rx_tb;

  // Parameters
  parameter int BAUD_CLK_BIT = 868;
  parameter int CLK_FREQ_HZ = 50_000_000;
  parameter int BAUD_RATE = CLK_FREQ_HZ / BAUD_CLK_BIT;
  parameter real CLK_PERIOD_NS = 1_000_000_000.0 / CLK_FREQ_HZ;

  // Signals
  logic clk;
  logic reset;
  logic received;
  logic [7:0] data_out;
  logic finished;

  // Testbench internal signals
  int error_count;
  int test_count;
  logic [7:0] expected_data_queue [$];
  logic [7:0] tx_byte_queue [$];
  
  // Transmitter state
  logic tx_active;
  logic [7:0] current_tx_byte;
  int tx_bit_index;
  int tx_cycle_count;
  parameter int TX_CYCLES_PER_BIT = BAUD_CLK_BIT;

  // DUT instantiation
  uart_rx #(
    .baud_clk_bit(BAUD_CLK_BIT)
  ) dut (
    .clk      (clk),
    .reset    (reset),
    .received (received),
    .data_out (data_out),
    .finished (finished)
  );

  // Clock generation
  initial begin
    clk = 0;
    forever #(CLK_PERIOD_NS/2) clk = ~clk;
  end

  // UART Transmitter process - drives the received line continuously
  initial begin
    received = 1'b1;  // Idle line is high
    tx_active = 1'b0;
    tx_bit_index = 0;
    tx_cycle_count = 0;
    current_tx_byte = 8'h00;
    forever begin
      @(negedge clk); // Drive on negedge to avoid race with posedge sampling
      if (!tx_active && tx_byte_queue.size() > 0) begin
        // Start next byte
        current_tx_byte = tx_byte_queue.pop_front();
        tx_bit_index = 0;
        tx_cycle_count = 0;
        tx_active = 1'b1;
        // Drive start bit immediately
        received = 1'b0;
      end
      else if (tx_active) begin
        tx_cycle_count++;
        if (tx_cycle_count >= TX_CYCLES_PER_BIT) begin
          tx_cycle_count = 0;
          tx_bit_index++;
          case (tx_bit_index)
            1, 2, 3, 4, 5, 6, 7, 8: begin // 8 data bits (LSB first)
              received = current_tx_byte[tx_bit_index - 1];
            end
            9: begin // Stop bit
              received = 1'b1;
            end
            10: begin // Done - return to idle
              received = 1'b1;
              tx_active = 1'b0;
              tx_bit_index = 0;
            end
          endcase
        end
      end
    end
  end

  // Task to queue a byte for transmission
  task automatic queue_byte(input logic [7:0] byte_data);
    begin
      tx_byte_queue.push_back(byte_data);
      expected_data_queue.push_back(byte_data);
    end
  endtask

  // Receiver checker process - checks finished and validates data
  initial begin
    logic [7:0] expected;
    forever begin
      @(posedge clk);
      if (finished) begin
        if (expected_data_queue.size() > 0) begin
          expected = expected_data_queue.pop_front();
          test_count++;
          if (data_out === expected) begin
            $display("PASS: Test %0d - Expected: 0x%02h, Got: 0x%02h", test_count, expected, data_out);
          end else begin
            $display("FAIL: Test %0d - Expected: 0x%02h, Got: 0x%02h", test_count, expected, data_out);
            error_count++;
          end
        end else begin
          $display("UNEXPECTED: finished=1 with no expected data, data_out=0x%02h", data_out);
          error_count++;
        end
      end
    end
  end

  // Main test sequence
  initial begin
    // Initialize
    reset = 1'b1;
    error_count = 0;
    test_count = 0;

    // Reset sequence
    repeat (5) @(posedge clk);
    reset = 1'b0;
    repeat (5) @(posedge clk);

    $display("Starting UART RX tests (CLK=%0d Hz, BAUD=%0d, BAUD_CLK_BIT=%0d)...", CLK_FREQ_HZ, BAUD_RATE, BAUD_CLK_BIT);

    // Test 1: Basic byte reception (0x55 = 0b01010101)
    queue_byte(8'h55);

    // Test 2: Another pattern (0xAA = 0b10101010)
    queue_byte(8'hAA);

    // Test 3: All zeros
    queue_byte(8'h00);

    // Test 4: All ones
    queue_byte(8'hFF);

    // Test 5: Walking 1 pattern
    queue_byte(8'h01);
    queue_byte(8'h02);
    queue_byte(8'h04);
    queue_byte(8'h08);
    queue_byte(8'h10);
    queue_byte(8'h20);
    queue_byte(8'h40);
    queue_byte(8'h80);

    // Test 6: Back-to-back bytes
    queue_byte(8'h33);
    queue_byte(8'hCC);

    // Test 7: Random data pattern
    queue_byte(8'hA5);
    queue_byte(8'h5A);

    // Wait for all bytes to be received
    while (expected_data_queue.size() > 0) @(posedge clk);

    // Extra time for last byte to complete
    repeat (1000) @(posedge clk);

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
    $dumpfile("uart_rx_tb.vcd");
    $dumpvars(0, uart_rx_tb);
  end

endmodule