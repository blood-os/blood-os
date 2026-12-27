.text

/* Contexts contain GPRs, an IRET frame, FS/CR3, scheduling state, and wait metadata.
 * States are 0=free, 1=runnable, 2=exited and 3=blocked in wait4. Eight slots are static. */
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
    movq $1, task1_context+168(%rip)
    mov %r9, task1_context+176(%rip)
    movq $0, current_task(%rip)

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

/* Save the interrupted context and activate the next runnable slot, if any. */
.global scheduler_preempt
.type scheduler_preempt, @function
scheduler_preempt:
    cmpq $0x2b, 128(%rdi)
    jne .Lpreempt_none
    mov current_task(%rip), %r8
    cmp $8, %r8
    jae .Lpreempt_none
    imul $224, %r8, %rax
    leaq task0_context(%rip), %r9
    add %rax, %r9

    xor %ecx, %ecx
.Lpreempt_save_gprs:
    mov (%rdi,%rcx,8), %rax
    mov %rax, (%r9,%rcx,8)
    inc %rcx
    cmp $15, %rcx
    jb .Lpreempt_save_gprs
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

    lea 1(%r8), %r10
.Lpreempt_find:
    cmp $8, %r10
    jne .Lpreempt_check
    xor %r10d, %r10d
.Lpreempt_check:
    cmp %r8, %r10
    je .Lpreempt_none
    imul $224, %r10, %rax
    leaq task0_context(%rip), %r11
    add %rax, %r11
    cmpq $1, 168(%r11)
    je .Lpreempt_found
    inc %r10
    jmp .Lpreempt_find
.Lpreempt_found:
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

/* Retire the current task and activate the next runnable slot. */
.global scheduler_exit
.type scheduler_exit, @function
scheduler_exit:
    mov current_task(%rip), %r8
    cmp $8, %r8
    jae .Lexit_halt
    imul $224, %r8, %rax
    leaq task0_context(%rip), %r9
    add %rax, %r9
    mov 72(%rdi), %rax
    mov %rax, 192(%r9)
    movq $2, 168(%r9)

    /* Wake a parent blocked for this specific child. Its saved rax becomes the wait4 result. */
    xor %r10d, %r10d
.Lexit_wake:
    imul $224, %r10, %rax
    leaq task0_context(%rip), %r11
    add %rax, %r11
    cmpq $3, 168(%r11)
    jne .Lexit_wake_next
    lea 1(%r8), %rax
    cmp %rax, 200(%r11)
    jne .Lexit_wake_next
    movq $1, 168(%r11)
    mov %rax, 112(%r11)
    mov 192(%r9), %rax
    shl $8, %rax
    mov %rax, 216(%r11)
.Lexit_wake_next:
    inc %r10
    cmp $8, %r10
    jb .Lexit_wake

    lea 1(%r8), %r10
.Lexit_find:
    cmp $8, %r10
    jne .Lexit_check
    xor %r10d, %r10d
.Lexit_check:
    cmp %r8, %r10
    je .Lexit_halt
    imul $224, %r10, %rax
    leaq task0_context(%rip), %r11
    add %rax, %r11
    cmpq $1, 168(%r11)
    je .Lexit_found
    inc %r10
    jmp .Lexit_find
.Lexit_found:
    imul $512, %r10, %rax
    leaq task_fx0(%rip), %r13
    add %rax, %r13
    push %rbx
    push %r12
    push %r14
    push %r15
    sub $8, %rsp
    mov %rdi, %rbx
    mov %r11, %r12
    mov %r10, %r14
    mov %r13, %r15
    mov 176(%r11), %rax
    mov %rax, %cr3
    mov %r10, current_task(%rip)
    mov 176(%r9), %rdi
    call kernel_process_exit
    add $8, %rsp
    mov %rbx, %rdi
    mov %r12, %rsi
    mov %r14, %rdx
    mov %r15, %rcx
    xor %r8d, %r8d
    pop %r15
    pop %r14
    pop %r12
    pop %rbx
    jmp scheduler_activate
.Lexit_halt:
    cli
.Lexit_halt_loop:
    hlt
    jmp .Lexit_halt_loop
.size scheduler_exit, .-scheduler_exit

/* Clone the live syscall frame into a free slot. The parent receives slot+1 in Blood; the
 * child's saved rax is zero, so both return from the same fork wrapper with distinct values. */
.global k_scheduler_fork
.type k_scheduler_fork, @function
k_scheduler_fork:
    mov %rsi, %r10
    xor %r8d, %r8d
.Lfork_find:
    cmp $8, %r8
    je .Lfork_fail
    imul $224, %r8, %rax
    leaq task0_context(%rip), %r9
    add %rax, %r9
    cmpq $0, 168(%r9)
    je .Lfork_found
    inc %r8
    jmp .Lfork_find
.Lfork_found:
    xor %ecx, %ecx
.Lfork_copy_gprs:
    mov (%rdi,%rcx,8), %rax
    mov %rax, (%r9,%rcx,8)
    inc %rcx
    cmp $15, %rcx
    jb .Lfork_copy_gprs
    movq $0, 112(%r9)
    mov 96(%rdi), %rax
    mov %rax, 120(%r9)
    movq $0x2b, 128(%r9)
    mov 32(%rdi), %rax
    mov %rax, 136(%r9)
    mov user_rsp(%rip), %rax
    mov %rax, 144(%r9)
    movq $0x23, 152(%r9)
    mov $0xc0000100, %ecx
    rdmsr
    shl $32, %rdx
    or %rax, %rdx
    mov %rdx, 160(%r9)
    movq $1, 168(%r9)
    mov %r10, 176(%r9)
    mov current_task(%rip), %rax
    inc %rax
    mov %rax, 184(%r9)
    movq $0, 192(%r9)
    movq $0, 200(%r9)
    movq $0, 208(%r9)
    movq $0, 216(%r9)
    mov %r8, %rax
    shl $9, %rax
    leaq task_fx0(%rip), %r11
    add %rax, %r11
    fxsave (%r11)
    lea 1(%r8), %rax
    ret
.Lfork_fail:
    xor %eax, %eax
    ret
.size k_scheduler_fork, .-k_scheduler_fork

/* Wait for a specific positive child PID. A running child blocks the parent by saving its live
 * syscall frame and activating another task; scheduler_exit wakes the parent with the status. */
.global k_scheduler_wait
.type k_scheduler_wait, @function
k_scheduler_wait:
    mov current_task(%rip), %r8
    cmp $8, %r8
    jae .Lwait_no_child
    imul $224, %r8, %rax
    leaq task0_context(%rip), %r9
    add %rax, %r9
    mov %rsi, %r10
    test %r10, %r10
    jle .Lwait_no_child
    dec %r10
    cmp $8, %r10
    jae .Lwait_no_child
    imul $224, %r10, %rax
    leaq task0_context(%rip), %r11
    add %rax, %r11
    lea 1(%r8), %rax
    cmp %rax, 184(%r11)
    jne .Lwait_no_child
    mov 168(%r11), %rax
    cmp $2, %rax
    je .Lwait_zombie
    cmp $1, %rax
    je .Lwait_running
    cmp $3, %rax
    je .Lwait_running
    jmp .Lwait_no_child
.Lwait_running:
    test $1, %rcx
    jnz .Lwait_nohang

    /* Save the blocked parent's complete user return state and wait metadata. */
    mov %rsi, 200(%r9)
    mov %rdx, 208(%r9)
    movq $0, 216(%r9)
    xor %ecx, %ecx
.Lwait_save_gprs:
    mov (%rdi,%rcx,8), %rax
    mov %rax, (%r9,%rcx,8)
    inc %rcx
    cmp $15, %rcx
    jb .Lwait_save_gprs
    mov 96(%rdi), %rax
    mov %rax, 120(%r9)
    movq $0x2b, 128(%r9)
    mov 32(%rdi), %rax
    mov %rax, 136(%r9)
    mov user_rsp(%rip), %rax
    mov %rax, 144(%r9)
    movq $0x23, 152(%r9)
    mov $0xc0000100, %ecx
    rdmsr
    shl $32, %rdx
    or %rax, %rdx
    mov %rdx, 160(%r9)
    mov %cr3, %rax
    mov %rax, 176(%r9)
    movq $3, 168(%r9)
    mov %r8, %rax
    shl $9, %rax
    leaq task_fx0(%rip), %r11
    add %rax, %r11
    fxsave (%r11)

    lea 1(%r8), %r10
.Lwait_find:
    cmp $8, %r10
    jne .Lwait_check
    xor %r10d, %r10d
.Lwait_check:
    cmp %r8, %r10
    je .Lwait_no_next
    imul $224, %r10, %rax
    leaq task0_context(%rip), %r11
    add %rax, %r11
    cmpq $1, 168(%r11)
    je .Lwait_found
    inc %r10
    jmp .Lwait_find
.Lwait_found:
    imul $512, %r10, %rax
    leaq task_fx0(%rip), %r13
    add %rax, %r13
    mov %r11, %rsi
    mov %r10, %rdx
    mov %r13, %rcx
    xor %r8d, %r8d
    jmp scheduler_activate
.Lwait_no_next:
    movq $1, 168(%r9)
    movq $0, 200(%r9)
    mov $-11, %rax
    ret
.Lwait_zombie:
    mov 192(%r11), %rax
    shl $8, %rax
    test %rdx, %rdx
    jz .Lwait_zombie_status_done
    mov %eax, (%rdx)
.Lwait_zombie_status_done:
    movq $0, 168(%r11)
    mov %rsi, %rax
    ret
.Lwait_nohang:
    xor %eax, %eax
    ret
.Lwait_no_child:
    mov $-10, %rax
    ret
.size k_scheduler_wait, .-k_scheduler_wait

/* Replace the current task's return frame and CR3 after Blood has built the new image. */
.global k_scheduler_exec
.type k_scheduler_exec, @function
k_scheduler_exec:
    mov current_task(%rip), %r8
    imul $224, %r8, %rax
    leaq task0_context(%rip), %r9
    add %rax, %r9
    mov %rcx, 176(%r9)
    mov %rcx, %cr3
    mov %rdx, user_rsp(%rip)
    mov %rsi, 96(%rdi)
    movq $0, 160(%r9)
    xor %eax, %eax
    xor %edx, %edx
    mov $0xc0000100, %ecx
    wrmsr
    ret
.size k_scheduler_exec, .-k_scheduler_exec

.global k_scheduler_current
.type k_scheduler_current, @function
k_scheduler_current:
    mov current_task(%rip), %rax
    inc %rax
    ret
.size k_scheduler_current, .-k_scheduler_current

/* Activate the context in rsi, index in rdx and FX area in rcx. rdi is the live interrupt or
 * syscall frame; nonzero r8 requests a PIC EOI. This routine deliberately does not return. */
.type scheduler_activate, @function
scheduler_activate:
    mov %rsi, %r11
    mov %rdx, current_task(%rip)
    movq $1, 168(%r11)
    mov 176(%r11), %rax
    mov %rax, %cr3
    mov 200(%r11), %rax
    test %rax, %rax
    jz .Lactivate_no_wait_status
    mov 208(%r11), %rdx
    test %rdx, %rdx
    jz .Lactivate_clear_wait_status
    mov 216(%r11), %rax
    mov %eax, (%rdx)
.Lactivate_clear_wait_status:
    movq $0, 200(%r11)
    movq $0, 216(%r11)
.Lactivate_no_wait_status:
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
    .skip 224
task1_context:
    .skip 1568
current_task:
    .skip 8
.align 16
task_fx0:
    .skip 512
task_fx1:
    .skip 3584

.section .note.GNU-stack,"",@progbits
