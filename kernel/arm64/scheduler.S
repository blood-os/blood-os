.include "defs.S"

/* Copy the architectural user frame (36 quadwords) between a live frame and a task context. */
.macro SAVE_FRAME src, dst
    mov x20, \src
    mov x21, \dst
    mov x22, #36
1:
    ldr x23, [x20], #8
    str x23, [x21], #8
    subs x22, x22, #1
    b.ne 1b
.endm

/* Preserve the AAPCS64 callee-saved registers on paths that return to Blood. */
.macro SAVE_CALLEE_REGS
    sub sp, sp, #80
    stp x19, x20, [sp]
    stp x21, x22, [sp, #16]
    stp x23, x24, [sp, #32]
    stp x25, x26, [sp, #48]
    stp x27, x28, [sp, #64]
.endm

.macro RESTORE_CALLEE_REGS
    ldp x19, x20, [sp]
    ldp x21, x22, [sp, #16]
    ldp x23, x24, [sp, #32]
    ldp x25, x26, [sp, #48]
    ldp x27, x28, [sp, #64]
    add sp, sp, #80
.endm

.macro SAVE_FP_STATE
    LEA x20, current_task
    ldr x20, [x20]
    mov x21, #FX_BYTES
    mul x20, x20, x21
    LEA x21, task_fx
    add x20, x21, x20
    str q0, [x20], #16
    str q1, [x20], #16
    str q2, [x20], #16
    str q3, [x20], #16
    str q4, [x20], #16
    str q5, [x20], #16
    str q6, [x20], #16
    str q7, [x20], #16
    str q8, [x20], #16
    str q9, [x20], #16
    str q10, [x20], #16
    str q11, [x20], #16
    str q12, [x20], #16
    str q13, [x20], #16
    str q14, [x20], #16
    str q15, [x20], #16
    str q16, [x20], #16
    str q17, [x20], #16
    str q18, [x20], #16
    str q19, [x20], #16
    str q20, [x20], #16
    str q21, [x20], #16
    str q22, [x20], #16
    str q23, [x20], #16
    str q24, [x20], #16
    str q25, [x20], #16
    str q26, [x20], #16
    str q27, [x20], #16
    str q28, [x20], #16
    str q29, [x20], #16
    str q30, [x20], #16
    str q31, [x20], #16
    mrs x21, fpsr
    str w21, [x20], #4
    mrs x21, fpcr
    str w21, [x20]
.endm

.macro RESTORE_FP_STATE
    LEA x20, current_task
    ldr x20, [x20]
    mov x21, #FX_BYTES
    mul x20, x20, x21
    LEA x21, task_fx
    add x20, x21, x20
    ldr q0, [x20], #16
    ldr q1, [x20], #16
    ldr q2, [x20], #16
    ldr q3, [x20], #16
    ldr q4, [x20], #16
    ldr q5, [x20], #16
    ldr q6, [x20], #16
    ldr q7, [x20], #16
    ldr q8, [x20], #16
    ldr q9, [x20], #16
    ldr q10, [x20], #16
    ldr q11, [x20], #16
    ldr q12, [x20], #16
    ldr q13, [x20], #16
    ldr q14, [x20], #16
    ldr q15, [x20], #16
    ldr q16, [x20], #16
    ldr q17, [x20], #16
    ldr q18, [x20], #16
    ldr q19, [x20], #16
    ldr q20, [x20], #16
    ldr q21, [x20], #16
    ldr q22, [x20], #16
    ldr q23, [x20], #16
    ldr q24, [x20], #16
    ldr q25, [x20], #16
    ldr q26, [x20], #16
    ldr q27, [x20], #16
    ldr q28, [x20], #16
    ldr q29, [x20], #16
    ldr q30, [x20], #16
    ldr q31, [x20], #16
    ldr w21, [x20], #4
    msr fpsr, x21
    ldr w21, [x20]
    msr fpcr, x21
.endm

/* Save a lower-EL frame without losing the original x17/x19 used as address temporaries. */
.macro SAVE_USER_FRAME
    sub sp, sp, #32
    stp x17, x19, [sp]
    LEA x17, current_frame
    str x0, [x17, #0]
    str x1, [x17, #8]
    str x2, [x17, #16]
    str x3, [x17, #24]
    str x4, [x17, #32]
    str x5, [x17, #40]
    str x6, [x17, #48]
    str x7, [x17, #56]
    str x8, [x17, #64]
    str x9, [x17, #72]
    str x10, [x17, #80]
    str x11, [x17, #88]
    str x12, [x17, #96]
    str x13, [x17, #104]
    str x14, [x17, #112]
    str x15, [x17, #120]
    str x16, [x17, #128]
    str x18, [x17, #144]
    str x20, [x17, #160]
    str x21, [x17, #168]
    str x22, [x17, #176]
    str x23, [x17, #184]
    str x24, [x17, #192]
    str x25, [x17, #200]
    str x26, [x17, #208]
    str x27, [x17, #216]
    str x28, [x17, #224]
    str x29, [x17, #232]
    str x30, [x17, #240]
    ldp x16, x18, [sp]
    str x16, [x17, #136]
    str x18, [x17, #152]
    add sp, sp, #32
    mrs x16, sp_el0
    str x16, [x17, #FRAME_SP]
    mrs x16, elr_el1
    str x16, [x17, #FRAME_ELR]
    mrs x16, spsr_el1
    str x16, [x17, #FRAME_SPSR]
    mrs x16, tpidr_el0
    str x16, [x17, #FRAME_TLS]
    ldr x16, [x17, #0]
    str x16, [x17, #FRAME_RETURN]
    mov x19, x17
    SAVE_FP_STATE
.endm

.text
.balign 2048
.global vector_table
vector_table:
    b unexpected_exception       // 0x000 current EL, SP0: synchronous
    .balign 128
    b unexpected_exception       // 0x080 current EL, SP0: IRQ
    .balign 128
    b unexpected_exception       // 0x100 current EL, SP0: FIQ
    .balign 128
    b unexpected_exception       // 0x180 current EL, SP0: SError
    .balign 128
    b unexpected_exception       // 0x200 current EL, SPx: synchronous
    .balign 128
    b unexpected_exception       // 0x280 current EL, SPx: IRQ
    .balign 128
    b unexpected_exception       // 0x300 current EL, SPx: FIQ
    .balign 128
    b unexpected_exception       // 0x380 current EL, SPx: SError
    .balign 128
    b el0_sync                   // 0x400 lower EL AArch64: synchronous
    .balign 128
    b el0_irq                    // 0x480 lower EL AArch64: IRQ
    .balign 128
    b unexpected_exception       // 0x500 lower EL AArch64: FIQ
    .balign 128
    b unexpected_exception       // 0x580 lower EL AArch64: SError
    .balign 128
    b unexpected_exception       // 0x600 lower EL AArch32: synchronous
    .balign 128
    b unexpected_exception       // 0x680 lower EL AArch32: IRQ
    .balign 128
    b unexpected_exception       // 0x700 lower EL AArch32: FIQ
    .balign 128
    b unexpected_exception       // 0x780 lower EL AArch32: SError

unexpected_exception:
    b k_halt

el0_sync:
    SAVE_USER_FRAME
    mrs x20, esr_el1
    lsr x20, x20, #26
    cmp x20, #0x15                // EC=SVC64
    b.ne unexpected_exception
    mov x0, x19
    bl kernel_syscall
    ldr x20, [x19, #FRAME_X8]
    cmp x20, #93
    b.eq .Lsyscall_exit
    cmp x20, #94
    b.eq .Lsyscall_exit
    str x0, [x19, #FRAME_RETURN]
    b restore_current
.Lsyscall_exit:
    mov x0, x19
    bl scheduler_exit
    b unexpected_exception

el0_irq:
    SAVE_USER_FRAME
    bl gic_ack
    LEA x20, irq_active
    mov x21, #1
    str x21, [x20]
    LEA x20, pit_ticks
    ldr x21, [x20]
    add x21, x21, #1
    str x21, [x20]
    mov x0, x21
    bl kernel_timer_tick
    bl arm_timer_rearm
    mov x0, x19
    bl scheduler_preempt
    bl gic_eoi
    LEA x20, irq_active
    str xzr, [x20]
    b restore_current

/* Restore the live frame and return to EL0. x19 is loaded last because it is the base. */
restore_current:
    /* Non-local scheduler paths abandon their C frames; always return on a fresh kernel stack. */
    msr spsel, #1
    LEA x16, stack_top
    mov sp, x16
    RESTORE_FP_STATE
    LEA x19, current_frame
    ldr x16, [x19, #FRAME_SP]
    msr sp_el0, x16
    ldr x16, [x19, #FRAME_ELR]
    msr elr_el1, x16
    ldr x16, [x19, #FRAME_SPSR]
    msr spsr_el1, x16
    ldr x16, [x19, #FRAME_TLS]
    msr tpidr_el0, x16
    ldr x1, [x19, #8]
    ldr x2, [x19, #16]
    ldr x3, [x19, #24]
    ldr x4, [x19, #32]
    ldr x5, [x19, #40]
    ldr x6, [x19, #48]
    ldr x7, [x19, #56]
    ldr x8, [x19, #64]
    ldr x9, [x19, #72]
    ldr x10, [x19, #80]
    ldr x11, [x19, #88]
    ldr x12, [x19, #96]
    ldr x13, [x19, #104]
    ldr x14, [x19, #112]
    ldr x15, [x19, #120]
    ldr x17, [x19, #136]
    ldr x18, [x19, #144]
    ldr x20, [x19, #160]
    ldr x21, [x19, #168]
    ldr x22, [x19, #176]
    ldr x23, [x19, #184]
    ldr x24, [x19, #192]
    ldr x25, [x19, #200]
    ldr x26, [x19, #208]
    ldr x27, [x19, #216]
    ldr x28, [x19, #224]
    ldr x29, [x19, #232]
    ldr x30, [x19, #240]
    ldr x16, [x19, #128]
    ldr x0, [x19, #FRAME_RETURN]
    ldr x19, [x19, #152]
    eret

.global k_enter_user
.type k_enter_user, @function
k_enter_user:
    LEA x19, current_frame
    str x0, [x19, #FRAME_ELR]
    str x1, [x19, #FRAME_SP]
    str xzr, [x19, #FRAME_SPSR]
    str xzr, [x19, #FRAME_RETURN]
    b restore_current
.size k_enter_user, .-k_enter_user

.global k_scheduler_start
.type k_scheduler_start, @function
k_scheduler_start:
    LEA x20, task0_context
    str x0, [x20, #FRAME_ELR]
    str x1, [x20, #FRAME_SP]
    str x2, [x20, #CTX_TTBR]
    str xzr, [x20, #FRAME_SPSR]
    str xzr, [x20, #FRAME_RETURN]
    str xzr, [x20, #FRAME_TLS]
    mov x21, #1
    str x21, [x20, #CTX_STATE]

    LEA x20, task1_context
    str x3, [x20, #FRAME_ELR]
    str x4, [x20, #FRAME_SP]
    str x5, [x20, #CTX_TTBR]
    str xzr, [x20, #FRAME_SPSR]
    str xzr, [x20, #FRAME_RETURN]
    str xzr, [x20, #FRAME_TLS]
    mov x21, #1
    str x21, [x20, #CTX_STATE]

    LEA x20, current_task
    str xzr, [x20]
    LEA x20, irq_active
    str xzr, [x20]
    mov x0, #0
    b scheduler_activate
.size k_scheduler_start, .-k_scheduler_start

/* Save the interrupted user context and activate the next runnable slot, if any. */
.global scheduler_preempt
.type scheduler_preempt, @function
scheduler_preempt:
    ldr x20, [x0, #FRAME_SPSR]
    and x20, x20, #0xf
    cmp x20, #0
    b.ne .Lpreempt_none
    LEA x24, current_task
    ldr x24, [x24]
    mov x25, #CTX_BYTES
    mul x25, x24, x25
    LEA x26, task0_context
    add x25, x26, x25
    SAVE_FRAME x0, x25
    mrs x20, ttbr0_el1
    ldr x21, =ADDR_MASK
    and x20, x20, x21
    str x20, [x25, #CTX_TTBR]

    add x26, x24, #1
.Lpreempt_find:
    cmp x26, #TASK_COUNT
    b.ne .Lpreempt_check
    mov x26, #0
.Lpreempt_check:
    cmp x26, x24
    b.eq .Lpreempt_none
    mov x27, #CTX_BYTES
    mul x27, x26, x27
    LEA x28, task0_context
    add x27, x28, x27
    ldr x20, [x27, #CTX_STATE]
    cmp x20, #1
    b.eq .Lpreempt_found
    add x26, x26, #1
    b .Lpreempt_find
.Lpreempt_found:
    mov x0, x26
    b scheduler_activate
.Lpreempt_none:
    mov x0, #0
    ret
.size scheduler_preempt, .-scheduler_preempt

/* Retire the current task, wake a blocked parent, and activate another slot. */
.global scheduler_exit
.type scheduler_exit, @function
scheduler_exit:
    mov x19, x0
    LEA x20, current_task
    ldr x20, [x20]
    mov x21, #CTX_BYTES
    mul x21, x20, x21
    LEA x22, task0_context
    add x21, x22, x21
    ldr x22, [x19, #FRAME_RETURN]
    str x22, [x21, #CTX_EXIT]
    mov x22, #2
    str x22, [x21, #CTX_STATE]
    add x23, x20, #1               // current PID

    mov x24, #0
.Lexit_wake:
    mov x25, #CTX_BYTES
    mul x25, x24, x25
    LEA x26, task0_context
    add x25, x26, x25
    ldr x26, [x25, #CTX_STATE]
    cmp x26, #3
    b.ne .Lexit_wake_next
    ldr x26, [x25, #CTX_WAIT_PID]
    cmp x26, x23
    b.ne .Lexit_wake_next
    mov x26, #1
    str x26, [x25, #CTX_STATE]
    str x23, [x25, #FRAME_RETURN]
    ldr x26, [x21, #CTX_EXIT]
    lsl x26, x26, #8
    str x26, [x25, #CTX_WAIT_RESULT]
.Lexit_wake_next:
    add x24, x24, #1
    cmp x24, #TASK_COUNT
    b.lo .Lexit_wake

    add x26, x20, #1
.Lexit_find:
    cmp x26, #TASK_COUNT
    b.ne .Lexit_check
    mov x26, #0
.Lexit_check:
    cmp x26, x20
    b.eq .Lexit_halt
    mov x27, #CTX_BYTES
    mul x27, x26, x27
    LEA x28, task0_context
    add x27, x28, x27
    ldr x22, [x27, #CTX_STATE]
    cmp x22, #1
    b.eq .Lexit_found
    add x26, x26, #1
    b .Lexit_find
.Lexit_found:
    ldr x28, [x21, #CTX_TTBR]      // old address space
    ldr x22, [x27, #CTX_TTBR]      // next address space
    LEA x21, current_task
    str x26, [x21]
    dsb ishst
    msr ttbr0_el1, x22
    tlbi vmalle1
    dsb sy
    isb
    mov x0, x28
    bl kernel_process_exit
    mov x0, x26
    b scheduler_activate
.Lexit_halt:
    b k_halt
.size scheduler_exit, .-scheduler_exit

/* Clone the live frame and FPSIMD state into a free slot. */
.global k_scheduler_fork
.type k_scheduler_fork, @function
k_scheduler_fork:
    SAVE_CALLEE_REGS
    mov x19, x0
    mov x20, #0
.Lfork_find:
    cmp x20, #TASK_COUNT
    b.eq .Lfork_fail
    mov x21, #CTX_BYTES
    mul x21, x20, x21
    LEA x22, task0_context
    add x21, x22, x21
    ldr x22, [x21, #CTX_STATE]
    cmp x22, #0
    b.eq .Lfork_found
    add x20, x20, #1
    b .Lfork_find
.Lfork_found:
    mov x24, x20                    // child index
    mov x25, x21                    // child context
    mov x26, x1                     // child TTBR
    LEA x27, current_task
    ldr x27, [x27]                  // parent index
    SAVE_FRAME x19, x25
    str xzr, [x25, #0]
    str xzr, [x25, #FRAME_RETURN]
    str x26, [x25, #CTX_TTBR]
    mov x20, #1
    str x20, [x25, #CTX_STATE]
    add x20, x27, #1
    str x20, [x25, #CTX_PARENT]
    str xzr, [x25, #CTX_EXIT]
    str xzr, [x25, #CTX_WAIT_PID]
    str xzr, [x25, #CTX_WAIT_STATUS]
    str xzr, [x25, #CTX_WAIT_RESULT]

    mov x20, #FX_BYTES
    mul x21, x27, x20
    LEA x22, task_fx
    add x21, x22, x21               // parent FX
    mul x23, x24, x20
    add x23, x22, x23               // child FX
    mov x20, #66
.Lfork_fx_copy:
    ldr x22, [x21], #8
    str x22, [x23], #8
    subs x20, x20, #1
    b.ne .Lfork_fx_copy
    add x0, x24, #1
    b .Lfork_return
.Lfork_fail:
    mov x0, #0
.Lfork_return:
    RESTORE_CALLEE_REGS
    ret
.size k_scheduler_fork, .-k_scheduler_fork

/* Wait for a positive child PID, optionally blocking the parent. */
.global k_scheduler_wait
.type k_scheduler_wait, @function
k_scheduler_wait:
    SAVE_CALLEE_REGS
    mov x19, x0
    mov x24, x1                     // pid
    mov x25, x2                     // status pointer
    mov x26, x3                     // options
    LEA x20, current_task
    ldr x20, [x20]
    cmp x24, #0
    b.le .Lwait_no_child
    cmp x24, #TASK_COUNT
    b.gt .Lwait_no_child
    sub x22, x24, #1
    mov x23, #CTX_BYTES
    mul x23, x22, x23
    LEA x21, task0_context
    add x23, x21, x23               // child context
    mov x21, #CTX_BYTES
    mul x21, x20, x21
    LEA x27, task0_context
    add x21, x27, x21               // parent context
    add x27, x20, #1
    ldr x28, [x23, #CTX_PARENT]
    cmp x28, x27
    b.ne .Lwait_no_child
    ldr x27, [x23, #CTX_STATE]
    cmp x27, #2
    b.eq .Lwait_zombie
    cmp x27, #1
    b.eq .Lwait_running
    cmp x27, #3
    b.eq .Lwait_running
    b .Lwait_no_child
.Lwait_running:
    tst x26, #1
    b.ne .Lwait_nohang

    mov x27, x20                    // preserve parent index across SAVE_FRAME
    mov x28, x21                    // preserve parent context
    SAVE_FRAME x19, x28
    mrs x20, ttbr0_el1
    ldr x21, =ADDR_MASK
    and x20, x20, x21
    str x20, [x28, #CTX_TTBR]
    str x24, [x28, #CTX_WAIT_PID]
    str x25, [x28, #CTX_WAIT_STATUS]
    str xzr, [x28, #CTX_WAIT_RESULT]
    mov x20, #3
    str x20, [x28, #CTX_STATE]

    add x20, x27, #1
.Lwait_find:
    cmp x20, #TASK_COUNT
    b.ne .Lwait_check
    mov x20, #0
.Lwait_check:
    cmp x20, x27
    b.eq .Lwait_no_next
    mov x21, #CTX_BYTES
    mul x21, x20, x21
    LEA x22, task0_context
    add x21, x22, x21
    ldr x22, [x21, #CTX_STATE]
    cmp x22, #1
    b.eq .Lwait_found
    add x20, x20, #1
    b .Lwait_find
.Lwait_found:
    mov x0, x20
    b scheduler_activate
.Lwait_no_next:
    mov x20, #1
    str x20, [x28, #CTX_STATE]
    str xzr, [x28, #CTX_WAIT_PID]
    str xzr, [x28, #CTX_WAIT_STATUS]
    str xzr, [x28, #CTX_WAIT_RESULT]
    mov x0, #-11
    b .Lwait_return
.Lwait_zombie:
    ldr x20, [x23, #CTX_EXIT]
    lsl x20, x20, #8
    cmp x25, #0
    b.eq .Lwait_zombie_status_done
    str w20, [x25]
.Lwait_zombie_status_done:
    str xzr, [x23, #CTX_STATE]
    mov x0, x24
    b .Lwait_return
.Lwait_nohang:
    mov x0, #0
    b .Lwait_return
.Lwait_no_child:
    mov x0, #-10
.Lwait_return:
    RESTORE_CALLEE_REGS
    ret
.size k_scheduler_wait, .-k_scheduler_wait

/* Replace the current return frame and address space after exec. */
.global k_scheduler_exec
.type k_scheduler_exec, @function
k_scheduler_exec:
    SAVE_CALLEE_REGS
    mov x19, x0
    str x1, [x19, #FRAME_ELR]
    str x2, [x19, #FRAME_SP]
    str xzr, [x19, #FRAME_SPSR]
    str xzr, [x19, #FRAME_RETURN]
    str xzr, [x19, #FRAME_TLS]
    msr tpidr_el0, xzr
    dsb ishst
    msr ttbr0_el1, x3
    tlbi vmalle1
    dsb sy
    isb
    LEA x20, current_task
    ldr x20, [x20]
    mov x21, #CTX_BYTES
    mul x21, x20, x21
    LEA x22, task0_context
    add x21, x22, x21
    str x3, [x21, #CTX_TTBR]
    mov x0, #0
    RESTORE_CALLEE_REGS
    ret
.size k_scheduler_exec, .-k_scheduler_exec

.global k_scheduler_current
.type k_scheduler_current, @function
k_scheduler_current:
    LEA x0, current_task
    ldr x0, [x0]
    add x0, x0, #1
    ret
.size k_scheduler_current, .-k_scheduler_current

/* Activate a context. This routine does not return to its caller. */
.type scheduler_activate, @function
scheduler_activate:
    mov x25, x0                     // selected index
    mov x24, #CTX_BYTES
    mul x24, x25, x24
    LEA x26, task0_context
    add x24, x26, x24               // selected context
    LEA x19, current_frame
    LEA x20, current_task
    str x25, [x20]
    mov x20, #1
    str x20, [x24, #CTX_STATE]
    ldr x20, [x24, #CTX_TTBR]
    dsb ishst
    msr ttbr0_el1, x20
    tlbi vmalle1
    dsb sy
    isb

    ldr x27, [x24, #CTX_WAIT_STATUS]
    cmp x27, #0
    b.eq .Lactivate_no_wait_write
    ldr x28, [x24, #CTX_WAIT_RESULT]
    str w28, [x27]
.Lactivate_no_wait_write:
    str xzr, [x24, #CTX_WAIT_STATUS]
    str xzr, [x24, #CTX_WAIT_RESULT]
    str xzr, [x24, #CTX_WAIT_PID]
    SAVE_FRAME x24, x19
    LEA x20, irq_active
    ldr x20, [x20]
    cmp x20, #0
    b.eq .Lactivate_no_eoi
    bl gic_eoi
    LEA x20, irq_active
    str xzr, [x20]
.Lactivate_no_eoi:
    b restore_current
.size scheduler_activate, .-scheduler_activate

.section .bss
.balign 16
.global current_frame
current_frame:
    .skip FRAME_BYTES
.balign 16
task0_context:
    .skip CTX_BYTES
task1_context:
    .skip (TASK_COUNT - 1) * CTX_BYTES
current_task:
    .skip 8
irq_active:
    .skip 8
.global irq_id
irq_id:
    .skip 8
.balign 16
task_fx:
    .skip TASK_COUNT * FX_BYTES

.section .note.GNU-stack,"",@progbits
