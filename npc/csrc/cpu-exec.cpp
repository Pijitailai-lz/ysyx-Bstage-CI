#include "npc.h"

void execute_once(Vtop* top) {
    top->eval();
    top->clk = 1;
    top->eval();
    top->clk = 0;
    top->eval();
}

void execute_n_times(Vtop* top, uint64_t n) {
    for (uint64_t i = 0; i < n && !finish; i++) {
        execute_once(top);
        if (n <= 10) printf("  step %lu: PC = 0x%08x\n", i + 1, top->pc);
    }
}