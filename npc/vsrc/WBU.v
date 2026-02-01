//WBU(WriteBack Unit): 将数据写入寄存器, 并更新PC
module WBU (
  input        clk,
  input        rst,
  input [4:0]  rd,

  input        is_add,
  input        is_addi,
  input        is_lui,
  input        is_load,
  input        is_jalr,
  input        is_ebreak,
  input        is_auipc,
  input        is_jal,
  input        is_sub,
  input        is_sltiu,
  input        is_beq,
  input        is_bne,
  input        is_bgeu,
  input        is_sltu,
  input        is_xor,
  input        is_or,
  input        is_srai,
  input        is_andi,
  input        is_sll,
  input        is_and,
  input        is_xori,
  input        is_srli,
  input        is_slli,
  input        is_blt,
  input        is_bltu,
  input        is_bge,
  input        is_slt,
  input        is_sra,
  input        is_srl,
  input        is_ori,
  input        is_slti,
  input        is_csrrs,
  input        is_csrrw,
  input        is_ecall,
  input        is_mret,

  input [31:0] CSR_alu_result,
  input [31:0] mtvec_data,
  input [31:0] mepc_data,
  input [31:0] alu_result,
  input [31:0] load_data,
  input [31:0] current_pc,
  input [31:0] ebreak_code,

  output reg [31:0] next_pc,
  output reg [31:0] write_data,
  output[31:0] CSR_wdata,
  output        write_en,
  output        CSR_en
);
  import "DPI-C" function void notify_ebreak(input int ebreak_code,input int pc);

  // 写回gpr数据选择
  always @(*) begin
  case (1'b1)
    (is_jal || is_jalr): 
      write_data = current_pc + 4;
      
    is_load:
      write_data = load_data; 
      
    default:
      write_data = alu_result;
  endcase
  end

  // 写gpr使能
  assign write_en =!is_ebreak &&(rd != 5'd0) &&
       (is_add || is_addi || is_lui || is_load || is_jalr || is_auipc || is_jal || is_sub||is_sltiu||is_sltu||is_xor||is_or||is_srai||is_andi||is_sll||is_and||is_xori||is_srli||is_slli||is_slt||is_sra||is_srl||is_ori||is_slti||is_csrrs||is_csrrw);

  // CSR写回
  always @(*) begin
    case (1)
      is_csrrs: CSR_wdata = CSR_alu_result;
      is_csrrw: CSR_wdata = CSR_alu_result;
      default: CSR_wdata = 0;
    endcase
  end
 
  // CSR使能
  assign CSR_en = is_csrrs || is_csrrw;

  //pc选择
  always @(*) begin
  case (1'b1)
    is_ebreak: 
      next_pc = current_pc;

    (is_jal || is_beq || is_bne || is_bgeu || is_blt || is_bltu || is_bge):
      next_pc = alu_result;
      
    is_jalr:   
      next_pc = alu_result & 32'hfffffffe;

    is_ecall:
      next_pc = mtvec_data;
    
    is_mret:
      next_pc = mepc_data;

    default:   
      next_pc = current_pc + 4;
  endcase
  end

  always @(posedge clk) begin
        if (is_ebreak && !rst) begin 
            notify_ebreak(ebreak_code,current_pc);
        end
    end


endmodule
