module top (
  input  clk,
  input  rst,

  output [31:0] pc
);

  // DPI-C 导入函数声明
  import "DPI-C" function void notify_ebreak(input int ebreak_code);
  import "DPI-C" function int pmem_read_dpi(input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);

  wire [31:0] inst;
  wire [31:0] next_pc;
  wire [31:0] rs1_data, rs2_data;
  wire [4:0]  rd;
  wire [31:0] imm, alu_result, load_data, write_data;
  wire is_add, is_addi, is_lui, is_load, is_store, is_jalr, mem_byte, write_en;
  wire is_lbu, is_ebreak,is_lw,is_sw, is_sb;
  
  wire [4:0] rs1_idx = inst[19:15];   // rs1
  wire [4:0] rs2_idx = inst[24:20];   // rs2
  wire [31:0] ebreak_code;
  wire [4:0] rd_idx  = rd;            // rd

  // 寄存器堆读出数据
  wire [31:0] rf_rdata1, rf_rdata2;

  assign inst = pmem_read_dpi(pc - 32'h80000000);    // 自动取指！
  
  // 实例化寄存器堆
  RegisterFile #(.ADDR_WIDTH(5), .DATA_WIDTH(32)) regfile_inst (
      .clk(clk),
      .wen(write_en),
      .waddr(rd_idx),
      .wdata(write_data),
      .raddr1(rs1_idx),
      .raddr2(rs2_idx),
      .rdata1(rf_rdata1),
      .rdata2(rf_rdata2),
      .rdata10(ebreak_code)
  );

  assign rs1_data = rf_rdata1;
  assign rs2_data = rf_rdata2;
  // 检测 ebreak 指令并调用 C++ 函数
  always @(posedge clk) begin
    if (is_ebreak) begin
      $display("EBREAK instruction detected at PC: 0x%08x", pc);
      notify_ebreak(ebreak_code);
    end
  end

  // 访存逻辑load_data
  reg [31:0] rdata;
  wire [31:0] mem_rdata;
  wire [31:0] mem_addr;
  wire mem_ren;
  wire mem_wen;
  wire [31:0] mem_wdata;
  wire [3:0] wmask;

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
  //读内存：组合逻辑
always @(*) begin
  if (mem_ren)
    rdata = pmem_read_dpi(mem_addr - 32'h80000000);
  else
    rdata = 32'b0;
end

//写内存：时序逻辑
always @(posedge clk) begin
  if (mem_wen) begin
    pmem_write_dpi(mem_addr - 32'h80000000, mem_wdata, {4'b0, wmask});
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
    .is_ebreak(is_ebreak),
    .alu_result(alu_result),
    .load_data(load_data),
    .current_pc(pc),
    .next_pc(next_pc),
    .write_data(write_data),
    .write_en(write_en)
  );

endmodule