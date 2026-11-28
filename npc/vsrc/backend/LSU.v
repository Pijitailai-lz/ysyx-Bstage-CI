`include "NPC_defines.v"

module ysyx_25110284_LSU (
  input clk, input rst,

  //EXU输入
  input ex_to_ls_valid,
  input ex_to_ls_bundle_t ex_to_ls_bits,

  //阻塞EXU
  output ls_to_ex_stall,
  input exception_flush,

  //输出到WBU
  output reg ls_to_wb_valid,
  output var ls_to_wb_bundle_t ls_to_wb_bits,

  //统计
`ifndef YOSYS
  output [1:0] observe_access_type,
  output [1:0] observe_complete,
  output       observe_stalled,
`ifdef NPC_TARGET
  output [31:0] ls_wdata,
  output [3:0] ls_wmask,
`endif
`endif

  //总线接口
  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m
);

`ifndef YOSYS
  //统计
  localparam [1:0] OBS_NONE  = 2'd0;
  localparam [1:0] OBS_LOAD  = 2'd1;
  localparam [1:0] OBS_STORE = 2'd2;
  assign observe_access_type =
      idu_bundle.is_load  ? OBS_LOAD :
      idu_bundle.is_store ? OBS_STORE :
                            OBS_NONE;
  assign observe_complete =
      lsu_r_fire ? OBS_LOAD :
      lsu_b_fire ? OBS_STORE :
                   OBS_NONE;
  assign observe_stalled =
      (observe_access_type != OBS_NONE) && ls_to_ex_stall;
`ifdef NPC_TARGET
  assign ls_wmask = wmask;
  assign ls_wdata = store_data;
`endif

`endif

  //流水线输入
  reg [3:0] wmask;
  reg [31:0] store_data;
  reg [31:0] load_data;
  wire inst_decode_bundle_t idu_bundle = ex_to_ls_bits.idu_bundle;
  wire [31:0] alu_result = ex_to_ls_bits.alu_result;
  wire [31:0] rs2_data = ex_to_ls_bits.store_data;
  wire [31:0] addr = alu_result;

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
    store_data = 32'b0; wmask = 4'b0000;
    if (idu_bundle.is_store) begin
      if (idu_bundle.is_sb) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0001; store_data = rs2_data << 0; end
          2'b01: begin wmask = 4'b0010; store_data = rs2_data << 8; end
          2'b10: begin wmask = 4'b0100; store_data = rs2_data << 16; end
          2'b11: begin wmask = 4'b1000; store_data = rs2_data << 24; end
        endcase
      end else if (idu_bundle.is_sw) begin wmask = 4'b1111; store_data = rs2_data; end
      else if (idu_bundle.is_sh) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0011; store_data = rs2_data; end
          2'b10: begin wmask = 4'b1100; store_data = rs2_data << 16; end
          default: begin wmask = 4'b0000; store_data = 32'b0; end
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

  reg aw_done, w_done;

  wire [2:0] access_size =
      (idu_bundle.is_lb | idu_bundle.is_lbu | idu_bundle.is_sb) ? 3'b000 :
      (idu_bundle.is_lh | idu_bundle.is_lhu | idu_bundle.is_sh) ? 3'b001 :
      3'b010;

  //访问地址对齐检查
  wire access_misaligned =
      (idu_bundle.is_load &&
       (((idu_bundle.is_lh || idu_bundle.is_lhu) && addr[0]) ||
        (idu_bundle.is_lw && (addr[1:0] != 2'b00)))) ||
      (idu_bundle.is_store &&
       ((idu_bundle.is_sh && addr[0]) ||
        (idu_bundle.is_sw && (addr[1:0] != 2'b00))));

  //地址对齐异常
  wire [3:0] addr_exception_cause =
      idu_bundle.is_store ? 4'd6 : 4'd4; //cause 4：load地址非对齐，cause 6：store地址非对齐

  //地址对齐异常有效
  wire addr_exception_valid =
      ex_to_ls_valid && access_misaligned && !exception_flush;

  //访问有效：当前指令是 load/store，且 LSU 空闲，且没有异常或地址对齐错误
  wire access_valid =
      (lsu_state == LSU_IDLE) && ex_to_ls_valid &&
      (idu_bundle.is_load || idu_bundle.is_store) &&
      !ex_to_ls_bits.exception.valid &&
      !access_misaligned && !exception_flush;

  wire is_load  = access_valid && idu_bundle.is_load;
  wire is_store = access_valid && idu_bundle.is_store;

  //总线异常：AXI响应错误
  wire load_bad  = lsu_r_fire & axi_s2m.rresp[1];
  wire store_bad = lsu_b_fire & axi_s2m.bresp[1];

  // LSU 使用完整的五个 AXI 通道。当前只发起单拍事务，ID、ARLEN、AWLEN默认清零。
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
    axi_m2s.wdata   = store_data;
    axi_m2s.wstrb   = wmask;
    axi_m2s.wlast   = 1'b1;
    axi_m2s.bready  = (lsu_state == LSU_WAIT_B);
  end

  wire lsu_ar_fire = axi_m2s.arvalid & axi_s2m.arready;
  wire lsu_aw_fire = axi_m2s.awvalid & axi_s2m.awready;
  wire lsu_w_fire  = axi_m2s.wvalid  & axi_s2m.wready;
  wire lsu_r_fire  = axi_s2m.rvalid & axi_m2s.rready;
  wire lsu_b_fire  = axi_s2m.bvalid & axi_m2s.bready;

  // 本周期结束后，AW和W是否都已经完成握手。
  wire store_done =
      (aw_done | lsu_aw_fire) &
      (w_done  | lsu_w_fire);

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      lsu_state <= LSU_IDLE;
      aw_done <= 1'b0;
      w_done <= 1'b0;
    end else if (exception_flush) begin
      lsu_state <= LSU_IDLE;
      aw_done <= 1'b0;
      w_done <= 1'b0;
    end else begin
      case (lsu_state)
        LSU_IDLE: begin
          if (is_load) begin
            aw_done <= 1'b0;
            w_done  <= 1'b0;
            if (lsu_ar_fire)
              lsu_state <= LSU_WAIT_R;
          end else if (is_store) begin
            if (store_done) begin
              aw_done <= 1'b0;
              w_done  <= 1'b0;
              lsu_state <= LSU_WAIT_B;
            end else begin
              aw_done <= aw_done | lsu_aw_fire;
              w_done  <= w_done  | lsu_w_fire;
            end
          end else begin
            aw_done <= 1'b0;
            w_done  <= 1'b0;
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

  // LS 级只能在本条指令完成时被下一条指令替换。
  wire lsu_busy =
      access_valid |
      ((lsu_state == LSU_WAIT_R) & !lsu_r_fire) |
      ((lsu_state == LSU_WAIT_B) & !lsu_b_fire);

  wire ls_to_ex_free = !lsu_busy;
  assign ls_to_ex_stall = !ls_to_ex_free;

  //WB始终可以接收；当前LS指令完成后才能进入WB
  wire ls_to_wb_free = 1'b1;

  // LS指令具备进入WB的条件：EX传来的指令有效、LSU可用且未被冲刷。
  wire ls_can_issue =
      ex_to_ls_valid &&
      ls_to_ex_free &&
      !exception_flush;

  // LSU异常：总线异常
  wire bus_exception_valid =
      load_bad || store_bad;

  //总线异常
  wire [3:0] bus_exception_cause =
      store_bad ? 4'd7 : 4'd5; //cause 5：load访问错误，cause 7：store访问错误

  // LSU异常优先级：EXU异常 > 地址对齐异常 > 总线异常
  wire ls_to_wb_exception_valid =
      ex_to_ls_bits.exception.valid ||
      addr_exception_valid ||
      bus_exception_valid;

  // LSU异常原因：EXU异常 > 地址对齐异常 > 总线异常
  wire [3:0] ls_to_wb_exception_cause =
      ex_to_ls_bits.exception.valid ? ex_to_ls_bits.exception.cause :
      bus_exception_valid            ? bus_exception_cause :
      addr_exception_cause;

  wire ls_to_wb_fire = ls_to_wb_free && ls_can_issue;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ls_to_wb_valid <= 1'b0;
      ls_to_wb_bits  <= '0;
    end else if (exception_flush) begin
      ls_to_wb_valid <= 1'b0;
    end else if (ls_to_wb_free) begin
      ls_to_wb_valid <= ls_can_issue;
      if (ls_to_wb_fire) begin
        ls_to_wb_bits.pc             <= ex_to_ls_bits.pc;
        ls_to_wb_bits.inst           <= ex_to_ls_bits.inst;
        ls_to_wb_bits.idu_bundle     <= ex_to_ls_bits.idu_bundle;
        ls_to_wb_bits.rd             <= ex_to_ls_bits.rd;
        ls_to_wb_bits.alu_result     <= ex_to_ls_bits.alu_result;
        ls_to_wb_bits.load_data      <= load_data;
        ls_to_wb_bits.CSR_alu_result <= ex_to_ls_bits.CSR_alu_result;
        ls_to_wb_bits.next_pc        <= ex_to_ls_bits.next_pc;
        ls_to_wb_bits.exception.valid <= ls_to_wb_exception_valid;
        ls_to_wb_bits.exception.cause <= ls_to_wb_exception_cause;
`ifndef YOSYS
        ls_to_wb_bits.fetch_cycle <= ex_to_ls_bits.fetch_cycle;
`endif
      end
    end
  end
endmodule
