`timescale 1ns/1ps

// Minimal debug version — encode 8 pixels, trace every decoder cycle

module loco_encoder(
    input  wire       clk, rst_n, pix_valid,
    input  wire [7:0] pix_in,
    output reg  [7:0] byte_out,
    output reg        byte_valid
);
    reg [7:0] lb0,lb1,lb2,lb3,lb4,lb5,lb6,lb7;
    reg [7:0] lb8,lb9,lb10,lb11,lb12,lb13,lb14,lb15;
    reg [7:0] prev_px;
    reg [3:0] col, row;
    reg [39:0] acc;
    reg [5:0]  acc_fill;

    reg [7:0] lbc, lbp;
    always @(*) begin
        case(col)
            4'd0:lbc=lb0;4'd1:lbc=lb1;4'd2:lbc=lb2;4'd3:lbc=lb3;
            4'd4:lbc=lb4;4'd5:lbc=lb5;4'd6:lbc=lb6;4'd7:lbc=lb7;
            4'd8:lbc=lb8;4'd9:lbc=lb9;4'd10:lbc=lb10;4'd11:lbc=lb11;
            4'd12:lbc=lb12;4'd13:lbc=lb13;4'd14:lbc=lb14;default:lbc=lb15;
        endcase
        case(col)
            4'd1:lbp=lb0;4'd2:lbp=lb1;4'd3:lbp=lb2;4'd4:lbp=lb3;
            4'd5:lbp=lb4;4'd6:lbp=lb5;4'd7:lbp=lb6;4'd8:lbp=lb7;
            4'd9:lbp=lb8;4'd10:lbp=lb9;4'd11:lbp=lb10;4'd12:lbp=lb11;
            4'd13:lbp=lb12;4'd14:lbp=lb13;4'd15:lbp=lb14;default:lbp=8'd0;
        endcase
    end

    wire [7:0] pa   = (col==0)?8'd0:prev_px;
    wire [7:0] pb   = (row==0)?8'd0:lbc;
    wire [7:0] pc   = (row==0||col==0)?8'd0:lbp;
    wire [7:0] mn=(pa<pb)?pa:pb; wire [7:0] mx=(pa<pb)?pb:pa;
    wire [9:0] mds={2'b0,pa}+{2'b0,pb}-{2'b0,pc};
    wire [7:0] pred=(pc>=mx)?mn:(pc<=mn)?mx:mds[7:0];

    wire [8:0] diff  = {1'b0,pix_in}-{1'b0,pred};
    wire       isneg = diff[8];
    wire [7:0] mag   = isneg?(~diff[7:0]+8'd1):diff[7:0];
    wire [7:0] mapped= isneg?(mag*8'd2-8'd1):(mag*8'd2);
    wire [6:0] quot  = mapped[7:1];
    wire       rem   = mapped[0];
    wire [5:0] nbits = (quot>6'd29)?6'd31:(quot[5:0]+6'd2);
    wire [39:0] nacc = pix_valid?((acc<<nbits)|{{38{1'b0}},1'b1,rem}):acc;
    wire [5:0]  nfill= pix_valid?(acc_fill+nbits):acc_fill;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col<=0;row<=0;prev_px<=0;byte_valid<=0;byte_out<=0;acc<=0;acc_fill<=0;
            lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
            lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
        end else begin
            byte_valid<=0;
            if (pix_valid) begin
                $display("ENC px=%0d pred=%0d err=%0d mapped=%0d quot=%0d rem=%0d nbits=%0d",
                         pix_in,pred,$signed(diff[8:0]),mapped,quot,rem,nbits);
                prev_px<=pix_in;
                case(col)4'd0:lb0<=pix_in;4'd1:lb1<=pix_in;4'd2:lb2<=pix_in;4'd3:lb3<=pix_in;
                         4'd4:lb4<=pix_in;4'd5:lb5<=pix_in;4'd6:lb6<=pix_in;4'd7:lb7<=pix_in;
                         4'd8:lb8<=pix_in;4'd9:lb9<=pix_in;4'd10:lb10<=pix_in;4'd11:lb11<=pix_in;
                         4'd12:lb12<=pix_in;4'd13:lb13<=pix_in;4'd14:lb14<=pix_in;default:lb15<=pix_in;endcase
                if(col==4'd15)begin col<=0;row<=row+1;end else col<=col+1;
            end
            if (nfill>=6'd8) begin
                $display("ENC byte_out=0x%02h (fill was %0d)",nacc[nfill-1-:8],nfill);
                byte_out   <= nacc[nfill-1-:8];
                byte_valid <= 1;
                acc        <= nacc & ((40'd1<<(nfill-6'd8))-40'd1);
                acc_fill   <= nfill-6'd8;
            end else begin acc<=nacc; acc_fill<=nfill; end
        end
    end
endmodule

module loco_decoder(
    input  wire        clk, rst_n, start,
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
    reg [3:0] col,row;
    reg        active;
    reg [8:0]  px_cnt;

    reg [7:0] lbc,lbp;
    always @(*) begin
        case(col)4'd0:lbc=lb0;4'd1:lbc=lb1;4'd2:lbc=lb2;4'd3:lbc=lb3;
                 4'd4:lbc=lb4;4'd5:lbc=lb5;4'd6:lbc=lb6;4'd7:lbc=lb7;
                 4'd8:lbc=lb8;4'd9:lbc=lb9;4'd10:lbc=lb10;4'd11:lbc=lb11;
                 4'd12:lbc=lb12;4'd13:lbc=lb13;4'd14:lbc=lb14;default:lbc=lb15;endcase
        case(col)4'd1:lbp=lb0;4'd2:lbp=lb1;4'd3:lbp=lb2;4'd4:lbp=lb3;
                 4'd5:lbp=lb4;4'd6:lbp=lb5;4'd7:lbp=lb6;4'd8:lbp=lb7;
                 4'd9:lbp=lb8;4'd10:lbp=lb9;4'd11:lbp=lb10;4'd12:lbp=lb11;
                 4'd13:lbp=lb12;4'd14:lbp=lb13;4'd15:lbp=lb14;default:lbp=8'd0;endcase
    end

    wire [7:0] pa  =(col==0)?8'd0:prev_px;
    wire [7:0] pb  =(row==0)?8'd0:lbc;
    wire [7:0] pc  =(row==0||col==0)?8'd0:lbp;
    wire [7:0] mn  =(pa<pb)?pa:pb; wire [7:0] mx=(pa<pb)?pb:pa;
    wire [9:0] mds ={2'b0,pa}+{2'b0,pb}-{2'b0,pc};
    wire [7:0] pred=(pc>=mx)?mn:(pc<=mn)?mx:mds[7:0];

    reg [7:0] cur_byte;
    reg [2:0] bit_pos;
    reg        have_byte;
    assign need_byte = active && !have_byte && (px_cnt < px_total);
    wire cur_bit = cur_byte[bit_pos];

    reg [6:0] q_acc;
    reg        phase;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active<=0;col<=0;row<=0;prev_px<=0;pix_valid<=0;pix_out<=0;
            px_cnt<=0;cur_byte<=0;bit_pos<=7;have_byte<=0;q_acc<=0;phase<=0;
            lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
            lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
        end else begin
            pix_valid<=0;
            if (start) begin
                active<=1;col<=0;row<=0;prev_px<=0;px_cnt<=0;
                cur_byte<=0;bit_pos<=7;have_byte<=0;q_acc<=0;phase<=0;
                lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
                lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
            end
            if (active && !have_byte && byte_valid) begin
                $display("DEC load byte=0x%02h",byte_in);
                cur_byte<=byte_in; bit_pos<=7; have_byte<=1;
            end
            if (active && have_byte && px_cnt<px_total) begin
                $display("DEC bit_pos=%0d cur_bit=%0d phase=%0d q_acc=%0d pred=%0d",
                         bit_pos,cur_bit,phase,q_acc,pred);
                if (bit_pos==3'd0) have_byte<=0;
                else               bit_pos<=bit_pos-3'd1;

                if (phase==0) begin
                    if (cur_bit==1'b0) q_acc<=q_acc+7'd1;
                    else               phase<=1;
                end else begin
                    begin : recon
                        reg [7:0] mp,mg,rn; reg [8:0] rc;
                        mp={q_acc,cur_bit};
                        mg=(mp+8'd1)>>1;
                        rc=mp[0]?({1'b0,pred}-{1'b0,mg}):({1'b0,pred}+{1'b0,mg});
                        rn=rc[8]?8'd0:rc[7:0];
                        $display("DEC PIXEL px_cnt=%0d mapped=%0d mg=%0d pred=%0d recon=%0d",
                                 px_cnt,mp,mg,pred,rn);
                        pix_out<=rn; pix_valid<=1; prev_px<=rn;
                        case(col)4'd0:lb0<=rn;4'd1:lb1<=rn;4'd2:lb2<=rn;4'd3:lb3<=rn;
                                 4'd4:lb4<=rn;4'd5:lb5<=rn;4'd6:lb6<=rn;4'd7:lb7<=rn;
                                 4'd8:lb8<=rn;4'd9:lb9<=rn;4'd10:lb10<=rn;4'd11:lb11<=rn;
                                 4'd12:lb12<=rn;4'd13:lb13<=rn;4'd14:lb14<=rn;default:lb15<=rn;endcase
                        if(col==4'd15)begin col<=0;row<=row+1;end else col<=col+1;
                        px_cnt<=px_cnt+9'd1;
                    end
                    q_acc<=7'd0; phase<=0;
                end
            end
        end
    end
endmodule

module tb_top;
    reg clk=0,rst_n=0; always #5 clk=~clk;

    reg [7:0] enc_px=0; reg enc_pv=0;
    wire [7:0] enc_byte; wire enc_bv;
    loco_encoder ENC(.clk(clk),.rst_n(rst_n),.pix_valid(enc_pv),.pix_in(enc_px),
                     .byte_out(enc_byte),.byte_valid(enc_bv));

    reg dec_start=0; reg [7:0] dec_byte=0; reg dec_bv=0;
    wire [7:0] dec_pix; wire dec_pv; wire dec_need;
    loco_decoder DEC(.clk(clk),.rst_n(rst_n),.start(dec_start),
                     .byte_in(dec_byte),.byte_valid(dec_bv),
                     .px_total(9'd4),.need_byte(dec_need),
                     .pix_out(dec_pix),.pix_valid(dec_pv));

    // Simple: encode 4 pixels, collect bytes, feed all at once
    reg [7:0] ref_img[0:3];
    reg [7:0] enc_buf[0:15];
    reg [7:0] dec_img[0:3];
    integer enc_bytes=0,dec_cnt=0,i;

    always @(posedge clk) if(enc_bv) begin enc_buf[enc_bytes]=enc_byte; enc_bytes=enc_bytes+1; end
    always @(posedge clk) if(dec_pv) begin dec_img[dec_cnt]=dec_pix; dec_cnt=dec_cnt+1; end

    initial begin
        ref_img[0]=0; ref_img[1]=3; ref_img[2]=6; ref_img[3]=9;
        rst_n=0; repeat(4)@(posedge clk); rst_n=1; repeat(2)@(posedge clk);

        $display("=== ENCODING 4 PIXELS: 0,3,6,9 ===");
        for(i=0;i<4;i=i+1) begin enc_pv=1; enc_px=ref_img[i]; @(posedge clk); end
        enc_pv=0; repeat(5)@(posedge clk);
        $display("Total encoded bytes: %0d",enc_bytes);

        $display("=== DECODING ===");
        dec_start=1; @(posedge clk); dec_start=0; @(posedge clk);
        // Feed ALL bytes immediately
        for(i=0;i<enc_bytes;i=i+1) begin
            dec_bv=1; dec_byte=enc_buf[i]; @(posedge clk);
        end
        dec_bv=0;
        repeat(50)@(posedge clk);

        $display("=== RESULTS ===");
        for(i=0;i<4;i=i+1)
            $display("px[%0d]: ref=%0d dec=%0d %s",i,ref_img[i],dec_img[i],
                     dec_img[i]===ref_img[i]?"OK":"MISMATCH");
        $finish;
    end
endmodule
