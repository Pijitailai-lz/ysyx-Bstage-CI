#include "npc.h"

uint64_t total_steps= 1;

void execute_once(Vtop* top) {
#ifdef CONFIG_ITRACE
    itrace(top); 
#endif

#ifdef CONFIG_MTRACE
    mtrace(top);
#endif

#ifdef CONFIG_FTRACE
    check_ftrace(top);
#endif

    top->clk = 1;
    top->eval();
    
    top->clk = 0;
    top->eval();

    if (ref_difftest_exec != NULL) {
        difftest_step();
    }

    total_steps++;
}

void execute_n_times(Vtop* top, uint64_t n) {
    for (uint64_t i = 0; i < n && !finish; i++) {
        if (n <= 10) {
            printf("  step %lu: PC [0x%08x -> 0x%08x]\n",total_steps , top->pc, top->next_pc);
            
        }
        execute_once(top);
    } 
}