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

// this should be enough
static char buf[65536] = {};
static char code_buf[65536 + 128] = {}; // a little larger than `buf`
static char *code_format =
"#include <stdio.h>\n"
"int main() { "
"  unsigned result = %s; "
"  printf(\"%%u\", result); "
"  return 0; "
"}";

// 新增：全局变量与宏定义（优化参数）
static int pos = 0;
#define MAX_DEPTH 3                  // 降低递归深度，减少复杂运算
#define MAX_NUM 100                  // 缩小数字范围（1~100），减少溢出
static char ops[] = "+-*/";

// 生成0~n-1的随机数
static uint32_t choose(uint32_t n) {
  assert(n > 0);
  return rand() % n;
}

// 生成1~MAX_NUM的非零数字（缩小范围，减少溢出）
static void gen_num() {
  if (pos >= 65536 - 5) return;
  pos += sprintf(buf + pos, "%d", choose(MAX_NUM) + 1); // 1~100
}

// 随机插入空格（保持不变）
static void gen_space() {
  if (pos >= 65536 - 2) return;
  if (choose(2) == 0) {
    buf[pos++] = ' ';
  }
}

// 生成随机运算符（增加对除法的额外限制）


// 递归生成表达式（强化除零防护）
static void gen_expr(int depth) {
  if (depth >= MAX_DEPTH) {
    gen_num();
    return;
  }

  // 提高生成数字的概率（减少复杂表达式）
  int rule = choose(4); // 0~3，规则0概率更高
  if (rule >= 3) rule = 2; // 规则2概率降低

  switch (rule) {
    case 0: // 生成数字（概率最高）
      gen_num();
      break;

    case 1: // 生成 (表达式)
      if (pos >= 65536 - 10) break;
      buf[pos++] = '(';
      gen_space();
      gen_expr(depth + 1);
      gen_space();
      buf[pos++] = ')';
      break;

    default: // 生成 表达式 运算符 表达式
      gen_expr(depth + 1);
      gen_space();
      char op = ops[choose(4)]; // 先暂存运算符
      // 若为除法，强制右表达式生成较大数字（降低嵌套除零可能）
      if (op == '/') {
        buf[pos++] = op;
        gen_space();
        // 右表达式生成 50~MAX_NUM（减少小数字嵌套除法为0的可能）
        if (pos >= 65536 - 5) return;
        pos += sprintf(buf + pos, "%d", 50 + choose(MAX_NUM - 50));
      } else {
        buf[pos++] = op;
        gen_space();
        gen_expr(depth + 1);
      }
      break;
  }
}

// 生成入口函数（保持不变）
static void gen_rand_expr() {
  pos = 0;
  gen_expr(0);
  if (pos >= 65536 - 1) pos = 65535;
  buf[pos] = '\0';
}

int main(int argc, char *argv[]) {
  int seed = time(0);
  srand(seed);
  int loop = 1;
  if (argc > 1) {
    sscanf(argv[1], "%d", &loop);
  }
  int i;
  for (i = 0; i < loop; i ++) {
    gen_rand_expr();

    sprintf(code_buf, code_format, buf);

    FILE *fp = fopen("/tmp/.code.c", "w");
    assert(fp != NULL);
    fputs(code_buf, fp);
    fclose(fp);

    int ret = system("gcc /tmp/.code.c -o /tmp/.expr 2>/dev/null"); // 屏蔽编译警告
    if (ret != 0) continue; // 编译失败则跳过

    fp = popen("/tmp/.expr", "r");
    assert(fp != NULL);

    unsigned result; // 用unsigned接收，避免溢出警告
    ret = fscanf(fp, "%u", &result);
    pclose(fp);

    printf("%u %s\n", result, buf);
  }
  return 0;
}