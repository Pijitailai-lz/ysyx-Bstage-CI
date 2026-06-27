`include "NPC_defines.v"

module IFU (
  input clk, input rst,
  input [31:0] next_pc,
  input lsu_stall,
  output o_ifu_arvalid, input i_ifu_arready, output [31:0] o_ifu_araddr,
  input i_ifu_rvalid, output o_ifu_rready, input [31:0] i_ifu_rdata, input [1:0] i_ifu_rresp,
  output o_ifu_awvalid, output o_ifu_wvalid, output o_ifu_bready,
  output [31:0] inst, output [31:0] pc, output inst_valid
);

  localparam IDLE = 1'b0, WAIT = 1'b1;

  reg state;
  reg [31:0] pc_r;
  reg arvalid_r;
  reg rvalid_pending;       // 数据将在下一周期就绪
  reg rvalid_int;            // 数据就绪
  reg [31:0] latch_data;     // 锁存的指令 (不被后续 LSU 读覆盖)

  assign pc = pc_r;
  assign o_ifu_araddr = pc_r;
  assign o_ifu_arvalid = arvalid_r;
  assign o_ifu_rready = 1'b1;
  assign o_ifu_awvalid = 1'b0;
  assign o_ifu_wvalid = 1'b0;
  assign o_ifu_bready = 1'b0;

  assign inst = latch_data;
  assign inst_valid = rvalid_int;

  // 锁存: 数据稳定时将指令存到 latch_data
  always @(posedge clk or posedge rst)
    if (rst) latch_data <= 32'b0;
    else if (rvalid_pending) latch_data <= i_ifu_rdata;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      pc_r <= 32'h80000000;
      state <= IDLE;
      arvalid_r <= 1'b1;
      rvalid_pending <= 1'b0;
      rvalid_int <= 1'b0;
    end else begin
      rvalid_pending <= 1'b0;    // 默认: 只持续 1 拍

      if (state == IDLE) begin
        if (arvalid_r & i_ifu_arready) begin
          arvalid_r <= 1'b0;
          rvalid_pending <= 1'b1;   // 发起读, 下周期数据到
          state <= WAIT;
        end
      end else begin
        if (rvalid_pending) begin
          rvalid_int <= 1'b1;       // 数据已就绪, inst 稳定可用
        end
        if (rvalid_int & !lsu_stall) begin
          pc_r <= next_pc;
          arvalid_r <= 1'b1;
          rvalid_int <= 1'b0;
          state <= IDLE;
        end
      end
    end
  end
endmodule
