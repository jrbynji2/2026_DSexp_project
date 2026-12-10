`timescale 1ns / 1ps
//전체 진행 state 컨트롤 모듈

// 진행 단계 FSM
//  WAIT     : 센서 연결 대기. 센서가 정상일 때 START버튼-> BASE_RDY
//  BASE_RDY : 참 질문 준비. START버튼 -> BASE
//  BASE     : 기준 측정 MEAS_SEC초 -> TEST_RDY
//  TEST_RDY : 판별 질문 준비. START버튼 -> TEST
//  TEST     : MEAS_SEC초의 마지막 점수를 반영하거나 임계값에 닿으면(hit) -> RESULT
//  RESULT   : 결과 표시. START 버튼 -> TEST_RDY (같은 기준으로 다음 질문)
//  RESET은 어느 단계에서든 WAIT로
module main_fsm #(
    parameter MEAS_SEC   = 15,
    parameter MS_PER_SEC = 1000            // 시뮬레이션에서 줄여 씀
)(
    input  wire       clk,
    input  wire       tick_ms,
    input  wire       start,               // 펄스
    input  wire       reset,               // 펄스
    input  wire       sensor_ok,
    input  wire       hit,                 // 판정 점수가 임계값에 닿음
    output reg  [2:0] state    = 3'd0,
    output reg  [3:0] sec_left = 4'd0,     // 측정 중 남은 초
    output reg        clear    = 1'b0,     // 측정 시작 순간 1클럭 (데이터 누적 리셋)
    output reg        done     = 1'b0,     // 판별 측정이 끝난 순간 1클럭
    output reg        sec_tick = 1'b0      // 측정 중 1초마다 1클럭
);
    localparam S_WAIT = 3'd0, S_BASE_RDY = 3'd1, S_BASE = 3'd2,
               S_TEST_RDY = 3'd3, S_TEST = 3'd4, S_RESULT = 3'd5;

    reg [9:0] ms = 10'd0;

    always @(posedge clk) begin
        clear <= 1'b0;
        done  <= 1'b0;
        sec_tick <= 1'b0;
        // 리셋 우선 처리
        if (reset) begin
            state    <= S_WAIT;
            sec_left <= 4'd0;
        end else case (state)
            S_WAIT:     if (start && sensor_ok) state <= S_BASE_RDY;
            S_BASE_RDY: if (start) begin state <= S_BASE; clear <= 1'b1; sec_left <= MEAS_SEC; ms <= 10'd0; end
            S_TEST_RDY: if (start) begin state <= S_TEST; clear <= 1'b1; sec_left <= MEAS_SEC; ms <= 10'd0; end
            S_BASE, S_TEST:
                // 마지막 점수 반영까지 TEST 유지
                // decision에서 sec_tick에 맞춰 점수가 누산되므로, Baseline 측정때보다 1클럭 더 유지시키는 로직
                if (state == S_TEST && (hit || (sec_tick && sec_left == 4'd0))) begin
                    state <= S_RESULT;
                    done  <= 1'b1;
                end
                // 1ms 누적 및 남은 시간 갱신
                else if (tick_ms) begin
                    if (ms == MS_PER_SEC - 1) begin
                        ms <= 10'd0;
                        sec_tick <= 1'b1;
                        sec_left <= sec_left - 1'b1;
                        if (state == S_BASE && sec_left == 4'd1) state <= S_TEST_RDY;
                    end else ms <= ms + 1'b1;
                end
            S_RESULT:   if (start) state <= S_TEST_RDY;
            default:    state <= S_WAIT;
        endcase
    end
endmodule
