#include "npc.h"

static int cmd_si(char *args, Vtop *top) {
    char *arg = strtok(NULL, " ");
    int n = (arg == NULL) ? 1 : atoi(arg);
    execute_n_times(top, n);
    return 0;
}

static int cmd_q(char *args, Vtop *top) {
    return -1;
}

static int cmd_c(char *args, Vtop *top) {
    execute_n_times(top, -1);
    return 0;
}

static struct {
    const char *name;
    const char *description;
    int (*handler) (char *, Vtop *);
} cmd_table [] = {
    { "q", "Exit NPC", cmd_q },
    { "si", "Step into the next instruction", cmd_si },
    { "c", "Continue execution", cmd_c },
};

#define NR_CMD (sizeof(cmd_table) / sizeof(cmd_table[0]))

void sdb_mainloop(Vtop *top) {
    for (char *str; (str = readline("(npc) ")) != NULL; ) {
        add_history(str);
        char *cmd = strtok(str, " ");
        if (cmd == NULL) { free(str); continue; }

        int i;
        for (i = 0; i < NR_CMD; i++) {
            if (strcmp(cmd, cmd_table[i].name) == 0) {
                if (cmd_table[i].handler(NULL, top) < 0) { 
                    free(str); 
                    return; 
                }
                break;
            }
        }
        if (i == NR_CMD) { printf("Unknown command '%s'\n", cmd); }
        free(str);
    }
}