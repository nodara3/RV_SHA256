`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/23/2026 07:47:17 PM
// Design Name: 
// Module Name: fifo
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

module fifo #(
    parameter integer DATA_WIDTH = 8,
    parameter integer DEPTH      = 64
) (
    input  wire                      clk,
    input  wire                      resetn,
    input  wire                      wr_en,
    input  wire [DATA_WIDTH-1:0]     wr_data,
    input  wire                      rd_en,
    output wire [DATA_WIDTH-1:0]     rd_data,
    output wire                      full,
    output wire                      empty,
    output reg  [$clog2(DEPTH+1)-1:0] level
);
    localparam integer PTR_W = $clog2(DEPTH);

    reg [DATA_WIDTH-1:0] fifo_mem [0:DEPTH-1];
    reg [PTR_W-1:0] rd_ptr, wr_ptr;

    wire write_fire = wr_en && !full;
    wire read_fire  = rd_en && !empty;

    assign full    = (level == DEPTH);
    assign empty   = (level == 0);
    assign rd_data = fifo_mem[rd_ptr];

    always @(posedge clk) begin
        if (!resetn) begin
            rd_ptr <= {PTR_W{1'b0}};
            wr_ptr <= {PTR_W{1'b0}};
            level  <= 0;
        end else begin
            if (write_fire) begin
                fifo_mem[wr_ptr] <= wr_data;
                wr_ptr <= (wr_ptr == DEPTH-1) ? {PTR_W{1'b0}} : wr_ptr + 1'b1;
            end
            if (read_fire) begin
                rd_ptr <= (rd_ptr == DEPTH-1) ? {PTR_W{1'b0}} : rd_ptr + 1'b1;
            end
            case ({write_fire, read_fire})
                2'b10: level <= level + 1'b1;
                2'b01: level <= level - 1'b1;
                default: level <= level;
            endcase
        end
    end
endmodule