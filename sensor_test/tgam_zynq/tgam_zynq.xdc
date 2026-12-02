## ALINX AXU2CGA/B (xczu2cg-sfvc784-1-e), 핀 출처: AXU2CGAB_User_Manual.pdf (HandS/SoC_seminar)
## PL_REF_CLK 25MHz, IO_L8P_44, 1.8V (매뉴얼 27쪽)
set_property -dict {PACKAGE_PIN AB11 IOSTANDARD LVCMOS18} [get_ports clk]
create_clock -period 40.000 -name clk [get_ports clk]

## TGAM T -> J15 3번 핀 (IO2_1N, BANK25/26 = 3.3V, 매뉴얼 21쪽). TGAM GND -> J15 1번 핀(GND)
## TGAM 전원은 배터리 유지. 연결이 빠지면 UART idle(High)로 보이도록 풀업
set_property -dict {PACKAGE_PIN A11 IOSTANDARD LVCMOS33 PULLUP true} [get_ports tgam_tx]

## LED1~4 (BANK24, 3.3V, 매뉴얼 26쪽)
set_property -dict {PACKAGE_PIN W13  IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN Y12  IOSTANDARD LVCMOS33} [get_ports {led[1]}]
set_property -dict {PACKAGE_PIN AA12 IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN AB13 IOSTANDARD LVCMOS33} [get_ports {led[3]}]
