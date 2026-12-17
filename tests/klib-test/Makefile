NAME = klib-test
SRCS = main.c
# 仅在测试 printf 时截取 putch 输出，其他时候照常发往串口。
LDFLAGS += --wrap=putch
include $(AM_HOME)/Makefile
