#!/bin/sh
set -eu
ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
exec qemu-system-x86_64 -kernel "$ROOT/build/kernel.elf" -serial stdio -display none -m 128M
