`timescale 1ns/100ps
`default_nettype none

// Implement this module with synthesizable RTL.
module ex_stage (
    input wire clock,
    input wire reset,
    input wire [63:0] id_ex_NPC,
    input wire [31:0] id_ex_IR,
    input wire [63:0] id_ex_rega,
    input wire [63:0] id_ex_regb,
    input wire [1:0] id_ex_opa_select,
    input wire [1:0] id_ex_opb_select,
    input wire [4:0] id_ex_alu_func,
    input wire id_ex_cond_branch,
    input wire id_ex_uncond_branch,
    output wire [63:0] ex_alu_result_out,
    output wire ex_take_branch_out
);


    reg [63:0] a, b, result;
    reg condition;

    always @* begin
        case (id_ex_opa_select)
            `ALU_OPA_IS_MEM_DISP: a = {{48{id_ex_IR[15]}}, id_ex_IR[15:0]};
            `ALU_OPA_IS_NPC: a = id_ex_NPC;
            `ALU_OPA_IS_NOT3: a = ~64'd3;
            default: a = id_ex_rega;
        endcase
        case (id_ex_opb_select)
            `ALU_OPB_IS_ALU_IMM: b = {56'b0, id_ex_IR[20:13]};
            `ALU_OPB_IS_BR_DISP: b = {{41{id_ex_IR[20]}}, id_ex_IR[20:0], 2'b0};
            default: b = id_ex_regb;
        endcase
        case (id_ex_alu_func)
            `ALU_SUBQ: result = a - b;
            `ALU_AND: result = a & b;
            `ALU_BIC: result = a & ~b;
            `ALU_BIS: result = a | b;
            `ALU_ORNOT: result = a | ~b;
            `ALU_XOR: result = a ^ b;
            `ALU_EQV: result = ~(a ^ b);
            `ALU_SRL: result = a >> b[5:0];
            `ALU_SLL: result = a << b[5:0];
            `ALU_SRA: result = $signed(a) >>> b[5:0];
            `ALU_MULQ: result = a * b;
            `ALU_CMPEQ: result = {63'b0, a == b};
            `ALU_CMPLT: result = {63'b0, $signed(a) < $signed(b)};
            `ALU_CMPLE: result = {63'b0, $signed(a) <= $signed(b)};
            `ALU_CMPULT: result = {63'b0, a < b};
            `ALU_CMPULE: result = {63'b0, a <= b};
            default: result = a + b;
        endcase
        case (id_ex_IR[31:26])
            `BLBC_INST: condition = !id_ex_rega[0];
            `BLBS_INST: condition = id_ex_rega[0];
            `BEQ_INST: condition = id_ex_rega == 0;
            `BNE_INST: condition = id_ex_rega != 0;
            `BLT_INST: condition = id_ex_rega[63];
            `BLE_INST: condition = id_ex_rega[63] || id_ex_rega == 0;
            `BGE_INST: condition = !id_ex_rega[63];
            `BGT_INST: condition = !id_ex_rega[63] && id_ex_rega != 0;
            default: condition = 0;
        endcase
    end

    assign ex_alu_result_out = result;
    assign ex_take_branch_out = id_ex_uncond_branch || (id_ex_cond_branch && condition);

endmodule

`default_nettype wire
