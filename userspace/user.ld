ENTRY(_start)
SECTIONS {
  . = 0x400000;
  .text : { *(.text .text.*) }
  .rodata : { *(.rodata .rodata.*) }
  .data : { *(.data .data.*) }
  .tdata : { *(.tdata*) *(.tbss*) }
  .bss : { *(.bss .bss.*) *(COMMON) }
}
