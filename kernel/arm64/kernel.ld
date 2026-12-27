ENTRY(_start)
SECTIONS {
  . = 0x40080000;
  .text : ALIGN(16) {
    KEEP(*(.text._start))
    *(.text .text.*)
  }
  .rodata : ALIGN(16) { *(.rodata .rodata.*) }
  .data : ALIGN(16) { *(.data .data.*) }
  .tdata : ALIGN(16) { _tls_start = .; *(.tdata*) *(.tbss*) _tls_end = .; }
  .bss : ALIGN(4096) {
    _bss_start = .;
    *(.bss .bss.*)
    *(COMMON)
    _bss_end = .;
  }
  /DISCARD/ : { *(.comment) *(.note*) *(.eh_frame*) }
}
