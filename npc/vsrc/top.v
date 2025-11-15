// 顶层模块
// 系统包含6个七段数码管显示单元，分别显示：
// seg0-seg1: 当前按键的键码（低4位和高4位）
// seg2-seg3: 当前按键对应的ASCII码（低4位和高4位）
// seg4-seg5: 按键总计数（低4位和高4位）
module top(
    input clk, rst,                 // 主时钟和复位信号
    input ps2_clk, ps2_data,        // PS/2接口信号（时钟和数据）
    output [6:0] seg0,              // 第0个数码管：显示键码低4位
    output [6:0] seg1,              // 第1个数码管：显示键码高4位
    output [6:0] seg2,              // 第2个数码管：显示ASCII码低4位
    output [6:0] seg3,              // 第3个数码管：显示ASCII码高4位
    output [6:0] seg4,              // 第4个数码管：显示计数低4位
    output [6:0] seg5               // 第5个数码管：显示计数高4位
);
    // 内部信号定义
    wire [7:0] keycode;             // PS/2键盘输出的键码
    wire key_valid;                 // 键码有效信号
    wire key_pressed;               // 按键按下状态信号
    wire [7:0] ascii;               // 键码转换得到的ASCII码
    wire [7:0] key_count;           // 按键计数结果
    
    // 实例化PS/2键盘模块
    // 负责接收并解析PS/2键盘数据，输出键码和有效信号
    ps2_keyboard ps2_keyboard_inst(
        .clk(clk),
        .rst(rst),
        .ps2_clk(ps2_clk),
        .ps2_data(ps2_data),
        .out(keycode),
        .valid(key_valid),
        .key_pressed(key_pressed)   // 输出按键按下状态信号
    );
    
    // 实例化键码转ASCII模块
    // 将PS/2键码转换为标准ASCII码
    keycode_to_ascii keycode_to_ascii_inst(
        .clk(clk),
        .rst(rst),
        .keycode(keycode),
        .key_valid(key_valid),
        .ascii(ascii),
        .ascii_valid()              // ASCII码有效信号暂未使用
    );
    
    // 实例化按键计数模块 对有效按键进行计数
    key_counter key_counter_inst(
        .clk(clk),
        .rst(rst),
        .key_valid(key_valid),
        .count(key_count)
    );
    
    // 第0个数码管：显示键码低4位
    seven_seg_decoder seg0_decoder(
        .clk(clk),
        .rst(rst),
        .data(keycode[3:0]),
        .enable(key_pressed),       // 按键按下时使能
        .seg(seg0)
    );
    
    // 第1个数码管：显示键码高4位
    seven_seg_decoder seg1_decoder(
        .clk(clk),
        .rst(rst),
        .data(keycode[7:4]),
        .enable(key_pressed),       // 按键按下时使能
        .seg(seg1)
    );
    
    // 第2个数码管：显示ASCII码低4位
    seven_seg_decoder seg2_decoder(
        .clk(clk),
        .rst(rst),
        .data(ascii[3:0]),
        .enable(key_pressed),       // 按键按下时使能
        .seg(seg2)
    );
    
    // 第3个数码管：显示ASCII码高4位
    seven_seg_decoder seg3_decoder(
        .clk(clk),
        .rst(rst),
        .data(ascii[7:4]),
        .enable(key_pressed),       // 按键按下时使能
        .seg(seg3)
    );
    
    // 第4个数码管：显示计数低4位
    seven_seg_decoder seg4_decoder(
        .clk(clk),
        .rst(rst),
        .data(key_count[3:0]),
        .enable(1'b1),              // 始终使能
        .seg(seg4)
    );
    
    // 第5个数码管：显示计数高4位
    seven_seg_decoder seg5_decoder(
        .clk(clk),
        .rst(rst),
        .data(key_count[7:4]),
        .enable(1'b1),              // 始终使能
        .seg(seg5)
    );
endmodule