`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/28/2026 02:45:28 PM
// Design Name: 
// Module Name: tb_sha256_hw_mmio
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

// Standalone SHA-256 compression-engine testbench.
// No PicoRV32, cross compiler, or firmware.hex needed.
// Checks published SHA-256 known-answer digests and a chained two-block case.
module tb_sha256_hw_mmio;
    reg clk = 1'b0;
    reg resetn = 1'b0;
    reg valid = 1'b0;
    reg [31:0] addr = 32'd0;
    reg [31:0] wdata = 32'd0;
    reg [3:0]  wstrb = 4'd0;
    wire ready;
    wire [31:0] rdata;

    localparam [31:0] BASE = 32'h3000_0000;
    integer i;
    integer polls;
    reg [31:0] response;

    always #5 clk = ~clk;

    sha256_hw_mmio dut (
        .clk(clk), .resetn(resetn), .valid(valid),
        .addr(addr), .wdata(wdata), .wstrb(wstrb),
        .ready(ready), .rdata(rdata)
    );

    function [31:0] initial_h;
        input integer n;
        begin
            case (n)
                0: initial_h = 32'h6a09e667;
                1: initial_h = 32'hbb67ae85;
                2: initial_h = 32'h3c6ef372;
                3: initial_h = 32'ha54ff53a;
                4: initial_h = 32'h510e527f;
                5: initial_h = 32'h9b05688c;
                6: initial_h = 32'h1f83d9ab;
                7: initial_h = 32'h5be0cd19;
                default: initial_h = 32'd0;
            endcase
        end
    endfunction

    function [31:0] expected_digest;
        input integer which; // 0=abc, 1=empty, 2=64 * 'a'
        input integer word_index;
        begin
            expected_digest = 0;
            case (which)
                0: case (word_index)
                    0: expected_digest = 32'hba7816bf;
                    1: expected_digest = 32'h8f01cfea;
                    2: expected_digest = 32'h414140de;
                    3: expected_digest = 32'h5dae2223;
                    4: expected_digest = 32'hb00361a3;
                    5: expected_digest = 32'h96177a9c;
                    6: expected_digest = 32'hb410ff61;
                    7: expected_digest = 32'hf20015ad;
                endcase
                1: case (word_index)
                    0: expected_digest = 32'he3b0c442;
                    1: expected_digest = 32'h98fc1c14;
                    2: expected_digest = 32'h9afbf4c8;
                    3: expected_digest = 32'h996fb924;
                    4: expected_digest = 32'h27ae41e4;
                    5: expected_digest = 32'h649b934c;
                    6: expected_digest = 32'ha495991b;
                    7: expected_digest = 32'h7852b855;
                endcase
                2: case (word_index)
                    0: expected_digest = 32'hffe054fe;
                    1: expected_digest = 32'h7ae0cb6d;
                    2: expected_digest = 32'hc65c3af9;
                    3: expected_digest = 32'hb61d5209;
                    4: expected_digest = 32'hf439851d;
                    5: expected_digest = 32'hb43d0ba5;
                    6: expected_digest = 32'h997337df;
                    7: expected_digest = 32'h154668eb;
                endcase
            endcase
        end
    endfunction

    task write32;
        input [31:0] offset;
        input [31:0] value;
        begin
            @(negedge clk);
            addr = BASE + offset;
            wdata = value;
            wstrb = 4'hf;
            valid = 1'b1;
            @(posedge clk); #1;
            if (ready !== 1'b1) $fatal(1,"Write was not acknowledged: offset=%08x",offset);
            @(negedge clk);
            valid = 1'b0;
            wstrb = 4'h0;
            @(posedge clk); #1; // allow ready to deassert before next request
        end
    endtask

    task read32;
        input [31:0] offset;
        output [31:0] value;
        begin
            @(negedge clk);
            addr = BASE + offset;
            wdata = 32'd0;
            wstrb = 4'h0;
            valid = 1'b1;
            @(posedge clk); #1;
            if (ready !== 1'b1) $fatal(1,"Read was not acknowledged: offset=%08x",offset);
            value = rdata;
            @(negedge clk);
            valid = 1'b0;
            @(posedge clk); #1;
        end
    endtask

    task initialize_state;
        integer j;
        begin
            for (j = 0; j < 8; j = j+1)
                write32(32'h40 + j*4, initial_h(j));
        end
    endtask

    task wait_for_done;
        reg [31:0] status;
        reg [31:0] cycles;
        begin
            status = 0;
            polls = 0;
            while ((status & 32'd2) == 0) begin
                read32(32'h64, status);
                polls = polls+1;
                if (polls > 100) $fatal(1, "SHA engine timeout, status=%08x", status);
            end
            if (status !== 32'd2) $fatal(1,"Bad final status=%08x",status);
            read32(32'h68, cycles);
            if (cycles !== 32'd64)
                $fatal(1, "Core cycles=%0d, expected 64", cycles);
        end
    endtask

    task verify_digest;
        input integer which;
        integer j;
        reg [31:0] got;
        begin
            for (j=0; j<8; j=j+1) begin
                read32(32'h40 + j*4, got);
                if (got !== expected_digest(which,j))
                    $fatal(1,"Digest mismatch: case=%0d word=%0d got=%08x expected=%08x",
                           which,j,got,expected_digest(which,j));
            end
        end
    endtask

    initial begin
        repeat (8) @(posedge clk);
        @(negedge clk); resetn = 1'b1;

        // SHA-256("abc"): exactly one padded 512-bit block.
        initialize_state();
        for (i=0;i<16;i=i+1) begin
            if (i==0) write32(i*4, 32'h61626380);
            else if (i==15) write32(i*4, 32'h00000018);
            else write32(i*4, 32'd0);
        end
        write32(32'h60,32'd1);
        wait_for_done();
        verify_digest(0);
        $display("[SHA HW] PASS abc");

        // SHA-256(""): single padded block, test back-to-back reinitialization.
        initialize_state();
        for (i=0;i<16;i=i+1) begin
            if (i==0) write32(i*4, 32'h80000000);
            else write32(i*4, 32'd0);
        end
        write32(32'h60,32'd1);
        wait_for_done();
        verify_digest(1);
        $display("[SHA HW] PASS empty message");

        // SHA-256(64 x 'a'): two compression blocks.
        // Intentionally keep chaining state from first block for the second.
        initialize_state();
        for (i=0;i<16;i=i+1)
            write32(i*4,32'h61616161);
        write32(32'h60,32'd1);
        wait_for_done();
        for (i=0;i<16;i=i+1) begin
            if (i==0) write32(i*4,32'h80000000);
            else if (i==15) write32(i*4,32'h00000200);
            else write32(i*4,32'd0);
        end
        write32(32'h60,32'd1);
        wait_for_done();
        verify_digest(2);
        $display("[SHA HW] PASS two-block chaining (64 a)");

        $display("[SHA HW] ALL TESTS PASSED");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1,"Global timeout");
    end
endmodule

