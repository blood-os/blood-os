#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BLOOD=${BLOOD:-blood}
ZIG=${ZIG:-"$HOME/Downloads/zig-aarch64-macos-0.18.0-dev.2015+515fccac4/zig"}
OUT="$ROOT/build"
mkdir -p "$OUT"

# Build userspace first: the kernel embeds this fixed-address ELF with `.incbin`.
rm -rf "$OUT/user-ir" "$OUT/user-obj"
mkdir -p "$OUT/user-obj"
(cd "$ROOT" && "$BLOOD" build userspace.main --target none-x64 --emit ir -o "$OUT/user-ir")
for f in "$OUT/user-ir"/[0-9]*.ll; do
    clang --target=x86_64-unknown-none -ffreestanding -fno-pic -mno-red-zone \
        -mgeneral-regs-only -O2 -c "$f" -o "$OUT/user-obj/$(basename "${f%.ll}").o"
done
clang --target=x86_64-unknown-none -ffreestanding -fno-pic -mno-red-zone \
    -mgeneral-regs-only -O2 -c "$ROOT/userspace/user_runtime.S" -o "$OUT/user-obj/user_runtime.o"
clang --target=x86_64-unknown-none -ffreestanding -fno-pic -mno-red-zone \
    -mgeneral-regs-only -O2 -c "$ROOT/userspace/user_start.S" -o "$OUT/user-obj/user_start.o"
ld.lld -T "$ROOT/userspace/user.ld" --gc-sections -o "$OUT/init.elf" "$OUT/user-obj"/*.o

# Zig supplies the musl libc, CRT objects and static x86-64 link. Distinct image bases let the
# scheduler run two non-PIE musl tasks in separate bring-up address spaces.
"$ZIG" cc -target x86_64-linux-musl -static -O2 -s -DTASK_ID=0 \
    -Wl,--image-base=16777216 "$ROOT/userspace/musl_task.c" -o "$OUT/musl0.elf"
"$ZIG" cc -target x86_64-linux-musl -static -O2 -s -DTASK_ID=1 \
    -Wl,--image-base=33554432 "$ROOT/userspace/musl_task.c" -o "$OUT/musl1.elf"

# The kernel uses the compiler's bare executable link path and its Ffi.none inputs.
(cd "$ROOT" && "$BLOOD" build kernel.main --target none-x64 -o "$OUT/kernel.elf")

printf 'built %s and %s\n' "$OUT/kernel.elf" "$OUT/init.elf"
