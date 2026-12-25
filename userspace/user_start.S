.section .text
.global _start
_start:
    and $-16, %rsp
    call user_main
    mov %rax, %rdi
    mov $60, %rax
    syscall
1:  hlt
    jmp 1b
