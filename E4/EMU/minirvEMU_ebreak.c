#include <stdint.h>
#include <stdio.h>


#define DEBUG 1
int breakpoint = 0;

uint32_t PC = 0;
uint32_t R[32] = {0};  
uint32_t ROM[100000]; 
uint32_t RAM[100000];
#define MEM_SIZE (100000 * 4)

void load_binary(const char *filename, uint32_t *mem, size_t max_words) {
    FILE *file = fopen(filename, "rb");
    if (!file) {
        printf("警告:无法打开文件 %s,使用默认空内存\n", filename);
        return;
    }
    // 读取二进制数据到内存（按字读取）
    size_t words_read = fread(mem, sizeof(uint32_t), max_words, file);
    printf("已从 %s 加载 %zu 个字到内存\n", filename, words_read);
    fclose(file);
}

void minirv() {
    
    uint32_t instr = ROM[PC / 4];
    uint32_t opcode = instr & 0x7F;        
    uint32_t rd = (instr >> 7) & 0x1F;      
    uint32_t funct3 = (instr >> 12) & 0x7;  
    uint32_t rs1 = (instr >> 15) & 0x1F;    
    uint32_t rs2 = (instr >> 20) & 0x1F;    
    uint32_t offset_4_0 = (instr >> 7) & 0x1F;  
    uint32_t offset_11_5 = (instr >> 25) & 0x7F; 
    uint32_t imm_31_12 = (instr >> 12) & 0xFFFFF; 
    uint32_t imm_11_0 = (instr >> 20) & 0xFFF;

    int32_t rs1_sign = R[rs1];
    int32_t rs2_sign = R[rs2];
    int should_increment_PC = 1;  
    
    if (DEBUG) {
        printf("\nPC = %08X\n当前指令为%08X\n", PC, instr);
    }
    
    
    if (opcode == 55) {  // lui指令
        int32_t lui_imm_31_12 = (int32_t)imm_31_12 << 12;
        if (rd != 0) {  
            R[rd] = lui_imm_31_12;
        }
        if (DEBUG) {
            printf("执行lui指令,将%08X写入R[%u]\n", lui_imm_31_12, rd);
        }
    }
    else if (opcode == 51 && (instr >> 25) == 0 && funct3 == 0) {  // add指令
        int32_t add_result = rs1_sign + rs2_sign;
        if (rd != 0) {  
            R[rd] = add_result;
        }
        if (DEBUG) {
            printf("执行add指令,R[rs1]+R[rs2] = %08X将%08X写入R[%u]\n", 
                   add_result, add_result, rd);
        }
    }
    else if (opcode == 19 && funct3 == 0) {  // addi指令
        int32_t addi_imm_11_0 = (int32_t)imm_11_0 << 20 >> 20; 
        if (rd != 0) {  
            R[rd] = addi_imm_11_0 + rs1_sign;
        }
        if (DEBUG) {
            printf("执行addi指令,R[%u]+%08X = %08X将%08X写入R[%u]\n", 
                   rs1, addi_imm_11_0, R[rd], R[rd], rd);
        }
    }
    else if (opcode == 103) {  // jalr指令
        int32_t jalr_imm_11_0 = (int32_t)(imm_11_0 << 20) >> 20; 
        uint32_t next_pc = PC + 4;
        PC = (rs1_sign + jalr_imm_11_0) & 0xFFFFFFFE; 
        if (rd != 0) {  
            R[rd] = next_pc;
        }
        should_increment_PC = 0; 
        if (DEBUG) {
            printf("执行jalr指令,R[%u](0x%08X) + 立即数(0x%08X) = 0x%08X,跳转到该地址\n", 
                   rs1, rs1_sign, jalr_imm_11_0, PC);
            printf("返回地址0x%08X保存到R[%u]\n", next_pc, rd);
        }
    }
    else if (opcode == 3 && funct3 == 2) {  // lw指令
        int32_t lw_imm_11_0 = (imm_11_0 << 20) >> 20; 
        uint32_t lw_address = rs1_sign + lw_imm_11_0;
        int32_t load_value = 0;
        
        if (lw_address < MEM_SIZE && (lw_address % 4) == 0) {
            load_value = (int32_t)RAM[lw_address / 4];
            if (rd != 0) {  
                R[rd] = load_value;
            }
            if (DEBUG) {
                printf("执行lw指令,地址0x%08X处的值0x%08X加载到R[%u]\nR[%u]的值为%08X\n", 
                       lw_address, load_value, rd, rd, R[rd]);
            }
        }
        else {
            printf("错误:lw指令地址0x%08X越界或未对齐\n", lw_address);
        }
    }
    else if (opcode == 3 && funct3 == 4) {  // lbu指令
        int32_t lbu_imm_11_0 = (imm_11_0 << 20) >> 20; 
        uint32_t lbu_address = rs1_sign + lbu_imm_11_0;
        uint32_t byte_value = 0;

        if (lbu_address < MEM_SIZE) {
            uint32_t word_address = lbu_address / 4;
            uint32_t byte_offset = lbu_address % 4;
            uint32_t word = RAM[word_address];
            
            switch (byte_offset) {
                case 0: byte_value = word & 0xFF; break;
                case 1: byte_value = (word >> 8) & 0xFF; break;
                case 2: byte_value = (word >> 16) & 0xFF; break;
                case 3: byte_value = (word >> 24) & 0xFF; break;
            }
            
            if (rd != 0) {  
                R[rd] = byte_value;
            }
            if (DEBUG) {
                printf("执行lbu指令,地址0x%08X处的字节0x%02X加载到R[%u]\nR[%u]的值为%08X\n", 
                       lbu_address, byte_value, rd, rd, R[rd]);
            }
        }
        else {
            printf("错误:lbu指令地址0x%08X越界\n", lbu_address);
        }
    }
    else if (opcode == 35 && funct3 == 2) {  // sw指令
        uint32_t sw_imm_11_5 = offset_11_5;
        uint32_t sw_imm_4_0 = offset_4_0;
        int32_t sw_imm = ((sw_imm_11_5 << 5) | sw_imm_4_0) << 20 >> 20; 
        uint32_t sw_address = rs1_sign + sw_imm;
        int32_t store_value = rs2_sign;
        
        if (sw_address < MEM_SIZE && (sw_address % 4) == 0) {
            RAM[sw_address / 4] = store_value;
            if (DEBUG) {
                printf("执行sw指令,R[%u](0x%08X)存储到地址0x%08X\n该地址存贮的值为%08X\n", 
                       rs2, store_value, sw_address, RAM[sw_address / 4]);
            }
        }
        else {
            printf("错误:sw指令地址0x%08X越界或未对齐\n", sw_address);
        }
    }
    else if (opcode == 35 && funct3 == 0) {  // sb指令
        uint32_t sb_imm_11_5 = offset_11_5;
        uint32_t sb_imm_4_0 = offset_4_0;
        int32_t sb_imm = ((sb_imm_11_5 << 5) | sb_imm_4_0) << 20 >> 20; 
        uint32_t sb_address = rs1_sign + sb_imm;
        uint8_t store_byte = rs2_sign & 0xFF; 
        
        if (sb_address < MEM_SIZE) {
            uint32_t sb_word_address = sb_address / 4;
            uint32_t sb_byte_offset = sb_address % 4;
            uint32_t sb_word = RAM[sb_word_address];
            
            switch (sb_byte_offset) {
                case 0: sb_word = (sb_word & 0xFFFFFF00) | store_byte; break;
                case 1: sb_word = (sb_word & 0xFFFF00FF) | (store_byte << 8); break;
                case 2: sb_word = (sb_word & 0xFF00FFFF) | (store_byte << 16); break;
                case 3: sb_word = (sb_word & 0x00FFFFFF) | (store_byte << 24); break;
            }
            
            RAM[sb_word_address] = sb_word;
            if (DEBUG) {
                printf("执行sb指令,R[%u]的低字节0x%02X存储到地址0x%08X\n该地址存储的字为%08X\n", 
                       rs2, store_byte, sb_address, RAM[sb_word_address]);
            }
        }
        else {
            printf("错误:sb指令地址0x%08X越界\n", sb_address);
        }
    }
    else if(ROM[PC / 4]==0x00100073){
            if (R[10] == 0) {
                printf("HIT GOOD TRAP\n");
                breakpoint = 1;
            } else {
                printf("HIT BAD TRAP\n");
            }
        }
    else {
        printf("错误:未定义指令 0x%08X\n", instr);
    }
    
    if (should_increment_PC) {
        PC += 4;
    }
}

int main(int argc, char *argv[]) {
    const char *rom_file = (argc > 1) ? argv[1] : "rom.bin";
    const char *ram_file = (argc > 2) ? argv[2] : "ram.bin";
    load_binary(rom_file, ROM, 100000);
    load_binary(ram_file, RAM, 100000);

   ROM[0x8A] =  0x00100073;
   RAM[0x8A] =  0x00100073;

    
    while (1) {
        minirv();
        if(ROM[PC / 4]==0x00100073==1){
            break;
        }
    }

    printf("a0=%08X\n PC= %08X", R[10],PC);
    return 0;
}
    