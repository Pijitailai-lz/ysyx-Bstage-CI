module keycode_to_ascii(
    input clk, rst,
    input [7:0] keycode,
    input key_valid,
    output reg [7:0] ascii,
    output reg ascii_valid
);
    // 扫描码到ASCII码的映射表（常用键）
    reg [7:0] rom [0:255];
    
    initial begin
        // 数字键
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

        // 字母键（大写）
        rom[8'h1C] = 8'h41;  // A
        rom[8'h32] = 8'h42;  // B
        rom[8'h21] = 8'h43;  // C
        rom[8'h23] = 8'h44;  // D
        rom[8'h24] = 8'h45;  // E
        rom[8'h2B] = 8'h46;  // F
        // 其他键可根据需要补充
    end
    
    // 同步转换逻辑
    always @(posedge clk) begin
        if (rst) begin       // 高电平复位
            ascii <= 8'd0;
            ascii_valid <= 1'b0;
        end else begin
            ascii_valid <= key_valid;  // 与键码有效信号同步
            if (key_valid) begin
                ascii <= rom[keycode];  // 查表转换
            end
        end
    end
endmodule
