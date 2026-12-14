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

  // 直接映射，两行各 16B。用 {行号, 行内字索引} 访问 8 个 32 位字。
  reg [31:0] line_data [0:7];
  reg [26:0] line_tag [0:1];  // 填充期间同时保存 AXI 读地址的高位
  reg [1:0]  line_valid;

  // fill_：已接收的填充或旁路事务，不再依赖当前 req_addr。
  localparam [1:0] IDLE = 2'd0;
  localparam [1:0] ADDR = 2'd1;
  localparam [1:0] DATA = 2'd2;
  localparam [1:0] RESP = 2'd3;

  reg [1:0] fill_state;
  reg       fill_cacheable;
  reg       fill_use_burst;
  reg       fill_line_index;      // 本次填充或旁路占用的行
  reg [1:0] fill_word_index;      // 当前 AXI 传输的字
  reg [1:0] fill_req_word_index;  // 原始请求选中的字
  reg       fill_error;
  reg       fill_cancelled;

  // req_：IFU 当前请求的地址译码、命中判断和握手。
  wire [26:0] req_tag;
  wire        req_line_index;
  wire [1:0]  req_word_index;
  wire        req_cacheable;
  wire        req_use_burst;
  wire        req_hit;
  wire        req_ready;
  wire        req_fire;

  assign req_tag        = req_addr[31:5];
  assign req_line_index = req_addr[4];
  assign req_word_index = req_addr[3:2];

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

  // 当前地址区域是否支持用一条 AXI burst 读取四个字。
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

  // 查找和填充共用同一个 tag 读口。事务开始后只使用锁存的行号。
  wire line_index = (fill_state == IDLE) ? req_line_index : fill_line_index;
  wire [26:0] selected_tag = line_tag[line_index];
  assign req_hit = req_cacheable && line_valid[line_index] && (selected_tag == req_tag);

  // 空闲时可先接收未命中请求。命中时需要 IFU 在同一拍接收结果。
  wire flush = cancel || fence_icache_flush;
  assign req_ready = (fill_state == IDLE) && (!req_hit || resp_ready);
  assign req_fire  = req_valid && req_ready && !flush;
  wire fill_start = req_fire && !req_hit;

  // resp_：命中时当拍返回，填充或旁路结果保持到 IFU 接收。
  wire resp_hit_fire = req_fire && req_hit;

  // 取消时收完已发出的 AXI 事务，非 burst 不再发起后续单字读取。
  wire beat_fire = (fill_state == DATA) && axi_s2m.rvalid;
  wire discard_fill = flush || fill_cancelled;
  wire last_word = (fill_word_index == 2'd3);
  wire fill_done = fill_use_burst ? axi_s2m.rlast :
                   (!fill_cacheable || last_word && !discard_fill);
  // 最后一拍直接送 IF，遇到背压才进入 RESP。
  wire forward_fill = beat_fire && fill_done && !discard_fill;
  wire resp_fill_valid = (fill_state == RESP && !flush) || forward_fill;
  wire [1:0] resp_word_index = (fill_state == IDLE) ? req_word_index : fill_req_word_index;
  // 本拍返回的字尚未写入 line_data，之前收到的字仍从缓存行读取。
  wire forward_word = forward_fill && (fill_req_word_index == fill_word_index);
  // burst 的 RLAST 必须在第四拍，防止未填完整的行被标为有效。
  wire fill_failed = fill_error || axi_s2m.rresp[1] ||
                     (fill_use_burst && (axi_s2m.rlast != last_word));

  assign resp_valid = resp_fill_valid || resp_hit_fire;
  assign resp_inst = forward_word ? axi_s2m.rdata : line_data[{line_index, resp_word_index}];
  assign resp_error = forward_fill ? fill_failed : (fill_state == RESP && fill_error);

  // 整行从 16B 边界开始读，按区域选择一次四拍 burst 或四次单字读取。
  always @(*) begin
    axi_m2s = '0;
    axi_m2s.arvalid = (fill_state == ADDR);
    axi_m2s.araddr = {selected_tag, fill_line_index, fill_word_index, 2'b00};
    axi_m2s.arlen = fill_use_burst ? 8'd3 : 8'd0;
    axi_m2s.arsize = 3'b010;    // 4B
    axi_m2s.arburst = 2'b01;    // INCR：地址依次增加 4
    axi_m2s.rready = (fill_state == DATA);
  end

  // tag 和数据不复位，只有整行填充成功后才允许命中。
  always @(posedge clk) begin
    if (fill_start)
      line_tag[req_line_index] <= req_tag;
    if (beat_fire)
      line_data[{fill_line_index, fill_word_index}] <= axi_s2m.rdata;
  end

  // 主状态机
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      fill_state          <= IDLE;
      fill_cacheable      <= 1'b0;
      fill_use_burst      <= 1'b0;
      fill_line_index     <= 1'b0;
      fill_word_index     <= 2'd0;
      fill_req_word_index <= 2'd0;
      fill_error          <= 1'b0;
      fill_cancelled      <= 1'b0;
      line_valid          <= 2'b00;
    end else begin
      // fence.i 使 cache 全部失效；已经开始的 AXI 填充仍需正常收尾。
      if (fence_icache_flush)
        line_valid <= 2'b00;

      if (flush && (fill_state == ADDR || fill_state == DATA))
        fill_cancelled <= 1'b1;

      case (fill_state)
        IDLE: begin
          if (fill_start) begin
            fill_cancelled <= 1'b0;
            fill_line_index <= req_line_index;
            line_valid[req_line_index] <= 1'b0;
            // 保存请求属性，决定是否填充整行、是否使用 AXI burst。
            fill_cacheable <= req_cacheable;
            fill_use_burst <= req_use_burst;
            // 旁路只读请求指定的字，使用同一组寄存器暂存，但不置 valid。
            fill_word_index     <= req_cacheable ? 2'd0 : req_word_index;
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
          if (beat_fire) begin
            fill_error <= fill_failed;
            if (fill_done) begin
              if (discard_fill) begin
                fill_cancelled <= 1'b0;
                fill_state <= IDLE;
              end else begin
                if (fill_cacheable && !fill_failed)
                  line_valid[fill_line_index] <= 1'b1;
                fill_state <= resp_ready ? IDLE : RESP;
              end
            end else begin
              fill_word_index <= fill_word_index + 2'd1;
              // 非 burst 每个字发送一次 AR，burst 留在 DATA 等待下一拍。
              if (!fill_use_burst)
                fill_state <= ADDR;
            end
          end
        end

        RESP: begin
          if (resp_ready || flush) begin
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
