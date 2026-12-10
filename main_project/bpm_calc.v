`timescale 1ns / 1ps
 // BPM 계산하는 모듈
 // BPM = 60000 / 박동 간격(ms)

module bpm_calc #(
    parameter IDLE_MS = 3000,
    parameter MIN_MS  = 500,               // 이 범위 밖은 노이즈로 취급 (120~50 BPM)
    parameter MAX_MS  = 1200
)(
    input  wire        clk,
    input  wire        beat,
    input  wire [11:0] interval_ms,
    input  wire        idle,
    output reg  [7:0]  bpm = 8'd0,         // 0 = 측정값 없음
    output reg         done = 1'b0         // 새 BPM이 나온 순간 1클럭 펄스
);
    
    
    //BPM 계산용 레지스터
    reg [16:0] rem  = 17'd0;
    reg [11:0] d    = 12'd0;
    reg [7:0]  q    = 8'd0;
    
    reg        busy = 1'b0;

    always @(posedge clk) begin
        done <= 1'b0;
        if (idle) begin
            bpm  <= 8'd0;
            busy <= 1'b0;
        end else if (beat) begin
            if (interval_ms >= IDLE_MS) bpm <= 8'd0;   // 쉬었다가 온 첫 박동: bpm 0으로 저장
            else if (interval_ms < MIN_MS || interval_ms > MAX_MS) ;   
            // 일반적인 사람에게서 기대되는 범위 외의 간격은 버리고 이전 BPM 유지
            else begin
                rem  <= 17'd60000;
                d    <= interval_ms;
                q    <= 8'd0;
                busy <= 1'b1;
            end
        end else if (busy) begin
            // 반복 뺄셈을 통한 정수 BPM 계산 
            // BPM = 60000 / 박동 간격(ms)
            if (rem >= d) begin rem <= rem - d; q <= q + 1'b1; end
            else begin bpm <= q; busy <= 1'b0; done <= 1'b1; end
        end
    end
endmodule
