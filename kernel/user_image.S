.section .rodata
.align 8
.global user_image_start
.global user_image_end
user_image_start:
    .incbin "build/init.elf"
user_image_end:

.text
.global k_user_image_start
.type k_user_image_start, @function
k_user_image_start:
    lea user_image_start(%rip), %rax
    ret
.size k_user_image_start, .-k_user_image_start

.global k_user_image_end
.type k_user_image_end, @function
k_user_image_end:
    lea user_image_end(%rip), %rax
    ret
.size k_user_image_end, .-k_user_image_end

.section .note.GNU-stack,"",@progbits
