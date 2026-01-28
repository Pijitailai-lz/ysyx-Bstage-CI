#include <cstdio>
#include "npc.h"
#include <vector>
#include <string>
#include <elf.h>
#include <assert.h>
#include <string.h>
#include <assert.h>
#include <string>
#ifdef CONFIG_FTRACE
typedef struct {
    char name[64];
    uint32_t addr;
    uint32_t size;
} FtraceSymbol;

#define MAX_STACK_DEPTH 1024
static std::string shadow_stack[MAX_STACK_DEPTH];
static int stack_depth = 0;

static std::vector<FtraceSymbol> funcs;

// 初始化 ftrace：解析 ELF 符号表
void init_ftrace(const char *elf_file) {
    if (elf_file == NULL) return;

    FILE *fp = fopen(elf_file, "rb");
    if (!fp) {
        printf("Can not open '%s'.\n", elf_file);
        return;
    }

    Elf32_Ehdr ehdr;
    assert(fread(&ehdr, sizeof(Elf32_Ehdr), 1, fp) == 1);
    if (memcmp(ehdr.e_ident, ELFMAG, SELFMAG) != 0) {
        printf("Not a valid ELF file.\n");
        return;
    }

    // 读取 Section Headers
    Elf32_Shdr *shdr = (Elf32_Shdr *)malloc(sizeof(Elf32_Shdr) * ehdr.e_shnum);
    fseek(fp, ehdr.e_shoff, SEEK_SET);
    assert(fread(shdr, sizeof(Elf32_Shdr), ehdr.e_shnum, fp) == ehdr.e_shnum);

    char *strtab = NULL;
    Elf32_Sym *symtab = NULL;
    int nr_sym = 0;

    // 寻找符号表和字符串表
    for (int i = 0; i < ehdr.e_shnum; i++) {
        if (shdr[i].sh_type == SHT_SYMTAB) {
            nr_sym = shdr[i].sh_size / sizeof(Elf32_Sym);
            symtab = (Elf32_Sym *)malloc(shdr[i].sh_size);
            fseek(fp, shdr[i].sh_offset, SEEK_SET);
            assert(fread(symtab, shdr[i].sh_size, 1, fp) == 1);

            int strtab_idx = shdr[i].sh_link;
            strtab = (char *)malloc(shdr[strtab_idx].sh_size);
            fseek(fp, shdr[strtab_idx].sh_offset, SEEK_SET);
            assert(fread(strtab, shdr[strtab_idx].sh_size, 1, fp) == 1);
            break;
        }
    }

    // 筛选函数符号
    for (int i = 0; i < nr_sym; i++) {
        if (ELF32_ST_TYPE(symtab[i].st_info) == STT_FUNC && symtab[i].st_value != 0) {
            FtraceSymbol s;
            strncpy(s.name, strtab + symtab[i].st_name, 63);
            s.name[63] = '\0';
            s.addr = symtab[i].st_value;
            s.size = symtab[i].st_size;
            funcs.push_back(s);
        }
    }

    free(shdr);
    free(symtab);
    free(strtab);
    fclose(fp);
}

static const char* find_func_name(uint32_t addr) {
    for (const auto& f : funcs) {
        if (addr >= f.addr && addr < f.addr + f.size) {
            // 直接返回数组名，它会转换为 const char* 指针
            return f.name; 
        }
    }
    return "???";
}

void ftrace(uint32_t pc, uint32_t target, bool is_call, bool is_ret) {
    const char* ftrace_tag = "\033[1;36m[ftrace]\033[0m";

    if (is_call) {
        const char *name_ptr = find_func_name(target);
        printf("%s 0x%08x: %*scall [%s@0x%08x]\n", 
               ftrace_tag, pc, stack_depth * 2, "", name_ptr, target);

        if (stack_depth < MAX_STACK_DEPTH) {
            shadow_stack[stack_depth] = std::string(name_ptr);
        }
        stack_depth++;
    } 
    else if (is_ret) {
        if (stack_depth > 0) {
            stack_depth--;
            std::string func_name = "???";
            if (stack_depth < MAX_STACK_DEPTH) {
                func_name = shadow_stack[stack_depth];
            }
            printf("%s 0x%08x: %*sret  [%s]\n", 
                   ftrace_tag, pc, stack_depth * 2, "", func_name.c_str());
        }
    }
}

void check_ftrace(Vtop* top) {
    uint32_t inst = top->inst;
    uint32_t pc = top->pc;
    uint32_t next_pc = top->next_pc;

    uint32_t opcode = inst & 0x7f;
    uint32_t rd     = (inst >> 7) & 0x1f;
    uint32_t rs1    = (inst >> 15) & 0x1f;

    bool is_jalr = (opcode == 0x67);
    //bool is_jal  = (opcode == 0x6f);
    //bool is_call = (is_jal || is_jalr) && (rd == 1 || rd == 5);
    bool is_call = is_jalr&& (rd == 1 || rd == 5);
    bool is_ret  = is_jalr && (rd == 0) && (rs1 == 1 || rs1 == 5);

    if (is_call) {
        ftrace(pc, next_pc, true, false); 
    } else if (is_ret) {
        ftrace(pc, next_pc, false, true);
    }
}
#endif