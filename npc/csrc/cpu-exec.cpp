#include "npc.h"

#define ANSI_FG_BLUE   "\033[1;34m"
#define ANSI_FG_CYAN   "\033[1;36m"
#define ANSI_FG_YELLOW "\033[1;33m"
#define ANSI_FG_GREEN  "\033[1;32m"
#define ANSI_NONE      "\033[0m"

uint32_t commit_pc = 0;

#ifdef CONFIG_DIFFTEST
static bool dev_access = false;

static inline bool difftest_memory_addr(uint32_t addr) {
    return addr >= PMEM_BASE &&
           (uint64_t)(addr - PMEM_BASE) <
               (uint64_t)pmem.size() * sizeof(pmem[0]);
}
#endif

uint64_t total_exec_cycles = 0;
uint64_t total_insts = 0;

void ipc_display() {
    if (total_exec_cycles == 0) return;

    double ipc = total_exec_cycles == 0
               ? 0.0
               : (double)total_insts / (double)total_exec_cycles;
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " total guest instructions = " ANSI_FG_CYAN "%llu" ANSI_NONE "\n",
           (unsigned long long)total_insts);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " total execution cycles = " ANSI_FG_YELLOW "%llu" ANSI_NONE "\n",
           (unsigned long long)total_exec_cycles);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " IPC = " ANSI_FG_GREEN "%.6f" ANSI_NONE "\n", ipc);
}

void execute_once(Vysyx_25110284* top) {
    bool retiring = top->inst_valid &&
                    !top->rootp->ysyx_25110284__DOT__lsu_stall;
    uint32_t retiring_pc = top->pc;
#ifdef CONFIG_ITRACE
    itrace(top); 
#endif

#ifdef CONFIG_MTRACE
    mtrace(top);
#endif

#ifdef CONFIG_FTRACE
    ftrace(top);
#endif

    top->clock = 1;
    top->eval();

#ifdef CONFIG_FST_WAVE
    tfp->dump(sim_time++);
#endif

    top->clock = 0;
    top->eval();

#ifdef CONFIG_FST_WAVE
    tfp->dump(sim_time++);
#endif

    total_exec_cycles++;
    if (retiring) total_insts++;

    notify_illegal_inst(top);
    if (npc_state.state != NPC_RUNNING) return;

#ifdef CONFIG_DIFFTEST
    if (retiring && ref_difftest_exec != NULL) {
        commit_pc = retiring_pc;
        if (dev_access) difftest_skip_ref();
        difftest();
        dev_access = false;
    }
    if (npc_state.state != NPC_RUNNING) return;

    uint32_t addr = (uint32_t)top->rootp->ysyx_25110284__DOT__alu_result;
    if (top->inst_valid && (top->mem_ren || top->mem_wen) &&
        !difftest_memory_addr(addr)) {
        dev_access = true;
    }
#endif

}

void execute_n_times(Vysyx_25110284* top, uint64_t n) {
    if (npc_state.state == NPC_END || npc_state.state == NPC_ABORT) {
        printf("Simulation has already ended.\n");
        return;
    }
    npc_state.state = NPC_RUNNING;
    for (uint64_t i = 0; i < n ; i++) {
        if(n <= 10){
            printf("step %llu: PC [0x%08x -> 0x%08x]\n",
                   (unsigned long long)(total_exec_cycles + 1),
                   top->pc, top->next_pc);
            
        }
        execute_once(top);
#ifdef CONFIG_DEVICE
        device_update();
#endif
        if (npc_state.state != NPC_RUNNING) break;
    }
    if (npc_state.state == NPC_RUNNING) npc_state.state = NPC_STOP;

    switch (npc_state.state) {
        case NPC_END:
            if (npc_state.halt_ret == 0) {
                printf("\033[1;32mHIT GOOD TRAP\033[0m at PC = 0x%08x\n", npc_state.halt_pc);
            }else{
                printf("\033[1;31mHIT BAD TRAP\033[0m at PC = 0x%08x, code: %d\n",
                       npc_state.halt_pc, npc_state.halt_ret);
            }
            break;

        case NPC_ABORT:
            printf("\033[1;31mNPC ABORT\033[0m at PC = 0x%08x\n", npc_state.halt_pc);
            printf("Check for Difftest mismatch or illegal instructions above.\n");
            break;

        case NPC_STOP:
            break;
    }
}
