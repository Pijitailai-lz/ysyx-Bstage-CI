module top(
    input clk,
    input rst,
    input ps2_clk,
    input ps2_data,
    output [6:0] seg_data [5:0]
);
    // 内部连线
    wire [7:0] keycode;
    wire key_ready;
    wire [7:0] ascii_code;
    wire [7:0] key_count;
    wire key_released;
    wire overflow;  // 未使用，可根据需要扩展

    // PS/2键盘模块实例化
    ps2_keyboard ps2_keyboard_inst(
        .clk(clk),
        .clrn(rst),
        .ps2_clk(ps2_clk),
        .ps2_data(ps2_data),
        .nextdata_n(1'b0),  // 持续读取数据
        .data(keycode),
        .ready(key_ready),
        .overflow(overflow),
        .key_released(key_released)
    );

    // 键码转ASCII模块实例化
    keycode_to_ascii keycode_to_ascii_inst(
        .clk(clk),
        .keycode(keycode),
        .ascii(ascii_code)
    );

    // 按键计数模块实例化
    key_counter key_counter_inst(
        .clk(clk),
        .resetn(rst),
        .key_valid(key_ready),
        .key_count(key_count)
    );

    // 七段数码管控制模块实例化
    seven_seg_ctrl seven_seg_ctrl_inst(
        .clk(clk),
        .resetn(rst),
        .keycode(keycode),
        .ascii_code(ascii_code),
        .key_count(key_count),
        .key_released(key_released),
        .seg_data(seg_data)
    );
endmodule
