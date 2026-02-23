`timescale 1ns/1ps

module tans_encode_table #(
    parameter L_LOG2   = 8,
    parameter SYM_BITS = 8,
    parameter CTX_BITS = 5
)(
    input  wire                     clk,
    input  wire [L_LOG2-1:0]        state_in,
    input  wire [SYM_BITS-1:0]      symbol,
    input  wire [CTX_BITS-1:0]      ctx,
    output reg  [L_LOG2-1:0]        state_out,
    output reg  [3:0]               nb_bits,
    output reg  [L_LOG2-1:0]        bias
);
    localparam L = (1 << L_LOG2);
    localparam TABLE_DEPTH = L * (1 << CTX_BITS);

    reg [L_LOG2+3:0] enc_table [0:TABLE_DEPTH-1];

    integer i, s, c;
    initial begin
        for (i = 0; i < TABLE_DEPTH; i = i + 1)
            enc_table[i] = 0;
        for (c = 0; c < (1<<CTX_BITS); c = c + 1) begin
            for (s = 0; s < L; s = s + 1) begin
                enc_table[c*L + s] = {4'd8, s[L_LOG2-1:0]};
            end
        end
    end

    wire [L_LOG2+CTX_BITS-1:0] addr = {ctx, state_in};

    always @(posedge clk) begin
        {nb_bits, state_out} <= enc_table[addr];
        bias                 <= state_in;
    end
endmodule


module tans_decode_table #(
    parameter L_LOG2   = 8,
    parameter SYM_BITS = 8,
    parameter CTX_BITS = 5
)(
    input  wire                     clk,
    input  wire [L_LOG2-1:0]        state_in,
    input  wire [CTX_BITS-1:0]      ctx,
    output reg  [L_LOG2-1:0]        state_out,
    output reg  [SYM_BITS-1:0]      symbol,
    output reg  [3:0]               nb_bits
);
    localparam L = (1 << L_LOG2);
    localparam TABLE_DEPTH = L * (1 << CTX_BITS);

    reg [L_LOG2+SYM_BITS+3:0] dec_table [0:TABLE_DEPTH-1];

    integer i, s, c;
    initial begin
        for (i = 0; i < TABLE_DEPTH; i = i + 1)
            dec_table[i] = 0;
        for (c = 0; c < (1<<CTX_BITS); c = c + 1) begin
            for (s = 0; s < L; s = s + 1) begin
                dec_table[c*L + s] = {4'd8, 8'd0, s[L_LOG2-1:0]};
            end
        end
    end

    wire [L_LOG2+CTX_BITS-1:0] addr = {ctx, state_in};

    always @(posedge clk) begin
        {nb_bits, symbol, state_out} <= dec_table[addr];
    end
endmodule
