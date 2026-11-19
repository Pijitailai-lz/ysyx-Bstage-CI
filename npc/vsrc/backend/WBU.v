`include "NPC_defines.v"

module ysyx_25110284_WBU (
  input        clk,
  input        rst,
  input [4:0]  rd,
  input inst_decode_bundle_t idu_bundle,  // 译码信号捆

  input [31:0] CSR_alu_result,
  input [31:0] mtvec_data,
  input [31:0] mepc_data,
  input [31:0] alu_result,
  input [31:0] load_data,
  input [31:0] current_pc,
`ifndef YOSYS
  input [31:0] ebreak_code,
`endif

  output reg [31:0] next_pc,
  output reg [31:0] write_data,
  output[31:0] CSR_wdata,
  output        write_en,
  output        CSR_en
);
`ifndef YOSYS
  import "DPI-C" function void notify_ebreak(input int ebreak_code,input int pc);
`endif

  // 写回gpr数据选择
  always @(*) begin
  case (1'b1)
    (idu_bundle.is_jal || idu_bundle.is_jalr):
      write_data = current_pc + 4;

    idu_bundle.is_load:
      write_data = load_data;

    default:
      write_data = alu_result;
  endcase
  end

  // 写gpr使能
  assign write_en =(idu_bundle.is_add || idu_bundle.is_addi || idu_bundle.is_lui || idu_bundle.is_load || idu_bundle.is_jalr || idu_bundle.is_auipc || idu_bundle.is_jal || idu_bundle.is_sub||idu_bundle.is_sltiu||idu_bundle.is_sltu||idu_bundle.is_xor||idu_bundle.is_or||idu_bundle.is_srai||idu_bundle.is_andi||idu_bundle.is_sll||idu_bundle.is_and||idu_bundle.is_xori||idu_bundle.is_srli||idu_bundle.is_slli||idu_bundle.is_slt||idu_bundle.is_sra||idu_bundle.is_srl||idu_bundle.is_ori||idu_bundle.is_slti||idu_bundle.is_csrrs||idu_bundle.is_csrrw);

  // CSR写回
  always @(*) begin
    case (1'b1)
      idu_bundle.is_csrrs: CSR_wdata = CSR_alu_result;
      idu_bundle.is_csrrw: CSR_wdata = CSR_alu_result;
      default: CSR_wdata = 0;
    endcase
  end

  // CSR使能
  assign CSR_en = idu_bundle.is_csrrs || idu_bundle.is_csrrw;

  //pc选择
  always @(*) begin
  case (1'b1)
    idu_bundle.is_ebreak:
      next_pc = current_pc;

    (idu_bundle.is_jal || idu_bundle.is_beq || idu_bundle.is_bne || idu_bundle.is_bgeu || idu_bundle.is_blt || idu_bundle.is_bltu || idu_bundle.is_bge):
      next_pc = alu_result;

    idu_bundle.is_jalr:
      next_pc = alu_result & 32'hfffffffe;

    idu_bundle.is_ecall:
      next_pc = mtvec_data;

    idu_bundle.is_mret:
      next_pc = mepc_data;

    default:
      next_pc = current_pc + 4;
  endcase
  end

`ifndef YOSYS
  always @(posedge clk) begin
        if (idu_bundle.is_ebreak && !rst) begin
            notify_ebreak(ebreak_code,current_pc);
        end
    end
`endif


endmodule
