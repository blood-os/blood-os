#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
BLOOD=${BLOOD:-blood}
ARCH=${ARCH:-x86_64}

case "$ARCH" in
    x86_64|none-x64)
        ARCH=x86_64
        OUT="$ROOT/build"
        BLOOD_BARE_TARGET=none-x64
        CLANG_BARE_TARGET=x86_64-unknown-none
        MUSL_TARGET=x86_64-linux-musl
        MUSL_ARCH=x86_64
        BARE_CFLAGS="-mno-red-zone -mgeneral-regs-only"
        ASM_INCLUDES=""
        USER_RUNTIME="$ROOT/userspace/user_runtime.S"
        USER_START="$ROOT/userspace/user_start.S"
        USER_EXEC_START="$ROOT/userspace/user_exec_start.S"
        KERNEL_MODE=x86
        ;;
    aarch64|arm64|none-arm64)
        ARCH=aarch64
        OUT="$ROOT/build-aarch64"
        BLOOD_BARE_TARGET=none-arm64
        CLANG_BARE_TARGET=aarch64-unknown-none
        MUSL_TARGET=aarch64-linux-musl
        MUSL_ARCH=aarch64
        BARE_CFLAGS="-mgeneral-regs-only"
        ASM_INCLUDES="-I $ROOT/kernel/arm64"
        USER_RUNTIME="$ROOT/userspace/arm64/user_runtime.S"
        USER_START="$ROOT/userspace/arm64/user_start.S"
        USER_EXEC_START="$ROOT/userspace/arm64/user_exec_start.S"
        KERNEL_MODE=arm64
        ;;
    *)
        echo "unsupported ARCH=$ARCH (use x86_64 or aarch64)" >&2
        exit 2
        ;;
esac

MUSL_SYSROOT=${MUSL_SYSROOT:-"$HOME/.local/$MUSL_ARCH-musl"}
MUSL_SRC="$OUT/musl-src"
MUSL_SHARED_BUILD="$OUT/musl-shared-build"
LLVM_SRC="$ROOT/build/llvm-src"
RT_BUILD="$OUT/rt-build"
OSH_SRC="$OUT/osh-blood"
OSH_REV=63b255de367b50f7054dd07dca062507adf101e3
OSH_IR="$OUT/osh-ir"
DYNAMIC_IR="$OUT/user-dynamic-ir"
MUSL_CC_WRAPPER="$OUT/musl-cc"
SYSROOT="$OUT/sysroot"
mkdir -p "$OUT"

# Build the static Blood fork parent and exec child before the kernel and root filesystem.
rm -rf "$OUT/user-ir" "$OUT/user-exec-ir" "$OUT/user-obj" "$OUT/user-exec-obj"
mkdir -p "$OUT/user-obj" "$OUT/user-exec-obj"
(cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build userspace.main --target "$BLOOD_BARE_TARGET" --emit ir -o "$OUT/user-ir")
(cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build userspace_exec.main --target "$BLOOD_BARE_TARGET" --emit ir -o "$OUT/user-exec-ir")
for f in "$OUT/user-ir"/[0-9]*.ll; do
    clang --target="$CLANG_BARE_TARGET" -ffreestanding -fno-pic $BARE_CFLAGS $ASM_INCLUDES \
        -O2 -c "$f" -o "$OUT/user-obj/$(basename "${f%.ll}").o"
done
for f in "$OUT/user-exec-ir"/[0-9]*.ll; do
    clang --target="$CLANG_BARE_TARGET" -ffreestanding -fno-pic $BARE_CFLAGS $ASM_INCLUDES \
        -O2 -c "$f" -o "$OUT/user-exec-obj/$(basename "${f%.ll}").o"
done
for objdir in "$OUT/user-obj" "$OUT/user-exec-obj"; do
    clang --target="$CLANG_BARE_TARGET" -ffreestanding -fno-pic $BARE_CFLAGS $ASM_INCLUDES \
        -O2 -c "$USER_RUNTIME" -o "$objdir/user_runtime.o"
done
clang --target="$CLANG_BARE_TARGET" -ffreestanding -fno-pic $BARE_CFLAGS $ASM_INCLUDES \
    -O2 -c "$USER_START" -o "$OUT/user-obj/user_start.o"
clang --target="$CLANG_BARE_TARGET" -ffreestanding -fno-pic $BARE_CFLAGS $ASM_INCLUDES \
    -O2 -c "$USER_EXEC_START" -o "$OUT/user-exec-obj/user_start.o"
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
        (cd "$MUSL_SHARED_BUILD" && CC="clang --target=$MUSL_TARGET" \
            "$MUSL_SRC/configure" --prefix="$MUSL_SYSROOT")
    fi
    make -C "$MUSL_SHARED_BUILD" obj/include/bits/alltypes.h obj/include/bits/syscall.h
fi
CLANG_RESOURCE=$(clang --print-resource-dir)
# Do not let compiler-rt's __has_include probes pick up the host's glibc headers.
MUSL_CRT_FLAGS="-nostdinc -isystem $CLANG_RESOURCE/include -isystem $MUSL_SYSROOT/include"
if [ -d "$MUSL_SHARED_BUILD/obj/include" ]; then
    MUSL_CRT_FLAGS="-nostdinc -isystem $CLANG_RESOURCE/include -isystem $MUSL_SHARED_BUILD/obj/include -isystem $MUSL_SRC/arch/$MUSL_ARCH -isystem $MUSL_SRC/arch/generic -isystem $MUSL_SRC/include -isystem $MUSL_SYSROOT/include"
fi

if [ ! -d "$MUSL_SYSROOT/lib/linux" ]; then
    if [ ! -d "$LLVM_SRC" ]; then
        git clone --depth 1 --filter=blob:none --sparse https://github.com/llvm/llvm-project "$LLVM_SRC"
    fi
    # AArch64's emupac.cpp needs third-party/siphash; the x86 build did not.
    (cd "$LLVM_SRC" && git sparse-checkout set runtimes compiler-rt cmake llvm/cmake third-party)

    cmake -S "$LLVM_SRC/runtimes" -B "$RT_BUILD" -G Ninja \
        -DLLVM_ENABLE_RUNTIMES="compiler-rt" \
        -DCMAKE_SYSTEM_NAME=Linux \
        -DCMAKE_SYSTEM_PROCESSOR="$MUSL_ARCH" \
        -DCMAKE_C_COMPILER=clang \
        -DCMAKE_CXX_COMPILER=clang++ \
        -DCMAKE_ASM_COMPILER=clang \
        -DCMAKE_C_COMPILER_TARGET="$MUSL_TARGET" \
        -DCMAKE_CXX_COMPILER_TARGET="$MUSL_TARGET" \
        -DCMAKE_ASM_COMPILER_TARGET="$MUSL_TARGET" \
        -DCMAKE_C_FLAGS="$MUSL_CRT_FLAGS" \
        -DCMAKE_CXX_FLAGS="$MUSL_CRT_FLAGS" \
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
        LIBCC="$MUSL_SYSROOT/lib/linux/libclang_rt.builtins-$MUSL_ARCH.a"
    make -C "$MUSL_SHARED_BUILD" install \
        LIBCC="$MUSL_SYSROOT/lib/linux/libclang_rt.builtins-$MUSL_ARCH.a" \
        syslibdir="$MUSL_SYSROOT/lib"
fi

clang -target "$MUSL_TARGET" \
    --sysroot="$MUSL_SYSROOT" \
    -isystem "$MUSL_SYSROOT/include" \
    -L"$MUSL_SYSROOT/lib" \
    -resource-dir="$MUSL_SYSROOT" \
    --rtlib=compiler-rt --unwindlib=none -fuse-ld=lld \
    -static -O2 -s -DTASK_ID=0 \
    -Wl,--image-base=16777216 "$ROOT/userspace/musl_task.c" -o "$OUT/musl0.elf"

clang -target "$MUSL_TARGET" \
    --sysroot="$MUSL_SYSROOT" \
    -isystem "$MUSL_SYSROOT/include" \
    -L"$MUSL_SYSROOT/lib" \
    -resource-dir="$MUSL_SYSROOT" \
    --rtlib=compiler-rt --unwindlib=none -fuse-ld=lld \
    -static -O2 -s -DTASK_ID=1 \
    -Wl,--image-base=33554432 "$ROOT/userspace/musl_task.c" -o "$OUT/musl1.elf"

# Build osh with generic instructions. Blood's IR bootstrap links it dynamically with musl.
if [ ! -f "$OSH_SRC/workspace.blood" ] || [ "$(git -C "$OSH_SRC" rev-parse HEAD 2>/dev/null)" != "$OSH_REV" ]; then
    rm -rf "$OSH_SRC"
    git clone --filter=blob:none --no-checkout https://github.com/oneshell-sh/osh-blood.git "$OSH_SRC"
    git -C "$OSH_SRC" checkout "$OSH_REV"
fi
# Adapt osh-blood to BLOOD_TOOLCHAIN=local: drop unsupported `batches:` and pin .Blood deps by Git rev.
git -C "$OSH_SRC" reset --hard "$OSH_REV"
git -C "$OSH_SRC" clean -fdq
git -C "$OSH_SRC" apply "$ROOT/tools/osh-blood-local.patch"
OSH_REBUILD=0
if [ ! -f "$OSH_IR/MANIFEST.txt" ] || ! grep -q "^target: $MUSL_TARGET$" "$OSH_IR/MANIFEST.txt"; then
    OSH_REBUILD=1
fi
if [ "$ARCH" = x86_64 ] && grep -Eq -- '-march=(native|x86-64-v[234])' "$OSH_IR/MANIFEST.txt" 2>/dev/null; then
    OSH_REBUILD=1
fi
if [ "$OSH_REBUILD" = 1 ]; then
    rm -rf "$OSH_IR"
    (
        cd "$OSH_SRC"
        export BLOOD_TOOLCHAIN=local BLOOD_MUSL_SYSROOT="$MUSL_SYSROOT" BLOOD_CPU=generic
        env -u BLOOD_STD_STORE "$BLOOD" pkg update
        env -u BLOOD_STD_STORE "$BLOOD" pkg fetch
        env -u BLOOD_STD_STORE "$BLOOD" build --release \
            --target "$MUSL_TARGET" --emit ir osh_cli.main -o "$OSH_IR"
    )
fi

cat > "$MUSL_CC_WRAPPER" <<EOF
#!/bin/sh
CLANG_RESOURCE=\$(clang --print-resource-dir)
need_include=0
need_link=1
for arg in "\$@"; do
    case "\$arg" in
        -c|-S|-E) need_link=0 ;;
        *.c|*.cc|*.cpp|*.S) need_include=1 ;;
    esac
done
set -- --target=$MUSL_TARGET --sysroot="$MUSL_SYSROOT" -resource-dir="$MUSL_SYSROOT" "\$@"
if [ "\$need_include" = 1 ]; then
    set -- -isystem "$MUSL_SYSROOT/include" -isystem "\$CLANG_RESOURCE/include" "\$@"
fi
if [ "\$need_link" = 1 ]; then
    set -- -L"$MUSL_SYSROOT/lib" --rtlib=compiler-rt --unwindlib=none -fuse-ld=lld "\$@"
fi
exec clang "\$@"
EOF
chmod +x "$MUSL_CC_WRAPPER"

# Link the dynamic Blood demo through musl's CRT and PT_INTERP.
rm -rf "$DYNAMIC_IR"
(
    cd "$ROOT"
    export BLOOD_TOOLCHAIN=local BLOOD_MUSL_SYSROOT="$MUSL_SYSROOT" BLOOD_CPU=generic
    env -u BLOOD_STD_STORE "$BLOOD" build --release \
        --target "$MUSL_TARGET" --emit ir userspace_dynamic.main -o "$DYNAMIC_IR"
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
# musl's loader is a symlink to libc.so; copy the actual file for both names.
cp "$MUSL_SYSROOT/lib/libc.so" "$SYSROOT/lib/ld-musl-$MUSL_ARCH.so.1"
cp "$MUSL_SYSROOT/lib/libc.so" "$SYSROOT/lib/libc.so"
ln -s usr/bin/bash "$SYSROOT/bin/bash"
printf 'root=/root\n' > "$SYSROOT/etc/passwd"
printf 'PATH=/usr/bin:/bin\n' > "$SYSROOT/etc/profile"
tar -C "$SYSROOT" --zstd -cf "$OUT/sysroot.tar.zst" .

# Use the repository's Blood tool to turn the sysroot archive into the ext2 virtio-blk image.
(cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build mkrootfs.main -o "$OUT/mkrootfs")
rm -f "$OUT/rootfs.ext2" "$OUT/rootfs.tar"
"$OUT/mkrootfs" "$OUT/sysroot.tar.zst" "$OUT/rootfs.ext2" "$OUT/rootfs.tar"

if [ "$KERNEL_MODE" = x86 ]; then
    # Preserve the original x86-64 bare executable link and multiboot conversion.
    (cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build kernel.main --target none-x64 -o "$OUT/kernel.elf")
    llvm-objcopy -O elf32-i386 "$OUT/kernel.elf" "$OUT/kernel.elf"
else
    # The generic IR bootstrap does not consume package ld_flags, so link the arm64 kernel here.
    KERNEL_IR="$OUT/kernel-ir"
    KERNEL_OBJ="$OUT/kernel-obj"
    rm -rf "$KERNEL_IR" "$KERNEL_OBJ"
    mkdir -p "$KERNEL_OBJ"
    (cd "$ROOT" && env -u BLOOD_STD_STORE "$BLOOD" build kernel.main --target none-arm64 --emit ir -o "$KERNEL_IR")
    for f in "$KERNEL_IR"/[0-9]*.ll; do
        clang --target=aarch64-unknown-none -ffreestanding -fno-pic -mgeneral-regs-only \
            -O2 -c "$f" -o "$KERNEL_OBJ/$(basename "${f%.ll}").o"
    done
    for src in boot.S hal.S images.S; do
        clang --target=aarch64-unknown-none -ffreestanding -fno-pic -mgeneral-regs-only \
            -I "$ROOT/kernel/arm64" -c "$ROOT/kernel/arm64/$src" \
            -o "$KERNEL_OBJ/native-${src%.S}.o"
    done
    # FPSIMD save/restore instructions require FP to be enabled for this assembly file.
    clang --target=aarch64-unknown-none -ffreestanding -fno-pic \
        -I "$ROOT/kernel/arm64" -c "$ROOT/kernel/arm64/scheduler.S" \
        -o "$KERNEL_OBJ/native-scheduler.o"
    ld.lld -T "$ROOT/kernel/arm64/kernel.ld" -e _start \
        -o "$OUT/kernel.elf" "$KERNEL_OBJ"/*.o
    llvm-objcopy -O binary "$OUT/kernel.elf" "$OUT/kernel.bin"
fi

printf 'built %s, %s and %s\n' "$OUT/kernel.elf" "$OUT/init.elf" "$OUT/rootfs.ext2"
