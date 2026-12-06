`include "NPC_defines.v"

module ysyx_25110284_ICache #(
  parameter integer INDEX_BITS = 2,
  parameter integer BLOCK_BYTES = 16
) (
  input clk, input rst,

  //控制
  input        fence_icache_flush,
  input        cancel,

  //IFU 请求
  input        req_valid,
  input [31:0] req_addr,

  //IFU 响应
  output       resp_valid,
  input        resp_ready,
  output [31:0] resp_inst,
  output       resp_error,

  //总线接口
  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m

  //仿真观察
`ifndef YOSYS
  ,
  output       PCTrace_lookup_phase,
  output       PCTrace_hit_resp_phase,
  output       PCTrace_fill_resp_phase,
  output       PCTrace_bypass_resp_phase
`ifdef RTL_STATISTICS
  ,
  output [1:0] STA_cache_result,
  output       STA_miss_wait
`endif
`endif
);

  //容量参数
  localparam OFFSET_BITS       = $clog2(BLOCK_BYTES);
  localparam WORDS_PER_BLOCK   = BLOCK_BYTES / 4;
  localparam WORD_INDEX_BITS   = (WORDS_PER_BLOCK > 1)
                               ? $clog2(WORDS_PER_BLOCK) : 1;
  localparam TAG_BITS          = 32 - OFFSET_BITS - INDEX_BITS;
  localparam BLOCKS            = 1 << INDEX_BITS;
  localparam [31:0] BLOCK_MASK = ~((32'd1 << OFFSET_BITS) - 1);
  localparam [7:0] BURST_LEN   =
      (8'd1 << (OFFSET_BITS - 2)) - 8'd1;

  //状态
  localparam [1:0] IDLE      = 2'd0;
  localparam [1:0] MISS_AR   = 2'd1;
  localparam [1:0] MISS_R    = 2'd2;
  localparam [1:0] FILL_RESP = 2'd3;

  //状态寄存器
  reg [1:0] state;
  reg req_ready;
  reg [31:0] request_addr;
  reg [TAG_BITS-1:0] request_tag;
  reg [INDEX_BITS-1:0] request_index;
  reg [WORD_INDEX_BITS-1:0] filling_word_index;
  reg request_cacheable;
  reg request_burst;

  reg [31:0] response_inst;
  reg response_valid;
  reg response_error;
  // 重定向后仍要把已经发出的 AXI 突发收完，但不再向 IFU 返回结果。
  reg discard_response;

  //Cache存储
  reg [31:0] cache_data [0:BLOCKS-1][0:WORDS_PER_BLOCK-1];
  reg [TAG_BITS-1:0] cache_tag [0:BLOCKS-1];
  reg cache_valid [0:BLOCKS-1];

  //Cache查询
  wire [INDEX_BITS-1:0] lookup_index =
      req_addr[OFFSET_BITS+INDEX_BITS-1:OFFSET_BITS];
  wire [TAG_BITS-1:0] lookup_tag =
      req_addr[31:OFFSET_BITS+INDEX_BITS];
  wire [31:0] lookup_word_index_full =
      (req_addr >> 2) & (WORDS_PER_BLOCK - 1);
  wire [WORD_INDEX_BITS-1:0] lookup_word_index =
      lookup_word_index_full[WORD_INDEX_BITS-1:0];

  //地址属性
  function automatic is_cacheable;
    input [31:0] addr;
    begin
`ifdef NPC_TARGET
      is_cacheable = (addr >= 32'h8000_0000) &&
                     (addr <  32'ha000_0000);
`elsif SOC_TARGET
      is_cacheable =
          ((addr >= 32'h2000_0000) && (addr < 32'h2000_1000)) ||
          ((addr >= 32'h3000_0000) && (addr < 32'h4000_0000)) ||
          ((addr >= 32'h8000_0000) && (addr < 32'h8040_0000)) ||
          ((addr >= 32'ha000_0000) && (addr < 32'ha800_0000)) ||
           (addr >= 32'hc000_0000);
`else
      is_cacheable = 1'b0;
`endif
    end
  endfunction

  function automatic is_burst_addr;
    input [31:0] addr;
    begin
      // SoC 的 Flash/PSRAM 经 AXI4ToAPB 访问，该桥只支持单拍传输。
      // 因此只有本地 NPC 存储器或 SoC SDRAM 使用突发填块。
`ifdef NPC_TARGET
      is_burst_addr = (addr >= 32'h8000_0000) &&
                      (addr <  32'ha000_0000);
`elsif SOC_TARGET
      is_burst_addr = (addr >= 32'ha000_0000) &&
                      (addr <  32'ha800_0000);
`else
      is_burst_addr = 1'b0;
`endif
    end
  endfunction

  //命中判断
  wire lookup_cacheable = is_cacheable(req_addr);
  wire lookup_burst = lookup_cacheable && is_burst_addr(req_addr);
  wire [31:0] request_block_base = request_addr & BLOCK_MASK;
  wire [31:0] request_word_base = request_addr & 32'hffff_fffc;
  wire [31:0] request_fill_base = request_cacheable
                                ? request_block_base
                                : request_word_base;
  wire [31:0] request_word_index_full =
      (request_addr >> 2) & (WORDS_PER_BLOCK - 1);
  wire [WORD_INDEX_BITS-1:0] request_word_index =
      request_word_index_full[WORD_INDEX_BITS-1:0];
  wire fill_last_word =
      (WORDS_PER_BLOCK == 1) || (&filling_word_index);
  wire lookup_hit = lookup_cacheable &&
                    cache_valid[lookup_index] &&
                    (cache_tag[lookup_index] == lookup_tag);
  wire r_fire = axi_s2m.rvalid && axi_m2s.rready;

  //请求与响应
  wire direct_hit = (state == IDLE) && req_valid && !cancel && lookup_hit;
  //req_ready
  always @(*) begin
    if (state != IDLE) begin
      //miss事务未完成，不能接收新请求
      req_ready = 1'b0;
    end else if (lookup_hit) begin
      //命中结果只能当前周期返回，IFU能接收时才完成握手
      req_ready = resp_ready;
    end else begin
      //miss响应稍后存入response_inst，可以先接收请求
      req_ready = 1'b1;
    end
  end
  wire direct_hit_fire = direct_hit && req_ready && resp_ready;
  assign resp_valid = response_valid || direct_hit_fire;
  assign resp_inst = direct_hit_fire
                   ? cache_data[lookup_index][lookup_word_index]
                   : response_inst;
  assign resp_error = direct_hit_fire
                    ? 1'b0
                    : response_error;

  //总线请求
  always @(*) begin
    axi_m2s = '0;
    axi_m2s.arvalid = (state == MISS_AR);
    axi_m2s.araddr  = request_fill_base +
                      (32'd4 * filling_word_index);
    axi_m2s.arlen   = request_burst ? BURST_LEN : 8'd0;
    axi_m2s.arsize  = 3'b010;
    axi_m2s.arburst = 2'b01;
    axi_m2s.rready  = (state == MISS_R);
  end

  //状态机
  integer i;
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      state <= IDLE;
      request_addr <= 32'b0;
      request_tag <= {TAG_BITS{1'b0}};
      request_index <= {INDEX_BITS{1'b0}};
      filling_word_index <= {WORD_INDEX_BITS{1'b0}};
      request_cacheable <= 1'b0;
      request_burst <= 1'b0;
      response_inst <= 32'b0;
      response_valid <= 1'b0;
      response_error <= 1'b0;
      discard_response <= 1'b0;
      for (i = 0; i < BLOCKS; i = i + 1) begin
        cache_valid[i] <= 1'b0;
      end
    end else begin
      //fence.i 无条件失效整个ICache
      if (fence_icache_flush) begin
        for (i = 0; i < BLOCKS; i = i + 1) begin
          cache_valid[i] <= 1'b0;
        end
      end

      //fence.i 也包含在 cancel 中，未完成填块统一走 discard 收尾
      if (cancel) begin
        response_valid <= 1'b0;
        if (state == FILL_RESP) begin
          state <= IDLE;
        end else if (state == MISS_AR || state == MISS_R) begin
          discard_response <= 1'b1;
          cache_valid[request_index] <= 1'b0;
        end
      end

      case (state)
        IDLE: begin
          if (req_valid && req_ready && !cancel) begin
            discard_response <= 1'b0;
            request_addr <= req_addr;
            request_tag <= lookup_tag;
            request_index <= lookup_index;
            request_cacheable <= lookup_cacheable;
            request_burst <= lookup_burst;
            filling_word_index <= {WORD_INDEX_BITS{1'b0}};
            response_inst <= 32'b0;
            response_error <= 1'b0;
            if (lookup_hit) begin
              response_valid <= 1'b0;
              state <= IDLE;
            end else begin
              response_valid <= 1'b0;
              state <= MISS_AR;
            end
          end
        end

        MISS_AR: begin
          if (axi_s2m.arready)
            state <= MISS_R;
        end

        MISS_R: begin
          if (r_fire) begin
            //AXI响应错误
            if (axi_s2m.rresp[1])
              response_error <= 1'b1;

            //是否写入 cache
            if (request_cacheable &&
                !cancel && !discard_response) begin
              cache_data[request_index][filling_word_index] <=
                  axi_s2m.rdata;
            end

            //是否为这次请求真正需要的指令
            if (!request_cacheable ||
                filling_word_index == request_word_index) begin
              response_inst <= axi_s2m.rdata;
            end

            //整个事务是否结束
            if (!request_cacheable ||
                (request_burst ? axi_s2m.rlast : fill_last_word)) begin
              if (cancel || discard_response) begin
                cache_valid[request_index] <= 1'b0;
                response_valid <= 1'b0;
                discard_response <= 1'b0;
                state <= IDLE;
              end else begin
                if (request_cacheable &&
                    !(response_error || axi_s2m.rresp[1])) begin
                  cache_tag[request_index] <= request_tag;
                  cache_valid[request_index] <= 1'b1;
                end
                response_valid <= 1'b1;
                state <= FILL_RESP;
              end
            end else begin
              filling_word_index <= filling_word_index + 1'b1;
              if (!request_burst)
                state <= MISS_AR;
            end

          end
        end

        FILL_RESP: begin
          if (resp_ready) begin
            response_valid <= 1'b0;
            state <= IDLE;
          end
        end

        default: state <= IDLE;
      endcase
    end
  end

`ifndef YOSYS
  // PCTrace 观察事件
  wire request_accept = req_valid && req_ready && !cancel;
  assign PCTrace_lookup_phase = request_accept;
  assign PCTrace_hit_resp_phase = 1'b0;
  assign PCTrace_fill_resp_phase = (state == FILL_RESP) &&
                                   request_cacheable;
  assign PCTrace_bypass_resp_phase = (state == FILL_RESP) &&
                                     !request_cacheable;
`ifdef RTL_STATISTICS
  assign STA_cache_result =
      (request_accept && lookup_hit) ? 2'd1 :
      (request_accept && lookup_cacheable && !lookup_hit) ? 2'd2 :
      (request_accept && !lookup_cacheable) ? 2'd3 :
                                              2'd0;
  assign STA_miss_wait = request_cacheable &&
                         ((state == MISS_AR) || (state == MISS_R));
`endif
`endif

endmodule
