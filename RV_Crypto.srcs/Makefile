CROSS ?= riscv64-unknown-elf
CC = $(CROSS)-gcc
OBJCOPY = $(CROSS)-objcopy
OBJDUMP = $(CROSS)-objdump

BUILD_DIR = build
FW_DIR = fw

MARCH = rv32i
MABI = ilp32

CFLAGS = -march=$(MARCH) -mabi=$(MABI) -Os -ffreestanding -nostdlib -nostartfiles
CFLAGS += -Wall -Wextra -I$(FW_DIR)

LDFLAGS = -T $(FW_DIR)/linker.ld -nostdlib -nostartfiles

OBJS = \
	$(BUILD_DIR)/start.o \
	$(BUILD_DIR)/main.o \
	$(BUILD_DIR)/custom_instr_fixed.o

MEM_WORDS = 16384

all: fw

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(BUILD_DIR)/start.o: $(FW_DIR)/start.S | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/main.o: $(FW_DIR)/main.c $(FW_DIR)/platform.h | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/custom_instr_fixed.o: $(FW_DIR)/custom_instr_fixed.S | $(BUILD_DIR)
	$(CC) $(CFLAGS) -c $< -o $@

$(BUILD_DIR)/firmware.elf: $(OBJS) $(FW_DIR)/linker.ld
	$(CC) $(CFLAGS) $(OBJS) $(LDFLAGS) -o $@

$(BUILD_DIR)/firmware.bin: $(BUILD_DIR)/firmware.elf
	$(OBJCOPY) -O binary $< $@

$(BUILD_DIR)/firmware.hex: $(BUILD_DIR)/firmware.bin tools/makehex.py
	python3 tools/makehex.py $< $@ $(MEM_WORDS)

fw: $(BUILD_DIR)/firmware.hex
	$(OBJDUMP) -d $(BUILD_DIR)/firmware.elf > $(BUILD_DIR)/firmware.dump
	@echo "Built $(BUILD_DIR)/firmware.hex"

clean:
	rm -rf $(BUILD_DIR)

.PHONY: all fw clean
