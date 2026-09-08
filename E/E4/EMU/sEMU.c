#include <stdint.h>
#include <stdio.h>
uint8_t PC = 0;
uint8_t R[4]= {0};
uint8_t M[16]= {0b10010000,0b1010000,0b10110001,0b00010111,0b00100110,0b01001101,0b11100000,0b01011111};

void inst_cycle(int x) {
    R[0] = x;
    uint8_t op =  (M[PC] & 0b11000000)>>6;
    uint8_t op2 = (M[PC] & 0b00110000)>>4;
    uint8_t op3 = (M[PC] & 0b00001100)>>2;
    uint8_t op4 = (M[PC] & 0b00000011);
    switch(op) {

        //add
        case 0b00: R[op2] = R[op3] + R[op4];
        PC++; 
        break;

        //li
        case 0b10: R[op2] = M[PC] & 0b00001111;
        PC++;
        break;

        //bner0
        case 0b01: if(R[0]!= R[op4]){
        PC = (M[PC] & 0b00111100)>>2;
        }else{PC++;}
        break;

        //out_r
        case 0b11: printf("结果为：%d\n",R[op2]);
        PC++;
        break;
    }
}

int main() {
    int i = 0;
    int x;
    scanf("%d",&x);
    while(i<1000){
        inst_cycle(x);
        i++;
    }
    return 0;
}