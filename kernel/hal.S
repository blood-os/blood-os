.text

.global k_serial_init
.type k_serial_init, @function
k_serial_init:
    /* 16550, 115200 baud, 8N1, FIFO enabled; leave IRQ generation disabled. */
    mov $0x3f9, %dx
    xor %al, %al
    out %al, %dx
    mov $0x3fb, %dx
    mov $0x80, %al
    out %al, %dx
    mov $0x3f8, %dx
    mov $1, %al
    out %al, %dx
    mov $0x3f9, %dx
    xor %al, %al
    out %al, %dx
    mov $0x3fb, %dx
    mov $3, %al
    out %al, %dx
    mov $0x3fa, %dx
    mov $0xc7, %al
    out %al, %dx
    mov $0x3fc, %dx
    mov $0x0b, %al
    out %al, %dx
    ret
.size k_serial_init, .-k_serial_init

/* Read one UART byte. A nonzero argument waits for input; zero polls and returns -1. */
.global k_serial_read_byte
.type k_serial_read_byte, @function
k_serial_read_byte:
    mov $0x3fd, %dx
    test %rdi, %rdi
    jz .Lserial_poll
.Lserial_wait:
    in %dx, %al
    test $1, %al
    jz .Lserial_wait
    jmp .Lserial_read
.Lserial_poll:
    in %dx, %al
    test $1, %al
    jz .Lserial_none
.Lserial_read:
    mov $0x3f8, %dx
    in %dx, %al
    movzbl %al, %eax
    ret
.Lserial_none:
    mov $-1, %rax
    ret
.size k_serial_read_byte, .-k_serial_read_byte

.global k_serial_input_pending
.type k_serial_input_pending, @function
k_serial_input_pending:
    mov $0x3fd, %dx
    in %dx, %al
    and $1, %al
    movzbl %al, %eax
    ret
.size k_serial_input_pending, .-k_serial_input_pending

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
    mov $0x3fd, %dx
.Lserial_tx_wait:
    in %dx, %al
    test $0x20, %al
    jz .Lserial_tx_wait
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

/* Raw-address form for syscall buffers (all three arguments are scalar u64s). */
.global k_serial_write_addr
.type k_serial_write_addr, @function
k_serial_write_addr:
    mov %rdx, %rcx
    jmp k_serial_write_ptr
.size k_serial_write_addr, .-k_serial_write_addr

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

.text
.global k_memory_size
.type k_memory_size, @function
k_memory_size:
    mov memory_size(%rip), %eax
    ret
.size k_memory_size, .-k_memory_size

.global k_kernel_end
.type k_kernel_end, @function
k_kernel_end:
    lea _bss_end(%rip), %rax
    ret
.size k_kernel_end, .-k_kernel_end

.global k_pml4_addr
.type k_pml4_addr, @function
k_pml4_addr:
    lea pml4(%rip), %rax
    ret
.size k_pml4_addr, .-k_pml4_addr

.global k_pdpt_addr
.type k_pdpt_addr, @function
k_pdpt_addr:
    lea pdpt(%rip), %rax
    ret
.size k_pdpt_addr, .-k_pdpt_addr

.global k_pd_addr
.type k_pd_addr, @function
k_pd_addr:
    lea pd(%rip), %rax
    ret
.size k_pd_addr, .-k_pd_addr

.global k_mem_read64
.type k_mem_read64, @function
k_mem_read64:
    mov (%rdi), %rax
    ret
.size k_mem_read64, .-k_mem_read64

.global k_mem_write64
.type k_mem_write64, @function
k_mem_write64:
    mov %rsi, (%rdi)
    ret
.size k_mem_write64, .-k_mem_write64

.global k_set_fs_base
.type k_set_fs_base, @function
k_set_fs_base:
    mov %rdi, %rax
    mov %rdi, %rdx
    shr $32, %rdx
    mov $0xc0000100, %ecx
    wrmsr
    ret
.size k_set_fs_base, .-k_set_fs_base

.global k_cr3_write
.type k_cr3_write, @function
k_cr3_write:
    mov %rdi, %cr3
    ret
.size k_cr3_write, .-k_cr3_write

.global k_cr3_read
.type k_cr3_read, @function
k_cr3_read:
    mov %cr3, %rax
    ret
.size k_cr3_read, .-k_cr3_read

.global k_invlpg
.type k_invlpg, @function
k_invlpg:
    invlpg (%rdi)
    ret
.size k_invlpg, .-k_invlpg

.global k_pit_init
.type k_pit_init, @function
k_pit_init:
    /* Remap master PIC IRQs to IDT vectors 32..47; unmask only IRQ0. */
    mov $0x20, %dx
    mov $0x11, %al
    out %al, %dx
    mov $0x21, %dx
    mov $0x20, %al
    out %al, %dx
    mov $0x04, %al
    out %al, %dx
    mov $0x01, %al
    out %al, %dx
    mov $0xfe, %al
    out %al, %dx
    mov $0x43, %dx
    mov $0x36, %al
    out %al, %dx
    mov $0x40, %dx
    mov $11931, %ax
    out %al, %dx
    mov %ah, %al
    out %al, %dx
    sti
    ret
.size k_pit_init, .-k_pit_init

.global k_timer_ticks
.type k_timer_ticks, @function
k_timer_ticks:
    mov pit_ticks(%rip), %rax
    ret
.size k_timer_ticks, .-k_timer_ticks

.global k_mem_copy
.type k_mem_copy, @function
k_mem_copy:
    mov %rdi, %r8
    mov %rdx, %rcx
    rep movsb
    mov %r8, %rax
    ret
.size k_mem_copy, .-k_mem_copy

.global k_mem_zero
.type k_mem_zero, @function
k_mem_zero:
    mov %rdi, %r8
    mov %rsi, %rcx
    xor %eax, %eax
    rep stosb
    mov %r8, %rax
    ret
.size k_mem_zero, .-k_mem_zero

.global k_trigger_de
.type k_trigger_de, @function
k_trigger_de:
    xor %edx, %edx
    mov $1, %eax
    div %edx
    ret
.size k_trigger_de, .-k_trigger_de

.global k_mmio_read32
.type k_mmio_read32, @function
k_mmio_read32:
    mov (%rdi), %eax
    ret
.size k_mmio_read32, .-k_mmio_read32

.global k_mmio_write32
.type k_mmio_write32, @function
k_mmio_write32:
    mov %esi, (%rdi)
    ret
.size k_mmio_write32, .-k_mmio_write32

.global k_read8
.type k_read8, @function
k_read8:
    movzbl (%rdi), %eax
    ret
.size k_read8, .-k_read8

.global k_write8
.type k_write8, @function
k_write8:
    mov %sil, (%rdi)
    ret
.size k_write8, .-k_write8

.global k_read32
.type k_read32, @function
k_read32:
    movl (%rdi), %eax
    ret
.size k_read32, .-k_read32

.global k_read16
.type k_read16, @function
k_read16:
    movzwl (%rdi), %eax
    ret
.size k_read16, .-k_read16

.global k_write16
.type k_write16, @function
k_write16:
    movw %si, (%rdi)
    ret
.size k_write16, .-k_write16

.global k_write32
.type k_write32, @function
k_write32:
    movl %esi, (%rdi)
    ret
.size k_write32, .-k_write32

.global k_kernel_state
.type k_kernel_state, @function
k_kernel_state:
    lea kernel_state(%rip), %rax
    ret
.size k_kernel_state, .-k_kernel_state

.global k_virtio_ring
.type k_virtio_ring, @function
k_virtio_ring:
    lea virtio_ring(%rip), %rax
    ret
.size k_virtio_ring, .-k_virtio_ring

.global k_virtio_data
.type k_virtio_data, @function
k_virtio_data:
    lea virtio_data(%rip), %rax
    ret
.size k_virtio_data, .-k_virtio_data

.global k_trigger_pf
.type k_trigger_pf, @function
k_trigger_pf:
    movabs $0x100000000, %rax
    mov (%rax), %rax
    ret
.size k_trigger_pf, .-k_trigger_pf

/* Architecture-neutral services used by the shared Blood memory and syscall policy. */
.global k_physical_base
.type k_physical_base, @function
k_physical_base:
    xor %eax, %eax
    ret
.size k_physical_base, .-k_physical_base

.global k_arch
.type k_arch, @function
k_arch:
    xor %eax, %eax
    ret
.size k_arch, .-k_arch

.section .rodata
.align 8
frame_offsets:
    .quad 112, 72, 80, 88, 40, 56, 48

.text
.global k_frame_read
.type k_frame_read, @function
k_frame_read:
    lea frame_offsets(%rip), %rcx
    mov (%rcx,%rsi,8), %rax
    mov (%rdi,%rax), %rax
    ret
.size k_frame_read, .-k_frame_read

.global k_table_entry
.type k_table_entry, @function
k_table_entry:
    mov %rdi, %rax
    movabs $0x000ffffffffff000, %rcx
    and %rcx, %rax
    or $3, %rax
    and $4, %rsi
    or %rsi, %rax
    ret
.size k_table_entry, .-k_table_entry

.global k_table_user
.type k_table_user, @function
k_table_user:
    mov %rdi, %rax
    or $4, %rax
    ret
.size k_table_user, .-k_table_user

.global k_make_leaf
.type k_make_leaf, @function
k_make_leaf:
    mov %rdi, %rax
    movabs $0x000ffffffffff000, %rcx
    and %rcx, %rax
    or %rsi, %rax
    ret
.size k_make_leaf, .-k_make_leaf

.global k_replace_leaf
.type k_replace_leaf, @function
k_replace_leaf:
    jmp k_make_leaf
.size k_replace_leaf, .-k_replace_leaf

.global k_leaf_flags
.type k_leaf_flags, @function
k_leaf_flags:
    mov %rdi, %rax
    movabs $0x8000000000000fff, %rcx
    and %rcx, %rax
    ret
.size k_leaf_flags, .-k_leaf_flags

.global k_large_flags
.type k_large_flags, @function
k_large_flags:
    mov %rdi, %rax
    movabs $0x8000000000000f7f, %rcx
    and %rcx, %rax
    ret
.size k_large_flags, .-k_large_flags

.global k_large_base
.type k_large_base, @function
k_large_base:
    mov %rdi, %rax
    movabs $0x000fffffe00000, %rcx
    and %rcx, %rax
    ret
.size k_large_base, .-k_large_base

.global k_is_large
.type k_is_large, @function
k_is_large:
    xor %eax, %eax
    test $0x80, %dil
    setne %al
    ret
.size k_is_large, .-k_is_large

.global k_is_user
.type k_is_user, @function
k_is_user:
    xor %eax, %eax
    test $4, %dil
    setne %al
    ret
.size k_is_user, .-k_is_user

.section .note.GNU-stack,"",@progbits
