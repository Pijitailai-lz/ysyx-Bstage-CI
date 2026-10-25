#ifndef __SoC_SOC_H__
#define __SoC_SOC_H__

// ysyxSoC 专用仿真测试台。
// 与 csrc/ (SoC 独立仿真) 完全独立: 顶层是 ysyxSoCFull,
// 只能通过 AXI4 总线访问 SoC 的存储/外设, 观察手段是 UART 输出。

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
#include <dlfcn.h>
#include <assert.h>
#include <stdio.h>
#include "VysyxSoCFull___024root.h"
#include <readline/readline.h>
#include <readline/history.h>

#include "VysyxSoCFull.h"
#include "verilated.h"

// 地址映射  ysyxSoC/src/SoC.scala
#define UART_BASE   0x10000000
#define MROM_BASE   0x20000000
#define SRAM_BASE   0x0f000000
#define FLASH_BASE  0x30000000
#define FLASH_SIZE  0x01000000  // 16 MiB
#define PSRAM_BASE  0x80000000
#define PSRAM_SIZE  0x00400000  // IS66WVS4M8ALL: 4 MiB
#define SDRAM_BASE  0xa0000000

#define MAX_CYCLES (100ull * 1000 * 1000)

typedef struct {
    uint32_t gpr[32]; 
    uint32_t pc;
    uint32_t mstatus;
    uint32_t mtvec;
    uint32_t mepc;
    uint32_t mcause;
} CPU_state;

enum { SoC_RUNNING, SoC_STOP, SoC_END, SoC_ABORT };
typedef struct {
  int state;
  uint32_t halt_pc;
  uint32_t halt_ret;
} SoC_State;

extern SoC_State SoC_state;

extern VysyxSoCFull *g_top;
extern std::vector<uint8_t> mrom;   // 保留的 MROM 后端，不再加载启动镜像
extern std::vector<uint8_t> flash;   // flash 的内容(原始字节)
extern uint64_t g_cycle;             // 已仿真的时钟周期数
extern CPU_state g_cpu_state;        // CPU 状态

void soc_reset(VysyxSoCFull *top);
void soc_tick(VysyxSoCFull *top);
void soc_execute_n_times(VysyxSoCFull *top, uint64_t max_cycles);

void sdb_mainloop(void);

// ---- 存储器模型 (DPI-C: mrom_read / flash_read) ----
long soc_load_image(const char *filename);
uint32_t soc_read_word_mrom(uint32_t addr);
uint32_t soc_read_word_flash(uint32_t addr);
extern uint64_t g_mrom_reads;    // SoC 的 MROM 被访问次数
extern uint64_t g_flash_reads;   // SoC 的 flash 被访问次数
extern uint32_t g_first_read_addr;   // 第一次读到的地址, 便于定位启动路径

#ifdef CONFIG_SOC_DIFFTEST
extern bool is_skip_difftest;
void soc_to_nemu_state(CPU_state *s);
extern void (*ref_difftest_memcpy)(uint32_t addr, void *buf, size_t n, bool direction);
extern void (*ref_difftest_regcpy)(void *dut, bool direction);
extern void (*ref_difftest_exec)(uint64_t n);
extern void (*ref_difftest_init)(int port);
extern uint32_t commit_pc;
void init_difftest(char *ref_so_file, long img_size);
void difftest();
void difftest_skip_ref();
#endif

#ifdef CONFIG_SOC_NVBOARD
#include <nvboard.h>
#endif

#endif // __SoC_SOC_H__
