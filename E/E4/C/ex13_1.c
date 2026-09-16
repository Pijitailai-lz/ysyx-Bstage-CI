#include <stdio.h>

int main(int argc, char *argv[])
{
    if(argc < 2) {
        printf("ERROR: You need at least one argument.\n");
        return 1;
    }

    // 遍历所有命令行参数（从argv[1]开始）
    for(int arg_idx = 1; arg_idx < argc; arg_idx++) {
        printf("Argument %d: %s\n", arg_idx, argv[arg_idx]);
        
        // 使用逗号在for循环中初始化letter
        for(int i = 0, letter; argv[arg_idx][i] != '\0'; i++) {
            letter = argv[arg_idx][i];
            
            // 转换为小写：利用ASCII码算术（A-Z:65-90, a-z:97-122）
            if(letter >= 'A' && letter <= 'Z') {
                letter = letter + 32;  // 等价于 letter += ('a' - 'A');
            }
            
            switch(letter) {
                case 'a':
                    printf("%d: 'a'\n", i);
                    break;
                case 'e':
                    printf("%d: 'e'\n", i);
                    break;
                case 'i':
                    printf("%d: 'i'\n", i);
                    break;
                case 'o':
                    printf("%d: 'o'\n", i);
                    break;
                case 'u':
                    printf("%d: 'u'\n", i);
                    break;
                case 'y':
                    if(i > 2) {
                        printf("%d: 'y'\n", i);
                    }
                    break;
                default:
                    printf("%d: %c is not a vowel\n", i, letter);
            }
        }
        printf("---\n");  // 参数分隔线
    }

    return 0;
}