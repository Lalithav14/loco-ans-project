// ============================================================
// loco_predictor.v — MED (Median Edge Detector) predictor
// Inputs:  a=left, b=above, c=above-left (all 8-bit)
// Output:  pred = MED(a,b,c)
// Pure combinational — no clock
// ============================================================
module loco_predictor(
    input  wire [7:0] a,     // left neighbor
    input  wire [7:0] b,     // above neighbor
    input  wire [7:0] c,     // above-left neighbor
    output reg  [7:0] pred
);
    wire [7:0] mn = (a < b) ? a : b;
    wire [7:0] mx = (a < b) ? b : a;

    always @(*) begin
        if      (c >= mx) pred = mn;
        else if (c <= mn) pred = mx;
        else              pred = a + b - c;
    end
endmodule
