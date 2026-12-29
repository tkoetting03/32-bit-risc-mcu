`timescale 1ns/1ps

module tb_mcu_top;
    // baud_clk_bit = 868 in top.v is expressed in clk cycles
    localparam int BAUD_CLKS        = 868;
    localparam int CLK_HALF_PERIOD  = 5;
    localparam int MAX_WAIT_CYCLES  = 2000;
    localparam int SIM_TIMEOUT_NS   = 500_000;

    // External DUT boundary signals
    logic        clk = 1'b0;
    logic        reset = 1'b1;
    wire  [31:0] gpio_io;
    logic        uart_rx = 1'b1;
    wire         uart_tx;
    wire         gpio_interrupt;
    wire  [31:0] debug;

    // Per-bit tri-state driver for external GPIO stimulus (avoids bus contention
    // with pins configured as outputs by the DUT)
    logic [31:0] tb_gpio_data_out = 32'h0;
    logic [31:0] tb_gpio_dir      = 32'h0;

    genvar g;
    generate
        for (g = 0; g < 32; g = g + 1) begin : gen_tb_gpio_drv
            assign gpio_io[g] = tb_gpio_dir[g] ? tb_gpio_data_out[g] : 1'bz;
        end
    endgenerate

    always #CLK_HALF_PERIOD clk = ~clk;

    mcu_top dut (
        .clk            (clk),
        .reset          (reset),
        .gpio_io        (gpio_io),
        .uart_rx        (uart_rx),
        .uart_tx        (uart_tx),
        .gpio_interrupt (gpio_interrupt),
        .debug          (debug)
    );

    // -------------------------------------------------------------------------
    // Minimal RV32I encoders (subset supported by main.v / alu_control.v)
    // -------------------------------------------------------------------------
    function automatic logic [31:0] rv_r(
        input logic [6:0] funct7,
        input logic [4:0] rs2,
        input logic [4:0] rs1,
        input logic [2:0] funct3,
        input logic [4:0] rd
    );
        return {funct7, rs2, rs1, funct3, rd, 7'b0110011};
    endfunction

    function automatic logic [31:0] rv_i(
        input logic [11:0] imm,
        input logic [4:0]  rs1,
        input logic [2:0]  funct3,
        input logic [4:0]  rd
    );
        return {imm, rs1, funct3, rd, 7'b0010011};
    endfunction

    function automatic logic [31:0] rv_lw(
        input logic [11:0] imm,
        input logic [4:0]  rs1,
        input logic [4:0]  rd
    );
        return {imm, rs1, 3'b010, rd, 7'b0000011};
    endfunction

    function automatic logic [31:0] rv_sw(
        input logic [11:0] imm,
        input logic [4:0]  rs2,
        input logic [4:0]  rs1
    );
        return {imm[11:5], rs2, rs1, 3'b010, imm[4:0], 7'b0100011};
    endfunction

    function automatic logic [31:0] rv_beq(
        input logic signed [12:0] offset,
        input logic [4:0]         rs1,
        input logic [4:0]         rs2
    );
        return {offset[12], offset[10:5], rs2, rs1, 3'b000, offset[4:1], offset[11], 7'b1100011};
    endfunction

    // -------------------------------------------------------------------------
    // Instruction ROM loader
    // NOTE: This is the ONLY hierarchical access in this testbench because
    // mcu_top / core / i_memory expose no external program-load port or
    // $readmemh parameter in the current RTL.
    // All pass/fail checks below observe strictly external mcu_top pins.
    // -------------------------------------------------------------------------
    task automatic load_program();
        // #1 waits for i_memory's initial NBA zero-fill loop at t=0
        #1;
        // MMIO base addresses (LUI is not decoded in main.v)
        dut.cpu_core.i_memory.rom[0]  = rv_i(12'd1,     5'd0, 3'b000, 5'd1);   // addi x1,  x0, 1
        dut.cpu_core.i_memory.rom[1]  = rv_i(12'd28,    5'd1, 3'b001, 5'd1);   // slli x1,  x1, 28   (GPIO = 0x1000_0000)
        dut.cpu_core.i_memory.rom[2]  = rv_i(12'd1,     5'd1, 3'b001, 5'd2);   // slli x2,  x1, 1    (UART = 0x2000_0000)

        // Verify x0 remains hardwired to 0; seed d_memory[0] and d_memory[1]
        dut.cpu_core.i_memory.rom[3]  = rv_i(12'd99,    5'd0, 3'b000, 5'd0);   // addi x0,  x0, 99   (must be ignored)
        dut.cpu_core.i_memory.rom[4]  = rv_i(12'h05A,   5'd0, 3'b000, 5'd3);   // addi x3,  x0, 0x5A
        dut.cpu_core.i_memory.rom[5]  = rv_sw(12'd0,    5'd3, 5'd0);           // sw   x3,  0(x0)    (d_memory[0] = 0x5A)
        dut.cpu_core.i_memory.rom[6]  = rv_i(12'h0A5,   5'd0, 3'b000, 5'd4);   // addi x4,  x0, 0xA5
        dut.cpu_core.i_memory.rom[7]  = rv_sw(12'd4,    5'd4, 5'd0);           // sw   x4,  4(x0)    (d_memory[1] = 0xA5)
        dut.cpu_core.i_memory.rom[8]  = rv_lw(12'd4,    5'd0, 5'd5);           // lw   x5,  4(x0)    (x5 = 0xA5)
        dut.cpu_core.i_memory.rom[9]  = rv_r(7'd0,      5'd3, 5'd5, 3'b000, 5'd6); // add x6, x5, x3 (0xFF)

        // Configure GPIO: [7:0] outputs = 0xA5, [31:8] inputs, pin 8 IRQ enabled
        dut.cpu_core.i_memory.rom[10] = rv_sw(12'd8,    5'd6, 5'd1);           // sw   x6,  8(x1)    (GPIO DIR = 0xFF)
        dut.cpu_core.i_memory.rom[11] = rv_sw(12'd4,    5'd5, 5'd1);           // sw   x5,  4(x1)    (GPIO OUT = 0xA5)
        dut.cpu_core.i_memory.rom[12] = rv_i(12'h100,   5'd0, 3'b000, 5'd7);   // addi x7,  x0, 0x100
        dut.cpu_core.i_memory.rom[13] = rv_sw(12'd12,   5'd7, 5'd1);           // sw   x7,  12(x1)   (GPIO IRQ_EN = bit 8)

        // Reload d_memory[0] (verifies GPIO MMIO writes did not clobber RAM)
        // and transmit it over UART TX (0x5A)
        dut.cpu_core.i_memory.rom[14] = rv_lw(12'd0,    5'd0, 5'd8);           // lw   x8,  0(x0)    (x8 = 0x5A)
        dut.cpu_core.i_memory.rom[15] = rv_sw(12'd0,    5'd8, 5'd2);           // sw   x8,  0(x2)    (UART TX = 0x5A)

        // Poll UART_STATUS (0x2000_0004) until RX ready (bit 1) is set
        dut.cpu_core.i_memory.rom[16] = rv_lw(12'd4,    5'd2, 5'd9);           // lw   x9,  4(x2)
        dut.cpu_core.i_memory.rom[17] = rv_i(12'd2,     5'd9, 3'b111, 5'd10);  // andi x10, x9, 2
        dut.cpu_core.i_memory.rom[18] = rv_beq(-13'sd8, 5'd10, 5'd0);          // beq  x10, x0, -8   (-> rom[16])

        // Read received byte (also clears uart_rx_ready)
        dut.cpu_core.i_memory.rom[19] = rv_lw(12'd0,    5'd2, 5'd11);          // lw   x11, 0(x2)    (x11 = RX byte)

        // Sample GPIO_IN[8] (expect 1) and UART_STATUS.rx_ready (expect 0 after read)
        dut.cpu_core.i_memory.rom[20] = rv_lw(12'd0,    5'd1, 5'd12);          // lw   x12, 0(x1)    (GPIO IN)
        dut.cpu_core.i_memory.rom[21] = rv_i(12'd8,     5'd12, 3'b101, 5'd12); // srli x12, x12, 8
        dut.cpu_core.i_memory.rom[22] = rv_i(12'd1,     5'd12, 3'b111, 5'd12); // andi x12, x12, 1   (expect 1)
        dut.cpu_core.i_memory.rom[23] = rv_lw(12'd4,    5'd2, 5'd9);           // lw   x9,  4(x2)
        dut.cpu_core.i_memory.rom[24] = rv_i(12'd2,     5'd9, 3'b111, 5'd10);  // andi x10, x9, 2    (expect 0)
        dut.cpu_core.i_memory.rom[25] = rv_r(7'd0,      5'd10, 5'd12, 3'b000, 5'd12); // add x12, x12, x10 (expect 1)

        // Poll UART_STATUS until TX ready (bit 0) is set, then echo RX byte
        dut.cpu_core.i_memory.rom[26] = rv_lw(12'd4,    5'd2, 5'd9);           // lw   x9,  4(x2)
        dut.cpu_core.i_memory.rom[27] = rv_i(12'd1,     5'd9, 3'b111, 5'd10);  // andi x10, x9, 1
        dut.cpu_core.i_memory.rom[28] = rv_beq(-13'sd8, 5'd10, 5'd0);          // beq  x10, x0, -8   (-> rom[26])
        dut.cpu_core.i_memory.rom[29] = rv_sw(12'd0,    5'd11, 5'd2);          // sw   x11, 0(x2)    (UART TX echo)

        // Reload d_memory[0] (verifies UART MMIO writes did not clobber RAM),
        // add status score (expect 0x5A + 1 = 0x5B), and publish on gpio_io[7:0]
        dut.cpu_core.i_memory.rom[30] = rv_lw(12'd0,    5'd0, 5'd8);           // lw   x8,  0(x0)    (expect 0x5A)
        dut.cpu_core.i_memory.rom[31] = rv_r(7'd0,      5'd12, 5'd8, 3'b000, 5'd13); // add x13, x8, x12 (0x5B)
        dut.cpu_core.i_memory.rom[32] = rv_sw(12'd4,    5'd13, 5'd1);          // sw   x13, 4(x1)    (GPIO OUT = 0x5B)
        dut.cpu_core.i_memory.rom[33] = rv_beq(13'sd0,  5'd0, 5'd0);           // halt: beq x0, x0, 0
    endtask

    // -------------------------------------------------------------------------
    // External boundary helpers
    // -------------------------------------------------------------------------
    task automatic wait_for_gpio_low_byte(input logic [7:0] exp_val, input string label);
        int cycles = 0;
        while (gpio_io[7:0] !== exp_val) begin
            @(negedge clk);
            cycles++;
            if (cycles >= MAX_WAIT_CYCLES)
                $fatal(1, "FAIL: %s - timed out waiting for gpio_io[7:0]=0x%02h (got 0x%02h)",
                       label, exp_val, gpio_io[7:0]);
        end
        $display("PASS: %s (gpio_io[7:0]=0x%02h)", label, gpio_io[7:0]);
    endtask

    task automatic expect_gpio_irq_pulse(input string label);
        int cycles = 0;
        while (gpio_interrupt !== 1'b1) begin
            @(negedge clk);
            cycles++;
            if (cycles >= 32)
                $fatal(1, "FAIL: %s - timed out waiting for gpio_interrupt pulse", label);
        end
        @(negedge clk);
        if (gpio_interrupt !== 1'b0)
            $fatal(1, "FAIL: %s - gpio_interrupt stayed high beyond 1 cycle", label);
        $display("PASS: %s (1-cycle pulse observed)", label);
    endtask

    task automatic check_uart_tx_byte(input logic [7:0] exp_byte, input string label);
        logic [7:0] captured_byte;
        @(negedge uart_tx);
        repeat (BAUD_CLKS / 2) @(posedge clk);
        if (uart_tx !== 1'b0)
            $fatal(1, "FAIL: %s - UART TX false start bit", label);
        for (int i = 0; i < 8; i++) begin
            repeat (BAUD_CLKS) @(posedge clk);
            captured_byte[i] = uart_tx;
        end
        repeat (BAUD_CLKS) @(posedge clk);
        if (uart_tx !== 1'b1)
            $fatal(1, "FAIL: %s - UART TX framing error on stop bit", label);
        if (captured_byte !== exp_byte)
            $fatal(1, "FAIL: %s - UART TX expected 0x%02h, got 0x%02h", label, exp_byte, captured_byte);
        $display("PASS: %s (UART TX=0x%02h at %0t)", label, captured_byte, $time);
    endtask

    task automatic send_uart_rx_byte(input logic [7:0] rx_byte);
        uart_rx <= 1'b0;
        repeat (BAUD_CLKS) @(posedge clk);
        for (int i = 0; i < 8; i++) begin
            uart_rx <= rx_byte[i];
            repeat (BAUD_CLKS) @(posedge clk);
        end
        uart_rx <= 1'b1;
        repeat (BAUD_CLKS) @(posedge clk);
        $display("INFO: Sent UART RX=0x%02h at %0t", rx_byte, $time);
    endtask

    // Watchdog so a hung branch/poll cannot stall make test
    initial begin
        #SIM_TIMEOUT_NS;
        $fatal(1, "TIMEOUT: top_tb exceeded %0d ns", SIM_TIMEOUT_NS);
    end

    // -------------------------------------------------------------------------
    // Main black-box integration sequence (pin-level checks only)
    // -------------------------------------------------------------------------
    initial begin
        $display("=== MCU Top Integration Test Started ===");
        load_program();

        // 1. Check reset pin defaults (tb_gpio_dir == 0, no contention)
        repeat (3) @(posedge clk);
        @(negedge clk);
        if (gpio_io !== 32'bz)
            $fatal(1, "FAIL: Reset gpio_io expected all high-Z, got 0x%08h", gpio_io);
        if (uart_tx !== 1'b1)
            $fatal(1, "FAIL: Reset uart_tx expected 1'b1, got %b", uart_tx);
        if (gpio_interrupt !== 1'b0)
            $fatal(1, "FAIL: Reset gpio_interrupt expected 1'b0, got %b", gpio_interrupt);
        $display("PASS: Reset pin states (gpio_io=Z, uart_tx=1, gpio_interrupt=0)");

        // 2. Release reset and capture the first UART TX frame (0x5A) while
        //    checking GPIO output/tri-state and external GPIO IRQ concurrently
        reset = 1'b0;

        fork
            check_uart_tx_byte(8'h5A, "RAM[0] survived GPIO MMIO + UART TX");
            begin
                wait_for_gpio_low_byte(8'hA5, "GPIO output + RAM[1]/SW/LW/ADD/x0");
                if (gpio_io[31:8] !== 24'bz)
                    $fatal(1, "FAIL: gpio_io[31:8] expected high-Z, got 0x%06h", gpio_io[31:8]);
                if (^debug === 1'bx)
                    $fatal(1, "FAIL: debug output contains X/Z after reset: 0x%08h", debug);
                $display("PASS: gpio_io[31:8] high-Z and debug bus valid");

                // Drive external pin 8 low first (wait for irq_en write + sync flush)
                tb_gpio_dir[8]      = 1'b1;
                tb_gpio_data_out[8] = 1'b0;
                repeat (6) @(posedge clk);
                @(negedge clk);
                if (gpio_interrupt !== 1'b0)
                    $fatal(1, "FAIL: spurious gpio_interrupt while pin 8 held low");

                // Trigger rising edge on external input pin 8 -> expect 1-cycle IRQ pulse
                tb_gpio_data_out[8] = 1'b1;
                expect_gpio_irq_pulse("GPIO pin 8 rising-edge interrupt");
            end
        join

        // 3. Send UART RX byte 0x3C and verify CPU polls status, clears rx_ready,
        //    reads GPIO_IN[8]==1, echoes 0x3C on uart_tx, and preserves RAM[0]==0x5A
        fork
            send_uart_rx_byte(8'h3C);
            check_uart_tx_byte(8'h3C, "UART RX poll/read + TX echo");
        join

        wait_for_gpio_low_byte(8'h5B, "RAM[0] survived UART MMIO + GPIO_IN[8]==1 + RX ready cleared");
        if (gpio_io[31:9] !== 23'bz || gpio_io[8] !== 1'b1)
            $fatal(1, "FAIL: Unexpected upper gpio_io state: 0x%06h", gpio_io[31:8]);
        if (uart_tx !== 1'b1)
            $fatal(1, "FAIL: uart_tx did not return idle high");
        if (gpio_interrupt !== 1'b0)
            $fatal(1, "FAIL: gpio_interrupt not low at end of test");

        // Release external pin 8 and verify it floats cleanly
        tb_gpio_dir[8] = 1'b0;
        @(negedge clk);
        if (gpio_io[31:8] !== 24'bz)
            $fatal(1, "FAIL: gpio_io[31:8] did not return high-Z after TB release");

        $display("=== ALL INTEGRATION TESTS PASSED ===");
        $finish;
    end

endmodule