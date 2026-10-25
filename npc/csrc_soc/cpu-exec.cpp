#include "soc.h"

#define CPU(name) (top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__##name)

#ifdef CONFIG_SOC_DIFFTEST
static bool retiring = false;
// 当前这条指令有没有碰过 NEMU 不认识的地址 (设备)
static bool dev_access = false;
uint32_t commit_pc = 0;
#endif

void soc_tick(VysyxSoCFull *top) {
    top->clock = 1; top->eval();
    top->clock = 0; top->eval();
    g_cycle++;

#ifdef CONFIG_SOC_NVBOARD
    nvboard_update();
#endif

#ifdef CONFIG_SOC_DIFFTEST
    if (retiring && SoC_state.state == SoC_RUNNING) {
        if (dev_access) difftest_skip_ref();
        difftest();
        dev_access = false;
    }
#endif

    if (SoC_state.state != SoC_RUNNING) return;

#ifdef CONFIG_SOC_DIFFTEST
    retiring = (CPU(inst_valid) == 1 && CPU(lsu_stall) == 0);
    commit_pc = CPU(pc);
    // CLINT 在 CPU 内部，不经过下面观察的 SoC 外部 AXI 接口。
    if (CPU(inst_valid) && (CPU(mem_ren) || CPU(mem_wen)) &&
        CPU(alu_result) >= 0x02000000u && CPU(alu_result) < 0x02010000u) {
        dev_access = true;
    }
    uint32_t addr = 0;
    bool hit = false;
    if (CPU(io_master_arvalid) && CPU(io_master_arready)) { addr = CPU(io_master_araddr); hit = true; }
    if (CPU(io_master_awvalid) && CPU(io_master_awready)) { addr = CPU(io_master_awaddr); hit = true; }
    if (hit &&
        !((addr >= MROM_BASE  && addr < MROM_BASE  + 0x1000) ||
          (addr >= FLASH_BASE && addr < FLASH_BASE + FLASH_SIZE) ||
          (addr >= SRAM_BASE  && addr < SRAM_BASE  + 0x2000) ||
          (addr >= PSRAM_BASE && addr < PSRAM_BASE + PSRAM_SIZE))) {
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

void soc_execute_n_times(VysyxSoCFull *top, uint64_t max_cycles) {
    if (SoC_state.state == SoC_END || SoC_state.state == SoC_ABORT) {
        printf("Simulation has already ended.\n");
        return;
    }
    SoC_state.state = SoC_RUNNING;
    for (uint64_t n = 0; n < max_cycles; n++) {
        soc_tick(top);
        if (SoC_state.state != SoC_RUNNING) break;   // ebreak 或 difftest 出错都会离开 RUNNING
    }
    if (SoC_state.state == SoC_RUNNING) SoC_state.state = SoC_STOP;
}
