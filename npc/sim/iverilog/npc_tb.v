`timescale 1ns/1ps

module tb;
  reg clock;
  reg reset;
  reg io_interrupt;

  reg io_master_awready;
  reg io_master_wready;
  reg io_master_bvalid;
  reg [1:0] io_master_bresp;
  reg [3:0] io_master_bid;
  reg io_master_arready;
  reg io_master_rvalid;
  reg [1:0] io_master_rresp;
  reg [31:0] io_master_rdata;
  reg io_master_rlast;
  reg [3:0] io_master_rid;

  integer cycles;
  localparam integer MAX_CYCLES = 20_000_000;

  ysyx_25110284 dut (
    .clock(clock),
    .reset(reset),
    .io_interrupt(io_interrupt),
    .io_master_awready(io_master_awready),
    .io_master_wready(io_master_wready),
    .io_master_bvalid(io_master_bvalid),
    .io_master_bresp(io_master_bresp),
    .io_master_bid(io_master_bid),
    .io_master_arready(io_master_arready),
    .io_master_rvalid(io_master_rvalid),
    .io_master_rresp(io_master_rresp),
    .io_master_rdata(io_master_rdata),
    .io_master_rlast(io_master_rlast),
    .io_master_rid(io_master_rid)
  );

  initial begin
    clock = 1'b0;
    reset = 1'b1;
    io_interrupt = 1'b0;
    io_master_awready = 1'b0;
    io_master_wready = 1'b0;
    io_master_bvalid = 1'b0;
    io_master_bresp = 2'b0;
    io_master_bid = 4'b0;
    io_master_arready = 1'b0;
    io_master_rvalid = 1'b0;
    io_master_rresp = 2'b0;
    io_master_rdata = 32'b0;
    io_master_rlast = 1'b0;
    io_master_rid = 4'b0;
    cycles = 0;

    if ($test$plusargs("WAVE")) begin
      $dumpfile("build/iverilog/npc.vcd");
      $dumpvars(0, tb);
    end

    repeat (20) @(posedge clock);
    reset = 1'b0;
  end

  always #0.5 clock = ~clock;

  always @(posedge clock) begin
    if (!reset) begin
      cycles = cycles + 1;
      if (dut.inst_valid && dut.illegal_inst) begin
        $fatal(1, "FAIL: illegal instruction pc=%08x inst=%08x",
               dut.pc, dut.inst);
      end
      if (dut.inst_valid && (dut.inst == 32'h0010_0073)) begin
        if (dut.ebreak_code == 32'b0) begin
          $display("HIT GOOD TRAP at pc=%08x, cycles=%0d",
                   dut.pc, cycles);
          $finish;
        end else begin
          $fatal(1, "HIT BAD TRAP code=%0d at pc=%08x",
                 dut.ebreak_code, dut.pc);
        end
      end
      if (cycles >= MAX_CYCLES) begin
        $fatal(1, "FAIL: timeout after %0d cycles, pc=%08x",
               cycles, dut.pc);
      end
    end
  end
endmodule
