/*
Updated fixes:
- Corrected operator precedence mapping in get_priority so that
  smaller return value means lower precedence (i.e. chosen as main_op).
  This fixes failures to find '==' and '&&' as main operators.
- Cleaned up a confusing debug message in check_parentheses.
- Kept rest of logic intact.
*/

#include <isa.h>
#include <memory/vaddr.h>
#include <regex.h>
#include <string.h>
#include <stdlib.h>
#include <stdio.h>

enum {
  TK_NOTYPE = 256,
  TK_EQ,
  TK_NUM,
  TK_HEX,
  TK_REG,
  TK_NEQ,
  TK_AND,
  TK_DEREF,
};

static struct rule {
  const char *regex;
  int token_type;
} rules[] = {
  {" +", TK_NOTYPE},
  {"\\(", '('},
  {"\\)", ')'},
  {"0x[0-9a-fA-F]+", TK_HEX},
  {"[0-9]+", TK_NUM},
  {"\\$[a-z0-9]+", TK_REG},
  {"==", TK_EQ},
  {"!=", TK_NEQ},
  {"&&", TK_AND},
  {"\\*", '*'},
  {"/", '/'},
  {"\\+", '+'},
  {"-", '-'},
};

#define NR_REGEX ARRLEN(rules)

static regex_t re[NR_REGEX] = {};

void init_regex() {
  int i;
  char error_msg[128];
  int ret;

  for (i = 0; i < NR_REGEX; i ++) {
    ret = regcomp(&re[i], rules[i].regex, REG_EXTENDED);
    if (ret != 0) {
      regerror(ret, &re[i], error_msg, 128);
      panic("正则表达式编译失败: %s\n%s", error_msg, rules[i].regex);
    }
  }
}

typedef struct token {
  int type;
  char str[32];
} Token;

static Token tokens[1024] __attribute__((used)) = {};
static int nr_token __attribute__((used))  = 0;

static bool make_token(char *e) {
  int position = 0;
  int i;
  regmatch_t pmatch;

  nr_token = 0;

  while (e[position] != '\0') {
    for (i = 0; i < NR_REGEX; i ++) {
      if (regexec(&re[i], e + position, 1, &pmatch, 0) == 0 && pmatch.rm_so == 0) {
        char *substr_start = e + position;
        int substr_len = pmatch.rm_eo;

        Log("匹配规则 rules[%d] = \"%s\",位置 %d,长度 %d:%.*s",
            i, rules[i].regex, position, substr_len, substr_len, substr_start);

        position += substr_len;

        switch (rules[i].token_type) {
          case TK_NOTYPE: break;
          default:
            if (nr_token >= 1024) {
              printf("令牌数量超过上限\n");
              return false;
            }

            if (substr_len > 31) {
              printf("字符串长度超过上限\n");
              return false;
            }

            tokens[nr_token].type = rules[i].token_type;
            strncpy(tokens[nr_token].str, substr_start, substr_len);
            tokens[nr_token].str[substr_len] = '\0';
            nr_token++;
            break;
        }

        break;
      }
    }

    if (i == NR_REGEX) {
      printf("在位置 %d 处没有匹配的规则\n%s\n%.*s^\n", position, e, position, "");
      return false;
    }
  }

  return true;
}

static word_t eval(int p, int q, bool *success);

static bool check_parentheses(int p, int q, bool *success) {
  if (tokens[p].type != '(' || tokens[q].type != ')') {
    return false;
  }

  int cnt = 0;
  for (int i = p; i <= q; i++) {
    if (tokens[i].type == '(') cnt++;
    else if (tokens[i].type == ')') cnt--;

    if (cnt < 0) {
      printf("括号不匹配: 位置 %d 之前右括号多余\n", i);
      *success = false;
      return false;
    }
  }

  if (cnt != 0) {
    printf("括号不匹配: 左右括号数量不相等\n");
    *success = false;
    return false;
  }

  return true;
}

// NOTE:
// We want get_priority to return a smaller number for operators with LOWER precedence
// so that the scanning loop that chooses the operator with the smallest returned value
// will pick the main operator (i.e. the operator with lowest precedence / outermost).
// Mapping:
//   &&  -> lowest precedence -> 1
//   ==, != -> 2
//   +, - -> 3
//   *, / -> 4
//   TK_DEREF -> highest binding (unary) -> 5
static int get_priority(int op_type) {
  switch (op_type) {
    case TK_AND: return 1;
    case TK_EQ: case TK_NEQ: return 2;
    case '+': case '-': return 3;
    case '*': case '/': return 4;
    case TK_DEREF: return 5;
    default: return -1;
  }
}

static word_t eval(int p, int q, bool *success) {
  *success = true;

  if (p > q) {
    printf("错误:无效的表达式区间(p = %d > q = %d)\n", p, q);
    *success = false;
    return 0;
  }

  if (p == q) {
    switch (tokens[p].type) {
      case TK_NUM: {
        char *endptr;
        word_t val = strtoul(tokens[p].str, &endptr, 10);
        if (*endptr != '\0') {
          printf("错误:数字转换失败（%s 包含非数字字符)\n", tokens[p].str);
          *success = false;
          return 0;
        }
        return val;
      }
      case TK_HEX: {
        char *endptr;
        word_t val = strtoul(tokens[p].str, &endptr, 16);
        if (*endptr != '\0') {
          printf("错误:十六进制转换失败（%s 包含非法字符)\n", tokens[p].str);
          *success = false;
          return 0;
        }
        return val;
      }
      case TK_REG: {
        bool reg_success;
        word_t val = isa_reg_str2val(tokens[p].str + 1, &reg_success);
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

  if (check_parentheses(p, q, success)) {
    if (!*success) return 0;
    return eval(p + 1, q - 1, success);
  }

  for (int i = p; i <= q; i++) {
    if (tokens[i].type == '*') {
      bool is_deref = (i == p) ||
                      (tokens[i-1].type != TK_HEX && tokens[i-1].type != TK_NUM &&
                       tokens[i-1].type != TK_REG && tokens[i-1].type != ')');
      is_deref = is_deref && (i + 1 <= q &&
                               (tokens[i+1].type == TK_HEX || tokens[i+1].type == TK_NUM ||
                                tokens[i+1].type == TK_REG || tokens[i+1].type == '('));
      if (is_deref) {
        tokens[i].type = TK_DEREF;
      }
    }
  }

  int main_op = -1;
  int min_priority = 100;
  int cnt = 0;

  for (int i = p; i <= q; i++) {
    if (tokens[i].type == '(') {
      cnt++;
    } else if (tokens[i].type == ')') {
      cnt--;
    } else if (cnt == 0) {
      int priority = get_priority(tokens[i].type);
      if (priority != -1) {
        if (priority < min_priority) {
          min_priority = priority;
          main_op = i;
        } else if (priority == min_priority) {
          // same precedence: choose the rightmost to implement left-associativity
          main_op = i;
        }
      }
    }
  }

  if (main_op == -1) {
    printf("错误:表达式非法（区间 %d..%d 未找到有效运算符)\n", p, q);
    *success = false;
    return 0;
  }

  if (tokens[main_op].type == TK_DEREF) {
    word_t addr = eval(main_op + 1, q, success);
    if (!*success) return 0;
    return vaddr_read(addr, 4);
  }

  word_t left_val = eval(p, main_op - 1, success);
  if (!*success) return 0;
  word_t right_val = eval(main_op + 1, q, success);
  if (!*success) return 0;

  switch (tokens[main_op].type) {
    case '+': return left_val + right_val;
    case '-': return left_val - right_val;
    case '*': return left_val * right_val;
    case '/':
      if (right_val == 0) {
        printf("错误:除数为 0\n");
        *success = false;
        return 0;
      }
      return left_val / right_val;
    case TK_EQ: return (left_val == right_val) ? 1 : 0;
    case TK_NEQ: return (left_val != right_val) ? 1 : 0;
    case TK_AND: return ((left_val != 0) && (right_val != 0)) ? 1 : 0;
    default:
      printf("错误:未知运算符（类型 %d)\n", tokens[main_op].type);
      *success = false;
      return 0;
  }
}

word_t expr(char *e, bool *success) {
  *success = true;
  if (!make_token(e)) {
    *success = false;
    return 0;
  }

  return eval(0, nr_token - 1, success);
}