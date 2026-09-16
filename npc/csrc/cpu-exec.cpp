#include "npc.h"

uint64_t total_steps= 1;

void execute_once(Vysyx_25110284* top) {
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

    notify_illegal_inst(top);
    if (npc_state.state != NPC_RUNNING) return;

#ifdef CONFIG_DIFFTEST
    if (ref_difftest_exec != NULL) {
        if (top->inst_valid == 1) {
            difftest_skip_ref();
        } else {
            difftest();
        }
    }
#endif

    total_steps++;
}

void execute_n_times(Vysyx_25110284* top, uint64_t n) {
    if (npc_state.state == NPC_END || npc_state.state == NPC_ABORT) {
        printf("Simulation has already ended.\n");
        return;
    }
    npc_state.state = NPC_RUNNING;
    for (uint64_t i = 0; i < n ; i++) {
        if(n <= 10){
            printf("step %lu: PC [0x%08x -> 0x%08x]\n",total_steps , top->pc, top->next_pc);
            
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
            printf("Total cycles: %lu\n", total_steps);
            break;

        case NPC_ABORT:
            printf("\033[1;31mNPC ABORT\033[0m at PC = 0x%08x\n", npc_state.halt_pc);
            printf("Check for Difftest mismatch or illegal instructions above.\n");
            break;

        case NPC_STOP:
            break;
    }
}
