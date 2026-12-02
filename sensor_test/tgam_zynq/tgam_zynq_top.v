`timescale 1ns / 1ps
// TGAM 출력 진단 (ALINX AXU2CGA/B, xczu2cg-sfvc784-1-e, PL만 사용)
// TGAM T 하나를 9600·57600 두 수신기로 동시에 받아, 체크섬이 맞는 패킷이 어느 쪽에서 나오는지 LED로 보여준다.
//   LED1: T 선에 신호 변화(엣지)가 있으면 켜짐 (0.2초 유지)
//   LED2: 9600으로 정상 패킷 수신 (1.5초 유지)  -> TGAM이 9600 모드
//   LED3: 57600으로 정상 패킷 수신 (1.5초 유지) -> TGAM이 57600 모드
//   LED4: 1초 주기 깜빡임 (회로 동작 확인)
module tgam_zynq_top (
    input  wire       clk,      // PL_REF_CLK 25MHz
    input  wire       tgam_tx,  // TGAM P3-4 T
    output wire [3:0] led
);
    localparam CLK_HZ = 25_000_000;

    reg [1:0] sync = 2'b11;
    always @(posedge clk) sync <= {sync[0], tgam_tx};
    wire edge_ev = sync[1] ^ sync[0];

    wire [7:0] d9, d57;
    wire       v9, v57, ok9, ok57;
    uart_rx #(.CLK_HZ(CLK_HZ), .BAUD(9600))  u_rx9  (.clk(clk), .rx(tgam_tx), .data(d9),  .valid(v9));
    uart_rx #(.CLK_HZ(CLK_HZ), .BAUD(57600)) u_rx57 (.clk(clk), .rx(tgam_tx), .data(d57), .valid(v57));
    tgam_parser u_p9  (.clk(clk), .rx_data(d9),  .rx_valid(v9),  .poor_signal(), .attention(), .meditation(),
                       .new_esense(), .pkt_ok(ok9),  .pkt_err());
    tgam_parser u_p57 (.clk(clk), .rx_data(d57), .rx_valid(v57), .poor_signal(), .attention(), .meditation(),
                       .new_esense(), .pkt_ok(ok57), .pkt_err());

    // 짧은 펄스를 눈에 보이게 늘림
    localparam T_EDGE = CLK_HZ / 5, T_PKT = CLK_HZ * 3 / 2;
    reg [25:0] h_edge = 0, h9 = 0, h57 = 0, blink = 0;
    always @(posedge clk) begin
        h_edge <= edge_ev ? T_EDGE : (h_edge != 0 ? h_edge - 1'b1 : 26'd0);
        h9     <= ok9     ? T_PKT  : (h9     != 0 ? h9     - 1'b1 : 26'd0);
        h57    <= ok57    ? T_PKT  : (h57    != 0 ? h57    - 1'b1 : 26'd0);
        blink  <= (blink == CLK_HZ - 1) ? 26'd0 : blink + 1'b1;
    end

    // LED 극성은 매뉴얼에 없음: TGAM을 빼고 켰을 때 LED1~3의 상태가 "꺼짐"
    assign led = {blink < CLK_HZ / 2, h57 != 0, h9 != 0, h_edge != 0};
endmodule
