#include "soc.h"

#define ANSI_FG_BLUE   "\033[1;34m"
#define ANSI_FG_CYAN   "\033[1;36m"
#define ANSI_FG_YELLOW "\033[1;33m"
#define ANSI_FG_GREEN  "\033[1;32m"
#define ANSI_NONE      "\033[0m"

#define CPU(name) (top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__##name)

#ifdef CONFIG_SOC_DIFFTEST
// 当前这条指令有没有碰过 NEMU 不认识的地址 (设备)
static bool dev_access = false;
uint32_t commit_pc = 0;

static inline bool difftest_memory_addr(uint32_t addr) {
    return (addr >= MROM_BASE  && addr < MROM_BASE  + MROM_SIZE)  ||
           (addr >= SRAM_BASE  && addr < SRAM_BASE  + SRAM_SIZE)  ||
           (addr >= FLASH_BASE && addr < FLASH_BASE + FLASH_SIZE) ||
           (addr >= PSRAM_BASE && addr < PSRAM_BASE + PSRAM_SIZE) ||
           (addr >= SDRAM_BASE && addr < SDRAM_BASE + SDRAM_SIZE);
}
#endif

static uint64_t g_exec_cycles = 0;
static uint64_t g_committed = 0;

void soc_ipc_display(void) {
    if (g_exec_cycles == 0) return;

    double ipc = g_exec_cycles == 0
               ? 0.0
               : (double)g_committed / (double)g_exec_cycles;
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 客户机提交指令总数 = " ANSI_FG_CYAN "%llu" ANSI_NONE "\n",
           (unsigned long long)g_committed);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 执行周期总数 = " ANSI_FG_YELLOW "%llu" ANSI_NONE "\n",
           (unsigned long long)g_exec_cycles);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " IPC = " ANSI_FG_GREEN "%.6f" ANSI_NONE "\n", ipc);
}

void soc_tick(VysyxSoCFull *top) {
    bool was_running = SoC_state.state == SoC_RUNNING;
    bool committing = was_running &&
                      (CPU(inst_valid) == 1) &&
                      (CPU(lsu_stall) == 0);
    uint32_t commit_pc_current = CPU(pc);

    top->clock = 1; top->eval();
    top->clock = 0; top->eval();

    if (was_running) g_exec_cycles++;
    if (committing) g_committed++;
    g_cycle++;

#ifdef CONFIG_SOC_NVBOARD
    nvboard_update();
#endif

#ifdef CONFIG_SOC_DIFFTEST
    if (committing && SoC_state.state == SoC_RUNNING) {
        commit_pc = commit_pc_current;
        if (dev_access) difftest_skip_ref();
        difftest();
        dev_access = false;
    }
#endif

    if (SoC_state.state != SoC_RUNNING) return;

#ifdef CONFIG_SOC_DIFFTEST
    // CLINT 在 CPU 内部，不经过下面观察的 SoC 外部 AXI 接口。
    if (CPU(inst_valid) && (CPU(mem_ren) || CPU(mem_wen)) &&
        CPU(alu_result) >= 0x02000000u && CPU(alu_result) < 0x02010000u) {
        dev_access = true;
    }
    uint32_t addr = 0;
    bool hit = false;
    if (CPU(io_master_arvalid) && CPU(io_master_arready)) { addr = CPU(io_master_araddr); hit = true; }
    if (CPU(io_master_awvalid) && CPU(io_master_awready)) { addr = CPU(io_master_awaddr); hit = true; }
    if (hit && !difftest_memory_addr(addr)) {
        dev_access = true;
    }
#endif
}

void soc_reset(VysyxSoCFull *top) {
    top->clock = 0;
    top->reset = 1;
    for (int i = 0; i < 10; i++) soc_tick(top);
    top->reset = 0;
    top->clock = 0;
    top->eval();

    printf("\033[1;32mSoC Reset Finished.\033[0m\n");
}

void soc_execute(VysyxSoCFull *top) {
    if (SoC_state.state == SoC_END || SoC_state.state == SoC_ABORT) {
        printf("Simulation has already ended.\n");
        return;
    }
    SoC_state.state = SoC_RUNNING;
    while (SoC_state.state == SoC_RUNNING) {
        soc_tick(top);
    }

    switch (SoC_state.state) {
    case SoC_END:
        if (SoC_state.halt_ret == 0) {
            printf(ANSI_FG_GREEN "HIT GOOD TRAP" ANSI_NONE
                   " at PC = 0x%08x, cycle %llu\n",
                   SoC_state.halt_pc, (unsigned long long)g_cycle);
        } else {
            printf("\033[1;31mHIT BAD TRAP\033[0m"
                   " at PC = 0x%08x, code: %d, cycle %llu\n",
                   SoC_state.halt_pc, (int)SoC_state.halt_ret,
                   (unsigned long long)g_cycle);
        }
        break;
    case SoC_ABORT:
        printf("\033[1;31m[Difftest] ABORT: 状态不一致, 仿真已停止\033[0m\n");
        break;
    case SoC_STOP:
        break;
    }
}
