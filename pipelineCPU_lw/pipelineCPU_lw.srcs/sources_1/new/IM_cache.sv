`timescale 1ns / 1ps

module IM_cache (
    input logic clk,
    input logic rst,
    input logic [7:0] index,      // PC[9:2]  selects the row
    input logic [5:0] tag_in,     // PC[15:10] - compared on read, stored on write
    input logic we,               // from controller: fill the row on a miss
    input logic [31:0] data_in,   // instruction coming from main Memory
    output logic hit,             // 1 = row is valid AND tag matches
    output logic [31:0] data_out  // instruction stored in the selected row
);

    // Cache storage: three parallel arrays, all selected by the same index
    logic [5:0] tag_array [0:255];     // 16 rows, 10-bit tag each
    logic [31:0] data_array [0:255];   // 16 rows, 32-bit instruction each
    logic valid_array [0:255];         // 16 rows, 1 valid bit each

    // The instruction in the selected row goes straight out
    assign data_out = data_array[index];

    // Hit only if the row holds real data AND it came from this PC's address
    assign hit = valid_array[index] && (tag_array[index] == tag_in);


    // Write and reset
    always_ff @(posedge clk) begin
        if (rst) begin
            // Empty the cache and every row becomes invalid
            for (int i = 0; i < 256; i++)
                valid_array[i] <= 1'b0;
        end
        else if (we) begin
            // Miss fill: store the instruction, remember its tag, and mark row as valid
            tag_array[index] <= tag_in;
            data_array[index] <= data_in;
            valid_array[index] <= 1'b1;
        end
    end


endmodule
