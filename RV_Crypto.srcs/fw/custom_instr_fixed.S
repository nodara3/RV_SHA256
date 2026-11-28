.section .text
.align 2

.global xsha256sum0
xsha256sum0:
    .word 0x0005050b
    ret

.global xsha256sum1
xsha256sum1:
    .word 0x0205050b
    ret

.global xsha256sig0
xsha256sig0:
    .word 0x0405050b
    ret

.global xsha256sig1
xsha256sig1:
    .word 0x0605050b
    ret