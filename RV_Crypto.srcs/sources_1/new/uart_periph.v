`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/23/2026 07:47:17 PM
// Design Name: 
// Module Name: uart_periph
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

// FIFO-buffered MMIO UART transmitter.
// DATA   0x1000_0000: write low byte to enqueue, blocks when FIFO full.
// STATUS 0x1000_0008: read [0]=full, [1]=empty, [2]=busy, [3]=idle,
//                            [15:8]=FIFO occupancy.
module uart_periph #(
    parameter integer CLK_FREQ_HZ = 100_000_000,
    parameter integer BAUD_RATE   = 115200,
    parameter integer FIFO_DEPTH  = 64
) (
    input  wire        clk,
    input  wire        resetn,
    input  wire        valid,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    output reg         ready,
    output reg  [31:0] rdata,
    output wire        uart_tx_o,
    output wire        uart_idle_o,
    output reg         debug_valid,
    output reg  [7:0]  debug_data
);
    localparam [31:0] UART_DATA_ADDR   = 32'h1000_0000;
    localparam [31:0] UART_STATUS_ADDR = 32'h1000_0008;

    wire fifo_full, fifo_empty, tx_busy;
    wire [7:0] fifo_data_out;
    wire [$clog2(FIFO_DEPTH+1)-1:0] fifo_level;
    wire [7:0] fifo_level_byte = fifo_level; // FIFO_DEPTH <= 255 recommended

    wire tx_write = (addr == UART_DATA_ADDR) && (|wstrb);
    wire write_accept = resetn && valid && !ready &&
                        tx_write && !fifo_full;
    wire tx_start = resetn && !tx_busy && !fifo_empty;

    assign uart_idle_o = fifo_empty && !tx_busy;
    wire [31:0] status = {16'h0, fifo_level_byte, 4'h0,
                          uart_idle_o, tx_busy, fifo_empty, fifo_full};

    fifo #(.DATA_WIDTH(8), .DEPTH(FIFO_DEPTH)) u_fifo (
        .clk(clk),
        .resetn(resetn),
        .wr_en(write_accept),
        .wr_data(wdata[7:0]),
        .rd_en(tx_start),
        .rd_data(fifo_data_out),
        .full(fifo_full),
        .empty(fifo_empty),
        .level(fifo_level)
    );

    uart_tx #(.CLK_FREQ_HZ(CLK_FREQ_HZ), .BAUD_RATE(BAUD_RATE)) u_tx (
        .clk(clk),
        .resetn(resetn),
        .start(tx_start),
        .data(fifo_data_out),
        .busy(tx_busy),
        .tx(uart_tx_o)
    );

    always @(posedge clk) begin
        if (!resetn) begin
            ready       <= 1'b0;
            rdata       <= 32'h0;
            debug_valid <= 1'b0;
            debug_data  <= 8'h0;
        end else begin
            ready       <= 1'b0;
            debug_valid <= 1'b0;

            if (valid && !ready) begin
                if (tx_write) begin
                    // Exactly one FIFO push per accepted MMIO transaction.
                    // If full, keep ready low and let the CPU wait.
                    if (!fifo_full) begin
                        ready       <= 1'b1;
                        rdata       <= 32'h0;
                        debug_valid <= 1'b1;
                        debug_data  <= wdata[7:0];
                    end
                end else begin
                    // Reads and non-TX writes acknowledge in one cycle.
                    ready <= 1'b1;
                    case (addr)
                        UART_STATUS_ADDR: rdata <= status;
                        UART_DATA_ADDR:   rdata <= status;
                        default:          rdata <= 32'h0;
                    endcase
                end
            end
        end
    end
endmodule