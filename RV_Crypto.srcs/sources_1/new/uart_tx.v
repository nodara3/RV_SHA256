`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/23/2026 07:47:17 PM
// Design Name: 
// Module Name: uart_tx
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

// 8-N-1 UART transmitter. System clock stays unchanged; a clock-enable
// counter determines baud timing (no derived clock / CDC needed).
module uart_tx #(
    parameter integer CLK_FREQ_HZ = 100_000_000,
    parameter integer BAUD_RATE   = 115200
) (
    input  wire       clk,
    input  wire       resetn,
    input  wire       start,
    input  wire [7:0] data,
    output wire       busy,
    output reg        tx
);
    localparam integer CLKS_PER_BIT = (CLK_FREQ_HZ + BAUD_RATE/2) / BAUD_RATE;
    localparam [1:0] IDLE=2'd0, START=2'd1, DATA=2'd2, STOP=2'd3;

    reg [1:0]  state;
    reg [31:0] baud_count;
    reg [2:0]  bit_idx;
    reg [7:0]  shift_reg;

    assign busy = (state != IDLE);

    always @(posedge clk) begin
        if (!resetn) begin
            state      <= IDLE;
            tx         <= 1'b1;
            baud_count <= 0;
            bit_idx    <= 0;
            shift_reg  <= 0;
        end else begin
            case (state)
                IDLE: begin
                    tx         <= 1'b1;
                    baud_count <= 0;
                    if (start) begin
                        shift_reg <= data;
                        bit_idx   <= 0;
                        tx        <= 1'b0; // Start bit
                        state     <= START;
                    end
                end
                START: begin
                    if (baud_count == CLKS_PER_BIT-1) begin
                        baud_count <= 0;
                        tx         <= shift_reg[0];
                        state      <= DATA;
                    end else baud_count <= baud_count + 1;
                end
                DATA: begin
                    if (baud_count == CLKS_PER_BIT-1) begin
                        baud_count <= 0;
                        shift_reg  <= {1'b0, shift_reg[7:1]};
                        if (bit_idx == 3'd7) begin
                            tx    <= 1'b1; // Stop bit
                            state <= STOP;
                        end else begin
                            bit_idx <= bit_idx + 1'b1;
                            tx      <= shift_reg[1];
                        end
                    end else baud_count <= baud_count + 1;
                end
                STOP: begin
                    if (baud_count == CLKS_PER_BIT-1) begin
                        baud_count <= 0;
                        tx         <= 1'b1;
                        state      <= IDLE;
                    end else baud_count <= baud_count + 1;
                end
                default: begin
                    state <= IDLE;
                    tx    <= 1'b1;
                end
            endcase
        end
    end
endmodule
