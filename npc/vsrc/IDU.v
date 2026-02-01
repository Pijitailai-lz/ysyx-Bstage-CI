//IDU(Instruction Decode Unit): 负责对当前指令进行译码, 准备执行阶段需要使用的数据和控制信号

module IDU (
  input  [31:0] inst,        // 当前待译码的指令

  output [31:0] imm,         // 扩展后的32位立即数
  output        is_add,      
  output        is_addi,     
  output        is_lui,      
  output        is_load,     // 加载类指令（lw/lbu）
  output        is_store,    // 存储类指令（sw/sb）
  output        is_jalr,     
  output        is_ebreak,   
  output        is_lbu,
  output        is_lw,
  output        is_lb,
  output        is_sw,      
  output        is_sb,
  output        is_sh,
  output        is_auipc,
  output        is_jal,
  output        is_sub,
  output        is_sltiu,
  output        is_beq,
  output        is_bne,
  output        is_sltu,
  output        is_xor,
  output        is_or,
  output        is_srai,
  output        is_andi,
  output        is_and,
  output        is_sll,
  output        is_xori,
  output        is_srli,
  output        is_bgeu,
  output        is_slli,
  output        is_blt,
  output        is_bltu,
  output        is_bge,
  output        is_slt,
  output        is_sra,
  output        is_srl,
  output        is_lh,
  output        is_lhu,
  output        is_ori,
  output        is_slti,
  output        is_csrrs,
  output        is_ecall,
  output        is_mret,
  output        is_csrrw,
  output        illegal_inst   
);

  wire [6:0] opcode;   // 操作码
  wire [2:0] funct3;   // 功能码

  assign opcode = inst[6:0];
  assign funct3 = inst[14:12];

  wire [11:0] imm_i = inst[31:20];
  wire [11:0] imm_s = {inst[31:25], inst[11:7]};
  wire [19:0] imm_u = inst[31:12];
  wire [19:0] imm_j = {inst[31], inst[19:12], inst[20], inst[30:21]};
  wire [12:0] imm_b = {inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};

  // 指令类型判断
  wire is_itype = (opcode == 7'b0010011) ||  // addi sltiu andi srai xori srli slli ori slti
                  (opcode == 7'b0000011) ||  // loa            // 其次响应软件指令写入d lw lbu lh lhu lb
                  (opcode == 7'b1100111) ||  // jalr
                  (opcode == 7'b1110011);    // csrrs csrrw

  wire is_stype = (opcode == 7'b0100011);    // store sw sb sh
  wire is_utype = (opcode == 7'b0110111) ||  // lui
                  (opcode == 7'b0010111);    // auipc
  wire is_rtype = (opcode == 7'b0110011) ||  // add sub sltu xor or sll slt sra srl
                  (opcode == 7'b1110011);    // mret
  wire is_jtype = (opcode == 7'b1101111);    // jal
  wire is_btype = (opcode == 7'b1100011);    // beq bne bgeu blt bltu bge

  // 32位立即数扩展
  assign imm =
      is_jtype ? {{11{imm_j[19]}}, imm_j, 1'b0} :
      is_itype ? {{20{imm_i[11]}}, imm_i} :
      is_stype ? {{20{imm_s[11]}}, imm_s} :
      is_utype ? {imm_u, 12'b0} :
      is_btype ? {{19{imm_b[12]}}, imm_b} :
      32'b0;

  assign is_load  = (opcode == 7'b0000011);
  assign is_store = (opcode == 7'b0100011);
  assign is_add   = (opcode == 7'b0110011) && (funct3 == 3'b000) && (inst[31:25] == 7'b0000000);
  assign is_addi  = (opcode == 7'b0010011) && (funct3 == 3'b000);
  assign is_sltiu = (opcode == 7'b0010011) && (funct3 == 3'b011);
  assign is_sub   = (opcode == 7'b0110011) && (funct3 == 3'b000) && (inst[31:25] == 7'b0100000);
  assign is_lui   = (opcode == 7'b0110111);
  assign is_jalr  = (opcode == 7'b1100111) && (funct3 == 3'b000);
  assign is_ebreak = (inst == 32'h00100073);
  assign is_lbu   = is_load && (funct3 == 3'b100);
  assign is_lw    = is_load && (funct3 == 3'b010);
  assign is_sw    = is_store && (funct3 == 3'b010);
  assign is_sb    = is_store && (funct3 == 3'b000);
  assign is_auipc = (opcode == 7'b0010111);
  assign is_jal = (opcode == 7'b1101111);
  assign is_beq = (opcode == 7'b1100011) && (funct3 == 3'b000);
  assign is_bne = (opcode == 7'b1100011) && (funct3 == 3'b001);
  assign is_sltu = (opcode == 7'b0110011) && (funct3 == 3'b011);
  assign is_xor = (opcode == 7'b0110011) && (funct3 == 3'b100);
  assign is_or = (opcode == 7'b0110011) && (funct3 == 3'b110);
  assign is_srai = (opcode == 7'b0010011) && (funct3 == 3'b101) && (inst[31:25] == 7'b0100000);
  assign is_andi = (opcode == 7'b0010011) && (funct3 == 3'b111);
  assign is_sll = (opcode == 7'b0110011) && (funct3 == 3'b001) && (inst[31:25] == 7'b0000000);
  assign is_and = (opcode == 7'b0110011) && (funct3 == 3'b111) && (inst[31:25] == 7'b0000000);
  assign is_xori = (opcode == 7'b0010011) && (funct3 == 3'b100);
  assign is_srli = (opcode == 7'b0010011) && (funct3 == 3'b101) && (inst[31:25] == 7'b0000000);
  assign is_bgeu = (opcode == 7'b1100011) && (funct3 == 3'b111);
  assign is_slli = (opcode == 7'b0010011) && (funct3 == 3'b001) && (inst[31:25] == 7'b0000000);
  assign is_blt = (opcode == 7'b1100011) && (funct3 == 3'b100);
  assign is_bltu = (opcode == 7'b1100011) && (funct3 == 3'b110);
  assign is_bge = (opcode == 7'b1100011) && (funct3 == 3'b101);
  assign is_slt = (opcode == 7'b0110011) && (funct3 == 3'b010);
  assign is_sra = (opcode == 7'b0110011) && (funct3 == 3'b101) && (inst[31:25] == 7'b0100000);
  assign is_srl = (opcode == 7'b0110011) && (funct3 == 3'b101) && (inst[31:25] == 7'b0000000);
  assign is_lh = is_load && (funct3 == 3'b001);
  assign is_lhu = is_load && (funct3 == 3'b101);
  assign is_sh = is_store && (funct3 == 3'b001);
  assign is_ori = (opcode == 7'b0010011) && (funct3 == 3'b110);
  assign is_lb = is_load && (funct3 == 3'b000);
  assign is_slti = (opcode == 7'b0010011) && (funct3 == 3'b010);
  assign is_csrrs = (opcode == 7'b1110011) && (funct3 == 3'b010);
  assign is_ecall = (inst == 32'h00000073);
  assign is_csrrw = (opcode == 7'b1110011) && (funct3 == 3'b001);
  assign is_mret = (inst == 32'h30200073);

  assign illegal_inst = ~(is_add || is_addi || is_lui || is_jalr || is_ebreak || is_lbu || is_lw || is_sw || is_sb || is_auipc || is_jal|| is_sub||is_sltiu || is_beq || is_bne || is_sltu || is_xor || is_or || is_srai || is_andi || is_sll || is_and|| is_xori|| is_srli || is_bgeu || is_slli||is_blt||is_bltu||is_bge||is_slt||is_sra||is_srl||is_lh||is_lhu||is_sh||is_ori||is_lb||is_slti||is_csrrs || is_ecall || is_csrrw || is_mret);
  
endmodule
