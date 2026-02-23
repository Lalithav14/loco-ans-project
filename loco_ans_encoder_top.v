`timescale 1ns/1ps
module loco_ans_encoder_top #(
    parameter PX_BITS=8, parameter BLK_W=16, parameter BLK_H=16,
    parameter L_LOG2=8,  parameter CTX_BITS=5, parameter SYM_BITS=9
)(
    input  wire                 clk, rst_n, pix_valid,
    input  wire [PX_BITS-1:0]  pix_in,
    output reg  [31:0]          bs_out,
    output reg                  bs_valid, bs_done,
    output wire                 busy
);
    reg [3:0] col_cnt, row_cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin col_cnt<=0; row_cnt<=0; end
        else if (pix_valid) begin
            if (col_cnt==BLK_W-1) begin col_cnt<=0; row_cnt<=(row_cnt==BLK_H-1)?0:row_cnt+1; end
            else col_cnt<=col_cnt+1;
        end
    end
    wire [SYM_BITS-1:0] residual;
    wire [CTX_BITS-1:0] ctx;
    wire pred_valid;
    loco_predictor #(.PX_BITS(PX_BITS),.BLK_W(BLK_W),.BLK_H(BLK_H),.CTX_BITS(CTX_BITS))
    u_pred(.clk(clk),.rst_n(rst_n),.pix_valid(pix_valid),.pix_in(pix_in),
           .col(col_cnt),.row(row_cnt),.residual(residual),.ctx_out(ctx),.out_valid(pred_valid));
    wire enc_byte_valid, enc_busy;
    wire [7:0] enc_byte;
    wire [4:0] enc_cnt;
    wire feed_enc = pred_valid && !enc_busy;
    tans_encoder #(.L_LOG2(L_LOG2),.SYM_BITS(SYM_BITS),.CTX_BITS(CTX_BITS),.BITS_OUT(8))
    u_enc(.clk(clk),.rst_n(rst_n),.sym_valid(feed_enc),.symbol(residual),.ctx(ctx),
          .bits_valid(enc_byte_valid),.bits_out(enc_byte),.bits_count(enc_cnt),.busy(enc_busy));
    reg [31:0] pack_reg;
    reg [1:0]  pack_idx;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin pack_reg<=0; pack_idx<=0; bs_out<=0; bs_valid<=0; bs_done<=0; end
        else begin
            bs_valid<=0; bs_done<=0;
            if (enc_byte_valid) begin
                case (pack_idx)
                    2'd0: pack_reg[31:24]<=enc_byte;
                    2'd1: pack_reg[23:16]<=enc_byte;
                    2'd2: pack_reg[15:8] <=enc_byte;
                    2'd3: begin bs_out<={pack_reg[31:8],enc_byte}; bs_valid<=1; end
                endcase
                pack_idx<=(pack_idx==3)?0:pack_idx+1;
            end
        end
    end
    assign busy = enc_busy | pred_valid;
endmodule
