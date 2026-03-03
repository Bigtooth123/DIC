module Sudoku(
    input        clk     , 
    input        rst     , 
    output reg   ROM_rd  , 
    output reg [6:0] ROM_A   , 
    input  [7:0] ROM_Q   , 
    output reg   RAM_ceb , 
    output reg   RAM_web ,
    output reg [7:0] RAM_D   , 
    output reg [6:0] RAM_A   ,
    input  [7:0] RAM_Q   , 
    output reg   done      
);

    //================================================================
    //  PARAMETERS & REGISTERS
    //================================================================
    // 狀態機定義
    localparam IDLE  = 2'd0;
    localparam READ  = 2'd1;
    localparam SOLVE = 2'd2;
    localparam WRITE = 2'd3;
	localparam DONE  = 3'd4;

    reg [2:0] current_state, next_state;

    // 儲存數獨盤面：81格，每格4 bits (只需存 1-9)
    reg [3:0] board [0:80]; 
    // 標記初始題目位置：1代表是題目(不能改)，0代表是空格
    reg [80:0] is_fixed;    

    // 計數器與指標
    reg [6:0] cnt;          // 通用計數器 (0-80)
    reg [6:0] ptr;          // 解題時的指標 (0-80)
    
    // 解題方向控制：0 = Forward (填下一個), 1 = Backward (回溯)
    reg direction; 
	reg [3:0] next_val;

    // 運算變數
    integer i;

    //================================================================
    //  VALIDITY CHECK FUNCTION (Combinational Logic)
    //================================================================
    // 檢查在位置 p 填入數值 v 是否合法
    // 這是關鍵路徑，會合成為較大的 Logic Cone，但為了省 Cycle 這是必要的
    function check_valid;
        input [6:0] p;
        input [3:0] v;
        reg [3:0] r, c;
        reg [3:0] br, bc;
        reg [3:0] target_r, target_c;
        integer k, m;
        begin
            check_valid = 1'b1; // 預設合法
            
            // 計算當前的行、列、宮
            r = p / 9;
            c = p % 9;
            br = (r / 3) * 3; // Block 起始 Row
            bc = (c / 3) * 3; // Block 起始 Col

            // 1. 檢查 Row (同一列)
            for (k = 0; k < 9; k = k + 1) begin
                if (k != c && board[r * 9 + k] == v)
                    check_valid = 1'b0;
            end

            // 2. 檢查 Col (同一行)
            if (check_valid) begin
                for (k = 0; k < 9; k = k + 1) begin
                    if (k != r && board[k * 9 + c] == v)
                        check_valid = 1'b0;
                end
            end

            // 3. 檢查 3x3 Block (宮)
            if (check_valid) begin
                for (k = 0; k < 3; k = k + 1) begin
                    for (m = 0; m < 3; m = m + 1) begin
                        target_r = br + k;
                        target_c = bc + m;
                        // 檢查是否為自己，若不是則比較數值
                        if ((target_r * 9 + target_c) != p && board[target_r * 9 + target_c] == v)
                            check_valid = 1'b0;
                    end
                end
            end
        end
    endfunction

    //================================================================
    //  FSM: STATE TRANSITION
    //================================================================
    always @(posedge clk or posedge rst) begin
        if (rst) current_state <= IDLE;
        else     current_state <= next_state;
    end

    //================================================================
    //  FSM: NEXT STATE LOGIC
    //================================================================
    always @(*) begin
        case (current_state)
            IDLE:  next_state = READ;
            READ:  next_state = (cnt == 81) ? SOLVE : READ; // 讀完81筆
            SOLVE: next_state = (ptr == 81) ? WRITE : SOLVE; // 指標超出範圍代表解完
            WRITE: next_state = (cnt == 81) ? DONE  : WRITE; // 寫完81筆
            default: next_state = IDLE; // DONE 狀態通常會回到 IDLE 或停住
        endcase
    end

    //================================================================
    //  MAIN LOGIC
    //================================================================
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            cnt         <= 0;
            ptr         <= 0;
            direction   <= 0;
            done        <= 0;
            ROM_rd      <= 0;
            ROM_A       <= 0;
            RAM_ceb     <= 1; // Disabled (active low logic usually, but spec says High Enable?)
                              // Spec Check: RAM_ceb "When high... available". So Low is disable.
            RAM_ceb     <= 0; 
            RAM_web     <= 1; // Read mode (Safe)
            RAM_A       <= 0;
            RAM_D       <= 0;
            for(i=0; i<81; i=i+1) begin
                is_fixed[i] <= 0;
                board[i]    <= 0;
            end
        end 
        else begin
            case (current_state)
                //--------------------------------------------------------
                // IDLE: 初始化
                //--------------------------------------------------------
                IDLE: begin
                    cnt <= 0;
                    ROM_rd <= 1;   // 開始讀取
                    ROM_A  <= 0;   // 第一個地址
                end

                //--------------------------------------------------------
                // READ: 從 ROM 讀入資料
                // 時序注意: PosEdge 送 Address -> NegEdge ROM 吐 Data -> 下個 PosEdge 收 Data
                //--------------------------------------------------------
                READ: begin
                    // 接收上一個 Cycle 請求的資料 (對應地址 cnt)
                    // 注意：cnt 從 0 開始，所以當 cnt=0 時，其實我們才剛送出 ROM_A=0
                    // 資料會在 cnt=1 的時候才真正進來 (1 cycle latency assumption is safe here)
                    // 但根據 Spec "No read delay"，資料在同一個週期的 falling edge 就好了
                    // 不過我們是在 posedge 取樣，所以會有 1 cycle 延遲效應。
                    
                    // 修正讀取邏輯：
                    // Cycle 0 (IDLE): Set ROM_A=0
                    // Cycle 1 (READ): Latch data for 0, Set ROM_A=1
                    
                    if (cnt < 81) begin
                        board[cnt] <= ROM_Q[3:0]; // 存入 Register
                        if (ROM_Q[3:0] != 0) begin
                            is_fixed[cnt] <= 1'b1; // 標記為題目數字
                        end else begin
                            is_fixed[cnt] <= 1'b0; // 標記為空格
                        end
                        
                        cnt <= cnt + 1;
                        ROM_A <= cnt + 1; // 準備讀下一個
                    end else begin
                        // 讀取完畢，準備解題
                        ptr <= 0;
                        direction <= 0; // 0: Forward, 1: Backward
                        ROM_rd <= 0;    // 關閉 ROM
                    end
                end

                //--------------------------------------------------------
                // SOLVE: Backtracking 核心演算法
                //--------------------------------------------------------
                SOLVE: begin
                    // 邊界檢查：如果 ptr 跑到 81，表示解完了
                    if (ptr != 81) begin
                        
                        // 情況 A: 當前格子是題目 (Fixed)，直接跳過
                        if (is_fixed[ptr]) begin
                            if (direction == 0) ptr <= ptr + 1; // 前進
                            else                ptr <= ptr - 1; // 繼續回溯
                        end
                        
                        // 情況 B: 當前格子是空格 (Variable)，嘗試填數字
                        else begin
                            // 嘗試將當前數字 + 1
                            // 如果當前是 0 (剛進來)，就會試 1
                            // 如果當前是 5 (回溯回來)，就會試 6
                            
                            // 判斷是否超過 9 (Overflow)
                            if (board[ptr] == 9) begin
                                board[ptr] <= 0;      // 清空當前格
                                direction  <= 1;      // 設為回溯模式
                                ptr        <= ptr - 1; // 退回上一格
                            end 
                            else begin
                                // 候選數字
                                next_val = board[ptr] + 1;
                                
                                // 檢查候選數字是否合法
                                if (check_valid(ptr, next_val)) begin
                                    board[ptr] <= next_val; // 填入數字
                                    direction  <= 0;        // 設為前進模式
                                    ptr        <= ptr + 1;  // 前進下一格
                                end else begin
                                    board[ptr] <= next_val; // 雖然不合法，先填入以便下次迴圈+1
                                    // 保持在當前 ptr，direction 保持不變 (或設為 0)
                                    // 下個 Cycle 會再次進來，發現不合法繼續 +1
                                    // 這裡 direction 不用特別改，因為我們還在嘗試
                                end
                            end
                        end
                    end 
                    // 如果 ptr == 81，FSM 會跳去 WRITE，這裡只需重置 cnt
                    else begin
                        cnt <= 0;
                    end
                end

                //--------------------------------------------------------
                // WRITE: 寫入 RAM
                //--------------------------------------------------------
                WRITE: begin
                    if (cnt < 81) begin
                        RAM_ceb <= 1;         // Enable RAM
                        RAM_web <= 0;         // Write Mode
                        RAM_A   <= cnt;       // Address
                        RAM_D   <= {4'b0, board[cnt]}; // Data (Padding 0)
                        
                        cnt <= cnt + 1;
                    end else begin
                        // 寫入完成
                        RAM_ceb <= 0; // Disable
                        RAM_web <= 1; // Read mode (Default)
                        done    <= 1; // 拉高 Done 訊號
                    end
                end

                //--------------------------------------------------------
                // DONE
                //--------------------------------------------------------
                default: begin // DONE state implicitly via case default logic or explicit definition
                    done <= 1;
                end
            endcase
        end
    end

endmodule