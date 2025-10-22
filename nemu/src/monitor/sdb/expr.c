/***************************************************************************************
* Copyright (c) 2014-2024 Zihao Yu, Nanjing University
*
* NEMU 根据 Mulan PSL v2 协议授权。
* 您可以根据 Mulan PSL v2 的条款和条件使用本软件。
* 您可以在以下地址获取 Mulan PSL v2 的副本：
*          http://license.coscl.org.cn/MulanPSL2
*
* 本软件按"原样"提供，不提供任何形式的担保，无论是明示的还是暗示的，
* 包括但不限于不侵权、适销性或适用于特定用途的担保。
*
* 有关 Mulan PSL v2 的更多详情，请参阅上述链接。
***************************************************************************************/

#include <isa.h>

/* 我们使用 POSIX 正则表达式函数来处理正则表达式。
 * 输入 'man regex' 可以查看更多关于 POSIX 正则函数的信息。
 */
#include <regex.h>

enum {
  TK_NOTYPE = 256,  // 无类型（用于不需要处理的符号，如空格）
  TK_EQ,            // 等于（==）
  TK_NUM,           // 表示十进制整数

  /*  TODO: 添加更多的令牌类型 */

};

static struct rule {
  const char *regex;    // 正则表达式
  int token_type;       // 匹配到的令牌类型
} rules[] = {

  /*  TODO: 添加更多规则。
   *  注意不同规则的优先级顺序。
   */

  {" +", TK_NOTYPE},    // 空格（匹配一个或多个空格）
  {"\\(", '('},         // 左括号
  {"\\)", ')'},         // 右括号
  {"[0-9]+", TK_NUM},  //  匹配十进制整数（1个或多个数字）
  {"==", TK_EQ},        // 等于运算符
  {"\\*", '*'},        // 乘号
  {"/", '/'},          // 除号
  {"\\+", '+'},         // 加号
  {"-", '-'},          // 减号
  
};

#define NR_REGEX ARRLEN(rules)  // 正则规则的数量

static regex_t re[NR_REGEX] = {};  // 存储编译后的正则表达式

/* 规则会被多次使用。
 * 因此我们在使用前只编译一次。
 */
void init_regex() {
  int i;
  char error_msg[128];  // 存储正则编译错误信息
  int ret;

  for (i = 0; i < NR_REGEX; i ++) {
    // 编译正则表达式，REG_EXTENDED 表示使用扩展正则语法
    ret = regcomp(&re[i], rules[i].regex, REG_EXTENDED);
    if (ret != 0) {
      // 若编译失败，获取错误信息并报错
      regerror(ret, &re[i], error_msg, 128);
      panic("正则表达式编译失败: %s\n%s", error_msg, rules[i].regex);
    }
  }
}

typedef struct token {
  int type;       // 令牌类型（如 '+'、TK_EQ 等）
  char str[32];   // 令牌对应的字符串
} Token;

static Token tokens[32] __attribute__((used)) = {};  // 存储解析出的令牌
static int nr_token __attribute__((used))  = 0;      // 令牌的数量

static bool make_token(char *e) {
  int position = 0;  // 当前处理到的字符串位置
  int i;
  regmatch_t pmatch;  // 存储正则匹配结果

  nr_token = 0;  // 重置令牌数量

  while (e[position] != '\0') {  // 循环处理直到字符串结束
    /* 逐个尝试所有规则 */
    for (i = 0; i < NR_REGEX; i ++) {
      // 检查从当前位置开始是否匹配规则 i
      if (regexec(&re[i], e + position, 1, &pmatch, 0) == 0 && pmatch.rm_so == 0) {
        char *substr_start = e + position;  // 匹配到的子串起始位置
        int substr_len = pmatch.rm_eo;      // 匹配到的子串长度

        Log("匹配规则 rules[%d] = \"%s\"，位置 %d，长度 %d：%.*s",
            i, rules[i].regex, position, substr_len, substr_len, substr_start);

        position += substr_len;  // 移动位置到匹配子串的末尾

        /*  TODO: 现在识别到了一个新令牌，类型是 rules[i].token_type。
         *  添加代码将令牌记录到 tokens 数组中。
         *  对于某些类型的令牌，可能需要执行额外操作。
         */

        switch (rules[i].token_type) {
          case TK_NOTYPE: break; // 空格不需要记录
          default: 
            if (nr_token >= 32) {
              printf("令牌数量超过上限\n");
              return false;
            }
            
            if(substr_len>31){
              printf("字符串长度超过上限\n");
              return false;
            }
            tokens[nr_token].type = rules[i].token_type;
            strncpy(tokens[nr_token].str, substr_start,substr_len);
            tokens[nr_token].str[substr_len] = '\0';
            nr_token++; 
          
          break;
        }

        break;  // 匹配到一个规则后，跳出循环尝试下一个位置
      }
    }

    // 如果所有规则都不匹配，说明表达式有错误
    if (i == NR_REGEX) {
      printf("在位置 %d 处没有匹配的规则\n%s\n%*.s^\n", position, e, position, "");
      return false;
    }
  }

  return true;  // 令牌解析成功
}


word_t expr(char *e, bool *success) {
  if (!make_token(e)) {  // 先进行词法分析，将字符串转换为令牌
    *success = false;
    return 0;
  }

  /*  TODO: 添加代码计算表达式的值。 */
  TODO();

  return 0;
}