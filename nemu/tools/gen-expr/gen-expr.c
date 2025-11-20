/***************************************************************************************
* Copyright (c) 2014-2024 Zihao Yu, Nanjing University
*
* NEMU is licensed under Mulan PSL v2.
* You can use this software according to the terms and conditions of the Mulan PSL v2.
* You may obtain a copy of Mulan PSL v2 at:
*          http://license.coscl.org.cn/MulanPSL2
*
* THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
* EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
* MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
*
* See the Mulan PSL v2 for more details.
***************************************************************************************/

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <assert.h>
#include <string.h>
#include <limits.h>
#include <sys/wait.h>

// 定义表达式最大有效长度（不含空格）
#define MAX_EXPR_LEN 32
// 缓冲区要比最大表达式长，因为要包含空格
#define BUF_SIZE (MAX_EXPR_LEN * 2)

static char buf[BUF_SIZE] = {};
static char code_buf[BUF_SIZE + 128] = {};
static char *code_format =
"#include <stdio.h>\n"
"int main() { "
"  unsigned result = %s; "
"  printf(\"%%u\", result); "
"  return 0; "
"}";

// buf_ptr 跟踪当前写入位置, expr_len 跟踪非空格字符的长度
static char *buf_ptr = NULL;
static char *buf_end = buf + sizeof(buf);
static int expr_len = 0;

#define MAX_DEPTH 10

static int choose(int n) {
  return rand() % n;
}

// 生成空格，但不增加 expr_len
static void gen_space() {
  if (buf_ptr >= buf_end) return;
  int size = choose(3); // 减少空格数量，最多2个
  for (int i = 0; i < size; i++) {
    *buf_ptr++ = ' ';
  }
}

// 生成数字，增加 expr_len
static void gen_num() {
  if (buf_ptr >= buf_end || expr_len >= MAX_EXPR_LEN) return;
  // 生成1-3位的数字，确保长度可控
  int num_digits = choose(3) + 1; // 1, 2, 或 3位
  int max_num = 1;
  for (int i = 0; i < num_digits; i++) max_num *= 10;
  int num = choose(max_num - 1) + 1; // 避免生成0

  int n_writes = snprintf(buf_ptr, buf_end - buf_ptr, "%d", num);
  if (n_writes > 0) {
    buf_ptr += n_writes;
    expr_len += n_writes; // 更新有效长度
  }
  gen_space();
}

// 生成单个字符，增加 expr_len
static void gen_char(char c) {
  if (buf_ptr + 1 >= buf_end || expr_len >= MAX_EXPR_LEN) return;
  *buf_ptr++ = c;
  expr_len++; // 更新有效长度
}

static char ops[] = {'+', '-', '*', '/'};
// 生成运算符，增加 expr_len
static void gen_rand_op() {
  int op_index = choose(sizeof(ops)/sizeof(ops[0]));
  gen_char(ops[op_index]);
  gen_space();
}

// 前向声明
static void gen_rand_expr(int depth);

// 用于预估子表达式长度的辅助函数
// 这是一个简化的预估，假设每个子表达式至少需要1个字符
static int estimate_subexpr_len(int depth) {
  // 深度越深，预估长度越长，以鼓励尽早停止
  return (MAX_DEPTH - depth) * 2;
}

static void gen_rand_expr(int depth) {
  // 1. 检查递归深度和当前长度
  if (depth >= MAX_DEPTH || expr_len >= MAX_EXPR_LEN) {
    gen_num();
    return;
  }

  int choice;

  // 2. 智能选择生成策略
  // 如果剩余长度不多，倾向于生成简单的表达式
  int remaining_len = MAX_EXPR_LEN - expr_len;

  // 预估生成二元运算所需的最小长度 (expr op expr)
  // 假设每个子表达式至少需要 estimate_subexpr_len 个字符，加上运算符1个
  int min_binary_len = estimate_subexpr_len(depth + 1) + 1 + estimate_subexpr_len(depth + 1);

  // 预估生成括号表达式所需的最小长度 ((expr))
  // 内部表达式长度 + 2个括号
  int min_parent_len = 2 + estimate_subexpr_len(depth + 1);

  if (remaining_len < min_binary_len && remaining_len < min_parent_len) {
    // 剩余长度不足以生成复杂表达式，直接生成数字
    gen_num();
    return;
  } else if (remaining_len < min_binary_len) {
    // 只能生成括号表达式或数字
    choice = choose(2); // 0: num, 1: parent
  } else if (remaining_len < min_parent_len) {
    // 只能生成二元运算或数字
    choice = choose(2); // 0: num, 2: binary (mapped to 1)
    if (choice == 1) choice = 2;
  } else {
    // 长度充足，随机选择所有可能性
    choice = choose(3);
  }


  // 3. 根据选择生成表达式
  switch (choice) {
    case 0: // 生成数字
      gen_num();
      break;
    case 1: // 生成括号表达式
      if (expr_len + 2 > MAX_EXPR_LEN) { // 检查括号本身是否会超限
        gen_num();
        break;
      }
      gen_char('(');
      gen_space();
      gen_rand_expr(depth + 1);
      gen_char(')');
      gen_space();
      break;
    default: // 生成二元运算
      gen_rand_expr(depth + 1);
      gen_rand_op();
      gen_rand_expr(depth + 1);
      break;
  }
}

int main(int argc, char *argv[]) {
  int seed = time(0);
  srand(seed);
  int loop = 1;
  if (argc > 1) {
    sscanf(argv[1], "%d", &loop);
  }

  for (int i = 0; i < loop; i++) {
    // 每次循环重置状态
    buf_ptr = buf;
    expr_len = 0;
    memset(buf, 0, sizeof(buf));

    gen_rand_expr(0);

    // 确保至少生成了一个数字
    if (buf_ptr == buf) {
      gen_num();
    }

    // 调试：打印表达式及其有效长度
    // printf("Expr: '%s' (Len: %d)\n", buf, expr_len);

    sprintf(code_buf, code_format, buf);
    FILE *fp = fopen("/tmp/.code.c", "w");
    assert(fp != NULL);
    fputs(code_buf, fp);
    fclose(fp);

    int ret = system("gcc -Wall -Werror /tmp/.code.c -o /tmp/.expr 2>/dev/null");
    if (ret != 0) continue;

    fp = popen("/tmp/.expr", "r");
    assert(fp != NULL);
    unsigned result;
    int scan_ret = fscanf(fp, "%u", &result);
    int exit_status = pclose(fp);

    if (WIFEXITED(exit_status) && WEXITSTATUS(exit_status) == 0 && scan_ret == 1) {
      printf("%u %s\n", result, buf);
    } else {
      // printf("Invalid expr: %s\n", buf); // 调试用
    }
  }

  return 0;
}
