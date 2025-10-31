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
#include <memory/vaddr.h>

/* 我们使用 POSIX 正则表达式函数来处理正则表达式。
 * 输入 'man regex' 可以查看更多关于 POSIX 正则函数的信息。
 */
#include <regex.h>

enum {
  TK_NOTYPE = 256,  // 无类型（用于不需要处理的符号,如空格)
  TK_EQ,            // 等于（==)
  TK_NUM,           // 十进制整数
  TK_HEX,           // 十六进制数（0x开头）
  TK_REG,           // 寄存器（$开头）
  TK_NEQ,           // 不等于（!=）
  TK_AND,           // 逻辑与（&&）
  TK_DEREF,         // 指针解引用（*）
};

static struct rule {
  const char *regex;    // 正则表达式
  int token_type;       // 匹配到的令牌类型
} rules[] = {
  
  {" +", TK_NOTYPE},    // 空格（匹配一个或多个空格)
  {"\\(", '('},         // 左括号
  {"\\)", ')'},         // 右括号
  {"0x[0-9a-fA-F]+", TK_HEX}, // 十六进制数规则（优先匹配）
  {"[0-9]+", TK_NUM},   // 十进制整数
  {"\\$[a-z0-9]+", TK_REG},   // 寄存器（$开头）
  {"==", TK_EQ},        // 等于运算符
  {"!=", TK_NEQ},       // 不等于运算符
  {"&&", TK_AND},       // 逻辑与运算符
  {"\\*", '*'},         // 乘号/指针解引用（后续区分）
  {"/", '/'},           // 除号
  {"\\+", '+'},         // 加号
  {"-", '-'},           // 减号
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
      printf("在位置 %d 处没有匹配的规则\n%s\n%.*s^\n", position, e, position, "");
      return false;
    }
  }

  return true;  // 令牌解析成功
}

// 提前声明 eval 函数，解决隐式声明错误
static word_t eval(int p, int q, bool *success);

// 增强括号匹配的鲁棒性，忽略括号内的其他令牌干扰
static bool check_parentheses(int p, int q, bool *success) {
  // 1. 首先判断首尾是否为括号
  if (tokens[p].type != '(' || tokens[q].type != ')') {
    return false;  // 不是首尾括号,直接返回 false
  }

  // 2. 检查括号是否平衡（严格计数括号，忽略其他令牌）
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
    case TK_DEREF: return 2;  // 指针解引用优先级（单目）
    case '*': case '/': return 3;  // 乘除优先级（双目，高于解引用）
    case TK_EQ: case TK_NEQ: return 0;  // 等于、不等于优先级
    case TK_AND: return 0;  // 逻辑与优先级调整为 0（与 ==、!= 同级）
    default: return -1;      // 非运算符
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

  // 2. 基础情况:单个令牌（数字、寄存器、十六进制数）
  if (p == q) {
    switch (tokens[p].type) {
      case TK_NUM: {  // 十进制数字
        char *endptr;
        word_t val = strtoul(tokens[p].str, &endptr, 10);
        if (*endptr != '\0') {
          printf("错误:数字转换失败（%s 包含非数字字符)\n", tokens[p].str);
          *success = false;
          return 0;
        }
        return val;
      }
      case TK_HEX: {  // 十六进制数字
        char *endptr;
        word_t val = strtoul(tokens[p].str, &endptr, 16);
        if (*endptr != '\0') {
          printf("错误:十六进制转换失败（%s 包含非法字符)\n", tokens[p].str);
          *success = false;
          return 0;
        }
        return val;
      }
      case TK_REG: {  // 寄存器
        bool reg_success;
        word_t val = isa_reg_str2val(tokens[p].str + 1, &reg_success); // 跳过'$'
        if (!reg_success) {
          printf("错误:寄存器 %s 不存在\n", tokens[p].str);
          *success = false;
          return 0;
        }
        return val;
      }
      default:
        printf("错误:单个令牌类型非法（%d)\n", tokens[p].type);
        *success = false;
        return 0;
    }
  }

  // 3. 括号处理:若被匹配的括号包围,递归计算内部
  if (check_parentheses(p, q, success)) {
    if (!*success) return 0;
    return eval(p + 1, q - 1, success);
  }

  // 4. 区分乘法和指针解引用（修改*的类型为TK_DEREF）
  // 重点修复：排除前一个令牌是右括号的情况（避免括号+乘法被误判为解引用）
  for (int i = p; i <= q; i++) {
    if (tokens[i].type == '*') {
      // 条件1：*是表达式开头，或前一个令牌不是地址类（HEX/NUM/REG/右括号）
      bool is_deref = (i == p) || 
                      (tokens[i-1].type != TK_HEX && tokens[i-1].type != TK_NUM && tokens[i-1].type != TK_REG && tokens[i-1].type != ')');
      // 条件2：*后面存在地址类令牌（HEX/NUM/REG或括号）
      is_deref = is_deref && (i + 1 <= q && (tokens[i+1].type == TK_HEX || tokens[i+1].type == TK_NUM || tokens[i+1].type == TK_REG || tokens[i+1].type == '('));
      if (is_deref) {
        tokens[i].type = TK_DEREF;
      }
    }
  }

  // 5. 查找主运算符（优先级最低、最右边的运算符)
  int main_op = -1;          // 主运算符的索引
  int min_priority = 4;      // 初始优先级（高于所有运算符，原3改为4适配乘法优先级3）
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

  // 6. 针对指针解引用的特殊处理（单目运算符，只有右操作数）
  if (tokens[main_op].type == TK_DEREF) {
    // 指针解引用没有左操作数，只计算右表达式（地址）
    word_t addr = eval(main_op + 1, q, success);
    if (!*success) return 0;
    return vaddr_read(addr, 4);  // 读取4字节内存
  }

  // 7. 其他运算符（双目运算符）：计算左右子表达式
  word_t left_val = eval(p, main_op - 1, success);
  if (!*success) return 0;

  word_t right_val = eval(main_op + 1, q, success);
  if (!*success) return 0;

  // 8. 根据主运算符计算结果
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
      return left_val / right_val;
    case TK_EQ:
      return (left_val == right_val) ? 1 : 0;
    case TK_NEQ:  // 不等于运算
      return (left_val != right_val) ? 1 : 0;
    case TK_AND:  // 逻辑与运算
      return (left_val != 0 && right_val != 0) ? 1 : 0;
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