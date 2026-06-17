// On-chip memory module for synthesis (YOSYS mode)
// 256 x 32-bit = 1KB per instance
module OnChipMem #(
    parameter ADDR_WIDTH = 8,
    parameter DATA_WIDTH = 32
)(
    input                       clk,
    // Read port (combinational)
    input  [ADDR_WIDTH-1:0]     raddr,
    output reg [DATA_WIDTH-1:0] rdata,
    // Write port (clocked, with byte mask)
    input                       wen,
    input  [ADDR_WIDTH-1:0]     waddr,
    input  [DATA_WIDTH-1:0]     wdata,
    input  [DATA_WIDTH/8-1:0]   wmask
);

    reg [DATA_WIDTH-1:0] mem [0:(1<<ADDR_WIDTH)-1];

    // Write with byte-level mask
    integer i;
    always @(posedge clk) begin
        if (wen)
            for (i = 0; i < DATA_WIDTH/8; i = i + 1)
                if (wmask[i])
                    mem[waddr][i*8 +: 8] <= wdata[i*8 +: 8];
    end

    // Combinational read
    always @(*) begin
        rdata = mem[raddr];
    end

endmodule
