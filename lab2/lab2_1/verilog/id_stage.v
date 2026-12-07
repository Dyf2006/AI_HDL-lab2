`timescale 1ns/100ps
`default_nettype none

// Implement this module with synthesizable RTL.
module id_stage (
    input wire clock,
    input wire reset,
    input wire [31:0] if_id_IR,
    input wire if_id_valid_inst,
    input wire wb_reg_wr_en_out,
    input wire [4:0] wb_reg_wr_idx_out,
    input wire [63:0] wb_reg_wr_data_out,
    output wire [63:0] id_ra_value_out,
    output wire [63:0] id_rb_value_out,
    output reg [1:0] id_opa_select_out,
    output reg [1:0] id_opb_select_out,
    output reg [4:0] id_dest_reg_idx_out,
    output reg [4:0] id_alu_func_out,
    output reg id_rd_mem_out,
    output reg id_wr_mem_out,
    output wire id_ldl_mem_out,
    output wire id_stc_mem_out,
    output reg id_cond_branch_out,
    output reg id_uncond_branch_out,
    output reg id_halt_out,
    output wire id_cpuid_out,
    output wire id_illegal_out,
    output wire id_valid_inst_out,
    output reg id_uses_ra,
    output reg id_uses_rb
);


    reg illegal;
    assign id_illegal_out = illegal && if_id_valid_inst;
    assign id_valid_inst_out = if_id_valid_inst;
    assign id_ldl_mem_out = 1'b0;
    assign id_stc_mem_out = 1'b0;
    assign id_cpuid_out = 1'b0;

    regfile registers (
        .rda_idx(if_id_IR[25:21]), .rda_out(id_ra_value_out),
        .rdb_idx(if_id_IR[20:16]), .rdb_out(id_rb_value_out),
        .wr_idx(wb_reg_wr_idx_out), .wr_data(wb_reg_wr_data_out),
        .wr_en(wb_reg_wr_en_out && !reset), .wr_clk(clock)
    );

    always @* begin
        id_opa_select_out = `ALU_OPA_IS_REGA;
        id_opb_select_out = `ALU_OPB_IS_REGB;
        id_dest_reg_idx_out = `ZERO_REG;
        id_alu_func_out = `ALU_ADDQ;
        id_rd_mem_out = 0;
        id_wr_mem_out = 0;
        id_cond_branch_out = 0;
        id_uncond_branch_out = 0;
        id_halt_out = 0;
        id_uses_ra = 0;
        id_uses_rb = 0;
        illegal = 0;
        case (if_id_IR[31:26])
            `LDA_INST, `LDQ_INST, `STQ_INST: begin
                id_opa_select_out = `ALU_OPA_IS_MEM_DISP;
                id_uses_rb = 1;
                id_rd_mem_out = if_id_IR[31:26] == `LDQ_INST;
                id_wr_mem_out = if_id_IR[31:26] == `STQ_INST;
                id_uses_ra = id_wr_mem_out;
                if (!id_wr_mem_out) id_dest_reg_idx_out = if_id_IR[25:21];
            end
            `INTA_GRP: begin
                id_uses_ra = 1;
                id_uses_rb = !if_id_IR[12];
                id_opb_select_out = if_id_IR[12] ? `ALU_OPB_IS_ALU_IMM : `ALU_OPB_IS_REGB;
                id_dest_reg_idx_out = if_id_IR[4:0];
                case (if_id_IR[11:5])
                    `ADDQ_INST: id_alu_func_out = `ALU_ADDQ;
                    `SUBQ_INST: id_alu_func_out = `ALU_SUBQ;
                    `CMPEQ_INST: id_alu_func_out = `ALU_CMPEQ;
                    `CMPLT_INST: id_alu_func_out = `ALU_CMPLT;
                    `CMPLE_INST: id_alu_func_out = `ALU_CMPLE;
                    `CMPULT_INST: id_alu_func_out = `ALU_CMPULT;
                    `CMPULE_INST: id_alu_func_out = `ALU_CMPULE;
                    default: illegal = 1;
                endcase
            end
            `INTL_GRP: begin
                id_uses_ra = 1;
                id_uses_rb = !if_id_IR[12];
                id_opb_select_out = if_id_IR[12] ? `ALU_OPB_IS_ALU_IMM : `ALU_OPB_IS_REGB;
                id_dest_reg_idx_out = if_id_IR[4:0];
                case (if_id_IR[11:5])
                    `AND_INST: id_alu_func_out = `ALU_AND;
                    `BIC_INST: id_alu_func_out = `ALU_BIC;
                    `BIS_INST: id_alu_func_out = `ALU_BIS;
                    `ORNOT_INST: id_alu_func_out = `ALU_ORNOT;
                    `XOR_INST: id_alu_func_out = `ALU_XOR;
                    `EQV_INST: id_alu_func_out = `ALU_EQV;
                    default: illegal = 1;
                endcase
            end
            `INTS_GRP: begin
                id_uses_ra = 1;
                id_uses_rb = !if_id_IR[12];
                id_opb_select_out = if_id_IR[12] ? `ALU_OPB_IS_ALU_IMM : `ALU_OPB_IS_REGB;
                id_dest_reg_idx_out = if_id_IR[4:0];
                case (if_id_IR[11:5])
                    `SLL_INST: id_alu_func_out = `ALU_SLL;
                    `SRL_INST: id_alu_func_out = `ALU_SRL;
                    `SRA_INST: id_alu_func_out = `ALU_SRA;
                    default: illegal = 1;
                endcase
            end
            `INTM_GRP: begin
                id_uses_ra = 1;
                id_uses_rb = !if_id_IR[12];
                id_opb_select_out = if_id_IR[12] ? `ALU_OPB_IS_ALU_IMM : `ALU_OPB_IS_REGB;
                id_dest_reg_idx_out = if_id_IR[4:0];
                case (if_id_IR[11:5])
                    `MULQ_INST: id_alu_func_out = `ALU_MULQ;
                    default: illegal = 1;
                endcase
            end
            `BR_INST, `BSR_INST: begin
                id_uncond_branch_out = 1;
                id_dest_reg_idx_out = if_id_IR[25:21];
                id_opa_select_out = `ALU_OPA_IS_NPC;
                id_opb_select_out = `ALU_OPB_IS_BR_DISP;
            end
            `JSR_GRP: begin
                id_uncond_branch_out = 1;
                id_dest_reg_idx_out = if_id_IR[25:21];
                id_uses_rb = 1;
                id_opa_select_out = `ALU_OPA_IS_NOT3;
                id_alu_func_out = `ALU_AND;
            end
            `BLBC_INST, `BEQ_INST, `BLT_INST, `BLE_INST,
            `BLBS_INST, `BNE_INST, `BGE_INST, `BGT_INST: begin
                id_cond_branch_out = 1;
                id_uses_ra = 1;
                id_opa_select_out = `ALU_OPA_IS_NPC;
                id_opb_select_out = `ALU_OPB_IS_BR_DISP;
            end
            `PAL_INST: begin
                id_halt_out = if_id_IR[25:0] == `PAL_HALT;
                illegal = !id_halt_out;
            end
            default: illegal = 1;
        endcase
    end

endmodule

`default_nettype wire
