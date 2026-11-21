`timescale 1ns / 1ps

module sram_control_tb;

    // Clock and reset
    logic clk;
    logic reset;

    // Controller interface
    logic memory_req;
    logic memory_write;
    logic [17:0] memory_addr;
    logic [31:0] data_in;

    logic [31:0] data_out;
    logic [17:0] sram_addr;
    logic finished;
    logic select;
    logic output_enable;
    logic write_enable;

    // Bidirectional SRAM data bus
    wire [31:0] sram_dp;
    logic [31:0] sram_dp_drive;
    logic sram_dp_oe;

    // SRAM memory model
    logic [31:0] sram_memory [0:262143]; // 256K x 32-bit (18-bit address)

    // Drive sram_dp when SRAM outputs (during read), otherwise high-Z
    assign sram_dp = sram_dp_oe ? sram_dp_drive : 32'bz;

    // Instantiate the SRAM controller
    sram_controller dut (
        .clk(clk),
        .reset(reset),
        .memory_req(memory_req),
        .memory_write(memory_write),
        .memory_addr(memory_addr),
        .data_in(data_in),
        .data_out(data_out),
        .sram_addr(sram_addr),
        .finished(finished),
        .select(select),
        .output_enable(output_enable),
        .write_enable(write_enable),
        .sram_dp(sram_dp)
    );

    // Clock generation: 50MHz (20ns period)
    initial clk = 0;
    always #10 clk = ~clk;

    // Test variables
    integer i;
    logic [31:0] test_data;
    logic [31:0] expected_data;
    int errors = 0;

    // Task: Wait for finished signal
    task automatic wait_finished();
        @(posedge clk);
        while (!finished) @(posedge clk);
        @(posedge clk); // One more cycle to stabilize
    endtask

    // Task: Perform a write operation
    task automatic do_write(input logic [17:0] addr, input logic [31:0] data);
        @(posedge clk);
        memory_req = 1'b1;
        memory_write = 1'b1;
        memory_addr = addr;
        data_in = data;
        @(posedge clk);
        memory_req = 1'b0;
        wait_finished();
        $display("WRITE: Addr=0x%05h, Data=0x%08h", addr, data);
    endtask

    // Task: Perform a read operation
    task automatic do_read(input logic [17:0] addr, output logic [31:0] data);
        @(posedge clk);
        memory_req = 1'b1;
        memory_write = 1'b0;
        memory_addr = addr;
        @(posedge clk);
        memory_req = 1'b0;
        wait_finished();
        data = data_out;
        $display("READ:  Addr=0x%05h, Data=0x%08h", addr, data);
    endtask

    // Task: Check data and report errors
    task automatic check_data(input logic [31:0] actual, input logic [31:0] expected, input string msg);
        if (actual !== expected) begin
            $error("FAIL: %s - Expected 0x%08h, Got 0x%08h", msg, expected, actual);
            errors++;
        end else begin
            $display("PASS: %s - 0x%08h", msg, actual);
        end
    endtask

    // Initialize SRAM memory
    initial begin
        for (i = 0; i < 262144; i++) begin
            sram_memory[i] = 32'h0;
        end
    end

    // Model SRAM write behavior (controller drives sram_dp during write)
    always_ff @(posedge clk) begin
        if (!write_enable && !select) begin
            // Controller is writing to SRAM
            sram_memory[sram_addr] <= sram_dp;
        end
    end

    // SRAM read: combinational model - drive data when select/OE are low
    // Use #1 delay to ensure controller's non-blocking assignments have updated
    always_comb begin
        if (!output_enable && !select) begin
            sram_dp_oe = 1'b1;
            sram_dp_drive = sram_memory[sram_addr];
        end else begin
            sram_dp_oe = 1'b0;
            sram_dp_drive = 32'bz;
        end
    end

    // Main test sequence
    initial begin
        // Initialize inputs
        memory_req = 1'b0;
        memory_write = 1'b0;
        memory_addr = 18'b0;
        data_in = 32'b0;

        // Reset sequence
        reset = 1'b1;
        repeat (3) @(posedge clk);
        reset = 1'b0;
        @(posedge clk);

        $display("=== SRAM Controller Test Bench Started ===");

        // Test 1: Basic write and read back
        $display("\n--- Test 1: Basic Write/Read ---");
        do_write(18'h00000, 32'hDEADBEEF);
        do_read(18'h00000, test_data);
        check_data(test_data, 32'hDEADBEEF, "Basic write/read");

        // Test 2: Multiple writes to different addresses
        $display("\n--- Test 2: Multiple Addresses ---");
        do_write(18'h00001, 32'h12345678);
        do_write(18'h00002, 32'hABCDEF00);
        do_write(18'h3FFFF, 32'hFFFFFFFF); // Max address
        do_read(18'h00001, test_data);
        check_data(test_data, 32'h12345678, "Addr 0x00001");
        do_read(18'h00002, test_data);
        check_data(test_data, 32'hABCDEF00, "Addr 0x00002");
        do_read(18'h3FFFF, test_data);
        check_data(test_data, 32'hFFFFFFFF, "Addr 0x3FFFF");

        // Test 3: Read after write to same address (overwrite)
        $display("\n--- Test 3: Overwrite ---");
        do_write(18'h00100, 32'hAAAAAAAA);
        do_read(18'h00100, test_data);
        check_data(test_data, 32'hAAAAAAAA, "First write");
        do_write(18'h00100, 32'h55555555);
        do_read(18'h00100, test_data);
        check_data(test_data, 32'h55555555, "Overwrite");

        // Test 4: Back-to-back operations
        $display("\n--- Test 4: Back-to-back Operations ---");
        for (i = 0; i < 10; i++) begin
            do_write(18'h1000 + i, 32'h1000_0000 + i);
        end
        for (i = 0; i < 10; i++) begin
            do_read(18'h1000 + i, test_data);
            check_data(test_data, 32'h1000_0000 + i, "Back-to-back");
        end

        // Test 5: Reset during operation
        $display("\n--- Test 5: Reset Behavior ---");
        do_write(18'h2000, 32'hCAFEBABE);
        // Start another write but reset mid-operation
        @(posedge clk);
        memory_req = 1'b1;
        memory_write = 1'b1;
        memory_addr = 18'h2001;
        data_in = 32'hBADF00D;
        @(posedge clk);
        reset = 1'b1;
        @(posedge clk);
        reset = 1'b0;
        @(posedge clk);
        memory_req = 1'b0;
        // Verify first write persisted
        do_read(18'h2000, test_data);
        check_data(test_data, 32'hCAFEBABE, "After reset");
        // Second write completed before reset (write happens on first cycle)
        do_read(18'h2001, test_data);
        check_data(test_data, 32'hBADF00D, "Write completed before reset");

        // Test 6: Idle state signals
        $display("\n--- Test 6: Idle State Signals ---");
        @(posedge clk);
        check_data(select, 1'b1, "Select high in idle");
        check_data(output_enable, 1'b1, "OE high in idle");
        check_data(write_enable, 1'b1, "WE high in idle");
        check_data(finished, 1'b0, "Finished low in idle");

        // Test 7: Read modifies data_out only on wait_read
        $display("\n--- Test 7: Data Output Timing ---");
        do_write(18'h3000, 32'h11223344);
        @(posedge clk);
        memory_req = 1'b1;
        memory_write = 1'b0;
        memory_addr = 18'h3000;
        @(posedge clk);
        memory_req = 1'b0;
        wait_finished();
        check_data(data_out, 32'h11223344, "Data out after read");

        // Test 8: Write enable timing
        $display("\n--- Test 8: Write Enable Timing ---");
        // Set up signals before posedge so controller sees them
        memory_req = 1'b1;
        memory_write = 1'b1;
        memory_addr = 18'h4000;
        data_in = 32'hDEADF00D;
        @(posedge clk);
        // write_enable goes low in idle when memory_req+write asserted
        // Check it after controller has processed the inputs
        #1;
        if (write_enable !== 1'b0) begin
            $error("FAIL: Write enable should be low during write state");
            errors++;
        end else begin
            $display("PASS: Write enable low during write state");
        end
        @(posedge clk);
        memory_req = 1'b0;
        // write_enable should go high in hold_write (after write state)
        @(posedge clk);
        if (write_enable !== 1'b1) begin
            $error("FAIL: Write enable should be high in hold_write");
            errors++;
        end else begin
            $display("PASS: Write enable high in hold_write");
        end
        wait_finished();

        // Final summary
        $display("\n=== Test Summary ===");
        if (errors == 0) begin
            $display("ALL TESTS PASSED!");
        end else begin
            $display("TESTS FAILED: %0d errors", errors);
        end
        $finish;
    end

    // Timeout watchdog
    initial begin
        #100000; // 100us timeout
        $error("TIMEOUT: Test bench took too long");
        $finish;
    end

    // Waveform dumping
    initial begin
        $dumpfile("sram_control_tb.vcd");
        $dumpvars(0, sram_control_tb);
    end

endmodule