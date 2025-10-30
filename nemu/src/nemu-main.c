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

#include <common.h>
#include <stdio.h>
#include <string.h>

void init_monitor(int, char *[]);
void am_init_monitor();
void engine_start();
int is_exit_status_bad();

word_t expr(char *e, bool *success);

int main(int argc, char *argv[]) {
  /* Initialize the monitor. */
#ifdef CONFIG_TARGET_AM
  am_init_monitor();
#else
  init_monitor(argc, argv);
#endif

  {
    FILE *fp = fopen("/home/lz/ysyx-workbench/nemu/tools/gen-expr/build/input", "r");
    if (fp != NULL) {
      char line[1024 * 16];
      unsigned int line_num = 0;
      unsigned int error_count = 0;

      printf("===== 开始表达式批量测试 =====\n");
      while (fgets(line, sizeof(line), fp) != NULL) {
        line_num++;
        line[strcspn(line, "\n\r")] = '\0';
        if (line[0] == '\0') continue;

        unsigned expected;
        char expr_str[1024 * 16];
        if (sscanf(line, "%u %[^\n\r]", &expected, expr_str) != 2) {
          printf("第 %u 行：格式错误\n", line_num);
          error_count++;
          continue;
        }

        bool success;
        word_t actual = expr(expr_str, &success);

        // 【新增：输出错误的具体表达式】
        if (!success || actual != expected) {
          printf("第 %u 行 | 预期：%u | 实际：%u | 表达式：%s\n",
                 line_num, expected, success ? actual : 0, expr_str);
          error_count++;
        }
      }

      printf("\n===== 测试完成 =====\n");
      printf("总用例数：%u | 错误数：%u\n", line_num, error_count);
      printf("通过率：%.2f%%\n", line_num == 0 ? 0.0 : (1 - (double)error_count / line_num) * 100);
      fclose(fp);
    } else {
      printf("警告：未找到 input 测试文件，跳过表达式测试\n");
    }
  }

  /* Start engine. */
  engine_start();
  
  return is_exit_status_bad();
}
