# blood-os

An x86-64 (`x86_64-unknown-none`) microkernel bring-up written in Blood, with a small assembly
platform layer for port I/O and the boot transition.

## Current state

- `kernel.main` builds as a multiboot ELF through the compiler's bare `none-x64` link path.
- The kernel prints its banner from Blood and exposes `kernel_syscall`, a Blood dispatcher using
  Linux x86-64 syscall numbers (`write = 1`, `exit = 60`, `-ENOSYS` otherwise).
- `userspace.init` is a Blood userspace program with Linux `syscall` wrappers for `write` and
  `exit`. Its fixed-address ELF is built as `build/init.elf` for the kernel loader.
- The loader validates the embedded ELF64 image, copies its `PT_LOAD` segments, zeroes BSS tails,
  maps user pages and a stack, and enters ring 3 through the TSS/GDT/IDT setup.
- The bitmap PMM allocates and reuses 4 KiB pages. The VMM supports 4 KiB mappings across separate
  2 MiB page-directory regions and propagates user permissions through the page-table hierarchy.
- The PIT/IDT timer path calls `kernel_timer_tick`; the initial userspace syscall path supports
  `write` and `exit` and returns through 64-bit `sysret`.

This is still bring-up code, not a Linux-compatible process manager. Remaining work includes a
scheduler and preemption policy, APIC support, more syscalls and process state, page-fault handling,
and replacing the interim freestanding runtime shims.

## Build and run

You will need a forked blood compiler from https://github.com/theoparis/blood/tree/staging. 

```sh
BLOOD=/path/to/blood tools/build.sh
tools/run.sh
```

The build uses `blood build --target none-x64` for the kernel and `--emit ir` plus `ld.lld` for the
fixed-address userspace ELF. QEMU is expected on `PATH`.

## Layout

- `kernel/src/`: Blood kernel entry, syscall policy, ELF loader, PMM and VMM.
- `kernel/hal.S`, `kernel/boot.S`: x86 port I/O, boot/IDT/GDT/TSS setup and interim runtime shims.
- `userspace/src/`: Blood init program.
- `userspace/user_runtime.S`, `user_start.S`, `user.ld`: Linux syscall wrappers and ELF layout.
- `tools/`: repeatable build and QEMU commands.

## Verification

Run the PMM tests with the standard test services enabled, then build and boot:

```sh
env -u BLOOD_STD_STORE blood test kernel/src/memory_tests.blood
BLOOD=/path/to/blood tools/build.sh
tools/run.sh
```

The QEMU serial output for the current bring-up is:

```text
blood-os microkernel
pmm/vmm ok
hello from blood userspace
```

The kernel halts after the userspace `exit` syscall, so a timeout around `tools/run.sh` is expected.
The boot self-check also maps and verifies the same physical page in two different 2 MiB regions.

## Related Work

- [Support inline ASM to remove the need for separate asm files](https://github.com/anomalyco/blood/issues/3312)
- [Properly support bare metal targets](https://github.com/anomalyco/blood/issues/3502)


