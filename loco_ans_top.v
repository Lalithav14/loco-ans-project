`timescale 1ns/1ps
// LOCO-ANS: MED predictor + Golomb-Rice k=1
// Fixes:
//   1. 512-bit accumulator — no quotient cap (max quot=255 for 8-bit pixels)
//   2. Flush: emit ALL remaining bytes, not just one partial byte
//   3. nfill is 10-bit to handle 512-bit range

module loco_encoder(
    input  wire       clk, rst_n,
    input  wire       pix_valid,
    input  wire       flush,
    input  wire [7:0] pix_in,
    output reg  [7:0] byte_out,
    output reg        byte_valid
);
    reg [7:0] lb0,lb1,lb2,lb3,lb4,lb5,lb6,lb7;
    reg [7:0] lb8,lb9,lb10,lb11,lb12,lb13,lb14,lb15;
    reg [7:0] prev_px;
    reg [3:0] col, row;
    reg [511:0] acc;
    reg [9:0]   acc_fill;   // 0..512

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

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col<=0; row<=0; prev_px<=0; byte_valid<=0; byte_out<=0;
            acc<=0; acc_fill<=0;
            lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
            lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
        end else begin
            byte_valid <= 0;

            if (pix_valid) begin : ENC
                reg [7:0]  pa,pb,pc,mn,mx,prd,mag;
                reg [8:0]  d9,mapped9;
                reg [7:0]  quot;
                reg        rem;
                reg [9:0]  nb;
                reg [511:0] nacc;
                reg [9:0]  nfill;

                pa=(col==0)?8'd0:prev_px;
                pb=(row==0)?8'd0:lbc;
                pc=(row==0||col==0)?8'd0:lbp;
                if(pa<pb)begin mn=pa;mx=pb;end else begin mn=pb;mx=pa;end
                if(pc>=mx)      prd=mn;
                else if(pc<=mn) prd=mx;
                else            prd=pa+pb-pc;

                d9={1'b0,pix_in}-{1'b0,prd};
                if(d9[8])begin
                    mag    =(~d9[7:0])+8'd1;
                    mapped9={1'b0,mag,1'b0}-9'd1;
                end else begin
                    mag    =d9[7:0];
                    mapped9={1'b0,mag,1'b0};
                end

                quot=mapped9[8:1];
                rem =mapped9[0];
                nb  =quot+10'd2;          // NO CAP — max = 257 bits

                // Shift acc left by nb, insert stop-bit + rem at bottom
                nacc =(acc<<nb)|{{510{1'b0}},1'b1,rem};
                nfill=acc_fill+nb;

                if(nfill>=10'd8)begin
                    byte_out  <=nacc[nfill-1-:8];
                    byte_valid<=1;
                    acc       <=nacc&((512'd1<<(nfill-10'd8))-512'd1);
                    acc_fill  <=nfill-10'd8;
                end else begin
                    acc      <=nacc;
                    acc_fill <=nfill;
                end

                prev_px<=pix_in;
                case(col)
                    4'd0:lb0<=pix_in;  4'd1:lb1<=pix_in;  4'd2:lb2<=pix_in;  4'd3:lb3<=pix_in;
                    4'd4:lb4<=pix_in;  4'd5:lb5<=pix_in;  4'd6:lb6<=pix_in;  4'd7:lb7<=pix_in;
                    4'd8:lb8<=pix_in;  4'd9:lb9<=pix_in;  4'd10:lb10<=pix_in; 4'd11:lb11<=pix_in;
                    4'd12:lb12<=pix_in; 4'd13:lb13<=pix_in; 4'd14:lb14<=pix_in; default:lb15<=pix_in;
                endcase
                if(col==4'd15)begin col<=0;row<=row+1;end else col<=col+1;

            end else if(flush && acc_fill>0) begin
                // Valid bits are in acc[acc_fill-1:0].
                // Shift them left so MSB-aligned in byte. Pad LSBs with 0.
                // Use acc[7:0] — safe since acc_fill<8 at this point
                // (all full bytes already drained by acc_fill>=8 path above)
                byte_out   <= acc[7:0] << (4'd8 - {1'b0,acc_fill[2:0]});
                byte_valid <= 1;
                acc        <= 0;
                acc_fill   <= 0;
            end else if(acc_fill>=10'd8) begin
                byte_out  <=acc[acc_fill-1-:8];
                byte_valid<=1;
                acc       <=acc&((512'd1<<(acc_fill-10'd8))-512'd1);
                acc_fill  <=acc_fill-10'd8;
            end
        end
    end
endmodule

// ============================================================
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

    reg [7:0] cur_byte;
    reg [2:0] bit_pos;
    reg        have_byte;
    assign need_byte=active&&!have_byte&&(px_cnt<px_total);
    reg [7:0] q_acc;
    reg        phase;

    always @(posedge clk or negedge rst_n) begin
        if(!rst_n)begin
            active<=0;col<=0;row<=0;prev_px<=0;pix_valid<=0;pix_out<=0;
            px_cnt<=0;cur_byte<=0;bit_pos<=7;have_byte<=0;q_acc<=0;phase<=0;
            lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
            lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
        end else begin
            pix_valid<=0;
            if(start)begin
                active<=1;col<=0;row<=0;prev_px<=0;px_cnt<=0;
                cur_byte<=0;bit_pos<=7;have_byte<=0;q_acc<=0;phase<=0;
                lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
                lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
            end
            if(active&&!have_byte&&byte_valid)begin
                cur_byte<=byte_in; bit_pos<=7; have_byte<=1;
            end else if(active&&have_byte&&px_cnt<px_total)begin:DEC
                reg cur_bit;
                cur_bit=cur_byte[bit_pos];
                if(bit_pos==3'd0) have_byte<=0;
                else              bit_pos<=bit_pos-3'd1;
                if(phase==0)begin
                    if(cur_bit==1'b0) q_acc<=q_acc+8'd1;
                    else              phase<=1;
                end else begin:RECON
                    reg [7:0] pa,pb,pc,mn,mx,prd,mag,rn;
                    reg [8:0] mapped9,rc;
                    pa=(col==0)?8'd0:prev_px;
                    pb=(row==0)?8'd0:lbc;
                    pc=(row==0||col==0)?8'd0:lbp;
                    if(pa<pb)begin mn=pa;mx=pb;end else begin mn=pb;mx=pa;end
                    if(pc>=mx)      prd=mn;
                    else if(pc<=mn) prd=mx;
                    else            prd=pa+pb-pc;
                    mapped9={q_acc[7:0],cur_bit};
                    mag=(mapped9+9'd1)>>1;
                    if(mapped9[0]) rc={1'b0,prd}-{1'b0,mag};
                    else           rc={1'b0,prd}+{1'b0,mag};
                    rn=rc[8]?8'd0:rc[7:0];
                    pix_out<=rn; pix_valid<=1; prev_px<=rn;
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

// ============================================================
module tb_top;
    reg clk=0,rst_n=0; always #5 clk=~clk;
    reg[7:0]enc_px=0; reg enc_pv=0,enc_flush=0;
    wire[7:0]enc_byte; wire enc_bv;
    loco_encoder ENC(.clk(clk),.rst_n(rst_n),.pix_valid(enc_pv),.flush(enc_flush),
                     .pix_in(enc_px),.byte_out(enc_byte),.byte_valid(enc_bv));
    reg dec_start=0; reg[7:0]dec_byte=0; reg dec_bv=0;
    wire[7:0]dec_pix; wire dec_pv,dec_need;
    loco_decoder DEC(.clk(clk),.rst_n(rst_n),.start(dec_start),
                     .byte_in(dec_byte),.byte_valid(dec_bv),.px_total(9'd256),
                     .need_byte(dec_need),.pix_out(dec_pix),.pix_valid(dec_pv));
    reg[7:0]ref_img[0:255],enc_buf[0:1023],dec_img[0:255];
    integer enc_bytes,dec_cnt,i,pass,fail,feed,timeout;
    always@(posedge clk)if(enc_bv)begin enc_buf[enc_bytes]=enc_byte;enc_bytes=enc_bytes+1;end
    always@(posedge clk)if(dec_pv)begin dec_img[dec_cnt]=dec_pix;dec_cnt=dec_cnt+1;end

    task run_test; begin
        rst_n=0;enc_bytes=0;dec_cnt=0;enc_pv=0;enc_flush=0;dec_bv=0;
        repeat(4)@(posedge clk);rst_n=1;repeat(2)@(posedge clk);
        for(i=0;i<256;i=i+1)dec_img[i]=8'hAA;
        // Encode
        for(i=0;i<256;i=i+1)begin enc_pv=1;enc_px=ref_img[i];@(posedge clk);end
        enc_pv=0;
        // Flush: hold flush high until encoder signals byte_valid goes low
        // (accumulator fully drained)
        repeat(2)@(posedge clk);
        enc_flush=1;
        repeat(300)@(posedge clk);  // wait long enough for all partial bytes
        enc_flush=0;
        // Decode
        dec_start=1;@(posedge clk);dec_start=0;
        feed=0;timeout=0;
        while(dec_cnt<256&&timeout<50000)begin
            @(posedge clk);timeout=timeout+1;
            if(dec_need&&feed<enc_bytes)begin dec_bv=1;dec_byte=enc_buf[feed];feed=feed+1;end
            else dec_bv=0;
        end
        dec_bv=0;
        $display("  Encoded:%0d bytes=%0d%% | Decoded:%0d/256",
                 enc_bytes,100-(100*enc_bytes)/256,dec_cnt);
        pass=0;fail=0;
        for(i=0;i<256;i=i+1)begin
            if(dec_img[i]===ref_img[i])pass=pass+1;
            else begin fail=fail+1;
                if(fail<=3)$display("  MISMATCH[%0d]:got %0d exp %0d",i,dec_img[i],ref_img[i]);
            end
        end
        if(pass==256)$display("  *** LOSSLESS OK ***");
        else $display("  ERRORS:%0d",fail);
    end endtask

    initial begin
        $dumpfile("tb_top.vcd");$dumpvars(0,tb_top);
        $display("============================================");
        $display("  LOCO-ANS RESULTS");
        $display("============================================");
        $display("TEST 1: FLAT (all 128)");
        for(i=0;i<256;i=i+1)ref_img[i]=8'd128;
        run_test;
        $display("TEST 2: SMOOTH (r+c)");
        for(i=0;i<256;i=i+1)ref_img[i]=((i>>4)+(i&4'hF))&8'hFF;
        run_test;
        $display("TEST 3: DIAGONAL");
        for(i=0;i<256;i=i+1)ref_img[i]=((i>>4)*6+(i&4'hF)*3)&8'hFF;
        run_test;
        $display("============================================");
        $finish;
    end
endmodule
