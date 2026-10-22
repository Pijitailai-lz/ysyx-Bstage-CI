ENTRY(_start)

MEMORY {
  mrom : ORIGIN = 0x20000000, LENGTH = 4K
  flash : ORIGIN = 0x30000000, LENGTH = 0x00100000 /* 1 MiB */
  sram : ORIGIN = 0x0f000000, LENGTH = 8K
  psram : ORIGIN = 0x80000000, LENGTH = 4M
}

SECTIONS {
  . = ORIGIN(flash);

  /* 代码和只读数据直接在 Flash 中通过 XIP 访问。 */
  .text : {
    *(entry)
    *(.text*)
  } > flash AT> flash
  etext = .;
  _etext = .;

  .rodata : {
    *(.rodata*)
  } > flash AT> flash

  /* 数据段运行在 PSRAM，初值保存在 Flash，由 TRM 搬运。 */
  .data : ALIGN(4) {
    _data_start = .;                 /* = 数据段在 PSRAM 的地址 (SA) */
    *(.data*)
    *(.sdata*)
    _data_end = .;                   /* LEN = _data_end - _data_start */
  } > psram AT> flash
  _data_lma = LOADADDR(.data);       /* = 数据段的 LMA (MA), 给 bootloader 用 */

  .bss (NOLOAD) : ALIGN(4) {
    _bss_start = .;
    *(.bss*)
    *(.sbss*)
    *(.scommon)
    *(COMMON)
    _bss_end = .;
  } > psram

  . = ALIGN(8);
  _heap_start = .;                   /* 堆接在 .bss 之后, 免得和它们重叠 */
  _heap_end   = ORIGIN(psram) + LENGTH(psram);
  _stack_top  = ORIGIN(sram) + LENGTH(sram);
  _stack_pointer = _stack_top;
  ASSERT(_heap_start <= _heap_end, "PSRAM data/bss overlaps heap end")
  end = .;
  _end = .;
}
