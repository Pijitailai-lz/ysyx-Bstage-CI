`include "NPC_defines.v"

module ysyx_25110284_Memory #(DATA_WIDTH = 32) (
  input  clk, input  rst,

  //总线接口
  input  axi_m2s_bundle_t axi_m2s,
  output axi_s2m_bundle_t axi_s2m
);

`ifndef  YOSYS
  //仿真存储接口
  import "DPI-C" function int  pmem_read_dpi (input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);

  //读事务状态
  reg [DATA_WIDTH-1:0] rdata_r;
  reg        rvalid_r;
  reg        rlast_r;
  reg [7:0]  r_beats_left;
  reg [31:0] r_addr_q;
  //写事务状态
  reg        bvalid_r;
  reg [31:0] awaddr_r;
  reg [DATA_WIDTH-1:0] wdata_r;
  reg [DATA_WIDTH/8-1:0] wstrb_r;
  reg        aw_pending;
  reg        w_pending;

  //总线响应
  always @(*) begin
    axi_s2m = '0;
    axi_s2m.arready = !rvalid_r;
    axi_s2m.rvalid  = rvalid_r;
    axi_s2m.rdata   = rdata_r;
    axi_s2m.rlast   = rlast_r;
    axi_s2m.awready = !aw_pending & !bvalid_r;
    axi_s2m.wready  = !w_pending & !bvalid_r;
    axi_s2m.bvalid  = bvalid_r;
  end

  wire aw_fire = axi_m2s.awvalid & axi_s2m.awready;
  wire w_fire  = axi_m2s.wvalid  & axi_s2m.wready;
  wire write_ready = (aw_pending | aw_fire) & (w_pending | w_fire) & !bvalid_r;
  wire [31:0] write_addr = aw_fire ? axi_m2s.awaddr : awaddr_r;
  wire [DATA_WIDTH-1:0] write_data = w_fire ? axi_m2s.wdata : wdata_r;
  wire [DATA_WIDTH/8-1:0] write_strb = w_fire ? axi_m2s.wstrb : wstrb_r;

  //总线状态机
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      rvalid_r <= 1'b0;
      rlast_r <= 1'b0;
      r_beats_left <= 8'b0;
      r_addr_q <= 32'b0;
      rdata_r <= 32'b0;
      bvalid_r <= 1'b0;
      awaddr_r <= 32'b0;
      wdata_r <= 32'b0;
      wstrb_r <= 4'b0;
      aw_pending <= 1'b0;
      w_pending <= 1'b0;
    end else begin
      if (axi_m2s.arvalid & axi_s2m.arready) begin
        rdata_r  <= pmem_read_dpi(axi_m2s.araddr);
        r_addr_q <= axi_m2s.araddr;
        r_beats_left <= axi_m2s.arlen;
        rlast_r <= (axi_m2s.arlen == 8'd0);
        rvalid_r <= 1'b1;
      end else if (rvalid_r & axi_m2s.rready) begin
        if (rlast_r) begin
          rvalid_r <= 1'b0;
        end else begin
          rdata_r <= pmem_read_dpi(r_addr_q + 32'd4);
          r_addr_q <= r_addr_q + 32'd4;
          r_beats_left <= r_beats_left - 8'd1;
          rlast_r <= (r_beats_left == 8'd1);
        end
      end

      if (aw_fire) begin
        awaddr_r <= axi_m2s.awaddr;
        aw_pending <= 1'b1;
      end
      if (w_fire) begin
        wdata_r <= axi_m2s.wdata;
        wstrb_r <= axi_m2s.wstrb;
        w_pending <= 1'b1;
      end
      if (write_ready) begin
        pmem_write_dpi(write_addr, write_data, {4'b0, write_strb});
        bvalid_r <= 1'b1;
        aw_pending <= 1'b0;
        w_pending <= 1'b0;
      end else if (bvalid_r & axi_m2s.bready) begin
        bvalid_r <= 1'b0;
      end
    end
  end
`else
  assign axi_s2m = '0;
`endif
endmodule
