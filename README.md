# blood-os

An x86-64 (`x86_64-unknown-none`) microkernel bring-up written in Blood, with a small assembly
platform layer for port I/O and the boot transition.

## Current state

- `kernel.main` builds as a multiboot ELF through the compiler's bare `none-x64` link path.
- The Blood syscall dispatcher supports `write`, `exit`/`exit_group`, musl TLS setup through
  `arch_prctl(ARCH_SET_FS)`, and `set_tid_address`. Syscall returns use explicit IRET frames.
- The specified Zig toolchain cross-builds two static x86-64 musl `ET_EXEC` images at `0x1000000`
  and `0x2000000`. The loader gives each task an independent CR3 hierarchy and physical stack pages,
  and constructs the Linux initial stack and auxv required by musl CRT/TLS initialization.
- The PIT scheduler saves and restores GPRs, the CPL 3 frame, FS base and FX state, switches CR3,
  and retires a task on `exit`/`exit_group`. Kernel-mode interrupts do not preempt a live syscall.
- The bitmap PMM allocates and reuses 4 KiB pages. The VMM supports 4 KiB mappings across separate
  2 MiB page-directory regions and propagates user permissions through the page-table hierarchy.

This is still bring-up code, not a complete Linux process manager. The loader currently uses
`physical = virtual` for fixed musl images and reserves the low 48 MiB accordingly; segments are
RWX, and `mmap`/`brk`, dynamic loading, full POSIX syscall coverage, APIC support, page-fault
handling and replacement of interim runtime shims remain open. Kernel execution is non-preemptible
and currently shares the boot kernel stack.

## Build and run

You will need a forked blood compiler from https://github.com/theoparis/blood/tree/staging and the
specified Zig toolchain. Set `BLOOD` and optionally `ZIG` if they are not in the default locations.

```sh
BLOOD=/path/to/blood \
ZIG=/path/to/zig-aarch64-macos-0.18.0-dev.2015+515fccac4/zig \
tools/build.sh
tools/run.sh
```

The build uses `blood build --target none-x64` for the kernel, `--emit ir` plus `ld.lld` for the
older Blood init artifact, and `zig cc -target x86_64-linux-musl -static` for both musl images.
QEMU is expected on `PATH`.

## Layout

- `kernel/src/`: Blood kernel entry, syscall policy, ELF loader, PMM and VMM.
- `kernel/hal.S`, `kernel/boot.S`: x86 port I/O, boot/IDT/GDT/TSS setup and interim runtime shims.
- `kernel/scheduler.S`: task contexts, CR3 switches, PIT preemption and syscall task retirement.
- `kernel/musl_image.S`: embedded fixed-address musl images.
- `userspace/src/`: older Blood init program.
- `userspace/musl_task.c`: two musl tasks built with different IDs and image bases.
- `userspace/user_runtime.S`, `user_start.S`, `user.ld`: older Blood syscall wrappers and ELF layout.
- `tools/`: repeatable build and QEMU commands.

## Verification

Run the PMM tests with the standard test services enabled, then build and boot:

```sh
env -u BLOOD_STD_STORE blood test kernel/src/memory_tests.blood
BLOOD=/path/to/blood tools/build.sh
tools/run.sh
```

The QEMU serial log starts with:

```text
blood-os microkernel
pmm/vmm ok
musl task 0
```

and contains alternating `musl task 0` and `musl task 1` messages as the PIT preempts between the
isolated tasks. The verification run produced 77 messages from each task and no exceptions before
both exited. A timeout around `tools/run.sh` is expected because the kernel halts after the last
task exits. The boot self-check also maps and verifies the same physical page in two different
2 MiB regions.

## Related Work

- [Support inline ASM to remove the need for separate asm files](https://github.com/anomalyco/blood/issues/3312)
- [Properly support bare metal targets](https://github.com/anomalyco/blood/issues/3502)


