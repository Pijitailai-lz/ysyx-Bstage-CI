`include "NPC_defines.v"

module LSU (
  input         clk,
  input         rst,
  input inst_decode_bundle_t idu_bundle,
  input         inst_valid,
  input  [31:0] alu_result,
  input  [31:0] rs2_data,
  output [31:0] mem_addr,
  output [31:0] mem_wdata,
  output        mem_ren,
  output        mem_wen,
  output [3:0] mem_wmask,
  output reg [31:0] load_data,
  output        lsu_stall
`ifdef YOSYS
  , input  [31:0] dmem_rdata
  , output [7:0]  dmem_addr
  , output        dmem_wen
  , output [31:0] dmem_wdata_out
  , output [3:0]  dmem_wmask
`endif
);

`ifndef YOSYS
  import "DPI-C" function int pmem_read_dpi(input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);
`endif

  reg  [31:0] rdata;
  reg  [3:0]  wmask;
  reg  [31:0] wdata;
  wire [31:0] addr;

  assign addr      = alu_result;
  assign mem_addr  = {alu_result[31:2], 2'b0};
  assign mem_ren   = idu_bundle.is_load;
  assign mem_wen   = idu_bundle.is_store;
  assign mem_wmask = wmask;
  assign mem_wdata = wdata;

  always @(*) begin
    load_data = 32'b0;
    if (idu_bundle.is_load) begin
      if (idu_bundle.is_lbu) begin
        case (addr[1:0])
          2'b00: load_data = {24'b0, rdata[7:0]};
          2'b01: load_data = {24'b0, rdata[15:8]};
          2'b10: load_data = {24'b0, rdata[23:16]};
          2'b11: load_data = {24'b0, rdata[31:24]};
        endcase
      end else if (idu_bundle.is_lw) begin
        load_data = rdata;
      end else if (idu_bundle.is_lh) begin
        case (addr[1:0])
          2'b00: load_data = {{16{rdata[15]}}, rdata[15:0]};
          2'b10: load_data = {{16{rdata[31]}}, rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lhu) begin
        case (addr[1:0])
          2'b00: load_data = {{16{1'b0}}, rdata[15:0]};
          2'b10: load_data = {{16{1'b0}}, rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lb) begin
        case (addr[1:0])
          2'b00: load_data = {{24{rdata[7]}}, rdata[7:0]};
          2'b01: load_data = {{24{rdata[15]}}, rdata[15:8]};
          2'b10: load_data = {{24{rdata[23]}}, rdata[23:16]};
          2'b11: load_data = {{24{rdata[31]}}, rdata[31:24]};
        endcase
      end
    end
  end

  always @(*) begin
    wdata = 32'b0;
    wmask = 4'b0000;
    if (idu_bundle.is_store) begin
      if (idu_bundle.is_sb) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0001; wdata = rs2_data << 0;  end
          2'b01: begin wmask = 4'b0010; wdata = rs2_data << 8;  end
          2'b10: begin wmask = 4'b0100; wdata = rs2_data << 16; end
          2'b11: begin wmask = 4'b1000; wdata = rs2_data << 24; end
        endcase
      end else if (idu_bundle.is_sw) begin
        wmask = 4'b1111;
        wdata = rs2_data;
      end else if (idu_bundle.is_sh) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0011; wdata = rs2_data;  end
          2'b10: begin wmask = 4'b1100; wdata = rs2_data << 16; end
          default: begin wmask = 4'b0000; wdata = 32'b0;   end
        endcase
      end
    end
  end

`ifndef YOSYS
  localparam LSU_IDLE = 1'b0;
  localparam LSU_WAIT = 1'b1;

  reg lsu_state, lsu_is_load_or_store;        // 状态机 + 当前是 load(1) 还是 store(0)

  // ================================================================
  // AXI4-Lite: 读地址通道 (AR) — CPU → 存储器  [load 时有效]
  // ================================================================
  reg        lsu_arvalid;             // CPU 拉高: "load 读请求"
  wire       lsu_arready = 1'b1;      // 存储器拉高: "能接收" (DPI-C 恒 1)
  wire [31:0] lsu_araddr  = mem_addr; // 读地址

  // ================================================================
  // AXI4-Lite: 读数据通道 (R) — 存储器 → CPU  [load 时有效]
  // ================================================================
  reg        lsu_rvalid;              // 存储器拉高: "读数据就绪" (arvalid 延迟 1 拍)
  wire       lsu_rready = 1'b1;       // CPU 拉高: "能接收" (恒 1)
  wire [31:0] lsu_rdata  = rdata;     // 读出的数据
  wire [1:0]  lsu_rresp  = 2'b0;      // 读响应: 00=OKAY

  // ================================================================
  // AXI4-Lite: 写地址通道 (AW) — CPU → 存储器  [store 时有效]
  // ================================================================
  reg        lsu_awvalid;             // CPU 拉高: "store 写请求"
  wire       lsu_awready = 1'b1;      // 存储器拉高: "能接收" (DPI-C 恒 1)
  wire [31:0] lsu_awaddr  = mem_addr; // 写地址

  // ================================================================
  // AXI4-Lite: 写数据通道 (W) — CPU → 存储器  [store 时有效]
  // ================================================================
  reg        lsu_wvalid;              // CPU 拉高: "写数据就绪"
  wire       lsu_wready = 1'b1;       // 存储器拉高: "能接收" (DPI-C 恒 1)
  wire [31:0] lsu_wdata  = wdata;     // 写数据
  wire [3:0]  lsu_wstrb  = wmask;     // 字节掩码 (每位对应 1 字节)

  // ================================================================
  // AXI4-Lite: 写响应通道 (B) — 存储器 → CPU  [store 时有效]
  // ================================================================
  reg        lsu_bvalid;              // 存储器拉高: "写操作完成" (awvalid 延迟 1 拍)
  wire       lsu_bready = 1'b1;       // CPU 拉高: "能接收" (恒 1)
  wire [1:0]  lsu_bresp  = 2'b0;      // 写响应: 00=OKAY

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      lsu_state              <= LSU_IDLE;
      lsu_is_load_or_store   <= 1'b0;
      rdata        <= 32'b0;
      lsu_arvalid  <= 1'b1;
      lsu_awvalid  <= 1'b1;
      lsu_wvalid   <= 1'b1;
      lsu_rvalid   <= 1'b0;
      lsu_bvalid   <= 1'b0;
    end else begin
      // === IDLE: 等访存请求 ===
      if (lsu_state == LSU_IDLE) begin
        // load: mem_ren=1 → 检查 AR 握手   store: mem_wen=1 → 检查 AW 握手
        if (inst_valid & ((mem_ren & lsu_arvalid & lsu_arready)
                        | (mem_wen & lsu_awvalid & lsu_awready))) begin
          if (mem_ren & lsu_arvalid & lsu_arready) begin    // load
            rdata        <= pmem_read_dpi(mem_addr) ; // DPI-C 读
          end
          else if (mem_wen & lsu_awvalid & lsu_awready) begin   // store
            pmem_write_dpi(mem_addr, wdata, {4'b0, wmask}); // DPI-C 写
          end
          lsu_is_load_or_store  <= mem_ren;                        // 记住是 load 还是 store
          lsu_arvalid  <= 1'b0;                                    // 清 AR valid (请求已发出)
          lsu_awvalid  <= 1'b0;                                    // 清 AW valid
          lsu_wvalid   <= 1'b0;                                    // 清 W valid
          lsu_rvalid   <= lsu_arvalid;                             // 1 拍后 R valid 拉高
          lsu_bvalid   <= lsu_awvalid;                             // 1 拍后 B valid 拉高
          lsu_state    <= LSU_WAIT;                                // → 等响应
        end
        else begin
          lsu_state <= lsu_state;                                  // 留在 IDLE 等请求
        end
      end

      // === WAIT: 等存储器响应 (rvalid/bvalid) ===
      else if (lsu_state == LSU_WAIT) begin
        // load: rvalid & rready 握手   store: bvalid & bready 握手
        if ((lsu_is_load_or_store ? (lsu_rvalid & lsu_rready)
                                  : (lsu_bvalid & lsu_bready))) begin
          rdata        <= 32'b0;                                   // 清读数据
          lsu_arvalid  <= 1'b1;                                    // 准备发下一个 AR 请求
          lsu_awvalid  <= 1'b1;                                    // 准备发下一个 AW 请求
          lsu_wvalid   <= 1'b1;                                    // 准备发下一个 W 请求
          lsu_rvalid   <= lsu_arvalid;                             // 下一个 R valid
          lsu_bvalid   <= lsu_awvalid;                             // 下一个 B valid
          lsu_state    <= LSU_IDLE;                                // → 回去等指令
        end else begin                                        // 留在 WAIT 等响应
          lsu_state <= lsu_state;
        end
      end
      else begin                                                // 未知状态, 保持
        lsu_state <= lsu_state;
      end
    end
  end

  assign lsu_stall = (lsu_state == LSU_IDLE) & mem_ren & inst_valid
                    | (lsu_state == LSU_WAIT) & ~lsu_rvalid;

`else
  always @(*) begin
    rdata = dmem_rdata;
  end

  assign lsu_stall      = 1'b0;
  assign dmem_addr      = mem_addr[9:2];
  assign dmem_wen       = mem_wen;
  assign dmem_wdata_out = wdata;
  assign dmem_wmask     = wmask;
`endif

endmodule
