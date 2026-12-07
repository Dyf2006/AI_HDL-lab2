`timescale 1ns/100ps
`default_nettype none

// Implement this module with synthesizable RTL.
module mem_stage (
    input wire clock,
    input wire reset,
    input wire [63:0] ex_mem_rega,
    input wire [63:0] ex_mem_alu_result,
    input wire ex_mem_rd_mem,
    input wire ex_mem_wr_mem,
    input wire [63:0] Dmem2proc_data,
    input wire [3:0] Dmem2proc_tag,
    input wire [3:0] Dmem2proc_response,
    output wire [63:0] mem_result_out,
    output wire mem_stall_out,
    output wire [1:0] proc2Dmem_command,
    output wire [63:0] proc2Dmem_addr,
    output wire [63:0] proc2Dmem_data
);


    reg [3:0] load_tag;
    wire returned = load_tag != 0 && load_tag == Dmem2proc_tag;
    assign proc2Dmem_addr = {ex_mem_alu_result[63:3], 3'b0};
    assign proc2Dmem_data = ex_mem_rega;
    assign proc2Dmem_command = reset ? `BUS_NONE :
                              ex_mem_wr_mem ? `BUS_STORE :
                              ex_mem_rd_mem && load_tag == 0 ? `BUS_LOAD : `BUS_NONE;
    assign mem_stall_out = (ex_mem_rd_mem && !returned) ||
                           (ex_mem_wr_mem && Dmem2proc_response == 0);
    assign mem_result_out = ex_mem_rd_mem ? Dmem2proc_data : ex_mem_alu_result;

    always @(posedge clock) begin
        if (reset || returned || !ex_mem_rd_mem) load_tag <= 0;
        else if (load_tag == 0 && Dmem2proc_response != 0)
            load_tag <= Dmem2proc_response;
    end

endmodule

`default_nettype wire
