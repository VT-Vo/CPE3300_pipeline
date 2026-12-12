`timescale 1ns / 1ps

module IM_cache_ctrl (
    input logic clk,
    input logic rst,
    input logic hit,     // from IM_cache
    input  logic abort,    // = mispredict
    output logic we,      // to IM_cache: write the row this cycle
    output logic stall,    // to the CPU: hold PC + IF_DEV_reg, bubble into EXE
    output logic filling   // 1 = use Memory's output as the instruction
);

    typedef enum logic {COMPARE, ALLOCATE} state_t;
    state_t state, next_state;

    // State register
    always_ff @(posedge clk) begin
        if (rst) state <= COMPARE;
        else state <= next_state;
    end

    // Next state and outputs
    always_comb begin
        filling = 1'b0;
        next_state = state;
        we = 1'b0;
        stall = 1'b0;

        case (state)
            COMPARE: begin
                if (!hit) begin
                    stall = 1'b1;
                    if (!abort) next_state = ALLOCATE;   // drop the miss if the PC is redirected
                end
            end

            ALLOCATE: begin
                we      = 1'b1;
                filling = 1'b1;   
                stall   = 1'b0;   // no second stall cycle
                next_state = COMPARE;
            end

            default: next_state = COMPARE;
        endcase
    end

endmodule
