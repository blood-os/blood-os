#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BLOOD=${BLOOD:-blood}
OUT="$ROOT/build"
MUSL_SYSROOT=${MUSL_SYSROOT:-"$HOME/.local/x86_64-musl"}
MUSL_SRC="$OUT/musl-src"
MUSL_SHARED_BUILD="$OUT/musl-shared-build"
LLVM_SRC="$OUT/llvm-src"
RT_BUILD="$OUT/rt-build"
OSH_SRC="$OUT/osh-blood"
OSH_IR="$OUT/osh-ir"
DYNAMIC_IR="$OUT/user-dynamic-ir"
MUSL_CC_WRAPPER="$OUT/musl-cc"
SYSROOT="$OUT/sysroot"
mkdir -p "$OUT"

# Build the static Blood fork parent and exec child before the kernel and root filesystem.
rm -rf "$OUT/user-ir" "$OUT/user-exec-ir" "$OUT/user-obj" "$OUT/user-exec-obj"
mkdir -p "$OUT/user-obj" "$OUT/user-exec-obj"
(cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build userspace.main --target none-x64 --emit ir -o "$OUT/user-ir")
(cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build userspace_exec.main --target none-x64 --emit ir -o "$OUT/user-exec-ir")
for f in "$OUT/user-ir"/[0-9]*.ll; do
    clang --target=x86_64-unknown-none -ffreestanding -fno-pic -mno-red-zone \
        -mgeneral-regs-only -O2 -c "$f" -o "$OUT/user-obj/$(basename "${f%.ll}").o"
done
for f in "$OUT/user-exec-ir"/[0-9]*.ll; do
    clang --target=x86_64-unknown-none -ffreestanding -fno-pic -mno-red-zone \
        -mgeneral-regs-only -O2 -c "$f" -o "$OUT/user-exec-obj/$(basename "${f%.ll}").o"
done
for objdir in "$OUT/user-obj" "$OUT/user-exec-obj"; do
    clang --target=x86_64-unknown-none -ffreestanding -fno-pic -mno-red-zone \
        -mgeneral-regs-only -O2 -c "$ROOT/userspace/user_runtime.S" -o "$objdir/user_runtime.o"
done
clang --target=x86_64-unknown-none -ffreestanding -fno-pic -mno-red-zone \
    -mgeneral-regs-only -O2 -c "$ROOT/userspace/user_start.S" -o "$OUT/user-obj/user_start.o"
clang --target=x86_64-unknown-none -ffreestanding -fno-pic -mno-red-zone \
    -mgeneral-regs-only -O2 -c "$ROOT/userspace/user_exec_start.S" -o "$OUT/user-exec-obj/user_start.o"
ld.lld -T "$ROOT/userspace/user.ld" --gc-sections -o "$OUT/init.elf" "$OUT/user-obj"/*.o
ld.lld -T "$ROOT/userspace/user.ld" --gc-sections -o "$OUT/exec.elf" "$OUT/user-exec-obj"/*.o

if [ ! -f "$MUSL_SRC/configure" ]; then
    rm -rf "$MUSL_SRC"
    git clone --depth=1 --filter=blob:none -b master https://github.com/theoparis/musl "$MUSL_SRC"
fi

# Configure shared musl early so its generated headers are available to compiler-rt on a fresh host.
if [ ! -f "$MUSL_SYSROOT/lib/libc.so" ]; then
    mkdir -p "$MUSL_SHARED_BUILD"
    if [ ! -f "$MUSL_SHARED_BUILD/config.mak" ]; then
        (cd "$MUSL_SHARED_BUILD" && CC="clang --target=x86_64-linux-musl" \
            "$MUSL_SRC/configure" --prefix="$MUSL_SYSROOT")
    fi
    make -C "$MUSL_SHARED_BUILD" obj/include/bits/alltypes.h obj/include/bits/syscall.h
fi
MUSL_CRT_FLAGS="-isystem $MUSL_SYSROOT/include"
if [ -d "$MUSL_SHARED_BUILD/obj/include" ]; then
    MUSL_CRT_FLAGS="-isystem $MUSL_SHARED_BUILD/obj/include -isystem $MUSL_SRC/arch/x86_64 -isystem $MUSL_SRC/arch/generic -isystem $MUSL_SRC/include $MUSL_CRT_FLAGS"
fi

if [ ! -d "$MUSL_SYSROOT/lib/linux" ]; then
    if [ ! -d "$LLVM_SRC" ]; then
        git clone --depth 1 --filter=blob:none --sparse https://github.com/llvm/llvm-project "$LLVM_SRC"
    fi
    (cd "$LLVM_SRC" && git sparse-checkout set runtimes compiler-rt cmake llvm/cmake)

    cmake -S "$LLVM_SRC/runtimes" -B "$RT_BUILD" -G Ninja \
        -DLLVM_ENABLE_RUNTIMES="compiler-rt" \
        -DCMAKE_SYSTEM_NAME=Linux \
        -DCMAKE_SYSTEM_PROCESSOR=x86_64 \
        -DCMAKE_C_COMPILER=clang \
        -DCMAKE_ASM_COMPILER=clang \
        -DCMAKE_C_COMPILER_TARGET=x86_64-linux-musl \
        -DCMAKE_ASM_COMPILER_TARGET=x86_64-linux-musl \
        -DCMAKE_C_FLAGS="$MUSL_CRT_FLAGS" \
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
        -DCMAKE_INSTALL_PREFIX="$MUSL_SYSROOT"

    ninja -C "$RT_BUILD" builtins crt install-builtins install-crt
fi

# Shared musl supplies the shell's PT_INTERP and libc.so in the sysroot.
if [ ! -f "$MUSL_SYSROOT/lib/libc.so" ]; then
    make -C "$MUSL_SHARED_BUILD" -j"$(nproc)" \
        LIBCC="$MUSL_SYSROOT/lib/linux/libclang_rt.builtins-x86_64.a"
    make -C "$MUSL_SHARED_BUILD" install \
        LIBCC="$MUSL_SYSROOT/lib/linux/libclang_rt.builtins-x86_64.a" \
        syslibdir="$MUSL_SYSROOT/lib"
fi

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

# Build osh-blood for x86-64 with generic instructions so it also runs on QEMU's microvm CPU.
# Blood 0.0.24 only links musl executables statically, so use its IR bootstrap and link dynamically
# with clang against the shared musl sysroot instead.
if [ ! -f "$OSH_SRC/workspace.blood" ]; then
    rm -rf "$OSH_SRC"
    git clone --depth=1 https://github.com/oneshell-sh/osh-blood.git "$OSH_SRC"
fi
if [ ! -f "$OSH_IR/MANIFEST.txt" ] || grep -Eq -- '-march=(native|x86-64-v[234])' "$OSH_IR/MANIFEST.txt"; then
    rm -rf "$OSH_IR"
    (
        cd "$OSH_SRC"
        export BLOOD_TOOLCHAIN=local BLOOD_MUSL_SYSROOT="$MUSL_SYSROOT" BLOOD_CPU=generic
        env -u BLOOD_STD_STORE "$BLOOD" pkg update
        env -u BLOOD_STD_STORE "$BLOOD" pkg fetch
        env -u BLOOD_STD_STORE "$BLOOD" build --release \
            --target x86_64-unknown-linux-musl --emit ir osh_cli.main -o "$OSH_IR"
    )
fi

cat > "$MUSL_CC_WRAPPER" <<EOF
#!/bin/sh
CLANG_RESOURCE=\$(clang --print-resource-dir)
exec clang --target=x86_64-linux-musl \\
    --sysroot="$MUSL_SYSROOT" \\
    -isystem "$MUSL_SYSROOT/include" \\
    -isystem "\$CLANG_RESOURCE/include" \\
    -L"$MUSL_SYSROOT/lib" \\
    -resource-dir="$MUSL_SYSROOT" \\
    --rtlib=compiler-rt --unwindlib=none -fuse-ld=lld "\$@"
EOF
chmod +x "$MUSL_CC_WRAPPER"

# Link the dynamic Blood demo through musl's CRT and PT_INTERP, using the same IR bootstrap as osh.
rm -rf "$DYNAMIC_IR"
(
    cd "$ROOT"
    export BLOOD_TOOLCHAIN=local BLOOD_MUSL_SYSROOT="$MUSL_SYSROOT" BLOOD_CPU=generic
    env -u BLOOD_STD_STORE "$BLOOD" build --release \
        --target x86_64-unknown-linux-musl --emit ir userspace_dynamic.main -o "$DYNAMIC_IR"
)
(cd "$DYNAMIC_IR" && CC="$MUSL_CC_WRAPPER" JOBS="$(nproc)" sh ./bootstrap.sh)

if [ ! -x "$OSH_IR/blood0" ]; then
    (cd "$OSH_IR" && CC="$MUSL_CC_WRAPPER" JOBS="$(nproc)" sh ./bootstrap.sh)
fi

rm -rf "$SYSROOT"
mkdir -p "$SYSROOT/usr/bin" "$SYSROOT/lib" "$SYSROOT/bin" "$SYSROOT/etc" "$SYSROOT/root" "$SYSROOT/tmp"
cp "$OUT/init.elf" "$SYSROOT/bin/fork-demo"
cp "$OUT/exec.elf" "$SYSROOT/bin/exec-demo"
cp "$DYNAMIC_IR/blood0" "$SYSROOT/bin/dynamic-exec-demo"
cp "$OSH_IR/blood0" "$SYSROOT/usr/bin/bash"
# musl's ld-musl-x86_64.so.1 is a symlink to libc.so; copy the actual file for both names.
cp "$MUSL_SYSROOT/lib/libc.so" "$SYSROOT/lib/ld-musl-x86_64.so.1"
cp "$MUSL_SYSROOT/lib/libc.so" "$SYSROOT/lib/libc.so"
ln -s usr/bin/bash "$SYSROOT/bin/bash"
printf 'root=/root\n' > "$SYSROOT/etc/passwd"
printf 'PATH=/usr/bin:/bin\n' > "$SYSROOT/etc/profile"
tar -C "$SYSROOT" --zstd -cf "$OUT/sysroot.tar.zst" .

# Use the repository's Blood tool to turn the sysroot archive into the ext2 virtio-blk image.
(cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build mkrootfs.main -o "$OUT/mkrootfs")
rm -f "$OUT/rootfs.ext2" "$OUT/rootfs.tar"
"$OUT/mkrootfs" "$OUT/sysroot.tar.zst" "$OUT/rootfs.ext2" "$OUT/rootfs.tar"

# The kernel uses the compiler's bare executable link path and its Ffi.none inputs.
(cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build kernel.main --target none-x64 -o "$OUT/kernel.elf")
llvm-objcopy -O elf32-i386 "$OUT/kernel.elf" "$OUT/kernel.elf"

printf 'built %s, %s and %s\n' "$OUT/kernel.elf" "$OUT/init.elf" "$OUT/rootfs.ext2"
