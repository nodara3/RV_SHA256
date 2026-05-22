#!/usr/bin/env python3

import sys

if len(sys.argv) != 4:
    print("usage: makehex.py input.bin output.hex num_words")
    sys.exit(1)

input_file = sys.argv[1]
output_file = sys.argv[2]
num_words = int(sys.argv[3])

with open(input_file, "rb") as f:
    data = f.read()

with open(output_file, "w") as f:
    for i in range(num_words):
        b0 = data[4*i + 0] if 4*i + 0 < len(data) else 0
        b1 = data[4*i + 1] if 4*i + 1 < len(data) else 0
        b2 = data[4*i + 2] if 4*i + 2 < len(data) else 0
        b3 = data[4*i + 3] if 4*i + 3 < len(data) else 0

        word = b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
        f.write(f"{word:08x}\n")