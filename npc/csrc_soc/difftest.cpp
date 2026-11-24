#include "soc.h"

#ifdef CONFIG_SOC_DIFFTEST
void difftest_skip_ref() {
    is_skip_difftest = true;
}

void (*ref_difftest_memcpy)(uint32_t addr, void *buf, size_t n, bool direction) = NULL;
void (*ref_difftest_regcpy)(void *dut, bool direction) = NULL;
void (*ref_difftest_exec)(uint64_t n) = NULL;
void (*ref_difftest_init)(int port) = NULL;

void soc_to_nemu_state(CPU_state *s) {
    s->pc = g_top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__next_pc;
    for (int i = 0; i < 16; i++) {
        s->gpr[i] = g_top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__regfile_inst__DOT__rf[i];
    }
     s -> mstatus = g_top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__csr_inst__DOT__mstatus;
     s -> mtvec = g_top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__csr_inst__DOT__mtvec;
     s -> mepc = g_top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__csr_inst__DOT__mepc;
     s -> mcause = g_top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__csr_inst__DOT__mcause;
}

void init_difftest(char *ref_so_file, long img_size) {
    assert(ref_so_file != NULL);

    void *handle = dlopen(ref_so_file, RTLD_LAZY);
    if (!handle) {
        printf("Failed to load %s: %s\n", ref_so_file, dlerror());
        assert(0);
    }
    ref_difftest_memcpy = (void (*)(uint32_t, void*, size_t, bool))dlsym(handle, "difftest_memcpy");
    ref_difftest_regcpy = (void (*)(void*, bool))dlsym(handle, "difftest_regcpy");
    ref_difftest_exec   = (void (*)(uint64_t))dlsym(handle, "difftest_exec");
    ref_difftest_init   = (void (*)(int))dlsym(handle, "difftest_init");

    assert(ref_difftest_memcpy && ref_difftest_regcpy && ref_difftest_exec && ref_difftest_init);

    ref_difftest_init(0);

    // 同步整个 Flash 后端，镜像之外的 0xff 也与 DUT 一致。
    ref_difftest_memcpy(FLASH_BASE, flash.data(), flash.size(), true);

    CPU_state cpu;
    soc_to_nemu_state(&cpu);
    cpu.pc = FLASH_BASE;
    ref_difftest_regcpy(&cpu, true);

    printf("\033[1;32m[Difftest] Initialized with %s\033[0m\n", ref_so_file);
}

void difftest(uint32_t dut_pc) {
    CPU_state ref_regs;
    CPU_state dut_regs;

    if (ref_difftest_exec == NULL) return;   // 没接 difftest 就什么都不做

    if (is_skip_difftest) {
        soc_to_nemu_state(&dut_regs);
        dut_regs.pc = dut_pc;
        ref_difftest_regcpy(&dut_regs, true);
        is_skip_difftest = false;
        return;
    }
    ref_difftest_exec(1);
    ref_difftest_regcpy(&ref_regs, false);

    soc_to_nemu_state(&dut_regs);
    dut_regs.pc = dut_pc;

    if (dut_regs.pc != ref_regs.pc) {
        printf("\033[1;31m[Difftest] PC Mismatch at PC 0x%08x!\033[0m\n",
               commit_pc);
        printf("Expected: 0x%08x, Actual: 0x%08x\n",
               ref_regs.pc, dut_regs.pc);
        SoC_state.state = SoC_ABORT;
        SoC_state.halt_pc = commit_pc;
        return;
    }
    for (int i = 0; i < 16; i++) {
        if (dut_regs.gpr[i] != ref_regs.gpr[i]) {
            printf("\033[1;31m[Difftest] GPR[%d] Mismatch at PC 0x%08x!\033[0m\n", i, commit_pc);
            printf("Expected: 0x%08x, Actual: 0x%08x\n", ref_regs.gpr[i], dut_regs.gpr[i]);
            SoC_state.state = SoC_ABORT;
            SoC_state.halt_pc = commit_pc;
            return;
        }
    }
}

#endif // CONFIG_SOC_DIFFTEST
