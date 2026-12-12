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
// Additional Comments:
// 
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
    
    logic [31:0] fwd_rs1, fwd_rs2;
    logic [1:0] fsel1, fsel2;
    logic stallF, stallD, flushE;

    // Instruction cache signals
    logic [31:0] mem_instr;     // instruction read from main Memory (port 1)
    logic ic_hit, ic_we, ic_stall;  // cache hit, cache write enable, cache miss stall
    logic lw_stallF, lw_stallD, lw_flushE;  // stall/flush requests from the hazard unit

    // Branch / jump (resolved in EX, predict not taken)
    logic [1:0] pcSourceE;      // PC mux select from the instruction in EX
    logic mispredict;           // 1 = branch taken or jump in EX
    logic flushD;               // clear IF_DEV_reg (wrong-path instruction)
    
    logic [31:0] ic_data;     // instruction read from the cache
    logic ic_filling;         // 1 = cache is being filled this cycle
    
    /*
    typedef struct packed {
       logic [31:0] ir;
       logic [31:0] PC;
       logic [31:0] PC_PLUS4;
       logic [11:7] rd;
       logic [31:0] rs1;
       logic [31:0] rs2;
       logic [31:0] alu_result; // can be ADDR2 for MEM
       logic [31:0] mem_result;

       // logic [31:0] j_imm;
       // logic [31:0] b_imm;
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
    } pipe_reg;
    */
    
    pipe_reg IF_DEV_reg;
    pipe_reg DEC_EXE_reg;
    pipe_reg EXE_MEM_reg;
    pipe_reg MEM_WB_reg;
    
    //cpu output assigns
    assign iobus_addr = EXE_MEM_reg.alu_result;
    assign iobus_out = EXE_MEM_reg.rs2;
    assign ir = ic_filling ? mem_instr : ic_data;
    
    always_comb begin
        regWrite    = !(IF_DEV_reg.ir[6:0] == 7'b0100011 || IF_DEV_reg.ir[6:0] == 7'b1100011); // not a store/branch
        memWE2      = (IF_DEV_reg.ir[6:0] == 7'b0100011); // store
        memRDEN2    = (IF_DEV_reg.ir[6:0] == 7'b0000011); // load
    end
    
    always_ff @ (posedge clk) begin
        if (rst || flushD) IF_DEV_reg <= '0;
        else if (!stallD) begin 
            IF_DEV_reg.PC <= pc_out;
            IF_DEV_reg.PC_PLUS4 <= pc_out + 4;
            IF_DEV_reg.ir  <= ir;
        end
    end
    
    always_ff @ (posedge clk) begin
        if (rst || flushE) DEC_EXE_reg <= '0;
        else begin
        DEC_EXE_reg     <= IF_DEV_reg;
        
        DEC_EXE_reg.rd  <= IF_DEV_reg.ir[11:7];
        DEC_EXE_reg.rs1 <= rs1;
        DEC_EXE_reg.rs2 <= rs2;
       
        DEC_EXE_reg.j_imm <= jtype;
        DEC_EXE_reg.b_imm <= btype;
        DEC_EXE_reg.u_imm <= utype;
        DEC_EXE_reg.i_imm <= itype;
        DEC_EXE_reg.s_imm <= stype;
        
        // DEC_EXE_reg.br_eq <= br_eq;
        // DEC_EXE_reg.br_lt <= br_lt;
        // DEC_EXE_reg.br_ltu <= br_ltu;
        
        // DEC_EXE_reg.jalr <= jalr;
        // DEC_EXE_reg.branch <= branch;
        // DEC_EXE_reg.jal <= jal;
        
        DEC_EXE_reg.reg_write   <= regWrite;
        DEC_EXE_reg.result_src  <= rf_wr_sel;
        DEC_EXE_reg.mem_write   <= memWE2;
        // DEC_EXE_reg.PC_write    <= 1; // PCwrite;
        // DEC_EXE_reg.mem_fetch   <= 1; // memRDEN1;
        DEC_EXE_reg.mem_read    <= memRDEN2;
        // DEC_EXE_reg.PC_source <= pcSource;
        DEC_EXE_reg.ALU_control <= alu_fun;
        DEC_EXE_reg.ALU_srcA    <= alu_srcA;
        DEC_EXE_reg.ALU_srcB    <= alu_srcB;
        end
    end
    
    // assign PC_src = (DEC_EXE_reg.jump || (DEC_EXE_reg.branch && alu_result));
    
    always_ff @ (posedge clk) begin
        EXE_MEM_reg             <= DEC_EXE_reg;
        EXE_MEM_reg.alu_result  <= alu_result;
        EXE_MEM_reg.rs1         <= fwd_rs1;
        EXE_MEM_reg.rs2         <= fwd_rs2;
    end
    
    always_ff @ (posedge clk) begin
        MEM_WB_reg  <= EXE_MEM_reg;
        MEM_WB_reg.mem_result <= dout2;
    end
    
    /*
    ProgRom myProgRom(
        .PROG_CLK(clk),
        .PROG_ADDR(pc_out),
        .INSTRUCT(ir)
    );
    */
    
    /*
    //FSM module
    otter_fsm myFSM (
        .rst (rst),
        .clk (clk),
        .intr (intr),
        .opcode (IF_DEV_reg.ir[6:0]),
        .reset (reset),
        .PCwrite (PCwrite),
        .regWrite (regWrite),
        .memWE2 (memWE2),
        .memRDEN1 (memRDEN1),
        .memRDEN2 (memRDEN2)    );
    */
    
    //Decoder module
    // DECODE
    otter_dcdr myDCDR (
        .ir30 (IF_DEV_reg.ir[30]),
        .br_eq (br_eq), //***** CHANGE WHEN BRANCH HAZARD
        .br_lt (br_lt),
        .br_ltu (br_ltu),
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
        .MEM_RDEN1 (1'b1),    // always read; the cache decides when to use it
        .MEM_RDEN2 (EXE_MEM_reg.mem_read),
        .MEM_WE2 (EXE_MEM_reg.mem_write),
        .MEM_ADDR1 (pc_out[15:2]), // CHANGE WHEN BRANCH HAZARD
        .MEM_ADDR2 (EXE_MEM_reg.alu_result),
        .MEM_DIN2 (EXE_MEM_reg.rs2),
        .MEM_SIZE (EXE_MEM_reg.ir[13:12]),
        .MEM_SIGN (EXE_MEM_reg.ir[14]),
        .IO_IN (iobus_in),
        .IO_WR (iobus_wr),
        .MEM_DOUT1 (mem_instr),  // goes to the cache, not straight to ir
        .MEM_DOUT2 (dout2)  );

    //Instruction cache (direct-mapped, 16 x 1 word)
    // FETCH
    IM_cache myIMcache (
        .clk (clk),
        .rst (rst),
        .index (pc_out[5:2]),  // which row
        .tag_in (pc_out[15:6]), // which address
        .we (ic_we),
        .data_in (mem_instr), // filled from Memory on a miss
        .hit (ic_hit),
        .data_out (ic_data) ); // instruction for IF_DEV_reg

    //Instruction cache controller
    IM_cache_ctrl myIMctrl (
        .clk (clk),
        .rst (rst),
        .hit (ic_hit),
        .we (ic_we),
        .stall (ic_stall),
        .abort (mispredict),
        .filling (ic_filling)
        );
    
    //PC and PC mux module
    PC_PCmux myPC (
        .reset (rst),
        .PCwrite (!stallF), // IF_DEV_reg.PC_write),
        .clk (clk),
        .jalr (jalr),
        .branch (branch),
        .jal (jal),
        .pcSource (pcSourceE),
        .PCout (pc_out) );
    
    //Branch address generator module
    // TO BE DONE
    BAG myBag (
        .jtype (DEC_EXE_reg.j_imm),
        .btype (DEC_EXE_reg.b_imm),
        .itype (DEC_EXE_reg.i_imm),
        .rs1 (fwd_rs1),
        .pc (DEC_EXE_reg.PC),
        .jalr (jalr),
        .branch (branch),
        .jal (jal)  );
        
    //Branch condition generator module
    // TO BE DONE
    BCG myBcg (
        .rs1 (fwd_rs1),
        .rs2 (fwd_rs2),
        .br_eq (br_eq),
        .br_lt (br_lt),
        .br_ltu (br_ltu)    );
    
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
    
    HCU myHCU (
        .IF_DEV_reg(IF_DEV_reg),
        .DEC_EXE_reg(DEC_EXE_reg),
        .EXE_MEM_reg(EXE_MEM_reg),
        .MEM_WB_reg(MEM_WB_reg),
        .mispredict(mispredict),
        .fsel1(fsel1),
        .fsel2(fsel2),
        .stallF(lw_stallF),
        .stallD(lw_stallD),
        .flushD(flushD),
        .flushE(lw_flushE)
        );

    // PC source for the branch/jump in EX
    always_comb begin
        case (DEC_EXE_reg.ir[6:0])
            7'b1101111: pcSourceE = 2'b11;                          // jal
            7'b1100111: pcSourceE = 2'b01;                          // jalr
            7'b1100011: begin                                       // branch
                case (DEC_EXE_reg.ir[14:12])
                    3'b000:  pcSourceE = br_eq   ? 2'b10 : 2'b00;   // beq
                    3'b001:  pcSourceE = !br_eq  ? 2'b10 : 2'b00;   // bne
                    3'b100:  pcSourceE = br_lt   ? 2'b10 : 2'b00;   // blt
                    3'b101:  pcSourceE = !br_lt  ? 2'b10 : 2'b00;   // bge
                    3'b110:  pcSourceE = br_ltu  ? 2'b10 : 2'b00;   // bltu
                    3'b111:  pcSourceE = !br_ltu ? 2'b10 : 2'b00;   // bgeu
                    default: pcSourceE = 2'b00;
                endcase
            end
            default:    pcSourceE = 2'b00;
        endcase
    end
    assign mispredict = (pcSourceE != 2'b00);

    // Stall if EITHER a lw dependency OR an instruction cache miss needs it.
    // A mispredict overrides both: the PC must load the target.
    assign stallF = (lw_stallF | ic_stall) & !mispredict;
    assign stallD = (lw_stallD | ic_stall) & !mispredict;
    assign flushE = lw_flushE | ic_stall;
    
    
    // forward mux A & B
    always_comb begin
        case (fsel1)
            2'b01:   fwd_rs1 = EXE_MEM_reg.alu_result;   // newest
            2'b10:   fwd_rs1 = regmuxout;                // WB value
            default: fwd_rs1 = DEC_EXE_reg.rs1;          // from regfile
        endcase
        case (fsel2)
            2'b01:   fwd_rs2 = EXE_MEM_reg.alu_result;
            2'b10:   fwd_rs2 = regmuxout;
            default: fwd_rs2 = DEC_EXE_reg.rs2;
        endcase
    end
endmodule

