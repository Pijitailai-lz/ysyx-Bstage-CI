#include "npc.h"

#define ANSI_FG_BLUE   "\033[1;34m"
#define ANSI_FG_CYAN   "\033[1;36m"
#define ANSI_FG_YELLOW "\033[1;33m"
#define ANSI_FG_GREEN  "\033[1;32m"
#define ANSI_NONE      "\033[0m"

enum InstClass {
    CLASS_COMPUTE,
    CLASS_LOAD,
    CLASS_STORE,
    CLASS_BRANCH,
    CLASS_JUMP,
    CLASS_CSR,
    CLASS_SYSTEM,
    CLASS_ILLEGAL,
    CLASS_COUNT,
};

StatisticsData statistics_data = {};

static bool instruction_tracking = false;
static InstClass current_class = CLASS_ILLEGAL;
static uint64_t current_instruction_cycles = 0;

static bool lsu_tracking = false;
static bool lsu_tracking_store = false;
static uint64_t lsu_start_cycle = 0;

static bool is_compute_inst(uint32_t inst) {
    uint32_t opcode = inst & 0x7f;
    return opcode == 0x13 ||  // OP-IMM
           opcode == 0x17 ||  // AUIPC
           opcode == 0x33 ||  // OP
           opcode == 0x37;    // LUI
}

static InstClass classify_inst(Vysyx_25110284 *top) {
    if (top->illegal_inst) return CLASS_ILLEGAL;

    uint32_t inst = top->inst;
    uint32_t opcode = inst & 0x7f;
    uint32_t funct3 = (inst >> 12) & 0x7;

    if (is_compute_inst(inst)) return CLASS_COMPUTE;
    if (opcode == 0x03) return CLASS_LOAD;
    if (opcode == 0x23) return CLASS_STORE;
    if (opcode == 0x63) return CLASS_BRANCH;
    if (opcode == 0x67 || opcode == 0x6f) return CLASS_JUMP;
    if (opcode == 0x73 && (funct3 == 1 || funct3 == 2)) return CLASS_CSR;
    if (opcode == 0x73 && funct3 == 0) return CLASS_SYSTEM;
    return CLASS_ILLEGAL;
}

static void increment_class_count(InstClass cls) {
    switch (cls) {
    case CLASS_COMPUTE: statistics_data.compute++; break;
    case CLASS_LOAD:    statistics_data.load++;    break;
    case CLASS_STORE:   statistics_data.store++;   break;
    case CLASS_BRANCH:  statistics_data.branch++;  break;
    case CLASS_JUMP:    statistics_data.jump++;    break;
    case CLASS_CSR:     statistics_data.csr++;     break;
    case CLASS_SYSTEM:  statistics_data.system++;  break;
    case CLASS_ILLEGAL: statistics_data.illegal++; break;
    default: break;
    }
}

static bool class_uses_exu(InstClass cls) {
    return cls <= CLASS_CSR;
}

void statistics_sample(Vysyx_25110284 *top) {
    uint64_t current_cycle = total_exec_cycles + 1;

    if (top->ifu_r_fire) {
        statistics_data.ifu_fetch++;
    } else {
        statistics_data.ifu_no_fetch++;
        if (top->inst_valid &&
            top->rootp->ysyx_25110284__DOT__lsu_stall) {
            statistics_data.ifu_lsu_block_cycles++;
        } else if (top->ifu_ar_wait) {
            statistics_data.ifu_ar_wait_cycles++;
        } else if (top->ifu_r_wait) {
            statistics_data.ifu_r_wait_cycles++;
        } else if (top->ifu_ar_fire) {
            statistics_data.ifu_ar_fire_cycles++;
        } else if (top->inst_valid) {
            statistics_data.ifu_busy_cycles++;
        } else {
            statistics_data.ifu_other_cycles++;
        }
    }

    if (top->lsu_r_fire) statistics_data.lsu_load_data++;
    if (top->lsu_b_fire) statistics_data.lsu_store_done++;

    bool committing = top->inst_valid &&
                      !top->rootp->ysyx_25110284__DOT__lsu_stall;

    if (top->inst_valid) {
        if (!instruction_tracking) {
            instruction_tracking = true;
            current_class = classify_inst(top);
            current_instruction_cycles = 0;
        }
        current_instruction_cycles++;

        if (committing) {
            statistics_data.committed++;
            increment_class_count(current_class);
            statistics_data.category_cycles[current_class] +=
                current_instruction_cycles;
            if (class_uses_exu(current_class)) {
                statistics_data.exu_complete++;
            }
            instruction_tracking = false;
        }
    } else {
        instruction_tracking = false;
    }

    if (!lsu_tracking && top->inst_valid &&
        (top->mem_ren || top->mem_wen) &&
        top->rootp->ysyx_25110284__DOT__lsu_stall) {
        lsu_tracking = true;
        lsu_tracking_store = top->mem_wen;
        lsu_start_cycle = current_cycle;
    }

    if (lsu_tracking &&
        ((lsu_tracking_store && top->lsu_b_fire) ||
         (!lsu_tracking_store && top->lsu_r_fire))) {
        uint64_t latency = current_cycle - lsu_start_cycle + 1;
        if (lsu_tracking_store) {
            statistics_data.lsu_store_latency += latency;
        } else {
            statistics_data.lsu_load_latency += latency;
        }
        lsu_tracking = false;
    }
}

static void print_ifu_reason(const char *label, uint64_t value) {
    double ratio = statistics_data.ifu_no_fetch == 0
                 ? 0.0
                 : 100.0 * value / statistics_data.ifu_no_fetch;
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " %s = %llu 周期，占未取指周期 %.2f%%\n",
           label, (unsigned long long)value, ratio);
}

static void print_category(const char *label, uint64_t count,
                           uint64_t cycles) {
    double ratio = statistics_data.committed == 0
                 ? 0.0
                 : 100.0 * count / statistics_data.committed;
    double average = count == 0 ? 0.0 : (double)cycles / count;
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " %s = %llu 条，占 %.2f%%，平均 %.2f 周期\n",
           label, (unsigned long long)count, ratio, average);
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
           " 提交指令总数 = " ANSI_FG_CYAN "%llu" ANSI_NONE "\n",
           (unsigned long long)statistics_data.committed);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 执行周期总数 = " ANSI_FG_YELLOW "%llu" ANSI_NONE "\n",
           (unsigned long long)total_exec_cycles);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " IPC = " ANSI_FG_GREEN "%.6f" ANSI_NONE "\n", ipc);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 取指次数 = %llu\n",
           (unsigned long long)statistics_data.ifu_fetch);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 未取指周期数 = %llu\n",
           (unsigned long long)statistics_data.ifu_no_fetch);
    print_ifu_reason("等待读地址", statistics_data.ifu_ar_wait_cycles);
    print_ifu_reason("等待读数据", statistics_data.ifu_r_wait_cycles);
    print_ifu_reason("读地址握手", statistics_data.ifu_ar_fire_cycles);
    print_ifu_reason("访存阻塞", statistics_data.ifu_lsu_block_cycles);
    print_ifu_reason("指令提交切换", statistics_data.ifu_busy_cycles);
    print_ifu_reason("其他未取指周期", statistics_data.ifu_other_cycles);

    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 载入数据返回次数 = %llu\n",
           (unsigned long long)statistics_data.lsu_load_data);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 存储响应返回次数 = %llu\n",
           (unsigned long long)statistics_data.lsu_store_done);

    double average_load = statistics_data.load == 0
                        ? 0.0
                        : (double)statistics_data.lsu_load_latency /
                          statistics_data.load;
    double average_store = statistics_data.store == 0
                         ? 0.0
                         : (double)statistics_data.lsu_store_latency /
                           statistics_data.store;
    uint64_t memory_insts = statistics_data.load + statistics_data.store;
    double average_lsu = memory_insts == 0
                       ? 0.0
                       : (double)(statistics_data.lsu_load_latency +
                                  statistics_data.lsu_store_latency) /
                         memory_insts;
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 平均 load 延迟 = %.2f 周期\n", average_load);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 平均 store 延迟 = %.2f 周期\n", average_store);
    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 平均 LSU 延迟 = %.2f 周期\n", average_lsu);

    print_category("计算类指令", statistics_data.compute,
                   statistics_data.category_cycles[CLASS_COMPUTE]);
    print_category("载入指令", statistics_data.load,
                   statistics_data.category_cycles[CLASS_LOAD]);
    print_category("存储指令", statistics_data.store,
                   statistics_data.category_cycles[CLASS_STORE]);
    print_category("分支指令", statistics_data.branch,
                   statistics_data.category_cycles[CLASS_BRANCH]);
    print_category("跳转指令", statistics_data.jump,
                   statistics_data.category_cycles[CLASS_JUMP]);
    print_category("CSR 指令", statistics_data.csr,
                   statistics_data.category_cycles[CLASS_CSR]);
    print_category("系统指令", statistics_data.system,
                   statistics_data.category_cycles[CLASS_SYSTEM]);
    print_category("非法指令", statistics_data.illegal,
                   statistics_data.category_cycles[CLASS_ILLEGAL]);

    printf(ANSI_FG_BLUE "[statistics]" ANSI_NONE
           " 执行单元完成次数 = %llu\n",
           (unsigned long long)statistics_data.exu_complete);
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
