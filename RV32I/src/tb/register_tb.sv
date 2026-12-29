`timescale 1ns/1ps

module register_tb;
    logic        clock = 1'b0;
    logic        reset;
    logic        write_enable;
    logic [31:0] data_in;
    logic [31:0] instruction;
    logic [31:0] data_out1;
    logic [31:0] data_out2;

    register uut (
        .clock        (clock),
        .reset        (reset),
        .write_enable (write_enable),
        .data_in      (data_in),
        .instruction  (instruction),
        .data_1       (data_out1),
        .data_2       (data_out2)
    );

    always #5 clock = ~clock;

    typedef struct packed {
        logic [6:0] funct7;
        logic [4:0] rs2;
        logic [4:0] rs1;
        logic [2:0] funct3;
        logic [4:0] rd;
        logic [6:0] opcode;
    } instruction_concatenator;

    function automatic logic [31:0] instruction_encoder(
        input logic [4:0] rs1,
        input logic [4:0] rs2,
        input logic [4:0] rd
    );
        instruction_concatenator instr;
        instr = '0;
        instr.rs2 = rs2;
        instr.rs1 = rs1;
        instr.rd  = rd;
        return instr;
    endfunction

    // Procedural equivalents of the original SVA concurrent assertions
    int errors = 0;

    always @(posedge clock) begin
        if (instruction[19:15] == 5'b0 && data_out1 !== 32'b0) begin
            $error("Non-zero value read from x0 through data_out1: %0d", data_out1);
            errors++;
        end
        if (instruction[24:20] == 5'b0 && data_out2 !== 32'b0) begin
            $error("Non-zero value read from x0 through data_out2: %0d", data_out2);
            errors++;
        end
        if (write_enable && instruction[11:7] == 5'b0 && uut.registers[0] !== 32'b0) begin
            $error("Data in x0 was overwritten: %0d", uut.registers[0]);
            errors++;
        end
    end

    initial begin
        reset        <= 1'b1;
        write_enable <= 1'b0;
        data_in      <= 32'b0;
        instruction  <= 32'b0;

        repeat (2) @(posedge clock);
        reset <= 1'b0;

        // Write x1 = 9
        @(posedge clock);
        write_enable <= 1'b1;
        data_in      <= 32'd9;
        instruction  <= instruction_encoder(5'd0, 5'd0, 5'd1);

        // Next posedge commits x1 = 9; request write x2 = 10 and read rs1 = x1
        @(posedge clock);
        write_enable <= 1'b1;
        data_in      <= 32'd10;
        instruction  <= instruction_encoder(5'd1, 5'd0, 5'd2);

        @(negedge clock);
        assert (data_out1 === 32'd9) else begin
            $error("Expected x1 == 9, got %0d", data_out1);
            errors++;
        end

        // Next posedge commits x2 = 10; read rs1 = x1, rs2 = x2
        @(posedge clock);
        write_enable <= 1'b0;
        instruction  <= instruction_encoder(5'd1, 5'd2, 5'd0);

        @(negedge clock);
        assert (data_out1 === 32'd9 && data_out2 === 32'd10) else begin
            $error("Expected (9, 10), got (%0d, %0d)", data_out1, data_out2);
            errors++;
        end

        // Attempt to write x0 = 11
        @(posedge clock);
        write_enable <= 1'b1;
        data_in      <= 32'd11;
        instruction  <= instruction_encoder(5'd0, 5'd0, 5'd0);

        @(negedge clock);
        assert (data_out1 === 32'd0) else begin
            $error("x0 was overwritten with %0d", data_out1);
            errors++;
        end

        if (errors == 0)
            $display("ALL TESTS PASSED!");
        else
            $fatal(1, "TESTS FAILED: %0d errors", errors);
        $finish;
    end

endmodule