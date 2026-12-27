.section .multiboot
.align 4
.long 0x1BADB002
.long 0x00000000
.long -(0x1BADB002 + 0x00000000)

/* Write one 64-bit interrupt-gate IDT entry. Handlers are below 4 GiB in this kernel. */
.macro SET_IDT vec, handler
    mov $idt + (\vec * 16), %edi
    mov $\handler, %eax
    mov %ax, 0(%edi)
    movw $0x08, 2(%edi)
    movb $0x8e, 5(%edi)
    shr $16, %eax
    mov %ax, 6(%edi)
    movl $0, 8(%edi)
    movl $0, 12(%edi)
.endm

.code32
.section .text
.global _start
_start:
    cli
    movl $134217728, memory_size
    test %ebx, %ebx
    jz .Lmemory_default
    mov (%ebx), %eax
    test $1, %eax
    jz .Lmemory_default
    mov 8(%ebx), %eax
    shl $10, %eax
    add $1048576, %eax
    mov %eax, memory_size
.Lmemory_default:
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

    /* TSS: RSP0 and the I/O bitmap base. The descriptor is loaded below. */
    mov $tss_desc, %edi
    movw $0x67, 0(%edi)
    movb $0x89, 5(%edi)
    movb $0, 6(%edi)
    mov $tss, %eax
    mov %ax, 2(%edi)
    shr $16, %eax
    mov %al, 4(%edi)
    shr $8, %eax
    mov %al, 7(%edi)
    shr $8, %eax
    mov %eax, 8(%edi)
    movl $0, 12(%edi)
    mov $tss, %edi
    mov $stack_top, %eax
    mov %eax, 4(%edi)
    movl $0, 8(%edi)
    movw $104, 102(%edi)
    mov $0x30, %ax
    ltr %ax

    SET_IDT 0, exception_0
    SET_IDT 6, exception_6
    SET_IDT 8, exception_8
    SET_IDT 13, exception_13
    SET_IDT 14, exception_14
    SET_IDT 32, pit_handler
    lidt idtr32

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
    /* PDPT[3] maps the 0xfe000000 virtio-mmio window for QEMU microvm. */
    mov $mmio_pd, %eax
    or $3, %eax
    mov %eax, 24(%edi)
    movl $0, 28(%edi)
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
    /* PDPT[3] covers 0xc0000000-0xffffffff; map 0xfe000000-0xffffffff at PD indices 496..511. */
    mov $mmio_pd, %edi
    add $3968, %edi
    mov $0xfe000000, %eax
    xor %ecx, %ecx
.Lmmio_pd_loop:
    mov %eax, %esi
    or $0x83, %esi
    mov %esi, (%edi)
    movl $0, 4(%edi)
    add $0x200000, %eax
    add $8, %edi
    inc %ecx
    cmp $16, %ecx
    jb .Lmmio_pd_loop

    mov $pml4, %eax
    mov %eax, %cr3
    mov %cr4, %eax
    or $0x620, %eax
    mov %eax, %cr4
    mov $0xc0000080, %ecx
    rdmsr
    or $0x101, %eax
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
    /* syscall entry uses kernel CS 0x08/SS 0x10; returns use explicit IRET frames. */
    xor %edx, %edx
    movabs $0x0018000800000000, %rax
    mov $0xc0000081, %ecx
    wrmsr
    lea syscall_entry(%rip), %rax
    mov $0xc0000082, %ecx
    wrmsr
    mov $0x200, %rax
    mov $0xc0000084, %ecx
    wrmsr
    call blood_kernel_main
1:  hlt
    jmp 1b

/* All exception stubs normalize the frame to [vector, error, rip, cs, rflags, ...]. */
exception_0:
    push $0
    push $0
    jmp exception_common
exception_6:
    push $0
    push $6
    jmp exception_common
exception_8:
    push $8
    jmp exception_common
exception_13:
    push $13
    jmp exception_common
exception_14:
    push $14
    jmp exception_common
exception_common:
    mov %rsp, %rdi
    call kernel_exception
    cli
2:  hlt
    jmp 2b

/* PIT interrupt gate. Preserve the interrupted register set and pass the tick to Blood. */
.type pit_handler, @function
pit_handler:
    push %rax
    push %rbx
    push %rcx
    push %rdx
    push %rsi
    push %rdi
    push %rbp
    push %r8
    push %r9
    push %r10
    push %r11
    push %r12
    push %r13
    push %r14
    push %r15
    cld
    incq pit_ticks(%rip)
    mov pit_ticks(%rip), %rdi
    call kernel_timer_tick
    mov %rsp, %rdi
    call scheduler_preempt
    mov $0x20, %al
    mov $0x20, %dx
    out %al, %dx
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %r11
    pop %r10
    pop %r9
    pop %r8
    pop %rbp
    pop %rdi
    pop %rsi
    pop %rdx
    pop %rcx
    pop %rbx
    pop %rax
    iretq
.size pit_handler, .-pit_handler

/* Enter the initial process at CPL 3. The GDT selectors are user SS 0x23 and user CS 0x2b. */
.global k_enter_user
.type k_enter_user, @function
k_enter_user:
    mov %rdi, %r8
    mov %rsi, %r9
    pushq $0x23
    pushq %r9
    pushq $0x202
    pushq $0x2b
    pushq %r8
    iretq
.size k_enter_user, .-k_enter_user

/* Linux syscall entry. Save the user stack, switch to the kernel stack, preserve every general
 * register, dispatch to Blood, restore the frame and return with SYSRET. */
.global syscall_entry
.type syscall_entry, @function
syscall_entry:
    mov %rsp, user_rsp(%rip)
    lea stack_top(%rip), %rsp
    sub $40, %rsp
    push %rax
    push %rbx
    push %rcx
    push %rdx
    push %rsi
    push %rdi
    push %rbp
    push %r8
    push %r9
    push %r10
    push %r11
    push %r12
    push %r13
    push %r14
    push %r15
    mov %rsp, %rbp
    cld
    mov 112(%rbp), %r12
    mov %rbp, %rdi
    call kernel_syscall
    mov %rax, 112(%rbp)
    mov %r12, %rax
    cmp $60, %rax
    je .Lsyscall_exit
    cmp $231, %rax
    je .Lsyscall_exit
    /* SYSRET selector derivation is not reliable on the bring-up QEMU. Build the same
     * privilege-changing frame used by the scheduler and return through IRET. */
    mov 96(%rbp), %rax
    mov %rax, 120(%rbp)
    movq $0x2b, 128(%rbp)
    mov 32(%rbp), %rax
    mov %rax, 136(%rbp)
    mov user_rsp(%rip), %rax
    mov %rax, 144(%rbp)
    movq $0x23, 152(%rbp)
    pop %r15
    pop %r14
    pop %r13
    pop %r12
    pop %r11
    pop %r10
    pop %r9
    pop %r8
    pop %rbp
    pop %rdi
    pop %rsi
    pop %rdx
    pop %rcx
    pop %rbx
    pop %rax
    iretq
.Lsyscall_exit:
    mov %rbp, %rdi
    call scheduler_exit
    cli
.Lsyscall_exit_halt:
    hlt
    jmp .Lsyscall_exit_halt
.size syscall_entry, .-syscall_entry

.section .data
.align 8
.global memory_size
memory_size:
    .long 134217728
.align 8
gdt:
    .quad 0
    .quad 0x00af9a000000ffff  /* 64-bit kernel code, selector 0x08 */
    .quad 0x00cf93000000ffff  /* kernel data, selector 0x10 */
    .quad 0                         /* unused selector 0x18 */
    .quad 0x00cff3000000ffff /* user data, selector 0x20, DPL 3 */
    .quad 0x00affa000000ffff  /* 64-bit user code, selector 0x28, DPL 3 */
    /* 64-bit TSS descriptor, selector 0x30; system descriptors are 16 bytes. */
    .global tss_desc
tss_desc:
    .skip 16
gdt_end:
gdt_desc:
    .word gdt_end - gdt - 1
    .long gdt
idtr32:
    .word 4095
    .long idt

.section .bss
.align 4096
.global pml4
pml4:
    .skip 4096
.global pdpt
pdpt:
    .skip 4096
.global pd
pd:
    .skip 4096
.global mmio_pd
mmio_pd:
    .skip 4096

.align 16
idt:
    .skip 4096

.align 8
tss:
    .skip 104

.align 16
stack_bottom:
    .skip 65536
stack_top:

.section .data
.align 8
.global user_rsp
user_rsp:
    .quad 0
.align 8
.global pit_ticks
pit_ticks:
    .quad 0
.align 16
.global kernel_state
kernel_state:
    .skip 131072
.align 4096
.global virtio_ring
virtio_ring:
    .skip 12288
.align 4096
.global virtio_data
virtio_data:
    .skip 8192

.section .note.GNU-stack,"",@progbits
