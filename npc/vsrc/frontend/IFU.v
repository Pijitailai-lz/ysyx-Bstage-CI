`include "NPC_defines.v"

module ysyx_25110284_IFU #(
  parameter integer ICACHE_INDEX_BITS = 2,
  parameter integer ICACHE_BLOCK_BYTES = 16
) (
  input clk, input rst,

  //重定向
  input redirect_valid,
  input [31:0] redirect_target,

  //fence.i冲刷
  input fence_icache_flush,

  //流水线控制信号
  input  id_to_if_stall,
  output reg if_to_id_valid,
  output var if_to_id_bundle_t if_to_id_bits,

  //分支预测
  output [31:0] bpu_pc,
  input        bpu_hit,
  input        bpu_taken,
  input [31:0] bpu_target,

  //总线接口
  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m

  //仿真观察
`ifndef YOSYS
  ,
  output [31:0] PCTrace_fetch_pc,
  output reg [3:0] PCTrace_status

`ifdef RTL_STATISTICS
  ,
  output [1:0] STA_ifu_cache_result,
  output       STA_ifu_miss_wait
`endif
`endif
);

`ifndef YOSYS
  reg [63:0] sim_cycle;
  wire PCTrace_cache_lookup_phase;
  wire PCTrace_cache_hit_resp_phase;
  wire PCTrace_cache_fill_resp_phase;
  wire PCTrace_cache_bypass_resp_phase;
`endif

  //cache请求和响应
  wire cache_resp_valid;
  wire [31:0] cache_resp_inst;
  wire cache_resp_error;

  //IF/ID可接收下游消费；当前指令可流向ID
  wire if_to_id_free = !if_to_id_valid || !id_to_if_stall;
  wire if_can_issue = if_to_id_valid && !redirect_valid;
  wire if_to_id_fire = if_to_id_free && if_can_issue;


  //IF向cahce请求取指
  //IF请求
  wire cache_req_valid = if_to_id_free && !redirect_valid;

  //当前指令预测的下一 PC
  wire [31:0] bpu_next_pc =
      if_to_id_bits.bpu_taken
          ? if_to_id_bits.bpu_target
          : (if_to_id_bits.pc + 32'd4);

  //请求的地址
  wire [31:0] cache_req_addr =
      if_to_id_valid ? bpu_next_pc
                     : if_to_id_bits.pc;

  assign bpu_pc = cache_req_addr;

  //ICache响应写入IF
  //IF能接收
  wire cache_to_if_free = if_to_id_free && !redirect_valid;
  //ICache能发送
  wire cache_can_issue = cache_resp_valid && !redirect_valid;
  //IF接收ICache数据
  wire cache_to_if_fire = cache_to_if_free && cache_can_issue;


  //取指逻辑
  always @(posedge clk or posedge rst) begin
    //复位
    if (rst) begin
      if_to_id_valid <= 1'b0;
      if_to_id_bits.pc <= `ysyx_25110284_PC_START;
      if_to_id_bits.inst <= 32'b0;
      if_to_id_bits.exception <= '0;
      if_to_id_bits.bpu_hit <= 1'b0;
      if_to_id_bits.bpu_taken <= 1'b0;
      if_to_id_bits.bpu_target <= 32'b0;

`ifndef YOSYS
      sim_cycle <= 64'b0;
      if_to_id_bits.fetch_cycle <= 64'b0;
`endif

    //重定向
    end else if (redirect_valid) begin
      if_to_id_bits.pc <= redirect_target;
      if_to_id_valid <= 1'b0;
      if_to_id_bits.exception <= '0;
      if_to_id_bits.bpu_hit <= 1'b0;
      if_to_id_bits.bpu_taken <= 1'b0;
      if_to_id_bits.bpu_target <= 32'b0;

`ifndef YOSYS
      sim_cycle <= sim_cycle + 64'd1;
      if_to_id_bits.fetch_cycle <= sim_cycle + 64'd1;
`endif

    end else begin
`ifndef YOSYS
      sim_cycle <= sim_cycle + 64'd1;
`endif
      //新指令写入 IF/ID；若同拍 if_to_id_fire 为 1，
      //旧指令由 IDU 写入 ID/EX，本分支只负责用新指令覆盖 IF/ID
      if (cache_to_if_fire) begin
        if_to_id_bits.inst <= cache_resp_inst;
        if_to_id_bits.pc <= cache_req_addr;
        if_to_id_valid <= 1'b1;
        if_to_id_bits.bpu_hit <= bpu_hit;
        if_to_id_bits.bpu_taken <= bpu_taken;
        if_to_id_bits.bpu_target <= bpu_target;
        //cause 0：指令地址非对齐
        if (cache_req_addr[1:0] != 2'b00) begin
          if_to_id_bits.exception.valid <= 1'b1;
          if_to_id_bits.exception.cause <= 4'd0;
        end else if 
        //cause 1：指令访问错误
        (cache_resp_error) begin
          if_to_id_bits.exception.valid <= 1'b1;
          if_to_id_bits.exception.cause <= 4'd1;
        end else begin
          if_to_id_bits.exception <= '0;
        end

`ifndef YOSYS
        if_to_id_bits.fetch_cycle <= sim_cycle + 64'd1;
`endif
      //ID接收当前指令后，按顺序取下一指令
      end else if (if_to_id_fire) begin
        if_to_id_bits.pc <= bpu_next_pc;
        if_to_id_valid <= 1'b0;

`ifndef YOSYS
        if_to_id_bits.fetch_cycle <= sim_cycle + 64'd1;
`endif
      end
    end
  end

  // 例化 ICache
  ysyx_25110284_ICache #(
    .INDEX_BITS(ICACHE_INDEX_BITS),
    .BLOCK_BYTES(ICACHE_BLOCK_BYTES)
  ) cache (
    .clk(clk),
    .rst(rst),
    .fence_icache_flush(fence_icache_flush),
    .cancel(redirect_valid),
    .req_valid(cache_req_valid),
    .req_addr(cache_req_addr),
    .resp_valid(cache_resp_valid),
    .resp_ready(cache_to_if_free),
    .resp_inst(cache_resp_inst),
    .resp_error(cache_resp_error),
    .axi_m2s(axi_m2s),
    .axi_s2m(axi_s2m)
`ifndef YOSYS
    ,
    .PCTrace_lookup_phase(PCTrace_cache_lookup_phase),
    .PCTrace_hit_resp_phase(PCTrace_cache_hit_resp_phase),
    .PCTrace_fill_resp_phase(PCTrace_cache_fill_resp_phase),
    .PCTrace_bypass_resp_phase(PCTrace_cache_bypass_resp_phase)
`ifdef RTL_STATISTICS
    ,
    .STA_cache_result(STA_ifu_cache_result),
    .STA_miss_wait(STA_ifu_miss_wait)
`endif
`endif
  );

`ifndef YOSYS
  //仿真观察
  assign PCTrace_fetch_pc = if_to_id_bits.pc;

  localparam [3:0] PCTRACE_FETCH       = 4'd0;
  localparam [3:0] PCTRACE_STALL       = 4'd1;
  localparam [3:0] PCTRACE_AR_WAIT     = 4'd2;
  localparam [3:0] PCTRACE_R_WAIT      = 4'd3;
  localparam [3:0] PCTRACE_AR_FIRE     = 4'd4;
  localparam [3:0] PCTRACE_LOOKUP      = 4'd5;
  localparam [3:0] PCTRACE_HIT_RESP    = 4'd6;
  localparam [3:0] PCTRACE_FILL_RESP   = 4'd7;
  localparam [3:0] PCTRACE_BYPASS_RESP = 4'd8;
  localparam [3:0] PCTRACE_OTHER       = 4'd9;

  always @(*) begin
    PCTrace_status = PCTRACE_OTHER;
    if (if_to_id_fire)
      PCTrace_status = PCTRACE_FETCH;
    else if (if_to_id_valid && id_to_if_stall)
      PCTrace_status = PCTRACE_STALL;
    else if (axi_m2s.arvalid && !axi_s2m.arready)
      PCTrace_status = PCTRACE_AR_WAIT;
    else if (axi_m2s.rready && !axi_s2m.rvalid)
      PCTrace_status = PCTRACE_R_WAIT;
    else if (axi_m2s.arvalid && axi_s2m.arready)
      PCTrace_status = PCTRACE_AR_FIRE;
    else if (PCTrace_cache_lookup_phase)
      PCTrace_status = PCTRACE_LOOKUP;
    else if (PCTrace_cache_hit_resp_phase)
      PCTrace_status = PCTRACE_HIT_RESP;
    else if (PCTrace_cache_fill_resp_phase)
      PCTrace_status = PCTRACE_FILL_RESP;
    else if (PCTrace_cache_bypass_resp_phase)
      PCTrace_status = PCTRACE_BYPASS_RESP;
  end
`endif
endmodule
