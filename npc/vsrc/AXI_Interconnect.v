// AXI4-Lite interconnect: two masters (IFU/LSU), three slaves (UART/CLINT/MEM).
// It arbitrates the master and decodes the target slave in one FSM.
module AXI_Interconnect (
  input  clk,
  input  rst,

  input         i_ifu_arvalid,
  output reg    o_ifu_arready,
  input  [31:0] i_ifu_araddr,
  output reg    o_ifu_rvalid,
  input         i_ifu_rready,
  output reg [31:0] o_ifu_rdata,
  output reg [1:0]  o_ifu_rresp,

  input         i_lsu_arvalid,
  output reg    o_lsu_arready,
  input  [31:0] i_lsu_araddr,
  output reg    o_lsu_rvalid,
  input         i_lsu_rready,
  output reg [31:0] o_lsu_rdata,
  output reg [1:0]  o_lsu_rresp,
  input         i_lsu_awvalid,
  output reg    o_lsu_awready,
  input  [31:0] i_lsu_awaddr,
  input         i_lsu_wvalid,
  output reg    o_lsu_wready,
  input  [31:0] i_lsu_wdata,
  input  [3:0]  i_lsu_wstrb,
  output reg    o_lsu_bvalid,
  input         i_lsu_bready,
  output reg [1:0]  o_lsu_bresp,

  output reg    o_uart_arvalid,
  input         i_uart_arready,
  output reg [31:0] o_uart_araddr,
  input         i_uart_rvalid,
  output reg    o_uart_rready,
  input  [31:0] i_uart_rdata,
  input  [1:0]  i_uart_rresp,
  output reg    o_uart_awvalid,
  input         i_uart_awready,
  output reg [31:0] o_uart_awaddr,
  output reg    o_uart_wvalid,
  input         i_uart_wready,
  output reg [31:0] o_uart_wdata,
  output reg [3:0]  o_uart_wstrb,
  input         i_uart_bvalid,
  output reg    o_uart_bready,
  input  [1:0]  i_uart_bresp,

  output reg    o_clint_arvalid,
  input         i_clint_arready,
  output reg [31:0] o_clint_araddr,
  input         i_clint_rvalid,
  output reg    o_clint_rready,
  input  [31:0] i_clint_rdata,
  input  [1:0]  i_clint_rresp,
  output reg    o_clint_awvalid,
  input         i_clint_awready,
  output reg [31:0] o_clint_awaddr,
  output reg    o_clint_wvalid,
  input         i_clint_wready,
  output reg [31:0] o_clint_wdata,
  output reg [3:0]  o_clint_wstrb,
  input         i_clint_bvalid,
  output reg    o_clint_bready,
  input  [1:0]  i_clint_bresp,

  output reg    o_mem_arvalid,
  input         i_mem_arready,
  output reg [31:0] o_mem_araddr,
  input         i_mem_rvalid,
  output reg    o_mem_rready,
  input  [31:0] i_mem_rdata,
  input  [1:0]  i_mem_rresp,
  output reg    o_mem_awvalid,
  input         i_mem_awready,
  output reg [31:0] o_mem_awaddr,
  output reg    o_mem_wvalid,
  input         i_mem_wready,
  output reg [31:0] o_mem_wdata,
  output reg [3:0]  o_mem_wstrb,
  input         i_mem_bvalid,
  output reg    o_mem_bready,
  input  [1:0]  i_mem_bresp
);

  localparam S_IDLE       = 3'd0;
  localparam S_READ_ADDR  = 3'd1;
  localparam S_READ_RESP  = 3'd2;
  localparam S_WRITE_REQ  = 3'd3;
  localparam S_WRITE_RESP = 3'd4;

  localparam OWNER_IFU   = 1'b0;
  localparam OWNER_LSU   = 1'b1;
  localparam TARGET_UART = 2'd0;
  localparam TARGET_MEM  = 2'd1;
  localparam TARGET_CLINT = 2'd2;
  localparam TARGET_ERR  = 2'd3;
  localparam RESP_DECERR = 2'b11;

  reg [2:0] state;
  reg       owner;
  reg       last_grant;
  reg [1:0] target;
  reg       aw_done;
  reg       w_done;

  function is_uart_addr;
    input [31:0] addr;
    begin
      is_uart_addr = (addr == 32'h1000_0000);
    end
  endfunction

  function is_mem_addr;
    input [31:0] addr;
    begin
      is_mem_addr =
          (addr >= 32'h8000_0000) |
          (addr == 32'h1000_0100) |
          (addr == 32'h1000_0104);
    end
  endfunction

  function is_clint_addr;
    input [31:0] addr;
    begin
      is_clint_addr = (addr == 32'h1000_0018) | (addr == 32'h1000_001c);
    end
  endfunction

  function [1:0] decode_target;
    input [31:0] addr;
    begin
      if (is_uart_addr(addr)) decode_target = TARGET_UART;
      else if (is_clint_addr(addr)) decode_target = TARGET_CLINT;
      else if (is_mem_addr(addr)) decode_target = TARGET_MEM;
      else decode_target = TARGET_ERR;
    end
  endfunction

  wire lsu_req = i_lsu_arvalid | (i_lsu_awvalid & i_lsu_wvalid);
  wire grant_lsu = lsu_req & (!i_ifu_arvalid | (last_grant == OWNER_IFU));

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= S_IDLE;
      owner <= OWNER_IFU;
      last_grant <= OWNER_LSU;
      target <= TARGET_ERR;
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
              if (i_lsu_arvalid) begin
                target <= decode_target(i_lsu_araddr);
                state <= S_READ_ADDR;
              end else begin
                target <= decode_target(i_lsu_awaddr);
                state <= S_WRITE_REQ;
              end
            end else begin
              target <= decode_target(i_ifu_araddr);
              state <= S_READ_ADDR;
            end
          end
        end
        S_READ_ADDR: begin
          if (((owner == OWNER_IFU) ? i_ifu_arvalid : i_lsu_arvalid) &
              ((owner == OWNER_IFU) ? o_ifu_arready : o_lsu_arready)) begin
            state <= S_READ_RESP;
          end
        end
        S_READ_RESP: begin
          if (((owner == OWNER_IFU) ? o_ifu_rvalid : o_lsu_rvalid) &
              ((owner == OWNER_IFU) ? i_ifu_rready : i_lsu_rready)) begin
            last_grant <= owner;
            state <= S_IDLE;
          end
        end
        S_WRITE_REQ: begin
          aw_done <= aw_done | (o_lsu_awready & i_lsu_awvalid);
          w_done <= w_done | (o_lsu_wready & i_lsu_wvalid);
          if ((aw_done | (o_lsu_awready & i_lsu_awvalid)) &
              (w_done | (o_lsu_wready & i_lsu_wvalid))) begin
            state <= S_WRITE_RESP;
          end
        end
        S_WRITE_RESP: begin
          if (o_lsu_bvalid & i_lsu_bready) begin
            last_grant <= OWNER_LSU;
            state <= S_IDLE;
          end
        end
        default: begin
          state <= S_IDLE;
          owner <= OWNER_IFU;
          target <= TARGET_ERR;
          aw_done <= 1'b0;
          w_done <= 1'b0;
        end
      endcase
    end
  end

  always @(*) begin
    o_ifu_arready = 1'b0;
    o_ifu_rvalid  = 1'b0;
    o_ifu_rdata   = (target == TARGET_UART) ? i_uart_rdata :
                    (target == TARGET_CLINT) ? i_clint_rdata :
                    (target == TARGET_MEM)  ? i_mem_rdata : 32'b0;
    o_ifu_rresp   = (target == TARGET_UART) ? i_uart_rresp :
                    (target == TARGET_CLINT) ? i_clint_rresp :
                    (target == TARGET_MEM)  ? i_mem_rresp : RESP_DECERR;

    o_lsu_arready = 1'b0;
    o_lsu_rvalid  = 1'b0;
    o_lsu_rdata   = o_ifu_rdata;
    o_lsu_rresp   = o_ifu_rresp;
    o_lsu_awready = 1'b0;
    o_lsu_wready  = 1'b0;
    o_lsu_bvalid  = 1'b0;
    o_lsu_bresp   = (target == TARGET_UART) ? i_uart_bresp :
                    (target == TARGET_CLINT) ? i_clint_bresp :
                    (target == TARGET_MEM)  ? i_mem_bresp : RESP_DECERR;

    o_uart_arvalid = 1'b0;
    o_uart_araddr  = 32'b0;
    o_uart_rready  = 1'b0;
    o_uart_awvalid = 1'b0;
    o_uart_awaddr  = i_lsu_awaddr;
    o_uart_wvalid  = 1'b0;
    o_uart_wdata   = i_lsu_wdata;
    o_uart_wstrb   = i_lsu_wstrb;
    o_uart_bready  = 1'b0;

    o_clint_arvalid = 1'b0;
    o_clint_araddr  = 32'b0;
    o_clint_rready  = 1'b0;
    o_clint_awvalid = 1'b0;
    o_clint_awaddr  = i_lsu_awaddr;
    o_clint_wvalid  = 1'b0;
    o_clint_wdata   = i_lsu_wdata;
    o_clint_wstrb   = i_lsu_wstrb;
    o_clint_bready  = 1'b0;

    o_mem_arvalid = 1'b0;
    o_mem_araddr  = 32'b0;
    o_mem_rready  = 1'b0;
    o_mem_awvalid = 1'b0;
    o_mem_awaddr  = i_lsu_awaddr;
    o_mem_wvalid  = 1'b0;
    o_mem_wdata   = i_lsu_wdata;
    o_mem_wstrb   = i_lsu_wstrb;
    o_mem_bready  = 1'b0;

    case (state)
      S_READ_ADDR: begin
        case (target)
          TARGET_UART: begin
            if (owner == OWNER_IFU) begin
              o_uart_araddr  = i_ifu_araddr;
              o_ifu_arready  = i_uart_arready;
              o_uart_arvalid = i_ifu_arvalid;
            end else begin
              o_uart_araddr  = i_lsu_araddr;
              o_lsu_arready  = i_uart_arready;
              o_uart_arvalid = i_lsu_arvalid;
            end
          end
          TARGET_CLINT: begin
            if (owner == OWNER_IFU) begin
              o_clint_araddr  = i_ifu_araddr;
              o_ifu_arready   = i_clint_arready;
              o_clint_arvalid = i_ifu_arvalid;
            end else begin
              o_clint_araddr  = i_lsu_araddr;
              o_lsu_arready   = i_clint_arready;
              o_clint_arvalid = i_lsu_arvalid;
            end
          end
          TARGET_MEM: begin
            if (owner == OWNER_IFU) begin
              o_mem_araddr  = i_ifu_araddr;
              o_ifu_arready = i_mem_arready;
              o_mem_arvalid = i_ifu_arvalid;
            end else begin
              o_mem_araddr  = i_lsu_araddr;
              o_lsu_arready = i_mem_arready;
              o_mem_arvalid = i_lsu_arvalid;
            end
          end
          default: begin
            if (owner == OWNER_IFU) o_ifu_arready = 1'b1;
            else o_lsu_arready = 1'b1;
          end
        endcase
      end

      S_READ_RESP: begin
        case (target)
          TARGET_UART: begin
            o_ifu_rdata  = i_uart_rdata;
            o_lsu_rdata  = i_uart_rdata;
            o_ifu_rresp  = i_uart_rresp;
            o_lsu_rresp  = i_uart_rresp;
            if (owner == OWNER_IFU) begin
              o_ifu_rvalid  = i_uart_rvalid;
              o_uart_rready = i_ifu_rready;
            end else begin
              o_lsu_rvalid  = i_uart_rvalid;
              o_uart_rready = i_lsu_rready;
            end
          end
          TARGET_CLINT: begin
            o_ifu_rdata = i_clint_rdata;
            o_lsu_rdata = i_clint_rdata;
            o_ifu_rresp = i_clint_rresp;
            o_lsu_rresp = i_clint_rresp;
            if (owner == OWNER_IFU) begin
              o_ifu_rvalid  = i_clint_rvalid;
              o_clint_rready = i_ifu_rready;
            end else begin
              o_lsu_rvalid  = i_clint_rvalid;
              o_clint_rready = i_lsu_rready;
            end
          end
          TARGET_MEM: begin
            o_ifu_rdata = i_mem_rdata;
            o_lsu_rdata = i_mem_rdata;
            o_ifu_rresp = i_mem_rresp;
            o_lsu_rresp = i_mem_rresp;
            if (owner == OWNER_IFU) begin
              o_ifu_rvalid = i_mem_rvalid;
              o_mem_rready = i_ifu_rready;
            end else begin
              o_lsu_rvalid = i_mem_rvalid;
              o_mem_rready = i_lsu_rready;
            end
          end
          default: begin
            if (owner == OWNER_IFU) o_ifu_rvalid = 1'b1;
            else o_lsu_rvalid = 1'b1;
          end
        endcase
      end

      S_WRITE_REQ: begin
        case (target)
          TARGET_UART: begin
            o_lsu_awready = !aw_done & i_uart_awready;
            o_lsu_wready  = !w_done & i_uart_wready;
            o_uart_awvalid = !aw_done & i_lsu_awvalid;
            o_uart_wvalid  = !w_done & i_lsu_wvalid;
          end
          TARGET_CLINT: begin
            o_lsu_awready  = !aw_done & i_clint_awready;
            o_lsu_wready   = !w_done & i_clint_wready;
            o_clint_awvalid = !aw_done & i_lsu_awvalid;
            o_clint_wvalid  = !w_done & i_lsu_wvalid;
          end
          TARGET_MEM: begin
            o_lsu_awready = !aw_done & i_mem_awready;
            o_lsu_wready  = !w_done & i_mem_wready;
            o_mem_awvalid = !aw_done & i_lsu_awvalid;
            o_mem_wvalid  = !w_done & i_lsu_wvalid;
          end
          default: begin
            o_lsu_awready = !aw_done;
            o_lsu_wready  = !w_done;
          end
        endcase
      end

      S_WRITE_RESP: begin
        case (target)
          TARGET_UART: begin
            o_lsu_bvalid  = i_uart_bvalid;
            o_lsu_bresp   = i_uart_bresp;
            o_uart_bready = i_lsu_bready;
          end
          TARGET_CLINT: begin
            o_lsu_bvalid   = i_clint_bvalid;
            o_lsu_bresp    = i_clint_bresp;
            o_clint_bready = i_lsu_bready;
          end
          TARGET_MEM: begin
            o_lsu_bvalid = i_mem_bvalid;
            o_lsu_bresp  = i_mem_bresp;
            o_mem_bready = i_lsu_bready;
          end
          default: begin
            o_lsu_bvalid = 1'b1;
          end
        endcase
      end

      default: begin
      end
    endcase
  end

endmodule
