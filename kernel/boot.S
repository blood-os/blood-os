.section .multiboot
.align 4
.long 0x1BADB002
.long 0x00000000
.long -(0x1BADB002 + 0x00000000)

.code32
.section .text
.global _start
_start:
    cli
    /* Clear BSS before constructing the initial page tables. */
    mov $_bss_start, %edi
    mov $_bss_end, %ecx
    sub %edi, %ecx
    xor %eax, %eax
    rep stosb

    mov $stack_top, %esp
    lgdt gdt_desc
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %fs
    mov %ax, %gs
    mov %ax, %ss

    /* PML4[0] -> PDPT, PDPT[0] -> PD, PD[0..511] -> identity 2 MiB pages. */
    mov $pml4, %edi
    mov $pdpt, %eax
    or $3, %eax
    mov %eax, (%edi)
    movl $0, 4(%edi)
    mov $pdpt, %edi
    mov $pd, %eax
    or $3, %eax
    mov %eax, (%edi)
    movl $0, 4(%edi)
    mov $pd, %edi
    xor %ecx, %ecx
.Lpd_loop:
    mov %ecx, %eax
    shl $21, %eax
    or $0x83, %eax
    mov %eax, (%edi)
    movl $0, 4(%edi)
    add $8, %edi
    inc %ecx
    cmp $512, %ecx
    jb .Lpd_loop

    mov $pml4, %eax
    mov %eax, %cr3
    mov %cr4, %eax
    or $0x20, %eax
    mov %eax, %cr4
    mov $0xc0000080, %ecx
    rdmsr
    or $0x100, %eax
    wrmsr
    mov %cr0, %eax
    or $0x80000000, %eax
    mov %eax, %cr0
    ljmp $0x08, $long_mode_start

.code64
long_mode_start:
    mov $0x10, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %fs
    mov %ax, %gs
    mov %ax, %ss
    mov $stack_top, %rsp
    and $-16, %rsp
    call blood_kernel_main
    cli
1:  hlt
    jmp 1b

.section .data
.align 8
gdt:
    .quad 0
    .quad 0x00af9a000000ffff  /* 64-bit kernel code, selector 0x08 */
    .quad 0x00cf93000000ffff  /* kernel data, selector 0x10 */
gdt_end:
gdt_desc:
    .word gdt_end - gdt - 1
    .long gdt

.section .bss
.align 4096
pml4:
    .skip 4096
pdpt:
    .skip 4096
pd:
    .skip 4096

.align 16
stack_bottom:
    .skip 65536
stack_top:

.section .note.GNU-stack,"",@progbits
