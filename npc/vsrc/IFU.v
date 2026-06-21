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

  // ==================== 地址 / 状态 ====================
  reg        ifu_state;
  reg [31:0] ifu_raddr;

  assign pc = ifu_raddr;

`ifndef YOSYS
  // ==================== SimpleBus 读 ====================
  import "DPI-C" function int pmem_read_dpi(input int raddr);
  reg [31:0] ifu_rdata;

  assign inst       = ifu_rdata;
  assign inst_valid = ifu_state;

  always @(posedge clk) begin
    ifu_rdata <= pmem_read_dpi(ifu_raddr);
  end

  // 状态机: IDLE(0) → WAIT(1) → IDLE(0)
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ifu_raddr <= 32'h80000000;
      ifu_state <= 1'b0;
    end else begin
      if (ifu_state == 1'b0) begin                         // IDLE → WAIT
        ifu_state <= 1'b1;
      end else if (!lsu_stall) begin                        // WAIT → IDLE
        ifu_raddr <= next_pc;
        ifu_state <= 1'b0;
      end
    end
  end

`else
  // ==================== YOSYS 综合模式 ====================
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
