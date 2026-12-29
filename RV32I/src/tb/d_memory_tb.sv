`timescale 1ns/1ps

module d_memory_tb;
    logic        clock = 1'b0;
    logic        memory_write;
    logic        memory_read;
    logic [31:0] address;
    logic [31:0] data_write;
    logic [31:0] data_read;

    d_memory uut (
        .clock        (clock),
        .memory_write (memory_write),
        .memory_read  (memory_read),
        .address      (address),
        .data_write   (data_write),
        .data_read    (data_read)
    );

    always #5 clock = ~clock;

    int errors = 0;

    // Procedural equivalent of the original SVA concurrent assertion
    always @(posedge clock) begin
        if (!memory_read && data_read !== 32'b0) begin
            $error("data_read (%0d) does not equal 0 when memory_read is low", data_read);
            errors++;
        end
    end

    task automatic check_read(input [31:0] expected_data, input string test_value);
        @(negedge clock);
        if (data_read === expected_data) begin
            $display("PASS: %s (data_read=%0d)", test_value, data_read);
        end else begin
            $error("FAIL: %s - data_read is %0d, expected_data is %0d", test_value, data_read, expected_data);
            errors++;
            $fatal(1);
        end
    endtask

    initial begin
        memory_write <= 1'b0;
        memory_read  <= 1'b0;
        address      <= 32'b0;
        data_write   <= 32'b0;

        repeat (2) @(posedge clock);

        @(posedge clock);
        memory_read <= 1'b1;
        address     <= 32'd0;
        check_read(32'd0, "Read 0");

        @(posedge clock);
        memory_read <= 1'b0;
        check_read(32'b0, "Nothing being read");

        @(posedge clock);
        memory_write <= 1'b1;
        memory_read  <= 1'b0;
        address      <= 32'd4;
        data_write   <= 32'd1;

        @(posedge clock);
        memory_write <= 1'b0;
        memory_read  <= 1'b1;
        address      <= 32'd4;
        check_read(32'd1, "Read word from addr 4");

        @(posedge clock);
        address <= 32'd5;
        check_read(32'd1, "Unaligned offset addr 5 -> word 1");

        @(posedge clock);
        address <= 32'd6;
        check_read(32'd1, "Unaligned offset addr 6 -> word 1");

        @(posedge clock);
        address <= 32'd7;
        check_read(32'd1, "Unaligned offset addr 7 -> word 1");

        @(posedge clock);
        memory_write <= 1'b0;
        memory_read  <= 1'b0;
        address      <= 32'd4;
        data_write   <= 32'd2;

        @(posedge clock);
        memory_read <= 1'b1;
        check_read(32'd1, "Write disabled; should still be 1");

        // Word-aligned byte addresses for ram[30] and ram[31] (30*4=120, 31*4=124)
        @(posedge clock);
        memory_write <= 1'b1;
        memory_read  <= 1'b0;
        address      <= 32'd120;
        data_write   <= 32'd3;

        @(posedge clock);
        memory_write <= 1'b0;
        memory_read  <= 1'b1;
        check_read(32'd3, "Read word 30 (byte addr 120)");

        @(posedge clock);
        memory_write <= 1'b1;
        memory_read  <= 1'b0;
        address      <= 32'd124;
        data_write   <= 32'd4;

        @(posedge clock);
        memory_write <= 1'b0;
        memory_read  <= 1'b1;
        check_read(32'd4, "Read word 31 (byte addr 124)");

        if (errors == 0)
            $display("ALL TESTS PASSED!");
        else
            $fatal(1, "TESTS FAILED: %0d errors", errors);
        $finish;
    end

endmodule