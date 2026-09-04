// AXI4-Lite UART transmit register.
// A write to 0x1000_0000 prints the low byte in simulation.
module AXI_UART (
  input  clk,
  input  rst,

  input         i_arvalid,
  output        o_arready,
  input  [31:0] i_araddr,
  output        o_rvalid,
  input         i_rready,
  output [31:0] o_rdata,
  output [1:0]  o_rresp,

  input         i_awvalid,
  output        o_awready,
  input  [31:0] i_awaddr,
  input         i_wvalid,
  output        o_wready,
  input  [31:0] i_wdata,
  input  [3:0]  i_wstrb,
  output        o_bvalid,
  input         i_bready,
  output [1:0]  o_bresp
);

  localparam RESP_OKAY   = 2'b00;
  localparam RESP_SLVERR = 2'b10;
  localparam UART_ADDR   = 32'h1000_0000;

  reg        rvalid_r;
  reg [31:0] rdata_r;
  reg [1:0]  rresp_r;
  reg        bvalid_r;
  reg [1:0]  bresp_r;
  reg [31:0] awaddr_r;
  reg [31:0] wdata_r;
  reg [3:0]  wstrb_r;
  reg        aw_done;
  reg        w_done;

  wire aw_fire = i_awvalid & o_awready;
  wire w_fire  = i_wvalid  & o_wready;

  wire write_ready = (aw_done | aw_fire) & (w_done | w_fire) & !bvalid_r;

  wire [31:0] write_addr = aw_fire ? i_awaddr : awaddr_r;
  wire [31:0] write_data = w_fire ? i_wdata : wdata_r;
  wire [3:0]  write_strb = w_fire ? i_wstrb : wstrb_r;
  
  wire uart_write = (write_addr == UART_ADDR) & |write_strb;

  assign o_arready = !rvalid_r;
  assign o_rvalid  = rvalid_r;
  assign o_rdata   = rdata_r;
  assign o_rresp   = rresp_r;
  assign o_awready = !aw_done & !bvalid_r;
  assign o_wready  = !w_done & !bvalid_r;
  assign o_bvalid  = bvalid_r;
  assign o_bresp   = bresp_r;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      rvalid_r <= 1'b0;
      rdata_r <= 32'b0;
      rresp_r <= RESP_OKAY;
      bvalid_r <= 1'b0;
      bresp_r <= RESP_OKAY;
      awaddr_r <= 32'b0;
      wdata_r <= 32'b0;
      wstrb_r <= 4'b0;
      aw_done <= 1'b0;
      w_done <= 1'b0;
    end else begin
      if (i_arvalid & o_arready) begin
        rdata_r <= 32'b0;
        rresp_r <= (i_araddr == UART_ADDR) ? RESP_OKAY : RESP_SLVERR;
        rvalid_r <= 1'b1;
      end else if (rvalid_r & i_rready) begin
        rvalid_r <= 1'b0;
      end

      if (aw_fire) begin
        awaddr_r <= i_awaddr;
        aw_done <= 1'b1;
      end
      if (w_fire) begin
        wdata_r <= i_wdata;
        wstrb_r <= i_wstrb;
        w_done <= 1'b1;
      end
      if (write_ready) begin
`ifndef YOSYS
        if (uart_write) begin
          if (write_strb[0]) $write("%c", write_data[7:0]);
          if (write_strb[1]) $write("%c", write_data[15:8]);
          if (write_strb[2]) $write("%c", write_data[23:16]);
          if (write_strb[3]) $write("%c", write_data[31:24]);
        end
`endif
        bresp_r <= uart_write ? RESP_OKAY : RESP_SLVERR;
        bvalid_r <= 1'b1;
        aw_done <= 1'b0;
        w_done <= 1'b0;
      end else if (bvalid_r & i_bready) begin
        bvalid_r <= 1'b0;
      end
    end
  end

endmodule
