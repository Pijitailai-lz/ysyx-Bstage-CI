`include "NPC_defines.v"

module LSU (
  input clk, input rst,
  input inst_decode_bundle_t idu_bundle,
  input inst_valid,
  input [31:0] alu_result,
  input [31:0] rs2_data,
  // AXI AR：读地址通道。LSU 发出地址，互连返回 ready。
  output o_lsu_arvalid, input i_lsu_arready, output [31:0] o_lsu_araddr,
  // AXI R：读数据/响应通道。从机返回数据，LSU 返回 ready。
  input i_lsu_rvalid, output o_lsu_rready, input [31:0] i_lsu_rdata, input [1:0] i_lsu_rresp,
  // AXI AW：写地址通道。LSU 发出待写地址，互连返回 ready。
  output o_lsu_awvalid, input i_lsu_awready, output [31:0] o_lsu_awaddr,
  // AXI W：写数据通道。WSTRB 指示 32 位数据中哪些字节有效。
  output o_lsu_wvalid, input i_lsu_wready, output [31:0] o_lsu_wdata, output [3:0] o_lsu_wstrb,
  // AXI B：写响应通道。从机返回写结果，LSU 返回 ready。
  input i_lsu_bvalid, output o_lsu_bready, input [1:0] i_lsu_bresp,

  output [31:0] mem_addr, output [31:0] mem_wdata,
  output mem_ren, output mem_wen, output [3:0] mem_wmask,
  output reg [31:0] load_data,
  output lsu_stall
);

  // addr 保留原始的非对齐地址；mem_addr 是送往总线的 4 字节对齐地址。
  reg [3:0] wmask; reg [31:0] wdata;
  wire [31:0] addr;

  assign addr = alu_result;
  assign mem_addr = {alu_result[31:2], 2'b0};
  assign mem_ren = idu_bundle.is_load;
  assign mem_wen = idu_bundle.is_store;
  assign mem_wmask = wmask;
  assign mem_wdata = wdata;

  // Load 数据格式化：总线总是返回一个 32 位字，
  // LSU 根据地址低两位选择 byte/halfword，再进行符号或零扩展。
  always @(*) begin
    load_data = 32'b0;
    if (idu_bundle.is_load) begin
      if (idu_bundle.is_lbu) begin
        case (addr[1:0])
          2'b00: load_data = {24'b0, i_lsu_rdata[7:0]};
          2'b01: load_data = {24'b0, i_lsu_rdata[15:8]};
          2'b10: load_data = {24'b0, i_lsu_rdata[23:16]};
          2'b11: load_data = {24'b0, i_lsu_rdata[31:24]};
        endcase
      end else if (idu_bundle.is_lw) load_data = i_lsu_rdata;
      else if (idu_bundle.is_lh) begin
        case (addr[1:0])
          2'b00: load_data = {{16{i_lsu_rdata[15]}}, i_lsu_rdata[15:0]};
          2'b10: load_data = {{16{i_lsu_rdata[31]}}, i_lsu_rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lhu) begin
        case (addr[1:0])
          2'b00: load_data = {{16{1'b0}}, i_lsu_rdata[15:0]};
          2'b10: load_data = {{16{1'b0}}, i_lsu_rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lb) begin
        case (addr[1:0])
          2'b00: load_data = {{24{i_lsu_rdata[7]}}, i_lsu_rdata[7:0]};
          2'b01: load_data = {{24{i_lsu_rdata[15]}}, i_lsu_rdata[15:8]};
          2'b10: load_data = {{24{i_lsu_rdata[23]}}, i_lsu_rdata[23:16]};
          2'b11: load_data = {{24{i_lsu_rdata[31]}}, i_lsu_rdata[31:24]};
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

  // 发起读：只有空闲且当前指令是 load 时才拉高 ARVALID。
  assign o_lsu_arvalid = is_load;
  // 发起写：AW/W 可以先后独立握手，完成的通道不再重复发送。
  assign o_lsu_awvalid = is_store & !aw_done;
  assign o_lsu_wvalid  = is_store & !w_done;
  assign o_lsu_araddr = mem_addr;
  assign o_lsu_awaddr = mem_addr;
  assign o_lsu_wdata = wdata;
  assign o_lsu_wstrb = wmask;
  // 只有在对应等待状态才接收从机返回的 R/B 响应。
  assign o_lsu_rready = (lsu_state == LSU_WAIT_R);
  assign o_lsu_bready = (lsu_state == LSU_WAIT_B);

  // AXI 通道握手事件：VALID 与 READY 同时为 1 的那个时钟沿完成传输。
  wire lsu_ar_fire = o_lsu_arvalid & i_lsu_arready;
  wire lsu_aw_fire = o_lsu_awvalid & i_lsu_awready;
  wire lsu_w_fire  = o_lsu_wvalid  & i_lsu_wready;
  wire lsu_r_fire  = i_lsu_rvalid & o_lsu_rready;
  wire lsu_b_fire  = i_lsu_bvalid & o_lsu_bready;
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
    end
  end

  // 访存未完成时阻塞流水线；R/B 握手成立的当前周期提前释放，
  // 让 IFU 在这个时钟沿更新 PC，LSU 随后回到 IDLE。
  assign lsu_stall = ((lsu_state == LSU_IDLE) & (idu_bundle.is_load | idu_bundle.is_store) & inst_valid)
                    | ((lsu_state == LSU_WAIT_R) & !lsu_r_fire)
                    | ((lsu_state == LSU_WAIT_B) & !lsu_b_fire);
endmodule
