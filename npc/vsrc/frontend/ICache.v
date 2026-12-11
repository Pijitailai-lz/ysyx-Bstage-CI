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

  // 状态
  localparam [1:0] IDLE        = 2'd0;
  localparam [1:0] FILL_ADDR   = 2'd1;
  localparam [1:0] FILL_DATA   = 2'd2;
  localparam [1:0] RETURN_FILL = 2'd3;

  reg [1:0] state;

  // 当前填块事务：请求被接收后，req_addr 可能变化，因此这里保存完整上下文。
  reg [31:0] fill_base;
  reg        fill_write_cache;
  reg        fill_use_burst;

  // 当前搬运的字索引，以及原始请求最终需要返回的字索引。
  reg        fill_word_index;
  reg        fill_wanted_word_index;

  // 返回结果和事务状态。
  reg [31:0] fill_result_inst;
  reg        fill_result_valid;
  reg        fill_error;
  reg        fill_cancelled;

  // 单块、8B ICache
  reg [31:0] cache_data [0:1];
  reg [28:0] cache_tag;
  reg        cache_valid;

  // 请求地址分类
  wire [28:0] req_tag;
  wire        req_word_index;
  wire        req_can_cache;
  wire        req_can_burst;

  // 8B cache line 的高 29 位用来匹配 tag。
  assign req_tag = req_addr[31:3];

  // bit 2 选择 line 内的 32 位字：0 表示低字，1 表示高字。
  assign req_word_index = req_addr[2];

  // 当前地址区域是否允许写入 ICache。
  assign req_can_cache =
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
  assign req_can_burst =
`ifdef ysyx_25110284_NPC_TARGET
      req_can_cache &&
      (req_addr >= 32'h8000_0000) &&
      (req_addr <  32'ha000_0000);
`elsif ysyx_25110284_SOC_TARGET
      req_can_cache &&
      (req_addr >= 32'ha000_0000) &&
      (req_addr <  32'ha800_0000);
`else
      1'b0;
`endif

  // 请求命中：地址可缓存、cache 行有效，并且 tag 完全相同。
  wire cache_hit;
  assign cache_hit =
      req_can_cache && cache_valid && (cache_tag == req_tag);

  // 请求握手 ready：
  // 1. 只有 IDLE 状态可以接收新请求；
  // 2. 未命中时可以先接收，结果之后由填充流程返回；
  // 3. 命中结果没有寄存器缓存，必须与 IFU 的 resp_ready 同周期完成。
  wire req_ready;
  assign req_ready =
      (state == IDLE) && (!cache_hit || resp_ready);

  // 命中返回握手：valid、ready、hit 同时成立，且结果没有被 cancel。
  wire hit_resp_fire;
  assign hit_resp_fire =
      req_valid && req_ready && cache_hit && !cancel;

  // 两条返回路径：命中立即返回，或填充结果有效后返回。
  assign resp_valid = fill_result_valid || hit_resp_fire;
  assign resp_inst = hit_resp_fire
                   ? cache_data[req_word_index]
                   : fill_result_inst;
  assign resp_error = hit_resp_fire ? 1'b0 : fill_error;

  // AXI 读请求。8B line 分两个 4B beat。
  always @(*) begin
    axi_m2s = '0;
    axi_m2s.arvalid = (state == FILL_ADDR);
    axi_m2s.araddr = fill_base + (fill_word_index ? 32'd4 : 32'd0);
    // ARLEN 是 beat 数减一：1 表示两个 beat，0 表示一个 beat。
    axi_m2s.arlen = fill_use_burst ? 8'd1 : 8'd0;
    axi_m2s.arsize = 3'b010;    // 4B
    axi_m2s.arburst = 2'b01;    // INCR：地址依次增加 4
    axi_m2s.rready = (state == FILL_DATA);
  end

  // 主状态机
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      fill_base <= 32'b0;
      fill_write_cache <= 1'b0;
      fill_use_burst <= 1'b0;
      fill_word_index <= 1'b0;
      fill_wanted_word_index <= 1'b0;
      fill_result_inst <= 32'b0;
      fill_result_valid <= 1'b0;
      fill_error <= 1'b0;
      fill_cancelled <= 1'b0;
      cache_tag <= 29'b0;
      cache_valid <= 1'b0;
    end else begin
      // fence.i 使 cache 全部失效；已经开始的 AXI 填充仍需正常收尾。
      if (fence_icache_flush)
        cache_valid <= 1'b0;

      // cancel 表示当前取指结果已被重定向或异常冲刷。
      if (cancel) begin
        fill_result_valid <= 1'b0;
        if (state == RETURN_FILL) begin
          state <= IDLE;
        end else if (state == FILL_ADDR || state == FILL_DATA) begin
          fill_cancelled <= 1'b1;
          cache_valid <= 1'b0;
        end
      end

      case (state)
        IDLE: begin
          // 请求有效且完成 valid-ready 握手、没有被取消、也不是命中：
          if (req_valid && req_ready && !cancel && !cache_hit) begin
            fill_cancelled <= 1'b0;
            fill_base <= req_can_cache
                       ? {req_addr[31:3], 3'b000}
                       : {req_addr[31:2], 2'b00};
            // 保存本次访问是否写 cache，以及 AXI 是否能使用 burst。
            fill_write_cache <= req_can_cache;
            fill_use_burst <= req_can_burst;
            fill_word_index <= 1'b0;
            fill_wanted_word_index <= req_word_index;
            fill_result_inst <= 32'b0;
            fill_result_valid <= 1'b0;
            fill_error <= 1'b0;
            //可写入icache
            if (req_can_cache) begin
              cache_tag <= req_tag;
              cache_valid <= 1'b0;
            end
            // 下一周期开始发送 AXI 读地址。
            state <= FILL_ADDR;
          end
        end

        FILL_ADDR: begin
          if (axi_s2m.arready) begin
            state <= FILL_DATA;
          end
        end

        FILL_DATA: begin
          if (axi_s2m.rvalid && axi_m2s.rready) begin

            fill_error <= fill_error | axi_s2m.rresp[1];

            // 可缓存填充把两个字都写入 cache；
            // 不可缓存旁路只返回数据，不写 cache。
            if (fill_write_cache)
              cache_data[fill_word_index] <= axi_s2m.rdata;

            if (!fill_write_cache ||
                fill_word_index == fill_wanted_word_index)
              fill_result_inst <= axi_s2m.rdata;

            // 以下任一条件成立，表示整个填块事务完成：
            // 1. 不可缓存地址，只读一个字；
            // 2. burst 填充收到 RLAST；
            // 3. 非 burst 填充已经收到第二个字。
            if (!fill_write_cache ||
                (fill_use_burst ? axi_s2m.rlast : fill_word_index)) begin
              //发生取消，收完最后一拍后丢弃结果
              if (cancel || fill_cancelled) begin
                cache_valid <= 1'b0;
                fill_result_valid <= 1'b0;
                fill_cancelled <= 1'b0;
                state <= IDLE;
              end else begin
                // 只有可缓存填充且两个 beat 都没有 AXI 错误时，
                // 才认为整条 cache line 有效。
                if (fill_write_cache &&
                    !(fill_error || axi_s2m.rresp[1]))
                  cache_valid <= 1'b1;
                fill_result_valid <= 1'b1;
                state <= RETURN_FILL;
              end
            end else begin
              fill_word_index <= 1'b1;
              // 非 burst 需要重新发送第二个 AR；
              // burst 仍停留在 FILL_DATA，直接等待下一拍 R。
              if (!fill_use_burst)
                state <= FILL_ADDR;
            end
          end
        end

        RETURN_FILL: begin
          // 填充结果已经有效；RESP_READY 有效表示 IFU 接收了它。
          if (resp_ready) begin
            fill_result_valid <= 1'b0;
            state <= IDLE;
          end
        end

        // 非法状态回到 IDLE，防止状态机锁死。
        default: state <= IDLE;
      endcase
    end
  end

//仿真环境使用
`ifndef YOSYS
  wire req_accept = req_valid && req_ready && !cancel;
  assign PCTrace_lookup_phase = req_accept;
  assign PCTrace_hit_resp_phase = 1'b0;
  assign PCTrace_fill_resp_phase =
      (state == RETURN_FILL) && fill_write_cache;
  assign PCTrace_bypass_resp_phase =
      (state == RETURN_FILL) && !fill_write_cache;

`ifdef ysyx_25110284_RTL_STATISTICS
  assign STA_cache_result =
      (req_accept && cache_hit) ? 2'd1 :
      (req_accept && req_can_cache && !cache_hit) ? 2'd2 :
      (req_accept && !req_can_cache) ? 2'd3 :
                                       2'd0;
  assign STA_miss_wait =
      fill_write_cache && (state == FILL_ADDR || state == FILL_DATA);
`endif
`endif

endmodule
