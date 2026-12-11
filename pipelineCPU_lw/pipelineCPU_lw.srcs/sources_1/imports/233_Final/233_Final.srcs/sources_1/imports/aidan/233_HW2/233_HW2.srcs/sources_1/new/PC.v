`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: Aidan Sheridan
// 
// Create Date: 10/01/2025 12:51:22 PM
// Design Name: 
// Module Name: PC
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

module PC(reset, PCwrite, clk, mux, PC);
    input reset, PCwrite, clk;
    input [31:0] mux;
    output reg [31:0] PC;

    // async reset (priority), synchronous write
    always @(posedge clk or posedge reset) begin
        if (reset)        PC <= 32'd0;
        else if (PCwrite) PC <= mux;
    end
endmodule