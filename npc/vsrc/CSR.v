module CSR (
    input clk,
    input rst,
    input [31:0] pc,
    input [11:0] addr,
    input        en,
    input [31:0] wdata,
    input        is_ecall,
    output [31:0] rdata,
    output [31:0] mtvec_data,
    output [31:0] mepc_data
);
    reg [63:0] mcycle_counter;
    reg [31:0] mstatus;
    reg [31:0] mtvec;
    reg [31:0] mepc;
    reg [31:0] mcause;
    wire [31:0] mvendorid = 32'h79737978;
    wire [31:0] marchid   = 32'h17F279C;

    always @(posedge clk) begin
        if (rst) begin
            mcycle_counter <= 64'b0;
        end else if (en && (addr == 12'hB00)) begin
            mcycle_counter[31:0] <= wdata;
        end else if (en && (addr == 12'hB80)) begin
            mcycle_counter[63:32] <= wdata;
        end else begin
            mcycle_counter <= mcycle_counter + 1;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            mstatus <= 32'h1800;
            mtvec   <= 32'h0;
            mepc    <= 32'h0;
            mcause  <= 32'h0;
        end else begin
            if (is_ecall) begin
                mepc   <= pc;
                mcause <= 32'd11;
            end 
            else if (en) begin
                case (addr)
                    12'h300: mstatus <= wdata;
                    12'h305: mtvec   <= wdata;
                    12'h341: mepc    <= wdata;
                    12'h342: mcause  <= wdata;
                    default: ;
                endcase
            end
        end
    end



    assign rdata = (addr == 12'hB00) ? mcycle_counter[31:0]  :
                   (addr == 12'hB80) ? mcycle_counter[63:32] :
                   (addr == 12'hF11) ? mvendorid             :
                   (addr == 12'hF12) ? marchid               :
                   (addr == 12'h300) ? mstatus :
                   (addr == 12'h305) ? mtvec   :
                   (addr == 12'h341) ? mepc    :
                   (addr == 12'h342) ? mcause  :
                   32'b0;

    assign mtvec_data = mtvec;
    assign mepc_data = mepc;
endmodule

