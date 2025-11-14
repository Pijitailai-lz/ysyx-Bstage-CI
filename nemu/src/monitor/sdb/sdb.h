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

#ifndef __SDB_H__
#define __SDB_H__

#include <common.h>

word_t expr(char *e, bool *success);

#define EXPR_LEN 32

// 监视点结构体定义
typedef struct watchpoint {
  int NO;
  struct watchpoint *next;
  char expr[EXPR_LEN];
  uint32_t old_val;
} WP;

// 函数声明
WP* new_wp();
void free_wp(WP *wp);
WP* find_wp_by_no(int no); 
WP* get_head(); // 获取监视点链表头节点
void set_head(WP *new_head); // 设置监视点链表头节点
// 监视点触发检查接口（供 cpu-exec.c 调用）
void check_watchpoints();

#endif