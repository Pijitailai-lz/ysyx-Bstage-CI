#include "npc.h"


void device_update() {

    static uint64_t last = 0;
    uint64_t now = get_time_us(); 
    if (now - last < 1000000 / 1000) {
        return ;
    }
    last = now;
    vga_update_screen();
    SDL_Event event;
    while (SDL_PollEvent(&event)) {
        switch (event.type) {
            case SDL_KEYDOWN: send_key(event.key.keysym.scancode, true);  break;
            case SDL_KEYUP:   send_key(event.key.keysym.scancode, false); break;
            case SDL_QUIT:    npc_state.state = NPC_END; npc_state.halt_pc = g_top->pc;break;
            default: break;
        }
    }
    if (i8042_data_port_base == 0) {
        i8042_data_port_base = key_dequeue();
    } else {
        // 【关键】为了防止卡死，我们需要在某个时刻把读过的按键清掉
        // 简单的做法：如果已经给 CPU 看过了，就在下一个 device_update 周期清掉
        // 这样可以确保 CPU 至少有足够的时间完成那条 lw 指令
        static int count = 0;
        if (count++ > 5) { // 稍微延迟几个周期再清，确保 CPU 读到了
            i8042_data_port_base = 0;
            count = 0;
        }
    }
}

void sdl_clear_event_queue() {
  SDL_Event event;
  while (SDL_PollEvent(&event));
}

void init_device() {
    init_vga();
    init_i8042();
}