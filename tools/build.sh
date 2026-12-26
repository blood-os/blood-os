#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BLOOD=${BLOOD:-blood}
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

MUSL_SYSROOT="$HOME/.local/x86_64-musl"
if [ ! -d "$MUSL_SYSROOT" ]; then
    # musl servers are ass :(
    git clone --depth=1 --filter blob:none -b master https://github.com/theoparis/musl /tmp/musl || true
    cd /tmp/musl
    CC="clang --target=x86_64-linux-musl" ./configure --prefix="$HOME/.local/x86_64-musl" --disable-shared
    make -j$(nproc) && make install
    cd -
    rm -rf /tmp/musl
fi

if [ ! -d "$HOME/.local/x86_64-musl/lib/linux" ]; then
    git clone --depth 1 --filter=blob:none --sparse https://github.com/llvm/llvm-project /tmp/llvm-rt
    cd /tmp/llvm-rt
    git sparse-checkout set runtimes compiler-rt cmake llvm/cmake

    cmake -S runtimes -B /tmp/rt-build -G Ninja \
        -DLLVM_ENABLE_RUNTIMES="compiler-rt" \
        -DCMAKE_SYSTEM_NAME=Linux \
        -DCMAKE_SYSTEM_PROCESSOR=x86_64 \
        -DCMAKE_C_COMPILER=clang \
        -DCMAKE_ASM_COMPILER=clang \
        -DCMAKE_C_COMPILER_TARGET=x86_64-linux-musl \
        -DCMAKE_ASM_COMPILER_TARGET=x86_64-linux-musl \
        -DCMAKE_C_FLAGS="-isystem $HOME/.local/x86_64-musl/include" \
        -DCMAKE_TRY_COMPILE_TARGET_TYPE=STATIC_LIBRARY \
        -DLLVM_INCLUDE_TESTS=OFF \
        -DCOMPILER_RT_INCLUDE_TESTS=OFF \
        -DCOMPILER_RT_BUILD_BUILTINS=ON \
        -DCOMPILER_RT_BUILD_CRT=ON \
        -DCOMPILER_RT_BUILD_SANITIZERS=OFF \
        -DCOMPILER_RT_BUILD_XRAY=OFF \
        -DCOMPILER_RT_BUILD_LIBFUZZER=OFF \
        -DCOMPILER_RT_BUILD_PROFILE=OFF \
        -DCOMPILER_RT_BUILD_MEMPROF=OFF \
        -DCOMPILER_RT_BUILD_ORC=OFF \
        -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON \
        -DCMAKE_INSTALL_PREFIX="$HOME/.local/x86_64-musl"

    ninja -C /tmp/rt-build builtins crt install-builtins install-crt
fi

MUSL_SYSROOT=${MUSL_SYSROOT:-"$HOME/.local/x86_64-musl"}

clang -target x86_64-linux-musl \
    --sysroot="$MUSL_SYSROOT" \
    -isystem "$MUSL_SYSROOT/include" \
    -L"$MUSL_SYSROOT/lib" \
    -resource-dir="$MUSL_SYSROOT" \
    --rtlib=compiler-rt --unwindlib=none -fuse-ld=lld \
    -static -O2 -s -DTASK_ID=0 \
    -Wl,--image-base=16777216 "$ROOT/userspace/musl_task.c" -o "$OUT/musl0.elf"

clang -target x86_64-linux-musl \
    --sysroot="$MUSL_SYSROOT" \
    -isystem "$MUSL_SYSROOT/include" \
    -L"$MUSL_SYSROOT/lib" \
    -resource-dir="$MUSL_SYSROOT" \
    --rtlib=compiler-rt --unwindlib=none -fuse-ld=lld \
    -static -O2 -s -DTASK_ID=1 \
    -Wl,--image-base=33554432 "$ROOT/userspace/musl_task.c" -o "$OUT/musl1.elf"

# The kernel uses the compiler's bare executable link path and its Ffi.none inputs.
(cd "$ROOT" && "$BLOOD" build kernel.main --target none-x64 -o "$OUT/kernel.elf")
llvm-objcopy -O elf32-i386 build/kernel.elf build/kernel.elf

printf 'built %s and %s\n' "$OUT/kernel.elf" "$OUT/init.elf"
