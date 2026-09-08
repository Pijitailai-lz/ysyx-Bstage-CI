#include <am.h>
#include <klib-macros.h>


#define SCREEN_WIDTH  400
#define SCREEN_HEIGHT 300

#define TOTAL_PIXELS  (SCREEN_WIDTH * SCREEN_HEIGHT)

void draw(uint32_t color) {
    
    static uint32_t color_buf[TOTAL_PIXELS];
    
    
    for (int i = 0; i < TOTAL_PIXELS; i++) {
        color_buf[i] = color;
    }
    
    
    io_write(AM_GPU_FBDRAW, 0, 0, color_buf, SCREEN_WIDTH, SCREEN_HEIGHT, true);
    
    
    //io_write(AM_GPU_FBDRAW, 0, 0, NULL, 0, 0, true);
}

int main() {
    ioe_init(); 
    while (1) {
        draw(0x000000ff); 
    }
    return 0;
}
