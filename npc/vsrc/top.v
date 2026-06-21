`include "NPC_defines.v"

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
  output  [3:0] mem_wmask,
  output        inst_valid,
  output        illegal_inst
);

  wire [4:0]  rd , rs1, rs2;
  wire [31:0] rs1_data, rs2_data;
  wire [11:0] CSR_addr;
  wire [31:0] CSR_alu_result ;
  wire [31:0] CSR_rdata, CSR_wdata, mtvec_data, mepc_data;
  wire        CSR_en;
  wire [31:0] alu_result, load_data, write_data;
  wire        write_en;
  wire        lsu_stall;
  wire [31:0] ebreak_code;
  inst_decode_bundle_t idu_bundle;  // 译码信号

  assign rs1 = inst[19:15];
  assign rs2 = inst[24:20];
  assign rd = inst[11:7];
  assign CSR_addr = inst[31:20];

  `ifdef YOSYS  // Yosys综合
  wire [7:0]  imem_addr;
  wire [31:0] imem_rdata;
  wire [7:0]  dmem_addr;
  wire [31:0] dmem_rdata;
  wire        dmem_wen;
  wire [31:0] dmem_wdata;
  wire [3:0]  dmem_wmask;

  // 指令存储器 (256x32b, 只读)
  OnChipMem #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) imem (
    .clk    (clk),
    .raddr  (imem_addr),
    .rdata  (imem_rdata),
    .wen    (1'b0),
    .waddr  (8'b0),
    .wdata  (32'b0),
    .wmask  (4'b0)
  );

  // 数据存储器 (256x32b, 读写)
  OnChipMem #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) dmem (
    .clk    (clk),
    .raddr  (dmem_addr),
    .rdata  (dmem_rdata),
    .wen    (dmem_wen),
    .waddr  (dmem_addr),
    .wdata  (dmem_wdata),
    .wmask  (dmem_wmask)
  );
`endif

  RegisterFile #(.ADDR_WIDTH(5), .DATA_WIDTH(32)) regfile_inst (
      .clk(clk),
      .wen(write_en & inst_valid & ~lsu_stall),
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
    .idu_bundle(idu_bundle),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data),
    .en(CSR_en & inst_valid),
    .addr(CSR_addr),
    .wdata(CSR_wdata),
    .rdata(CSR_rdata)
  );


  IFU ifu_inst (
    .clk(clk),
    .rst(rst),
    .lsu_stall(lsu_stall),
    .next_pc(next_pc),
`ifdef YOSYS
    .imem_rdata(imem_rdata),
    .imem_addr(imem_addr),
`endif
    .inst(inst),
    .pc(pc),
    .inst_valid(inst_valid)
  );

  IDU idu_inst (
    .inst(inst),

    .idu_bundle(idu_bundle)
  );

  EXU exu_inst (
    .pc(pc),
    .idu_bundle(idu_bundle),
    .rs1_data(rs1_data),
    .rs2_data(rs2_data),
    .CSR_rdata(CSR_rdata),
    .CSR_alu_result(CSR_alu_result),
    .alu_result(alu_result)
  );

  LSU lsu_inst (
    .clk(clk),
    .rst(rst),
    .idu_bundle(idu_bundle),
    .inst_valid(inst_valid),
    .alu_result(alu_result),
    .rs2_data(rs2_data),
`ifdef YOSYS
    .dmem_rdata(dmem_rdata),
    .dmem_addr(dmem_addr),
    .dmem_wen(dmem_wen),
    .dmem_wdata_out(dmem_wdata),
    .dmem_wmask(dmem_wmask),
`endif
    .load_data(load_data),
    .mem_ren(mem_ren),
    .mem_wen(mem_wen),
    .mem_addr(mem_addr),
    .mem_wdata(mem_wdata),
    .mem_wmask(mem_wmask),
    .lsu_stall(lsu_stall)
  );

  WBU wbu_inst (
    .clk(clk),
    .rst(rst),
    .rd(rd),
    .idu_bundle(idu_bundle),
    .alu_result(alu_result),
    .load_data(load_data),
    .current_pc(pc),
    .ebreak_code(ebreak_code),
    .CSR_alu_result(CSR_alu_result),
    .CSR_en(CSR_en),
    .CSR_wdata(CSR_wdata),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data),
    .next_pc(next_pc),
    .write_data(write_data),
    .write_en(write_en)
  );

  assign illegal_inst = idu_bundle.illegal_inst;

endmodule
