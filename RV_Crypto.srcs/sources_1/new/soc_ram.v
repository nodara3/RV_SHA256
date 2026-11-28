`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/23/2026 07:47:17 PM
// Design Name: 
// Module Name: soc_ram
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

// Single-port, synchronous-read RAM with byte write enables. Suitable for
// Vivado BRAM inference, to be confirmed by the synthesis utilization report.
// firmware.hex must contain one 32-bit hex word per line, up to MEM_WORDS words.
module soc_ram #(
    parameter integer MEM_WORDS = 16384,
    parameter         MEM_INIT_FILE = "firmware.hex"
) (
    input  wire        clk,
    input  wire        resetn,
    input  wire        valid,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    output reg         ready,
    output reg  [31:0] rdata
);
    localparam integer ADDR_W = $clog2(MEM_WORDS);
    wire [ADDR_W-1:0] word_addr = addr[ADDR_W+1:2];

    (* ram_style = "block" *) reg [31:0] memory [0:MEM_WORDS-1];

    initial begin
        $readmemh(MEM_INIT_FILE, memory);
    end

    // Do not reset RAM contents or rdata: this helps infer dedicated block RAM.
    // The read value and ready pulse are produced one clock after the request.
    always @(posedge clk) begin
        if (valid && !ready && resetn) begin
            rdata <= memory[word_addr]; // read-first behavior on a write
            if (wstrb[0]) memory[word_addr][ 7: 0] <= wdata[ 7: 0];
            if (wstrb[1]) memory[word_addr][15: 8] <= wdata[15: 8];
            if (wstrb[2]) memory[word_addr][23:16] <= wdata[23:16];
            if (wstrb[3]) memory[word_addr][31:24] <= wdata[31:24];
        end
    end

    always @(posedge clk) begin
        if (!resetn)
            ready <= 1'b0;
        else
            ready <= valid && !ready;
    end
endmodule

