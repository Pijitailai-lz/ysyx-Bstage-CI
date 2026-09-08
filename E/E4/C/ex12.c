#include <stdio.h>

int main(int argc, char *argv[])
{
    int i = 0;
    int x = argc - 1;
    if(x == 1) {
        printf("You only have one argument. You suck.\n");
    } else if(x > 1 && x < 4) {
        printf("Here's your arguments:\n");

        for(i = 0; i <= x; i++) {
            printf("%s ", argv[i]);
        }
        printf("\n");
    } else {
        printf("You have too many arguments. You suck.\n");
    }

    return 0;
}