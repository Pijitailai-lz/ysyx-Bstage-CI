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

static char buf[65536] = {};
static char code_buf[65536 + 128] = {};
static char *code_format =
"#include <stdio.h>\n"
"int main() { "
"  unsigned result = %s; "
"  printf(\"%%u\", result); "
"  return 0; "
"}";

static int pos = 0;
static char ops[] = "+-*/";

static uint32_t choose(uint32_t n) {
  return rand() % n;
}

static void gen_num() {
  pos += sprintf(buf + pos, "%u", choose(100) + 1);
}

static void gen(char c) {
  buf[pos++] = c;
}

static void gen_rand_expr() {
  // 限制表达式长度，避免过长
  if (pos > 1000) {
    gen_num();
    return;
  }
  
  // 限制递归深度
  static int depth = 0;
  if (depth > 10) {
    gen_num();
    return;
  }
  
  switch (choose(3)) {
    case 0: 
      gen_num(); 
      break;
    case 1: 
      gen('('); 
      depth++;
      gen_rand_expr(); 
      depth--;
      gen(')'); 
      break;
    default: 
      depth++;
      gen_rand_expr(); 
      depth--;
      gen(' ');
      gen(ops[choose(4)]); 
      gen(' ');
      depth++;
      gen_rand_expr(); 
      depth--;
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
  
  int i;
  for (i = 0; i < loop; i ++) {
    pos = 0;
    gen_rand_expr();
    buf[pos] = '\0';

    // 确保表达式不会太长
    if (strlen(buf) > 1000) {
      continue;
    }

    sprintf(code_buf, code_format, buf);

    FILE *fp = fopen("/tmp/.code.c", "w");
    assert(fp != NULL);
    fputs(code_buf, fp);
    fclose(fp);

    // 使用编译选项避免除零错误
    int ret = system("gcc -Wall -Werror /tmp/.code.c -o /tmp/.expr 2>/dev/null");
    if (ret != 0) continue;

    fp = popen("/tmp/.expr", "r");
    assert(fp != NULL);

    unsigned result;
    int scan_ret = fscanf(fp, "%u", &result);
    pclose(fp);
    
    if (scan_ret == 1) {
      printf("%u %s\n", result, buf);
    }
  }
  return 0;
}
