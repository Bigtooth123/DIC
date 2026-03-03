`include "RCA.v"

module Mul_Mod (
    input  [22:0] A,
    input  [22:0] B,
    output [23:0] Z
);

wire [39:0] U_low;
wire [28:0] U_high;
wire [45:0] U;
assign U_high = A * B[22:17];
assign U_low = A * B[16:0];

//extend to 46 bits
wire [45:0] add0 = {6'b0, U_low};
wire [45:0] add1 = U_high<<17;
wire [3:0] last_four0 = {2'b0, add0[45:44]};
wire [3:0] last_four1 = {2'b0, add1[45:44]};
wire [3:0] last_four_sum0;
wire [11:0] carry0;

//12 RCA to add two 46 bits number      u = add0 + add1;
RCA adder0(add0[3:0],   add1[3:0],   0,         U[3:0], carry0[0]);
RCA adder1(add0[7:4],   add1[7:4],   carry0[0], U[7:4], carry0[1]);
RCA adder2(add0[11:8],  add1[11:8],  carry0[1], U[11:8], carry0[2]);
RCA adder3(add0[15:12], add1[15:12], carry0[2], U[15:12], carry0[3]);
RCA adder4(add0[19:16], add1[19:16], carry0[3], U[19:16], carry0[4]);
RCA adder5(add0[23:20], add1[23:20], carry0[4], U[23:20], carry0[5]);
RCA adder6(add0[27:24], add1[27:24], carry0[5], U[27:24], carry0[6]);
RCA adder7(add0[31:28], add1[31:28], carry0[6], U[31:28], carry0[7]);
RCA adder8(add0[35:32], add1[35:32], carry0[7], U[35:32], carry0[8]);
RCA adder9(add0[39:36], add1[39:36], carry0[8], U[39:36], carry0[9]);
RCA adder10(add0[43:40], add1[43:40], carry0[9], U[43:40], carry0[10]);
RCA adder11(last_four0, last_four1, carry0[10], last_four_sum0, carry0[11]);
assign U[45:44] = last_four_sum0[1:0];


wire [23:0] v0 = U[45:22];
wire [24:0] add2 = {1'b0, v0};
wire [24:0] add3 = {11'b0, v0[23:10]};
wire [6:0] carry1;
wire [3:0] last_four2 = 0;
wire [3:0] last_four3 = 0;
wire [3:0] last_four_sum1;
wire [34:0] v;

//7RCA 25 bits additioin v0 + v0[23:10] (add2+add3)
RCA adder12(add2[3:0],   add3[3:0],   0,         v[13:10], carry1[0]);
RCA adder13(add2[7:4],   add3[7:4],   carry1[0], v[17:14], carry1[1]);
RCA adder14(add2[11:8],  add3[11:8],  carry1[1], v[21:18], carry1[2]);
RCA adder15(add2[15:12], add3[15:12], carry1[2], v[25:22], carry1[3]);
RCA adder16(add2[19:16], add3[19:16], carry1[3], v[29:26], carry1[4]);
RCA adder17(add2[23:20], add3[23:20], carry1[4], v[33:30], carry1[5]);
RCA adder18(last_four2,  last_four3,  carry1[5], last_four_sum1, carry1[6]);
assign v[34] = last_four_sum1[0];

//concat
assign v[9:0] = v0[9:0];


wire [25:0] add4 = {1'b0, v0, 1'b0};
wire [25:0] add5 = {2'b0, v0};
wire [6:0] carry2;
wire [3:0] last_four4 = {2'b0, add4[25:24]};
wire [3:0] last_four5 = {2'b0, add5[25:24]};
wire [3:0] last_four_sum2;
wire [25:0] v1;

//7RCA 26 bits addition add4+add5
RCA adder19(add4[3:0],   add5[3:0],   0,         v1[3:0],   carry2[0]);
RCA adder20(add4[7:4],   add5[7:4],   carry2[0], v1[7:4],   carry2[1]);
RCA adder21(add4[11:8],  add5[11:8],  carry2[1], v1[11:8],  carry2[2]);
RCA adder22(add4[15:12], add5[15:12], carry2[2], v1[15:12], carry2[3]);
RCA adder23(add4[19:16], add5[19:16], carry2[3], v1[19:16], carry2[4]);
RCA adder24(add4[23:20], add5[23:20], carry2[4], v1[23:20], carry2[5]);
RCA adder25(last_four4,  last_four5,  carry2[5], last_four_sum2, carry2[6]);
assign v1[25:24] = last_four_sum2[1:0];


wire [25:0] add6 = v1;
wire [25:0] add7 = {3'b0, v0[23:1]};
wire [6:0] carry3;
wire [3:0] last_four6 = {2'b0, add6[25:24]};
wire [3:0] last_four7 = {2'b0, add7[25:24]};
wire [3:0] last_four_sum3;
wire [25:0] v2;

//7RCA 26 bits addition add6+add7
RCA adder26(add6[3:0],   add7[3:0],   0,         v2[3:0],   carry3[0]);
RCA adder27(add6[7:4],   add7[7:4],   carry3[0], v2[7:4],   carry3[1]);
RCA adder28(add6[11:8],  add7[11:8],  carry3[1], v2[11:8],  carry3[2]);
RCA adder29(add6[15:12], add7[15:12], carry3[2], v2[15:12], carry3[3]);
RCA adder30(add6[19:16], add7[19:16], carry3[3], v2[19:16], carry3[4]);
RCA adder31(add6[23:20], add7[23:20], carry3[4], v2[23:20], carry3[5]);
RCA adder32(last_four6,  last_four7,  carry3[5], last_four_sum3, carry3[6]);
assign v2[25:24] = last_four_sum3[1:0];



wire [34:0] add8 = v;
wire [34:0] add9 = {21'b0, v2[25:12]};
wire [8:0] carry4;
wire [3:0] last_four8 = {1'b0, add8[34:32]};
wire [3:0] last_four9 = {1'b0, add9[34:32]};
wire [3:0] last_four_sum4;
wire [34:0] v_output;

//9RCA 35bits addtion
RCA adder33(add8[3:0],   add9[3:0],   0,         v_output[3:0],   carry4[0]);
RCA adder34(add8[7:4],   add9[7:4],   carry4[0], v_output[7:4],   carry4[1]);
RCA adder35(add8[11:8],  add9[11:8],  carry4[1], v_output[11:8],  carry4[2]);
RCA adder36(add8[15:12], add9[15:12], carry4[2], v_output[15:12], carry4[3]);
RCA adder37(add8[19:16], add9[19:16], carry4[3], v_output[19:16], carry4[4]);
RCA adder38(add8[23:20], add9[23:20], carry4[4], v_output[23:20], carry4[5]);
RCA adder39(add8[27:24], add9[27:24], carry4[5], v_output[27:24], carry4[6]);
RCA adder40(add8[31:28], add9[31:28], carry4[6], v_output[31:28], carry4[7]);
RCA adder41(last_four8,  last_four9,  carry4[7], last_four_sum4,  carry4[8]);
assign v_output[34:32] = last_four_sum4[2:0];



wire [23:0] w = v_output[34:11];
wire [12:0] w0 = w[12:0];
wire [10:0] w1 = w[10:0];
wire [10:0] w2 = w[23:13];
wire w3 = w[0];
wire [10:0] w4 = w2 - w1;
wire w5 = w4[10] ^ w3;
wire [23:0] x = {w5, w4[9:0], w0};

wire [23:0] x_y = U[23:0] - x;
wire [23:0] q = 24'd8380417;
wire [23:0] q_x_y = x_y - q;
wire sign = q_x_y[23];
assign Z = sign? x_y : q_x_y;

endmodule
