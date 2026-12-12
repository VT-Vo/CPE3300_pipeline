`timescale 1ns / 1ps
module otter_cpu_tb;
    logic clk = 0;
    logic rst = 1;
    wire        iobus_wr;
    wire [31:0] iobus_out, iobus_addr;

    otter_cpu uut (
        .rst(rst), .intr(1'b0), .iobus_in(32'd0), .clk(clk),
        .iobus_wr(iobus_wr), .iobus_out(iobus_out), .iobus_addr(iobus_addr) );

    always #10 clk = ~clk;        // 20 ns period = 50 MHz

    initial begin
        #40 rst = 0;             // hold reset one full clock cycle
        #2.5e9 $finish;          // 2.5 s safety limit
    end

    // Execution-time measurement: counts clock cycles after reset and
    // instructions reaching writeback (bubbles have ir = 0). Stops when the
    // program writes its "done" value to the LEDs (0x11000020).
    longint cycles = 0, instrs = 0;
    always @(posedge clk) if (!rst) cycles <= cycles + 1;
    always @(posedge clk) if (!rst && uut.MEM_WB_reg.ir != 32'h0) instrs <= instrs + 1;
    always @(posedge clk) if (iobus_wr && iobus_addr == 32'h11000020) begin
        $display("DONE: %0d cycles, %0d instructions, CPI = %0.2f",
                 cycles, instrs + 1, real'(cycles) / real'(instrs + 1));
        $finish;
    end
endmodule

