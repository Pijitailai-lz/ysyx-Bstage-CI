module top(
    input clk, rst,
    input ps2_clk, ps2_data,
    output [6:0] seg0,  // 键码低4位
    output [6:0] seg1,  // 键码高4位
    output [6:0] seg2,  // ASCII低4位
    output [6:0] seg3,  // ASCII高4位
    output [6:0] seg4,  // 计数低4位
    output [6:0] seg5   // 计数高4位
);
    // 内部信号连线
    wire [7:0] keycode;
    wire key_valid;
    wire key_pressed;   // 按键按下状态
    wire [7:0] ascii;
    wire [7:0] key_count;
    
    // 实例化PS/2键盘模块
    ps2_keyboard ps2_keyboard_inst(
        .clk(clk),
        .rst(rst),
        .ps2_clk(ps2_clk),
        .ps2_data(ps2_data),
        .out(keycode),
        .valid(key_valid),
        .key_pressed(key_pressed)  // 新增按键状态信号
    );
    
    // 实例化键码转ASCII模块
    keycode_to_ascii keycode_to_ascii_inst(
        .clk(clk),
        .rst(rst),
        .keycode(keycode),
        .key_valid(key_valid),
        .ascii(ascii),
        .ascii_valid()  // 未使用
    );
    
    // 实例化按键计数模块
    key_counter key_counter_inst(
        .clk(clk),
        .rst(rst),
        .key_valid(key_valid),
        .count(key_count)
    );
    
    // 实例化6个七段数码管译码器
    // 键码和ASCII码显示受key_pressed控制
    seven_seg_decoder seg0_decoder(
        .clk(clk),
        .rst(rst),
        .data(keycode[3:0]),
        .enable(key_pressed),  // 按键按下时使能
        .seg(seg0)
    );
    
    seven_seg_decoder seg1_decoder(
        .clk(clk),
        .rst(rst),
        .data(keycode[7:4]),
        .enable(key_pressed),  // 按键按下时使能
        .seg(seg1)
    );
    
    seven_seg_decoder seg2_decoder(
        .clk(clk),
        .rst(rst),
        .data(ascii[3:0]),
        .enable(key_pressed),  // 按键按下时使能
        .seg(seg2)
    );
    
    seven_seg_decoder seg3_decoder(
        .clk(clk),
        .rst(rst),
        .data(ascii[7:4]),
        .enable(key_pressed),  // 按键按下时使能
        .seg(seg3)
    );
    
    // 计数显示始终使能
    seven_seg_decoder seg4_decoder(
        .clk(clk),
        .rst(rst),
        .data(key_count[3:0]),
        .enable(1'b1),  // 始终使能
        .seg(seg4)
    );
    
    seven_seg_decoder seg5_decoder(
        .clk(clk),
        .rst(rst),
        .data(key_count[7:4]),
        .enable(1'b1),  // 始终使能
        .seg(seg5)
    );
endmodule