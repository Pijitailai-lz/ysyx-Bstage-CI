`include "NPC_defines.v"

module IFU (
  input clk, input rst,
  input [31:0] next_pc,
  input lsu_stall,
  //AR
  output o_ifu_arvalid, input i_ifu_arready, output [31:0] o_ifu_araddr,
  //R
  input i_ifu_rvalid, output o_ifu_rready, input [31:0] i_ifu_rdata, input [1:0] i_ifu_rresp,
  //置零
  output o_ifu_awvalid, output o_ifu_wvalid, output o_ifu_bready,
  
  output [31:0] inst, output [31:0] pc, output reg inst_valid
);

  localparam IDLE = 1'b0, WAIT = 1'b1;

  reg state;
  reg [31:0] pc_r;
  reg arvalid_r;
  reg [31:0] latch_data;     // 锁存的指令

  assign pc = pc_r;
  assign o_ifu_araddr = pc_r;
  assign o_ifu_arvalid = arvalid_r;
  assign o_ifu_rready = (state == WAIT) & !inst_valid;
  assign o_ifu_awvalid = 1'b0;
  assign o_ifu_wvalid = 1'b0;
  assign o_ifu_bready = 1'b0;

  assign inst = latch_data;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      pc_r <= 32'h80000000;
      state <= IDLE;
      arvalid_r <= 1'b1;
      inst_valid <= 1'b0;
      latch_data <= 32'b0;
    end else begin
      if (state == IDLE) begin
        if (arvalid_r & i_ifu_arready) begin
          arvalid_r <= 1'b0;
          state <= WAIT;
        end
      end else begin
        if (i_ifu_rvalid & o_ifu_rready) begin
          latch_data <= i_ifu_rdata;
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
