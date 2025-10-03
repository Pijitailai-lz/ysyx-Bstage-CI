module seven_seg_ctrl(
    input clk,
    input resetn,
    input [7:0] keycode,    // 键盘扫描码（低两位显示）
    input [7:0] ascii_code, // ASCII码（中间两位显示）
    input [7:0] key_count,  // 按键次数（高两位显示）
    input key_released,     // 按键松开标志
    output reg [6:0] seg_data [5:0]  // 8个七段数码管的段选信号（无小数点）
);
    // 七段数码管段码表（共阴，高电平点亮，7位表示）
    reg [6:0] seg_table [0:15];
    initial begin
        seg_table[0]  = 7'b1111110; // 0
        seg_table[1]  = 7'b0110000; // 1
        seg_table[2]  = 7'b1101101; // 2
        seg_table[3]  = 7'b1111001; // 3
        seg_table[4]  = 7'b0110011; // 4
        seg_table[5]  = 7'b1011011; // 5
        seg_table[6]  = 7'b1011111; // 6
        seg_table[7]  = 7'b1110000; // 7
        seg_table[8]  = 7'b1111111; // 8
        seg_table[9]  = 7'b1111011; // 9
        seg_table[10] = 7'b1110111; // A
        seg_table[11] = 7'b0011111; // b
        seg_table[12] = 7'b1001110; // C
        seg_table[13] = 7'b0111101; // d
        seg_table[14] = 7'b1001111; // E
        seg_table[15] = 7'b1000111; // F
    end

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            // 复位时所有数码管熄灭
            integer i;
            for (i = 0; i < 8; i = i + 1) begin
                seg_data[i] <= 7'b0000000;
            end
        end else begin
            if (key_released) begin
                // 按键松开：低四位全灭，高两位显示次数
                seg_data[0] <= 7'b0000000; // 键码低位
                seg_data[1] <= 7'b0000000; // 键码高位
                seg_data[2] <= 7'b0000000; // ASCII低位
                seg_data[3] <= 7'b0000000; // ASCII高位
                seg_data[4] <= seg_table[key_count % 16];  // 次数低位
                seg_data[5] <= seg_table[key_count / 16];  // 次数高位
                
            end else begin
                // 按键按下：正常显示
                seg_data[0] <= seg_table[keycode % 16];   // 键码低位（第0位数码管）
                seg_data[1] <= seg_table[keycode / 16];   // 键码高位（第1位数码管）
                seg_data[2] <= seg_table[ascii_code % 16]; // ASCII低位（第2位数码管）
                seg_data[3] <= seg_table[ascii_code / 16]; // ASCII高位（第3位数码管）
                seg_data[4] <= seg_table[key_count % 16];  // 次数低位（第4位数码管）
                seg_data[5] <= seg_table[key_count / 16];  // 次数高位（第5位数码管）
            end
        end
    end
endmodule
