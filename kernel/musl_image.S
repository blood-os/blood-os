.section .rodata
.align 8
.global musl_image0_start
.global musl_image0_end
musl_image0_start:
    .incbin "build/musl0.elf"
musl_image0_end:

.align 8
.global musl_image1_start
.global musl_image1_end
musl_image1_start:
    .incbin "build/musl1.elf"
musl_image1_end:

.text
.macro IMAGE_ADDRESS name, label
.global k_\name
.type k_\name, @function
k_\name:
    lea \label(%rip), %rax
    ret
.size k_\name, .-k_\name
.endm

IMAGE_ADDRESS musl_image0_start, musl_image0_start
IMAGE_ADDRESS musl_image0_end, musl_image0_end
IMAGE_ADDRESS musl_image1_start, musl_image1_start
IMAGE_ADDRESS musl_image1_end, musl_image1_end

.section .note.GNU-stack,"",@progbits
