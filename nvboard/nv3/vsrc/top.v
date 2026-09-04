module top (
    input [3:0] A,
    input [3:0] B,
    input [2:0] op,
    output reg [3:0] out,
    output reg zero,
    output reg overflow,
    output reg carry,
    output reg borrow
);

    reg [4:0] add_result;       // 处理进位和借位
    reg [3:0] neg_B_plus_1;     // 存储-B的补码


    always @(*) begin
        out = 4'b0000;
        zero = 1'b0;
        overflow = 1'b0;
        carry = 1'b0;
        add_result = 5'b00000;
        neg_B_plus_1 = 4'b0000;
        borrow = 1'b0;
	
        case (op)
	    // 加法
            3'b000: begin 
                add_result = {1'b0, A} + {1'b0, B};
                out = add_result[3:0];
                carry = add_result[4]; // 进位
                overflow = (A[3] == B[3]) && (A[3] != out[3]);
                zero = (out == 4'b0000);
            end

            // 减法
            3'b001: begin
                neg_B_plus_1 = ~B + 1'b1;
                add_result = {1'b0, A} + {1'b0, neg_B_plus_1};
                out = add_result[3:0];
                borrow = ~add_result[4]; // 借位是加法进位的反
                overflow = (A[3] == neg_B_plus_1[3]) && (A[3] != out[3]);
                zero = (out == 4'b0000);
            end

            // 取反
            3'b010: out = ~A;

            // 与
            3'b011: out = A & B;

            // 或
            3'b100: out = A | B;

            // 异或
            3'b101: out = A ^ B;

            // 比较大小:A < B
            3'b110: begin
                neg_B_plus_1 = ~B + 1'b1;
                add_result = {1'b0, A} + {1'b0, neg_B_plus_1};
                borrow = ~add_result[4];
                out = add_result[3] ?  4'b0001 : 4'b0000;
            end

            // 判断相等: A == B
            3'b111: out = (A == B) ? 4'b0001 : 4'b0000;

            default: out = 4'b0000;
        endcase
    end
endmodule
