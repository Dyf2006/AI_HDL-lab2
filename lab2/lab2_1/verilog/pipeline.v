`timescale 1ns/100ps
`default_nettype none

// Implement this module with synthesizable RTL.
module pipeline #(
    parameter integer FORWARD_MEM = 1
) (
    input wire clock,
    input wire reset,
    input wire [3:0] mem2proc_response,
    input wire [63:0] mem2proc_data,
    input wire [3:0] mem2proc_tag,
    output wire [1:0] proc2mem_command,
    output wire [63:0] proc2mem_addr,
    output wire [63:0] proc2mem_data,
    output wire [3:0] pipeline_completed_insts,
    output wire [3:0] pipeline_error_status,
    output wire [63:0] pipeline_commit_wr_data,
    output wire [4:0] pipeline_commit_wr_idx,
    output wire pipeline_commit_wr_en,
    output wire [63:0] pipeline_commit_NPC,
    output wire [63:0] if_NPC_out,
    output wire [31:0] if_IR_out,
    output wire if_valid_inst_out,
    output wire [63:0] if_id_NPC,
    output wire [31:0] if_id_IR,
    output wire if_id_valid_inst,
    output wire [63:0] id_ex_NPC,
    output wire [31:0] id_ex_IR,
    output wire id_ex_valid_inst,
    output wire [63:0] ex_mem_NPC,
    output wire [31:0] ex_mem_IR,
    output wire ex_mem_valid_inst,
    output wire [63:0] mem_wb_NPC,
    output wire [31:0] mem_wb_IR,
    output wire mem_wb_valid_inst
);

    reg stopped, fetch_disabled;
    reg f_valid, x_valid, m_valid, w_valid;
    reg [63:0] f_npc, x_npc, m_npc, w_npc;
    reg [31:0] f_ir, x_ir, m_ir, w_ir;
    reg [63:0] x_a, x_b, m_a, m_alu, w_data;
    reg [1:0] x_asel, x_bsel;
    reg [4:0] x_fn, x_dst, m_dst, w_dst;
    reg x_load, x_store, x_cond, x_jump;
    reg m_load, m_store;
    reg [3:0] x_status, m_status, w_status;

    wire [63:0] fetch_addr, fetch_data, i_addr, d_addr, d_data;
    wire [1:0] i_cmd, d_cmd;
    wire [6:0] rd_idx, fill_idx;
    wire [21:0] rd_tag, fill_tag;
    wire fill_en, cache_hit;
    wire [63:0] cached_data;
    wire [63:0] a_raw, b_raw, ex_alu, m_result;
    wire [1:0] a_select, b_select;
    wire [4:0] alu_fn, dest;
    wire load, store, cond, jump, halt, illegal, uses_a, uses_b;
    wire take_branch, mem_wait;
    wire mem_fault = m_valid && (m_load || m_store) && m_alu >= `MEM_SIZE_IN_BYTES;

    wire d_request = d_cmd != `BUS_NONE;
    wire i_allowed = !reset && !stopped && !fetch_disabled &&
                     fetch_addr < `MEM_SIZE_IN_BYTES;
    assign proc2mem_command = d_request ? d_cmd : i_allowed ? i_cmd : `BUS_NONE;
    assign proc2mem_addr = d_request ? d_addr : i_addr;
    assign proc2mem_data = d_data;

    wire [3:0] decoded_status = halt ? `HALTED_ON_HALT :
                               illegal ? `HALTED_ON_ILLEGAL : `NO_ERROR;
    wire x_terminal = x_valid && x_status != `NO_ERROR;
    wire redirect = x_valid && !x_terminal && take_branch && !mem_wait && !mem_fault;
    wire m_writes = m_valid && m_status == `NO_ERROR && m_dst != `ZERO_REG;
    wire x_writes = x_valid && !x_terminal && x_dst != `ZERO_REG;
    wire m_dep_a = m_writes && uses_a && m_dst == f_ir[25:21];
    wire m_dep_b = m_writes && uses_b && m_dst == f_ir[20:16];
    wire x_dep = x_writes && ((uses_a && x_dst == f_ir[25:21]) ||
                              (uses_b && x_dst == f_ir[20:16]));
    wire dependency = f_valid && (x_dep || (!FORWARD_MEM && (m_dep_a || m_dep_b)));
    wire may_fetch = !mem_wait && !dependency && !fetch_disabled &&
                     !x_terminal && !mem_fault && !stopped;

    if_stage fetch (
        .clock(clock), .reset(reset), .mem_wb_valid_inst(may_fetch),
        .ex_mem_take_branch(redirect), .ex_mem_target_pc(ex_alu),
        .Imem2proc_data(fetch_data), .Imem_valid(cache_hit),
        .if_NPC_out(if_NPC_out), .if_IR_out(if_IR_out),
        .proc2Imem_addr(fetch_addr), .if_valid_inst_out(if_valid_inst_out)
    );
    icache fetch_controller (
        .clock(clock), .reset(reset), .Imem2proc_response(d_request || !i_allowed ? 4'b0 : mem2proc_response),
        .Imem2proc_data(mem2proc_data), .Imem2proc_tag(mem2proc_tag),
        .proc2Icache_addr(fetch_addr), .cachemem_data(cached_data), .cachemem_valid(cache_hit),
        .proc2Imem_command(i_cmd), .proc2Imem_addr(i_addr),
        .Icache_data_out(fetch_data), .Icache_valid_out(),
        .current_index(rd_idx), .current_tag(rd_tag), .last_index(fill_idx),
        .last_tag(fill_tag), .data_write_enable(fill_en)
    );
    cachemem128x64 fetch_storage (
        .clock(clock), .reset(reset), .wr1_en(fill_en), .wr1_tag(fill_tag),
        .wr1_idx(fill_idx), .wr1_data(mem2proc_data), .rd1_tag(rd_tag),
        .rd1_idx(rd_idx), .rd1_data(cached_data), .rd1_valid(cache_hit)
    );

    id_stage decode (
        .clock(clock), .reset(reset), .if_id_IR(f_ir), .if_id_valid_inst(f_valid),
        .wb_reg_wr_en_out(pipeline_commit_wr_en), .wb_reg_wr_idx_out(pipeline_commit_wr_idx),
        .wb_reg_wr_data_out(pipeline_commit_wr_data), .id_ra_value_out(a_raw), .id_rb_value_out(b_raw),
        .id_opa_select_out(a_select), .id_opb_select_out(b_select),
        .id_dest_reg_idx_out(dest), .id_alu_func_out(alu_fn), .id_rd_mem_out(load),
        .id_wr_mem_out(store), .id_ldl_mem_out(), .id_stc_mem_out(),
        .id_cond_branch_out(cond), .id_uncond_branch_out(jump), .id_halt_out(halt),
        .id_cpuid_out(), .id_illegal_out(illegal), .id_valid_inst_out(),
        .id_uses_ra(uses_a), .id_uses_rb(uses_b)
    );
    ex_stage execute (
        .clock(clock), .reset(reset), .id_ex_NPC(x_npc), .id_ex_IR(x_ir),
        .id_ex_rega(x_a), .id_ex_regb(x_b), .id_ex_opa_select(x_asel),
        .id_ex_opb_select(x_bsel), .id_ex_alu_func(x_fn),
        .id_ex_cond_branch(x_cond), .id_ex_uncond_branch(x_jump),
        .ex_alu_result_out(ex_alu), .ex_take_branch_out(take_branch)
    );
    mem_stage memory_access (
        .clock(clock), .reset(reset), .ex_mem_rega(m_a), .ex_mem_alu_result(m_alu),
        .ex_mem_rd_mem(m_valid && m_load && !mem_fault && !stopped),
        .ex_mem_wr_mem(m_valid && m_store && !mem_fault && !stopped),
        .Dmem2proc_data(mem2proc_data), .Dmem2proc_tag(mem2proc_tag),
        .Dmem2proc_response(d_request ? mem2proc_response : 4'b0),
        .mem_result_out(m_result), .mem_stall_out(mem_wait),
        .proc2Dmem_command(d_cmd), .proc2Dmem_addr(d_addr), .proc2Dmem_data(d_data)
    );

    wire retire = !reset && !stopped && w_valid &&
                  (w_status == `NO_ERROR || w_status == `HALTED_ON_HALT);
    assign pipeline_completed_insts = {3'b0, retire};
    assign pipeline_error_status = !reset && !stopped && w_valid ? w_status : `NO_ERROR;
    assign pipeline_commit_NPC = w_npc;
    wb_stage writeback (
        .clock(clock), .reset(reset), .mem_wb_NPC(w_npc), .mem_wb_result(w_data),
        .mem_wb_take_branch(1'b0), .mem_wb_dest_reg_idx(w_dst), .mem_wb_valid_inst(retire),
        .reg_wr_data_out(pipeline_commit_wr_data), .reg_wr_idx_out(pipeline_commit_wr_idx),
        .reg_wr_en_out(pipeline_commit_wr_en)
    );

    assign {if_id_NPC, id_ex_NPC, ex_mem_NPC, mem_wb_NPC} = {f_npc, x_npc, m_npc, w_npc};
    assign {if_id_IR, id_ex_IR, ex_mem_IR, mem_wb_IR} = {f_ir, x_ir, m_ir, w_ir};
    assign {if_id_valid_inst, id_ex_valid_inst, ex_mem_valid_inst, mem_wb_valid_inst}
        = {f_valid, x_valid, m_valid, w_valid};

    always @(posedge clock) begin
        if (reset) begin
            {f_valid, x_valid, m_valid, w_valid} <= 0;
            stopped <= 0;
            fetch_disabled <= 0;
        end else if (!stopped) begin
            if (w_valid && w_status != `NO_ERROR) stopped <= 1;
            // Drain WB during a memory wait. Upstream stages keep their payloads.
            w_valid <= m_valid && !mem_wait;
            if (!mem_wait) begin
                {w_npc, w_ir, w_dst, w_data} <= {m_npc, m_ir, m_dst, m_result};
                w_status <= mem_fault ? `HALTED_ON_MEMORY_ERROR : m_status;
                m_valid <= x_valid && !mem_fault;
                {m_npc, m_ir, m_dst, m_a} <= {x_npc, x_ir, x_dst, x_a};
                m_alu <= x_jump ? x_npc : ex_alu;
                {m_load, m_store, m_status} <= {x_load, x_store, x_status};

                if (redirect || x_terminal || mem_fault) begin
                    f_valid <= 0;
                    x_valid <= 0;
                    if (x_terminal || mem_fault) fetch_disabled <= 1;
                end else begin
                    x_valid <= f_valid && !dependency;
                    if (!dependency) begin
                        {x_npc, x_ir, x_dst, x_fn} <= {f_npc, f_ir, dest, alu_fn};
                        {x_asel, x_bsel, x_load, x_store, x_cond, x_jump, x_status}
                            <= {a_select, b_select, load, store, cond, jump, decoded_status};
                        x_a <= FORWARD_MEM && m_dep_a ? m_result : a_raw;
                        x_b <= FORWARD_MEM && m_dep_b ? m_result : b_raw;
                        f_valid <= !fetch_disabled && if_valid_inst_out;
                        {f_npc, f_ir} <= {if_NPC_out, if_IR_out};
                    end
                end
            end
        end
    end


endmodule

`default_nettype wire
