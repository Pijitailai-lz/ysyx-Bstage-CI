// AXI4-Lite 仲裁器: two masters, one slave, one outstanding transaction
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
  output o_lsu_bvalid,  input  i_lsu_bready,  output [1:0] o_lsu_bresp,
  // Slave side
  output o_mem_arvalid, input  i_mem_arready, output [31:0] o_mem_araddr,
  input  i_mem_rvalid,  output o_mem_rready,  input  [31:0] i_mem_rdata, input [1:0] i_mem_rresp,
  output o_mem_awvalid, input  i_mem_awready, output [31:0] o_mem_awaddr,
  output o_mem_wvalid,  input  i_mem_wready,  output [31:0] o_mem_wdata, output [3:0] o_mem_wstrb,
  input  i_mem_bvalid,  output o_mem_bready,  input  [1:0] i_mem_bresp
);

  localparam S_IDLE       = 3'd0;
  localparam S_READ_ADDR  = 3'd1;
  localparam S_READ_RESP  = 3'd2;
  localparam S_WRITE_REQ  = 3'd3;
  localparam S_WRITE_RESP = 3'd4;
  localparam OWNER_IFU    = 1'b0;
  localparam OWNER_LSU    = 1'b1;

  reg [2:0] state;
  reg       owner;
  reg       last_grant;
  reg       aw_done;
  reg       w_done;

  wire lsu_req = i_lsu_arvalid | (i_lsu_awvalid & i_lsu_wvalid);               //有 load 或 store 请求
  wire grant_lsu = lsu_req & (!i_ifu_arvalid | (last_grant == OWNER_IFU));    //这次仲裁是否选择 LSU
  wire aw_complete = aw_done | (o_mem_awvalid & i_mem_awready);
  wire w_complete  = w_done  | (o_mem_wvalid & i_mem_wready);

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= S_IDLE;
      owner <= OWNER_IFU;
      last_grant <= OWNER_LSU;
      aw_done <= 1'b0;
      w_done <= 1'b0;
    end else begin
      case (state)
        S_IDLE: begin
          aw_done <= 1'b0;
          w_done <= 1'b0;
          if (i_ifu_arvalid | lsu_req) begin
            owner <= grant_lsu ? OWNER_LSU : OWNER_IFU;
            if (grant_lsu) begin
              state <= i_lsu_arvalid ? S_READ_ADDR : S_WRITE_REQ;
            end else begin
              state <= S_READ_ADDR;
            end
          end
        end
        S_READ_ADDR: begin
          if (o_mem_arvalid & i_mem_arready) state <= S_READ_RESP;
        end
        S_READ_RESP: begin
          if (i_mem_rvalid & o_mem_rready) begin
            last_grant <= owner;
            state <= S_IDLE;
          end
        end
        S_WRITE_REQ: begin
          aw_done <= aw_complete;
          w_done <= w_complete;
          if (aw_complete & w_complete) state <= S_WRITE_RESP;
        end
        S_WRITE_RESP: begin
          if (i_mem_bvalid & o_mem_bready) begin
            last_grant <= OWNER_LSU;
            state <= S_IDLE;
          end
        end
        default: state <= S_IDLE;
      endcase
    end
  end

  // ========== AR ==========
  assign o_mem_arvalid = (state == S_READ_ADDR) & ((owner == OWNER_IFU) ? i_ifu_arvalid : i_lsu_arvalid);
  assign o_mem_araddr  = (owner == OWNER_IFU) ? i_ifu_araddr : i_lsu_araddr;
  assign o_ifu_arready = (state == S_READ_ADDR) &  (owner == OWNER_IFU) & i_mem_arready;
  assign o_lsu_arready = (state == S_READ_ADDR) & ~(owner == OWNER_IFU) & i_mem_arready;

  // ========== R ==========
  assign o_ifu_rvalid  = (state == S_READ_RESP) &  (owner == OWNER_IFU) & i_mem_rvalid;
  assign o_lsu_rvalid  = (state == S_READ_RESP) & ~(owner == OWNER_IFU) & i_mem_rvalid;
  assign o_ifu_rdata   = i_mem_rdata;
  assign o_lsu_rdata   = i_mem_rdata;
  assign o_ifu_rresp   = i_mem_rresp;
  assign o_lsu_rresp   = i_mem_rresp;
  assign o_mem_rready  = (state == S_READ_RESP) & ((owner == OWNER_IFU) ? i_ifu_rready : i_lsu_rready);

  // ========== AW/W ==========
  assign o_mem_awvalid = (state == S_WRITE_REQ) & !aw_done & i_lsu_awvalid;
  assign o_mem_awaddr  = i_lsu_awaddr;
  assign o_mem_wvalid  = (state == S_WRITE_REQ) & !w_done & i_lsu_wvalid;
  assign o_mem_wdata   = i_lsu_wdata;
  assign o_mem_wstrb   = i_lsu_wstrb;
  assign o_lsu_awready = (state == S_WRITE_REQ) & !aw_done & i_mem_awready;
  assign o_lsu_wready  = (state == S_WRITE_REQ) & !w_done  & i_mem_wready;

  // ========== B ==========
  assign o_lsu_bvalid  = (state == S_WRITE_RESP) & i_mem_bvalid;
  assign o_lsu_bresp   = i_mem_bresp;
  assign o_mem_bready  = (state == S_WRITE_RESP) & i_lsu_bready;

endmodule
