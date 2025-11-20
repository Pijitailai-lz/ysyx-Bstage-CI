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
* See the Mulan PSL v2 for more details.
***************************************************************************************/

#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <assert.h>
#include <string.h>
#include <stdbool.h>

#define MAX_LEN 32         // 表达式最大长度（含结束符）
#define MAX_DEPTH 2        // 最大递归深度（避免括号嵌套过多）
#define NUM_CHOICE_WEIGHT 4// 生成数字的概率权重
#define OP_CHOICE_WEIGHT 3 // 生成二元运算的概率权重
#define PAREN_CHOICE_WEIGHT 1 // 生成括号表达式的概率权重

static char buf[MAX_LEN] = {};
static char code_buf[MAX_LEN + 128] = {};
static char *code_format =
"#include <stdio.h>\n"
"int main() { "
"  unsigned result = %s; "
"  printf(\"%%u\", result); "
"  return 0; "
"}";

static int pos = 0;
static char ops[] = "+-*/";  // 支持的二元运算符

// 随机选择一个数（1-100，避免数字过长占用字符）
static uint32_t gen_rand_num() {
  return (rand() % 100) + 1; // 1-100，单个数字最多3字符
}

// 检查剩余空间是否足够生成指定长度的内容
static bool has_enough_space(int need_len) {
  return (pos + need_len + 1) < MAX_LEN; // +1 预留结束符空间
}

// 生成单个数字（基础原子）
static void gen_num() {
  if (!has_enough_space(3)) return; // 数字最多3字符（100）
  pos += sprintf(buf + pos, "%u", gen_rand_num());
}

// 生成二元运算表达式（a op b）
static void gen_binary_op(int depth);

// 生成括号表达式（(expr)）
static void gen_parent_expr(int depth) {
  if (!has_enough_space(2)) return; // 至少需要 "( " 2字符
  if (depth >= MAX_DEPTH) return;  // 超过最大深度，不再嵌套

  buf[pos++] = '(';
  gen_binary_op(depth + 1);        // 括号内生成二元运算（递归深度+1）
  if (pos < MAX_LEN - 1) {
    buf[pos++] = ')';
  }
}

// 生成二元运算表达式（a op b）
static void gen_binary_op(int depth) {
  // 随机选择左侧 operand：数字 或 括号表达式
  int left_choice = rand() % (NUM_CHOICE_WEIGHT + PAREN_CHOICE_WEIGHT);
  if (left_choice < NUM_CHOICE_WEIGHT) {
    gen_num(); // 左侧为数字
  } else {
    gen_parent_expr(depth); // 左侧为括号表达式
  }

  // 检查是否有空间添加运算符和右侧 operand
  if (!has_enough_space(3)) return; // 至少需要 " op " 3字符（运算符+前后空格）

  // 选择二元运算符
  char op = ops[rand() % 4];
  buf[pos++] = ' ';
  buf[pos++] = op;
  buf[pos++] = ' ';

  // 随机选择右侧 operand：数字 或 括号表达式
  int right_choice = rand() % (NUM_CHOICE_WEIGHT + PAREN_CHOICE_WEIGHT);
  if (right_choice < NUM_CHOICE_WEIGHT) {
    gen_num(); // 右侧为数字
  } else {
    gen_parent_expr(depth); // 右侧为括号表达式
  }
}

// 生成最终表达式（入口函数）
static void gen_rand_expr() {
  pos = 0;
  memset(buf, 0, MAX_LEN);

  // 首次选择：数字 或 二元运算 或 括号表达式
  int first_choice = rand() % (NUM_CHOICE_WEIGHT + OP_CHOICE_WEIGHT + PAREN_CHOICE_WEIGHT);
  if (first_choice < NUM_CHOICE_WEIGHT) {
    gen_num(); // 纯数字（最简单场景）
  } else if (first_choice < NUM_CHOICE_WEIGHT + OP_CHOICE_WEIGHT) {
    gen_binary_op(0); // 二元运算（无递归深度）
  } else {
    gen_parent_expr(0); // 括号表达式（无递归深度）
  }

  // 确保表达式结尾合法（避免以运算符/括号结尾）
  if (pos > 0) {
    char last_char = buf[pos - 1];
    if (strchr(ops, last_char) != NULL || last_char == '(') {
      // 非法结尾，替换为数字
      pos -= 1;
      gen_num();
    }
  } else {
    // 空表达式，默认生成一个数字
    gen_num();
  }

  buf[pos] = '\0';
}

int main(int argc, char *argv[]) {
  // 必须传入命令行参数指定生成数量，否则报错
  if (argc != 2) {
    fprintf(stderr, "用法：%s <生成数量>\n", argv[0]);
    fprintf(stderr, "示例：%s 50 （生成50个表达式）\n", argv[0]);
    return 1;
  }

  // 解析命令行参数（生成数量）
  int loop = atoi(argv[1]);
  if (loop <= 0) {
    fprintf(stderr, "错误：生成数量必须是正整数\n");
    return 1;
  }

  // 初始化随机种子
  int seed = time(0);
  srand(seed);
  
  for (int i = 0; i < loop; i++) {
    gen_rand_expr();

    // 过滤超长表达式（保险起见）
    if (strlen(buf) >= MAX_LEN) {
      i--;
      continue;
    }

    // 生成C代码并编译运行
    sprintf(code_buf, code_format, buf);
    FILE *fp = fopen("/tmp/.code.c", "w");
    assert(fp != NULL);
    fputs(code_buf, fp);
    fclose(fp);

    // 编译（忽略警告）
    int ret = system("gcc /tmp/.code.c -o /tmp/.expr 2>/dev/null");
    if (ret != 0) {
      i--;
      continue;
    }

    // 执行并获取结果
    fp = popen("/tmp/.expr", "r");
    if (fp == NULL) {
      i--;
      continue;
    }

    unsigned result;
    int scan_ret = fscanf(fp, "%u", &result);
    pclose(fp);
    
    // 输出格式：结果 表达式（适配你的test命令）
    if (scan_ret == 1) {
      printf("%u %s\n", result, buf);
    }
  }

  // 清理临时文件（处理system函数返回值）
  int ret = system("rm -f /tmp/.code.c /tmp/.expr");
  (void)ret; // 显式忽略返回值，避免编译器警告

  return 0;
}
