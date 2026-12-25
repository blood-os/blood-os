.text

.global k_serial_init
.type k_serial_init, @function
k_serial_init:
    mov $0x3f8, %dx
    mov $0x3e, %al
    out %al, %dx
    ret
.size k_serial_init, .-k_serial_init

.global k_serial_write_byte
.type k_serial_write_byte, @function
k_serial_write_byte:
    mov $0x3f8, %dx
    mov %dil, %al
    out %al, %dx
    ret
.size k_serial_write_byte, .-k_serial_write_byte

.global k_serial_write_ptr
.type k_serial_write_ptr, @function
k_serial_write_ptr:
    push %rbx
    push %r12
    push %r13
    push %r14
    mov %rcx, %r12
    mov %rsi, %rbx
    xor %r13, %r13
.Lserial_ptr_loop:
    cmp %r12, %r13
    jae .Lserial_ptr_done
    mov (%rbx,%r13,1), %r14b
    mov %r14b, %al
    mov $0x3f8, %dx
    out %al, %dx
    inc %r13
    jmp .Lserial_ptr_loop
.Lserial_ptr_done:
    mov %r12, %rax
    pop %r14
    pop %r13
    pop %r12
    pop %rbx
    ret
.size k_serial_write_ptr, .-k_serial_write_ptr

.global k_serial_write
.type k_serial_write, @function
k_serial_write:
    jmp k_serial_write_ptr
.size k_serial_write, .-k_serial_write

.global k_halt
.type k_halt, @function
k_halt:
    cli
.Lhalt_loop:
    hlt
    jmp .Lhalt_loop
.size k_halt, .-k_halt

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
    add $1048576, %r11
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
    add $1048576, %r11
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
    jmp k_serial_write_ptr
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
    jmp k_halt
.size _exit, .-_exit

.global _longjmp
.type _longjmp, @function
_longjmp:
    mov $1, %edi
    jmp k_halt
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
    .skip 1048576
heap_used:
    .quad 0

.section .note.GNU-stack,"",@progbits
