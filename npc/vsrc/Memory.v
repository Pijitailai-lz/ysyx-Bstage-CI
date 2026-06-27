// AXI4-Lite 存储器: 纯 slave，内部封 DPI-C
module Memory (
  input  clk, input  rst,
  // 读地址 (AR)
  input         i_arvalid, output o_arready, input  [31:0] i_araddr,
  // 读数据 (R)
  output        o_rvalid,  input  i_rready,  output [31:0] o_rdata, output [1:0] o_rresp,
  // 写地址 (AW)
  input         i_awvalid, output o_awready, input  [31:0] i_awaddr,
  // 写数据 (W)
  input         i_wvalid,  output o_wready,  input  [31:0] i_wdata, input [3:0] i_wstrb,
  // 写响应 (B)
  output        o_bvalid,  input  i_bready,  output [1:0] o_bresp
);

`ifndef YOSYS
  import "DPI-C" function int  pmem_read_dpi (input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);
`endif

  reg [31:0] rdata_r;
  reg        rvalid_r;
  reg        bvalid_r;
  reg [31:0] awaddr_r;
  reg [31:0] wdata_r;
  reg [3:0]  wstrb_r;
  reg        aw_pending;
  reg        w_pending;

  assign o_arready = !rvalid_r;
  assign o_rvalid  = rvalid_r;
  assign o_rdata   = rdata_r;
  assign o_rresp   = 2'b0;
  assign o_awready = !aw_pending & !bvalid_r;
  assign o_wready  = !w_pending & !bvalid_r;
  assign o_bvalid  = bvalid_r;
  assign o_bresp   = 2'b0;

  wire aw_fire = i_awvalid & o_awready;
  wire w_fire  = i_wvalid  & o_wready;
  wire write_ready = (aw_pending | aw_fire) & (w_pending | w_fire) & !bvalid_r;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      rvalid_r <= 1'b0; 
      rdata_r <= 32'b0; 
      bvalid_r <= 1'b0;
      awaddr_r <= 32'b0;
      wdata_r <= 32'b0;
      wstrb_r <= 4'b0;
      aw_pending <= 1'b0;
      w_pending <= 1'b0;
    end else begin
      if (i_arvalid & o_arready) begin
        rdata_r  <= pmem_read_dpi(i_araddr);
        rvalid_r <= 1'b1;
      end else if (rvalid_r & i_rready) begin
        rvalid_r <= 1'b0;
      end

      if (aw_fire) begin
        awaddr_r <= i_awaddr;
        aw_pending <= 1'b1;
      end
      if (w_fire) begin
        wdata_r <= i_wdata;
        wstrb_r <= i_wstrb;
        w_pending <= 1'b1;
      end
      if (write_ready) begin
        pmem_write_dpi(aw_fire ? i_awaddr : awaddr_r,
                       w_fire ? i_wdata : wdata_r,
                       {4'b0, w_fire ? i_wstrb : wstrb_r});
        bvalid_r <= 1'b1;
        aw_pending <= 1'b0;
        w_pending <= 1'b0;
      end else if (bvalid_r & i_bready) begin
        bvalid_r <= 1'b0;
      end
    end
  end

endmodule
