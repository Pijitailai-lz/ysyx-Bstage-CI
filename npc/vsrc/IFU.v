`include "NPC_defines.v"

module IFU (
  input        clk,
  input        rst,
  input  [31:0] next_pc,
  // SimpleBus
  input        lsu_stall,
  output [31:0] inst,
  output [31:0] pc,
  output       inst_valid
`ifdef YOSYS
  , input  [31:0] imem_rdata
  , output [7:0]  imem_addr
`endif
);

  // ==================== SimpleBus 协议 ====================
  localparam IFU_IDLE = 1'b0;
  localparam IFU_WAIT = 1'b1;

  reg        ifu_state;
  reg [31:0] ifu_raddr;

  assign pc = ifu_raddr;

`ifndef YOSYS
  import "DPI-C" function int pmem_read_dpi(input int raddr);
  reg [31:0] ifu_rdata;
  reg        ifu_reqValid, ifu_respValid;
  reg        ifu_reqValid_reg;
  reg [2:0]  ifu_delay_cnt;

  //完整握手: DPI-C模式下存储器永远 ready
  wire ifu_reqReady  = 1'b1;   // 存储器能接收请求
  wire ifu_respReady = 1'b1;   // CPU 能接收回复

  assign inst       = ifu_rdata;
  assign inst_valid = ifu_state & ifu_respValid;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ifu_raddr         <= 32'h80000000;
      ifu_state         <= IFU_IDLE;
      ifu_reqValid      <= 1'b1;
      ifu_respValid     <= 1'b0;
      ifu_reqValid_reg  <= 1'b0;
      ifu_delay_cnt     <= 3'd0;
    end else begin

      if (ifu_state == IFU_IDLE) begin
        if (ifu_reqReady) begin                              // 等存储器 ready
          ifu_rdata         <= ifu_reqValid ? pmem_read_dpi(ifu_raddr) : 32'b0;
          ifu_reqValid      <= 1'b0;
          ifu_reqValid_reg  <= ifu_reqValid;
          ifu_delay_cnt     <= `NPC_MEM_DELAY;
          if (`NPC_MEM_DELAY == 3'd0)
            ifu_respValid   <= ifu_reqValid;
          ifu_state         <= IFU_WAIT;
        end else begin
          ifu_state         <= ifu_state;                     // reqReady 无效，等
        end
      end

      else if(ifu_state == IFU_WAIT) begin
        if (ifu_delay_cnt > 0) ifu_delay_cnt <= ifu_delay_cnt - 1;
        if (ifu_delay_cnt == 3'd0)
          ifu_respValid   <= ifu_reqValid_reg;
        if (ifu_respValid && ifu_respReady && !lsu_stall) begin  // 数据有效 & CPU ready
          ifu_raddr       <= next_pc;
          ifu_reqValid    <= 1'b1;
          ifu_respValid   <= 1'b0;
          ifu_state       <= IFU_IDLE;
        end else begin
          ifu_state       <= ifu_state;
        end
      end
      else begin
        ifu_state <= ifu_state;
      end
    end
  end

`else
  assign imem_addr  = ifu_raddr[9:2];
  assign inst       = imem_rdata;
  assign inst_valid = 1'b1;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ifu_raddr <= 32'h80000000;
    end else begin
      ifu_raddr <= next_pc;
    end
  end
`endif

endmodule
