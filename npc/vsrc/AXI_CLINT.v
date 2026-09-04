// AXI4-Lite CLINT timer. Only mtime is implemented for now.
module AXI_CLINT (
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

  localparam RESP_OKAY       = 2'b00;
  localparam RESP_SLVERR     = 2'b10;
  localparam UPTIME_LO_ADDR  = 32'h1000_0018;
  localparam UPTIME_HI_ADDR  = 32'h1000_001c;

  reg        rvalid_r;
  reg [31:0] rdata_r;
  reg [1:0]  rresp_r;

  reg        bvalid_r;
  reg [1:0]  bresp_r;

  reg        aw_done;
  reg        w_done;

  wire aw_fire = i_awvalid & o_awready;
  wire w_fire  = i_wvalid  & o_wready;
  wire write_ready = (aw_done | aw_fire) & (w_done | w_fire) & !bvalid_r;

  assign o_arready = !rvalid_r;

  assign o_rvalid  = rvalid_r;
  assign o_rdata   = rdata_r;
  assign o_rresp   = rresp_r;

  assign o_awready = !aw_done & !bvalid_r;
  assign o_wready  = !w_done & !bvalid_r;

  assign o_bvalid  = bvalid_r;
  assign o_bresp   = bresp_r;

  reg [63:0] mtime;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      mtime <= 64'b0;
      rvalid_r <= 1'b0;
      rdata_r <= 32'b0;
      rresp_r <= RESP_OKAY;
      bvalid_r <= 1'b0;
      bresp_r <= RESP_OKAY;
      aw_done <= 1'b0;
      w_done <= 1'b0;
    end else begin
      mtime <= mtime + 64'd1;

      if (i_arvalid & o_arready) begin
        case (i_araddr)
          UPTIME_LO_ADDR: begin
            rdata_r <= mtime[31:0];
            rresp_r <= RESP_OKAY;
          end
          UPTIME_HI_ADDR: begin
            rdata_r <= mtime[63:32];
            rresp_r <= RESP_OKAY;
          end
          default: begin
            rdata_r <= 32'b0;
            rresp_r <= RESP_SLVERR;
          end
        endcase
        rvalid_r <= 1'b1;
      end else if (rvalid_r & i_rready) begin
        rvalid_r <= 1'b0;
      end

      if (aw_fire) begin
        aw_done <= 1'b1;
      end
      if (w_fire) begin
        w_done <= 1'b1;
      end
      if (write_ready) begin
        bresp_r <= RESP_SLVERR;
        bvalid_r <= 1'b1;
        aw_done <= 1'b0;
        w_done <= 1'b0;
      end else if (bvalid_r & i_bready) begin
        bvalid_r <= 1'b0;
      end
    end
  end

endmodule
