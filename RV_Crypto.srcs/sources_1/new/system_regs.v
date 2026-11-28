`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/23/2026 07:59:01 PM
// Design Name: 
// Module Name: system_regs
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

module system_regs (
    input  wire        clk,
    input  wire        resetn,

    // Memory-mapped interface
    input  wire        valid,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,

    output reg         ready,
    output reg  [31:0] rdata,

    // Finish / PASS / FAIL
    output reg         finish_valid,
    output reg  [31:0] finish_code,

    // FPGA status outputs
    output reg         done_o,
    output wire        pass_o
);

    // Memory-mapped register addresses
    localparam [31:0] FINISH_ADDR = 32'h1000_0004;
    localparam [31:0] CYCLE_LO    = 32'h2000_0000;
    localparam [31:0] CYCLE_HI    = 32'h2000_0004;

    localparam [31:0] PASS_CODE   = 32'h5555_AAAA;

    // 64-bit free-running cycle counter
    reg [63:0] cycle_count;

    // PASS when execution is complete and finish code matches
    assign pass_o = done_o && (finish_code == PASS_CODE);

    always @(posedge clk) begin
        if (!resetn) begin
            ready        <= 1'b0;
            rdata        <= 32'h0000_0000;

            finish_valid <= 1'b0;
            finish_code  <= 32'h0000_0000;

            done_o       <= 1'b0;
            cycle_count  <= 64'd0;
        end
        else begin

            // Increment cycle counter every clock cycle
            cycle_count <= cycle_count + 64'd1;

            // Default outputs
            ready        <= 1'b0;
            finish_valid <= 1'b0;

            // Process memory-mapped transaction
            if (valid && !ready) begin

                ready <= 1'b1;
                rdata <= 32'h0000_0000;

                case (addr)

                    // Finish register
                    FINISH_ADDR: begin

                        rdata <= finish_code;

                        if (|wstrb) begin
                            finish_code  <= wdata;
                            finish_valid <= 1'b1;
                            done_o       <= 1'b1;
                        end
                    end

                    // Cycle counter lower 32 bits
                    CYCLE_LO: begin
                        rdata <= cycle_count[31:0];
                    end

                    // Cycle counter upper 32 bits
                    CYCLE_HI: begin
                        rdata <= cycle_count[63:32];
                    end

                    default: begin
                        rdata <= 32'h0000_0000;
                    end

                endcase
            end
        end
    end

endmodule
