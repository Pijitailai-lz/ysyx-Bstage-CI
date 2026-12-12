`include "NPC_defines.v"

module ysyx_25110284_ICache (
  input clk, input rst,

  input fence_icache_flush,
  input cancel,

  input        req_valid,
  input [31:0] req_addr,

  output       resp_valid,
  input        resp_ready,
  output [31:0] resp_inst,
  output       resp_error,

  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m

`ifndef YOSYS
  ,
  output PCTrace_lookup_phase,
  output PCTrace_hit_resp_phase,
  output PCTrace_fill_resp_phase,
  output PCTrace_bypass_resp_phase
`ifdef ysyx_25110284_RTL_STATISTICS
  ,
  output [1:0] STA_cache_result,
  output       STA_miss_wait
`endif
`endif
);

  // line_：单条 8B 缓存行，填充和旁路读取时也用作暂存。
  reg [31:0] line_data [0:1];
  reg [28:0] line_tag;  // 填充期间同时保存 AXI 读地址的高位
  reg        line_valid;

  // fill_：已接收的填充或旁路事务，不再依赖当前 req_addr。
  localparam [1:0] IDLE = 2'd0;
  localparam [1:0] ADDR = 2'd1;
  localparam [1:0] DATA = 2'd2;
  localparam [1:0] RESP = 2'd3;

  reg [1:0] fill_state;
  reg       fill_cacheable;
  reg       fill_use_burst;
  reg       fill_word_index;      // 当前 AXI 传输的字
  reg       fill_req_word_index;  // 原始请求选中的字
  reg       fill_error;
  reg       fill_cancelled;

  // req_：IFU 当前请求的地址译码、命中判断和握手。
  wire [28:0] req_tag;
  wire        req_word_index;
  wire        req_cacheable;
  wire        req_use_burst;
  wire        req_hit;
  wire        req_ready;
  wire        req_fire;

  // 8B cache line 的高 29 位用来匹配 tag。
  assign req_tag = req_addr[31:3];

  // bit 2 选择 line 内的 32 位字：0 表示低字，1 表示高字。
  assign req_word_index = req_addr[2];

  // 当前地址区域是否允许写入 ICache。
  assign req_cacheable =
`ifdef ysyx_25110284_NPC_TARGET
      (req_addr >= 32'h8000_0000) &&
      (req_addr <  32'ha000_0000);
`elsif ysyx_25110284_SOC_TARGET
      ((req_addr >= 32'h2000_0000) &&
       (req_addr <  32'h2000_1000)) ||
      ((req_addr >= 32'h3000_0000) &&
       (req_addr <  32'h4000_0000)) ||
      ((req_addr >= 32'h8000_0000) &&
       (req_addr <  32'h8040_0000)) ||
      ((req_addr >= 32'ha000_0000) &&
       (req_addr <  32'ha800_0000)) ||
       (req_addr >= 32'hc000_0000);
`else
      1'b0;
`endif

  // 当前地址区域是否支持用一条 AXI burst 读取两个字。
  assign req_use_burst =
`ifdef ysyx_25110284_NPC_TARGET
      req_cacheable &&
      (req_addr >= 32'h8000_0000) &&
      (req_addr <  32'ha000_0000);
`elsif ysyx_25110284_SOC_TARGET
      req_cacheable &&
      (req_addr >= 32'ha000_0000) &&
      (req_addr <  32'ha800_0000);
`else
      1'b0;
`endif

  assign req_hit = req_cacheable && line_valid && (line_tag == req_tag);

  // 空闲时可先接收未命中请求。命中时需要 IFU 在同一拍接收结果。
  assign req_ready = (fill_state == IDLE) && (!req_hit || resp_ready);
  assign req_fire  = req_valid && req_ready && !cancel;

  // resp_：命中时当拍返回，填充或旁路结果保持到 IFU 接收。
  wire resp_hit_fire   = req_fire && req_hit;

  // 最后一拍直接送 IF，遇到背压才进入 RESP。
  wire last_word = !fill_cacheable || (fill_use_burst ? axi_s2m.rlast : fill_word_index);
  wire forward_fill = fill_state == DATA && axi_s2m.rvalid && last_word &&
                      !cancel && !fill_cancelled;
  wire resp_fill_valid = fill_state == RESP || forward_fill;
  wire resp_word_index = resp_fill_valid ? fill_req_word_index : req_word_index;
  // 本拍返回的字尚未写入 line_data，之前收到的字仍从缓存行读取。
  wire forward_word = forward_fill && (fill_req_word_index == fill_word_index);
  wire fill_failed = fill_error || axi_s2m.rresp[1];

  assign resp_valid = resp_fill_valid || resp_hit_fire;
  assign resp_inst = forward_word ? axi_s2m.rdata : line_data[resp_word_index];
  assign resp_error = forward_fill ? fill_failed : (fill_state == RESP && fill_error);

  // AXI 读请求。8B line 分两个 4B beat。
  always @(*) begin
    axi_m2s = '0;
    axi_m2s.arvalid = (fill_state == ADDR);
    axi_m2s.araddr = {line_tag, fill_word_index, 2'b00};
    // ARLEN 是 beat 数减一：1 表示两个 beat，0 表示一个 beat。
    axi_m2s.arlen = fill_use_burst ? 8'd1 : 8'd0;
    axi_m2s.arsize = 3'b010;    // 4B
    axi_m2s.arburst = 2'b01;    // INCR：地址依次增加 4
    axi_m2s.rready = (fill_state == DATA);
  end

  // 主状态机
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      fill_state          <= IDLE;
      fill_cacheable      <= 1'b0;
      fill_use_burst      <= 1'b0;
      fill_word_index     <= 1'b0;
      fill_req_word_index <= 1'b0;
      fill_error          <= 1'b0;
      fill_cancelled      <= 1'b0;
      line_valid          <= 1'b0;
    end else begin
      // fence.i 使 cache 全部失效；已经开始的 AXI 填充仍需正常收尾。
      if (fence_icache_flush)
        line_valid <= 1'b0;

      // cancel 表示当前取指结果已被重定向或异常冲刷。
      if (cancel) begin
        if (fill_state == RESP) begin
          fill_state <= IDLE;
        end else if (fill_state == ADDR || fill_state == DATA) begin
          fill_cancelled <= 1'b1;
          line_valid <= 1'b0;
        end
      end

      case (fill_state)
        IDLE: begin
          if (req_fire && !req_hit) begin
            fill_cancelled <= 1'b0;
            line_tag <= req_tag;
            line_valid <= 1'b0;
            // 保存请求属性，决定是否填充整行、是否使用 AXI burst。
            fill_cacheable <= req_cacheable;
            fill_use_burst <= req_use_burst;
            // 旁路只读请求指定的字，使用同一组寄存器暂存，但不置 valid。
            fill_word_index     <= !req_cacheable && req_word_index;
            fill_req_word_index <= req_word_index;
            fill_error <= 1'b0;
            // 下一周期开始发送 AXI 读地址。
            fill_state <= ADDR;
          end
        end

        ADDR: begin
          if (axi_s2m.arready) begin
            fill_state <= DATA;
          end
        end

        DATA: begin
          if (axi_s2m.rvalid && axi_m2s.rready) begin
            fill_error <= fill_failed;
            line_data[fill_word_index] <= axi_s2m.rdata;

            // 以下任一条件成立，表示整个填块事务完成：
            // 1. 不可缓存地址，只读一个字；
            // 2. burst 填充收到 RLAST；
            // 3. 非 burst 填充已经收到第二个字。
            if (last_word) begin
              // 取消的事务仍要收完最后一拍，再丢弃结果。
              if (cancel || fill_cancelled) begin
                line_valid <= 1'b0;
                fill_cancelled <= 1'b0;
                fill_state <= IDLE;
              end else begin
                // 只有可缓存填充且两个 beat 都没有 AXI 错误时，
                // 才认为整条 cache line 有效。
                if (fill_cacheable && !fill_failed)
                  line_valid <= 1'b1;
                fill_state <= resp_ready ? IDLE : RESP;
              end
            end else begin
              fill_word_index <= 1'b1;
              // 非 burst 需要重新发送第二个 AR；
              // burst 仍停留在 DATA，直接等待下一拍 R。
              if (!fill_use_burst)
                fill_state <= ADDR;
            end
          end
        end

        RESP: begin
          // 填充结果已经有效；RESP_READY 有效表示 IFU 接收了它。
          if (resp_ready) begin
            fill_state <= IDLE;
          end
        end

        // 非法状态回到 IDLE，防止状态机锁死。
        default: fill_state <= IDLE;
      endcase
    end
  end

  // 仿真观察与统计
`ifndef YOSYS
  assign PCTrace_lookup_phase = req_fire;
  assign PCTrace_hit_resp_phase = 1'b0;
  assign PCTrace_fill_resp_phase = resp_fill_valid && fill_cacheable;
  assign PCTrace_bypass_resp_phase = resp_fill_valid && !fill_cacheable;

`ifdef ysyx_25110284_RTL_STATISTICS
  assign STA_cache_result =
      (req_fire && req_hit)                   ? 2'd1 :
      (req_fire && req_cacheable && !req_hit) ? 2'd2 :
      (req_fire && !req_cacheable)            ? 2'd3 :
                                                2'd0;
  assign STA_miss_wait =
      fill_cacheable && (fill_state == ADDR || fill_state == DATA);
`endif
`endif

endmodule
