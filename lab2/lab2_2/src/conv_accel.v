`timescale 1ns/1ps
`default_nettype none

// Lab 2.2: implement the accelerator in this module.
// README.md defines the numerical operation and the interface timing.
module conv_accel #(
    parameter integer IN_H   = 5,
    parameter integer IN_W   = 6,
    parameter integer IN_C   = 2,
    parameter integer OUT_C  = 3,
    parameter integer K_H    = 3,
    parameter integer K_W    = 3,
    parameter integer STRIDE = 1,
    parameter integer PAD    = 1,
    parameter integer MAC_LANES = 2
) (
    input  wire               clk,
    input  wire               rst_n,      // Synchronous, active-low reset

    input  wire               load_we,
    input  wire               load_sel,   // 0: input [y][x][ic]; 1: weight [oc][ky][kx][ic]
    input  wire        [15:0] load_addr,
    input  wire signed  [7:0] load_data,

    input  wire               start,
    output wire               busy,
    output wire               done,       // One-cycle pulse immediately after the final transfer edge

    output wire               out_valid,
    input  wire               out_ready,
    output wire signed [31:0] out_data    // Output order: [oy][ox][oc]
);

    localparam integer OUT_H = (IN_H + 2*PAD - K_H)/STRIDE + 1;
    localparam integer OUT_W = (IN_W + 2*PAD - K_W)/STRIDE + 1;
    localparam integer INPUTS = IN_H*IN_W*IN_C;
    localparam integer TAPS = K_H*K_W*IN_C;
    localparam integer WEIGHTS = OUT_C*TAPS;
    localparam integer TAP_BITS = TAPS > 1 ? $clog2(TAPS) : 1;
    localparam integer ROW_BITS = OUT_H > 1 ? $clog2(OUT_H) : 1;
    localparam integer COL_BITS = OUT_W > 1 ? $clog2(OUT_W) : 1;
    localparam integer CH_BITS = OUT_C > 1 ? $clog2(OUT_C) : 1;

    localparam integer TERM_BITS = $clog2(TAPS + MAC_LANES);
    localparam integer IY_BITS = $clog2(IN_H + 2*PAD + K_H + 1) + 1;
    localparam integer IX_BITS = $clog2(IN_W + 2*PAD + K_W + 1) + 1;
    localparam integer X_ADDR_BITS = INPUTS > 1 ? $clog2(INPUTS) : 1;
    localparam integer W_ADDR_BITS = WEIGHTS > 1 ? $clog2(WEIGHTS) : 1;
    localparam [TERM_BITS-1:0] CHANNELS = IN_C;
    localparam [TERM_BITS-1:0] ROW_TAPS = K_W*IN_C;
    localparam [TERM_BITS-1:0] KERNEL_COLS = K_W;

    reg signed [7:0] inputs [0:INPUTS-1];
    reg signed [7:0] weights [0:WEIGHTS-1];
    reg active, valid, finished;
    reg [ROW_BITS-1:0] oy;
    reg [COL_BITS-1:0] ox;
    reg [CH_BITS-1:0] oc;
    reg [TAP_BITS-1:0] tap;
    reg signed [31:0] sum;
    wire signed [31:0] partial [0:MAC_LANES];
    assign partial[0] = sum;

    assign busy = active;
    assign done = finished;
    assign out_valid = valid;
    assign out_data = sum;

    genvar lane;
    generate
        for (lane = 0; lane < MAC_LANES; lane = lane + 1) begin : mac
            // Keep division/modulo local to the width of a kernel index.
            wire [TERM_BITS-1:0] term = tap + lane;
            wire [TERM_BITS-1:0] ky = term/ROW_TAPS;
            wire [TERM_BITS-1:0] kx = (term/CHANNELS)%KERNEL_COLS;
            wire [TERM_BITS-1:0] channel = term%CHANNELS;
            wire signed [IY_BITS-1:0] iy = oy*STRIDE + ky - PAD;
            wire signed [IX_BITS-1:0] ix = ox*STRIDE + kx - PAD;
            wire [X_ADDR_BITS-1:0] xa = (iy*IN_W + ix)*IN_C + channel;
            wire [W_ADDR_BITS-1:0] wa = oc*TAPS + term;
            wire in_range = term < TAPS && iy >= 0 && iy < IN_H && ix >= 0 && ix < IN_W;
            wire signed [7:0] pixel = in_range ? inputs[xa] : 8'sd0;
            wire signed [7:0] weight = term < TAPS ? weights[wa] : 8'sd0;
            wire signed [15:0] product = pixel * weight;
            wire signed [31:0] extended_product = {{16{product[15]}}, product};
            assign partial[lane+1] = partial[lane] + extended_product;
        end
    endgenerate

    always @(posedge clk) begin
        if (rst_n && !active && !start && load_we) begin
            if (load_sel) weights[load_addr] <= load_data;
            else inputs[load_addr] <= load_data;
        end

        if (!rst_n) begin
            active <= 0;
            valid <= 0;
            finished <= 0;
            {oy, ox, oc, tap, sum} <= 0;
        end else begin
            finished <= 0;
            if (!active) begin
                if (start) begin
                    active <= 1;
                    {oy, ox, oc, tap, sum} <= 0;
                end
            end else if (!valid) begin
                sum <= partial[MAC_LANES];
                if (tap + MAC_LANES >= TAPS) valid <= 1;
                else tap <= tap + MAC_LANES;
            end else if (out_ready) begin
                valid <= 0;
                tap <= 0;
                sum <= 0;
                if (oc != OUT_C-1) oc <= oc + 1'b1;
                else begin
                    oc <= 0;
                    if (ox != OUT_W-1) ox <= ox + 1'b1;
                    else begin
                        ox <= 0;
                        if (oy != OUT_H-1) oy <= oy + 1'b1;
                        else begin
                            active <= 0;
                            finished <= 1;
                        end
                    end
                end
            end
        end
    end

endmodule

`default_nettype wire
