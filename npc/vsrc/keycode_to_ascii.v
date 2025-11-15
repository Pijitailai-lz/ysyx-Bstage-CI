// 键码转ASCII模块
module keycode_to_ascii(
    input clk, rst,
    input [7:0] keycode,
    input key_valid,
    output reg [7:0] ascii,
    output reg ascii_valid
);
    // 定义一个256项的ROM，用于键码到ASCII码的查找表
    reg [7:0] rom [0:255];
    
    // 初始化键码到ASCII码的映射表
    initial begin
        rom[8'h16] = 8'h30;  // 0
        rom[8'h1E] = 8'h31;  // 1
        rom[8'h26] = 8'h32;  // 2
        rom[8'h25] = 8'h33;  // 3
        rom[8'h2E] = 8'h34;  // 4
        rom[8'h36] = 8'h35;  // 5
        rom[8'h3D] = 8'h36;  // 6
        rom[8'h3E] = 8'h37;  // 7
        rom[8'h46] = 8'h38;  // 8
        rom[8'h45] = 8'h39;  // 9

        rom[8'h1C] = 8'h41;  // A键
        rom[8'h32] = 8'h42;  // B键    
        rom[8'h21] = 8'h43;  // C键
        rom[8'h23] = 8'h44;  // D键
        rom[8'h24] = 8'h45;  // E键
        rom[8'h2B] = 8'h46;  // F键
    end
    
    always @(posedge clk) begin
        if (rst) begin       
            ascii <= 8'd0;
            ascii_valid <= 1'b0;
        end else begin
            ascii_valid <= key_valid;  
            if (key_valid) begin
                ascii <= rom[keycode];  // 通过查找表将键码转换为ASCII码
            end
        end
    end
endmodule