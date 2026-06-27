// AXI4-Lite 片上存储器 (256x32b)
module OnChipMem #(parameter ADDR_WIDTH = 8, DATA_WIDTH = 32)(
  input clk, input rst,
  input i_arvalid, output o_arready, input [31:0] i_araddr,
  output o_rvalid, input i_rready, output [DATA_WIDTH-1:0] o_rdata, output [1:0] o_rresp,
  input i_awvalid, output o_awready, input [31:0] i_awaddr,
  input i_wvalid, output o_wready, input [DATA_WIDTH-1:0] i_wdata, input [DATA_WIDTH/8-1:0] i_wstrb,
  output o_bvalid, input i_bready, output [1:0] o_bresp
);
  reg [DATA_WIDTH-1:0] mem [0:(1<<ADDR_WIDTH)-1];
  reg [DATA_WIDTH-1:0] rdata_r;
  reg rvalid_r, bvalid_r;
  reg [31:0] awaddr_r;
  reg [DATA_WIDTH-1:0] wdata_r;
  reg [DATA_WIDTH/8-1:0] wstrb_r;
  reg aw_pending, w_pending;
  integer i;

  wire aw_fire = i_awvalid & o_awready;
  wire w_fire  = i_wvalid  & o_wready;
  wire write_ready = (aw_pending | aw_fire) & (w_pending | w_fire) & !bvalid_r;
  wire [ADDR_WIDTH-1:0] raddr = i_araddr[ADDR_WIDTH+1:2];
  wire [31:0] write_addr = aw_fire ? i_awaddr : awaddr_r;
  wire [DATA_WIDTH-1:0] write_data = w_fire ? i_wdata : wdata_r;
  wire [DATA_WIDTH/8-1:0] write_strb = w_fire ? i_wstrb : wstrb_r;
  wire [ADDR_WIDTH-1:0] waddr = write_addr[ADDR_WIDTH+1:2];

  assign o_arready = !rvalid_r;
  assign o_rvalid = rvalid_r; assign o_rdata = rdata_r; assign o_rresp = 2'b0;
  assign o_awready = !aw_pending & !bvalid_r; assign o_wready = !w_pending & !bvalid_r;
  assign o_bvalid = bvalid_r; assign o_bresp = 2'b0;

  always @(posedge clk) begin
    if (rst) begin
      rvalid_r<=0; rdata_r<=0; bvalid_r<=0;
      awaddr_r<=0; wdata_r<=0; wstrb_r<=0; aw_pending<=0; w_pending<=0;
    end
    else begin
      if (i_arvalid & o_arready) begin rdata_r <= mem[raddr]; rvalid_r <= 1; end
      else if (rvalid_r & i_rready) rvalid_r <= 0;
      if (aw_fire) begin awaddr_r <= i_awaddr; aw_pending <= 1; end
      if (w_fire) begin wdata_r <= i_wdata; wstrb_r <= i_wstrb; w_pending <= 1; end
      if (write_ready) begin
        for (i=0; i<DATA_WIDTH/8; i=i+1) if (write_strb[i]) mem[waddr][i*8+:8] <= write_data[i*8+:8];
        bvalid_r <= 1;
        aw_pending <= 0;
        w_pending <= 0;
      end else if (bvalid_r & i_bready) bvalid_r <= 0;
    end
  end
endmodule
