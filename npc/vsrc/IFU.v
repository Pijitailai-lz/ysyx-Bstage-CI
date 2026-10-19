`include "NPC_defines.v"

module ysyx_25110284_IFU (
  input clk, input rst,
  input [31:0] next_pc,
  input lsu_stall,
  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m,
  
  output [31:0] inst, output [31:0] pc, output reg inst_valid
);

  localparam IDLE = 1'b0, WAIT = 1'b1;

  reg state;
  reg [31:0] pc_r;
  reg arvalid_r;
  reg [31:0] latch_data;     // 锁存的指令

  assign pc = pc_r;
  // IFU 只使用 AR/R，其余主机输出字段统一置零。
  always @(*) begin
    axi_m2s = '0;
    axi_m2s.arvalid = arvalid_r;
    axi_m2s.araddr  = pc_r;
    axi_m2s.arsize  = 3'b010; // 4 bytes
    axi_m2s.arburst = 2'b01;  // INCR，单拍时不会发生地址递增
    axi_m2s.rready  = (state == WAIT) & !inst_valid;
  end

  assign inst = latch_data;

  always @(posedge clk or posedge rst) begin
    if (rst) begin

`ifdef NPC_TARGET
      pc_r <= 32'h80000000;
`elsif SOC_TARGET
      pc_r <= 32'h30000000;
`endif
      state <= IDLE;
      arvalid_r <= 1'b1;
      inst_valid <= 1'b0;
      latch_data <= 32'b0;
    end else begin
      if (state == IDLE) begin
        if (arvalid_r & axi_s2m.arready) begin
          arvalid_r <= 1'b0;
          state <= WAIT;
        end
      end else begin
        if (axi_s2m.rvalid & axi_m2s.rready) begin
          latch_data <= axi_s2m.rdata;
          inst_valid <= 1'b1;
        end
        if (inst_valid & !lsu_stall) begin
          pc_r <= next_pc;
          arvalid_r <= 1'b1;
          inst_valid <= 1'b0;
          state <= IDLE;
        end
      end
    end
  end
endmodule
