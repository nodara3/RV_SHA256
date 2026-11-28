`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/23/2026 07:47:17 PM
// Design Name: 
// Module Name: soc_bus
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

module soc_bus #(
    parameter integer MEM_WORDS = 16384
) (
    input  wire        cpu_valid,
    input  wire [31:0] cpu_addr,
    output reg         cpu_ready,
    output reg  [31:0] cpu_rdata,

    output wire        ram_valid,
    input  wire        ram_ready,
    input  wire [31:0] ram_rdata,

    output wire        uart_valid,
    input  wire        uart_ready,
    input  wire [31:0] uart_rdata,

    output wire        sys_valid,
    input  wire        sys_ready,
    input  wire [31:0] sys_rdata
);
    localparam [31:0] RAM_BYTES = MEM_WORDS * 4;

    wire ram_sel  = (cpu_addr < RAM_BYTES);
    wire uart_sel = (cpu_addr == 32'h1000_0000) ||
                    (cpu_addr == 32'h1000_0008);
    wire sys_sel  = (cpu_addr == 32'h1000_0004) ||
                    (cpu_addr == 32'h2000_0000) ||
                    (cpu_addr == 32'h2000_0004);

    assign ram_valid  = cpu_valid && ram_sel;
    assign uart_valid = cpu_valid && uart_sel;
    assign sys_valid  = cpu_valid && sys_sel;

    always @* begin
        cpu_ready = 1'b0;
        cpu_rdata = 32'h0000_0000;
        if (cpu_valid) begin
            if (ram_sel) begin
                cpu_ready = ram_ready;
                cpu_rdata = ram_rdata;
            end else if (uart_sel) begin
                cpu_ready = uart_ready;
                cpu_rdata = uart_rdata;
            end else if (sys_sel) begin
                cpu_ready = sys_ready;
                cpu_rdata = sys_rdata;
            end else begin
                // Preserve old behavior: unmapped reads return 0, writes ignored.
                // In a larger SoC this could instead report an access fault.
                cpu_ready = 1'b1;
            end
        end
    end
endmodule