#ifndef PLATFORM_H
#define PLATFORM_H

#include <stdint.h>

#define UART_ADDR      0x10000000u
#define FINISH_ADDR    0x10000004u
#define CYCLE_ADDR     0x20000000u

#define FINISH_PASS    0x5555aaaau
#define FINISH_FAIL    0xdead0001u

static inline void mmio_write32(uint32_t addr, uint32_t value)
{
    *(volatile uint32_t *)addr = value;
}

static inline uint32_t mmio_read32(uint32_t addr)
{
    return *(volatile uint32_t *)addr;
}

static inline void debug_putchar(char c)
{
    mmio_write32(UART_ADDR, (uint32_t)c);
}

static inline void debug_print(const char *s)
{
    while (*s) {
        debug_putchar(*s++);
    }
}

static inline uint32_t read_cycle_counter(void)
{
    return mmio_read32(CYCLE_ADDR);
}

static inline void finish_success(void)
{
    mmio_write32(FINISH_ADDR, FINISH_PASS);
}

static inline void finish_fail(uint32_t code)
{
    mmio_write32(FINISH_ADDR, code);
}

#endif