`include "NPC_defines.v"

module LSU (
  input         clk,
  input         rst,
  input inst_decode_bundle_t idu_bundle,
  input         inst_valid,
  input  [31:0] alu_result,
  input  [31:0] rs2_data,
  // SimpleBus
  output [31:0] mem_addr,
  output        mem_ren,
  output        mem_wen,
  output reg [31:0] mem_wdata,
  output  [3:0] mem_wmask,
  output reg [31:0] load_data,
  output        lsu_stall
`ifdef YOSYS
  , input  [31:0] dmem_rdata
  , output [7:0]  dmem_addr
  , output        dmem_wen
  , output [31:0] dmem_wdata_out
  , output [3:0]  dmem_wmask
`endif
);

`ifndef YOSYS
  import "DPI-C" function int pmem_read_dpi(input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);
`endif

  // ==================== 地址 ====================
  reg  [31:0] rdata;
  reg  [3:0]  wmask;
  wire [31:0] addr;

  assign addr      = alu_result;
  assign mem_addr  = {alu_result[31:2], 2'b0};
  assign mem_ren   = idu_bundle.is_load;
  assign mem_wen   = idu_bundle.is_store;
  assign mem_wmask = wmask;

  // ==================== 加载数据提取 ====================
  always @(*) begin
    load_data = 32'b0;
    if (idu_bundle.is_load) begin
      if (idu_bundle.is_lbu) begin
        case (addr[1:0])
          2'b00: load_data = {24'b0, rdata[7:0]};
          2'b01: load_data = {24'b0, rdata[15:8]};
          2'b10: load_data = {24'b0, rdata[23:16]};
          2'b11: load_data = {24'b0, rdata[31:24]};
        endcase
      end else if (idu_bundle.is_lw) begin
        load_data = rdata;
      end else if (idu_bundle.is_lh) begin
        case (addr[1:0])
          2'b00: load_data = {{16{rdata[15]}}, rdata[15:0]};
          2'b10: load_data = {{16{rdata[31]}}, rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lhu) begin
        case (addr[1:0])
          2'b00: load_data = {{16{1'b0}}, rdata[15:0]};
          2'b10: load_data = {{16{1'b0}}, rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lb) begin
        case (addr[1:0])
          2'b00: load_data = {{24{rdata[7]}}, rdata[7:0]};
          2'b01: load_data = {{24{rdata[15]}}, rdata[15:8]};
          2'b10: load_data = {{24{rdata[23]}}, rdata[23:16]};
          2'b11: load_data = {{24{rdata[31]}}, rdata[31:24]};
        endcase
      end
    end
  end

  // ==================== 写数据 / 掩码 ====================
  always @(*) begin
    mem_wdata = 32'b0;
    wmask     = 4'b0000;
    if (idu_bundle.is_store) begin
      if (idu_bundle.is_sb) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0001; mem_wdata = rs2_data << 0;  end
          2'b01: begin wmask = 4'b0010; mem_wdata = rs2_data << 8;  end
          2'b10: begin wmask = 4'b0100; mem_wdata = rs2_data << 16; end
          2'b11: begin wmask = 4'b1000; mem_wdata = rs2_data << 24; end
        endcase
      end else if (idu_bundle.is_sw) begin
        wmask     = 4'b1111;
        mem_wdata = rs2_data;
      end else if (idu_bundle.is_sh) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0011; mem_wdata = rs2_data;  end
          2'b10: begin wmask = 4'b1100; mem_wdata = rs2_data << 16; end
          default: begin wmask = 4'b0000; mem_wdata = 32'b0;   end
        endcase
      end
    end
  end

`ifndef YOSYS
  // ==================== SimpleBus 状态机 + 访存 ====================
  localparam LSU_IDLE = 1'b0;
  localparam LSU_WAIT = 1'b1;

  reg        lsu_state;
  reg        lsu_reqValid, lsu_respValid;
  reg        lsu_reqValid_reg;
  reg [2:0]  lsu_delay_cnt;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      lsu_state         <= LSU_IDLE;
      rdata             <= 32'b0;
      lsu_reqValid      <= 1'b1;
      lsu_respValid     <= 1'b0;
      lsu_reqValid_reg  <= 1'b0;
      lsu_delay_cnt     <= 3'd0;
    end else begin
      if (lsu_state == LSU_IDLE) begin
        if (mem_ren & inst_valid) begin
          rdata             <= lsu_reqValid ? pmem_read_dpi(mem_addr) : 32'b0;
          lsu_reqValid      <= 1'b0;
          lsu_reqValid_reg  <= lsu_reqValid;
          lsu_delay_cnt     <= `NPC_MEM_DELAY;
          if (`NPC_MEM_DELAY == 3'd0)
            lsu_respValid   <= lsu_reqValid;
          lsu_state         <= LSU_WAIT;
        end else if (mem_wen & lsu_reqValid & inst_valid) begin
          pmem_write_dpi(mem_addr, mem_wdata, {4'b0, wmask});
          lsu_reqValid      <= 1'b0;
          lsu_reqValid_reg  <= lsu_reqValid;
          lsu_delay_cnt     <= `NPC_MEM_DELAY;
          if (`NPC_MEM_DELAY == 3'd0)
            lsu_respValid   <= lsu_reqValid;
          lsu_state         <= LSU_WAIT;
        end else begin
          lsu_state <= lsu_state;
        end
      end
      else if (lsu_state == LSU_WAIT)begin
        if (lsu_delay_cnt > 0) lsu_delay_cnt <= lsu_delay_cnt - 1;
        if (lsu_delay_cnt == 3'd0)
          lsu_respValid     <= lsu_reqValid_reg;
        if (lsu_respValid) begin
          rdata             <= 32'b0;
          lsu_reqValid      <= 1'b1;
          lsu_respValid     <= 1'b0;
          lsu_state         <= LSU_IDLE;
        end else begin
          lsu_state <= lsu_state;
        end
      end
      else begin
        lsu_state <= lsu_state;
      end
    end
  end

  assign lsu_stall = (lsu_state == LSU_IDLE) & mem_ren & inst_valid
                    | (lsu_state == LSU_WAIT) & ~lsu_respValid;

`else
  // ==================== YOSYS 综合模式 ====================
  always @(*) begin
    rdata = dmem_rdata;
  end

  assign lsu_stall      = 1'b0;
  assign dmem_addr      = mem_addr[9:2];
  assign dmem_wen       = mem_wen;
  assign dmem_wdata_out = mem_wdata;
  assign dmem_wmask     = wmask;
`endif

endmodule
