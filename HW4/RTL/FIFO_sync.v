module FIFO_sync(
    input             clk     ,
    input             rst     ,
    input             wr_en   ,
    input             rd_en   ,
    input       [7:0] data_in ,
    output            full    ,
    output            empty   ,
    output reg  [7:0] data_out
);
    // --------------------------------------------------------------------
    // Parameter & local parameters
    // --------------------------------------------------------------------
    localparam DATA_WIDTH = 8;
    localparam DEPTH      = 32;
    localparam ADDR_WIDTH = 5;   // log2(32) = 5

    // --------------------------------------------------------------------
    // Internal storage and control signals
    // --------------------------------------------------------------------
    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];    // FIFO memory
    reg [ADDR_WIDTH-1:0] wr_ptr;            // write pointer
    reg [ADDR_WIDTH-1:0] rd_ptr;            // read pointer
    reg [ADDR_WIDTH:0]   cnt;               // number of stored words (0~32)

    // 內部有效 read/write 信號（已考慮 full / empty 保護）
    wire write_valid = wr_en && !full;
    wire read_valid  = rd_en && !empty;

    // --------------------------------------------------------------------
    // Full / Empty flag (依據計數器產生，於 clock edge 更新)
    // --------------------------------------------------------------------
    assign full  = (cnt == DEPTH);
    assign empty = (cnt == 0);

    // --------------------------------------------------------------------
    // 主邏輯：指標、計數器與資料存取
    // --------------------------------------------------------------------
    integer i;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            // Reset: 清空狀態
            wr_ptr   <= {ADDR_WIDTH{1'b0}};
            rd_ptr   <= {ADDR_WIDTH{1'b0}};
            cnt      <= {ADDR_WIDTH+1{1'b0}};
            data_out <= {DATA_WIDTH{1'b0}};
            // mem 不一定要清，合成上也不會真的清，
            // 但為了模擬可選擇加迴圈初始化：
            // for (i = 0; i < DEPTH; i = i + 1)
            //     mem[i] <= {DATA_WIDTH{1'b0}};
        end else begin
            // -----------------------------
            // Write operation (if allowed)
            // -----------------------------
            if (write_valid) begin
                mem[wr_ptr] <= data_in;
                wr_ptr <= (wr_ptr == DEPTH-1) ? 0 : wr_ptr + 1'b1;
            end

            // -----------------------------
            // Read operation (if allowed)
            //   data_out 在 clock 邊緣更新
            //   -> 對 rd_en 來說是 1-cycle latency
            // -----------------------------
            if (read_valid) begin
                data_out <= mem[rd_ptr];
                rd_ptr <= (rd_ptr == DEPTH-1) ? 0 : rd_ptr + 1'b1;
            end else if (rd_en && empty) begin
                // Underflow condition → output should be 0
                data_out <= 8'd0;
            end

            // -----------------------------
            // Counter update
            //   - write_only:  cnt + 1
            //   - read_only:   cnt - 1
            //   - both:        cnt 不變
            // -----------------------------
            case ({write_valid, read_valid})
                2'b10: cnt <= cnt + 1'b1;  // write only
                2'b01: cnt <= cnt - 1'b1;  // read only
                default: cnt <= cnt;       // no change or both
            endcase
        end
    end

endmodule