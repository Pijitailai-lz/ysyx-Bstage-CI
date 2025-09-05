#include <stdio.h>
#include <stdlib.h>
#include <assert.h>

#include "Vtop.h"
#include "verilated.h"
#include "verilated_fst_c.h"  // 替换VCD为FST的头文件

int main(int argc, char** argv, char** env) {
    VerilatedContext* contextp = new VerilatedContext;
    contextp->commandArgs(argc, argv);
    Vtop* top = new Vtop{contextp};

    
    VerilatedFstC* tfp = new VerilatedFstC;  // 使用FST对象
    contextp->traceEverOn(true);
    top->trace(tfp, 0);  // 99表示追踪所有层级的信号
    tfp->open("wave.fst");  // 输出FST格式文件

    while (!contextp->gotFinish()) {
        int a = rand() & 1;
        int b = rand() & 1;
        top->a = a;
        top->b = b;
        top->eval();
        printf("a = %d, b = %d, f = %d\n", a, b, top->f);

        tfp->dump(contextp->time());  // 写入FST文件
        contextp->timeInc(1);

        assert(top->f == a ^ b);
    }

 
    delete top;
    tfp->close();  // 关闭FST文件
    delete tfp;
    delete contextp;
    return 0;
}

