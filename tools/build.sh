#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BLOOD=${BLOOD:-blood}
OUT="$ROOT/build"
mkdir -p "$OUT"

# The kernel uses the compiler's bare executable link path and its Ffi.none inputs.
(cd "$ROOT" && "$BLOOD" build kernel.main --target none-x64 -o "$OUT/kernel.elf")

# Userspace is linked as a fixed-address ELF for the kernel loader. IR export keeps the build
# independent of the host's static-archive tools; the same emitted units are used by the kernel.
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

printf 'built %s and %s\n' "$OUT/kernel.elf" "$OUT/init.elf"
