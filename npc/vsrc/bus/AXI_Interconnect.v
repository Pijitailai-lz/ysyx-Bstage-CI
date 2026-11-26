`include "NPC_defines.v"

// AXI4 interconnect: two masters (IFU/LSU), two slaves (CLINT/MEM).
// It arbitrates the master and decodes the target slave in one FSM.
module ysyx_25110284_AXI_Interconnect (
  input  clk,
  input  rst,

  //IFU master
  input  axi_m2s_bundle_t ifu_m2s,
  output axi_s2m_bundle_t ifu_s2m,

  //LSU master
  input  axi_m2s_bundle_t lsu_m2s,
  output axi_s2m_bundle_t lsu_s2m,

  //外部 SoC slave
  output axi_m2s_bundle_t soc_m2s,
  input  axi_s2m_bundle_t soc_s2m
);

  //设备侧信号
  axi_m2s_bundle_t clint_m2s;
  axi_s2m_bundle_t clint_s2m;
  axi_m2s_bundle_t mem_m2s;
  axi_s2m_bundle_t mem_s2m;

  // 互连一次只处理一笔事务：先仲裁并锁存 owner/target，
  // 再等待地址、数据和响应握手完成，最后回到空闲态。
  localparam S_IDLE       = 3'd0;
  localparam S_READ_ADDR  = 3'd1;
  localparam S_READ_RESP  = 3'd2;
  localparam S_WRITE_REQ  = 3'd3;
  localparam S_WRITE_RESP = 3'd4;

  // owner：当前这笔事务属于哪个主机，决定响应应该返回给谁。
  localparam OWNER_IFU   = 1'b0;
  localparam OWNER_LSU   = 1'b1;
  // target：当前地址译码出的目标从机。
  localparam TARGET_MEM   = 2'd0;
  localparam TARGET_CLINT = 2'd1;
  localparam TARGET_ERR   = 2'd2;
  localparam RESP_DECERR = 2'b11;

  reg [2:0] state;
  // 锁存当前事务的主机和目标，防止等待响应期间被其他请求改变。
  reg       owner;
  reg       last_grant;
  reg [1:0] target;
  reg       aw_done;
  reg       w_done;

  function is_mem_addr;
    input [31:0] addr;
    begin
      is_mem_addr =
          (addr >= 32'h8000_0000) |     //ROM
          (addr == 32'h1000_0000) |     //UART: handled by pmem_write_dpi
          (addr == 32'h1000_0100) |     //VGA
          (addr == 32'h1000_0104);
    end
  endfunction

  function is_clint_addr;
`ifdef  NPC_TARGET
    input [31:0] addr;
    begin
      is_clint_addr = (addr == 32'h1000_0018) | (addr == 32'h1000_001c);
    end
`elsif SOC_TARGET
    input [31:0] addr;
    begin
      is_clint_addr = (addr >= 32'h0200_0000) & (addr < 32'h0200_FFFF);
    end
`endif
  endfunction

  function [1:0] decode_target;
    input [31:0] addr;
`ifdef  NPC_TARGET
    begin
      if (is_clint_addr(addr)) decode_target = TARGET_CLINT;
      else if (is_mem_addr(addr)) decode_target = TARGET_MEM;
      else decode_target = TARGET_ERR;
    end
`elsif SOC_TARGET
    begin
      if (is_clint_addr(addr)) decode_target = TARGET_CLINT;   // 本地 CLINT
      else decode_target = TARGET_MEM;     // 其余全部交给 ysyxSoC 总线
    end
`endif
  endfunction

  //LSU请求
  wire lsu_req = lsu_m2s.arvalid |     //load
                (lsu_m2s.awvalid & lsu_m2s.wvalid);   //store

  //仲裁策略：没有IFU请求时选LSU；两者同时请求时按last_grant轮转
  wire grant_lsu = lsu_req & (!ifu_m2s.arvalid | (last_grant == OWNER_IFU));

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
          if (ifu_m2s.arvalid | lsu_req) begin
            // 先决定主机，再根据该主机的地址锁存目标从机
            owner <= grant_lsu ? OWNER_LSU : OWNER_IFU;
            if (grant_lsu) begin
              if (lsu_m2s.arvalid) begin
                target <= decode_target(lsu_m2s.araddr);
                state <= S_READ_ADDR;
              end else begin
                target <= decode_target(lsu_m2s.awaddr);
                state <= S_WRITE_REQ;
              end
            end else begin
              target <= decode_target(ifu_m2s.araddr);
              state <= S_READ_ADDR;
            end
          end
        end
        S_READ_ADDR: begin
          // 地址通道握手完成后，保持 owner/target 不变并等待 R 响应。
          if (((owner == OWNER_IFU) ? ifu_m2s.arvalid : lsu_m2s.arvalid) &
              ((owner == OWNER_IFU) ? ifu_s2m.arready : lsu_s2m.arready)) begin
            state <= S_READ_RESP;
          end
        end
        S_READ_RESP: begin
          // 只接收当前 owner 对应的 RREADY，防止响应送到错误主机。
          if (((owner == OWNER_IFU) ? ifu_s2m.rvalid : lsu_s2m.rvalid) &
              ((owner == OWNER_IFU) ? ifu_m2s.rready : lsu_m2s.rready)) begin
            if ((owner == OWNER_IFU) ? ifu_s2m.rlast : lsu_s2m.rlast) begin
              last_grant <= owner;
              state <= S_IDLE;
            end
          end
        end
        S_WRITE_REQ: begin
          // AW 和 W 是两个独立通道，可能在不同周期完成握手，
          // 因此分别记录 aw_done 和 w_done。
          aw_done <= aw_done | (lsu_s2m.awready & lsu_m2s.awvalid);
          w_done <= w_done | (lsu_s2m.wready & lsu_m2s.wvalid);
          if ((aw_done | (lsu_s2m.awready & lsu_m2s.awvalid)) &
              (w_done | (lsu_s2m.wready & lsu_m2s.wvalid))) begin
            state <= S_WRITE_RESP;
          end
        end
        S_WRITE_RESP: begin
          // 写地址和写数据都完成后，只等待目标从机返回 B 响应。
          if (lsu_s2m.bvalid & lsu_m2s.bready) begin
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

  // 组合路由逻辑：先把所有输出置为安全默认值，
  // 再由当前状态和 target/owner 打开唯一一条有效路径。
  always @(*) begin
    ifu_s2m   = '0;
    lsu_s2m   = '0;
    clint_m2s = '0;
    mem_m2s   = '0;

    // 未命中任何从机时返回 DECERR。
    ifu_s2m.rresp = RESP_DECERR;
    lsu_s2m.rresp = RESP_DECERR;
    lsu_s2m.bresp = RESP_DECERR;

    // 写请求只可能来自 LSU，先准备好完整载荷，再由状态机控制 VALID。
    clint_m2s.awaddr  = lsu_m2s.awaddr;
    clint_m2s.awid    = lsu_m2s.awid;
    clint_m2s.awlen   = lsu_m2s.awlen;
    clint_m2s.awsize  = lsu_m2s.awsize;
    clint_m2s.awburst = lsu_m2s.awburst;
    clint_m2s.wdata   = lsu_m2s.wdata;
    clint_m2s.wstrb   = lsu_m2s.wstrb;
    clint_m2s.wlast   = lsu_m2s.wlast;
    mem_m2s.awaddr    = lsu_m2s.awaddr;
    mem_m2s.awid      = lsu_m2s.awid;
    mem_m2s.awlen     = lsu_m2s.awlen;
    mem_m2s.awsize    = lsu_m2s.awsize;
    mem_m2s.awburst   = lsu_m2s.awburst;
    mem_m2s.wdata     = lsu_m2s.wdata;
    mem_m2s.wstrb     = lsu_m2s.wstrb;
    mem_m2s.wlast     = lsu_m2s.wlast;

    case (state)
      S_READ_ADDR: begin
        //读地址阶段：只把当前 owner 的 ARVALID/ARADDR 转发给 target 从机，并把该从机的 ARREADY 返回给当前 owner。
        case (target)
          TARGET_CLINT: begin
            if (owner == OWNER_IFU) begin
              clint_m2s.arvalid = ifu_m2s.arvalid;
              clint_m2s.araddr  = ifu_m2s.araddr;
              clint_m2s.arid    = ifu_m2s.arid;
              clint_m2s.arlen   = ifu_m2s.arlen;
              clint_m2s.arsize  = ifu_m2s.arsize;
              clint_m2s.arburst = ifu_m2s.arburst;
              ifu_s2m.arready   = clint_s2m.arready;
            end else begin
              clint_m2s.arvalid = lsu_m2s.arvalid;
              clint_m2s.araddr  = lsu_m2s.araddr;
              clint_m2s.arid    = lsu_m2s.arid;
              clint_m2s.arlen   = lsu_m2s.arlen;
              clint_m2s.arsize  = lsu_m2s.arsize;
              clint_m2s.arburst = lsu_m2s.arburst;
              lsu_s2m.arready   = clint_s2m.arready;
            end
          end
          TARGET_MEM: begin
            if (owner == OWNER_IFU) begin
              mem_m2s.arvalid = ifu_m2s.arvalid;
              mem_m2s.araddr  = ifu_m2s.araddr;
              mem_m2s.arid    = ifu_m2s.arid;
              mem_m2s.arlen   = ifu_m2s.arlen;
              mem_m2s.arsize  = ifu_m2s.arsize;
              mem_m2s.arburst = ifu_m2s.arburst;
              ifu_s2m.arready = mem_s2m.arready;
            end else begin
              mem_m2s.arvalid = lsu_m2s.arvalid;
              mem_m2s.araddr  = lsu_m2s.araddr;
              mem_m2s.arid    = lsu_m2s.arid;
              mem_m2s.arlen   = lsu_m2s.arlen;
              mem_m2s.arsize  = lsu_m2s.arsize;
              mem_m2s.arburst = lsu_m2s.arburst;
              lsu_s2m.arready = mem_s2m.arready;
            end
          end
          default: begin
            if (owner == OWNER_IFU) ifu_s2m.arready = 1'b1;
            else lsu_s2m.arready = 1'b1;
          end
        endcase
      end

      S_READ_RESP: begin
        // 读响应阶段：只把 target 的 RVALID/RDATA/RRESP 转发给当前 owner，再把 owner 的 RREADY 返回给 target。
        case (target)
          TARGET_CLINT: begin
            if (owner == OWNER_IFU) begin
              ifu_s2m.rdata  = clint_s2m.rdata;
              ifu_s2m.rresp  = clint_s2m.rresp;
              ifu_s2m.rvalid = clint_s2m.rvalid;
              ifu_s2m.rlast  = clint_s2m.rlast;
              ifu_s2m.rid    = clint_s2m.rid;
              clint_m2s.rready = ifu_m2s.rready;
            end else begin
              lsu_s2m.rdata  = clint_s2m.rdata;
              lsu_s2m.rresp  = clint_s2m.rresp;
              lsu_s2m.rvalid = clint_s2m.rvalid;
              lsu_s2m.rlast  = clint_s2m.rlast;
              lsu_s2m.rid    = clint_s2m.rid;
              clint_m2s.rready = lsu_m2s.rready;
            end
          end
          TARGET_MEM: begin
            if (owner == OWNER_IFU) begin
              ifu_s2m.rdata  = mem_s2m.rdata;
              ifu_s2m.rresp  = mem_s2m.rresp;
              ifu_s2m.rvalid = mem_s2m.rvalid;
              ifu_s2m.rlast  = mem_s2m.rlast;
              ifu_s2m.rid    = mem_s2m.rid;
              mem_m2s.rready = ifu_m2s.rready;
            end else begin
              lsu_s2m.rdata  = mem_s2m.rdata;
              lsu_s2m.rresp  = mem_s2m.rresp;
              lsu_s2m.rvalid = mem_s2m.rvalid;
              lsu_s2m.rlast  = mem_s2m.rlast;
              lsu_s2m.rid    = mem_s2m.rid;
              mem_m2s.rready = lsu_m2s.rready;
            end
          end
          default: begin
            if (owner == OWNER_IFU) begin
              ifu_s2m.rvalid = 1'b1;
              ifu_s2m.rlast  = 1'b1;
            end else begin
              lsu_s2m.rvalid = 1'b1;
              lsu_s2m.rlast  = 1'b1;
            end
          end
        endcase
      end

      S_WRITE_REQ: begin
        // 写请求阶段：只服务LSU，并分别路由AW与W两个独立通道。
        case (target)
          TARGET_CLINT: begin
            lsu_s2m.awready   = !aw_done & clint_s2m.awready;
            lsu_s2m.wready    = !w_done & clint_s2m.wready;
            clint_m2s.awvalid = !aw_done & lsu_m2s.awvalid;
            clint_m2s.wvalid  = !w_done & lsu_m2s.wvalid;
          end
          TARGET_MEM: begin
            lsu_s2m.awready = !aw_done & mem_s2m.awready;
            lsu_s2m.wready  = !w_done & mem_s2m.wready;
            mem_m2s.awvalid = !aw_done & lsu_m2s.awvalid;
            mem_m2s.wvalid  = !w_done & lsu_m2s.wvalid;
          end
          default: begin
            lsu_s2m.awready = !aw_done;
            lsu_s2m.wready  = !w_done;
          end
        endcase
      end

      S_WRITE_RESP: begin
        // 写响应阶段：只把 target 的 BVALID/BRESP 转发给 LSU。
        case (target)
          TARGET_CLINT: begin
            lsu_s2m.bvalid  = clint_s2m.bvalid;
            lsu_s2m.bresp   = clint_s2m.bresp;
            lsu_s2m.bid     = clint_s2m.bid;
            clint_m2s.bready = lsu_m2s.bready;
          end
          TARGET_MEM: begin
            lsu_s2m.bvalid = mem_s2m.bvalid;
            lsu_s2m.bresp  = mem_s2m.bresp;
            lsu_s2m.bid    = mem_s2m.bid;
            mem_m2s.bready = lsu_m2s.bready;
          end
          default: begin
            lsu_s2m.bvalid = 1'b1;
          end
        endcase
      end

      default: begin
      end
    endcase
  end

  ysyx_25110284_AXI_CLINT clint (
    .clk(clk),
    .rst(rst),
    .axi_m2s(clint_m2s),
    .axi_s2m(clint_s2m)
  );

  // 目标由 Kconfig 决定(经 Makefile 传 -DSOC_TARGET / -DNPC_TARGET)：
  //   SOC_TARGET : TARGET_MEM 走 CPU 的 AXI4 master，交给 ysyxSoC 的 Xbar/外设
  //   NPC_TARGET : TARGET_MEM 由本地 DPI 支持的 Memory 提供(独立仿真)
`ifdef SOC_TARGET
  always @(*) begin
    soc_m2s = mem_m2s;
    mem_s2m = soc_s2m;
  end
`elsif NPC_TARGET
  assign soc_m2s = '0;
  ysyx_25110284_Memory #(.DATA_WIDTH(32)) mem (
    .clk(clk),
    .rst(rst),
    .axi_m2s(mem_m2s),
    .axi_s2m(mem_s2m)
  );
`endif

endmodule
