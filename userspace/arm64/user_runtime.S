.include "defs.S"

.text

/* Linux AArch64 syscall ABI: number in x8, arguments in x0..x5, return in x0. */
.global user_write
.type user_write, @function
user_write:
    mov x8, #64
    svc #0
    ret
.size user_write, .-user_write

.global user_fork
.type user_fork, @function
user_fork:
    mov x0, #17                   // SIGCHLD
    mov x1, #0
    mov x2, #0
    mov x3, #0
    mov x4, #0
    mov x8, #220                  // clone
    svc #0
    ret
.size user_fork, .-user_fork

.global user_execve
.type user_execve, @function
user_execve:
    /* Blood slices lower as pointer/length pairs: path=x0/x1, arg0=x2/x3. */
    sub sp, sp, #48
    stp x19, x20, [sp]
    stp x21, x22, [sp, #16]
    str x30, [sp, #32]
    mov x19, x0
    mov x20, x1
    mov x21, x2
    mov x22, x3
    cmp x20, #4095
    b.hi .Luser_execve_big
    cmp x22, #255
    b.hi .Luser_execve_big

    sub sp, sp, #4, lsl #12       // 16 KiB scratch
    add x10, sp, #64              // path
    add x11, sp, #8192            // argument string
    str x11, [sp]
    str xzr, [sp, #8]

    mov x12, #0
.Luser_execve_path:
    cmp x12, x20
    b.hs .Luser_execve_path_done
    ldrb w13, [x19, x12]
    strb w13, [x10, x12]
    add x12, x12, #1
    b .Luser_execve_path
.Luser_execve_path_done:
    strb wzr, [x10, x20]

    mov x12, #0
.Luser_execve_arg:
    cmp x12, x22
    b.hs .Luser_execve_arg_done
    ldrb w13, [x21, x12]
    strb w13, [x11, x12]
    add x12, x12, #1
    b .Luser_execve_arg
.Luser_execve_arg_done:
    strb wzr, [x11, x22]
    mov x0, x10
    mov x1, sp
    mov x2, #0
    mov x8, #221                  // execve
    svc #0
    add sp, sp, #4, lsl #12
    ldr x30, [sp, #32]
    ldp x21, x22, [sp, #16]
    ldp x19, x20, [sp]
    add sp, sp, #48
    ret
.Luser_execve_big:
    mov x0, #-7
    ldr x30, [sp, #32]
    ldp x21, x22, [sp, #16]
    ldp x19, x20, [sp]
    add sp, sp, #48
    ret
.size user_execve, .-user_execve

.global user_exit
.type user_exit, @function
user_exit:
    mov x8, #93
    svc #0
.Luser_exit_loop:
    b .Luser_exit_loop
.size user_exit, .-user_exit

/* Interim freestanding runtime shims for the hosted Blood runtime. */
.global malloc
.type malloc, @function
malloc:
    LEA x1, heap_used
    ldr x2, [x1]
    add x3, x2, #15
    and x3, x3, #-16
    add x4, x3, x0
    LEA x5, heap
    ldr x6, =65536
    add x6, x5, x6
    cmp x4, x6
    b.hi .Lmalloc_fail
    str x4, [x1]
    add x0, x5, x3
    ret
.Lmalloc_fail:
    mov x0, #0
    ret
.size malloc, .-malloc

.global posix_memalign
.type posix_memalign, @function
posix_memalign:
    mov x9, x0
    cmp x1, #0
    b.eq .Lpa_fail
    LEA x3, heap_used
    ldr x4, [x3]
    add x5, x4, x1
    sub x5, x5, #1
    sub x6, x1, #1
    mvn x6, x6
    and x5, x5, x6
    add x7, x5, x2
    LEA x6, heap
    ldr x8, =65536
    add x8, x6, x8
    cmp x7, x8
    b.hi .Lpa_fail
    str x7, [x3]
    add x5, x6, x5
    str x5, [x9]
    mov x0, #0
    ret
.Lpa_fail:
    mov x0, #12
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
    mov x1, #0
.Lstrlen_loop:
    ldrb w2, [x0, x1]
    cmp w2, #0
    b.eq .Lstrlen_done
    add x1, x1, #1
    b .Lstrlen_loop
.Lstrlen_done:
    mov x0, x1
    ret
.size strlen, .-strlen

.global memcpy
.type memcpy, @function
memcpy:
    mov x3, #0
.Lmemcpy_loop:
    cmp x3, x2
    b.hs .Lmemcpy_done
    ldrb w4, [x1, x3]
    strb w4, [x0, x3]
    add x3, x3, #1
    b .Lmemcpy_loop
.Lmemcpy_done:
    ret
.size memcpy, .-memcpy

.global memset
.type memset, @function
memset:
    mov x3, #0
.Lmemset_loop:
    cmp x3, x2
    b.hs .Lmemset_done
    strb w1, [x0, x3]
    add x3, x3, #1
    b .Lmemset_loop
.Lmemset_done:
    ret
.size memset, .-memset

.global write
.type write, @function
write:
    b user_write
.size write, .-write

.global printf
.type printf, @function
printf:
    mov x0, #0
    ret
.size printf, .-printf

.global dprintf
.type dprintf, @function
dprintf:
    mov x0, #0
    ret
.size dprintf, .-dprintf

.global fflush
.type fflush, @function
fflush:
    mov x0, #0
    ret
.size fflush, .-fflush

.global putchar
.type putchar, @function
putchar:
    mov x0, #0
    ret
.size putchar, .-putchar

.global _exit
.type _exit, @function
_exit:
    b user_exit
.size _exit, .-_exit

.global _longjmp
.type _longjmp, @function
_longjmp:
    mov x0, #1
    b user_exit
.size _longjmp, .-_longjmp

.global _setjmp
.type _setjmp, @function
_setjmp:
    mov x0, #0
    ret
.size _setjmp, .-_setjmp

.global pthread_key_create
.type pthread_key_create, @function
pthread_key_create:
    mov x0, #0
    ret
.size pthread_key_create, .-pthread_key_create

.global pthread_setspecific
.type pthread_setspecific, @function
pthread_setspecific:
    mov x0, #0
    ret
.size pthread_setspecific, .-pthread_setspecific

.global __tls_get_addr
.type __tls_get_addr, @function
__tls_get_addr:
    mov x0, #0
    ret
.size __tls_get_addr, .-__tls_get_addr

.bss
.balign 16
heap:
    .skip 65536
heap_used:
    .quad 0

.section .note.GNU-stack,"",@progbits
