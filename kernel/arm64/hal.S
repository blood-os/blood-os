.include "defs.S"

.text

/* QEMU virt's PL011 is already configured by the machine; these routines use its MMIO registers. */
.global k_serial_init
.type k_serial_init, @function
k_serial_init:
    ret
.size k_serial_init, .-k_serial_init

.global k_serial_read_byte
.type k_serial_read_byte, @function
k_serial_read_byte:
    ldr x1, =ARM64_UART_VIRT
    mov x2, x0
.Lserial_read_wait:
    ldr w3, [x1, #0x18]
    tst w3, #0x10                 // RXFE: receive FIFO empty
    b.eq .Lserial_read_ready
    cmp x2, #0
    b.ne .Lserial_read_wait
    mov x0, #-1
    ret
.Lserial_read_ready:
    ldr w0, [x1]
    and x0, x0, #0xff
    ret
.size k_serial_read_byte, .-k_serial_read_byte

.global k_serial_input_pending
.type k_serial_input_pending, @function
k_serial_input_pending:
    ldr x1, =ARM64_UART_VIRT
    ldr w0, [x1, #0x18]
    tst w0, #0x10
    cset x0, eq
    ret
.size k_serial_input_pending, .-k_serial_input_pending

.global k_serial_write_byte
.type k_serial_write_byte, @function
k_serial_write_byte:
    ldr x1, =ARM64_UART_VIRT
.Lserial_write_wait:
    ldr w2, [x1, #0x18]
    tst w2, #0x20                 // TXFF: transmit FIFO full
    b.ne .Lserial_write_wait
    str w0, [x1]
    ret
.size k_serial_write_byte, .-k_serial_write_byte

.global k_serial_write_ptr
.type k_serial_write_ptr, @function
k_serial_write_ptr:
    mov x3, x1
    mov x4, x2
    mov x5, #0
    ldr x6, =ARM64_UART_VIRT
.Lserial_ptr_loop:
    cmp x5, x4
    b.hs .Lserial_ptr_done
    ldrb w7, [x3, x5]
.Lserial_ptr_wait:
    ldr w8, [x6, #0x18]
    tst w8, #0x20
    b.ne .Lserial_ptr_wait
    str w7, [x6]
    add x5, x5, #1
    b .Lserial_ptr_loop
.Lserial_ptr_done:
    mov x0, x4
    ret
.size k_serial_write_ptr, .-k_serial_write_ptr

.global k_serial_write
.type k_serial_write, @function
k_serial_write:
    b k_serial_write_ptr
.size k_serial_write, .-k_serial_write

.global k_serial_write_addr
.type k_serial_write_addr, @function
k_serial_write_addr:
    b k_serial_write_ptr
.size k_serial_write_addr, .-k_serial_write_addr

.global k_halt
.type k_halt, @function
k_halt:
    msr daifset, #0xf
.Lhalt_loop:
    wfe
    b .Lhalt_loop
.size k_halt, .-k_halt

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
    ldr x6, =1048576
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
    ldr x8, =1048576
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
    b k_serial_write_ptr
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
    b k_halt
.size _exit, .-_exit

.global _longjmp
.type _longjmp, @function
_longjmp:
    mov x0, #1
    b k_halt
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

.global k_memory_size
.type k_memory_size, @function
k_memory_size:
    LEA x0, memory_size
    ldr x0, [x0]
    ret
.size k_memory_size, .-k_memory_size

.global k_physical_base
.type k_physical_base, @function
k_physical_base:
    ldr x0, =ARM64_RAM_BASE
    ret
.size k_physical_base, .-k_physical_base

.global k_arch
.type k_arch, @function
k_arch:
    mov x0, #1
    ret
.size k_arch, .-k_arch

.global k_kernel_end
.type k_kernel_end, @function
k_kernel_end:
    LEA x0, _bss_end
    ret
.size k_kernel_end, .-k_kernel_end

.global k_pml4_addr
.type k_pml4_addr, @function
k_pml4_addr:
    LEA x0, pml4
    ret
.size k_pml4_addr, .-k_pml4_addr

.global k_pdpt_addr
.type k_pdpt_addr, @function
k_pdpt_addr:
    LEA x0, pdpt
    ret
.size k_pdpt_addr, .-k_pdpt_addr

.global k_pd_addr
.type k_pd_addr, @function
k_pd_addr:
    LEA x0, pd
    ret
.size k_pd_addr, .-k_pd_addr

/* field 0 is the syscall number; fields 1..6 are arguments x0..x5. */
.global k_frame_read
.type k_frame_read, @function
k_frame_read:
    cmp x1, #0
    b.ne .Lframe_arg
    ldr x0, [x0, #FRAME_X8]
    ret
.Lframe_arg:
    sub x1, x1, #1
    lsl x1, x1, #3
    add x0, x0, x1
    ldr x0, [x0]
    ret
.size k_frame_read, .-k_frame_read

.global k_table_entry
.type k_table_entry, @function
k_table_entry:
    ldr x2, =ADDR_MASK
    and x0, x0, x2
    orr x0, x0, #DESC_TABLE
    ret
.size k_table_entry, .-k_table_entry

.global k_table_user
.type k_table_user, @function
k_table_user:
    ret
.size k_table_user, .-k_table_user

.global k_make_leaf
.type k_make_leaf, @function
k_make_leaf:
    ldr x2, =ADDR_MASK
    and x0, x0, x2
    add x0, x0, #0x403
    tst x1, #4
    b.eq .Lleaf_no_user
    orr x0, x0, #DESC_USER
.Lleaf_no_user:
    tst x1, #2
    b.ne .Lleaf_done
    orr x0, x0, #DESC_RDONLY
.Lleaf_done:
    ret
.size k_make_leaf, .-k_make_leaf

.global k_replace_leaf
.type k_replace_leaf, @function
k_replace_leaf:
    ldr x2, =ADDR_MASK
    and x0, x0, x2
    b k_make_leaf
.size k_replace_leaf, .-k_replace_leaf

.global k_leaf_flags
.type k_leaf_flags, @function
k_leaf_flags:
    mov x1, #1
    tst x0, #DESC_USER
    b.eq .Lleaf_flags_no_user
    orr x1, x1, #4
.Lleaf_flags_no_user:
    tst x0, #DESC_RDONLY
    b.ne .Lleaf_flags_done
    orr x1, x1, #2
.Lleaf_flags_done:
    mov x0, x1
    ret
.size k_leaf_flags, .-k_leaf_flags

.global k_large_flags
.type k_large_flags, @function
k_large_flags:
    b k_leaf_flags
.size k_large_flags, .-k_large_flags

.global k_large_base
.type k_large_base, @function
k_large_base:
    ldr x1, =LARGE_MASK
    and x0, x0, x1
    ret
.size k_large_base, .-k_large_base

.global k_is_large
.type k_is_large, @function
k_is_large:
    and x1, x0, #3
    cmp x1, #DESC_BLOCK
    cset x0, eq
    ret
.size k_is_large, .-k_is_large

.global k_is_user
.type k_is_user, @function
k_is_user:
    tst x0, #DESC_USER
    cset x0, ne
    ret
.size k_is_user, .-k_is_user

.global k_mem_read64
.type k_mem_read64, @function
k_mem_read64:
    ldr x0, [x0]
    ret
.size k_mem_read64, .-k_mem_read64

.global k_mem_write64
.type k_mem_write64, @function
k_mem_write64:
    str x1, [x0]
    ret
.size k_mem_write64, .-k_mem_write64

.global k_cr3_read
.type k_cr3_read, @function
k_cr3_read:
    mrs x0, ttbr0_el1
    ldr x1, =ADDR_MASK
    and x0, x0, x1
    ret
.size k_cr3_read, .-k_cr3_read

.global k_cr3_write
.type k_cr3_write, @function
k_cr3_write:
    dsb ishst
    msr ttbr0_el1, x0
    tlbi vmalle1
    dsb sy
    isb
    ret
.size k_cr3_write, .-k_cr3_write

.global k_invlpg
.type k_invlpg, @function
k_invlpg:
    dsb ishst
    tlbi vae1, x0
    dsb sy
    isb
    ret
.size k_invlpg, .-k_invlpg

.global k_set_fs_base
.type k_set_fs_base, @function
k_set_fs_base:
    msr tpidr_el0, x0
    LEA x1, current_frame
    str x0, [x1, #FRAME_TLS]
    ret
.size k_set_fs_base, .-k_set_fs_base

/* ARM generic timer and GICv2, configured for a 100 Hz tick. */
.global arm_timer_rearm
.type arm_timer_rearm, @function
arm_timer_rearm:
    mrs x0, cntfrq_el0
    mov x1, #100
    udiv x0, x0, x1
    mrs x1, cntpct_el0
    add x0, x1, x0
    msr cntp_cval_el0, x0
    ret
.size arm_timer_rearm, .-arm_timer_rearm

.global k_pit_init
.type k_pit_init, @function
k_pit_init:
    sub sp, sp, #16
    str x30, [sp]
    ldr x0, =ARM64_GIC_VIRT
    mov w1, #1
    str w1, [x0]                  // GICD_CTLR
    ldr x0, =(ARM64_GIC_VIRT + 0x100)
    mov w1, #0x40000000
    str w1, [x0]                  // enable PPI 30
    ldr x0, =(ARM64_GIC_VIRT + 0x41e)
    mov w1, #0x80
    strb w1, [x0]                 // IRQ 30 priority
    ldr x0, =(ARM64_GIC_VIRT + ARM64_GICC_OFFSET)
    mov w1, #1
    str w1, [x0]                  // GICC_CTLR
    ldr x0, =(ARM64_GIC_VIRT + ARM64_GICC_OFFSET + 4)
    mov w1, #0xff
    str w1, [x0]                  // GICC_PMR
    bl arm_timer_rearm
    mov x0, #1
    msr cntp_ctl_el0, x0          // enable, unmask physical timer
    // Keep IRQ masked in the kernel; ERET to EL0 with SPSR.I=0 enables it there.
    ldr x30, [sp]
    add sp, sp, #16
    ret
.size k_pit_init, .-k_pit_init

.global k_timer_ticks
.type k_timer_ticks, @function
k_timer_ticks:
    LEA x0, pit_ticks
    ldr x0, [x0]
    ret
.size k_timer_ticks, .-k_timer_ticks

.global gic_ack
.type gic_ack, @function
gic_ack:
    ldr x0, =(ARM64_GIC_VIRT + ARM64_GICC_OFFSET + 0x0c)
    ldr w1, [x0]                  // GICC_IAR: acknowledge on entry, before scheduling
    LEA x0, irq_id
    str x1, [x0]
    ret
.size gic_ack, .-gic_ack

.global gic_eoi
.type gic_eoi, @function
gic_eoi:
    LEA x0, irq_id
    ldr x1, [x0]
    ldr x0, =(ARM64_GIC_VIRT + ARM64_GICC_OFFSET + 0x10)
    str w1, [x0]                  // GICC_EOIR: same ID returned by GICC_IAR
    dsb sy
    ret
.size gic_eoi, .-gic_eoi

.global k_mem_copy
.type k_mem_copy, @function
k_mem_copy:
    mov x3, #0
.Lmem_copy_loop:
    cmp x3, x2
    b.hs .Lmem_copy_done
    ldrb w4, [x1, x3]
    strb w4, [x0, x3]
    add x3, x3, #1
    b .Lmem_copy_loop
.Lmem_copy_done:
    ret
.size k_mem_copy, .-k_mem_copy

.global k_mem_zero
.type k_mem_zero, @function
k_mem_zero:
    mov x2, #0
.Lmem_zero_loop:
    cmp x2, x1
    b.hs .Lmem_zero_done
    strb wzr, [x0, x2]
    add x2, x2, #1
    b .Lmem_zero_loop
.Lmem_zero_done:
    ret
.size k_mem_zero, .-k_mem_zero

.global k_trigger_de
.type k_trigger_de, @function
k_trigger_de:
    udf #0
    ret
.size k_trigger_de, .-k_trigger_de

.global k_mmio_read32
.type k_mmio_read32, @function
k_mmio_read32:
    ldr w0, [x0]
    dsb sy
    ret
.size k_mmio_read32, .-k_mmio_read32

.global k_mmio_write32
.type k_mmio_write32, @function
k_mmio_write32:
    str w1, [x0]
    dsb sy
    ret
.size k_mmio_write32, .-k_mmio_write32

.global k_read8
.type k_read8, @function
k_read8:
    ldrb w0, [x0]
    ret
.size k_read8, .-k_read8

.global k_write8
.type k_write8, @function
k_write8:
    strb w1, [x0]
    ret
.size k_write8, .-k_write8

.global k_read32
.type k_read32, @function
k_read32:
    ldr w0, [x0]
    ret
.size k_read32, .-k_read32

.global k_read16
.type k_read16, @function
k_read16:
    ldrh w0, [x0]
    ret
.size k_read16, .-k_read16

.global k_write16
.type k_write16, @function
k_write16:
    strh w1, [x0]
    ret
.size k_write16, .-k_write16

.global k_write32
.type k_write32, @function
k_write32:
    str w1, [x0]
    ret
.size k_write32, .-k_write32

.global k_kernel_state
.type k_kernel_state, @function
k_kernel_state:
    LEA x0, kernel_state
    ret
.size k_kernel_state, .-k_kernel_state

.global k_virtio_ring
.type k_virtio_ring, @function
k_virtio_ring:
    LEA x0, virtio_ring
    ret
.size k_virtio_ring, .-k_virtio_ring

.global k_virtio_data
.type k_virtio_data, @function
k_virtio_data:
    LEA x0, virtio_data
    ret
.size k_virtio_data, .-k_virtio_data

.global k_trigger_pf
.type k_trigger_pf, @function
k_trigger_pf:
    mov x0, #0
    ldr x0, [x0]
    ret
.size k_trigger_pf, .-k_trigger_pf

.bss
.balign 16
heap:
    .skip 1048576
heap_used:
    .quad 0

.section .note.GNU-stack,"",@progbits
