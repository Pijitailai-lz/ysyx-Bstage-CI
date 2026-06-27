`include "NPC_defines.v"

module LSU (
  input clk, input rst,
  input inst_decode_bundle_t idu_bundle,
  input inst_valid,
  input [31:0] alu_result,
  input [31:0] rs2_data,
  output o_lsu_arvalid, input i_lsu_arready, output [31:0] o_lsu_araddr,
  input i_lsu_rvalid, output o_lsu_rready, input [31:0] i_lsu_rdata, input [1:0] i_lsu_rresp,
  output o_lsu_awvalid, input i_lsu_awready, output [31:0] o_lsu_awaddr,
  output o_lsu_wvalid, input i_lsu_wready, output [31:0] o_lsu_wdata, output [3:0] o_lsu_wstrb,
  input i_lsu_bvalid, output o_lsu_bready, input [1:0] i_lsu_bresp,
  output [31:0] mem_addr, output [31:0] mem_wdata,
  output mem_ren, output mem_wen, output [3:0] mem_wmask,
  output reg [31:0] load_data,
  output lsu_stall
);

  reg [3:0] wmask; reg [31:0] wdata;
  wire [31:0] addr;

  assign addr = alu_result;
  assign mem_addr = {alu_result[31:2], 2'b0};
  assign mem_ren = idu_bundle.is_load;
  assign mem_wen = idu_bundle.is_store;
  assign mem_wmask = wmask;
  assign mem_wdata = wdata;

  always @(*) begin
    load_data = 32'b0;
    if (idu_bundle.is_load) begin
      if (idu_bundle.is_lbu) begin
        case (addr[1:0])
          2'b00: load_data = {24'b0, i_lsu_rdata[7:0]};
          2'b01: load_data = {24'b0, i_lsu_rdata[15:8]};
          2'b10: load_data = {24'b0, i_lsu_rdata[23:16]};
          2'b11: load_data = {24'b0, i_lsu_rdata[31:24]};
        endcase
      end else if (idu_bundle.is_lw) load_data = i_lsu_rdata;
      else if (idu_bundle.is_lh) begin
        case (addr[1:0])
          2'b00: load_data = {{16{i_lsu_rdata[15]}}, i_lsu_rdata[15:0]};
          2'b10: load_data = {{16{i_lsu_rdata[31]}}, i_lsu_rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lhu) begin
        case (addr[1:0])
          2'b00: load_data = {{16{1'b0}}, i_lsu_rdata[15:0]};
          2'b10: load_data = {{16{1'b0}}, i_lsu_rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lb) begin
        case (addr[1:0])
          2'b00: load_data = {{24{i_lsu_rdata[7]}}, i_lsu_rdata[7:0]};
          2'b01: load_data = {{24{i_lsu_rdata[15]}}, i_lsu_rdata[15:8]};
          2'b10: load_data = {{24{i_lsu_rdata[23]}}, i_lsu_rdata[23:16]};
          2'b11: load_data = {{24{i_lsu_rdata[31]}}, i_lsu_rdata[31:24]};
        endcase
      end
    end
  end

  always @(*) begin
    wdata = 32'b0; wmask = 4'b0000;
    if (idu_bundle.is_store) begin
      if (idu_bundle.is_sb) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0001; wdata = rs2_data << 0; end
          2'b01: begin wmask = 4'b0010; wdata = rs2_data << 8; end
          2'b10: begin wmask = 4'b0100; wdata = rs2_data << 16; end
          2'b11: begin wmask = 4'b1000; wdata = rs2_data << 24; end
        endcase
      end else if (idu_bundle.is_sw) begin wmask = 4'b1111; wdata = rs2_data; end
      else if (idu_bundle.is_sh) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0011; wdata = rs2_data; end
          2'b10: begin wmask = 4'b1100; wdata = rs2_data << 16; end
          default: begin wmask = 4'b0000; wdata = 32'b0; end
        endcase
      end
    end
  end

  localparam LSU_IDLE = 1'b0, LSU_WAIT = 1'b1;
  reg lsu_state, lsu_is_load;
  reg arvalid_r, awvalid_r, wvalid_r;

  assign o_lsu_arvalid = arvalid_r & inst_valid & idu_bundle.is_load & ~was_wait;
  assign o_lsu_awvalid = awvalid_r & inst_valid & idu_bundle.is_store & ~was_wait;
  assign o_lsu_wvalid  = wvalid_r  & inst_valid & idu_bundle.is_store & ~was_wait;
  assign o_lsu_araddr = mem_addr;
  assign o_lsu_awaddr = mem_addr;
  assign o_lsu_wdata = wdata;
  assign o_lsu_wstrb = wmask;
  assign o_lsu_rready = 1'b1;
  assign o_lsu_bready = 1'b1;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      lsu_state <= LSU_IDLE; 
      lsu_is_load <= 1'b0;
      arvalid_r <= 1'b1; 
      awvalid_r <= 1'b1;
      wvalid_r <= 1'b1;
    end else begin
      if (lsu_state == LSU_IDLE) begin
        if (inst_valid & ~was_wait & ((idu_bundle.is_load & arvalid_r & i_lsu_arready)
        | (idu_bundle.is_store & awvalid_r & i_lsu_awready))) begin
          lsu_is_load <= idu_bundle.is_load;
          arvalid_r <= 1'b0; 
          awvalid_r <= 1'b0;
          wvalid_r <= 1'b0;
          lsu_state <= LSU_WAIT;
        end
      end else if (lsu_state == LSU_WAIT) begin
        if (lsu_is_load ? (i_lsu_rvalid & o_lsu_rready) : (i_lsu_bvalid & o_lsu_bready)) begin
          arvalid_r <= 1'b1; 
          awvalid_r <= 1'b1; 
          wvalid_r <= 1'b1;
          lsu_state <= LSU_IDLE;
        end
      end
    end
  end

  // 只在 lsu_state==IDLE 且 lsu_state 上一拍也是 IDLE（非刚从 WAIT 来）才触发
  reg was_wait;
  always @(posedge clk or posedge rst)
    if (rst) was_wait <= 0;
    else was_wait <= (lsu_state == LSU_WAIT);

  assign lsu_stall = (lsu_state == LSU_IDLE) & (idu_bundle.is_load | idu_bundle.is_store) & inst_valid & ~was_wait
                    | (lsu_state == LSU_WAIT);
endmodule
