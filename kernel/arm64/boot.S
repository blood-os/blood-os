.include "defs.S"

.macro TABLE_AT table, index, next
    LEA x0, \table
    LEA x1, \next
    orr x1, x1, #DESC_TABLE
    str x1, [x0, #(\index * 8)]
.endm

.section .text._start,"ax",@progbits
.balign 16
.global _start
.type _start, @function
_start:
    /* Linux arm64 Image header; QEMU uses the magic to select AArch64. */
    nop
    b .Lboot_entry
    .quad 0x80000                 // text_offset from the RAM base
    .quad _bss_end - _start       // effective image size
    .quad 0x0a                    // little-endian, 4 KiB pages, physical base
    .quad 0
    .quad 0
    .quad 0
    .ascii "ARM\x64"
    .long 0
.Lboot_entry:
    msr daifset, #0xf
    /* Permit EL0 and EL1 to use the FP/SIMD registers saved by the scheduler. */
    mrs x0, cpacr_el1
    orr x0, x0, #0x300000
    msr cpacr_el1, x0
    isb

    /* The loader enters with the MMU off. Clear BSS before using any C/Blood state. */
    LEA x0, _bss_start
    LEA x1, _bss_end
.Lclear_bss:
    cmp x0, x1
    b.hs .Lbss_done
    str xzr, [x0], #8
    b .Lclear_bss
.Lbss_done:
    msr spsel, #1
    LEA x0, stack_top
    mov sp, x0

    LEA x0, vector_table
    msr vbar_el1, x0

    /* Four 4 KiB-granule levels, matching the shared VMM's index calculations. */
    TABLE_AT pml4, 0, pdpt
    TABLE_AT pdpt, 0, pd          /* low 1 GiB: user mappings and VMM self-test */
    TABLE_AT pdpt, 1, pd_ram      /* 1 GiB: QEMU virt RAM */
    TABLE_AT pdpt, 4, pd_mmio     /* 4 GiB: UART, virtio-mmio and GIC */

    /* RAM is identity-mapped with 2 MiB normal-memory block descriptors. */
    LEA x0, pd_ram
    ldr x1, =ARM64_RAM_BASE
    mov x2, #64
.Lram_map:
    add x3, x1, #0x401
    str x3, [x0], #8
    add x1, x1, #0x200, lsl #12
    subs x2, x2, #1
    b.ne .Lram_map

    /* High MMIO windows use 4 KiB device pages, leaving low user VAs untouched. */
    TABLE_AT pd_mmio, 0, pt_uart
    TABLE_AT pd_mmio, 1, pt_virtio
    TABLE_AT pd_mmio, 2, pt_gic

    LEA x0, pt_uart
    ldr x1, =0x09000000
    add x1, x1, #0x407
    str x1, [x0]

    LEA x0, pt_virtio
    ldr x1, =0x0a000000
    mov x2, #4                   // 32 slots * 0x200 bytes = 16 KiB
.Lvirtio_map:
    add x3, x1, #0x407
    str x3, [x0], #8
    add x1, x1, #4096
    subs x2, x2, #1
    b.ne .Lvirtio_map

    LEA x0, pt_gic
    ldr x1, =0x08000000
    add x1, x1, #0x407
    str x1, [x0]
    ldr x1, =0x08010000
    add x1, x1, #0x407
    str x1, [x0, #(16 * 8)]

    /* MAIR index 0: normal WBWA memory; index 1: Device-nGnRE. */
    mov x0, #0x04ff
    msr mair_el1, x0

    /* 48-bit VA, 4 KiB TTBR0 granule, WBWA, inner-shareable, 48-bit PA. */
    ldr x0, =0x500903510
    msr tcr_el1, x0
    LEA x0, pml4
    dsb ishst
    msr ttbr0_el1, x0
    msr ttbr1_el1, xzr
    dsb sy
    isb

    mrs x0, sctlr_el1
    orr x0, x0, #1
    msr sctlr_el1, x0
    isb

    bl blood_kernel_main
.Lboot_halt:
    wfe
    b .Lboot_halt
.size _start, .-_start

.section .bss
.balign 4096
.global pml4
pml4:
    .skip 4096
.global pdpt
pdpt:
    .skip 4096
.global pd
pd:
    .skip 4096
.global pd_ram
pd_ram:
    .skip 4096
.global pd_mmio
pd_mmio:
    .skip 4096
.global pt_uart
pt_uart:
    .skip 4096
.global pt_virtio
pt_virtio:
    .skip 4096
.global pt_gic
pt_gic:
    .skip 4096

.balign 16
stack_bottom:
    .skip 65536
.global stack_top
stack_top:

.section .data
.balign 8
.global memory_size
memory_size:
    .quad ARM64_RAM_SIZE

.section .bss
.balign 8
.global pit_ticks
pit_ticks:
    .quad 0

.balign 16
.global kernel_state
kernel_state:
    .skip 131072
.balign 4096
.global virtio_ring
virtio_ring:
    .skip 12288
.global virtio_data
virtio_data:
    .skip 8192

.section .note.GNU-stack,"",@progbits
