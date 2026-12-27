.text

/* Linux x86-64 syscall ABI: number in rax, arguments in rdi, rsi, rdx, r10, r8, r9. */
.global user_write
.type user_write, @function
user_write:
    mov $1, %rax
    syscall
    ret
.size user_write, .-user_write

.global user_fork
.type user_fork, @function
user_fork:
    mov $57, %rax
    syscall
    ret
.size user_fork, .-user_fork

.global user_execve
.type user_execve, @function
user_execve:
    /* Blood slices are pointer/length pairs, while execve needs NUL-terminated strings. */
    mov %rsi, %r8
    mov %rcx, %r9
    cmp $4095, %r8
    ja .Luser_execve_big
    cmp $255, %r9
    ja .Luser_execve_big
    sub $16384, %rsp
    lea 64(%rsp), %r10
    lea 8192(%rsp), %r11
    mov %r11, (%rsp)
    movq $0, 8(%rsp)
    xor %ecx, %ecx
.Luser_execve_path:
    cmp %r8, %rcx
    jae .Luser_execve_path_done
    mov (%rdi,%rcx,1), %al
    mov %al, (%r10,%rcx,1)
    inc %rcx
    jmp .Luser_execve_path
.Luser_execve_path_done:
    movb $0, (%r10,%r8,1)
    mov %rdx, %rsi
    xor %ecx, %ecx
.Luser_execve_arg:
    cmp %r9, %rcx
    jae .Luser_execve_arg_done
    mov (%rsi,%rcx,1), %al
    mov %al, (%r11,%rcx,1)
    inc %rcx
    jmp .Luser_execve_arg
.Luser_execve_arg_done:
    movb $0, (%r11,%r9,1)
    mov %r10, %rdi
    mov %rsp, %rsi
    xor %edx, %edx
    mov $59, %rax
    syscall
    add $16384, %rsp
    ret
.Luser_execve_big:
    mov $-7, %rax
    ret
.size user_execve, .-user_execve

.global user_exit
.type user_exit, @function
user_exit:
    mov $60, %rax
    syscall
.Luser_exit_loop:
    hlt
    jmp .Luser_exit_loop
.size user_exit, .-user_exit

/* Interim freestanding runtime shims for the hosted Blood runtime. */
.global malloc
.type malloc, @function
malloc:
    mov %rdi, %rdx
    lea heap_used(%rip), %r8
    mov (%r8), %rcx
    add $15, %rcx
    and $-16, %rcx
    mov %rcx, %r9
    add %rdx, %rcx
    lea heap(%rip), %r10
    mov %r10, %r11
    add $65536, %r11
    cmp %r11, %rcx
    ja .Lmalloc_fail
    mov %rcx, (%r8)
    lea (%r10,%r9), %rax
    ret
.Lmalloc_fail:
    xor %eax, %eax
    ret
.size malloc, .-malloc

.global posix_memalign
.type posix_memalign, @function
posix_memalign:
    test %rsi, %rsi
    jz .Lpa_fail
    mov %rdx, %r11
    lea heap_used(%rip), %r8
    mov (%r8), %rcx
    mov %rsi, %r9
    dec %r9
    add %r9, %rcx
    not %r9
    and %r9, %rcx
    mov %rcx, %r9
    add %r11, %rcx
    lea heap(%rip), %r10
    mov %r10, %r11
    add $65536, %r11
    cmp %r11, %rcx
    ja .Lpa_fail
    mov %rcx, (%r8)
    lea (%r10,%r9), %rax
    mov %rax, (%rdi)
    xor %eax, %eax
    ret
.Lpa_fail:
    mov $12, %eax
    ret
.size posix_memalign, .-posix_memalign

.global free
.type free, @function
free:
    ret
.size free, .-free

.global strlen
.type strlen, @function
strlen:
    xor %eax, %eax
.Lstrlen_loop:
    cmpb $0, (%rdi,%rax,1)
    je .Lstrlen_done
    inc %rax
    jmp .Lstrlen_loop
.Lstrlen_done:
    ret
.size strlen, .-strlen

.global memcpy
.type memcpy, @function
memcpy:
    mov %rdi, %rax
    xor %ecx, %ecx
.Lmemcpy_loop:
    cmp %rdx, %rcx
    jae .Lmemcpy_done
    mov (%rsi,%rcx,1), %r8b
    mov %r8b, (%rax,%rcx,1)
    inc %rcx
    jmp .Lmemcpy_loop
.Lmemcpy_done:
    ret
.size memcpy, .-memcpy

.global memset
.type memset, @function
memset:
    mov %rdi, %rax
    xor %ecx, %ecx
.Lmemset_loop:
    cmp %rdx, %rcx
    jae .Lmemset_done
    mov %sil, (%rax,%rcx,1)
    inc %rcx
    jmp .Lmemset_loop
.Lmemset_done:
    ret
.size memset, .-memset

.global write
.type write, @function
write:
    jmp user_write
.size write, .-write

.global printf
.type printf, @function
printf:
    xor %eax, %eax
    ret
.size printf, .-printf

.global dprintf
.type dprintf, @function
dprintf:
    xor %eax, %eax
    ret
.size dprintf, .-dprintf

.global fflush
.type fflush, @function
fflush:
    xor %eax, %eax
    ret
.size fflush, .-fflush

.global putchar
.type putchar, @function
putchar:
    xor %eax, %eax
    ret
.size putchar, .-putchar

.global _exit
.type _exit, @function
_exit:
    jmp user_exit
.size _exit, .-_exit

.global _longjmp
.type _longjmp, @function
_longjmp:
    mov $1, %edi
    jmp user_exit
.size _longjmp, .-_longjmp

.global _setjmp
.type _setjmp, @function
_setjmp:
    xor %eax, %eax
    ret
.size _setjmp, .-_setjmp

.global pthread_key_create
.type pthread_key_create, @function
pthread_key_create:
    xor %eax, %eax
    ret
.size pthread_key_create, .-pthread_key_create

.global pthread_setspecific
.type pthread_setspecific, @function
pthread_setspecific:
    xor %eax, %eax
    ret
.size pthread_setspecific, .-pthread_setspecific

.global __tls_get_addr
.type __tls_get_addr, @function
__tls_get_addr:
    xor %eax, %eax
    ret
.size __tls_get_addr, .-__tls_get_addr

.bss
.align 16
heap:
    .skip 65536
heap_used:
    .quad 0

.section .note.GNU-stack,"",@progbits
