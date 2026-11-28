`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/28/2026 02:44:06 PM
// Design Name: 
// Module Name: sha256_hw_mmio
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

// SHA-256 compression-only engine with PicoRV32-compatible, synchronous MMIO.
// This peripheral processes ONE 512-bit, ALREADY PADDED message block per START.
// Firmware handles SHA-256 padding, length encoding, and multi-block iteration.
//
// Address map (BASE = 32'h3000_0000):
//   +0x00 .. +0x3c : 16 x 32-bit block words W[0..15], big-endian word values
//   +0x40 .. +0x5c :  8 x 32-bit chaining-state words H[0..7]
//   +0x60          : CONTROL write 1 to START (accepted only when not BUSY)
//   +0x64          : STATUS bit0 BUSY, bit1 DONE (DONE sticky until next START)
//   +0x68          : last job's core processing cycles (64 on completion)
//
// Protocol: valid remains asserted until ready; each transaction acknowledged
// exactly once. Input block and state must be fully written while idle. Block
// words are OVERWRITTEN by the expanding message schedule during processing.
// State registers hold H[i]+final_work[i] when DONE=1. They may be read back
// and reused as the initial state for the next padded 512-bit block.
//
// One compression round per clock, 64 rounds after START is accepted.
// No buffering of bus writes during BUSY: writes to block/state are ignored.
// Timing closure at the target FPGA clock must be checked after implementation.
module sha256_hw_mmio (
    input  wire        clk,
    input  wire        resetn,
    input  wire        valid,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    output reg         ready,
    output reg  [31:0] rdata
);
    reg [31:0] words [0:15]; // 16-word circular message schedule
    reg [31:0] hash  [0:7];  // chaining state, readable/writable by firmware

    reg [31:0] a, b, c, d, e, f, g, h;
    reg [5:0]  round;
    reg        busy;
    reg        done;
    reg [31:0] core_cycles;

    wire [5:0] sel = addr[7:2];

    function [31:0] merge_bytes;
        input [31:0] previous;
        input [31:0] incoming;
        input [3:0]  byte_en;
        begin
            merge_bytes = previous;
            if (byte_en[0]) merge_bytes[ 7: 0] = incoming[ 7: 0];
            if (byte_en[1]) merge_bytes[15: 8] = incoming[15: 8];
            if (byte_en[2]) merge_bytes[23:16] = incoming[23:16];
            if (byte_en[3]) merge_bytes[31:24] = incoming[31:24];
        end
    endfunction

    function [31:0] rotr;
        input [31:0] x;
        input integer n;
        begin
            rotr = (x >> n) | (x << (32 - n));
        end
    endfunction

    function [31:0] big_s0;
        input [31:0] x;
        begin
            big_s0 = rotr(x, 2) ^ rotr(x, 13) ^ rotr(x, 22);
        end
    endfunction
    function [31:0] big_s1;
        input [31:0] x;
        begin
            big_s1 = rotr(x, 6) ^ rotr(x, 11) ^ rotr(x, 25);
        end
    endfunction
    function [31:0] small_s0;
        input [31:0] x;
        begin
            small_s0 = rotr(x, 7) ^ rotr(x, 18) ^ (x >> 3);
        end
    endfunction
    function [31:0] small_s1;
        input [31:0] x;
        begin
            small_s1 = rotr(x, 17) ^ rotr(x, 19) ^ (x >> 10);
        end
    endfunction

    function [31:0] round_constant;
        input [5:0] index;
        begin
            case (index)
                6'd 0: round_constant = 32'h428a2f98;
                6'd 1: round_constant = 32'h71374491;
                6'd 2: round_constant = 32'hb5c0fbcf;
                6'd 3: round_constant = 32'he9b5dba5;
                6'd 4: round_constant = 32'h3956c25b;
                6'd 5: round_constant = 32'h59f111f1;
                6'd 6: round_constant = 32'h923f82a4;
                6'd 7: round_constant = 32'hab1c5ed5;
                6'd 8: round_constant = 32'hd807aa98;
                6'd 9: round_constant = 32'h12835b01;
                6'd10: round_constant = 32'h243185be;
                6'd11: round_constant = 32'h550c7dc3;
                6'd12: round_constant = 32'h72be5d74;
                6'd13: round_constant = 32'h80deb1fe;
                6'd14: round_constant = 32'h9bdc06a7;
                6'd15: round_constant = 32'hc19bf174;
                6'd16: round_constant = 32'he49b69c1;
                6'd17: round_constant = 32'hefbe4786;
                6'd18: round_constant = 32'h0fc19dc6;
                6'd19: round_constant = 32'h240ca1cc;
                6'd20: round_constant = 32'h2de92c6f;
                6'd21: round_constant = 32'h4a7484aa;
                6'd22: round_constant = 32'h5cb0a9dc;
                6'd23: round_constant = 32'h76f988da;
                6'd24: round_constant = 32'h983e5152;
                6'd25: round_constant = 32'ha831c66d;
                6'd26: round_constant = 32'hb00327c8;
                6'd27: round_constant = 32'hbf597fc7;
                6'd28: round_constant = 32'hc6e00bf3;
                6'd29: round_constant = 32'hd5a79147;
                6'd30: round_constant = 32'h06ca6351;
                6'd31: round_constant = 32'h14292967;
                6'd32: round_constant = 32'h27b70a85;
                6'd33: round_constant = 32'h2e1b2138;
                6'd34: round_constant = 32'h4d2c6dfc;
                6'd35: round_constant = 32'h53380d13;
                6'd36: round_constant = 32'h650a7354;
                6'd37: round_constant = 32'h766a0abb;
                6'd38: round_constant = 32'h81c2c92e;
                6'd39: round_constant = 32'h92722c85;
                6'd40: round_constant = 32'ha2bfe8a1;
                6'd41: round_constant = 32'ha81a664b;
                6'd42: round_constant = 32'hc24b8b70;
                6'd43: round_constant = 32'hc76c51a3;
                6'd44: round_constant = 32'hd192e819;
                6'd45: round_constant = 32'hd6990624;
                6'd46: round_constant = 32'hf40e3585;
                6'd47: round_constant = 32'h106aa070;
                6'd48: round_constant = 32'h19a4c116;
                6'd49: round_constant = 32'h1e376c08;
                6'd50: round_constant = 32'h2748774c;
                6'd51: round_constant = 32'h34b0bcb5;
                6'd52: round_constant = 32'h391c0cb3;
                6'd53: round_constant = 32'h4ed8aa4a;
                6'd54: round_constant = 32'h5b9cca4f;
                6'd55: round_constant = 32'h682e6ff3;
                6'd56: round_constant = 32'h748f82ee;
                6'd57: round_constant = 32'h78a5636f;
                6'd58: round_constant = 32'h84c87814;
                6'd59: round_constant = 32'h8cc70208;
                6'd60: round_constant = 32'h90befffa;
                6'd61: round_constant = 32'ha4506ceb;
                6'd62: round_constant = 32'hbef9a3f7;
                6'd63: round_constant = 32'hc67178f2;
                default: round_constant = 32'h0000_0000;
            endcase
        end
    endfunction

    // For t >= 16: W[t] = s1(W[t-2]) + W[t-7] + s0(W[t-15]) + W[t-16].
    // All indexed relative to the 16-word circular schedule.
    wire [3:0] idx  = round[3:0];
    wire [3:0] idx1 = idx + 4'd1;  // (t-15) mod 16
    wire [3:0] idx9 = idx + 4'd9;  // (t-7)  mod 16
    wire [3:0] idx14= idx + 4'd14; // (t-2)  mod 16

    wire [31:0] w_generated = small_s1(words[idx14]) + words[idx9]
                            + small_s0(words[idx1]) + words[idx];
    wire [31:0] w_current = (round < 6'd16) ? words[idx] : w_generated;

    wire [31:0] choose = (e & f) ^ (~e & g);
    wire [31:0] majority = (a & b) ^ (a & c) ^ (b & c);
    wire [31:0] t1 = h + big_s1(e) + choose + round_constant(round) + w_current;
    wire [31:0] t2 = big_s0(a) + majority;

    wire [31:0] next_a = t1 + t2;
    wire [31:0] next_b = a;
    wire [31:0] next_c = b;
    wire [31:0] next_d = c;
    wire [31:0] next_e = d + t1;
    wire [31:0] next_f = e;
    wire [31:0] next_g = f;
    wire [31:0] next_h = g;

    integer j;
    always @(posedge clk) begin
        if (!resetn) begin
            ready <= 1'b0;
            rdata <= 32'd0;
            round <= 6'd0;
            busy <= 1'b0;
            done <= 1'b0;
            core_cycles <= 32'd0;
            a <= 0; b <= 0; c <= 0; d <= 0;
            e <= 0; f <= 0; g <= 0; h <= 0;
            for (j = 0; j < 8; j = j+1)
                hash[j] <= 32'd0;
            // words[] intentionally not reset; firmware fills all 16 words.
        end else begin
            ready <= 1'b0;

            // Compression execution is independent of CPU bus transactions.
            if (busy) begin
                if (round >= 6'd16)
                    words[idx] <= w_current;
                a <= next_a;
                b <= next_b;
                c <= next_c;
                d <= next_d;
                e <= next_e;
                f <= next_f;
                g <= next_g;
                h <= next_h;
                core_cycles <= core_cycles + 32'd1;
                if (round == 6'd63) begin
                    hash[0] <= hash[0] + next_a;
                    hash[1] <= hash[1] + next_b;
                    hash[2] <= hash[2] + next_c;
                    hash[3] <= hash[3] + next_d;
                    hash[4] <= hash[4] + next_e;
                    hash[5] <= hash[5] + next_f;
                    hash[6] <= hash[6] + next_g;
                    hash[7] <= hash[7] + next_h;
                    busy <= 1'b0;
                    done <= 1'b1;
                end else begin
                    round <= round + 6'd1;
                end
            end

            // Same one-cycle delayed ready convention as existing SoC devices.
            if (valid && !ready) begin
                ready <= 1'b1;
                rdata <= 32'd0;

                if (|wstrb) begin
                    if (sel < 6'd16) begin
                        if (!busy)
                            words[sel[3:0]] <= merge_bytes(words[sel[3:0]], wdata, wstrb);
                    end else if (sel < 6'd24) begin
                        if (!busy)
                            hash[sel[2:0]] <= merge_bytes(hash[sel[2:0]], wdata, wstrb);
                    end else if (sel == 6'd24) begin // CTRL @ 0x60
                        if (!busy && wstrb[0] && wdata[0]) begin
                            a <= hash[0]; b <= hash[1]; c <= hash[2]; d <= hash[3];
                            e <= hash[4]; f <= hash[5]; g <= hash[6]; h <= hash[7];
                            round <= 6'd0;
                            core_cycles <= 32'd0;
                            busy <= 1'b1;
                            done <= 1'b0;
                        end
                    end
                end else begin
                    if (sel < 6'd16)
                        rdata <= words[sel[3:0]];
                    else if (sel < 6'd24)
                        rdata <= hash[sel[2:0]];
                    else if (sel == 6'd25)
                        rdata <= {30'd0, done, busy};
                    else if (sel == 6'd26)
                        rdata <= core_cycles;
                end
            end
        end
    end
endmodule

