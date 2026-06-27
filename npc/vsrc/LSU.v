`include "NPC_defines.v"

module LSU (
  input clk, input rst,
  input inst_decode_bundle_t idu_bundle,
  input inst_valid,
  input [31:0] alu_result,
  input [31:0] rs2_data,
  output o_lsu_arvalid, input i_lsu_arready, output [31:0] o_lsu_araddr,
  input i_lsu_rvalid, output o_lsu_rready, input [31:0] i_lsu_rdata, input [1:0] i_lsu_rresp,
  output o_lsu_awvalid, input i_lsu_awready, output [31:0] o_lsu_awaddr,
  output o_lsu_wvalid, input i_lsu_wready, output [31:0] o_lsu_wdata, output [3:0] o_lsu_wstrb,
  input i_lsu_bvalid, output o_lsu_bready, input [1:0] i_lsu_bresp,
  output [31:0] mem_addr, output [31:0] mem_wdata,
  output mem_ren, output mem_wen, output [3:0] mem_wmask,
  output reg [31:0] load_data,
  output lsu_stall
);

  reg [3:0] wmask; reg [31:0] wdata;
  wire [31:0] addr;

  assign addr = alu_result;
  assign mem_addr = {alu_result[31:2], 2'b0};
  assign mem_ren = idu_bundle.is_load;
  assign mem_wen = idu_bundle.is_store;
  assign mem_wmask = wmask;
  assign mem_wdata = wdata;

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

  localparam LSU_IDLE   = 2'd0;
  localparam LSU_WAIT_R = 2'd1;
  localparam LSU_WAIT_B = 2'd2;
  localparam LSU_DONE   = 2'd3;

  reg [1:0] lsu_state;
  reg aw_done, w_done;

  wire is_load  = (lsu_state == LSU_IDLE) & inst_valid & idu_bundle.is_load;
  wire is_store = (lsu_state == LSU_IDLE) & inst_valid & idu_bundle.is_store;

  assign o_lsu_arvalid = is_load;
  assign o_lsu_awvalid = is_store & !aw_done;
  assign o_lsu_wvalid  = is_store & !w_done;
  assign o_lsu_araddr = mem_addr;
  assign o_lsu_awaddr = mem_addr;
  assign o_lsu_wdata = wdata;
  assign o_lsu_wstrb = wmask;
  assign o_lsu_rready = (lsu_state == LSU_WAIT_R);
  assign o_lsu_bready = (lsu_state == LSU_WAIT_B);

  wire lsu_ar_fire = o_lsu_arvalid & i_lsu_arready;
  wire lsu_aw_fire = o_lsu_awvalid & i_lsu_awready;
  wire lsu_w_fire  = o_lsu_wvalid  & i_lsu_wready;
  wire lsu_r_fire  = i_lsu_rvalid & o_lsu_rready;
  wire lsu_b_fire  = i_lsu_bvalid & o_lsu_bready;
  wire aw_done_next = aw_done | lsu_aw_fire;
  wire w_done_next  = w_done  | lsu_w_fire;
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
          if (is_load & lsu_ar_fire) begin
            lsu_state <= LSU_WAIT_R;
          end else if (is_store) begin
            aw_done <= aw_done_next;
            w_done <= w_done_next;
            if (store_done) begin
              aw_done <= 1'b0;
              w_done <= 1'b0;
              lsu_state <= LSU_WAIT_B;
            end
          end
        end
        LSU_WAIT_R: begin
          if (lsu_r_fire) begin
            lsu_state <= LSU_DONE;
          end
        end
        LSU_WAIT_B: begin
          if (lsu_b_fire) begin
            lsu_state <= LSU_DONE;
          end
        end
        LSU_DONE: begin
          lsu_state <= LSU_IDLE;
        end
        default: begin
          lsu_state <= LSU_IDLE;
          aw_done <= 1'b0;
          w_done <= 1'b0;
        end
      endcase
    end
  end

  assign lsu_stall = ((lsu_state == LSU_IDLE) & (idu_bundle.is_load | idu_bundle.is_store) & inst_valid)
                    | (lsu_state == LSU_WAIT_R)
                    | (lsu_state == LSU_WAIT_B);
endmodule
