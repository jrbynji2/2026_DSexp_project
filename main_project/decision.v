`timescale 1ns / 1ps
// 거짓/진실 판정 로직 모듈
//  판별 측정 중 1초마다 현재 값을 기준 측정 평균과 비교해 점수를 계산 (시작 0, 매초 -3 ~ +3)
//    BPM  > 기준 + MARGIN_BPM : +1,  < 기준 - MARGIN_BPM : -1
//    Att  > 기준 + MARGIN_ATT : +1,  < 기준 - MARGIN_ATT : -1   (전극 접촉 양호(poor==0)일 때만)
//    Med  < 기준 - MARGIN_MED : +1,  > 기준 + MARGIN_MED : -1   (전극 접촉 양호(poor==0)일 때만)
//  |점수| >= SCORE_TH(임계값) 이면 FSM이 바로 결과로, 
//  측정시간이 끝나면 점수 > 0 이면 거짓, 0 이하면 진실

module decision #( 
    parameter MARGIN_BPM = 3,
    parameter MARGIN_ATT = 5,
    parameter MARGIN_MED = 5,
    parameter SCORE_TH = 12
)(
    input  wire        clk,
    input  wire        clear,              // 판별 준비(④) 동안 1: 점수 0
    input  wire        en,                 // 판별 측정 중
    input  wire        sec_tick,           // 1초마다 1클럭
    input  wire        eeg_ok,             // poor == 0
    input  wire [7:0]  bpm, att, med,      // 측정값
    input  wire [15:0] b_bpm_sum, input wire [7:0] b_bpm_n, // 기준 구간 합/개수
    input  wire [15:0] b_att_sum, input wire [7:0] b_att_n,
    input  wire [15:0] b_med_sum, input wire [7:0] b_med_n,
    output reg  signed [7:0] score = 8'sd0,
    output wire        hit,
    output wire        lie,
    output wire        valid // 기준 데이터가 있음
);
    // 기준 샘플 및 현재 측정값 유효성 확인
    // poor != 0 이면 ATT 및 MED가 이전 패킷을 복사하기 때문에 poor==0(eeg_ok == 1)인 신호만 사용
    wire use_b = (b_bpm_n != 0) && (bpm != 0);
    wire use_a = (b_att_n != 0) && (att != 0) && eeg_ok;
    wire use_m = (b_med_n != 0) && (med != 0) && eeg_ok;

    // 기준 평균과의 비교를 위한 샘플 수 교차 곱셈
    // cur > mean + margin --> cur*n > sum + margin*n
    // 평균 계산에서 나누는 과정을 피하기 위해 곱셈으로 변환
    wire [17:0] b_cur = bpm * b_bpm_n, b_d = MARGIN_BPM * b_bpm_n;
    wire [17:0] a_cur = att * b_att_n, a_d = MARGIN_ATT * b_att_n;
    wire [17:0] m_cur = med * b_med_n, m_d = MARGIN_MED * b_med_n;

    wire b_up = use_b && (b_cur > b_bpm_sum + b_d),  b_dn = use_b && (b_cur + b_d < b_bpm_sum);
    wire a_up = use_a && (a_cur > b_att_sum + a_d),  a_dn = use_a && (a_cur + a_d < b_att_sum);
    wire m_up = use_m && (m_cur > b_med_sum + m_d),  m_dn = use_m && (m_cur + m_d < b_med_sum);

    // 거짓 쪽 개수 - 진실 쪽 개수 (Med는 반대 방향)
    wire [2:0] n_lie   = b_up + a_up + m_dn;
    wire [2:0] n_truth = b_dn + a_dn + m_up;

    always @(posedge clk)
        if (clear)                score <= 8'sd0;
        else if (en && sec_tick)  score <= score + $signed({5'd0, n_lie}) - $signed({5'd0, n_truth});

    assign hit   = (score >= SCORE_TH) || (score <= -SCORE_TH);
    assign lie   = (score > 0);
    assign valid = (b_bpm_n != 0) || (b_att_n != 0) || (b_med_n != 0);
endmodule
