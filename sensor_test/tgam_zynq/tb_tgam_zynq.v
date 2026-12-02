`timescale 1ns / 1ps
// tgam_zynq_top 시뮬레이션: 9600 패킷 1개 -> LED2만, 57600 패킷 1개 -> LED3만 켜져야 함
module tb_tgam_zynq;
    reg clk = 0, tx = 1;
    wire [3:0] led;
    tgam_zynq_top dut (.clk(clk), .tgam_tx(tx), .led(led));
    always #20 clk = ~clk;  // 25MHz

    integer n9 = 0, n57 = 0;
    always @(posedge clk) begin
        if (dut.ok9)  n9  = n9 + 1;
        if (dut.ok57) n57 = n57 + 1;
    end

    task send(input [7:0] b, input integer bit_ns);
        integer i;
        begin
            tx = 0; #(bit_ns);
            for (i = 0; i < 8; i = i + 1) begin tx = b[i]; #(bit_ns); end
            tx = 1; #(bit_ns);
        end
    endtask
    // 1초 패킷 형태: AA AA 04 02 00 04 37 chk  (poor 0, att 55)
    task pkt(input integer bit_ns);
        begin
            send(8'hAA, bit_ns); send(8'hAA, bit_ns); send(8'h04, bit_ns);
            send(8'h02, bit_ns); send(8'h00, bit_ns); send(8'h04, bit_ns); send(8'h37, bit_ns);
            send(~(8'h02 + 8'h00 + 8'h04 + 8'h37), bit_ns);
        end
    endtask

    initial begin
        #100_000;
        pkt(104167);                 // 9600
        #200_000;
        if (n9 != 1 || n57 != 0 || led[1] !== 1'b1 || led[2] !== 1'b0) $display("FAIL 9600: n9=%0d n57=%0d led=%b", n9, n57, led);
        else $display("OK 9600: led=%b", led);
        pkt(17361);                  // 57600
        #200_000;
        if (n9 != 1 || n57 != 1 || led[2] !== 1'b1 || led[0] !== 1'b1) $display("FAIL 57600: n9=%0d n57=%0d led=%b", n9, n57, led);
        else $display("OK 57600: led=%b", led);
        $finish;
    end
endmodule
