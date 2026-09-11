#include "soc.h"

void soc_tick(VysyxSoCFull *top) {
    top->clock = 0; top->eval();
    top->clock = 1; top->eval();
    g_cycle++;
}

void soc_reset(VysyxSoCFull *top) {
    top->clock = 0;
    top->reset = 1;
    for (int i = 0; i < 10; i++) soc_tick(top);
    top->reset = 0;
    top->clock = 0;
    top->eval();
}

void soc_execute_n_times(VysyxSoCFull *top, uint64_t max_cycles) {
    while (g_cycle < max_cycles) {
        soc_tick(top);
        if (g_trap != 0) break;
    }
}
