`timescale 1ns / 1ps
// 7-Segment 8자리 표시 모듈
// 8자리 순차 스캔 및 선택 자리 구동 (5주차 실습 코드와 같은 방식)
module seg8_driver (
    input  wire        clk,
    input  wire [31:0] digits,
    output reg  [7:0]  seg_com  = 8'hFF,
    output reg  [7:0]  seg_data = 8'h00
);
    function [7:0] seg7(input [3:0] d);
        case (d)
            4'd0: seg7 = 8'b1111_1100;  4'd1: seg7 = 8'b0110_0000;
            4'd2: seg7 = 8'b1101_1010;  4'd3: seg7 = 8'b1111_0010;
            4'd4: seg7 = 8'b0110_0110;  4'd5: seg7 = 8'b1011_0110;
            4'd6: seg7 = 8'b1011_1110;  4'd7: seg7 = 8'b1110_0000;
            4'd8: seg7 = 8'b1111_1110;  4'd9: seg7 = 8'b1111_0110;
            default: seg7 = 8'b0000_0000;
        endcase
    endfunction

    reg  [15:0] scan = 16'd0;
    wire [2:0]  idx  = scan[15:13];

    always @(posedge clk) begin
        scan     <= scan + 1'b1;
        seg_com  <= ~(8'b1000_0000 >> idx);
        seg_data <= seg7(digits[(7 - idx) * 4 +: 4]);
    end
endmodule
