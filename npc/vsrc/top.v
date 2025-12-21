module top (
  input  clk,
  input  rst,

  output [31:0] pc,
  input  [31:0] inst
);

  // DPI-C 导入函数声明
  import "DPI-C" function void notify_ebreak();
  import "DPI-C" function int pmem_read_dpi(input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);

  // 内部信号
  wire [31:0] next_pc;
  wire [31:0] rs1_data, rs2_data;
  wire [4:0]  rd;
  wire [31:0] imm, alu_result, load_data, write_data;
  wire is_add, is_addi, is_lui, is_load, is_store, is_jalr, mem_byte, write_en;
  wire is_lbu, is_ebreak,is_lw,is_sw, is_sb;
  //5 位寄存器索引
  wire [4:0] rs1_idx = inst[19:15];   // rs1 字段（源寄存器1）
  wire [4:0] rs2_idx = inst[24:20];   // rs2 字段（源寄存器2）
  wire [4:0] rd_idx  = rd;            // 目标寄存器索引（来自指令译码单元 IDU）

  // 寄存器堆读出数据
  wire [31:0] rf_rdata1, rf_rdata2;

  // 实例化 32 寄存器堆
  RegisterFile #(.ADDR_WIDTH(5), .DATA_WIDTH(32)) regfile_inst (
      .clk(clk),
      .wen(write_en && (rd_idx != 5'd0)),  // ← 关键：x0 (5'd0) 不允许写入
      .waddr(rd_idx),
      .wdata(write_data),
      .raddr1(rs1_idx),
      .raddr2(rs2_idx),
      .rdata1(rf_rdata1),
      .rdata2(rf_rdata2)
  );

  // 强制 x0 读出为 0（即使内部 rf[0] 被错误写入）
  assign rs1_data = (rs1_idx == 5'd0) ? 32'b0 : rf_rdata1;
  assign rs2_data = (rs2_idx == 5'd0) ? 32'b0 : rf_rdata2;

  // 检测 ebreak 指令并调用 C++ 函数
  always @(posedge clk) begin
    if (is_ebreak) begin
      $display("EBREAK instruction detected at PC: 0x%08x", pc);
      notify_ebreak();
    end
  end

  // 访存逻辑load_data
  reg [31:0] rdata;
  wire [31:0] mem_rdata;
  wire [31:0] mem_addr;
  wire mem_ren;
  wire mem_wen;
  wire [31:0] mem_wdata;
  wire [7:0] wmask;

  // 访存单元实例化
  LSU lsu_inst (
    .is_load(is_load),
    .is_store(is_store),
    .is_lbu(is_lbu),
    .is_lw(is_lw),
    .mem_byte(mem_byte),
    .alu_result(alu_result),
    .rs2_data(rs2_data),
    .mem_rdata(rdata),
    .mem_addr(mem_addr),
    .mem_wen(mem_wen),
    .mem_ren(mem_ren),
    .mem_wdata(mem_wdata),
    .wmask(wmask),
    .load_data(load_data)
  );

  // 访存操作
  always @(*) begin
    rdata = 0;
    if (mem_ren || mem_wen) begin
      rdata = pmem_read_dpi(mem_addr);
      if (mem_wen) begin
        pmem_write_dpi(mem_addr, mem_wdata, wmask);
      end
    end
  end

  // 功能模块实例化
  IFU ifu_inst (
    .clk(clk),
    .rst(rst),
    .next_pc(next_pc),
    .pc(pc)
  );

  IDU idu_inst (
    .inst(inst),
    .rd(rd),
    .imm(imm),
    .is_add(is_add),
    .is_addi(is_addi),
    .is_lui(is_lui),
    .is_load(is_load),
    .is_store(is_store),
    .is_jalr(is_jalr),
    .is_ebreak(is_ebreak),
    .mem_byte(mem_byte),
    .is_lbu(is_lbu),
    .is_lw(is_lw),
    .is_sw(is_sw),   
    .is_sb(is_sb)     
  );

  EXU exu_inst (
    .is_add(is_add),
    .is_addi(is_addi),
    .is_lui(is_lui),
    .is_jalr(is_jalr),
    .is_load(is_load),
    .is_store(is_store),
    .rs1_data(rs1_data),
    .rs2_data(rs2_data),
    .imm(imm),
    .alu_result(alu_result)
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
    .alu_result(alu_result),
    .load_data(load_data),
    .current_pc(pc),
    .next_pc(next_pc),
    .write_data(write_data),
    .write_en(write_en)
  );

endmodule