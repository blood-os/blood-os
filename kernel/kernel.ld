ENTRY(_start)
SECTIONS {
  . = 1M;
  .text : { KEEP(*(.multiboot)) *(.text .text.*) }
  .rodata : { *(.rodata .rodata.*) }
  .data : { *(.data .data.*) }
  .tdata : { _tls_start = .; *(.tdata*) *(.tbss*) _tls_end = .; }
  .bss : { _bss_start = .; *(.bss .bss.*) *(COMMON) _bss_end = .; }
  . = 0x400000;
  .user : { *(.user*) }
}
