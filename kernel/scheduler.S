.text

/* Start task 0 with two initialized task contexts. Arguments are entry0, stack0, cr3_0,
 * entry1, stack1, cr3_1. Each context has 15 GPRs, a five-qword IRET frame, FS base, state and CR3. */
.global k_scheduler_start
.type k_scheduler_start, @function
k_scheduler_start:
    mov %rdi, task0_context+120(%rip)
    movq $0x2b, task0_context+128(%rip)
    movq $0x202, task0_context+136(%rip)
    mov %rsi, task0_context+144(%rip)
    movq $0x23, task0_context+152(%rip)
    movq $0, task0_context+160(%rip)
    movq $1, task0_context+168(%rip)
    mov %rdx, task0_context+176(%rip)

    mov %rcx, task1_context+120(%rip)
    movq $0x2b, task1_context+128(%rip)
    movq $0x202, task1_context+136(%rip)
    mov %r8, task1_context+144(%rip)
    movq $0x23, task1_context+152(%rip)
    movq $0, task1_context+160(%rip)
    /* The witness is for non-interactive scheduler tests; keep the REPL console single-task. */
    movq $2, task1_context+168(%rip)
    mov %r9, task1_context+176(%rip)
    movq $0, current_task(%rip)

    /* Both FX areas start with a valid kernel FX state; task 0 continues with the live state. */
    leaq task_fx0(%rip), %rax
    fxsave (%rax)
    leaq task_fx1(%rip), %rax
    fxsave (%rax)
    xor %eax, %eax
    xor %edx, %edx
    mov $0xc0000100, %ecx
    wrmsr
    mov task0_context+120(%rip), %rdi
    mov task0_context+144(%rip), %rsi
    jmp k_enter_user
.size k_scheduler_start, .-k_scheduler_start

/* PIT entry passes the saved-GPR pointer in rdi. Only a CPL3 frame is eligible for preemption. */
.global scheduler_preempt
.type scheduler_preempt, @function
scheduler_preempt:
    cmpq $0x2b, 128(%rdi)
    jne .Lpreempt_none
    mov current_task(%rip), %r8
    cmp $2, %r8
    jae .Lpreempt_none
    imul $192, %r8, %rax
    leaq task0_context(%rip), %r9
    add %rax, %r9

    mov 0(%rdi), %rax
    mov %rax, 0(%r9)
    mov 8(%rdi), %rax
    mov %rax, 8(%r9)
    mov 16(%rdi), %rax
    mov %rax, 16(%r9)
    mov 24(%rdi), %rax
    mov %rax, 24(%r9)
    mov 32(%rdi), %rax
    mov %rax, 32(%r9)
    mov 40(%rdi), %rax
    mov %rax, 40(%r9)
    mov 48(%rdi), %rax
    mov %rax, 48(%r9)
    mov 56(%rdi), %rax
    mov %rax, 56(%r9)
    mov 64(%rdi), %rax
    mov %rax, 64(%r9)
    mov 72(%rdi), %rax
    mov %rax, 72(%r9)
    mov 80(%rdi), %rax
    mov %rax, 80(%r9)
    mov 88(%rdi), %rax
    mov %rax, 88(%r9)
    mov 96(%rdi), %rax
    mov %rax, 96(%r9)
    mov 104(%rdi), %rax
    mov %rax, 104(%r9)
    mov 112(%rdi), %rax
    mov %rax, 112(%r9)
    mov 120(%rdi), %rax
    mov %rax, 120(%r9)
    mov 128(%rdi), %rax
    mov %rax, 128(%r9)
    mov 136(%rdi), %rax
    mov %rax, 136(%r9)
    mov 144(%rdi), %rax
    mov %rax, 144(%r9)
    mov 152(%rdi), %rax
    mov %rax, 152(%r9)

    mov $0xc0000100, %ecx
    rdmsr
    shl $32, %rdx
    or %rax, %rdx
    mov %rdx, 160(%r9)
    mov %r8, %rax
    shl $9, %rax
    leaq task_fx0(%rip), %r11
    add %rax, %r11
    fxsave (%r11)
    movq $0, 168(%r9)

    leaq 1(%r8), %r10
    cmp $2, %r10
    jne .Lpreempt_have_next
    xor %r10d, %r10d
.Lpreempt_have_next:
    imul $192, %r10, %rax
    leaq task0_context(%rip), %r11
    add %rax, %r11
    cmpq $2, 168(%r11)
    je .Lpreempt_none
    imul $512, %r10, %rax
    leaq task_fx0(%rip), %r13
    add %rax, %r13
    mov %r11, %rsi
    mov %r10, %rdx
    mov %r13, %rcx
    mov $1, %r8d
    jmp scheduler_activate
.Lpreempt_none:
    xor %eax, %eax
    ret
.size scheduler_preempt, .-scheduler_preempt

/* Syscall exit passes the saved-GPR pointer in rdi. The current task is retired, never saved. */
.global scheduler_exit
.type scheduler_exit, @function
scheduler_exit:
    mov current_task(%rip), %r8
    cmp $2, %r8
    jae .Lexit_halt
    imul $192, %r8, %rax
    leaq task0_context(%rip), %r9
    add %rax, %r9
    movq $2, 168(%r9)
    leaq 1(%r8), %r10
    cmp $2, %r10
    jne .Lexit_have_next
    xor %r10d, %r10d
.Lexit_have_next:
    imul $192, %r10, %rax
    leaq task0_context(%rip), %r11
    add %rax, %r11
    cmpq $2, 168(%r11)
    je .Lexit_halt
    imul $512, %r10, %rax
    leaq task_fx0(%rip), %r13
    add %rax, %r13
    mov %r11, %rsi
    mov %r10, %rdx
    mov %r13, %rcx
    xor %r8d, %r8d
    jmp scheduler_activate
.Lexit_halt:
    cli
.Lexit_halt_loop:
    hlt
    jmp .Lexit_halt_loop
.size scheduler_exit, .-scheduler_exit

/* Activate the context described by rsi, with next index in rdx, FX area in rcx, saved stack in
 * rdi, and a nonzero r8 requesting PIC EOI. This routine deliberately does not return. */
.type scheduler_activate, @function
scheduler_activate:
    mov %rsi, %r11
    mov %rdx, current_task(%rip)
    movq $1, 168(%r11)
    mov 176(%r11), %rax
    mov %rax, %cr3
    fxrstor (%rcx)
    test %r8, %r8
    jz .Lactivate_no_eoi
    mov $0x20, %al
    mov $0x20, %dx
    out %al, %dx
.Lactivate_no_eoi:
    mov 160(%r11), %rdx
    mov %rdx, %rax
    shr $32, %rdx
    mov $0xc0000100, %ecx
    wrmsr

    mov 120(%r11), %rax
    mov %rax, 120(%rdi)
    mov 128(%r11), %rax
    mov %rax, 128(%rdi)
    mov 136(%r11), %rax
    mov %rax, 136(%rdi)
    mov 144(%r11), %rax
    mov %rax, 144(%rdi)
    mov 152(%r11), %rax
    mov %rax, 152(%rdi)
    leaq 120(%rdi), %rsp

    mov 0(%r11), %r15
    mov 8(%r11), %r14
    mov 16(%r11), %r13
    mov 24(%r11), %r12
    mov 40(%r11), %r10
    mov 48(%r11), %r9
    mov 56(%r11), %r8
    mov 64(%r11), %rbp
    mov 72(%r11), %rdi
    mov 80(%r11), %rsi
    mov 88(%r11), %rdx
    mov 96(%r11), %rcx
    mov 104(%r11), %rbx
    mov 112(%r11), %rax
    mov 32(%r11), %r11
    iretq
.size scheduler_activate, .-scheduler_activate

.section .bss
.align 16
task0_context:
    .skip 192
task1_context:
    .skip 192
current_task:
    .skip 8
.align 16
task_fx0:
    .skip 512
.align 16
task_fx1:
    .skip 512

.section .note.GNU-stack,"",@progbits
