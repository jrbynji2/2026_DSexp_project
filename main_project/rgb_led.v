`timescale 1ns / 1ps
// 단계별 Full Color LED 컨트롤 모듈

// 기준 측정 파랑, 판별 측정 노랑, 대기 중 꺼짐
// 결과 표시: 거짓 빨강, 진실 초록, baseline 데이터 없음 흰색
module rgb_led (
    input  wire [2:0] state,
    input  wire       valid,
    input  wire       lie,
    output reg  [2:0] rgb              // {R,G,B}, 1 = 켜짐
);

/*
S_WAIT = 3'd0, S_BASE_RDY = 3'd1, S_BASE = 3'd2,
S_TEST_RDY = 3'd3, S_TEST = 3'd4, S_RESULT = 3'd5
*/

    always @* case (state)
        3'd2:    rgb = 3'b001;
        3'd4:    rgb = 3'b110;
        3'd5:    rgb = !valid ? 3'b111 : lie ? 3'b100 : 3'b010;
        default: rgb = 3'b000;
    endcase
endmodule
