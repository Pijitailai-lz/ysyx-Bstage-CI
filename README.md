# "一生一芯"工程项目

这是"一生一芯"的工程项目. 通过运行
```bash
bash init.sh subproject-name
```
进行初始化, 具体请参考[实验讲义][lecture note].

## 构建环境

克隆工程后，在工作区根目录执行：

```bash
source ./setup.sh
```

脚本会临时设置 `YSYX_HOME`、`NEMU_HOME`、`AM_HOME`、`NPC_HOME` 和
`NVBOARD_HOME`，在 Ubuntu/Debian 上安装缺失的依赖，并按需下载最新稳定版的
OSS CAD Suite、AM Kernels、NVBoard 和 Capstone。环境变量只在当前终端中
有效。脚本还会初始化 `yosys-sta` 所需的 iEDA 和 PDK。新开终端后需要重新
执行。仅检查环境而不安装依赖时使用：

```bash
source ./setup.sh --check
```

[lecture note]: https://ysyx.oscc.cc/docs/
