// #include <stdint.h>
// #include "platform.h"

// int main(void)
// {
//     // debug_print("Hello from PicoRV32\n");
//     // debug_print("Firmware is running\n");

//     // finish_success();

//     // while (1) {
//     // }

//     // return 0;

    
// }

#include <stdint.h>
#include "platform.h"
#include "custom_instr.h"

static uint32_t rotr32(uint32_t x, unsigned n)
{
    return (x >> n) | (x << (32u - n));
}

static uint32_t sw_sum0(uint32_t x)
{
    return rotr32(x, 2) ^ rotr32(x, 13) ^ rotr32(x, 22);
}

static uint32_t sw_sum1(uint32_t x)
{
    return rotr32(x, 6) ^ rotr32(x, 11) ^ rotr32(x, 25);
}

static uint32_t sw_sig0(uint32_t x)
{
    return rotr32(x, 7) ^ rotr32(x, 18) ^ (x >> 3);
}

static uint32_t sw_sig1(uint32_t x)
{
    return rotr32(x, 17) ^ rotr32(x, 19) ^ (x >> 10);
}

static void print_hex_digit(uint32_t v)
{
    v &= 0xfu;
    if (v < 10) {
        debug_putchar((char)('0' + v));
    } else {
        debug_putchar((char)('a' + (v - 10)));
    }
}

static void print_hex32(uint32_t v)
{
    int i;
    for (i = 7; i >= 0; i--) {
        print_hex_digit(v >> ((unsigned)i * 4u));
    }
}

static int test_one(const char *name, uint32_t input, uint32_t expected, uint32_t actual)
{
    debug_print(name);
    debug_print("\n");

    debug_print("  input    = 0x");
    print_hex32(input);
    debug_putchar('\n');

    debug_print("  expected = 0x");
    print_hex32(expected);
    debug_putchar('\n');

    debug_print("  actual   = 0x");
    print_hex32(actual);
    debug_putchar('\n');

    if (expected != actual) {
        debug_print("  FAIL\n");
        return 0;
    }

    debug_print("  PASS\n");
    return 1;
}

static int test_all_for_input(uint32_t x)
{
    if (!test_one("xsha256sum0", x, sw_sum0(x), xsha256sum0(x))) {
        finish_fail(0xdead0001u);
        return 0;
    }

    if (!test_one("xsha256sum1", x, sw_sum1(x), xsha256sum1(x))) {
        finish_fail(0xdead0002u);
        return 0;
    }

    if (!test_one("xsha256sig0", x, sw_sig0(x), xsha256sig0(x))) {
        finish_fail(0xdead0003u);
        return 0;
    }

    if (!test_one("xsha256sig1", x, sw_sig1(x), xsha256sig1(x))) {
        finish_fail(0xdead0004u);
        return 0;
    }

    return 1;
}

int main(void)
{
    debug_print("PicoRV32 PCPI SHA-256 instruction test\n");

    if (!test_all_for_input(0x00000000u)) return 0;
    if (!test_all_for_input(0xffffffffu)) return 0;
    if (!test_all_for_input(0x12345678u)) return 0;
    if (!test_all_for_input(0xdeadbeefu)) return 0;
    if (!test_all_for_input(0x80000000u)) return 0;
    if (!test_all_for_input(0x00000001u)) return 0;

    debug_print("All four custom SHA-256 helper instructions PASS\n");

    finish_success();

    while (1) {
    }

    return 0;
}