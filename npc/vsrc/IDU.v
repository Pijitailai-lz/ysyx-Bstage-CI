// 指令译码单元（Instruction Decode Unit, IDU）
// 功能：对输入的 32 位 RISC-V 指令进行解析，
//       提取目标寄存器（rd）、符号扩展的立即数（imm），
//       并生成各类控制信号（如是否为 add、addi、load 等），
//       供执行、访存和写回阶段使用。

module IDU (
  input  [31:0] inst,        // 当前待译码的指令

  output [4:0]  rd,          // 目标寄存器
  output [31:0] imm,         // 扩展后的 32 位立即数
  output        is_add,      
  output        is_addi,     
  output        is_lui,      
  output        is_load,     // 是否为加载类指令（lw / lbu）
  output        is_store,    // 是否为存储类指令（sw / sb）
  output        is_jalr,     
  output        is_ebreak,   
  output        mem_byte,    // 是否为字节访问：1 表示 lbu/sb，0 表示 lw/sw
  output        is_lbu,
  output        is_lw,
  output        is_sw,      
  output        is_sb         
);


  wire [6:0] opcode;   // 操作码（bit 6~0）
  wire [2:0] funct3;   // 功能码（bit 14~12）

  assign opcode = inst[6:0];
  assign funct3 = inst[14:12];

  // 目标寄存器rd
  assign rd = inst[11:7];


wire [11:0] imm_i = inst[31:20];
wire [11:0] imm_s = {inst[31:25], inst[11:7]};
wire [19:0] imm_u = inst[31:12];

// 指令类型判断
wire is_itype = (opcode == 7'b0010011) ||  // addi
                (opcode == 7'b0000011) ||  // load lw ibu
                (opcode == 7'b1100111);    // jalr

wire is_stype = (opcode == 7'b0100011);    // store sw
wire is_utype = (opcode == 7'b0110111);    // lui
wire is_rtype = (opcode == 7'b0110011);    // add

// 32 位符号/零扩展立即数
assign imm =
    is_itype ? {{20{imm_i[11]}}, imm_i} :
    is_stype ? {{20{imm_s[11]}}, imm_s} :
    is_utype ? {imm_u, 12'b0} :
    32'b0;


  assign is_load  = (opcode == 7'b0000011);

  assign is_store = (opcode == 7'b0100011);

  assign is_add   = (opcode == 7'b0110011) && (funct3 == 3'b000) && (inst[31:25] == 7'b0000000);

  assign is_addi  = (opcode == 7'b0010011) && (funct3 == 3'b000);

  assign is_lui   = (opcode == 7'b0110111);

  assign is_jalr  = (opcode == 7'b1100111) && (funct3 == 3'b000);

  assign is_ebreak = (inst == 32'h00100073);

  assign is_lbu   = is_load && (funct3 == 3'b100);

  assign is_lw    = is_load && (funct3 == 3'b010);

  assign is_sw    = is_store && (funct3 == 3'b010);

  assign is_sb    = is_store && (funct3 == 3'b000);

  // 内存访问粒度控制：
  // - lbu（load byte unsigned）：字节读
  // - sb（store byte）：字节写（funct3=000 的 store 为 sb）
  assign mem_byte = is_lbu ||   // lbu
                    is_sb;      // sb

endmodule