`timescale 1ns/10ps
module LBP(
    input              clk,
    input              reset,
    input              RGB_ready,
    input      [23:0]  RGB_data,
    output reg [13:0]  RGB_addr,
    output reg         RGB_req,
    output reg         gray_valid,
    output reg [13:0]  gray_addr,
    output reg [7:0]   gray_data,
    output reg         lbp_valid,
    output reg [13:0]  lbp_addr,
    output reg [7:0]   lbp_data,
    output reg         finish
);

// ------------------------------------------------------------
// Parameter & Registers
// ------------------------------------------------------------
parameter IDLE        = 0,
          REQ_RGB     = 1,
          WRITE_GRAY  = 2,
          LBP_CALC    = 3,
          WRITE_LBP   = 4,
          DONE        = 5;

reg [2:0] state, next_state;
reg [13:0] addr_cnt;
reg [7:0] gray_mem [0:16383];
reg [7:0] LBP_value;

//used in LBP_CALC
integer i;
reg [7:0] gc;
reg [7:0] gp[0:7];
reg [7:0] val;
reg [13:0] base;

// ------------------------------------------------------------
// RGB to Gray Conversion
// ------------------------------------------------------------
wire [7:0] R = RGB_data[23:16];
wire [7:0] G = RGB_data[15:8];
wire [7:0] B = RGB_data[7:0];
wire [7:0] gray_val = (R + G + B) / 3;

// ------------------------------------------------------------
// FSM: Sequential
// ------------------------------------------------------------
always @(posedge clk or posedge reset) begin
    if (reset) begin
        state <= IDLE;
        addr_cnt <= 0;
        finish <= 0;
        RGB_req <= 0;
        gray_valid <= 0;
        lbp_valid <= 0;
    end else begin
        state <= next_state;
    end
end

// ------------------------------------------------------------
// FSM: Combinational Next State Logic
// ------------------------------------------------------------
always @(*) begin
    next_state = state;
    case (state)
        IDLE:       if (RGB_ready) next_state = REQ_RGB;
        REQ_RGB:    next_state = WRITE_GRAY;
        WRITE_GRAY: if (addr_cnt == 16383) next_state = LBP_CALC;
                    else next_state = REQ_RGB;
        LBP_CALC:   next_state = WRITE_LBP;
        WRITE_LBP:  if (addr_cnt == 16383) next_state = DONE;
                    else next_state = LBP_CALC;
        DONE:       next_state = DONE;
        default:    next_state = IDLE;
    endcase
end

// ------------------------------------------------------------
// FSM Output Logic
// ------------------------------------------------------------
always @(posedge clk or posedge reset) begin
    if (reset) begin
        RGB_req <= 0;
        gray_valid <= 0;
        lbp_valid <= 0;
        addr_cnt <= 0;
        finish <= 0;
    end else begin
        case (state)
            IDLE: begin
                RGB_req <= 0;
                gray_valid <= 0;
                lbp_valid <= 0;
                addr_cnt <= 0;
                finish <= 0;
            end

            REQ_RGB: begin
                RGB_req <= 1;
                RGB_addr <= addr_cnt;
            end

            WRITE_GRAY: begin
                gray_mem[addr_cnt] <= gray_val;
                gray_valid <= 1;
                gray_addr <= addr_cnt;
                gray_data <= gray_val;

                if (addr_cnt < 16383)
                    addr_cnt <= addr_cnt + 1;
                else
                    addr_cnt <= 0;
            end

            LBP_CALC: begin
                gray_valid <= 0;
                // 先跳過最外圈
                if (addr_cnt < 128 || addr_cnt >= 16256 || addr_cnt % 128 == 0 || addr_cnt % 128 == 127)
                    LBP_value = 0;
                else begin
                    base = addr_cnt;
                    gc = gray_mem[base];

                    gp[0] = gray_mem[base - 129];
                    gp[1] = gray_mem[base - 128];
                    gp[2] = gray_mem[base - 127];
                    gp[3] = gray_mem[base - 1];
                    gp[4] = gray_mem[base + 1];
                    gp[5] = gray_mem[base + 127];
                    gp[6] = gray_mem[base + 128];
                    gp[7] = gray_mem[base + 129];

                    val = 0;
                    for (i=0; i<8; i=i+1)
                        if (gp[i] >= gc) val = val + (1 << i);

                    LBP_value = val;
                end
                lbp_addr <= addr_cnt;
            end

            WRITE_LBP: begin
                lbp_valid <= 1;
                lbp_data <= LBP_value;

                if (addr_cnt < 16383)
                    addr_cnt <= addr_cnt + 1;
                else
                    addr_cnt <= 0;
            end

            DONE: begin
                lbp_valid <= 0;
                finish <= 1;
            end
        endcase
    end
end

endmodule
