`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer: Aidan Sheridan
//
// Create Date: 11/13/2025 10:43:01 AM
// Design Name:
// Module Name: otter_cpu
// Project Name:
// Target Devices:
// Tool Versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Revision 0.02 - Static branch prediction: always predict NOT taken
// Additional Comments:
//   FETCH : always fetches PC+4 (predict not taken)
//   EXE   : BCG/BAG use the forwarded operands to find the real outcome/target.
//           If the branch/jump is taken, the guess was wrong:
//           PC <= target and the two wrong-path instructions
//           (IF_DEV_reg, DEC_EXE_reg) are flushed (2-cycle penalty).
//////////////////////////////////////////////////////////////////////////////////

module otter_cpu import pipe_pkg::*;(rst,intr,iobus_in,clk,iobus_wr,iobus_out,iobus_addr);
    //IO
    input rst,intr,clk;
    input [31:0] iobus_in;
    output iobus_wr;
    output [31:0] iobus_out,iobus_addr;

    //internal signals
    logic [31:0] pc_out,ir,jtype,btype,utype,itype,stype;
    logic memRDEN1,memRDEN2,memWE2,reset,PCwrite,regWrite;
    logic br_eq,br_lt,br_ltu,alu_srcA;
    logic [1:0] alu_srcB, pcSource,rf_wr_sel;
    logic [3:0] alu_fun;
    logic [31:0] jalr,branch,jal,rs1,rs2,regmuxout,dout2;
    logic [31:0] alu_result,amuxout,bmuxout;

    logic [31:0] fwd_rs1, fwd_rs2, exmem_fwd;
    logic [1:0] fsel1, fsel2;
    logic stallF, stallD, flushD, flushE;
    
    // Instruction cache signals
   // logic [31:0] mem_instr;     // instruction read from main Memory (port 1)
   // logic ic_hit, ic_we, ic_stall;  // cache hit, cache write enable, cache miss stall
   // logic lw_stallF, lw_stallD, lw_flushE;  // stall/flush requests from the hazard unit
    
    // branch handling (predict not taken)
    logic [31:0] next_pc;
    logic        ex_is_branch, ex_is_jal, ex_is_jalr, ex_is_ctrl;
    logic        ex_br_cond, ex_taken;
    logic [31:0] ex_target;         // real target of branch/jump in EX
    logic        mispredict;        // taken branch/jump in EX -> redirect + flush

    // struct in pipe_pkg.sv
    pipe_reg IF_DEV_reg;
    pipe_reg DEC_EXE_reg;
    pipe_reg EXE_MEM_reg;
    pipe_reg MEM_WB_reg;

    //cpu output assigns
    assign iobus_addr = EXE_MEM_reg.alu_result;
    assign iobus_out = EXE_MEM_reg.rs2;

    always_comb begin
        regWrite    = !(IF_DEV_reg.ir[6:0] == 7'b0100011 || IF_DEV_reg.ir[6:0] == 7'b1100011); // not a store/branch
        memWE2      = (IF_DEV_reg.ir[6:0] == 7'b0100011); // store
        memRDEN2    = (IF_DEV_reg.ir[6:0] == 7'b0000011); // load
    end

    // ============================ FETCH ============================
    // next PC: always predict not taken (PC+4), unless a taken
    // branch/jump in EX redirects the PC to its target
    assign next_pc = mispredict ? ex_target : pc_out + 4;

    PC myPC (
        .reset (rst),
        .PCwrite (!stallF),
        .clk (clk),
        .mux (next_pc),
        .PC (pc_out) );

    always_ff @ (posedge clk) begin
        if (rst || flushD) IF_DEV_reg <= '0;            // bubble
        else if (!stallD) begin
            IF_DEV_reg.PC          <= pc_out;
            IF_DEV_reg.PC_PLUS4    <= pc_out + 4;
            IF_DEV_reg.ir          <= ir;
            IF_DEV_reg.valid       <= 1'b1;
        end
    end

    // ============================ DECODE ============================
    always_ff @ (posedge clk) begin
        if (rst || flushE || !IF_DEV_reg.valid) DEC_EXE_reg <= '0;   // bubble
        else begin
        DEC_EXE_reg     <= IF_DEV_reg;      // also carries valid

        DEC_EXE_reg.rd  <= IF_DEV_reg.ir[11:7];
        DEC_EXE_reg.rs1 <= rs1;
        DEC_EXE_reg.rs2 <= rs2;

        DEC_EXE_reg.j_imm <= jtype;
        DEC_EXE_reg.b_imm <= btype;
        DEC_EXE_reg.u_imm <= utype;
        DEC_EXE_reg.i_imm <= itype;
        DEC_EXE_reg.s_imm <= stype;

        DEC_EXE_reg.reg_write   <= regWrite;
        DEC_EXE_reg.result_src  <= rf_wr_sel;
        DEC_EXE_reg.mem_write   <= memWE2;
        DEC_EXE_reg.mem_read    <= memRDEN2;
        DEC_EXE_reg.ALU_control <= alu_fun;
        DEC_EXE_reg.ALU_srcA    <= alu_srcA;
        DEC_EXE_reg.ALU_srcB    <= alu_srcB;
        end
    end

    always_ff @ (posedge clk) begin
        if (rst) EXE_MEM_reg <= '0;
        else begin
        EXE_MEM_reg             <= DEC_EXE_reg;
        EXE_MEM_reg.alu_result  <= alu_result;
        EXE_MEM_reg.rs1         <= fwd_rs1;
        EXE_MEM_reg.rs2         <= fwd_rs2;
        end
    end

    always_ff @ (posedge clk) begin
        if (rst) MEM_WB_reg <= '0;
        else begin
        MEM_WB_reg  <= EXE_MEM_reg;
        MEM_WB_reg.mem_result <= dout2;
        end
    end

    //Decoder module
    // DECODE
    // (pcSource is no longer used: branches are resolved in EX, see below)
    otter_dcdr myDCDR (
        .ir30 (IF_DEV_reg.ir[30]),
        .br_eq (1'b0),
        .br_lt (1'b0),
        .br_ltu (1'b0),
        .func3 (IF_DEV_reg.ir[14:12]),
        .opcode (IF_DEV_reg.ir[6:0]),
        .alu_srcA (alu_srcA),
        .alu_srcB (alu_srcB),
        .pcSource (pcSource),
        .rf_wr_sel (rf_wr_sel),
        .alu_fun (alu_fun)  );

    //memory module
    Memory my_memory (
        .MEM_CLK (clk),
        .MEM_RDEN1 (!stallD),
        .MEM_RDEN2 (EXE_MEM_reg.mem_read),
        .MEM_WE2 (EXE_MEM_reg.mem_write),
        .MEM_ADDR1 (pc_out[15:2]),
        .MEM_ADDR2 (EXE_MEM_reg.alu_result),
        .MEM_DIN2 (EXE_MEM_reg.rs2),
        .MEM_SIZE (EXE_MEM_reg.ir[13:12]),
        .MEM_SIGN (EXE_MEM_reg.ir[14]),
        .IO_IN (iobus_in),
        .IO_WR (iobus_wr),
        .MEM_DOUT1 (ir),
        .MEM_DOUT2 (dout2)  );

    //Immediate generator module
    // DECODE
    Imm_Gen myImmGen (
        .ir (IF_DEV_reg.ir[31:7]),
        .jtype (jtype),
        .btype (btype),
        .utype (utype),
        .itype (itype),
        .stype (stype)  );

    //Register file module
    regFile myRegFile (
        .clk (clk),
        .en (MEM_WB_reg.reg_write),
        .wa (MEM_WB_reg.rd),
        .adr1 (IF_DEV_reg.ir[19:15]),
        .adr2 (IF_DEV_reg.ir[24:20]),
        .wd (regmuxout),
        .rs1 (rs1),
        .rs2 (rs2)  );

    //Reg file mux
    always_comb begin
        case (MEM_WB_reg.result_src)
            2'b00 : regmuxout = MEM_WB_reg.PC_PLUS4;
            2'b01 : regmuxout = 32'd0;
            2'b10 : regmuxout = MEM_WB_reg.mem_result;
            2'b11 : regmuxout = MEM_WB_reg.alu_result;
            default : regmuxout = 32'd0;
        endcase
    end

    // ============================ EXECUTE ============================
    //ALU module
    alu myALU (
        .srcA (amuxout),
        .srcB (bmuxout),
        .alu_fun (DEC_EXE_reg.ALU_control),
        .result (alu_result)    );

    //ALU mux a
    always_comb begin
        case (DEC_EXE_reg.ALU_srcA)
            1'b0 : amuxout = fwd_rs1;
            1'b1 : amuxout = DEC_EXE_reg.u_imm;
            default : amuxout = 32'd0;
        endcase
    end

    //ALU mux b
    always_comb begin
        case (DEC_EXE_reg.ALU_srcB)
            2'b00 : bmuxout = fwd_rs2;
            2'b01 : bmuxout = DEC_EXE_reg.i_imm;
            2'b10 : bmuxout = DEC_EXE_reg.s_imm;
            2'b11 : bmuxout = DEC_EXE_reg.PC;
            default : bmuxout = 32'd0;
        endcase
    end

    //Branch condition generator module (EX, uses forwarded operands)
    BCG myBcg (
        .rs1 (fwd_rs1),
        .rs2 (fwd_rs2),
        .br_eq (br_eq),
        .br_lt (br_lt),
        .br_ltu (br_ltu)    );

    //Branch address generator module (EX)
    BAG myBag (
        .jtype (DEC_EXE_reg.j_imm),
        .btype (DEC_EXE_reg.b_imm),
        .itype (DEC_EXE_reg.i_imm),
        .rs1 (fwd_rs1),
        .pc (DEC_EXE_reg.PC),
        .jalr (jalr),
        .branch (branch),
        .jal (jal)  );

    // branch resolution (predicted not taken -> any taken branch/jump flushes)
    assign ex_is_branch = (DEC_EXE_reg.ir[6:0] == 7'b1100011);
    assign ex_is_jal    = (DEC_EXE_reg.ir[6:0] == 7'b1101111);
    assign ex_is_jalr   = (DEC_EXE_reg.ir[6:0] == 7'b1100111);
    assign ex_is_ctrl   = ex_is_branch || ex_is_jal || ex_is_jalr;

    always_comb begin
        case (DEC_EXE_reg.ir[14:12])
            3'b000 : ex_br_cond =  br_eq;   // beq
            3'b001 : ex_br_cond = !br_eq;   // bne
            3'b100 : ex_br_cond =  br_lt;   // blt
            3'b101 : ex_br_cond = !br_lt;   // bge
            3'b110 : ex_br_cond =  br_ltu;  // bltu
            3'b111 : ex_br_cond = !br_ltu;  // bgeu
            default: ex_br_cond = 1'b0;
        endcase

        ex_taken = ex_is_jal || ex_is_jalr || (ex_is_branch && ex_br_cond);

        if (ex_is_jal)       ex_target = jal;
        else if (ex_is_jalr) ex_target = {jalr[31:1], 1'b0};   // spec: clear bit 0
        else                 ex_target = branch;

        // fetch guessed "not taken", so any taken branch/jump was mispredicted
        mispredict = DEC_EXE_reg.valid && ex_taken;
    end

    HCU myHCU (
        .IF_DEV_reg(IF_DEV_reg),
        .DEC_EXE_reg(DEC_EXE_reg),
        .EXE_MEM_reg(EXE_MEM_reg),
        .MEM_WB_reg(MEM_WB_reg),
        .mispredict(mispredict),
        .fsel1(fsel1),
        .fsel2(fsel2),
        .stallF(stallF),
        .stallD(stallD),
        .flushD(flushD),
        .flushE(flushE)
        );

    // value forwarded from EX/MEM: jal/jalr write PC+4, everything else the ALU result
    assign exmem_fwd = (EXE_MEM_reg.result_src == 2'b00) ? EXE_MEM_reg.PC_PLUS4
                                                         : EXE_MEM_reg.alu_result;

    // forward mux A & B
    always_comb begin
        case (fsel1)
            2'b01:   fwd_rs1 = exmem_fwd;                // newest
            2'b10:   fwd_rs1 = regmuxout;                // WB value
            default: fwd_rs1 = DEC_EXE_reg.rs1;          // from regfile
        endcase
        case (fsel2)
            2'b01:   fwd_rs2 = exmem_fwd;
            2'b10:   fwd_rs2 = regmuxout;
            default: fwd_rs2 = DEC_EXE_reg.rs2;
        endcase
    end
endmodule
