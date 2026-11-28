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
    parameter integer MEM_WORDS       = 16384,             // 64 KiB
    parameter         MEM_INIT_FILE   = "firmware.hex",
    parameter integer CLK_FREQ_HZ     = 100_000_000,
    parameter integer UART_BAUD       = 115200,
    parameter integer UART_FIFO_DEPTH = 64
) (
    input  wire        clk,
    input  wire        resetn,

    output wire        trap,
    output wire        uart_tx_o,        // Physical UART TX pin
    output wire        uart_idle_o,      // FIFO empty AND TX not busy

    // Preserve old debug/testbench interface.
    output wire        uart_valid,       // One-cycle pulse on accepted MMIO TX write
    output wire [7:0]  uart_data,
    output wire        finish_valid,     // One-cycle pulse on accepted finish write
    output wire [31:0] finish_code,
    output wire        done_o,           // Sticky completion status
    output wire        pass_o            // Sticky pass status (when done_o=1)
);
    // PicoRV32 native memory interface
    wire        mem_valid;
    wire        mem_instr;
    wire        mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    wire [31:0] mem_rdata;

    // Unused memory look-ahead signals
    wire        mem_la_read, mem_la_write;
    wire [31:0] mem_la_addr, mem_la_wdata;
    wire [3:0]  mem_la_wstrb;

    // PCPI interface (same as previous design)
    wire        pcpi_valid, pcpi_wr, pcpi_wait, pcpi_ready;
    wire [31:0] pcpi_insn, pcpi_rs1, pcpi_rs2, pcpi_rd;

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
        .STACKADDR(MEM_WORDS * 4)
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

    // Custom SHA instruction path is completely independent of the memory bus.
    sha256_pcpi u_sha_pcpi (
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

    // Selected peripheral requests and corresponding responses
    wire        ram_valid, ram_ready;
    wire [31:0] ram_rdata;
    wire        uart_req_valid, uart_req_ready;
    wire [31:0] uart_req_rdata;
    wire        sys_valid, sys_ready;
    wire [31:0] sys_rdata;

    // The bus decodes addresses and selects exactly one slave.
    soc_bus #(.MEM_WORDS(MEM_WORDS)) u_bus (
        .cpu_valid(mem_valid),
        .cpu_addr(mem_addr),
        .cpu_ready(mem_ready),
        .cpu_rdata(mem_rdata),
        .ram_valid(ram_valid),
        .ram_ready(ram_ready),
        .ram_rdata(ram_rdata),
        .uart_valid(uart_req_valid),
        .uart_ready(uart_req_ready),
        .uart_rdata(uart_req_rdata),
        .sys_valid(sys_valid),
        .sys_ready(sys_ready),
        .sys_rdata(sys_rdata)
    );

    soc_ram #(
        .MEM_WORDS(MEM_WORDS),
        .MEM_INIT_FILE(MEM_INIT_FILE)
    ) u_ram (
        .clk(clk),
        .resetn(resetn),
        .valid(ram_valid),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        .ready(ram_ready),
        .rdata(ram_rdata)
    );

    uart_periph #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .BAUD_RATE(UART_BAUD),
        .FIFO_DEPTH(UART_FIFO_DEPTH)
    ) u_uart (
        .clk(clk),
        .resetn(resetn),
        .valid(uart_req_valid),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        .ready(uart_req_ready),
        .rdata(uart_req_rdata),
        .uart_tx_o(uart_tx_o),
        .uart_idle_o(uart_idle_o),
        .debug_valid(uart_valid),
        .debug_data(uart_data)
    );

    system_regs u_regs (
        .clk(clk),
        .resetn(resetn),
        
        .valid(sys_valid),
        .addr(mem_addr),
        .wdata(mem_wdata),
        .wstrb(mem_wstrb),
        
        .ready(sys_ready),
        .rdata(sys_rdata),
        
        .finish_valid(finish_valid),
        .finish_code(finish_code),
        
        .done_o(done_o),
        .pass_o(pass_o)
    );
endmodule

