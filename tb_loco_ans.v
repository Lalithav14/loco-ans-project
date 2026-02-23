// ============================================================
// tb_loco_ans.v — Testbench for LOCO-ANS multi-file design
// Tests: FLAT, SMOOTH, DIAGONAL images
// ============================================================
`timescale 1ns/1ps

module tb_loco_ans;
    reg clk=0, rst_n=0; always #5 clk=~clk;

    // Encoder
    reg [7:0] enc_px=0; reg enc_pv=0, enc_flush=0;
    wire [7:0] enc_byte; wire enc_bv;
    loco_enc_top ENC(
        .clk(clk), .rst_n(rst_n),
        .pix_valid(enc_pv), .flush(enc_flush),
        .pix_in(enc_px),
        .byte_out(enc_byte), .byte_valid(enc_bv)
    );

    // Decoder
    reg dec_start=0; reg [7:0] dec_byte=0; reg dec_bv=0;
    wire [7:0] dec_pix; wire dec_pv, dec_need;
    loco_dec_top DEC(
        .clk(clk), .rst_n(rst_n),
        .start(dec_start),
        .byte_in(dec_byte), .byte_valid(dec_bv),
        .px_total(9'd256),
        .need_byte(dec_need),
        .pix_out(dec_pix), .pix_valid(dec_pv)
    );

    reg [7:0] ref_img[0:255], enc_buf[0:1023], dec_img[0:255];
    integer   enc_bytes, dec_cnt, i, pass, fail, feed, timeout;

    always @(posedge clk) if(enc_bv) begin enc_buf[enc_bytes]=enc_byte; enc_bytes=enc_bytes+1; end
    always @(posedge clk) if(dec_pv) begin dec_img[dec_cnt]=dec_pix;   dec_cnt=dec_cnt+1;    end

    task run_test; begin
        // Reset
        rst_n=0; enc_bytes=0; dec_cnt=0;
        enc_pv=0; enc_flush=0; dec_bv=0;
        repeat(4)@(posedge clk); rst_n=1; repeat(2)@(posedge clk);
        for(i=0;i<256;i=i+1) dec_img[i]=8'hAA;

        // Encode
        for(i=0;i<256;i=i+1) begin
            enc_pv=1; enc_px=ref_img[i]; @(posedge clk);
        end
        enc_pv=0;
        // Flush accumulator
        repeat(2)@(posedge clk);
        enc_flush=1; repeat(300)@(posedge clk);
        enc_flush=0;

        // Decode: feed bytes on need_byte handshake
        dec_start=1; @(posedge clk); dec_start=0;
        feed=0; timeout=0;
        while (dec_cnt<256 && timeout<50000) begin
            @(posedge clk); timeout=timeout+1;
            if (dec_need && feed<enc_bytes) begin
                dec_bv=1; dec_byte=enc_buf[feed]; feed=feed+1;
            end else dec_bv=0;
        end
        dec_bv=0;

        // Report
        $display("  Encoded: %0d bytes = %0d%% compression | Decoded: %0d/256",
                 enc_bytes, 100-(100*enc_bytes)/256, dec_cnt);
        pass=0; fail=0;
        for(i=0;i<256;i=i+1) begin
            if (dec_img[i]===ref_img[i]) pass=pass+1;
            else begin
                fail=fail+1;
                if (fail<=3) $display("  MISMATCH[%0d]: got %0d exp %0d",
                                      i, dec_img[i], ref_img[i]);
            end
        end
        if (pass==256) $display("  *** LOSSLESS OK ***");
        else           $display("  ERRORS: %0d", fail);
    end endtask

    initial begin
        $dumpfile("tb_loco_ans.vcd"); $dumpvars(0,tb_loco_ans);
        $display("============================================");
        $display("  LOCO-ANS MULTI-FILE TEST");
        $display("============================================");

        $display("TEST 1: FLAT (all 128) — expect ~69%%");
        for(i=0;i<256;i=i+1) ref_img[i]=8'd128;
        run_test;

        $display("TEST 2: SMOOTH (r+c) — expect ~63%%");
        for(i=0;i<256;i=i+1) ref_img[i]=((i>>4)+(i&4'hF))&8'hFF;
        run_test;

        $display("TEST 3: DIAGONAL — expect ~3%%");
        for(i=0;i<256;i=i+1) ref_img[i]=((i>>4)*6+(i&4'hF)*3)&8'hFF;
        run_test;

        $display("============================================");
        $finish;
    end
endmodule
