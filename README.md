# blood-os

An x86-64 (`x86_64-unknown-none`) and AArch64 (`aarch64-unknown-none`) microkernel bring-up
written in Blood, with small assembly platform layers for each boot transition and machine interface.

## Current state

- `kernel.main` builds for x86-64 through the compiler's bare `none-x64` path and for AArch64 through
  `none-arm64`, with separate `build/` and `build-aarch64/` outputs. The x86 kernel remains a multiboot
  ELF; the arm64 kernel is a raw Linux `Image` for QEMU's `virt` machine.
- The Blood syscall dispatcher supports console and ext2 file I/O, `mmap`/`brk`, `exit`/`exit_group`,
  musl TLS setup, `fork`, and static/dynamic `execve`. x86 uses its native syscall numbers and IRET
  frames; AArch64 normalizes the generic Linux syscall ABI and returns through `ERET`.
- The scheduler supports eight single-threaded task slots. It saves and restores GPRs, the user
  frame, TLS and floating-point state, switches address spaces, and releases a task's pages on exit.
  The AArch64 backend uses the generic timer, GICv2 and FPSIMD register state.
- `wait4` supports positive child PIDs, `WNOHANG`, and 32-bit exit statuses. A blocking wait yields
  the parent and the child's exit wakes it; zombie slots are reusable only after being collected.
- `fork` copies the parent's user pages into an independent address space and clones the live
  syscall frame, so the parent receives the child ID and the child returns zero. This is page
  copying, not copy-on-write.
- `execve` loads static and PIE ELFs for the selected architecture from the root filesystem, including
  `PT_INTERP` when present. It copies up to 32 arguments and 32 environment strings, builds a Linux initial stack and
  auxv (including `AT_BASE` and `AT_ENTRY`), and enters the interpreter or static image as appropriate.
  PIE mains use `0x10000000`, interpreters use `0x20000000`, and subsequent musl library mappings start
  at `0x30000000`; library loading and relocations use the existing VFS and mmap syscalls.
- Boot starts the interactive osh shell and a small Blood demonstration. The demo parent forks once
  for a static Blood child and again for a dynamically linked Blood child. Both children print through
  their respective runtimes and exit, and their address spaces are destroyed before the shell resumes.
- The bitmap PMM allocates and reuses 4 KiB pages. The VMM supports 4 KiB mappings across separate
  2 MiB page-directory regions and propagates user permissions through the page-table hierarchy.

This is still bring-up code, not a complete Linux process manager. Fork/exec user mappings are
limited to the low 1 GiB, descriptor tables and cwd are still kernel-global, and there is no `waitid`,
orphan reaping, general job control, COW, thread support, signal delivery, ASLR, or full POSIX syscall
coverage. Dynamic linking currently targets the included musl rootfs and its default library paths. Segments are RWX. Kernel execution is
non-preemptible and currently shares the boot kernel stack; APIC and page-fault handling also remain open. The AArch64 port currently targets
QEMU `virt` with a PL011 UART, GICv2, the generic timer and legacy virtio-mmio; it is not yet a portable board support package.

## Build and run

You will need the forked Blood compiler from https://github.com/theoparis/blood/tree/staging,
Clang/LLVM (`clang`, `ld.lld`, and `llvm-objcopy`), and QEMU on `PATH`. The first build also uses
Git, CMake, Ninja, and Make to fetch and build the musl/compiler-rt sysroot and osh. Zig is not
required. Set `BLOOD` if the compiler is not on `PATH`; `MUSL_SYSROOT` can override the default
`$HOME/.local/<arch>-musl` location. The default architecture is x86-64; select AArch64 with
`ARCH=aarch64` (or `ARCH=arm64`).

```sh
# x86-64: build/ and the existing microvm configuration
BLOOD=/path/to/blood tools/build.sh
tools/run.sh

# AArch64: build-aarch64/ and QEMU virt with GICv2
BLOOD=/path/to/blood ARCH=aarch64 tools/build.sh
ARCH=aarch64 tools/run.sh
```

Each build uses the corresponding bare compiler target for the kernel, `--emit ir` plus Clang and
`ld.lld` for the static Blood demo binaries, and the matching `*-linux-musl` target for musl and osh.
The dynamic Blood child is emitted as musl-target IR and linked through its bootstrap script with
musl's CRT and shared libc. The build then creates an architecture-specific ext2 root image and
embeds the required images in the kernel. The two output directories and musl sysroots are independent.

## Layout

- `kernel/src/`: Blood kernel entry, syscall policy, process creation, ELF loader, PMM and VMM.
- `kernel/hal.S`, `kernel/boot.S`: x86 port I/O, boot/IDT/GDT/TSS setup and interim runtime shims.
- `kernel/arm64/`: AArch64 Linux Image boot, PL011/GIC/timer HAL, page tables and scheduler.
- `kernel/scheduler.S`: x86 task contexts, fork/exec return frames, CR3 switches and task retirement.
- `userspace/src/`: Blood fork demo parent.
- `userspace/exec/`: static Blood exec demo child package.
- `userspace/dynamic/`: dynamically linked Blood exec demo child package.
- `userspace/user_runtime.S`, `user_start.S`, `user_exec_start.S`, `user.ld`: freestanding x86 Blood
  syscall wrappers, entry points and ELF layout.
- `userspace/arm64/`: AArch64 generic-Linux syscall wrappers and entry points.
- `userspace/musl_task.c`: fixed-address musl scheduler witness source retained by the build.
- `tools/`: repeatable build and QEMU commands.

## Verification

Run the PMM tests with the standard test services enabled, then build and boot:

```sh
env -u BLOOD_STD_STORE blood test kernel/src/memory_tests.blood
BLOOD=/path/to/blood tools/build.sh
timeout 5s tools/run.sh

BLOOD=/path/to/blood ARCH=aarch64 tools/build.sh
timeout 5s env ARCH=aarch64 tools/run.sh
```

The QEMU serial log includes loader diagnostics followed by these demonstration messages:

```text
fork demo: parent
fork demo: parent continued
fork demo: dynamic parent continued
fork demo: exec child
fork demo: dynamic exec child
blood-os>
```

The parent continuation messages prove that it resumed after both calls to `fork`. The static and
dynamic child messages prove that each child returned through `execve`; the dynamic child additionally
executes musl's interpreter, loads shared libc, performs relocations, and calls libc before exiting.
The shell prompt shows that all demo tasks exited and their address spaces were released without
resetting the machine. A timeout status from `timeout`
is expected because the interactive shell keeps running. The boot self-check also maps and verifies
the same physical page in two different 2 MiB regions.

To verify a shell-spawned dynamic executable and blocking `wait4`, run:

```sh
(sleep 2; printf '/bin/dynamic-exec-demo\n'; sleep 5) | timeout 10s tools/run.sh
(sleep 2; printf '/bin/dynamic-exec-demo\n'; sleep 5) | timeout 10s env ARCH=aarch64 tools/run.sh
```

Each command must print `fork demo: dynamic exec child` before the next `blood-os>` prompt. This checks
the shell's own argv/environment, interpreter and libc loading, child exit, and parent wakeup.

## Related Work

- [Support inline ASM to remove the need for separate asm files](https://github.com/anomalyco/blood/issues/3312)
- [Properly support bare metal targets](https://github.com/anomalyco/blood/issues/3502)
