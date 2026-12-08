`timescale 1ns / 1ps
// 800x480 TFT LCD 화면 (프레임 버퍼 없이 현재 픽셀 좌표로 색을 바로 계산)
//  y   0~ 29 : 단계 색 막대 (RGB LED와 같은 색)
//  y  40~239 : 판정 점수 그래프 (가로 x 25~774 = 판별 측정 시간, 750칸. 세로 = 점수, 위 LIE / 아래 TRUTH,
//              점수 1 = 5px(±19까지 보임). 0~±임계 사이를 어두운 빨강/초록으로 채움, 임계 점선, 노란 계단선, 현재 시각 세로선)
//  y 270~379 : 최근 100초 Attention(하늘색)/Meditation(초록) 막대
//  y 400~469 : 숫자 BPM(빨강) / Attention(하늘색) / Meditation(초록), 각 숫자 오른쪽 아래에 이름표 BPM/ATT/MED,
//              오른쪽 끝 위 = 박동 표시
// 픽셀 클럭 25MHz (50MHz 2분주). 타이밍은 800x480 패널 일반값: 1줄 1056, 1화면 525줄
// shortcut: 25MHz가 패널 최소값보다 낮아 화면이 안 나오면 50MHz 직접 출력으로 바꿔 볼 것
module tft_display #(
    parameter MEAS_SEC   = 15,
    parameter MS_PER_SEC = 1000,
    parameter SCORE_TH   = 12              // 12 이하여야 LIE/TRUTH 글자가 그래프 칸 안에 들어감
)(
    input  wire              clk,
    input  wire              tick_ms,
    input  wire signed [7:0] score,
    input  wire              g_clear,      // 판별 측정 시작 순간: 그래프 지움
    input  wire              g_en,         // 판별 측정 중
    input  wire [7:0]        att,
    input  wire [7:0]        med,
    input  wire              new_esense,
    input  wire [7:0]        bpm,
    input  wire              beat_on,      // 박동 표시 (켜 둘 시간만큼 늘린 신호)
    input  wire [2:0]        bar_rgb,      // {R,G,B}
    output reg               dclk = 1'b0,
    output reg               den  = 1'b0,
    output reg               hsync = 1'b1,
    output reg               vsync = 1'b1,
    output wire              disp_en,
    output reg  [7:0]        R = 8'd0,
    output reg  [7:0]        G = 8'd0,
    output reg  [7:0]        B = 8'd0
);
    assign disp_en = 1'b1;

    // ---------------- 점수 기록: COL_MS마다 1칸, 750칸 (15초면 20ms) ----------------
    localparam COLS   = 750;
    localparam COL_MS = (MEAS_SEC * MS_PER_SEC) / COLS;
    localparam CPS    = COLS / MEAS_SEC;          // 1초 눈금 간격(칸)
    localparam [7:0] TH_Y = 5 * SCORE_TH;         // 임계값까지 높이(px)
    reg  [7:0] g_mem [0:COLS-1];                  // 칸마다 그래프 안 y (0~199, 100 = 점수 0)
    reg  [9:0] g_cnt = 10'd0;                     // 지금까지 기록한 칸 수
    reg  [9:0] g_ms  = 10'd0;
    wire signed [7:0] sc  = (score > 8'sd19) ? 8'sd19 : (score < -8'sd19) ? -8'sd19 : score;   // 화면 밖으로 안 나가게
    wire signed [9:0] sy  = 10'sd100 - 10'sd5 * sc;
    integer i;
    initial for (i = 0; i < COLS; i = i + 1) g_mem[i] = 8'd100;
    always @(posedge clk)
        if (g_clear) begin
            g_cnt <= 10'd0; g_ms <= 10'd0;
        end else if (g_en && tick_ms && g_cnt != COLS) begin
            if (g_ms == COL_MS - 1) begin
                g_ms <= 10'd0;
                g_mem[g_cnt] <= sy[7:0];
                g_cnt <= g_cnt + 1'b1;
            end else g_ms <= g_ms + 1'b1;
        end

    // ---------------- Attention/Meditation 기록: 1초마다 1칸, 100칸 ----------------
    reg  [15:0] hist_mem [0:99];           // {att, med}
    reg  [6:0]  hist_wp = 7'd0;
    initial for (i = 0; i < 100; i = i + 1) hist_mem[i] = 16'd0;
    always @(posedge clk)
        if (new_esense) begin
            hist_mem[hist_wp] <= {att, med};
            hist_wp <= (hist_wp == 7'd99) ? 7'd0 : hist_wp + 1'b1;
        end

    // ---------------- 타이밍 (pix_en마다 1픽셀) ----------------
    // 1줄: hsync 20 -> 뒤 여백 26 -> 화면 800 -> 앞 여백 210  (hsync 시작부터 화면까지 46)
    // 1화면: vsync 10 -> 뒤 여백 13 -> 화면 480 -> 앞 여백 22  (vsync 시작부터 화면까지 23)
    reg        pix_en = 1'b0;
    reg [10:0] hc = 11'd0;
    reg [9:0]  vc = 10'd0;
    always @(posedge clk) begin
        pix_en <= ~pix_en;
        dclk   <= pix_en;                  // 출력이 바뀌는 순간 상승, 가운데에서 하강(패널이 읽는 엣지)
        if (pix_en) begin
            if (hc == 11'd1055) begin
                hc <= 11'd0;
                vc <= (vc == 10'd524) ? 10'd0 : vc + 1'b1;
            end else hc <= hc + 1'b1;
        end
    end

    // 단계 A (조합): 좌표, 메모리 읽기 주소
    wire [10:0] xa  = hc - 11'd46;
    wire [9:0]  ya  = vc - 10'd23;
    wire        dea = (hc >= 11'd46) && (hc < 11'd846) && (vc >= 10'd23) && (vc < 10'd503);
    wire [9:0]  xr  = dea ? xa[9:0] : 10'd0;                    // 화면 밖에서 주소가 범위를 넘지 않게
    wire [10:0] gx  = xa - 11'd25;                              // 그래프 안 x (칸 번호)
    wire        g_in = dea && (xa >= 11'd25) && (xa < 11'd775);
    wire [9:0]  ga  = g_in ? gx[9:0] : 10'd0;
    wire [7:0]  ha_sum = hist_wp + xr[9:3];                     // 8픽셀 = 1칸
    wire [6:0]  ha  = (ha_sum >= 8'd100) ? ha_sum - 8'd100 : ha_sum;

    // 단계 B (레지스터): 좌표 지연 + 메모리 읽기
    reg [9:0]  xb = 10'd0, yb = 10'd0;
    reg        deb = 1'b0, hsb = 1'b1, vsb = 1'b1;
    reg [7:0]  g_q = 8'd100, g_prev = 8'd100;
    reg        gvis = 1'b0, gfirst = 1'b0, gnow = 1'b0, gin_b = 1'b0;
    reg [7:0]  tc = 8'd0;                      // 1초 눈금용: 칸 번호를 CPS로 나눈 나머지
    reg [15:0] hist_q = 16'd0;
    always @(posedge clk)
        if (pix_en) begin
            xb <= xa[9:0];  yb <= ya;  deb <= dea;
            hsb <= ~(hc < 11'd20);
            vsb <= ~(vc < 10'd10);
            g_q      <= g_mem[ga];
            g_prev   <= g_q;                   // 바로 왼쪽 칸 -> 두 점을 세로선으로 이음 (계단)
            gin_b    <= g_in;
            gvis     <= g_in && (gx[9:0] < g_cnt);
            gfirst   <= (gx[9:0] == 10'd0);
            gnow     <= g_en && g_in && (gx[9:0] == g_cnt);
            tc       <= (!g_in || gx[9:0] == 10'd0 || tc == CPS - 1) ? 8'd0 : tc + 1'b1;
            hist_q   <= hist_mem[ha];
        end

    // ---------------- 그리기 ----------------
    function [11:0] bcd3(input [7:0] v);       // double dabble
        integer k; reg [19:0] t;
        begin
            t = {12'd0, v};
            for (k = 0; k < 8; k = k + 1) begin
                if (t[11:8]  >= 4'd5) t[11:8]  = t[11:8]  + 4'd3;
                if (t[15:12] >= 4'd5) t[15:12] = t[15:12] + 4'd3;
                if (t[19:16] >= 4'd5) t[19:16] = t[19:16] + 4'd3;
                t = t << 1;
            end
            bcd3 = t[19:8];
        end
    endfunction

    // 40x70 칸 안의 7-세그먼트 숫자 한 자리, 두께 8px. d = 4'hF면 빈칸
    function seg_px(input [3:0] d, input [5:0] lx, input [6:0] ly);
        reg [6:0] s;                           // {A,B,C,D,E,F,G}
        begin
            case (d)
                4'd0: s = 7'b1111110;  4'd1: s = 7'b0110000;  4'd2: s = 7'b1101101;
                4'd3: s = 7'b1111001;  4'd4: s = 7'b0110011;  4'd5: s = 7'b1011011;
                4'd6: s = 7'b1011111;  4'd7: s = 7'b1110000;  4'd8: s = 7'b1111111;
                4'd9: s = 7'b1111011;  default: s = 7'b0000000;
            endcase
            seg_px = (s[6] && ly < 8)                 ||                    // A
                     (s[5] && lx >= 32 && ly < 35)    ||                    // B
                     (s[4] && lx >= 32 && ly >= 35)   ||                    // C
                     (s[3] && ly >= 62)               ||                    // D
                     (s[2] && lx < 8 && ly >= 35)     ||                    // E
                     (s[1] && lx < 8 && ly < 35)      ||                    // F
                     (s[0] && ly >= 31 && ly < 39);                         // G
        end
    endfunction

    // 3자리 숫자: x0부터 50px 간격, 앞자리 0은 지움
    function num_px(input [7:0] v, input [9:0] x, input [9:0] x0, input [6:0] ly);
        reg [11:0] b; reg [9:0] rel; reg [1:0] k; reg [5:0] lx; reg [3:0] d;
        begin
            b   = bcd3(v);
            rel = x - x0;
            k   = (rel >= 10'd100) ? 2'd2 : (rel >= 10'd50) ? 2'd1 : 2'd0;
            lx  = rel - k * 50;
            case (k)
                2'd0: d = (b[11:8] == 0) ? 4'hF : b[11:8];
                2'd1: d = (b[11:4] == 0) ? 4'hF : b[7:4];
                default: d = b[3:0];
            endcase
            num_px = (x >= x0) && (rel < 10'd150) && (lx < 6'd40) && seg_px(d, lx, ly);
        end
    endfunction

    // 5x7 글자 한 줄(bit4 = 왼쪽). ch: 0 B, 1 P, 2 M, 3 A, 4 T, 5 E, 6 D, 7 L, 8 I, 9 R, A U, B H, F 빈칸
    function [4:0] glyph(input [3:0] ch, input [2:0] row);
        reg [34:0] g;
        begin
            case (ch)
                4'h0: g = {5'b11110,5'b10001,5'b10001,5'b11110,5'b10001,5'b10001,5'b11110};
                4'h1: g = {5'b11110,5'b10001,5'b10001,5'b11110,5'b10000,5'b10000,5'b10000};
                4'h2: g = {5'b10001,5'b11011,5'b10101,5'b10101,5'b10001,5'b10001,5'b10001};
                4'h3: g = {5'b01110,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                4'h4: g = {5'b11111,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100};
                4'h5: g = {5'b11111,5'b10000,5'b10000,5'b11110,5'b10000,5'b10000,5'b11111};
                4'h6: g = {5'b11110,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b11110};
                4'h7: g = {5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b10000,5'b11111};
                4'h8: g = {5'b01110,5'b00100,5'b00100,5'b00100,5'b00100,5'b00100,5'b01110};
                4'h9: g = {5'b11110,5'b10001,5'b10001,5'b11110,5'b10100,5'b10010,5'b10001};
                4'hA: g = {5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b10001,5'b01110};
                4'hB: g = {5'b10001,5'b10001,5'b10001,5'b11111,5'b10001,5'b10001,5'b10001};
                default: g = 35'd0;
            endcase
            glyph = g >> (5'd5 * (3'd6 - row));
        end
    endfunction

    // 5글자까지 이름표: 4배 확대(20x28), 글자 간격 24px, (x0, y0) = 왼쪽 위. s = {첫 글자 .. 다섯째}, 남는 칸은 F
    function label_px(input [19:0] s, input [9:0] x, input [9:0] x0, input [9:0] y, input [9:0] y0);
        reg [9:0] rel, ry; reg [2:0] k; reg [4:0] lx; reg [3:0] ch; reg [4:0] row;
        begin
            rel = x - x0;
            ry  = y - y0;
            k   = (rel >= 10'd96) ? 3'd4 : (rel >= 10'd72) ? 3'd3 : (rel >= 10'd48) ? 3'd2 : (rel >= 10'd24) ? 3'd1 : 3'd0;
            lx  = rel - k * 24;
            ch  = s[(4 - k) * 4 +: 4];
            row = glyph(ch, ry[4:2]);
            label_px = (x >= x0) && (rel < 10'd120) && (lx < 5'd20) && (y >= y0) && (ry < 10'd28)
                       && row[3'd4 - lx[4:2]];
        end
    endfunction

    wire [7:0] wy   = yb - 10'd40;            // 그래프 영역 안의 y (0~199)
    wire [7:0] gp   = gfirst ? g_q : g_prev;
    wire [7:0] lo   = ((g_q < gp) ? g_q : gp) - 8'd1;   // 위아래 1px씩 두껍게
    wire [7:0] hi   = ((g_q < gp) ? gp : g_q) + 8'd1;
    wire [7:0] th_u = 8'd100 - TH_Y, th_d = 8'd100 + TH_Y;   // 거짓/진실 임계 y
    wire [6:0] dy   = yb - 10'd400;            // 숫자 영역 안의 y (0~69)
    wire [9:0] ah   = 10'd379 - yb;            // 막대 바닥(379)부터의 높이
    wire       in_wave = (yb >= 10'd40)  && (yb < 10'd240);
    wire       in_bar  = (yb >= 10'd270) && (yb < 10'd380);
    wire       in_num  = (yb >= 10'd400) && (yb < 10'd470);

    reg [23:0] c;
    always @* begin
        c = 24'h000000;
        if (yb < 10'd30)
            c = {{8{bar_rgb[2]}}, {8{bar_rgb[1]}}, {8{bar_rgb[0]}}};
        else if (in_wave) begin
            if      (gvis && wy >= lo && wy <= hi)                           c = 24'hFFFF00;  // 점수
            else if (gnow && wy >= 8'd5 && wy < 8'd195)                       c = 24'h808080;  // 현재 시각
            else if (gin_b && (wy == th_u || wy == th_u + 1) && !xb[3])       c = 24'hFF3030;  // 거짓 임계 점선
            else if (gin_b && (wy == th_d || wy == th_d - 1) && !xb[3])       c = 24'h00FF40;  // 진실 임계 점선
            else if (label_px({4'h7, 4'h8, 4'h5, 4'hF, 4'hF}, xb, 10'd680, yb, 10'd40 + th_u - 10'd32)) c = 24'hFF3030;  // LIE
            else if (label_px({4'h4, 4'h9, 4'hA, 4'h4, 4'hB}, xb, 10'd640, yb, 10'd40 + th_d + 10'd6))  c = 24'h00FF40;  // TRUTH
            else if (gin_b && (wy == 8'd100 || (tc == 0 && wy >= 8'd96 && wy <= 8'd104))) c = 24'h404040;  // 0선, 1초 눈금
            else if (gin_b && wy > th_u && wy < 8'd100)                       c = 24'h460000;  // 0~거짓 임계
            else if (gin_b && wy > 8'd100 && wy < th_d)                       c = 24'h003C00;  // 0~진실 임계
        end else if (in_bar) begin
            if (xb[2:0] < 3'd3 && ah < hist_q[15:8])                    c = 24'h00C0FF;  // Attention
            else if (xb[2:0] >= 3'd4 && xb[2:0] < 3'd7 && ah < hist_q[7:0]) c = 24'h00FF40;  // Meditation
        end else if (yb == 10'd380)         c = 24'h404040;              // 막대 바닥선
        else if (in_num) begin
            if      (num_px(bpm, xb, 10'd40,  dy)) c = 24'hFF3030;
            else if (num_px(att, xb, 10'd300, dy)) c = 24'h00C0FF;
            else if (num_px(med, xb, 10'd560, dy)) c = 24'h00FF40;
            else if (label_px({4'h0, 4'h1, 4'h2, 4'hF, 4'hF}, xb, 10'd190, yb, 10'd442)) c = 24'hFF3030;   // BPM
            else if (label_px({4'h3, 4'h4, 4'h4, 4'hF, 4'hF}, xb, 10'd460, yb, 10'd442)) c = 24'h00C0FF;   // ATT
            else if (label_px({4'h2, 4'h5, 4'h6, 4'hF, 4'hF}, xb, 10'd720, yb, 10'd442)) c = 24'h00FF40;   // MED
            else if (beat_on && xb >= 10'd750 && xb < 10'd780 && dy < 7'd30) c = 24'hFF0000;
        end
    end

    // 단계 C (레지스터): 출력
    always @(posedge clk)
        if (pix_en) begin
            den   <= deb;
            hsync <= hsb;
            vsync <= vsb;
            {R, G, B} <= deb ? c : 24'h000000;
        end
endmodule
