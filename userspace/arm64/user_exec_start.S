.section .text
.global _start
.type _start, @function
_start:
    mov x0, sp
    and x0, x0, #-16
    mov sp, x0
    bl user_exec_main
    mov x8, #93
    svc #0
1:
    b 1b
.size _start, .-_start

.section .note.GNU-stack,"",@progbits
