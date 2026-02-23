`timescale 1ns/1ps

module bit_packer #(
    parameter IN_BITS  = 32,
    parameter OUT_BITS = 32,
    parameter DEPTH    = 64
)(
    input  wire                  clk,
    input  wire                  rst_n,
    input  wire [IN_BITS-1:0]    data_in,
    input  wire [5:0]            data_cnt,
    input  wire                  data_valid,
    input  wire                  flush,
    output reg  [OUT_BITS-1:0]   data_out,
    output reg                   out_valid,
    output reg                   full
);
    reg [63:0] accum;
    reg [6:0]  accum_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            accum     <= 0;
            accum_cnt <= 0;
            data_out  <= 0;
            out_valid <= 0;
            full      <= 0;
        end else begin
            out_valid <= 0;

            if (data_valid) begin
                accum     <= (accum << data_cnt) | data_in[IN_BITS-1 -: OUT_BITS];
                accum_cnt <= accum_cnt + data_cnt;
            end

            if (accum_cnt >= OUT_BITS || flush) begin
                data_out  <= accum[63:32];
                out_valid <= 1;
                accum     <= accum << OUT_BITS;
                accum_cnt <= (accum_cnt >= OUT_BITS) ? accum_cnt - OUT_BITS : 0;
            end

            full <= (accum_cnt >= (DEPTH - IN_BITS));
        end
    end
endmodule
