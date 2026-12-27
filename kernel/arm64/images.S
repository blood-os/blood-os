.include "defs.S"

.section .rodata
.balign 8
.global user_image_start
.global user_image_end
user_image_start:
    .incbin "build-aarch64/init.elf"
user_image_end:

.balign 8
.global musl_image0_start
.global musl_image0_end
musl_image0_start:
    .incbin "build-aarch64/musl0.elf"
musl_image0_end:

.balign 8
.global musl_image1_start
.global musl_image1_end
musl_image1_start:
    .incbin "build-aarch64/musl1.elf"
musl_image1_end:

.text
.macro IMAGE_ADDRESS name, label
.global k_\name
.type k_\name, @function
k_\name:
    LEA x0, \label
    ret
.size k_\name, .-k_\name
.endm

IMAGE_ADDRESS user_image_start, user_image_start
IMAGE_ADDRESS user_image_end, user_image_end
IMAGE_ADDRESS musl_image0_start, musl_image0_start
IMAGE_ADDRESS musl_image0_end, musl_image0_end
IMAGE_ADDRESS musl_image1_start, musl_image1_start
IMAGE_ADDRESS musl_image1_end, musl_image1_end

.section .note.GNU-stack,"",@progbits
