#include "soc.h"

static void soc_eval(VysyxSoCFull *top) {
    top->eval();
}

static void cycle_once(VysyxSoCFull *top) {
    top->clock = 0; soc_eval(top);
    top->clock = 1; soc_eval(top);
}

void soc_tick(VysyxSoCFull *top) {
    cycle_once(top);
    g_cycle++;
}

void soc_reset(VysyxSoCFull *top) {
    top->clock = 0;
    top->reset = 1;
    soc_eval(top);
    for (int i = 0; i < 10; i++) cycle_once(top);
    top->reset = 0;
    top->clock = 0;
    soc_eval(top);
}

void soc_execute_n_times(VysyxSoCFull *top, uint64_t max_cycles) {
    while (g_cycle < max_cycles) {
        soc_tick(top);
        if (g_trap != 0) break;
    }
}
