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
// 【新添加】必要头文件
#include <stdio.h>
#include <string.h>

void init_monitor(int, char *[]);
void am_init_monitor();
void engine_start();
int is_exit_status_bad();

// 【新添加】声明表达式求值函数
word_t expr(char *e, bool *success);

int main(int argc, char *argv[]) {
  /* Initialize the monitor. */
#ifdef CONFIG_TARGET_AM
  am_init_monitor();
#else
  init_monitor(argc, argv);
#endif

  // 【新添加：表达式测试代码开始 - 后续无需时直接注释此段】
  {
    // 打开测试用例文件（使用绝对路径）
    FILE *fp = fopen("/home/lz/ysyx-workbench/nemu/tools/gen-expr/build/input", "r");
    if (fp != NULL) {
      char line[1024 * 16];
      unsigned int line_num = 0;
      unsigned int error_count = 0;

      printf("===== 开始表达式批量测试 =====\n");
      // 逐行读取测试用例
      while (fgets(line, sizeof(line), fp) != NULL) {
        line_num++;
        // 去除行尾换行符
        line[strcspn(line, "\n\r")] = '\0';
        // 跳过空行
        if (line[0] == '\0') continue;

        // 解析 "预期结果 表达式" 格式
        unsigned expected;
        char expr_str[1024 * 16];
        if (sscanf(line, "%u %[^\n\r]", &expected, expr_str) != 2) {
          printf("第 %u 行：格式错误（正确格式：结果 表达式）\n", line_num);
          error_count++;
          continue;
        }

        // 调用 expr 函数求值
        bool success;
        word_t actual = expr(expr_str, &success);

        // 结果校验与输出
        if (!success) {
          printf("第 %u 行：表达式解析失败 | 表达式：%s\n", line_num, expr_str);
          error_count++;
        } else if (actual != expected) {
          printf("第 %u 行：结果不匹配 | 预期：%u | 实际：%u | 表达式：%s\n",
                 line_num, expected, actual, expr_str);
          error_count++;
        }
      }

      // 测试总结
      printf("\n===== 测试完成 =====\n");
      printf("总用例数：%u | 错误数：%u\n", line_num, error_count);
      printf("通过率：%.2f%%\n", line_num == 0 ? 0.0 : (1 - (double)error_count / line_num) * 100);
      fclose(fp);
    } else {
      printf("警告：未找到 input 测试文件，跳过表达式测试\n");
    }
  }
  // 【新添加：表达式测试代码结束】

  /* Start engine. */
  engine_start();
  
  return is_exit_status_bad();
}
