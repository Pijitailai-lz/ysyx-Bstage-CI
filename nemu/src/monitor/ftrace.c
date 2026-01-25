#include <elf.h>
#include <common.h>
#include <errno.h>
#include <string.h>

// 1. 定义存储函数信息的结构体
typedef struct {
  char name[64];
  vaddr_t addr;
  size_t size;
} FtraceSymbol;

// 2. 定义全局变量
FtraceSymbol *funcs = NULL;
int func_cnt = 0;

void init_ftrace(const char *elf_file) {
  if (elf_file == NULL) {
    printf("Ftrace: No ELF file provided, skipping...\n");
    return;
  }

  // --- 调试打印：检查传入的路径到底长什么样 ---
  printf("Ftrace debug: attempt to open [%s]\n", elf_file);

  FILE *fp = fopen(elf_file, "rb");
  if (!fp) {
    // 如果打开失败，打印详细原因和路径的十六进制，检查是否有不可见字符
    printf("Ftrace Error: %s (errno: %d)\n", strerror(errno), errno);
    printf("Path hex dump: ");
    for(int i = 0; elf_file[i] != '\0'; i++) {
        printf("%02x ", (unsigned char)elf_file[i]);
    }
    printf("\n");
    Assert(fp, "Can not open '%s'. Check the path and permissions.", elf_file);
  }

  // --- 读取 ELF Header ---
  Elf32_Ehdr ehdr;
  size_t n = fread(&ehdr, sizeof(Elf32_Ehdr), 1, fp);
  Assert(n == 1, "Fail to read ELF header");

  if (memcmp(ehdr.e_ident, ELFMAG, SELFMAG) != 0) {
    fclose(fp);
    Assert(0, "Not a valid ELF file");
  }

  // --- 读取 Section Headers ---
  Elf32_Shdr *shdr = malloc(sizeof(Elf32_Shdr) * ehdr.e_shnum);
  fseek(fp, ehdr.e_shoff, SEEK_SET);
  n = fread(shdr, sizeof(Elf32_Shdr), ehdr.e_shnum, fp);
  Assert(n == ehdr.e_shnum, "Fail to read Section Headers");

  // --- 寻找符号表并读取 ---
  char *strtab = NULL;
  Elf32_Sym *symtab = NULL;
  int nr_sym = 0;

  for (int i = 0; i < ehdr.e_shnum; i++) {
    if (shdr[i].sh_type == SHT_SYMTAB) {
      nr_sym = shdr[i].sh_size / sizeof(Elf32_Sym);
      symtab = malloc(shdr[i].sh_size);
      fseek(fp, shdr[i].sh_offset, SEEK_SET);
      size_t rs = fread(symtab, shdr[i].sh_size, 1, fp);
      Assert(rs == 1, "Fail to read symtab");

      int strtab_idx = shdr[i].sh_link;
      strtab = malloc(shdr[strtab_idx].sh_size);
      fseek(fp, shdr[strtab_idx].sh_offset, SEEK_SET);
      rs = fread(strtab, shdr[strtab_idx].sh_size, 1, fp);
      Assert(rs == 1, "Fail to read strtab");
      break; 
    }
  }

  if (symtab == NULL || strtab == NULL) {
    fclose(fp);
    free(shdr);
    Assert(0, "Symbol table or string table not found in ELF");
  }

  // --- 提取函数符号 ---
  funcs = malloc(sizeof(FtraceSymbol) * nr_sym); 

  for (int i = 0; i < nr_sym; i++) {
    if (ELF32_ST_TYPE(symtab[i].st_info) == STT_FUNC) {
      const char *name = strtab + symtab[i].st_name;
      strncpy(funcs[func_cnt].name, name, 63);
      funcs[func_cnt].name[63] = '\0';
      funcs[func_cnt].addr = symtab[i].st_value;
      funcs[func_cnt].size = symtab[i].st_size;
      func_cnt++;
    }
  }

  // --- 资源清理 ---
  free(shdr);
  free(symtab);
  free(strtab); 
  fclose(fp);
  printf("Ftrace: successfully loaded %d symbols\n", func_cnt);
}

const char* find_func_name(vaddr_t addr) {
  for (int i = 0; i < func_cnt; i++) {
    if (addr >= funcs[i].addr && addr < funcs[i].addr + funcs[i].size) {
      return funcs[i].name;
    }
  }
  return "???";
}

static int stack_depth = 0;

void ftrace_call(vaddr_t pc, vaddr_t target) {
  const char *name = find_func_name(target);
  printf("0x%08x: %*scall [%s@0x%08x]\n", (unsigned int)pc, stack_depth * 2, "", name, (unsigned int)target);
  stack_depth++;
}

void ftrace_ret(vaddr_t pc) {
  if (stack_depth > 0) stack_depth--; 
  const char *name = find_func_name(pc);
  printf("0x%08x: %*sret  [%s]\n", (unsigned int)pc, stack_depth * 2, "", name);
}