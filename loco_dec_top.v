// ============================================================
// loco_dec_top.v — LOCO-ANS Decoder
// Line buffer inlined (not submodule) to avoid NBA timing issue:
// pix_out<=rn is NBA, so submodule would get old value at wr_data.
// Inline writes lb registers with the correct rn value directly.
// ============================================================

module loco_dec_top(
    input  wire        clk, rst_n,
    input  wire        start,
    input  wire [7:0]  byte_in,
    input  wire        byte_valid,
    input  wire [8:0]  px_total,
    output wire        need_byte,
    output reg  [7:0]  pix_out,
    output reg         pix_valid
);
    reg [7:0] lb0,lb1,lb2,lb3,lb4,lb5,lb6,lb7;
    reg [7:0] lb8,lb9,lb10,lb11,lb12,lb13,lb14,lb15;
    reg [7:0] prev_px;
    reg [3:0] col, row;
    reg        active;
    reg [8:0]  px_cnt;

    // Line buffer combinatorial read
    reg [7:0] lbc, lbp;
    always @(*) begin
        case(col)
            4'd0:lbc=lb0;  4'd1:lbc=lb1;  4'd2:lbc=lb2;  4'd3:lbc=lb3;
            4'd4:lbc=lb4;  4'd5:lbc=lb5;  4'd6:lbc=lb6;  4'd7:lbc=lb7;
            4'd8:lbc=lb8;  4'd9:lbc=lb9;  4'd10:lbc=lb10; 4'd11:lbc=lb11;
            4'd12:lbc=lb12; 4'd13:lbc=lb13; 4'd14:lbc=lb14; default:lbc=lb15;
        endcase
        case(col)
            4'd1:lbp=lb0;  4'd2:lbp=lb1;  4'd3:lbp=lb2;  4'd4:lbp=lb3;
            4'd5:lbp=lb4;  4'd6:lbp=lb5;  4'd7:lbp=lb6;  4'd8:lbp=lb7;
            4'd9:lbp=lb8;  4'd10:lbp=lb9; 4'd11:lbp=lb10; 4'd12:lbp=lb11;
            4'd13:lbp=lb12; 4'd14:lbp=lb13; 4'd15:lbp=lb14; default:lbp=8'd0;
        endcase
    end

    // MED predictor (inline — combinatorial)
    wire [7:0] a   = (col==0)         ? 8'd0 : prev_px;
    wire [7:0] b   = (row==0)         ? 8'd0 : lbc;
    wire [7:0] c   = (row==0||col==0) ? 8'd0 : lbp;
    wire [7:0] mn  = (a < b) ? a : b;
    wire [7:0] mx  = (a < b) ? b : a;
    wire [7:0] pred = (c>=mx) ? mn : (c<=mn) ? mx : (a+b-c);

    // Bit reader
    reg [7:0] cur_byte;
    reg [2:0] bit_pos;
    reg        have_byte;
    assign need_byte = active && !have_byte && (px_cnt < px_total);

    reg [7:0] q_acc;
    reg        phase;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active<=0; col<=0; row<=0; prev_px<=0; pix_valid<=0; pix_out<=0;
            px_cnt<=0; cur_byte<=0; bit_pos<=7; have_byte<=0; q_acc<=0; phase<=0;
            lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
            lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
        end else begin
            pix_valid <= 0;
            if (start) begin
                active<=1; col<=0; row<=0; prev_px<=0; px_cnt<=0;
                cur_byte<=0; bit_pos<=7; have_byte<=0; q_acc<=0; phase<=0;
                lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
                lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
            end

            if (active && !have_byte && byte_valid) begin
                cur_byte<=byte_in; bit_pos<=7; have_byte<=1;
            end else if (active && have_byte && px_cnt<px_total) begin : DEC
                reg cur_bit;
                cur_bit = cur_byte[bit_pos];
                if (bit_pos==3'd0) have_byte<=0;
                else               bit_pos<=bit_pos-3'd1;

                if (phase==0) begin
                    if (cur_bit==1'b0) q_acc<=q_acc+8'd1;
                    else               phase<=1;
                end else begin : RECON
                    reg [8:0] mapped9, rc;
                    reg [7:0] mag, rn;
                    mapped9 = {q_acc[7:0], cur_bit};
                    mag     = (mapped9+9'd1)>>1;
                    if (mapped9[0]) rc={1'b0,pred}-{1'b0,mag};
                    else            rc={1'b0,pred}+{1'b0,mag};
                    rn = rc[8]?8'd0:rc[7:0];

                    pix_out   <= rn;
                    pix_valid <= 1;
                    prev_px   <= rn;

                    // Write line buffer directly with rn (not pix_out which is NBA)
                    case(col)
                        4'd0:lb0<=rn; 4'd1:lb1<=rn; 4'd2:lb2<=rn; 4'd3:lb3<=rn;
                        4'd4:lb4<=rn; 4'd5:lb5<=rn; 4'd6:lb6<=rn; 4'd7:lb7<=rn;
                        4'd8:lb8<=rn; 4'd9:lb9<=rn; 4'd10:lb10<=rn; 4'd11:lb11<=rn;
                        4'd12:lb12<=rn; 4'd13:lb13<=rn; 4'd14:lb14<=rn; default:lb15<=rn;
                    endcase
                    if(col==4'd15)begin col<=0;row<=row+1;end else col<=col+1;
                    px_cnt<=px_cnt+9'd1;
                    q_acc<=8'd0; phase<=0;
                end
            end
        end
    end
endmodule
