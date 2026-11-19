`include "NPC_defines.v"

module ysyx_25110284_LSU (
  input clk, input rst,
  input inst_decode_bundle_t idu_bundle,
  input inst_valid,
  input [31:0] alu_result,
  input [31:0] rs2_data,
`ifndef YOSYS
  input [31:0] pc,                  // 出错时报给仿真环境用
  output [31:0] mem_wdata,
  output mem_ren, output mem_wen, output [3:0] mem_wmask,
`endif
  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m,

  output reg [31:0] load_data,
  output lsu_stall
);

`ifndef YOSYS
  // 从机返回的不是 OKAY/EXOKAY (即 SLVERR/DECERR) 时, 用 ebreak 通知仿真环境停下。
  import "DPI-C" function void notify_ebreak(input int ebreak_code, input int pc);
`endif

  // addr 是软件请求的实际字节地址。
  reg [3:0] wmask; reg [31:0] wdata;
  wire [31:0] addr;

  assign addr = alu_result;
`ifndef YOSYS
  assign mem_ren = idu_bundle.is_load;
  assign mem_wen = idu_bundle.is_store;
  assign mem_wmask = wmask;
  assign mem_wdata = wdata;
`endif

  // Load 数据格式化：总线总是返回一个 32 位字，
  // LSU 根据地址低两位选择 byte/halfword，再进行符号或零扩展。
  always @(*) begin
    load_data = 32'b0;
    if (idu_bundle.is_load) begin
      if (idu_bundle.is_lbu) begin
        case (addr[1:0])
          2'b00: load_data = {24'b0, axi_s2m.rdata[7:0]};
          2'b01: load_data = {24'b0, axi_s2m.rdata[15:8]};
          2'b10: load_data = {24'b0, axi_s2m.rdata[23:16]};
          2'b11: load_data = {24'b0, axi_s2m.rdata[31:24]};
        endcase
      end else if (idu_bundle.is_lw) load_data = axi_s2m.rdata;
      else if (idu_bundle.is_lh) begin
        case (addr[1:0])
          2'b00: load_data = {{16{axi_s2m.rdata[15]}}, axi_s2m.rdata[15:0]};
          2'b10: load_data = {{16{axi_s2m.rdata[31]}}, axi_s2m.rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lhu) begin
        case (addr[1:0])
          2'b00: load_data = {{16{1'b0}}, axi_s2m.rdata[15:0]};
          2'b10: load_data = {{16{1'b0}}, axi_s2m.rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lb) begin
        case (addr[1:0])
          2'b00: load_data = {{24{axi_s2m.rdata[7]}}, axi_s2m.rdata[7:0]};
          2'b01: load_data = {{24{axi_s2m.rdata[15]}}, axi_s2m.rdata[15:8]};
          2'b10: load_data = {{24{axi_s2m.rdata[23]}}, axi_s2m.rdata[23:16]};
          2'b11: load_data = {{24{axi_s2m.rdata[31]}}, axi_s2m.rdata[31:24]};
        endcase
      end
    end
  end

  // Store 数据格式化：根据 store 类型和地址低两位生成写数据及字节使能 WSTRB。
  always @(*) begin
    wdata = 32'b0; wmask = 4'b0000;
    if (idu_bundle.is_store) begin
      if (idu_bundle.is_sb) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0001; wdata = rs2_data << 0; end
          2'b01: begin wmask = 4'b0010; wdata = rs2_data << 8; end
          2'b10: begin wmask = 4'b0100; wdata = rs2_data << 16; end
          2'b11: begin wmask = 4'b1000; wdata = rs2_data << 24; end
        endcase
      end else if (idu_bundle.is_sw) begin wmask = 4'b1111; wdata = rs2_data; end
      else if (idu_bundle.is_sh) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0011; wdata = rs2_data; end
          2'b10: begin wmask = 4'b1100; wdata = rs2_data << 16; end
          default: begin wmask = 4'b0000; wdata = 32'b0; end
        endcase
      end
    end
  end

  // LSU 事务状态：
  // IDLE    等待当前 load/store 发起请求；
  // WAIT_R  已完成读地址握手，等待读数据；
  // WAIT_B  已完成写地址和写数据握手，等待写响应。
  localparam LSU_IDLE   = 2'd0;
  localparam LSU_WAIT_R = 2'd1;
  localparam LSU_WAIT_B = 2'd2;

  reg [1:0] lsu_state;
  // AXI 写地址 AW 和写数据 W 是独立通道，分别记录是否已握手。
  reg aw_done, w_done;

  wire is_load  = (lsu_state == LSU_IDLE) & inst_valid & idu_bundle.is_load;
  wire is_store = (lsu_state == LSU_IDLE) & inst_valid & idu_bundle.is_store;

  // AXI SIZE 编码为 log2(实际传输字节数)：byte=0、halfword=1、word=2。
  wire [2:0] access_size =
      (idu_bundle.is_lb | idu_bundle.is_lbu | idu_bundle.is_sb) ? 3'b000 :
      (idu_bundle.is_lh | idu_bundle.is_lhu | idu_bundle.is_sh) ? 3'b001 :
      3'b010;

  // LSU 使用完整的五个 AXI 通道。当前只发起单拍、32 位宽事务，ID 固定为 0。
  always @(*) begin
    axi_m2s = '0;
    axi_m2s.arvalid = is_load;
    axi_m2s.araddr  = addr;
    axi_m2s.arsize  = access_size;
    axi_m2s.arburst = 2'b01;
    axi_m2s.rready  = (lsu_state == LSU_WAIT_R);

    axi_m2s.awvalid = is_store & !aw_done;
    axi_m2s.awaddr  = addr;
    axi_m2s.awsize  = access_size;
    axi_m2s.awburst = 2'b01;
    axi_m2s.wvalid  = is_store & !w_done;
    axi_m2s.wdata   = wdata;
    axi_m2s.wstrb   = wmask;
    axi_m2s.wlast   = 1'b1;
    axi_m2s.bready  = (lsu_state == LSU_WAIT_B);
  end

  // AXI 通道握手事件：VALID 与 READY 同时为 1 的那个时钟沿完成传输。
  wire lsu_ar_fire = axi_m2s.arvalid & axi_s2m.arready;
  wire lsu_aw_fire = axi_m2s.awvalid & axi_s2m.awready;
  wire lsu_w_fire  = axi_m2s.wvalid  & axi_s2m.wready;
  wire lsu_r_fire  = axi_s2m.rvalid & axi_m2s.rready;
  wire lsu_b_fire  = axi_s2m.bvalid & axi_m2s.bready;
`ifndef YOSYS
  // 响应里的 bit1: 0 = OKAY/EXOKAY, 1 = SLVERR/DECERR
  wire load_bad    = lsu_r_fire & axi_s2m.rresp[1];
  wire store_bad   = lsu_b_fire & axi_s2m.bresp[1];
`endif
  wire aw_done_next = aw_done | lsu_aw_fire;
  wire w_done_next  = w_done  | lsu_w_fire;
  // 写地址和写数据都握手后，才可以进入等待写响应状态。
  wire store_done = aw_done_next & w_done_next;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      lsu_state <= LSU_IDLE;
      aw_done <= 1'b0;
      w_done <= 1'b0;
    end else begin
      case (lsu_state)
        LSU_IDLE: begin
          if (!is_store) begin
            aw_done <= 1'b0;
            w_done <= 1'b0;
          end
          // Load：AR 握手后等待从机返回 R
          if (lsu_ar_fire) begin
            lsu_state <= LSU_WAIT_R;
          end else if (is_store) begin
            // Store：分别记住 AW/W 是否完成，两个通道都完成后等待 B
            aw_done <= aw_done_next;  //锁存
            w_done <= w_done_next;
            if (store_done) begin
              aw_done <= 1'b0;
              w_done <= 1'b0;
              lsu_state <= LSU_WAIT_B;
            end
          end
        end
        LSU_WAIT_R: begin
          // 收到读数据后，事务完成并直接回到空闲态
          if (lsu_r_fire) begin
            lsu_state <= LSU_IDLE;
          end
        end
        LSU_WAIT_B: begin
          // 收到写响应后，事务完成并直接回到空闲态
          if (lsu_b_fire) begin
            lsu_state <= LSU_IDLE;
          end
        end
        default: begin
          lsu_state <= LSU_IDLE;
          aw_done <= 1'b0;
          w_done <= 1'b0;
        end
      endcase

`ifndef YOSYS
      // 访问出界: 直接当 ebreak, 让仿真环境报 BAD TRAP 并停下
      if (load_bad)  notify_ebreak(32'd1, pc);
      if (store_bad) notify_ebreak(32'd1, pc);
`endif
    end
  end

  // 访存未完成时阻塞流水线；R/B 握手成立的当前周期提前释放，
  // 让 IFU 在这个时钟沿更新 PC，LSU 随后回到 IDLE。
  assign lsu_stall = ((lsu_state == LSU_IDLE) & (idu_bundle.is_load | idu_bundle.is_store) & inst_valid)
                    | ((lsu_state == LSU_WAIT_R) & !lsu_r_fire)
                    | ((lsu_state == LSU_WAIT_B) & !lsu_b_fire);
endmodule
