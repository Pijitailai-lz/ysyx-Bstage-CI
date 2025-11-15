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
#include <stdlib.h>  // 新增：用于动态分配内存

void init_monitor(int, char *[]);
void am_init_monitor();
void engine_start();
int is_exit_status_bad();

word_t expr(char *e, bool *success);

// 新增：定义错误信息结构体，用于存储每个错误的详情
typedef struct ErrorInfo {
  unsigned int line_num;    // 行号
  unsigned int expected;    // 预期结果
  unsigned int actual;      // 实际结果
  char expr_str[1024 * 16]; // 错误的表达式
  bool is_parse_error;      // 是否是解析错误（非计算错误）
} ErrorInfo;

int main(int argc, char *argv[]) {
  /* Initialize the monitor. */
#ifdef CONFIG_TARGET_AM
  am_init_monitor();
#else
  init_monitor(argc, argv);
#endif

  /*{
    FILE *fp = fopen("/home/lz/ysyx-workbench/nemu/tools/gen-expr/build/input", "r");
    if (fp != NULL) {
      char line[1024 * 16];
      unsigned int line_num = 0;
      unsigned int total_count = 0;
      unsigned int error_count = 0;

      // 动态分配错误信息数组（初始容量100，可扩展）
      ErrorInfo *errors = malloc(100 * sizeof(ErrorInfo));
      unsigned int error_capacity = 100;

      printf("===== 开始表达式批量测试 =====\n");
      printf("正在处理测试用例...（完成后将输出错误信息）\n");

      while (fgets(line, sizeof(line), fp) != NULL) {
        line_num++;
        line[strcspn(line, "\n\r")] = '\0';
        if (line[0] == '\0') continue; // 跳过空行
        total_count++;

        unsigned expected;
        char expr_str[1024 * 16];
        // 解析格式错误
        if (sscanf(line, "%u %[^\n\r]", &expected, expr_str) != 2) {
          // 扩展错误数组容量（如果不够）
          if (error_count >= error_capacity) {
            error_capacity *= 2;
            errors = realloc(errors, error_capacity * sizeof(ErrorInfo));
          }
          // 记录错误信息
          errors[error_count].line_num = line_num;
          errors[error_count].expected = 0;
          errors[error_count].actual = 0;
          strncpy(errors[error_count].expr_str, "格式错误（正确格式：结果 表达式）", sizeof(errors[error_count].expr_str)-1);
          errors[error_count].is_parse_error = true;
          error_count++;
          continue;
        }

        // 计算表达式
        bool success;
        word_t actual = expr(expr_str, &success);

        // 记录计算错误或解析错误
        if (!success || actual != expected) {
          if (error_count >= error_capacity) {
            error_capacity *= 2;
            errors = realloc(errors, error_capacity * sizeof(ErrorInfo));
          }
          errors[error_count].line_num = line_num;
          errors[error_count].expected = expected;
          errors[error_count].actual = succ    reg is_released;
    reg expect_release;ess ? actual : 0;
          strncpy(errors[error_count].expr_str, expr_str, sizeof(errors[error_count].expr_str)-1);
          errors[error_count].is_parse_error = !success;
          error_count++;
        }
      }

      // 测试结束，统一输出错误信息
      printf("\n===== 测试总结 =====\n");
      printf("总用例数：%u | 错误数：%u | 通过率：%.2f%%\n",
             total_count, error_count,
             total_count == 0 ? 0.0 : (1 - (double)error_count / total_count) * 100);

      // 输出所有错误详情
      if (error_count > 0) {
        printf("\n===== 错误详情 =====\n");
        for (unsigned int i = 0; i < error_count; i++) {
          if (errors[i].is_parse_error) {
            printf("第 %u 行：解析失败 | 表达式：%s\n",
                   errors[i].line_num, errors[i].expr_str);
          } else {
            printf("第 %u 行：结果不匹配 | 预期：%u | 实际：%u | 表达式：%s\n",
                   errors[i].line_num,
                   errors[i].expected,
                   errors[i].actual,
                   errors[i].expr_str);
          }
        }
      }

      // 释放动态分配的内存
      free(errors);
      fclose(fp);
    } else {
      printf("警告：未找到 input 测试文件，跳过表达式测试\n");
    }
  }*/

  /* Start engine. */
  engine_start();
  
  return is_exit_status_bad();
}
