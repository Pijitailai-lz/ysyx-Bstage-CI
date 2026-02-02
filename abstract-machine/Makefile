# Makefile for AbstractMachine Kernels and Libraries

### *Get a more readable version of this Makefile* by `make html` (requires python-markdown)
# 【html 目标】：利用 sed 和 markdown 工具将 Makefile 转换成网页格式，提高可读性。
html:
	cat Makefile | sed 's/^\([^#]\)/    \1/g' | markdown_py > Makefile.html
.PHONY: html

## 1. Basic Setup and Checks
## 第一部分：【基础启动车间】
## 功能：环境安全检查，拆解架构参数，设定默认目标。

### Default to create a bare-metal kernel image
# 【MAKECMDGOALS】：用户在命令行输入的命令（如 run）。如果为空，默认执行 image（生成镜像）。
ifeq ($(MAKECMDGOALS),)
  MAKECMDGOALS  = image
  .DEFAULT_GOAL = image
endif

### Override checks when `make clean/clean-all/html`
# 如果是执行清理或生成文档的操作，就跳过后面的环境变量检查，防止报错。
ifeq ($(findstring $(MAKECMDGOALS),clean|clean-all|html),)

### Print build info message
# $(info ...)：在终端实时打印当前的构建状态信息。
$(info # Building $(NAME)-$(MAKECMDGOALS) [$(ARCH)])

### Check: environment variable `$AM_HOME` looks sane
# 【AM_HOME】：AM 项目的根目录。检查关键头文件是否存在，确保路径正确。
ifeq ($(wildcard $(AM_HOME)/am/include/am.h),)
  $(error $$AM_HOME must be an AbstractMachine repo)
endif

### Check: environment variable `$ARCH` must be in the supported list
# 【ARCH】：目标架构全名（如 riscv32-nemu）。检查 scripts 目录下是否有对应的 .mk 配置文件。
ARCHS = $(basename $(notdir $(shell ls $(AM_HOME)/scripts/*.mk)))
ifeq ($(filter $(ARCHS), $(ARCH)), )
  $(error Expected $$ARCH in {$(ARCHS)}, Got "$(ARCH)")
endif

### Extract instruction set architecture (`ISA`) and platform from `$ARCH`. Example: `ARCH=x86_64-qemu -> ISA=x86_64; PLATFORM=qemu`
# 【ISA】(Instruction Set Architecture)：指令集名（如 riscv32）。
# 【PLATFORM】：运行平台（如 nemu、npc、qemu）。
# 通过 subst 将短横线换成空格，再用 word 函数提取各部分。
ARCH_SPLIT = $(subst -, ,$(ARCH))
ISA        = $(word 1,$(ARCH_SPLIT))
PLATFORM   = $(word 2,$(ARCH_SPLIT))

### Check if there is something to build
# 【SRCS】：源码文件变量。如果用户没在自己的 Makefile 里写 SRCS，报错退出。
ifeq ($(flavor SRCS), undefined)
  $(error Nothing to build)
endif

### Checks end here
endif

## 2. General Compilation Targets
## 第二部分：【目录生成车间】
## 功能：准备物料清单，创建编译输出目录。

### Create the destination directory (`build/$ARCH`)
# 【DST_DIR】：编译产物（.o, .d）的存放路径，通常在当前目录的 build/架构名 下。
WORK_DIR  = $(shell pwd)
DST_DIR   = $(WORK_DIR)/build/$(ARCH)
$(shell mkdir -p $(DST_DIR))

### Compilation targets (a binary image or archive)
# 【IMAGE】：最终生成的 ELF 可执行文件的绝对路径。
# 【ARCHIVE】：如果是编译库项目，最终生成的 .a 静态库路径。
IMAGE_REL = build/$(NAME)-$(ARCH)
IMAGE     = $(abspath $(IMAGE_REL))
ARCHIVE   = $(WORK_DIR)/build/$(NAME)-$(ARCH).a

### Collect the files to be linked: object files (`.o`) and libraries (`.a`)
# 【OBJS】：将 .c/.cpp 源文件列表映射为 build 目录下的 .o 对象文件列表。
# 【LIBS】：依赖库清单。sort 会去重并排序，默认包含 am 和 klib。
# 【LINKAGE】：总链接清单。初始化为当前项目的 OBJS，后续会加入 .a 库。
OBJS      = $(addprefix $(DST_DIR)/, $(addsuffix .o, $(basename $(SRCS))))
LIBS     := $(sort $(LIBS) am klib) # 使用 := 避免循环求值导致死循环。
LINKAGE   = $(OBJS)

## 3. General Compilation Flags
## 第三部分：【参数设定车间】
## 功能：确定交叉编译器前缀，设定编译和链接的各项开关。

### (Cross) compilers, e.g., mips-linux-gnu-g++
# 【CROSS_COMPILE】：交叉编译器前缀（如 riscv64-unknown-elf-）。
# 此处通过前缀定义 AS（汇编器）、CC（C 编译器）、LD（链接器）等。
AS        = $(CROSS_COMPILE)gcc
CC        = $(CROSS_COMPILE)gcc
CXX       = $(CROSS_COMPILE)g++
LD        = $(CROSS_COMPILE)ld
AR        = $(CROSS_COMPILE)ar
OBJDUMP   = $(CROSS_COMPILE)objdump
OBJCOPY   = $(CROSS_COMPILE)objcopy
READELF   = $(CROSS_COMPILE)readelf

### Compilation flags
# 【INCFLAGS】：通过 -I 指定头文件搜索路径。
INC_PATH += $(WORK_DIR)/include $(addsuffix /include/, $(addprefix $(AM_HOME)/, $(LIBS)))
INCFLAGS += $(addprefix -I, $(INC_PATH))

# 【CFLAGS】：C 编译选项。
# -O2: 优化等级。 -MMD: 生成头文件依赖关系。
# -D...: 预处理宏定义，将 Makefile 变量注入到 C 代码中。
# -fno-builtin: 禁用内置函数，确保裸机代码不依赖标准库。
ARCH_H := arch/$(ARCH).h
CFLAGS   += -O2 -MMD -Wall -Werror $(INCFLAGS) \
            -D__ISA__=\"$(ISA)\" -D__ISA_$(shell echo $(ISA) | tr a-z A-Z)__ \
            -D__ARCH__=$(ARCH) -D__ARCH_$(shell echo $(ARCH) | tr a-z A-Z | tr - _) \
            -D__PLATFORM__=$(PLATFORM) -D__PLATFORM_$(shell echo $(PLATFORM) | tr a-z A-Z | tr - _) \
            -DARCH_H=\"$(ARCH_H)\" \
            -fno-asynchronous-unwind-tables -fno-builtin -fno-stack-protector \
            -Wno-main -U_FORTIFY_SOURCE -fvisibility=hidden
CXXFLAGS +=  $(CFLAGS) -ffreestanding -fno-rtti -fno-exceptions
ASFLAGS  += -MMD $(INCFLAGS)
LDFLAGS  += -z noexecstack $(addprefix -T, $(LDSCRIPTS))

## 4. Arch-Specific Configurations
## 第四部分：【图纸引入车间】
## 功能：根据不同的架构（如 riscv32-nemu）包含对应的特殊配置。

### Paste in arch-specific configurations (e.g., from `scripts/x86_64-qemu.mk`)
# 【-include】：引入具体的平台脚本。
# 这个脚本（如 riscv32-nemu.mk）会提供具体的编译前缀、链接脚本地址和启动命令。
-include $(AM_HOME)/scripts/$(ARCH).mk

## 5. Compilation Rules
## 第五部分：【加工执行车间】
## 功能：定义从源代码到目标文件、从目标文件到 ELF 的转换规则。

### Rule (compile): a single `.c` -> `.o` (gcc)
# 将 .c 文件编译成 .o 文件的通用模板。
$(DST_DIR)/%.o: %.c
	@mkdir -p $(dir $@) && echo + CC $<
	@$(CC) -std=gnu11 $(CFLAGS) -c -o $@ $(realpath $<)

### Rule (compile): a single `.cc` -> `.o` (g++)
$(DST_DIR)/%.o: %.cc
	@mkdir -p $(dir $@) && echo + CXX $<
	@$(CXX) -std=c++17 $(CXXFLAGS) -c -o $@ $(realpath $<)

### Rule (compile): a single `.cpp` -> `.o` (g++)
$(DST_DIR)/%.o: %.cpp
	@mkdir -p $(dir $@) && echo + CXX $<
	@$(CXX) -std=c++17 $(CXXFLAGS) -c -o $@ $(realpath $<)

### Rule (compile): a single `.S` -> `.o` (gcc, which preprocesses and calls as)
# 处理汇编文件，先经过预处理再汇编成 .o。
$(DST_DIR)/%.o: %.S
	@mkdir -p $(dir $@) && echo + AS $<
	@$(AS) $(ASFLAGS) -c -o $@ $(realpath $<)

# 根据不同的目标任务（生成库还是生成程序）执行不同的逻辑。
ifeq ($(MAKECMDGOALS),archive)
### Rule (archive): objects (`*.o`) -> `ARCHIVE.a` (ar)
# 【AR】：归档工具。将零件 (.o) 打包成静态库 (.a)。
$(ARCHIVE): $(OBJS)
	@echo + AR "->" $(shell realpath $@ --relative-to .)
	@$(AR) rcs $@ $^
else
# 【LIB_TEMPLATE】：递归编译模板。
# 作用：如果本项目依赖 am 库，它会自动进入 am 目录执行 make，并把编译出的 .a 加进链接清单。
define LIB_TEMPLATE =
$$(AM_HOME)/$(1)/build/$(1)-$$(ARCH).a: force
	@$$(MAKE) -s -C $$(AM_HOME)/$(1) archive
LINKAGE += $$(AM_HOME)/$(1)/build/$(1)-$$(ARCH).a
endef

### Rule (recursive make): build a dependent library (am, klib, ...)
# 对 LIBS 里的每一个库名（am, klib）执行上面的模板生成逻辑。
$(foreach lib, $(LIBS), $(eval $(call LIB_TEMPLATE,$(lib))))
endif

### Rule (link): objects (`*.o`) and libraries (`*.a`) -> `IMAGE.elf`, the final ELF binary to be packed into image (ld)
# 【IMAGE.elf】：最终生成的可执行文件（带调试信息的标准格式）。
# 使用链接器将所有的零件和库焊接到一起。--start-group 解决库之间的循环引用问题。
$(IMAGE).elf: $(LINKAGE) $(LDSCRIPTS)
	@echo \# Creating image [$(ARCH)]
	@echo + LD "->" $(IMAGE_REL).elf
ifneq ($(filter $(ARCH),native),)
	@$(CXX) -o $@ -Wl,--whole-archive $(LINKAGE) -Wl,-no-whole-archive $(LDFLAGS_CXX)
else
	@$(LD) $(LDFLAGS) -o $@ --start-group $(LINKAGE) --end-group
endif

### Rule (`#include` dependencies): paste in `.d` files generated by gcc on `-MMD`
# 引入编译时生成的依赖文件。如果你改了某个 .h 文件，Make 知道要重新编译包含它的 .c。
-include $(addprefix $(DST_DIR)/, $(addsuffix .d, $(basename $(SRCS))))

## 6. Miscellaneous
## 第六部分：【收尾整理车间】
## 功能：控制构建顺序，提供清理工具，定义伪目标。

### Build order control
# 逻辑链路：image 依赖 image-dep，image-dep 依赖 .elf。确保流程不乱。
image: image-dep
archive: $(ARCHIVE)
image-dep: $(IMAGE).elf
.PHONY: image image-dep archive run

### Force to rebuild a rule
# 【force】：伪目标。某些规则需要每次都检查，就依赖这个空目标。
force:
.PHONY: force

### Clean a single project (remove `build/`)
# 清理当前项目的编译产物（build 文件夹）。
clean:
	rm -rf Makefile.html $(WORK_DIR)/build/
.PHONY: clean

### Clean all sub-projects within depth 2 (and ignore errors)
# 递归清理：搜索所有子项目并执行它们的 clean。
CLEAN_ALL = $(dir $(shell find . -mindepth 2 -name Makefile))
clean-all: $(CLEAN_ALL) clean
$(CLEAN_ALL):
	-@$(MAKE) -s -C $@ clean
.PHONY: clean-all $(CLEAN_ALL)
