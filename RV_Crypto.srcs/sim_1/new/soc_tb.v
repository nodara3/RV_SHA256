`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/19/2026 08:27:17 PM
// Design Name: 
// Module Name: soc_tb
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
module soc_tb;

    reg clk = 0;
    reg resetn = 0;

    wire trap;
    wire uart_valid;
    wire [7:0] uart_data;
    wire finish_valid;
    wire [31:0] finish_code;

    always #5 clk = ~clk;

    soc_top dut (
        .clk(clk),
        .resetn(resetn),
        .trap(trap),
        .uart_valid(uart_valid),
        .uart_data(uart_data),
        .finish_valid(finish_valid),
        .finish_code(finish_code)
    );

    initial begin
        resetn = 0;
        repeat (20) @(posedge clk);
        resetn = 1;
    end

    always @(posedge clk) begin
        if (uart_valid) begin
            $write("%c", uart_data);
        end

        if (finish_valid) begin
            if (finish_code == 32'h5555_aaaa) begin
                $display("\n[TB] PASS");
            end else begin
                $display("\n[TB] FAIL code=%08x", finish_code);
            end
            $finish;
        end

        if (trap) begin
            $display("\n[TB] CPU trap");
            $finish;
        end
    end

    initial begin
        repeat (200000) @(posedge clk);
        $display("\n[TB] TIMEOUT");
        $finish;
    end

endmodule