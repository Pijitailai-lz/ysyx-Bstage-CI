ENTRY(_start)

MEMORY {
  mrom : ORIGIN = 0x20000000, LENGTH = 4K
  sram : ORIGIN = 0x0f000000, LENGTH = 8K
}

SECTIONS {
  . = ORIGIN(mrom);

  /* 代码和只读数据: VMA = LMA = MROM */
  .text : {
    *(entry)
    *(.text*)
  } > mrom AT> mrom
  etext = .;
  _etext = .;

  .rodata : {
    *(.rodata*)
  } > mrom AT> mrom

  /* 数据段: 运行地址(VMA)在 SRAM, 初值(LMA)让 ld 分配在 MROM */
  . = ALIGN(4);
  .data : {
    _data_start = .;                 /* = 数据段在 SRAM 的地址 (SA) */
    *(.data*)
    *(.sdata*)
    _data_end = .;                   /* LEN = _data_end - _data_start */
  } > sram AT> mrom
  _data_lma = LOADADDR(.data);       /* = 数据段的 LMA (MA), 给 bootloader 用 */

  .bss : {
    _bss_start = .;
    *(.bss*)
    *(.sbss*)
    *(.scommon)
    _bss_end = .;
  } > sram

  . = ALIGN(8);
  _heap_start = .;                   /* 堆接在 .bss 之后, 免得和它们重叠 */
  _heap_end   = ORIGIN(sram) + 0x1000;
  _stack_top  = ORIGIN(sram) + 0x2000;
  _stack_pointer = _stack_top;
  end = .;
  _end = .;
}
