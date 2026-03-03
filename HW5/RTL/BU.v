module BU(
    input  wire [22:0] X,
    input  wire [22:0] Y,
    input  wire [22:0] TF,
    output wire [22:0] A,
    output wire [22:0] B
);
    localparam Q = 23'd8380417;

    wire [22:0] ty;
    ModMul mm_inst (.A(TF), .B(Y), .out(ty));

    // A = (X + ty) mod q
    wire [23:0] sum = X + ty;
    assign A = (sum >= Q) ? (sum - Q) : sum[22:0];

    // B = (X - ty) mod q
    assign B = (X >= ty) ? (X - ty) : (X + Q - ty);

endmodule


module ModMul (
    input  wire [22:0] A,
    input  wire [22:0] B,
    output wire [22:0] out
);
    localparam Q = 23'd8380417;

    wire [45:0] prod = A * B;

    // One Solinas fold for q = 2^23 - 2^13 + 1:
    // x = hi*2^23 + lo  =>  x ≡ lo + hi*(2^13 - 1)
    function automatic [63:0] fold23(input [63:0] x);
        reg [63:0] lo;
        reg [63:0] hi;
        begin
            lo = x & 64'h7FFFFF;      // 2^23 - 1
            hi = x >> 23;
            fold23 = lo + (hi << 13) - hi;
        end
    endfunction

    // Apply multiple folds to shrink into near [0, Q)
    wire [63:0] t1 = fold23({18'd0, prod});   // prod fits in 46 bits
    wire [63:0] t2 = fold23(t1);
    wire [63:0] t3 = fold23(t2);

    // Final normalize: t3 is small; a couple of subtractions is enough
    reg [22:0] r;
    always @(*) begin
        // t3 should be non-negative here; take low bits then fix range
        r = t3[22:0];

        // Because fold can still leave us >= Q, subtract up to 2 times
        if (t3 >= Q) begin
            // bring full value down first (use wider compare/sub)
            if (t3[31:0] >= (Q + Q)) r = t3[22:0] - (Q + Q);
            else                      r = t3[22:0] - Q;
        end

        if (r >= Q) r = r - Q;
    end

    assign out = r;

endmodule