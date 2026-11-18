module axi4_delayer #(
  parameter integer CPU_FREQ_MHZ    = 400,
  parameter integer DEVICE_FREQ_MHZ = 100,
  parameter integer SCALE_SHIFT     = 8
) (
  input         clock,
  input         reset,

  output        in_arready,
  input         in_arvalid,
  input  [3:0]  in_arid,
  input  [31:0] in_araddr,
  input  [7:0]  in_arlen,
  input  [2:0]  in_arsize,
  input  [1:0]  in_arburst,
  input         in_rready,
  output        in_rvalid,
  output [3:0]  in_rid,
  output [31:0] in_rdata,
  output [1:0]  in_rresp,
  output        in_rlast,
  output        in_awready,
  input         in_awvalid,
  input  [3:0]  in_awid,
  input  [31:0] in_awaddr,
  input  [7:0]  in_awlen,
  input  [2:0]  in_awsize,
  input  [1:0]  in_awburst,
  output        in_wready,
  input         in_wvalid,
  input  [31:0] in_wdata,
  input  [3:0]  in_wstrb,
  input         in_wlast,
                in_bready,
  output        in_bvalid,
  output [3:0]  in_bid,
  output [1:0]  in_bresp,

  input         out_arready,
  output        out_arvalid,
  output [3:0]  out_arid,
  output [31:0] out_araddr,
  output [7:0]  out_arlen,
  output [2:0]  out_arsize,
  output [1:0]  out_arburst,
  output        out_rready,
  input         out_rvalid,
  input  [3:0]  out_rid,
  input  [31:0] out_rdata,
  input  [1:0]  out_rresp,
  input         out_rlast,
  input         out_awready,
  output        out_awvalid,
  output [3:0]  out_awid,
  output [31:0] out_awaddr,
  output [7:0]  out_awlen,
  output [2:0]  out_awsize,
  output [1:0]  out_awburst,
  input         out_wready,
  output        out_wvalid,
  output [31:0] out_wdata,
  output [3:0]  out_wstrb,
  output        out_wlast,
                out_bready,
  input         out_bvalid,
  input  [3:0]  out_bid,
  input  [1:0]  out_bresp
);

  localparam integer SCALE = (1 << SCALE_SHIFT);
  localparam integer RATIO_Q =
      (CPU_FREQ_MHZ * SCALE + DEVICE_FREQ_MHZ / 2) / DEVICE_FREQ_MHZ;

  localparam integer BURST_DEPTH = 8;
  localparam [3:0] BURST_DEPTH_COUNT = 4'd8;

  // 读事务的起点是 in_arvalid 第一次有效的周期，而不是 AR 握手完成的周期。
  // read_age_q 是实际经过的周期数，read_virtual_q 是按 r 拉伸后的定点时间。
  reg        read_active;
  reg        ar_handshaken;
  reg [31:0] read_age_q;
  reg [31:0] read_virtual_q;

  // 缓存整笔读突发的响应，避免延迟上游 R 通道时反过来阻塞设备突发。
  reg [31:0] r_fifo_data [0:BURST_DEPTH-1];
  reg  [3:0] r_fifo_id   [0:BURST_DEPTH-1];
  reg  [1:0] r_fifo_resp [0:BURST_DEPTH-1];
  reg        r_fifo_last [0:BURST_DEPTH-1];
  reg [31:0] r_fifo_deadline [0:BURST_DEPTH-1];
  reg  [2:0] r_head;
  reg  [2:0] r_tail;
  reg  [3:0] r_count;

  // 写事务使用独立的周期计数器和 B 响应缓存。
  reg        write_active;
  reg        write_b_pending;
  reg [31:0] write_age_q;
  reg [31:0] write_virtual_q;
  reg [31:0] write_b_deadline;
  reg  [3:0] write_b_id;
  reg  [1:0] write_b_resp;

  wire [31:0] read_deadline_now =
      (read_virtual_q + SCALE - 1) >> SCALE_SHIFT;
  wire [31:0] write_deadline_now =
      (write_virtual_q + SCALE - 1) >> SCALE_SHIFT;

  wire read_start = !read_active && in_arvalid;
  wire write_start =
      !write_active && (in_awvalid || in_wvalid);

  wire ar_fire = in_arvalid && in_arready;

  wire r_fifo_full = (r_count == BURST_DEPTH_COUNT);
  wire r_fifo_empty = (r_count == 4'd0);
  wire r_fifo_visible =
      !r_fifo_empty &&
      (read_age_q >= r_fifo_deadline[r_head]);
  wire r_push = out_rvalid && out_rready;
  wire r_pop = in_rvalid && in_rready;
  wire read_done = r_pop && r_fifo_last[r_head];

  wire b_push = out_bvalid && out_bready;
  wire b_visible =
      write_b_pending &&
      (write_age_q >= write_b_deadline);
  wire b_pop = in_bvalid && in_bready;

  // AR：请求原始地送给设备。事务开始后不再接收第二笔 AR，
  // 当前 NPC 只有一个 outstanding read，这个限制足够使用。
  assign out_arvalid = in_arvalid && !ar_handshaken;
  assign in_arready  = out_arready && !ar_handshaken;
  assign out_arid = in_arid;
  assign out_araddr = in_araddr;
  assign out_arlen = in_arlen;
  assign out_arsize = in_arsize;
  assign out_arburst = in_arburst;

  // R：先从设备接收并缓存，等到达该拍的校准时刻后再送给上游。
  assign out_rready = read_active && !r_fifo_full;
  assign in_rvalid = r_fifo_visible;
  assign in_rid = r_fifo_empty ? 4'b0 : r_fifo_id[r_head];
  assign in_rdata = r_fifo_empty ? 32'b0 : r_fifo_data[r_head];
  assign in_rresp = r_fifo_empty ? 2'b0 : r_fifo_resp[r_head];
  assign in_rlast = !r_fifo_empty && r_fifo_last[r_head];

  // AW/W：当前 LSU 只发送单拍写。AW、W 的等待时间会自然体现在 B 的到达时刻，
  // 再用 write_age_q 统一校准最终写响应。
  assign in_awready = out_awready;
  assign out_awvalid = in_awvalid;
  assign out_awid = in_awid;
  assign out_awaddr = in_awaddr;
  assign out_awlen = in_awlen;
  assign out_awsize = in_awsize;
  assign out_awburst = in_awburst;
  assign in_wready = out_wready;
  assign out_wvalid = in_wvalid;
  assign out_wdata = in_wdata;
  assign out_wstrb = in_wstrb;
  assign out_wlast = in_wlast;

  // B：先接收设备的写响应，再在校准后的时刻交给上游。
  assign out_bready = write_active && !write_b_pending;
  assign in_bvalid = b_visible;
  assign in_bid = write_b_pending ? write_b_id : 4'b0;
  assign in_bresp = write_b_pending ? write_b_resp : 2'b0;

  always @(posedge clock) begin
    if (reset) begin
      read_active       <= 1'b0;
      ar_handshaken     <= 1'b0;
      read_age_q        <= 32'd0;
      read_virtual_q    <= 32'd0;
      r_head            <= 3'd0;
      r_tail            <= 3'd0;
      r_count           <= 4'd0;
      write_active      <= 1'b0;
      write_b_pending   <= 1'b0;
      write_age_q       <= 32'd0;
      write_virtual_q   <= 32'd0;
      write_b_deadline  <= 32'd0;
      write_b_id        <= 4'd0;
      write_b_resp      <= 2'd0;
    end else begin
      // 读事务时间：从 ARVALID 首次有效开始，每周期增加 r 个设备周期。
      if (read_start) begin
        read_active    <= 1'b1;
        read_age_q     <= 32'd1;
        read_virtual_q <= RATIO_Q;
      end else if (read_active) begin
        read_age_q     <= read_age_q + 32'd1;
        read_virtual_q <= read_virtual_q + RATIO_Q;
      end else begin
        read_age_q     <= 32'd0;
        read_virtual_q <= 32'd0;
      end

      if (ar_fire)
        ar_handshaken <= 1'b1;

      if (r_push) begin
        r_fifo_data[r_tail] <= out_rdata;
        r_fifo_id[r_tail] <= out_rid;
        r_fifo_resp[r_tail] <= out_rresp;
        r_fifo_last[r_tail] <= out_rlast;
        r_fifo_deadline[r_tail] <= read_deadline_now;
        r_tail <= r_tail + 3'd1;
      end

      if (r_pop)
        r_head <= r_head + 3'd1;

      case ({r_push, r_pop})
        2'b10: r_count <= r_count + 4'd1;
        2'b01: r_count <= r_count - 4'd1;
        default: r_count <= r_count;
      endcase

      if (read_done) begin
        read_active    <= 1'b0;
        ar_handshaken  <= 1'b0;
        read_age_q     <= 32'd0;
        read_virtual_q <= 32'd0;
      end

      // 写事务时间：从 AWVALID 或 WVALID 首次有效开始。
      if (write_start) begin
        write_active    <= 1'b1;
        write_age_q     <= 32'd1;
        write_virtual_q <= RATIO_Q;
      end else if (write_active) begin
        write_age_q     <= write_age_q + 32'd1;
        write_virtual_q <= write_virtual_q + RATIO_Q;
      end else begin
        write_age_q     <= 32'd0;
        write_virtual_q <= 32'd0;
      end

      if (b_push) begin
        write_b_pending  <= 1'b1;
        write_b_deadline <= write_deadline_now;
        write_b_id       <= out_bid;
        write_b_resp     <= out_bresp;
      end

      if (b_pop) begin
        write_b_pending <= 1'b0;
        write_active    <= 1'b0;
        write_age_q     <= 32'd0;
        write_virtual_q <= 32'd0;
      end
    end
  end

endmodule
