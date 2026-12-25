# blood-os

An x86-64 (`x86_64-unknown-none`) microkernel bring-up written in Blood, with a small assembly
platform layer for port I/O and the boot transition.

## Current state

- `kernel.main` builds as a multiboot ELF through the compiler's bare `none-x64` link path.
- The kernel prints its banner from Blood and exposes `kernel_syscall`, a Blood dispatcher using
  Linux x86-64 syscall numbers (`write = 1`, `exit = 60`, `-ENOSYS` otherwise).
- `userspace.init` is a Blood userspace program with Linux `syscall` wrappers for `write` and
  `exit`. Its fixed-address ELF is built as `build/init.elf` for the kernel loader.
- The current kernel does **not** yet load `init.elf` or enter ring 3. That is the next bring-up
  step, along with a real page allocator, TSS/GDT/IDT setup and a Linux `syscall` MSR entry.

## Build and run

You will need a forked blood compiler from https://github.com/theoparis/blood/tree/staging. 

```sh
BLOOD=/path/to/blood tools/build.sh
tools/run.sh
```

The build uses `blood build --target none-x64` for the kernel and `--emit ir` plus `ld.lld` for the
fixed-address userspace ELF. QEMU is expected on `PATH`.

## Layout

- `kernel/src/`: Blood kernel entry and syscall policy.
- `kernel/hal.S`, `kernel/boot.S`: x86 port I/O, boot stack and interim runtime shims.
- `userspace/src/`: Blood init program.
- `userspace/user_runtime.S`, `user_start.S`, `user.ld`: Linux syscall wrappers and ELF layout.
- `tools/`: repeatable build and QEMU commands.

## Bring-up order

1. Load the ELF64 `PT_LOAD` segments of `init.elf` at its linked addresses and zero `PT_LOAD`
   BSS tails.
2. Install a TSS, user GDT descriptors and an IDT; enter ring 3 with a userspace stack.
3. Enable `syscall` (`EFER.SCE`, `IA32_STAR`, `IA32_LSTAR`, `IA32_FMASK`) and dispatch to the
   Blood `kernel_syscall` implementation.
4. Replace interim runtime shims with kernel-owned allocation, memory mapping and process state.

## Related Work

- [Support inline ASM to remove the need for separate asm files](https://github.com/anomalyco/blood/issues/3312)
- [Properly support bare metal targets](https://github.com/anomalyco/blood/issues/3502)


