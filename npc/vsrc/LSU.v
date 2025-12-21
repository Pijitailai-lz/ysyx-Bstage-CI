// 访存单元（Load-Store Unit, LSU）
// 功能：根据控制信号驱动内存接口，完成加载（Load）或存储（Store）操作。
//       - 对于 Store：将 rs2_data 写入由 ALU 计算出的地址。
//       - 对于 Load：从该地址读取数据，并根据访问类型（字节/字）进行处理。

module LSU (
  input        is_load,      // 当前指令为加载类指令（lw / lbu）
  input        is_store,     // 当前指令为存储类指令（sw / sb）
  input        mem_byte,     // 访问粒度：1 = 字节（sb / lbu），0 = 字（sw / lw）
  input [31:0] alu_result,   // 由 EXU 计算出的有效内存地址
  input [31:0] rs2_data,     // 要写入内存的数据（来自寄存器 rs2）
  input [31:0] mem_rdata,    // 从 C++ 仿真内存读回的数据（输入）

  output [31:0] mem_addr,    // 输出：内存访问地址
  output        mem_wen,     // 输出：内存写使能（高有效）
  output        mem_ren,     // 输出：内存读使能（高有效）
  output [31:0] mem_wdata,   // 输出：要写入内存的数据
  output [7:0]  wmask,       // 输出：写掩码 (改为8位以匹配C++函数)
  output [31:0] load_data    // 输出：经处理后的加载数据（供写回使用）
);

  // 内存地址直接来自 ALU 的计算结果（base + offset）
  assign mem_addr = alu_result;

  // 写使能：仅当是 store 指令时有效
  assign mem_wen = is_store;

  // 读使能：仅当是 load 指令时有效
  assign mem_ren = is_load;

  // 写入内存的数据和写掩码
  assign mem_wdata = rs2_data;
  
  // 根据地址低位确定写掩码 (改为8位)
  assign wmask = 
    mem_byte ? (8'b1 << mem_addr[1:0]) :  // 字节访问，根据地址低位选择一个字节
    8'b11111111;                          // 字访问，写入全部4个字节

  // 加载数据处理：
  // - 若非 load 指令，输出 0（安全默认值）
  // - 若是 lbu（mem_byte=1）：仅取 mem_rdata 的对应字节，高位补 0（无符号扩展）
  // - 若是 lw（mem_byte=0）：直接使用完整的 32 位数据
  assign load_data =
    !is_load ? 32'b0 :                                               // 非加载指令，输出 0
    mem_byte ? (32'b0 | ((mem_rdata >> {mem_addr[1:0], 3'b000}) & 32'hff)) :  // lbu：无符号字节加载
    mem_rdata;                                                       // lw：字加载

endmodule