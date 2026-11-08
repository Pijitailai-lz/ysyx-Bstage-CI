#include "npc.h"

#define ANSI_FG_BLUE   "\033[1;34m"
#define ANSI_FG_CYAN   "\033[1;36m"
#define ANSI_FG_YELLOW "\033[1;33m"
#define ANSI_FG_GREEN  "\033[1;32m"
#define ANSI_NONE      "\033[0m"

StatisticsData statistics_data = {};

static bool is_compute_inst(uint32_t inst) {
    uint32_t opcode = inst & 0x7f;
    return opcode == 0x13 ||  // OP-IMM
           opcode == 0x17 ||  // AUIPC
           opcode == 0x33 ||  // OP
           opcode == 0x37;    // LUI
}

void statistics_sample(Vysyx_25110284 *top) {
    if (top->ifu_r_fire) statistics_data.ifu_fetch++;
    if (top->lsu_r_fire) statistics_data.lsu_load_data++;
    if (top->lsu_b_fire) statistics_data.lsu_store_done++;

    bool committing = top->inst_valid &&
                    !top->rootp->ysyx_25110284__DOT__lsu_stall;
    if (!committing) return;

    statistics_data.committed++;

    uint32_t inst = top->inst;
    uint32_t opcode = inst & 0x7f;
    uint32_t funct3 = (inst >> 12) & 0x7;

    bool is_compute = is_compute_inst(inst);
    bool is_load = opcode == 0x03;
    bool is_store = opcode == 0x23;
    bool is_branch = opcode == 0x63;
    bool is_jump = opcode == 0x67 || opcode == 0x6f;
    bool is_csr = opcode == 0x73 && (funct3 == 1 || funct3 == 2);
    bool is_system = opcode == 0x73 && funct3 == 0;

    if (top->illegal_inst) {
        statistics_data.illegal++;
    } else if (is_compute) {
        statistics_data.compute++;
    } else if (is_load) {
        statistics_data.load++;
    } else if (is_store) {
        statistics_data.store++;
    } else if (is_branch) {
        statistics_data.branch++;
    } else if (is_jump) {
        statistics_data.jump++;
    } else if (is_csr) {
        statistics_data.csr++;
    } else if (is_system) {
        statistics_data.system++;
    }

    if (!top->illegal_inst &&
        (is_compute || is_load || is_store || is_branch ||
         is_jump || is_csr)) {
        statistics_data.exu_complete++;
    }
}

void statistics(void) {
    uint64_t decoded =
        statistics_data.compute + statistics_data.load + statistics_data.store +
        statistics_data.branch + statistics_data.jump + statistics_data.csr +
        statistics_data.system + statistics_data.illegal;

    double ipc = total_exec_cycles == 0
               ? 0.0
               : (double)statistics_data.committed / (double)total_exec_cycles;
               
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " IPC = " ANSI_FG_GREEN "%.6f" ANSI_NONE "\n", ipc);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 提交指令总数 = " ANSI_FG_CYAN "%llu" ANSI_NONE "\n",
           (unsigned long long)statistics_data.committed);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 执行周期总数 = " ANSI_FG_YELLOW "%llu" ANSI_NONE "\n",
           (unsigned long long)total_exec_cycles);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 取指次数 = %llu\n",
           (unsigned long long)statistics_data.ifu_fetch);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 提交指令数 = %llu\n",
           (unsigned long long)statistics_data.committed);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 载入数据返回次数 = %llu\n",
           (unsigned long long)statistics_data.lsu_load_data);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 存储响应返回次数 = %llu\n",
           (unsigned long long)statistics_data.lsu_store_done);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 执行单元完成次数 = %llu\n",
           (unsigned long long)statistics_data.exu_complete);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 计算类指令数 = %llu\n",
           (unsigned long long)statistics_data.compute);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 载入指令数 = %llu\n",
           (unsigned long long)statistics_data.load);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 存储指令数 = %llu\n",
           (unsigned long long)statistics_data.store);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 分支指令数 = %llu\n",
           (unsigned long long)statistics_data.branch);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 跳转指令数 = %llu\n",
           (unsigned long long)statistics_data.jump);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " CSR 指令数 = %llu\n",
           (unsigned long long)statistics_data.csr);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 系统指令数 = %llu\n",
           (unsigned long long)statistics_data.system);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 非法指令数 = %llu\n",
           (unsigned long long)statistics_data.illegal);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 分类指令总数 = %llu\n",
           (unsigned long long)decoded);

    if (decoded != statistics_data.committed) {
        printf("\033[1;31m[statistics] 一致性检查失败："
               "分类总数=%llu，提交总数=%llu\033[0m\n",
               (unsigned long long)decoded,
               (unsigned long long)statistics_data.committed);
    }
}
