#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
ARCH=${ARCH:-x86_64}
case "$ARCH" in
    x86_64|none-x64)
        IMAGE="$ROOT/build/rootfs.ext2"
        KERNEL="$ROOT/build/kernel.elf"
        if [ ! -f "$IMAGE" ]; then
            echo "missing $IMAGE; run tools/build.sh first" >&2
            exit 1
        fi
        exec qemu-system-x86_64 \
            -M microvm \
            -kernel "$KERNEL" \
            -drive file="$IMAGE",format=raw,if=none,id=rootfs \
            -device virtio-blk-device,drive=rootfs \
            -serial stdio -display none -m 128M
        ;;
    aarch64|arm64|none-arm64)
        IMAGE="$ROOT/build-aarch64/rootfs.ext2"
        KERNEL="$ROOT/build-aarch64/kernel.bin"
        if [ ! -f "$IMAGE" ]; then
            echo "missing $IMAGE; run ARCH=aarch64 tools/build.sh first" >&2
            exit 1
        fi
        exec qemu-system-aarch64 \
            -M virt,gic-version=2 -cpu cortex-a57 \
            -kernel "$KERNEL" \
            -drive file="$IMAGE",format=raw,if=none,id=rootfs \
            -device virtio-blk-device,drive=rootfs \
            -serial stdio -display none -m 128M
        ;;
    *)
        echo "unsupported ARCH=$ARCH (use x86_64 or aarch64)" >&2
        exit 2
        ;;
esac
