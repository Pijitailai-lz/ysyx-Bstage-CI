module top (
  input  clk,
  input  rst,

  output [31:0] pc,
  output [31:0] inst,    
  output [31:0] next_pc,
  
  output        mem_ren,
  output        mem_wen,
  output [31:0] mem_addr,
  output [31:0] mem_wdata,
  output  [7:0] mem_wmask,
  output        illegal_inst,
  output        skip_ecall
);

  wire [4:0]  rd , rs1, rs2;
  wire [31:0] rs1_data, rs2_data;
  wire [11:0] CSR_addr;
  wire [31:0] CSR_alu_result ;
  wire [31:0] CSR_rdata, CSR_wdata, mtvec_data, mepc_data;
  wire        CSR_en;
  wire [31:0] imm, alu_result, load_data, write_data;
  wire is_add, is_addi, is_lui, is_load, is_store, is_jalr, is_lbu, is_ebreak, is_lw, is_sw, is_sb, is_auipc, is_jal, is_sub, is_sltiu, is_beq, is_bne, is_sltu, is_xor,is_or, is_srai, is_andi, is_sll, is_and, is_xori, is_srli, is_bgeu, is_slli, is_blt, is_bltu, is_bge, is_slt, is_sra, is_srl, is_lh, is_lhu, is_sh, is_ori, is_lb, is_slti, is_csrrs, is_ecall, is_csrrw, is_mret;
  wire write_en;
  wire [31:0] ebreak_code;

  assign rs1 = inst[19:15];
  assign rs2 = inst[24:20];
  assign rd = inst[11:7];
  assign CSR_addr = inst[31:20];
  
  RegisterFile #(.ADDR_WIDTH(5), .DATA_WIDTH(32)) regfile_inst (
      .clk(clk),
      .wen(write_en),
      .waddr(rd),
      .wdata(write_data),
      .raddr1(rs1),
      .raddr2(rs2),

      .rdata1(rs1_data),
      .rdata2(rs2_data),
      .rdata10(ebreak_code)
  );

  CSR csr_inst (
    .clk(clk),
    .rst(rst),
    .pc(pc),
    .is_ecall(is_ecall),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data),
    .en(CSR_en),
    .addr(CSR_addr),
    .wdata(CSR_wdata),
    .rdata(CSR_rdata),
    .skip_ecall(skip_ecall)
  );

  IFU ifu_inst (
    .clk(clk),
    .rst(rst),
    .next_pc(next_pc),

    .inst(inst),
    .pc(pc)
  );

  IDU idu_inst (
    .inst(inst),

    .imm(imm),
    .is_add(is_add),
    .is_addi(is_addi),
    .is_lui(is_lui),
    .is_load(is_load),
    .is_store(is_store),
    .is_jalr(is_jalr),
    .is_ebreak(is_ebreak),
    .is_lbu(is_lbu),
    .is_lw(is_lw),
    .is_sw(is_sw),   
    .is_sb(is_sb),
    .is_auipc(is_auipc),
    .is_sub(is_sub),
    .is_jal(is_jal),
    .is_beq(is_beq),
    .is_bne(is_bne),
    .is_bgeu(is_bgeu),
    .is_sltu(is_sltu),
    .is_sltiu(is_sltiu),
    .is_xor(is_xor),
    .is_or(is_or),
    .is_srai(is_srai),
    .is_andi(is_andi),
    .is_sll(is_sll),
    .is_and(is_and),
    .is_xori(is_xori),
    .is_srli(is_srli),
    .is_slli(is_slli),
    .is_blt(is_blt),
    .is_bltu(is_bltu),
    .is_bge(is_bge),
    .is_slt(is_slt),
    .is_sra(is_sra),
    .is_srl(is_srl),
    .is_lh(is_lh),
    .is_lhu(is_lhu),
    .is_sh(is_sh),
    .is_ori(is_ori),
    .is_slti(is_slti),
    .is_lb(is_lb),

    .is_csrrs(is_csrrs),
    .is_csrrw(is_csrrw),
    .is_ecall(is_ecall),
    .is_mret(is_mret),

    .illegal_inst(illegal_inst)
  );

  EXU exu_inst (
    .pc(pc),
    .is_add(is_add),
    .is_addi(is_addi),
    .is_lui(is_lui),
    .is_auipc(is_auipc),
    .is_jalr(is_jalr),
    .is_jal(is_jal),
    .is_sub(is_sub),
    .is_sltiu(is_sltiu),
    .is_slti(is_slti),
    .is_beq(is_beq),
    .is_bne(is_bne),
    .is_bgeu(is_bgeu),
    .is_sltu(is_sltu),
    .is_xor(is_xor),
    .is_or(is_or),
    .is_srai(is_srai),
    .is_andi(is_andi),
    .is_sll(is_sll),
    .is_and(is_and),
    .is_xori(is_xori),
    .is_srli(is_srli),
    .is_slli(is_slli),
    .is_slt(is_slt),
    .is_blt(is_blt),
    .is_bltu(is_bltu),
    .is_bge(is_bge),
    .is_sra(is_sra),
    .is_srl(is_srl),
    .is_ori(is_ori),
    .is_load(is_load),
    .is_store(is_store),
    .rs1_data(rs1_data),
    .rs2_data(rs2_data),
    .imm(imm),

    .is_csrrs(is_csrrs),
    .is_csrrw(is_csrrw),
    .CSR_rdata(CSR_rdata),
    .CSR_alu_result(CSR_alu_result),

    .alu_result(alu_result)
  );

  LSU lsu_inst (
    .clk(clk),           
    .is_load(is_load),
    .is_store(is_store),
    .is_lbu(is_lbu),
    .is_lw(is_lw),
    .is_lh(is_lh),
    .is_lhu(is_lhu),
    .is_sw(is_sw),
    .is_sb(is_sb),
    .is_sh(is_sh),
    .is_lb(is_lb),
    .alu_result(alu_result),
    .rs2_data(rs2_data),
    .rst(rst),
    
    .load_data(load_data),
    .mem_ren(mem_ren),
    .mem_wen(mem_wen),
    .mem_addr(mem_addr),
    .mem_wdata(mem_wdata),
    .mem_wmask(mem_wmask)
  );

  WBU wbu_inst (
    .clk(clk),
    .rst(rst),
    .rd(rd),
    .is_add(is_add),
    .is_addi(is_addi),
    .is_lui(is_lui),
    .is_load(is_load),
    .is_jalr(is_jalr),
    .is_jal(is_jal),
    .is_sub(is_sub),
    .is_sltiu(is_sltiu),
    .is_ebreak(is_ebreak),
    .is_auipc(is_auipc),
    .is_beq(is_beq),
    .is_bne(is_bne),
    .is_bgeu(is_bgeu),
    .is_sltu(is_sltu),
    .is_xor(is_xor),
    .is_or(is_or),
    .is_srai(is_srai),
    .is_andi(is_andi),
    .is_sll(is_sll),
    .is_and(is_and),
    .is_xori(is_xori),
    .is_srli(is_srli),
    .is_slli(is_slli),
    .is_slt(is_slt),
    .is_sra(is_sra),
    .is_blt(is_blt),
    .is_srl(is_srl),
    .is_bge(is_bge),
    .is_ori(is_ori),
    .is_bltu(is_bltu),
    .is_slti(is_slti),
    .alu_result(alu_result),
    .load_data(load_data),
    .current_pc(pc),
    .ebreak_code(ebreak_code),

    .is_csrrs(is_csrrs),
    .is_mret(is_mret),
    .is_csrrw(is_csrrw),
    .is_ecall(is_ecall),
    .CSR_alu_result(CSR_alu_result),
    .CSR_en(CSR_en),
    .CSR_wdata(CSR_wdata),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data),

    .next_pc(next_pc),
    .write_data(write_data),
    .write_en(write_en)
  );
endmodule

