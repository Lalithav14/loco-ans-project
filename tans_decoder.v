`timescale 1ns/1ps
module tans_decoder #(parameter L_LOG2=8,parameter SYM_BITS=9,parameter CTX_BITS=5)(
    input wire clk,rst_n,start,byte_valid,
    input wire [7:0] byte_in,
    input wire [CTX_BITS-1:0] ctx,
    output reg [SYM_BITS-1:0] symbol_out,
    output reg sym_valid,done);
    reg active;
    always @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin active<=0;sym_valid<=0;done<=0;symbol_out<=0;
        end else begin
            sym_valid<=0; done<=0;
            if(start) active<=1;
            if(active && byte_valid) begin
                symbol_out<={{(SYM_BITS-8){1'b0}},byte_in};
                sym_valid<=1;
            end
        end
    end
endmodule
