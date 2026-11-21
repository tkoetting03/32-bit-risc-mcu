module gpio_tb;

  // Parameters
  parameter int CLK_FREQ_HZ = 50_000_000;
  parameter real CLK_PERIOD_NS = 1_000_000_000.0 / CLK_FREQ_HZ;

  // Offset definitions (matching RTL)
  localparam logic [3:0] OFF_DATA_IN    = 4'b0000; // Read: synchronized input
  localparam logic [3:0] OFF_DATA_OUT   = 4'b0100; // R/W: data output register
  localparam logic [3:0] OFF_DIRECTION  = 4'b1000; // R/W: direction register (1=output)
  localparam logic [3:0] OFF_INTERRUPT  = 4'b1100; // R/W: interrupt enable register

  // Signals
  logic clk;
  logic reset;
  logic [31:0] data_in;
  logic [3:0] offset;
  logic write_enable;
  logic select;
  logic [31:0] data_out;
  logic interrupt_signal;
  wire [31:0] gpio_io;

  // Testbench internal signals
  int error_count;
  int test_count;
  
  // External drive signals - only drive pins that are inputs to DUT
  logic [31:0] ext_drive_val;
  logic [31:0] ext_drive_en;

  // DUT instantiation
  gpio dut (
    .clk            (clk),
    .reset          (reset),
    .data_in        (data_in),
    .offset         (offset),
    .write_enable   (write_enable),
    .select         (select),
    .data_out       (data_out),
    .interrupt_signal (interrupt_signal),
    .gpio_io        (gpio_io)
  );

  // Clock generation
  initial begin
    clk = 0;
    forever #(CLK_PERIOD_NS/2) clk = ~clk;
  end

  // External device simulation - drives only when enabled
  // Uses procedural drive to avoid continuous assignment conflicts
  genvar gi;
  generate
    for (gi = 0; gi < 32; gi++) begin : ext_drive_gen
      assign gpio_io[gi] = ext_drive_en[gi] ? ext_drive_val[gi] : 1'bz;
    end
  endgenerate

  // Task: Write register
  task automatic write_reg(input logic [3:0] off, input logic [31:0] val, input string name);
    begin
      @(negedge clk);
      select = 1'b1;
      write_enable = 1'b1;
      offset = off;
      data_in = val;
      @(negedge clk);
      select = 1'b0;
      write_enable = 1'b0;
      $display("WRITE: %s (off=0x%0h) = 0x%08h", name, off, val);
    end
  endtask

  // Task: Read register
  task automatic read_reg(input logic [3:0] off, input logic [31:0] expected, input string name);
    logic [31:0] actual;
    begin
      @(negedge clk);
      select = 1'b1;
      write_enable = 1'b0;
      offset = off;
      @(posedge clk);  // Combinational read
      actual = data_out;
      select = 1'b0;
      test_count++;
      if (actual === expected) begin
        $display("PASS: READ %s (off=0x%0h) = 0x%08h", name, off, actual);
      end else begin
        $display("FAIL: READ %s (off=0x%0h) - Expected: 0x%08h, Got: 0x%08h", name, off, expected, actual);
        error_count++;
      end
    end
  endtask

  // Task: Drive GPIO pins externally (simulate external device on input pins)
  task automatic drive_gpio(input logic [31:0] val, input logic [31:0] en);
    begin
      @(negedge clk);
      ext_drive_val = val;
      ext_drive_en = en;
      // Wait for 3 clock cycles for synchronizer (ext_sync -> in_sync -> sync_history)
      repeat (3) @(posedge clk);
    end
  endtask

  // Task: Check interrupt
  task automatic check_interrupt(input logic expected, input string name);
    begin
      @(posedge clk);
      test_count++;
      if (interrupt_signal === expected) begin
        $display("PASS: %s - interrupt = %b", name, interrupt_signal);
      end else begin
        $display("FAIL: %s - Expected interrupt = %b, Got: %b", name, expected, interrupt_signal);
        error_count++;
      end
    end
  endtask

  // Main test sequence
  initial begin
    // Initialize
    reset = 1'b1;
    select = 1'b0;
    write_enable = 1'b0;
    offset = 4'b0;
    data_in = 32'b0;
    ext_drive_val = 32'b0;
    ext_drive_en = 32'b0;
    error_count = 0;
    test_count = 0;

    $display("Starting GPIO tests...");

    // Reset sequence
    repeat (5) @(posedge clk);
    reset = 1'b0;
    repeat (5) @(posedge clk);

    // ==========================================
    // Test 1: Basic register read/write
    // ==========================================
    $display("\n--- Test Group 1: Register R/W ---");

    write_reg(OFF_DATA_OUT, 32'hDEADBEEF, "DATA_OUT");
    read_reg(OFF_DATA_OUT, 32'hDEADBEEF, "DATA_OUT");

    write_reg(OFF_DIRECTION, 32'h0000FFFF, "DIRECTION (lower 16 output)");
    read_reg(OFF_DIRECTION, 32'h0000FFFF, "DIRECTION");

    write_reg(OFF_INTERRUPT, 32'hFFFF0000, "INTERRUPT (upper 16 enabled)");
    read_reg(OFF_INTERRUPT, 32'hFFFF0000, "INTERRUPT");

    // ==========================================
    // Test 2: GPIO output functionality
    // ==========================================
    $display("\n--- Test Group 2: GPIO Output ---");

    // Set pins 0-7 as outputs
    write_reg(OFF_DIRECTION, 32'h000000FF, "DIRECTION (pins 0-7 output)");
    write_reg(OFF_DATA_OUT, 32'h000000AA, "DATA_OUT (0xAA on pins 0-7)");

    // Read back input should show driven values on output pins
    // Wait for synchronizer to capture DUT outputs
    // Upper 24 bits (8-31) are undriven inputs, will be 'z'
    repeat (3) @(posedge clk);
    read_reg(OFF_DATA_IN, 32'hzzzzzzAA, "DATA_IN (output pins)");

    // Change output value
    write_reg(OFF_DATA_OUT, 32'h00000055, "DATA_OUT (0x55 on pins 0-7)");
    repeat (3) @(posedge clk);
    read_reg(OFF_DATA_IN, 32'hzzzzzz55, "DATA_IN (updated)");

    // ==========================================
    // Test 3: GPIO input functionality
    // ==========================================
    $display("\n--- Test Group 3: GPIO Input ---");

    // Set pins 8-15 as inputs (direction=0)
    write_reg(OFF_DIRECTION, 32'h000000FF, "DIRECTION (pins 0-7 out, 8-15 in)");

    // Drive external values on input pins
    drive_gpio(32'h0000FF00, 32'h0000FF00);  // Drive 0xFF on pins 8-15

    // Read input register - should see external values on input pins
    // Upper 16 bits (16-31) are undriven inputs, will be 'z'
    read_reg(OFF_DATA_IN, 32'hzzzzFF55, "DATA_IN (external 0xFF on pins 8-15)");

    // Change external drive
    drive_gpio(32'h00000F00, 32'h0000FF00);  // Drive 0x0F on pins 8-15
    read_reg(OFF_DATA_IN, 32'hzzzz0F55, "DATA_IN (external 0x0F on pins 8-15)");

    // ==========================================
    // Test 4: Interrupt on rising edge
    // ==========================================
    $display("\n--- Test Group 4: Interrupt ---");

    // Configure pin 8 as input with interrupt enabled
    write_reg(OFF_DIRECTION, 32'h000000FF, "DIRECTION (pin 8 input)");
    write_reg(OFF_INTERRUPT, 32'h00000100, "INTERRUPT (pin 8 enabled)");

    // Drive pin 8 low initially
    drive_gpio(32'h00000000, 32'h00000100);  // Pin 8 = 0

    // Wait a bit
    repeat (5) @(posedge clk);

    // Check interrupt is low
    check_interrupt(1'b0, "Interrupt low initially");

    // Drive pin 8 high (rising edge)
    drive_gpio(32'h00000100, 32'h00000100);  // Pin 8 = 1

    // Check interrupt triggers
    check_interrupt(1'b1, "Interrupt on rising edge");

    // Interrupt should be single-cycle pulse, so next cycle should be low
    @(posedge clk);
    check_interrupt(1'b0, "Interrupt clears after pulse");

    // Drive high again - no new rising edge, no interrupt
    drive_gpio(32'h00000100, 32'h00000100);
    @(posedge clk);
    check_interrupt(1'b0, "No interrupt on sustained high");

    // Drive low then high again - new rising edge
    drive_gpio(32'h00000000, 32'h00000100);  // Pin 8 = 0
    repeat (3) @(posedge clk);
    drive_gpio(32'h00000100, 32'h00000100);  // Pin 8 = 1
    check_interrupt(1'b1, "Interrupt on second rising edge");

    @(posedge clk);
    check_interrupt(1'b0, "Interrupt clears again");

    // ==========================================
    // Test 5: Interrupt disabled - no interrupt
    // ==========================================
    $display("\n--- Test Group 5: Interrupt Disabled ---");

    // Disable interrupt on pin 8
    write_reg(OFF_INTERRUPT, 32'h00000000, "INTERRUPT (all disabled)");

    // Drive rising edge on pin 8
    drive_gpio(32'h00000000, 32'h00000100);
    repeat (3) @(posedge clk);
    drive_gpio(32'h00000100, 32'h00000100);
    check_interrupt(1'b0, "No interrupt when disabled");

    // ==========================================
    // Test 6: Interrupt on output pin - should not trigger
    // ==========================================
    $display("\n--- Test Group 6: Interrupt on Output Pin ---");

    // Set pin 8 as output with interrupt enabled
    write_reg(OFF_DIRECTION, 32'h000001FF, "DIRECTION (pin 8 output)");
    write_reg(OFF_INTERRUPT, 32'h00000100, "INTERRUPT (pin 8 enabled)");

    // Toggle output via data_out register
    write_reg(OFF_DATA_OUT, 32'h00000000, "DATA_OUT (pin 8 = 0)");
    repeat (3) @(posedge clk);
    write_reg(OFF_DATA_OUT, 32'h00000100, "DATA_OUT (pin 8 = 1)");
    @(posedge clk);
    check_interrupt(1'b0, "No interrupt on output pin rising edge");

    // ==========================================
    // Test 7: Multiple interrupts
    // ==========================================
    $display("\n--- Test Group 7: Multiple Interrupts ---");

    // Set pins 8, 9, 10 as inputs with interrupts
    write_reg(OFF_DIRECTION, 32'h000000FF, "DIRECTION (pins 8-10 input)");
    write_reg(OFF_INTERRUPT, 32'h00000700, "INTERRUPT (pins 8-10 enabled)");

    // Drive all low
    drive_gpio(32'h00000000, 32'h00000700);
    repeat (3) @(posedge clk);

    // Rising edge on pin 9 only
    drive_gpio(32'h00000200, 32'h00000700);
    check_interrupt(1'b1, "Interrupt on pin 9 rising edge");

    @(posedge clk);
    check_interrupt(1'b0, "Interrupt clears");

    // Rising edge on pins 8 and 10 simultaneously
    drive_gpio(32'h00000500, 32'h00000700);
    check_interrupt(1'b1, "Interrupt on pins 8,10 rising edge");

    @(posedge clk);
    check_interrupt(1'b0, "Interrupt clears");

    // ==========================================
    // Test 8: Reset behavior
    // ==========================================
    $display("\n--- Test Group 8: Reset ---");

    write_reg(OFF_DATA_OUT, 32'h12345678, "DATA_OUT");
    write_reg(OFF_DIRECTION, 32'hFFFFFFFF, "DIRECTION");
    write_reg(OFF_INTERRUPT, 32'hFFFFFFFF, "INTERRUPT");

    reset = 1'b1;
    repeat (3) @(posedge clk);
    reset = 1'b0;
    repeat (3) @(posedge clk);

    read_reg(OFF_DATA_OUT, 32'h00000000, "DATA_OUT after reset");
    read_reg(OFF_DIRECTION, 32'h00000000, "DIRECTION after reset");
    read_reg(OFF_INTERRUPT, 32'h00000000, "INTERRUPT after reset");
    check_interrupt(1'b0, "Interrupt after reset");

    // ==========================================
    // Test 9: Read without select - should return 0
    // ==========================================
    $display("\n--- Test Group 9: Read Without Select ---");

    @(negedge clk);
    select = 1'b0;
    write_enable = 1'b0;
    offset = OFF_DATA_OUT;
    @(posedge clk);
    test_count++;
    if (data_out === 32'h0) begin
      $display("PASS: READ without select returns 0");
    end else begin
      $display("FAIL: READ without select - Expected 0, Got: 0x%08h", data_out);
      error_count++;
    end

    // ==========================================
    // Test 10: Write without select - should be ignored
    // ==========================================
    $display("\n--- Test Group 10: Write Without Select ---");

    write_reg(OFF_DATA_OUT, 32'h11111111, "DATA_OUT (with select)");
    read_reg(OFF_DATA_OUT, 32'h11111111, "DATA_IN verify");

    @(negedge clk);
    select = 1'b0;
    write_enable = 1'b1;
    offset = OFF_DATA_OUT;
    data_in = 32'h22222222;
    @(negedge clk);
    write_enable = 1'b0;

    read_reg(OFF_DATA_OUT, 32'h11111111, "DATA_OUT unchanged after write w/o select");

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
    $dumpfile("gpio_tb.vcd");
    $dumpvars(0, gpio_tb);
  end

endmodule