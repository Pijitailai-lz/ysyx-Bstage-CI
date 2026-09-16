
#include <nvboard.h>
#include "Vtop.h"

static TOP_NAME dut;
void nvboard_bind_all_pins(TOP_NAME* top);

static void eval()
{
	dut.eval();
}

int main(int argc, char**argv)
{
	nvboard_bind_all_pins(&dut);
	nvboard_init();

	while(1)
	{
		nvboard_update();
		eval();
	}
	
	nvboard_quit();
	return 0;
}