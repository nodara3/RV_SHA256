`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/16/2026 07:28:19 PM
// Design Name: 
// Module Name: soc_top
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

module soc_top #(
    parameter integer MEM_WORDS = 16384, // 64 KiB
    parameter MEM_INIT_FILE = "firmware.hex"
) (
    input  wire        clk,
    input  wire        resetn,

    output wire        trap,

    output reg         uart_valid,
    output reg  [7:0]  uart_data,

    output reg         finish_valid,
    output reg  [31:0] finish_code
);

    // PicoRV32 native memory interface
    wire        mem_valid;
    wire        mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    reg  [31:0] mem_rdata;

    // Unused look-ahead interface signals
    wire        mem_la_read;
    wire        mem_la_write;
    wire [31:0] mem_la_addr;
    wire [31:0] mem_la_wdata;
    wire [3:0]  mem_la_wstrb;

    // PCPI interface
    wire        pcpi_valid;
    wire [31:0] pcpi_insn;
    wire [31:0] pcpi_rs1;
    wire [31:0] pcpi_rs2;
    wire        pcpi_wr;
    wire [31:0] pcpi_rd;
    wire        pcpi_wait;
    wire        pcpi_ready;

    wire [31:0] irq = 32'h0000_0000;
    wire [31:0] eoi;
    wire        trace_valid;
    wire [35:0] trace_data;

    picorv32 #(
        .ENABLE_COUNTERS(0),
        .ENABLE_COUNTERS64(0),
        .ENABLE_REGS_16_31(1),
        .ENABLE_REGS_DUALPORT(1),
        .TWO_STAGE_SHIFT(1),
        .BARREL_SHIFTER(0),
        .TWO_CYCLE_COMPARE(0),
        .TWO_CYCLE_ALU(0),
        .COMPRESSED_ISA(0),
        .CATCH_MISALIGN(1),
        .CATCH_ILLINSN(1),
        .ENABLE_PCPI(1),
        .ENABLE_MUL(0),
        .ENABLE_FAST_MUL(0),
        .ENABLE_DIV(0),
        .ENABLE_IRQ(0),
        .ENABLE_IRQ_QREGS(0),
        .ENABLE_IRQ_TIMER(0),
        .ENABLE_TRACE(0),
        .REGS_INIT_ZERO(1),
        .PROGADDR_RESET(32'h0000_0000),
        .PROGADDR_IRQ(32'h0000_0010),
        .STACKADDR(32'h0001_0000)
    ) u_cpu (
        .clk(clk),
        .resetn(resetn),
        .trap(trap),

        .mem_valid(mem_valid),
        .mem_instr(mem_instr),
        .mem_ready(mem_ready),
        .mem_addr(mem_addr),
        .mem_wdata(mem_wdata),
        .mem_wstrb(mem_wstrb),
        .mem_rdata(mem_rdata),

        .mem_la_read(mem_la_read),
        .mem_la_write(mem_la_write),
        .mem_la_addr(mem_la_addr),
        .mem_la_wdata(mem_la_wdata),
        .mem_la_wstrb(mem_la_wstrb),

        .pcpi_valid(pcpi_valid),
        .pcpi_insn(pcpi_insn),
        .pcpi_rs1(pcpi_rs1),
        .pcpi_rs2(pcpi_rs2),
        .pcpi_wr(pcpi_wr),
        .pcpi_rd(pcpi_rd),
        .pcpi_wait(pcpi_wait),
        .pcpi_ready(pcpi_ready),

        .irq(irq),
        .eoi(eoi),

        .trace_valid(trace_valid),
        .trace_data(trace_data)
    );

    sha256_pcpi sha_pcpi (
        .clk(clk),
        .resetn(resetn),
        .pcpi_valid(pcpi_valid),
        .pcpi_insn(pcpi_insn),
        .pcpi_rs1(pcpi_rs1),
        .pcpi_rs2(pcpi_rs2),
        .pcpi_wait(pcpi_wait),
        .pcpi_ready(pcpi_ready),
        .pcpi_wr(pcpi_wr),
        .pcpi_rd(pcpi_rd)
    );

    // 64 KiB RAM. Address bits [15:2] select the 32-bit word.
    reg [31:0] memory [0:MEM_WORDS-1];
    integer i;

    initial begin
        for (i = 0; i < MEM_WORDS; i = i + 1) begin
            memory[i] = 32'h0000_0000;
        end
        $readmemh(MEM_INIT_FILE, memory);
        #1;
        $display("MEM=%08x",memory[0]);
        $display("MEM=%08x",memory[1]);
    end

    reg [63:0] cycle_count;

    always @(posedge clk) begin
        if (!resetn) begin
            cycle_count  <= 64'd0;
            mem_ready    <= 1'b0;
            mem_rdata    <= 32'h0000_0000;
            uart_valid   <= 1'b0;
            uart_data    <= 8'h00;
            finish_valid <= 1'b0;
            finish_code  <= 32'h0000_0000;
        end else begin
            cycle_count  <= cycle_count + 64'd1;
            mem_ready    <= 1'b0;
            uart_valid   <= 1'b0;
            finish_valid <= 1'b0;

            if (mem_valid && !mem_ready) begin
                mem_ready <= 1'b1;
                mem_rdata <= 32'h0000_0000;

                // Internal RAM region
                if (mem_addr[31:16] == 16'h0000) begin
                    mem_rdata <= memory[mem_addr[15:2]];

                    if (mem_wstrb[0]) memory[mem_addr[15:2]][ 7: 0] <= mem_wdata[ 7: 0];
                    if (mem_wstrb[1]) memory[mem_addr[15:2]][15: 8] <= mem_wdata[15: 8];
                    if (mem_wstrb[2]) memory[mem_addr[15:2]][23:16] <= mem_wdata[23:16];
                    if (mem_wstrb[3]) memory[mem_addr[15:2]][31:24] <= mem_wdata[31:24];
                end

                // UART/debug output
                else if (mem_addr == 32'h1000_0000) begin
                    if (|mem_wstrb) begin
                        uart_valid <= 1'b1;
                        uart_data  <= mem_wdata[7:0];
                    end
                end

                // Finish/pass/fail register
                else if (mem_addr == 32'h1000_0004) begin
                    if (|mem_wstrb) begin
                        finish_valid <= 1'b1;
                        finish_code  <= mem_wdata;
                    end
                end

                // Cycle counter, low word
                else if (mem_addr == 32'h2000_0000) begin
                    mem_rdata <= cycle_count[31:0];
                end

                // Cycle counter, high word
                else if (mem_addr == 32'h2000_0004) begin
                    mem_rdata <= cycle_count[63:32];
                end
            end
        end
    end

endmodule

