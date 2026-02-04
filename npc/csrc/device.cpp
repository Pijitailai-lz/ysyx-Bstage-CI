#include "npc.h"


void device_update() {
    static uint64_t last = 0;
    
    uint64_t now = get_time_us(); 

    // 1000000 / 60 代表每秒更新 60 次
    if (now - last < 1000000 / 60) {
        return;
    }
    last = now;

  vga_update_screen();

  SDL_Event event;
  while (SDL_PollEvent(&event)) {
    switch (event.type) {
      case SDL_QUIT:
        npc_state.state = NPC_END;
        npc_state.halt_pc = g_top->pc;
        break;
      default: break;
    }
  }
}

void sdl_clear_event_queue() {
  SDL_Event event;
  while (SDL_PollEvent(&event));
}


void init_device() {
    init_vga();
}