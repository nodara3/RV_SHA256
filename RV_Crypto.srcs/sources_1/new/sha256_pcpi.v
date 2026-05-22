`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/16/2026 07:32:10 PM
// Design Name: 
// Module Name: sha256_pcpi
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


`timescale 1ns/1ps

module sha256_pcpi (
    input  wire        clk,
    input  wire        resetn,

    input  wire        pcpi_valid,
    input  wire [31:0] pcpi_insn,
    input  wire [31:0] pcpi_rs1,
    input  wire [31:0] pcpi_rs2,
    output wire        pcpi_wait,
    output reg         pcpi_ready,
    output reg         pcpi_wr,
    output reg  [31:0] pcpi_rd
);

    localparam [6:0] OPCODE_CUSTOM_0 = 7'b0001011; // 0x0b

    wire [6:0] opcode = pcpi_insn[6:0];
    wire [2:0] funct3 = pcpi_insn[14:12];
    wire [6:0] funct7 = pcpi_insn[31:25];

    wire is_sha256_custom = pcpi_valid &&
                            opcode == OPCODE_CUSTOM_0 &&
                            funct3 == 3'b000 &&
                            funct7 <= 7'd3;

    // pcpi_rs2 is currently unused. Referencing it avoids lint warnings in some tools.
    wire [31:0] unused_rs2 = pcpi_rs2;

    function [31:0] rotr32;
        input [31:0] x;
        input integer n;
        begin
            rotr32 = (x >> n) | (x << (32 - n));
        end
    endfunction

    wire [31:0] sum0 = rotr32(pcpi_rs1,  2) ^ rotr32(pcpi_rs1, 13) ^ rotr32(pcpi_rs1, 22);
    wire [31:0] sum1 = rotr32(pcpi_rs1,  6) ^ rotr32(pcpi_rs1, 11) ^ rotr32(pcpi_rs1, 25);
    wire [31:0] sig0 = rotr32(pcpi_rs1,  7) ^ rotr32(pcpi_rs1, 18) ^ (pcpi_rs1 >> 3);
    wire [31:0] sig1 = rotr32(pcpi_rs1, 17) ^ rotr32(pcpi_rs1, 19) ^ (pcpi_rs1 >> 10);

    reg [31:0] result;

    always @* begin
        case (funct7)
            7'd0: result = sum0;
            7'd1: result = sum1;
            7'd2: result = sig0;
            7'd3: result = sig1;
            default: result = 32'h0000_0000;
        endcase
    end

    // Tell PicoRV32 that this instruction is being handled by the coprocessor.
    // The result is returned one clock after pcpi_valid is observed.
    assign pcpi_wait = is_sha256_custom;

    always @(posedge clk) begin
        if (!resetn) begin
            pcpi_ready <= 1'b0;
            pcpi_wr    <= 1'b0;
            pcpi_rd    <= 32'h0000_0000;
        end else begin
            pcpi_ready <= 1'b0;
            pcpi_wr    <= 1'b0;
            pcpi_rd    <= 32'h0000_0000;

            if (is_sha256_custom) begin
                pcpi_ready <= 1'b1;
                pcpi_wr    <= 1'b1;
                pcpi_rd    <= result ^ (unused_rs2 & 32'h0000_0000);
            end
        end
    end

endmodule
