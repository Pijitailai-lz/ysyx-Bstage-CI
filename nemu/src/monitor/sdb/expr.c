/***************************************************************************************
* Copyright (c) 2014-2024 Zihao Yu, Nanjing University
*
* NEMU 根据 Mulan PSL v2 协议授权。
* 您可以根据 Mulan PSL v2 的条款和条件使用本软件。
* 您可以在以下地址获取 Mulan PSL v2 的副本:
*          http://license.coscl.org.cn/MulanPSL2
*
* 本软件按"原样"提供,不提供任何形式的担保,无论是明示的还是暗示的,
* 包括但不限于不侵权、适销性或适用于特定用途的担保。
*
* 有关 Mulan PSL v2 的更多详情,请参阅上述链接。
***************************************************************************************/

#include <isa.h>

/* 我们使用 POSIX 正则表达式函数来处理正则表达式。
 * 输入 'man regex' 可以查看更多关于 POSIX 正则函数的信息。
 */
#include <regex.h>

enum {
  TK_NOTYPE = 256,  // 无类型（用于不需要处理的符号,如空格)
  TK_EQ,            // 等于（==)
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

  {" +", TK_NOTYPE},    // 空格（匹配一个或多个空格)
  {"\\(", '('},         // 左括号
  {"\\)", ')'},         // 右括号
  {"[0-9]+", TK_NUM},  //  匹配十进制整数（1个或多个数字)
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
    // 编译正则表达式,REG_EXTENDED 表示使用扩展正则语法
    ret = regcomp(&re[i], rules[i].regex, REG_EXTENDED);
    if (ret != 0) {
      // 若编译失败,获取错误信息并报错
      regerror(ret, &re[i], error_msg, 128);
      panic("正则表达式编译失败: %s\n%s", error_msg, rules[i].regex);
    }
  }
}

typedef struct token {
  int type;       // 令牌类型（如 '+'、TK_EQ 等)
  char str[32];   // 令牌对应的字符串
} Token;

static Token tokens[1024] __attribute__((used)) = {};  // 存储解析出的令牌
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

        Log("匹配规则 rules[%d] = \"%s\",位置 %d,长度 %d:%.*s",
            i, rules[i].regex, position, substr_len, substr_len, substr_start);

        position += substr_len;  // 移动位置到匹配子串的末尾

        /*  TODO: 现在识别到了一个新令牌,类型是 rules[i].token_type。
         *  添加代码将令牌记录到 tokens 数组中。
         *  对于某些类型的令牌,可能需要执行额外操作。
         */

        switch (rules[i].token_type) {
          case TK_NOTYPE: break; // 空格不需要记录
          default: 
            if (nr_token >= 1024) {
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

        break;  // 匹配到一个规则后,跳出循环尝试下一个位置
      }
    }

    // 如果所有规则都不匹配,说明表达式有错误
    if (i == NR_REGEX) {
      printf("在位置 %d 处没有匹配的规则\n%s\n%*.s^\n", position, e, position, "");
      return false;
    }
  }

  return true;  // 令牌解析成功
}

// 【新增】提前声明 eval 函数，解决隐式声明错误
static word_t eval(int p, int q, bool *success);

// 【修改】增强括号匹配的鲁棒性，忽略括号内的其他令牌干扰
static bool check_parentheses(int p, int q, bool *success) {
  // 1. 首先判断首尾是否为括号
  if (tokens[p].type != '(' || tokens[q].type != ')') {
    return false;  // 不是首尾括号,直接返回 false
  }

  // 2. 检查括号是否平衡（核心修改：严格计数括号，忽略其他令牌）
  int cnt = 0;  // 括号计数器:左括号+1,右括号-1
  for (int i = p; i <= q; i++) {
    if (tokens[i].type == '(') {
      cnt++;
    } else if (tokens[i].type == ')') {
      cnt--;
    }

    // 中途 cnt 为负:右括号多于左括号,括号不匹配（非法表达式)
    if (cnt < 0) {
      printf("括号不匹配:位置 %d 处右括号多余\n", i);
      *success = false;
      return false;
    }
  }

  // 3. 最终 cnt 为 0:括号完全匹配；否则不匹配（非法表达式)
  if (cnt != 0) {
    printf("括号不匹配:左括号数量为 %d,右括号数量为 %d\n", (cnt + (q-p+1))/2, (q-p+1 - cnt)/2);
    *success = false;
    return false;
  }

  // 4. 额外检查：确保括号内的表达式解析合法（递归验证）
  bool inner_success = true;
  eval(p + 1, q - 1, &inner_success);
  if (!inner_success) {
    *success = false;
    return false;
  }

  // 5. 首尾是匹配的括号,返回 true
  return true;
}

// 辅助函数:获取运算符优先级（数字越小优先级越低)
static int get_priority(int op_type) {
  switch (op_type) {
    case '+': case '-': return 1;  // 加减优先级最低
    case '*': case '/': return 2;  // 乘除优先级更高
    case TK_EQ: return 0;          // 等于运算符优先级最低（可选,若需要支持)
    default: return -1;            // 非运算符
  }
}

// 递归求值函数:计算 tokens[p..q] 区间的表达式值
static word_t eval(int p, int q, bool *success) {
  *success = true;

  // 1. 边界情况:无效区间（p > q)
  if (p > q) {
    printf("错误:无效的表达式区间(p = %d > q = %d)\n", p, q);
    *success = false;
    return 0;
  }

  // 2. 基础情况:单个令牌（必须是数字)
  if (p == q) {
    if (tokens[p].type != TK_NUM) {
      printf("错误:单个令牌不是数字（%s)\n", tokens[p].str);
      *success = false;
      return 0;
    }
    // 将字符串转换为 word_t 类型（NEMU 中的无符号整数)
    char *endptr;
    word_t val = strtoul(tokens[p].str, &endptr, 10);
    // 检查转换是否成功（避免非数字字符)
    if (*endptr != '\0') {
      printf("错误:数字转换失败（%s 包含非数字字符)\n", tokens[p].str);
      *success = false;
      return 0;
    }
    return val;
  }

  // 3. 括号处理:若被匹配的括号包围,递归计算内部
  if (check_parentheses(p, q, success)) {
    if (!*success) return 0;
    return eval(p + 1, q - 1, success);
  }

  // 4. 查找主运算符（优先级最低、最右边的运算符)
  int main_op = -1;          // 主运算符的索引
  int min_priority = 3;      // 初始优先级（高于所有运算符)
  int cnt = 0;               // 括号计数器:忽略括号内的运算符

  for (int i = p; i <= q; i++) {
    if (tokens[i].type == '(') {
      cnt++;
    } else if (tokens[i].type == ')') {
      cnt--;
    } else if (cnt == 0) {  // 只考虑括号外的运算符
      int priority = get_priority(tokens[i].type);
      if (priority != -1) {  // 是合法运算符
        // 优先级更低 或 优先级相同但位置更靠右（保证左结合性)
        if (priority < min_priority || (priority == min_priority && i > main_op)) {
          min_priority = priority;
          main_op = i;
        }
      }
    }
  }

  // 未找到主运算符（表达式非法)
  if (main_op == -1) {
    printf("错误:表达式非法（区间 %d..%d 未找到有效运算符)\n", p, q);
    *success = false;
    return 0;
  }

  // 5. 递归计算左右子表达式
  word_t left_val = eval(p, main_op - 1, success);
  if (!*success) return 0;

  word_t right_val = eval(main_op + 1, q, success);
  if (!*success) return 0;

  // 6. 根据主运算符计算结果
  switch (tokens[main_op].type) {
    case '+':
      return left_val + right_val;
    case '-':
      return left_val - right_val;
    case '*':
      return left_val * right_val;
    case '/':
      if (right_val == 0) {
        printf("错误:除数为 0\n");
        *success = false;
        return 0;
      }
      return left_val / right_val;  // 无符号除法（符合 NEMU 要求)
    case TK_EQ:
      return (left_val == right_val) ? 1 : 0;  // 等于运算符返回 1或 0
    default:
      printf("错误:未知运算符（类型 %d)\n", tokens[main_op].type);
      *success = false;
      return 0;
  }
}

word_t expr(char *e, bool *success) {
  *success = true;
  if (!make_token(e)) {  // 先进行词法分析,将字符串转换为令牌
    *success = false;
    return 0;
  }

  return eval(0, nr_token - 1, success);
}