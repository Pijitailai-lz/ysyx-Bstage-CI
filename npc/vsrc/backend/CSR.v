`include "NPC_defines.v"

module ysyx_25110284_CSR (
    input clk,
    input rst,

    // EX 级读取 CSR。
    input        ex_valid,
    input [11:0] ex_addr,
    output reg [31:0] rdata,

    // WB 级提交 CSR 写入和 ecall 状态。
    input        wb_valid,
    input [31:0] wb_pc,
    input [11:0] wb_addr,
    input        wb_en,
    input [31:0] wb_wdata,
    input inst_decode_bundle_t wb_bundle,

    output [31:0] mtvec_data,
    output [31:0] mepc_data
);
    reg [63:0] mcycle_counter;
    reg [31:0] mstatus;
    reg [31:0] mtvec;
    reg [31:0] mepc;
    reg [31:0] mcause;
    wire [31:0] mvendorid = 32'h79737978;
    wire [31:0] marchid   = 32'h17F270C;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            mcycle_counter <= 64'b0;
        end else if (wb_en && (wb_addr == 12'hB00)) begin
            mcycle_counter[31:0] <= wb_wdata;
        end else if (wb_en && (wb_addr == 12'hB80)) begin
            mcycle_counter[63:32] <= wb_wdata;
        end else begin
            mcycle_counter <= mcycle_counter + 1;
        end
    end

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            mstatus <= 32'h1800;
            mtvec   <= 32'h0;
            mepc    <= 32'h0;
            mcause  <= 32'h0;
        end else if (wb_valid && wb_bundle.is_ecall) begin
            mepc   <= wb_pc;
            mcause <= 32'd11;
        end else if (wb_valid && wb_en) begin
            case (wb_addr)
                12'h300: mstatus <= wb_wdata;
                12'h305: mtvec   <= wb_wdata;
                12'h341: mepc    <= wb_wdata;
                12'h342: mcause  <= wb_wdata;
                default: ;
            endcase
        end
    end

    always @(*) begin
        rdata = 32'b0;
        if (ex_valid) begin
            case (ex_addr)
                12'hB00: rdata = mcycle_counter[31:0];
                12'hB80: rdata = mcycle_counter[63:32];
                12'hF11: rdata = mvendorid;
                12'hF12: rdata = marchid;
                12'h300: rdata = mstatus;
                12'h305: rdata = mtvec;
                12'h341: rdata = mepc;
                12'h342: rdata = mcause;
                default: rdata = 32'b0;
            endcase
        end
    end

    assign mtvec_data = mtvec;
    assign mepc_data = mepc;
endmodule
