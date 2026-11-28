`timescale 1ns/1ps

// SoC integration testbench.
// Prints accepted UART MMIO bytes for quick debugging, then waits until
// the real UART transmitter has drained the FIFO before ending simulation.
module soc_tb;

    localparam integer CLK_FREQ_HZ = 100_000_000; // 10 ns clock period
    localparam integer TB_UART_BAUD = 1_000_000;   // Faster than board setting to speed up simulation
    localparam integer MAX_CYCLES   = 5_000_000;

    reg clk    = 1'b0;
    reg resetn = 1'b0;

    wire        trap;
    wire        uart_tx_o;
    wire        uart_idle_o;
    wire        uart_valid;
    wire [7:0]  uart_data;
    wire        finish_valid;
    wire [31:0] finish_code;
    wire        done_o;
    wire        pass_o;

    reg finished = 1'b0;

    always #5 clk = ~clk;

    soc_top #(
        .CLK_FREQ_HZ(CLK_FREQ_HZ),
        .MEM_INIT_FILE ( "firmware.hex"),
        .UART_BAUD(TB_UART_BAUD)
    ) dut (
        .clk(clk),
        .resetn(resetn),
        .trap(trap),
        .uart_tx_o(uart_tx_o),
        .uart_idle_o(uart_idle_o),
        .uart_valid(uart_valid),
        .uart_data(uart_data),
        .finish_valid(finish_valid),
        .finish_code(finish_code),
        .done_o(done_o),
        .pass_o(pass_o)
    );

    initial begin
     #2
     $display("[TB] RAM[0] = %08h", dut.u_ram.memory[0]);
     $display("[TB] RAM[1] = %08h", dut.u_ram.memory[1]);
     $display("[TB] RAM[2] = %08h", dut.u_ram.memory[2]);
     $display("[TB] RAM[3] = %08h", dut.u_ram.memory[3]);
    end 

    initial begin
        resetn = 1'b0;
        repeat (20) @(posedge clk);
        @(negedge clk); // avoid changing reset on the same edge as the DUT
        resetn = 1'b1;
    end

    always @(posedge clk) begin
        if (resetn) begin
            // This is an immediate debug mirror of bytes accepted by the FIFO.
            // It is NOT a decoder of the physical UART TX pin.
            if (uart_valid)
                $write("%c", uart_data);

            if (trap)
                $fatal(1, "\n[TB] FAIL: CPU trap");

            if (finish_valid && !finished) begin
                if (finish_code !== 32'h5555_AAAA)
                    $fatal(1, "\n[TB] FAIL: finish_code=%08x", finish_code);
                finished <= 1'b1;
            end

            // Firmware completion and physical UART completion are different.
            // Wait for FIFO empty AND UART TX idle so trailing text is sent.
            if (finished && uart_idle_o) begin
                $display("\n[TB] PASS: firmware completed and UART drained");
                $finish;
            end
        end
    end

    initial begin
        repeat (MAX_CYCLES) @(posedge clk);
        $fatal(1, "\n[TB] TIMEOUT: firmware did not finish or UART did not drain");
    end

endmodule
