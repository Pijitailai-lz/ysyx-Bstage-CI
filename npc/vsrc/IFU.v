`include "NPC_defines.v"

module IFU (
  input        clk,
  input        rst,
  input  [31:0] next_pc,
  input        lsu_stall,
  output [31:0] inst,
  output [31:0] pc,
  output       inst_valid
`ifdef YOSYS
  , input  [31:0] imem_rdata
  , output [7:0]  imem_addr
`endif
);
  localparam IFU_IDLE = 1'b0;
  localparam IFU_WAIT = 1'b1;

  reg        ifu_state;
  reg [31:0] ifu_pc;

  assign pc = ifu_pc;

`ifndef YOSYS
  import "DPI-C" function int pmem_read_dpi(input int raddr);

  // AXI4-Lite: 读地址通道 (AR) — CPU → 存储器
  //   握手规则: arvalid & arready 同时为 1 → 地址传输成功
  reg        ifu_arvalid;             // CPU 拉高: "我有读请求"  (IDLE→WAIT 时清 0)
  wire       ifu_arready = 1'b1;      // 存储器拉高: "我能接收" (DPI-C 恒为 1)
  wire [31:0] ifu_araddr  = ifu_pc;   // 读地址

  // AXI4-Lite: 读数据通道 (R) — 存储器 → CPU
  //   握手规则: rvalid & rready 同时为 1 → 数据传输成功
  reg        ifu_rvalid;              // 存储器拉高: "数据就绪"  (arvalid 延迟 1 拍生成)
  wire       ifu_rready = 1'b1;       // CPU 拉高: "我能接收"  (恒为 1)
  reg [31:0] ifu_rdata;               // 读出的指令 (pmem_read_dpi 的结果)
  wire [1:0] ifu_rresp = 2'b0;        // 读响应: 00=OKAY, 10=SLVERR (DPI-C 恒为 OKAY)

  // AXI4-Lite 写通道 (AW/W/B): IFU 只读, 全部接地
  wire ifu_awvalid = 1'b0;            // 写地址有效 — IFU 永不写
  wire ifu_wvalid  = 1'b0;            // 写数据有效 — IFU 永不写
  wire ifu_bready  = 1'b0;            // 接收写响应 — IFU 永不写

  assign inst       = ifu_rdata;
  assign inst_valid = ifu_state & ifu_rvalid;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ifu_pc       <= 32'h80000000;
      ifu_state    <= IFU_IDLE;
      ifu_arvalid  <= 1'b1;
      ifu_rvalid   <= 1'b0;
    end else begin
      
      // === IDLE → WAIT: 发取指请求 ===
      if (ifu_state == IFU_IDLE) begin
        // arvalid & arready 握手成功 → 请求被存储器接收
        if (ifu_arvalid && ifu_arready) begin
          // DPI-C 读取 PC 处指令
          ifu_rdata    <= pmem_read_dpi(ifu_pc);
          ifu_arvalid  <= 1'b0;                                 // 请求已发出, 清 arvalid
          ifu_rvalid   <= ifu_arvalid;                          // 1 拍后 rvalid 拉高 (= 数据到)
          ifu_state    <= IFU_WAIT;                             // → 等数据返回
        end
        else begin
          ifu_state <= ifu_state;
        end
      end

      // === WAIT → IDLE: 数据返回, 执行指令 ===
      else if (ifu_state == IFU_WAIT) begin
        // rvalid & rready → 握手成功, 数据已到
        // !lsu_stall → LSU 没在忙 (load 指令让 IFU 多等一拍)
        if (ifu_rvalid && ifu_rready && !lsu_stall) begin
          ifu_pc       <= next_pc;                              // PC 更新
          ifu_arvalid  <= 1'b1;                                 // 发起新的读请求
          ifu_rvalid   <= ifu_arvalid;                          // 下条指令的rvalid
          ifu_state    <= IFU_IDLE;                             // → 回去取指
        end else begin
          ifu_state <= ifu_state;
        end
      end
      else begin
        ifu_state <= ifu_state;
      end
    end
  end

`else
  assign imem_addr  = ifu_pc[9:2];
  assign inst       = imem_rdata;
  assign inst_valid = 1'b1;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ifu_pc <= 32'h80000000;
    end else begin
      ifu_pc <= next_pc;
    end
  end
`endif

endmodule
