// AXI4-Lite 仲裁器: 严格两拍事务, 无竞争
module Arbiter (
  input  clk, input  rst,
  // IFU
  input  i_ifu_arvalid, output o_ifu_arready, input  [31:0] i_ifu_araddr,
  output o_ifu_rvalid,  input  i_ifu_rready,  output [31:0] o_ifu_rdata, output [1:0] o_ifu_rresp,
  // LSU
  input  i_lsu_arvalid, output o_lsu_arready, input  [31:0] i_lsu_araddr,
  output o_lsu_rvalid,  input  i_lsu_rready,  output [31:0] o_lsu_rdata, output [1:0] o_lsu_rresp,
  input  i_lsu_awvalid, output o_lsu_awready, input  [31:0] i_lsu_awaddr,
  input  i_lsu_wvalid,  output o_lsu_wready,  input  [31:0] i_lsu_wdata, input [3:0] i_lsu_wstrb,
  output o_lsu_bvalid,  input  i_lsu_bready,  output [1:0] o_lsu_bresp
);

  localparam S_IDLE = 2'd0, S_R = 2'd1, S_W = 2'd2;
  reg [1:0] state;
  reg        is_ifu_read;

  always @(posedge clk or posedge rst)
    if (rst) state <= S_IDLE;
    else case (state)
      S_IDLE:
        if (i_ifu_arvalid & o_arready) begin                     // IFU 优先
          is_ifu_read <= 1'b1; state <= S_R;
        end else if (i_lsu_arvalid & o_arready) begin
          is_ifu_read <= 1'b0; state <= S_R;
        end else if (i_lsu_awvalid & i_lsu_wvalid & o_awready) begin
          state <= S_W;
        end
      S_R:  if (o_rvalid & (is_ifu_read ? i_ifu_rready : i_lsu_rready)) state <= S_IDLE;
      S_W:  if (o_bvalid & i_lsu_bready)                         state <= S_IDLE;
      default: state <= S_IDLE;
    endcase

  // ========== AR ==========
  assign o_ifu_arready = (state == S_IDLE) & o_arready;
  assign o_lsu_arready = (state == S_IDLE) & o_arready & ~i_ifu_arvalid;  // IFU 优先
  wire m_arvalid = (state == S_IDLE) & (i_ifu_arvalid | i_lsu_arvalid) & o_arready;
  wire [31:0] m_araddr = i_ifu_arvalid ? i_ifu_araddr : i_lsu_araddr;

  // ========== R ==========
  assign o_ifu_rvalid = o_rvalid & (state == S_R) &  is_ifu_read;
  assign o_lsu_rvalid = o_rvalid & (state == S_R) & ~is_ifu_read;
  assign o_ifu_rdata  = o_rdata;  assign o_lsu_rdata = o_rdata;
  assign o_ifu_rresp  = o_rresp;  assign o_lsu_rresp = o_rresp;
  wire m_rready = is_ifu_read ? i_ifu_rready : i_lsu_rready;

  // ========== AW/W ==========
  assign o_lsu_awready = (state == S_IDLE) & o_awready;
  assign o_lsu_wready  = (state == S_IDLE) & o_wready;
  wire m_awvalid = (state == S_IDLE) & i_lsu_awvalid & o_awready;
  wire m_wvalid  = (state == S_IDLE) & i_lsu_wvalid & o_wready;

  // ========== B ==========
  assign o_lsu_bvalid = o_bvalid & (state == S_W);
  assign o_lsu_bresp  = o_bresp;
  wire m_bready = i_lsu_bready;

  // ========== Memory ==========
  wire o_arready, o_rvalid, o_awready, o_wready, o_bvalid;
  wire [31:0] o_rdata;
  wire [1:0] o_rresp, o_bresp;

`ifdef YOSYS
  OnChipMem #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) mem(.clk,.rst,
    .i_arvalid(m_arvalid),.o_arready,.i_araddr(m_araddr),
    .o_rvalid,.i_rready(m_rready),.o_rdata,.o_rresp,
    .i_awvalid(m_awvalid),.o_awready,.i_awaddr(i_lsu_awaddr),
    .i_wvalid(m_wvalid),.o_wready,.i_wdata(i_lsu_wdata),.i_wstrb(i_lsu_wstrb),
    .o_bvalid,.i_bready(m_bready),.o_bresp);
`else
  Memory mem(.clk,.rst,
    .i_arvalid(m_arvalid),.o_arready,.i_araddr(m_araddr),
    .o_rvalid,.i_rready(m_rready),.o_rdata,.o_rresp,
    .i_awvalid(m_awvalid),.o_awready,.i_awaddr(i_lsu_awaddr),
    .i_wvalid(m_wvalid),.o_wready,.i_wdata(i_lsu_wdata),.i_wstrb(i_lsu_wstrb),
    .o_bvalid,.i_bready(m_bready),.o_bresp);
`endif

endmodule
