module core (
    input  wire        clock,
    input  wire        reset,
    output wire [31:0] mem_addr,
    output wire [31:0] mem_wdata,
    output wire        mem_we,
    output wire        mem_re,
    input  wire [31:0] mem_rdata,
    output wire [31:0] output_core
);
    wire [31:0] pc;
    wire [31:0] pc_mux;
    wire [31:0] pc_next;
    wire [31:0] pc_branch;
    wire [31:0] instruction;

    wire branch;
    wire memory_read;
    wire memory_register;
    wire memory_write;
    wire alu_source;
    wire register_write;

    wire [1:0]  alu_operation;
    wire [3:0]  alu_control;
    wire [31:0] rs1;
    wire [31:0] rs2;
    wire [31:0] register_mux;
    wire [31:0] immediate;
    wire [31:0] alu_input_mux;
    wire [31:0] alu_output;

    wire branch_decision;

    assign output_core   = alu_output;
    assign mem_addr      = alu_output;
    assign mem_wdata     = rs2;
    assign mem_we        = memory_write;
    assign mem_re        = memory_read;

    assign pc_mux        = (branch_decision) ? pc_branch : pc_next;
    assign alu_input_mux = (alu_source) ? immediate : rs2;
    assign register_mux  = (memory_register) ? mem_rdata : alu_output;
    assign pc_branch     = pc + immediate;

    pc_register pc_reg (
        .clock  (clock),
        .reset  (reset),
        .pc_in  (pc_mux),
        .pc_out (pc)
    );

    pc_adder pc_adder (
        .add_in  (pc),
        .add_out (pc_next)
    );

    i_memory i_memory (
        .pc_in       (pc),
        .instruction (instruction)
    );

    register register (
        .write_enable (register_write),
        .clock        (clock),
        .reset        (reset),
        .instruction  (instruction),
        .data_in      (register_mux),
        .data_1       (rs1),
        .data_2       (rs2)
    );

    immediate immediate_module (
        .instruction   (instruction),
        .immediate_out (immediate)
    );

    main main (
        .opcode          (instruction[6:0]),
        .branch          (branch),
        .memory_read     (memory_read),
        .memory_register (memory_register),
        .alu_operation   (alu_operation),
        .memory_write    (memory_write),
        .alu_source      (alu_source),
        .register_write  (register_write)
    );

    alu_control alu_cont (
        .alu_operation   (alu_operation),
        .instruction     (instruction),
        .alu_control_out (alu_control)
    );

    alu alu (
        .in_1    (rs1),
        .in_2    (alu_input_mux),
        .control (alu_control),
        .out     (alu_output)
    );

    branch_comparator branch_comparator (
        .data_1          (rs1),
        .data_2          (rs2),
        .instruction     (instruction),
        .branch_control  (branch),
        .branch_decision (branch_decision)
    );

endmodule