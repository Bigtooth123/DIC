module NTT(
    input             clk,
    input             rst,

    input             input_valid,
    output reg        input_ready,
    input      [22:0] input_data,

    output reg [7:0]  tf_addr,
    input      [22:0] tf_data,

    output reg        output_valid,
    output reg [22:0] output_data
);

    reg [22:0] mem [0:255];

    // FSM states
    localparam S_IDLE    = 3'd0;
    localparam S_INPUT   = 3'd1;
    localparam S_SEGSET  = 3'd2;
    localparam S_BUT_PRE = 3'd3;
    localparam S_BUT_WR  = 3'd4;
    localparam S_OUTPUT  = 3'd5;

    reg [2:0] state;

    reg [7:0] cnt;
    reg [7:0] m;
    reg [8:0] len;     // 9-bit to avoid 2*len overflow at len=128
    reg [8:0] start;
    reg [8:0] j;

    wire [8:0] two_len    = {len[7:0], 1'b0};   // 2*len
    wire [8:0] start_end  = start + len;
    wire [8:0] start_next = start + two_len;

    // precompute indices (Verilog-2001 friendly)
    wire [7:0] idx_j   = j[7:0];
    wire [8:0] jpl_9   = j + len;
    wire [7:0] idx_jpl = jpl_9[7:0];

    reg  [22:0] x_r, y_r, tf_r;
    wire [22:0] bu_a, bu_b;

    BU u_bu(
        .X (x_r),
        .Y (y_r),
        .TF(tf_r),
        .A (bu_a),
        .B (bu_b)
    );

    // --------------------------------------------------------------------
    // Reset synchronizer: async assert, sync deassert
    // --------------------------------------------------------------------
    reg rst_ff1, rst_ff2;
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            rst_ff1 <= 1'b1;
            rst_ff2 <= 1'b1;
        end else begin
            rst_ff1 <= 1'b0;
            rst_ff2 <= rst_ff1;
        end
    end

    wire rst_sync = rst_ff2;

    // --------------------------------------------------------------------
    // Main FSM (clocked only) with synchronous reset (rst_sync)
    // --------------------------------------------------------------------
    always @(posedge clk) begin
        if (rst_sync) begin
            state        <= S_IDLE;
            input_ready  <= 1'b0;   // IDLE 不給 ready（避免 TB 誤計數）
            output_valid <= 1'b0;
            output_data  <= 23'd0;
            tf_addr      <= 8'd0;

            cnt   <= 8'd0;
            m     <= 8'd0;
            len   <= 9'd0;
            start <= 9'd0;
            j     <= 9'd0;

            x_r  <= 23'd0;
            y_r  <= 23'd0;
            tf_r <= 23'd0;

        end else begin
            case (state)

                // ------------------------------------------------------------
                // IDLE: ready=0, only decide to enter INPUT
                // ------------------------------------------------------------
                S_IDLE: begin
                    output_valid <= 1'b0;
                    input_ready  <= 1'b0;
                    cnt <= 8'd0;

                    if (input_valid) begin
                        state <= S_INPUT;
                        cnt   <= 8'd0;
                    end
                end

                // ------------------------------------------------------------
                // INPUT: only here ready=1 and we actually write mem[]
                // ------------------------------------------------------------
                S_INPUT: begin
                    output_valid <= 1'b0;
                    input_ready  <= 1'b1;

                    if (input_valid && input_ready) begin
                        mem[cnt] <= input_data;

                        if (cnt == 8'd255) begin
                            // init per pseudo-code
                            m     <= 8'd0;
                            len   <= 9'd128;
                            start <= 9'd0;

                            input_ready <= 1'b0;
                            state <= S_SEGSET;
                        end else begin
                            cnt <= cnt + 8'd1;
                        end
                    end
                end

                // ------------------------------------------------------------
                // SEGSET: m=m+1; tf_addr = new m
                // ------------------------------------------------------------
                S_SEGSET: begin
                    input_ready  <= 1'b0;
                    output_valid <= 1'b0;

                    m       <= m + 8'd1;
                    tf_addr <= m + 8'd1;   // first segment uses 1

                    j <= start;
                    state <= S_BUT_PRE;
                end

                // ------------------------------------------------------------
                // BUT_PRE: latch X/Y/TF (TF_ROM in TB is combinational)
                // ------------------------------------------------------------
                S_BUT_PRE: begin
                    x_r  <= mem[idx_j];
                    y_r  <= mem[idx_jpl];
                    tf_r <= tf_data;

                    state <= S_BUT_WR;
                end

                // ------------------------------------------------------------
                // BUT_WR: write back + loop control
                // ------------------------------------------------------------
                S_BUT_WR: begin
                    mem[idx_j]   <= bu_a;
                    mem[idx_jpl] <= bu_b;

                    if ((j + 9'd1) < start_end) begin
                        j <= j + 9'd1;
                        state <= S_BUT_PRE;
                    end else begin
                        if (start_next < 9'd256) begin
                            start <= start_next;
                            state <= S_SEGSET;
                        end else begin
                            if (len > 9'd1) begin
                                len   <= (len >> 1);
                                start <= 9'd0;
                                state <= S_SEGSET;
                            end else begin
                                cnt   <= 8'd0;
                                state <= S_OUTPUT;
                            end
                        end
                    end
                end

                // ------------------------------------------------------------
                // OUTPUT: output_valid must stay 1 for 256 beats
                // ------------------------------------------------------------
                S_OUTPUT: begin
                    input_ready  <= 1'b0;
                    output_valid <= 1'b1;
                    output_data  <= mem[cnt];

                    if (cnt == 8'd255) begin
                        state <= S_IDLE;   // this cycle still valid
                    end else begin
                        cnt <= cnt + 8'd1;
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
