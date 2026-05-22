#include <stdint.h>
#include "platform.h"

int main(void)
{
    debug_print("Hello from PicoRV32\n");
    debug_print("Firmware is running\n");

    finish_success();

    while (1) {
    }

    return 0;
}

