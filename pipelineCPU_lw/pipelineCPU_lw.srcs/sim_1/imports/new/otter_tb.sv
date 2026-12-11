`timescale 1ns / 1ps
module otter_cpu_tb;
    logic clk = 0;
    logic rst = 1;
    wire        iobus_wr;
    wire [31:0] iobus_out, iobus_addr;

    otter_cpu uut (
        .rst(rst), .intr(1'b0), .iobus_in(32'd0), .clk(clk),
        .iobus_wr(iobus_wr), .iobus_out(iobus_out), .iobus_addr(iobus_addr) );

    always #5 clk = ~clk;        // 10 ns period

    initial begin
        #20 rst = 0;             // hold reset one full clock cycle
        #1900000000 $finish;     // safety limit (lab2_mat_mult finishes at ~1.86 s)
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

/*
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Aidan Sheridan
// 
// Create Date: 11/14/2025 05:27:56 PM
// Design Name: 
// Module Name: otter_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module otter_tb();
    //dut inputs
    logic rst, clk, intr;
    logic [31:0] iobus_in;
    //dut outputs
    logic iobus_wr;
    logic [31:0] iobus_out, iobus_addr;
    
    //dut instantiation
    otter_cpu myCPU (
        .rst (rst),
        .intr (intr),
        .clk (clk),
        .iobus_in (iobus_in),
        .iobus_wr (iobus_wr),
        .iobus_out (iobus_out),
        .iobus_addr (iobus_addr)    );
        
    always begin
        #10 clk = ~clk;
    end
    
    always begin
        // #60 rst = 0;
        // iobus_in = 32'h2;
    end
    
    initial begin
        clk = 0;
    end
    
endmodule
*/
