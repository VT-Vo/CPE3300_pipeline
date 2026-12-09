`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 10/16/2026 07:06:45 PM
// Design Name: 
// Module Name: pipe_pkg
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


package pipe_pkg;
    typedef struct packed {
       logic [31:0] ir;
       logic [31:0] PC;
       logic [31:0] PC_PLUS4;
       logic [11:7] rd;
       logic [31:0] rs1;
       logic [31:0] rs2;
       logic [31:0] alu_result; // can be ADDR2 for MEM
       logic [31:0] mem_result;

       logic [31:0] j_imm;      // branch/jump targets computed in EX
       logic [31:0] b_imm;
       logic [31:0] u_imm;
       logic [31:0] i_imm;
       logic [31:0] s_imm;
       
       // logic br_eq, br_lt, br_ltu;
       // logic [31:0] jalr, branch, jal;
       
       logic reg_write;
       logic [1:0] result_src;
       // logic PC_write;
       logic mem_write;
       // logic mem_fetch;
       logic mem_read;
       // logic [1:0] PC_source;
       logic [3:0] ALU_control;
       logic ALU_srcA;
       logic [1:0] ALU_srcB;

       // branch handling (predict not-taken)
       logic valid;              // 0 = bubble (flushed / reset)
    } pipe_reg;
 endpackage
