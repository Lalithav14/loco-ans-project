// ============================================================
// loco_line_buffer.v — 16-pixel line buffer for 16x16 images
// Stores previous row pixels for above/above-left neighbors
// ============================================================
module loco_line_buffer(
    input  wire       clk, rst_n,
    input  wire       wr_en,
    input  wire [3:0] col,
    input  wire [7:0] wr_data,
    output reg  [7:0] rd_cur,    // above (same col)
    output reg  [7:0] rd_prev    // above-left (col-1)
);
    reg [7:0] lb0,lb1,lb2,lb3,lb4,lb5,lb6,lb7;
    reg [7:0] lb8,lb9,lb10,lb11,lb12,lb13,lb14,lb15;

    // Combinational read
    always @(*) begin
        case(col)
            4'd0:rd_cur=lb0;   4'd1:rd_cur=lb1;   4'd2:rd_cur=lb2;   4'd3:rd_cur=lb3;
            4'd4:rd_cur=lb4;   4'd5:rd_cur=lb5;   4'd6:rd_cur=lb6;   4'd7:rd_cur=lb7;
            4'd8:rd_cur=lb8;   4'd9:rd_cur=lb9;   4'd10:rd_cur=lb10; 4'd11:rd_cur=lb11;
            4'd12:rd_cur=lb12; 4'd13:rd_cur=lb13; 4'd14:rd_cur=lb14; default:rd_cur=lb15;
        endcase
        case(col)
            4'd1:rd_prev=lb0;   4'd2:rd_prev=lb1;   4'd3:rd_prev=lb2;   4'd4:rd_prev=lb3;
            4'd5:rd_prev=lb4;   4'd6:rd_prev=lb5;   4'd7:rd_prev=lb6;   4'd8:rd_prev=lb7;
            4'd9:rd_prev=lb8;   4'd10:rd_prev=lb9;  4'd11:rd_prev=lb10; 4'd12:rd_prev=lb11;
            4'd13:rd_prev=lb12; 4'd14:rd_prev=lb13; 4'd15:rd_prev=lb14; default:rd_prev=8'd0;
        endcase
    end

    // Synchronous write
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lb0<=0;lb1<=0;lb2<=0;lb3<=0;lb4<=0;lb5<=0;lb6<=0;lb7<=0;
            lb8<=0;lb9<=0;lb10<=0;lb11<=0;lb12<=0;lb13<=0;lb14<=0;lb15<=0;
        end else if (wr_en) begin
            case(col)
                4'd0:lb0<=wr_data;   4'd1:lb1<=wr_data;   4'd2:lb2<=wr_data;   4'd3:lb3<=wr_data;
                4'd4:lb4<=wr_data;   4'd5:lb5<=wr_data;   4'd6:lb6<=wr_data;   4'd7:lb7<=wr_data;
                4'd8:lb8<=wr_data;   4'd9:lb9<=wr_data;   4'd10:lb10<=wr_data; 4'd11:lb11<=wr_data;
                4'd12:lb12<=wr_data; 4'd13:lb13<=wr_data; 4'd14:lb14<=wr_data; default:lb15<=wr_data;
            endcase
        end
    end
endmodule
