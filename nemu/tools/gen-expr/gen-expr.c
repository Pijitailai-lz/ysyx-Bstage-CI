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

static int pos = 0;
static char ops[] = "+-*/";

// 生成0~n-1的随机数
static uint32_t choose(uint32_t n) {
  return rand() % n;
}

// 生成数字
static void gen_num() {
  if (pos >= 65536 - 10) return;
  pos += sprintf(buf + pos, "%d", choose(100) + 1);
}

// 递归生成表达式
static void gen_expr(int depth) {
  // 限制递归深度防止表达式过长
  if (depth >= 3 || choose(3) == 0) {
    gen_num();
    return;
  }

  switch (choose(3)) {
    case 0: 
      gen_num();
      break;
    case 1: 
      if (pos < 65536 - 10) {
        buf[pos++] = '(';
        gen_expr(depth + 1);
        buf[pos++] = ')';
      }
      break;
    default: 
      gen_expr(depth + 1);
      if (pos < 65536 - 3) {
        buf[pos++] = ops[choose(4)];
        gen_expr(depth + 1);
      }
      break;
  }
}

static void gen_rand_expr() {
  pos = 0;
  gen_expr(0);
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

    // 添加编译选项来处理除零等异常情况
    int ret = system("gcc -fno-trapping-math /tmp/.code.c -o /tmp/.expr 2>/dev/null");
    if (ret != 0) continue;

    fp = popen("/tmp/.expr", "r");
    if (fp == NULL) continue;

    unsigned result;
    ret = fscanf(fp, "%u", &result);
    pclose(fp);

    if (ret == 1) {
      printf("%u %s\n", result, buf);
    }
  }
  return 0;
}
