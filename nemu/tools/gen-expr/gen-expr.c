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

static char buf[65536] = {};
static char code_buf[65536 + 128] = {}; 
static char *code_format =
"#include <stdio.h>\n"
"int main() { "
"  unsigned result = %s; "
"  printf(\"%%u\", result); "
"  return 0; "
"}";
static char *buf_start = NULL;
static char *buf_end = buf + sizeof(buf);
#define MAX_DEPTH 10

static int choose(int n) {
  return rand() % n;
}

static void gen_space() {
  if (buf_start >= buf_end) return;
  int size = choose(4);
  int n_writes = snprintf(buf_start, buf_end - buf_start, "%*s", size, "");
  if (n_writes > 0) buf_start += n_writes;
}

static void gen_num() {
  if (buf_start >= buf_end) return;
  int num = choose(UCHAR_MAX + 1);
  int n_writes = snprintf(buf_start, buf_end - buf_start, "%d", num);
  if (n_writes > 0) buf_start += n_writes;
  gen_space();
}

static void gen_char(char c) {
  if (buf_start + 1 >= buf_end) return;
  *buf_start++ = c;
}

static char ops[] = {'+', '-', '*', '/'};
static void gen_rand_op() {
  int op_index = choose(sizeof(ops)/sizeof(ops[0]));
  gen_char(ops[op_index]);
  gen_space();
}

static void gen_rand_expr(int depth) {
  if (depth >= MAX_DEPTH) {
    gen_num();
    return;
  }

  switch (choose(3)) {
  case 0:
    gen_num();
    break;
  case 1:
    gen_char('(');
    gen_space();
    gen_rand_expr(depth + 1);
    gen_char(')');
    gen_space();
    break;
  default:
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
    buf_start = buf;
    memset(buf, 0, sizeof(buf));
    
    gen_rand_expr(0);
    
    if (buf_start == buf) {
      gen_num();
    }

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
      continue;
    }
  }
  
  return 0;
}
