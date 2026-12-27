/* Shared AArch64 platform constants. Include with clang -I kernel/arm64. */
.equ ARM64_RAM_BASE,       0x40000000
.equ ARM64_RAM_SIZE,       0x08000000
.equ ARM64_UART_VIRT,      0x100000000
.equ ARM64_VIRTIO_VIRT,    0x100200000
.equ ARM64_GIC_VIRT,       0x100400000
.equ ARM64_GICC_OFFSET,    0x10000

.equ FRAME_X8,             64
.equ FRAME_SP,             248
.equ FRAME_ELR,            256
.equ FRAME_SPSR,           264
.equ FRAME_RETURN,         272
.equ FRAME_TLS,            280
.equ FRAME_BYTES,          288

.equ CTX_TTBR,             288
.equ CTX_STATE,            296
.equ CTX_PARENT,           304
.equ CTX_EXIT,             312
.equ CTX_WAIT_PID,         320
.equ CTX_WAIT_STATUS,      328
.equ CTX_WAIT_RESULT,      336
.equ CTX_BYTES,            384
.equ FX_BYTES,             528
.equ TASK_COUNT,           8

.equ DESC_TABLE,           3
.equ DESC_PAGE,            3
.equ DESC_BLOCK,           1
.equ DESC_AF,              0x400
.equ DESC_ATTR_DEVICE,     4
.equ DESC_USER,            0x40
.equ DESC_RDONLY,          0x80
.equ ADDR_MASK,            0x0000fffffffff000
.equ LARGE_MASK,           0x0000ffffffe00000

.macro LEA reg, sym
    adrp \reg, \sym
    add \reg, \reg, :lo12:\sym
.endm
