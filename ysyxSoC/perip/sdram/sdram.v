module sdram_chip(
  input        clk,
  input        cke,
  input        cs,
  input        ras,
  input        cas,
  input        we,
  input [12:0] a,
  input [ 1:0] ba,
  input [ 1:0] dqm,
  inout [15:0] dq
);

  localparam COL_BITS  = 9;
  localparam ROW_BITS  = 13;
  localparam BANK_BITS = 2;
  localparam BANK_NUM  = 4;
  localparam COL_NUM   = 512;
  localparam [COL_BITS-1:0] COL_LAST = 9'd511;
  localparam MEM_WORDS = 1 << (BANK_BITS + ROW_BITS + COL_BITS); //16M 个存储单元。每个单元 16 位，容量为：16777216 × 2 Byte = 32 MiB

  localparam [2:0] CMD_LOAD_MODE    = 3'b000;
  localparam [2:0] CMD_REFRESH      = 3'b001;
  localparam [2:0] CMD_PRECHARGE    = 3'b010;
  localparam [2:0] CMD_ACTIVE       = 3'b011;
  localparam [2:0] CMD_WRITE        = 3'b100;
  localparam [2:0] CMD_READ         = 3'b101;
  localparam [2:0] CMD_BURST_TERM   = 3'b110;
  localparam [2:0] CMD_NOP          = 3'b111;

  reg [15:0] mem [0:MEM_WORDS-1];

  reg [ROW_BITS-1:0] active_row [0:BANK_NUM-1];
  reg [BANK_NUM-1:0] row_open;

  reg [9:0] burst_length;
  reg [2:0] cas_latency;
  reg       write_burst;
  reg       configured;

  reg [BANK_BITS-1:0] read_bank;
  reg [ROW_BITS-1:0]  read_row;
  reg [COL_BITS-1:0]  read_col;
  reg [9:0]           read_left;
  reg [3:0]           read_delay;
  reg [15:0]          read_data;
  reg                 read_drive;

  reg [BANK_BITS-1:0] write_bank;
  reg [ROW_BITS-1:0]  write_row;
  reg [COL_BITS-1:0]  write_col;
  reg [9:0]           write_left;

  wire [2:0] command = {ras, cas, we};

  wire [BANK_BITS+ROW_BITS+COL_BITS-1:0] read_index =
      {read_bank, read_row, read_col};
  wire [BANK_BITS+ROW_BITS+COL_BITS-1:0] write_index =
      {write_bank, write_row, write_col};

  wire [COL_BITS-1:0] read_col_next =
      (read_col == COL_LAST) ? {COL_BITS{1'b0}} : read_col + 1'b1;
  wire [COL_BITS-1:0] write_col_next =
      (write_col == COL_LAST) ? {COL_BITS{1'b0}} : write_col + 1'b1;
  wire [COL_BITS-1:0] write_cmd_col_next =
      (a[COL_BITS-1:0] == COL_LAST) ?
      {COL_BITS{1'b0}} : a[COL_BITS-1:0] + 1'b1;

  wire [15:0] read_dq = {
    dqm[1] ? 8'bz : read_data[15:8],
    dqm[0] ? 8'bz : read_data[7:0]
  };

  function [9:0] decode_burst_length;
    input [2:0] mode;
    begin
      case (mode)
        3'd0: decode_burst_length = 10'd1;
        3'd1: decode_burst_length = 10'd2;
        3'd2: decode_burst_length = 10'd4;
        3'd3: decode_burst_length = 10'd8;
        3'd7: decode_burst_length = 10'd512;
        default: decode_burst_length = 10'd1;
      endcase
    end
  endfunction

  assign dq = read_drive ? read_dq : 16'bz;

  integer i;
  initial begin
    for (i = 0; i < BANK_NUM; i = i + 1)
      active_row[i] = {ROW_BITS{1'b0}};

    row_open     = {BANK_NUM{1'b0}};
    burst_length = 10'd1;
    cas_latency  = 3'd0;
    write_burst  = 1'b0;
    configured   = 1'b0;

    read_bank  = {BANK_BITS{1'b0}};
    read_row   = {ROW_BITS{1'b0}};
    read_col   = {COL_BITS{1'b0}};
    read_left  = 10'd0;
    read_delay = 4'd0;
    read_data  = 16'd0;
    read_drive = 1'b0;

    write_bank = {BANK_BITS{1'b0}};
    write_row  = {ROW_BITS{1'b0}};
    write_col  = {COL_BITS{1'b0}};
    write_left = 10'd0;
  end

  always @(posedge clk) begin
    read_drive <= 1'b0;

    if (!cke) begin
      read_left  <= 10'd0;
      write_left <= 10'd0;
    end else begin
      // 命令只在片选有效时译码；NOP 期间读写突发仍继续。
      if (!cs) begin
        case (command)
          CMD_ACTIVE: begin
            if (!configured)
              $fatal(1, "sdram: ACTIVE before LOAD MODE");
            else begin
              active_row[ba] <= a[ROW_BITS-1:0];
              row_open[ba]   <= 1'b1;
            end
          end

          CMD_READ: begin
            if (!configured)
              $fatal(1, "sdram: READ before LOAD MODE");
            else if (!row_open[ba])
              $fatal(1, "sdram: READ without ACTIVE, bank %0d", ba);
            else begin
              read_bank  <= ba;
              read_row   <= active_row[ba];
              read_col   <= a[COL_BITS-1:0];
              read_left  <= burst_length;
              read_delay <= (cas_latency > 2) ? cas_latency - 2 : 4'b0;
            end
          end

          CMD_WRITE: begin
            if (!configured)
              $fatal(1, "sdram: WRITE before LOAD MODE");
            else if (!row_open[ba])
              $fatal(1, "sdram: WRITE without ACTIVE, bank %0d", ba);
            else begin
              write_bank <= ba;
              write_row  <= active_row[ba];
              write_col  <= a[COL_BITS-1:0];
              write_left <= write_burst ? burst_length - 1'b1 : 10'd0;

              mem[{ba, active_row[ba], a[COL_BITS-1:0]}] <= {
                dqm[1] ? mem[{ba, active_row[ba], a[COL_BITS-1:0]}][15:8] :
                         dq[15:8],
                dqm[0] ? mem[{ba, active_row[ba], a[COL_BITS-1:0]}][7:0] :
                         dq[7:0]
              };

              write_col <= write_cmd_col_next;
            end
          end

          CMD_BURST_TERM: begin
            read_left  <= 10'd0;
            write_left <= 10'd0;
          end

          CMD_LOAD_MODE: begin
            burst_length <= decode_burst_length(a[2:0]);
            cas_latency  <= a[6:4];
            write_burst  <= ~a[9];
            configured   <= 1'b1;
          end

          CMD_PRECHARGE, CMD_REFRESH, CMD_NOP: begin
            // 仿真中不模拟电气时序，PRECHARGE 和 AUTO REFRESH 按 NOP 处理。
          end

          default: begin
          end
        endcase
      end

      // 写突发后续数据与命令同时出现在 NOP 周期。
      if (write_left != 0) begin
        mem[write_index] <= {
          dqm[1] ? mem[write_index][15:8] : dq[15:8],
          dqm[0] ? mem[write_index][7:0]  : dq[7:0]
        };

        write_col  <= write_col_next;
        write_left <= write_left - 1'b1;
      end

      // 到达 CAS Latency 后，每个时钟输出一个半字。
      if (read_left != 0) begin
        if (read_delay != 0) begin
          read_delay <= read_delay - 1'b1;
        end else begin
          read_data  <= mem[read_index];
          read_drive <= 1'b1;
          read_col   <= read_col_next;
          read_left  <= read_left - 1'b1;
        end
      end
    end
  end

endmodule

module sdram(
  input        clk,
  input        cke,
  input [ 1:0] cs,
  input        ras,
  input        cas,
  input        we,
  input [12:0] a,
  input [ 1:0] ba,
  input [ 3:0] dqm,
  inout [31:0] dq
);

  sdram_chip rank0_low(
    .clk(clk),
    .cke(cke),
    .cs(cs[0]),
    .ras(ras),
    .cas(cas),
    .we(we),
    .a(a),
    .ba(ba),
    .dqm(dqm[1:0]),
    .dq(dq[15:0])
  );

  sdram_chip rank0_high(
    .clk(clk),
    .cke(cke),
    .cs(cs[0]),
    .ras(ras),
    .cas(cas),
    .we(we),
    .a(a),
    .ba(ba),
    .dqm(dqm[3:2]),
    .dq(dq[31:16])
  );

  sdram_chip rank1_low(
    .clk(clk),
    .cke(cke),
    .cs(cs[1]),
    .ras(ras),
    .cas(cas),
    .we(we),
    .a(a),
    .ba(ba),
    .dqm(dqm[1:0]),
    .dq(dq[15:0])
  );

  sdram_chip rank1_high(
    .clk(clk),
    .cke(cke),
    .cs(cs[1]),
    .ras(ras),
    .cas(cas),
    .we(we),
    .a(a),
    .ba(ba),
    .dqm(dqm[3:2]),
    .dq(dq[31:16])
  );

endmodule
