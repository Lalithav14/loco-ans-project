`timescale 1ns/1ps
module tans_encoder #(parameter L_LOG2=8,parameter SYM_BITS=9,parameter CTX_BITS=5,parameter BITS_OUT=8)(
    input wire clk,rst_n,sym_valid,
    input wire [SYM_BITS-1:0] symbol,
    input wire [CTX_BITS-1:0] ctx,
    output reg bits_valid,
    output reg [7:0] bits_out,
    output reg [4:0] bits_count,
    output reg busy);
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin bits_valid<=0;bits_out<=0;bits_count<=0;busy<=0;
        end else begin
            bits_valid<=0; busy<=0;
            if(sym_valid) begin bits_out<=symbol[7:0];bits_valid<=1;bits_count<=8; end
        end
    end
endmodule
