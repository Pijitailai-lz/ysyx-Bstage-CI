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

#include "sdb.h"
#include <cpu/cpu.h>

#define NR_WP 32
#define EXPR_LEN 32

static WP wp_pool[NR_WP] = {};
static WP *head = NULL, *free_ = NULL;
static int wp_count = 0;   // 用于生成唯一序号（从1开始）

void init_wp_pool() {
  int i;
  for (i = 0; i < NR_WP; i++) {
    wp_pool[i].NO = 0;  // 初始序号无效（0表示未使用）
    // 串联空闲节点：当前节点的next指向下一个节点
    wp_pool[i].next = (i == NR_WP - 1) ? NULL : &wp_pool[i + 1];
    memset(wp_pool[i].expr, 0, EXPR_LEN);  // 初始化表达式为空
    wp_pool[i].old_val = 0;
  }

  head = NULL;
  free_ = wp_pool;  // 初始时所有节点都在空闲链表
  wp_count = 1;     // 序号从1开始分配
}

/* TODO: Implement the functionality of watchpoint */

/* 从空闲链表获取一个监视点节点 */
WP* new_wp() {
  // 检查是否有空闲节点
  assert(free_ != NULL && "No free watchpoints available");

  // 从空闲链表头部取一个节点
  WP *wp = free_;
  free_ = free_->next;  // 空闲链表头后移

  // 初始化新节点：分配唯一序号
  wp->NO = wp_count++;
  wp->next = NULL;  // 新节点暂时不链接到在用链表（由调用者处理）

  return wp;
}


/* 将监视点节点归还给空闲链表 */
void free_wp(WP *wp) {
  if (wp == NULL) return;

  // 从在用链表中移除该节点
  if (head == wp) {
    // 若为头节点，直接更新head
    head = head->next;
  } else {
    // 查找前驱节点，断开链接
    WP *prev = head;
    while (prev != NULL && prev->next != wp) {
      prev = prev->next;
    }
    if (prev != NULL) {
      prev->next = wp->next;  // 跳过当前节点
    }
  }

  // 将节点插入空闲链表头部
  wp->next = free_;
  free_ = wp;

  // 重置节点信息（可选，增强安全性）
  wp->NO = 0;
  memset(wp->expr, 0, EXPR_LEN);
  wp->old_val = 0;
}

WP* find_wp_by_no(int no) {
  WP *wp = head;
  while (wp != NULL) {
    if (wp->NO == no) {
      return wp;  // 找到对应序号的监视点
    }
    wp = wp->next;
  }
  return NULL;  // 未找到
}

// 获取监视点链表头节点
WP* get_head() {
  return head;
}

// 设置监视点链表头节点
void set_head(WP *new_head) {
  head = new_head;
}

void check_watchpoints() {
  WP *wp = get_head();
  bool hit = false;
  
  while (wp != NULL) {
    bool success;
    uint32_t new_val = expr(wp->expr, &success);
    
    if (success && new_val != wp->old_val) {
      // 值发生变化，触发监视点
      printf("Watchpoint %d: %s\n", wp->NO, wp->expr);
      printf("Old value = 0x%08x\n", wp->old_val);
      printf("New value = 0x%08x\n", new_val);
      
      // 更新旧值
      wp->old_val = new_val;
      
      // 设置程序状态为暂停
      nemu_state.state = NEMU_STOP;
      hit = true;
    }
    
    wp = wp->next;
  }
  
  if (hit) {
    printf("Program stopped at watchpoint\n");
  }
}