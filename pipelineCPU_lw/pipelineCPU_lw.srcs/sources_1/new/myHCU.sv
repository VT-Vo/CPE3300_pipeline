`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 10/16/2026 07:00:17 PM
// Design Name:
// Module Name: myHCU
// Project Name:
// Target Devices:
// Tool Versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Revision 0.02 - Predict not taken: flush IF/DEC and DEC/EXE on a taken branch/jump
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////


module HCU import pipe_pkg::*; (
    input  pipe_reg IF_DEV_reg,
    input  pipe_reg DEC_EXE_reg,
    input  pipe_reg EXE_MEM_reg,
    input  pipe_reg MEM_WB_reg,
    input  logic mispredict,            // branch/jump in EX is taken (fetch guessed not taken)
    output logic [1:0] fsel1, fsel2,
    output logic stallF, stallD, flushD, flushE
);
/* RAW
fsel =  2'b00, no forward
        2'b10, forward from MEM_WB
        2'b01, forward from EXE_MEM
*/
    logic [4:0] ex_rs1, ex_rs2;
    assign ex_rs1 = DEC_EXE_reg.ir[19:15];
    assign ex_rs2 = DEC_EXE_reg.ir[24:20];

    always_comb begin
        fsel1 = 2'b00;                                                  // no forward
        if      (EXE_MEM_reg.reg_write && EXE_MEM_reg.rd != 0 && EXE_MEM_reg.rd == ex_rs1)      fsel1 = 2'b01;  // EX/MEM (newest)
        else if (MEM_WB_reg.reg_write  && MEM_WB_reg.rd  != 0 && MEM_WB_reg.rd  == ex_rs1)   fsel1 = 2'b10;  // MEM/WB
        fsel2 = 2'b00;
        if     (EXE_MEM_reg.reg_write && EXE_MEM_reg.rd != 0 && EXE_MEM_reg.rd == ex_rs2)      fsel2 = 2'b01;  // EX/MEM (newest)
        else if (MEM_WB_reg.reg_write  && MEM_WB_reg.rd  != 0 && MEM_WB_reg.rd  == ex_rs2)   fsel2 = 2'b10;  // MEM/WB
    end

/* lw dependency
*/

    logic [4:0] de_rs1, de_rs2;
    assign de_rs1 = IF_DEV_reg.ir[19:15];
    assign de_rs2 = IF_DEV_reg.ir[24:20];

    logic [6:0] de_op;
    logic uses_rs1, uses_rs2;
    assign de_op    = IF_DEV_reg.ir[6:0];
    assign uses_rs1 = !(de_op == 7'b0110111 || de_op == 7'b0010111 || de_op == 7'b1101111); // not lui/auipc/jal
    assign uses_rs2 =  (de_op == 7'b0110011 || de_op == 7'b0100011 || de_op == 7'b1100011); // R-type/store/branch

    logic lwStall;
    assign lwStall = DEC_EXE_reg.mem_read && DEC_EXE_reg.rd != 0 &&
                     ((uses_rs1 && DEC_EXE_reg.rd == de_rs1) ||
                      (uses_rs2 && DEC_EXE_reg.rd == de_rs2));
                      
/* branch misprediction
   The branch/jump is resolved in EX. The two younger instructions (in fetch
   and in decode) came from the wrong path, so both are squashed:
     - PC is loaded with the correct address (done in otter_cpu)
     - IF_DEV_reg  <- bubble (kills the instruction being fetched)
     - DEC_EXE_reg <- bubble (kills the instruction being decoded)
   Mispredict wins over the lw stall (the stalled instruction is wrong-path).
*/
    assign stallF = lwStall && !mispredict;    // PC enable = !stallF
    assign stallD = lwStall && !mispredict;    // IF_DEV_reg enable = !stallD
    assign flushD = mispredict;                // IF_DEV_reg synch clear
    assign flushE = lwStall || mispredict;     // DEC_EXE_reg synch clear

endmodule