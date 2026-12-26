#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
IMAGE="$ROOT/build/rootfs.ext2"
if [ ! -f "$IMAGE" ]; then
    echo "missing $IMAGE; run tools/build.sh first" >&2
    exit 1
fi
exec qemu-system-x86_64 \
    -M microvm \
    -kernel "$ROOT/build/kernel.elf" \
    -drive file="$IMAGE",format=raw,if=none,id=rootfs \
    -device virtio-blk-device,drive=rootfs \
    -serial stdio -display none -m 128M
