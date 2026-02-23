// ============================================================
// loco_enc_top.v — LOCO-ANS Encoder Top
// Pipeline: pixel in → MED predict → Rice k=1 encode → bytes out
// Interface: 1 pixel/clock in, variable bytes out
// flush: assert after last pixel to drain accumulator
// ============================================================

module loco_enc_top(
    input  wire       clk, rst_n,
    input  wire       pix_valid,   // new pixel this cycle
    input  wire       flush,       // drain remaining bits after last pixel
    input  wire [7:0] pix_in,
    output reg  [7:0] byte_out,
    output reg        byte_valid   // byte_out is valid this cycle
);
    // Position tracking
    reg [3:0] col, row;
    reg [7:0] prev_px;  // left neighbor

    // Line buffer wires
    wire [7:0] lb_cur, lb_prev;
    loco_line_buffer LB(
        .clk(clk), .rst_n(rst_n),
        .wr_en(pix_valid),
        .col(col),
        .wr_data(pix_in),
        .rd_cur(lb_cur),
        .rd_prev(lb_prev)
    );

    // Neighbor selection
    wire [7:0] a  = (col==0)            ? 8'd0 : prev_px;  // left
    wire [7:0] b  = (row==0)            ? 8'd0 : lb_cur;   // above
    wire [7:0] c  = (row==0||col==0)    ? 8'd0 : lb_prev;  // above-left

    // MED predictor
    wire [7:0] pred;
    loco_predictor PRED(.a(a), .b(b), .c(c), .pred(pred));

    // Rice encoder accumulator (512-bit, no quotient cap for 8-bit pixels)
    reg [511:0] acc;
    reg [9:0]   acc_fill;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col<=0; row<=0; prev_px<=0;
            byte_valid<=0; byte_out<=0;
            acc<=0; acc_fill<=0;
        end else begin
            byte_valid <= 0;

            if (pix_valid) begin : ENC
                // All blocking — avoids Icarus wire evaluation issues
                reg [8:0]   d9;        // signed diff
                reg [7:0]   mag;       // |error|
                reg [8:0]   mapped9;   // Rice mapped value (0..510)
                reg [7:0]   quot;      // quotient (0..255)
                reg         rem;       // remainder (1 bit)
                reg [9:0]   nb;        // bits for this symbol = quot+2
                reg [511:0] nacc;
                reg [9:0]   nfill;

                // Signed residual → mapped
                d9 = {1'b0,pix_in} - {1'b0,pred};
                if (d9[8]) begin                          // negative error
                    mag     = (~d9[7:0]) + 8'd1;
                    mapped9 = {1'b0,mag,1'b0} - 9'd1;    // 2*mag-1 (odd)
                end else begin                            // positive/zero
                    mag     = d9[7:0];
                    mapped9 = {1'b0,mag,1'b0};            // 2*mag   (even)
                end

                // Rice k=1: quot=mapped>>1, rem=mapped[0]
                quot = mapped9[8:1];
                rem  = mapped9[0];
                nb   = {2'b0,quot} + 10'd2;   // quot zeros + stop + rem

                // Accumulate: shift left nb, OR in stop(1)+rem at bottom
                nacc  = (acc << nb) | {{510{1'b0}}, 1'b1, rem};
                nfill = acc_fill + nb;

                // Emit byte if ready
                if (nfill >= 10'd8) begin
                    byte_out   <= nacc[nfill-1-:8];
                    byte_valid <= 1;
                    acc        <= nacc & ((512'd1<<(nfill-10'd8))-512'd1);
                    acc_fill   <= nfill - 10'd8;
                end else begin
                    acc      <= nacc;
                    acc_fill <= nfill;
                end

                // Update position and left-neighbor
                prev_px <= pix_in;
                if (col==4'd15) begin col<=0; row<=row+1; end
                else col<=col+1;

            end else if (flush && acc_fill>0) begin
                // Pad remaining bits to MSB of byte, emit
                byte_out   <= acc[7:0] << (4'd8 - {1'b0,acc_fill[2:0]});
                byte_valid <= 1;
                acc        <= 0;
                acc_fill   <= 0;
            end else if (acc_fill >= 10'd8) begin
                // Drain full bytes when idle
                byte_out   <= acc[acc_fill-1-:8];
                byte_valid <= 1;
                acc        <= acc & ((512'd1<<(acc_fill-10'd8))-512'd1);
                acc_fill   <= acc_fill - 10'd8;
            end
        end
    end
endmodule
