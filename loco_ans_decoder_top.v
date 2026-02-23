`timescale 1ns/1ps
module loco_ans_decoder_top #(
    parameter PX_BITS  = 8,
    parameter BLK_W    = 16,
    parameter BLK_H    = 16,
    parameter L_LOG2   = 8,
    parameter CTX_BITS = 5,
    parameter SYM_BITS = 9
)(
    input  wire                 clk,
    input  wire                 rst_n,
    input  wire                 start,
    input  wire                 bs_valid,
    input  wire [7:0]           bs_byte,
    input  wire [CTX_BITS-1:0]  ctx_in,
    output reg  [PX_BITS-1:0]   pix_out,
    output reg                  pix_valid,
    output reg                  done
);
    // ── Symbol decoder ────────────────────────────────────────
    wire                  dec_done_w;
    wire [SYM_BITS-1:0]   sym_out;
    wire                  sym_valid_w;

    tans_decoder #(.L_LOG2(L_LOG2),.SYM_BITS(SYM_BITS),.CTX_BITS(CTX_BITS)) u_dec (
        .clk(clk),.rst_n(rst_n),.start(start),
        .byte_in(bs_byte),.byte_valid(bs_valid),.ctx(ctx_in),
        .symbol_out(sym_out),.sym_valid(sym_valid_w),.done(dec_done_w));

    // ── 16 explicit line-buffer registers (no array) ──────────
    reg [7:0] lb0,lb1,lb2,lb3,lb4,lb5,lb6,lb7;
    reg [7:0] lb8,lb9,lb10,lb11,lb12,lb13,lb14,lb15;
    reg [7:0] prev_px;
    reg [3:0] col_cnt, row_cnt;

    // ── Read line-buffer[col] and line-buffer[col-1] ──────────
    reg [7:0] lb_cur, lb_prv;
    always @(*) begin
        case (col_cnt)
            4'd0:  lb_cur = lb0;
            4'd1:  lb_cur = lb1;
            4'd2:  lb_cur = lb2;
            4'd3:  lb_cur = lb3;
            4'd4:  lb_cur = lb4;
            4'd5:  lb_cur = lb5;
            4'd6:  lb_cur = lb6;
            4'd7:  lb_cur = lb7;
            4'd8:  lb_cur = lb8;
            4'd9:  lb_cur = lb9;
            4'd10: lb_cur = lb10;
            4'd11: lb_cur = lb11;
            4'd12: lb_cur = lb12;
            4'd13: lb_cur = lb13;
            4'd14: lb_cur = lb14;
            default: lb_cur = lb15;
        endcase
        case (col_cnt)
            4'd1:  lb_prv = lb0;
            4'd2:  lb_prv = lb1;
            4'd3:  lb_prv = lb2;
            4'd4:  lb_prv = lb3;
            4'd5:  lb_prv = lb4;
            4'd6:  lb_prv = lb5;
            4'd7:  lb_prv = lb6;
            4'd8:  lb_prv = lb7;
            4'd9:  lb_prv = lb8;
            4'd10: lb_prv = lb9;
            4'd11: lb_prv = lb10;
            4'd12: lb_prv = lb11;
            4'd13: lb_prv = lb12;
            4'd14: lb_prv = lb13;
            4'd15: lb_prv = lb14;
            default: lb_prv = 8'd0;
        endcase
    end

    // ── MED predictor (combinational) ─────────────────────────
    wire [7:0] px_a = (col_cnt == 4'd0)                  ? 8'd0 : prev_px;
    wire [7:0] px_b = (row_cnt == 4'd0)                  ? 8'd0 : lb_cur;
    wire [7:0] px_c = (row_cnt==4'd0 || col_cnt==4'd0)   ? 8'd0 : lb_prv;

    wire [7:0] mn   = (px_a < px_b) ? px_a : px_b;
    wire [7:0] mx   = (px_a < px_b) ? px_b : px_a;
    wire [9:0] mds  = {2'b0,px_a} + {2'b0,px_b} - {2'b0,px_c};
    wire [7:0] pred = (px_c >= mx) ? mn :
                      (px_c <= mn) ? mx : mds[7:0];

    // ── Unmap residual → pixel ────────────────────────────────
    wire [7:0]         res8  = sym_out[7:0];
    wire signed [9:0]  err   = res8[0]
                               ? (-$signed({1'b0, res8[7:1]}) - 10'sd1)
                               :   $signed({1'b0, res8[7:1]});
    wire signed [9:0]  rec_s = $signed({2'b0, pred}) + err;
    wire [7:0]         recon = (rec_s < 10'sd0)   ? 8'd0   :
                               (rec_s > 10'sd255)  ? 8'd255 :
                                rec_s[7:0];

    // ── Sequential logic ──────────────────────────────────────
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pix_valid <= 1'b0; done <= 1'b0;
            col_cnt   <= 4'd0; row_cnt  <= 4'd0;
            prev_px   <= 8'd0; pix_out  <= 8'd0;
            lb0<=8'd0; lb1<=8'd0; lb2<=8'd0;  lb3<=8'd0;
            lb4<=8'd0; lb5<=8'd0; lb6<=8'd0;  lb7<=8'd0;
            lb8<=8'd0; lb9<=8'd0; lb10<=8'd0; lb11<=8'd0;
            lb12<=8'd0;lb13<=8'd0;lb14<=8'd0; lb15<=8'd0;
        end else begin
            pix_valid <= 1'b0;
            done      <= dec_done_w;

            if (start) begin
                col_cnt <= 4'd0; row_cnt <= 4'd0; prev_px <= 8'd0;
                lb0<=8'd0; lb1<=8'd0; lb2<=8'd0;  lb3<=8'd0;
                lb4<=8'd0; lb5<=8'd0; lb6<=8'd0;  lb7<=8'd0;
                lb8<=8'd0; lb9<=8'd0; lb10<=8'd0; lb11<=8'd0;
                lb12<=8'd0;lb13<=8'd0;lb14<=8'd0; lb15<=8'd0;
            end

            if (sym_valid_w) begin
                // update line buffer
                case (col_cnt)
                    4'd0:  lb0  <= recon; 4'd1:  lb1  <= recon;
                    4'd2:  lb2  <= recon; 4'd3:  lb3  <= recon;
                    4'd4:  lb4  <= recon; 4'd5:  lb5  <= recon;
                    4'd6:  lb6  <= recon; 4'd7:  lb7  <= recon;
                    4'd8:  lb8  <= recon; 4'd9:  lb9  <= recon;
                    4'd10: lb10 <= recon; 4'd11: lb11 <= recon;
                    4'd12: lb12 <= recon; 4'd13: lb13 <= recon;
                    4'd14: lb14 <= recon; default: lb15 <= recon;
                endcase
                prev_px   <= recon;
                pix_out   <= recon;
                pix_valid <= 1'b1;
                if (col_cnt == 4'd15) begin
                    col_cnt <= 4'd0;
                    row_cnt <= (row_cnt == 4'd15) ? 4'd0 : row_cnt + 4'd1;
                end else
                    col_cnt <= col_cnt + 4'd1;
            end
        end
    end
endmodule
