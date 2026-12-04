module game_logic3 (
    input  wire       clk,
    input  wire       rst,         // Active-low async reset (matches top-level KEY[0])
    input  wire       load_level,  // 1-cycle pulse to scan/initialize board state from level RAM
    input  wire       move_up,     // 1-cycle pulse
    input  wire       move_down,   // 1-cycle pulse
    input  wire       move_left,   // 1-cycle pulse
    input  wire       move_right,  // 1-cycle pulse
    input  wire [2:0] logic_q,     // 1-cycle registered read data from active level RAM
    output reg  [5:0] logic_addr,  // 0..48 (7x7 grid: row * 7 + col)
    output reg  [2:0] logic_data,  // Tile code to write back
    output reg        logic_wren,  // 1-cycle write enable
	 output wire logic_busy,
    output reg        update,      // 1-cycle pulse when board update is finished
    output reg        level_won    // High when no empty switches (3'd2) remain
);

    // Tile encodings matching draw_game
    localparam [2:0] TILE_FLOOR  = 3'd0,
                     TILE_WALL   = 3'd1,
                     TILE_SWITCH = 3'd2,
                     TILE_BOX    = 3'd3,
                     TILE_PLAYER = 3'd4,
                     TILE_BOX_SW = 3'd5;

    // FSM states
    localparam [3:0] S_IDLE          = 4'd0,
                     S_SCAN_SET_ADDR = 4'd1,
                     S_SCAN_WAIT_RAM = 4'd2,
                     S_SCAN_EVAL     = 4'd3,
                     S_CHECK_ADJ     = 4'd4,
                     S_WAIT_ADJ      = 4'd5,
                     S_EVAL_ADJ      = 4'd6,
                     S_CHECK_BEYOND  = 4'd7,
                     S_WAIT_BEYOND   = 4'd8,
                     S_EVAL_BEYOND   = 4'd9,
                     S_APPLY_WRITES  = 4'd10,
                     S_WIN_SCAN_ADDR = 4'd11,
                     S_WIN_WAIT_RAM  = 4'd12,
                     S_WIN_EVAL      = 4'd13,
                     S_DONE          = 4'd14;

    reg [3:0] state;

	 assign logic_busy = (state != S_IDLE);
	 
    // Grid coordinates (0..6)
    reg [2:0] scan_row, scan_col;
    reg [2:0] px, py;             // Current player (col, row)
    reg       player_on_switch;  // True if player is standing on a switch tile

    // Movement deltas (signed so underflow/overflow checks are clean)
    reg signed [3:0] dx, dy;
    reg signed [3:0] tx, ty;     // Target tile (player + delta)
    reg signed [3:0] bx, by;     // Beyond tile (player + 2*delta)

    reg [2:0] target_tile;
    reg [2:0] beyond_tile;
    reg       pushing_box;

    // Pending writeback plan (up to 3 tiles: old player pos, target pos, beyond pos)
    reg       wr0_en, wr1_en, wr2_en;
    reg [5:0] wr0_addr, wr1_addr, wr2_addr;
    reg [2:0] wr0_data, wr1_data, wr2_data;
    reg [1:0] wr_step;

    // Win check tracking
    reg [5:0] win_idx;
    reg       saw_unsolved_switch;

    wire [3:0] px_s = {1'b0, px};
    wire [3:0] py_s = {1'b0, py};

    function automatic [5:0] to_addr;
        input [2:0] col;
        input [2:0] row;
        begin
            to_addr = row * 4'd7 + col;
        end
    endfunction

    function automatic in_bounds;
        input signed [3:0] col;
        input signed [3:0] row;
        begin
            in_bounds = (col >= 4'sd0) && (col < 4'sd7) && (row >= 4'sd0) && (row < 4'sd7);
        end
    endfunction

    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            state             <= S_IDLE;
            logic_addr        <= 6'd0;
            logic_data        <= TILE_FLOOR;
            logic_wren        <= 1'b0;
            update            <= 1'b0;
            level_won         <= 1'b0;

            scan_row          <= 3'd0;
            scan_col          <= 3'd0;
            px                <= 3'd0;
            py                <= 3'd0;
            player_on_switch  <= 1'b0;

            dx                <= 4'sd0;
            dy                <= 4'sd0;
            tx                <= 4'sd0;
            ty                <= 4'sd0;
            bx                <= 4'sd0;
            by                <= 4'sd0;
            target_tile       <= TILE_FLOOR;
            beyond_tile       <= TILE_FLOOR;
            pushing_box       <= 1'b0;

            wr0_en            <= 1'b0;
            wr1_en            <= 1'b0;
            wr2_en            <= 1'b0;
            wr0_addr          <= 6'd0;
            wr1_addr          <= 6'd0;
            wr2_addr          <= 6'd0;
            wr0_data          <= TILE_FLOOR;
            wr1_data          <= TILE_FLOOR;
            wr2_data          <= TILE_FLOOR;
            wr_step           <= 2'd0;

            win_idx           <= 6'd0;
            saw_unsolved_switch <= 1'b0;
        end else begin
            // Default single-cycle pulses
            logic_wren <= 1'b0;
            update     <= 1'b0;

            case (state)
                S_IDLE: begin
                    if (load_level) begin
                        scan_row         <= 3'd0;
                        scan_col         <= 3'd0;
                        player_on_switch <= 1'b0;
                        level_won        <= 1'b0;
                        state            <= S_SCAN_SET_ADDR;
                    end else if (move_up || move_down || move_left || move_right) begin
                        if (move_up) begin
                            dx <= 4'sd0;  dy <= -4'sd1;
                        end else if (move_down) begin
                            dx <= 4'sd0;  dy <=  4'sd1;
                        end else if (move_left) begin
                            dx <= -4'sd1; dy <=  4'sd0;
                        end else begin
                            dx <=  4'sd1; dy <=  4'sd0;
                        end
                        state <= S_CHECK_ADJ;
                    end
                end

                // Scan 7x7 grid to locate player position
                S_SCAN_SET_ADDR: begin
                    logic_addr <= to_addr(scan_col, scan_row);
                    state      <= S_SCAN_WAIT_RAM;
                end

                S_SCAN_WAIT_RAM: begin
                    // altsyncram registers address on posedge; data q appears on next posedge
                    state <= S_SCAN_EVAL;
                end

                S_SCAN_EVAL: begin
                    if (logic_q == TILE_PLAYER) begin
                        px               <= scan_col;
                        py               <= scan_row;
                        player_on_switch <= 1'b0;
                    end

                    if (scan_col == 3'd6) begin
                        scan_col <= 3'd0;
                        if (scan_row == 3'd6) begin
                            win_idx             <= 6'd0;
                            saw_unsolved_switch <= 1'b0;
                            state               <= S_WIN_SCAN_ADDR;
                        end else begin
                            scan_row <= scan_row + 3'd1;
                            state    <= S_SCAN_SET_ADDR;
                        end
                    end else begin
                        scan_col <= scan_col + 3'd1;
                        state    <= S_SCAN_SET_ADDR;
                    end
                end

                // Compute adjacent target tile and read from RAM
                S_CHECK_ADJ: begin
                    tx          <= px_s + dx;
                    ty          <= py_s + dy;
                    pushing_box <= 1'b0;
                    wr0_en      <= 1'b0;
                    wr1_en      <= 1'b0;
                    wr2_en      <= 1'b0;

                    if (!in_bounds(px_s + dx, py_s + dy)) begin
                        state <= S_IDLE;
                    end else begin
                        logic_addr <= to_addr((px_s + dx), (py_s + dy));
                        state      <= S_WAIT_ADJ;
                    end
                end

                S_WAIT_ADJ: begin
                    state <= S_EVAL_ADJ;
                end

                S_EVAL_ADJ: begin
                    target_tile <= logic_q;

                    case (logic_q)
                        TILE_WALL: begin
                            state <= S_IDLE;
                        end

                        TILE_FLOOR, TILE_SWITCH: begin
                            // Simple step into empty floor or switch
                            // 1) Restore tile player is leaving
                            wr0_en   <= 1'b1;
                            wr0_addr <= to_addr(px, py);
                            wr0_data <= player_on_switch ? TILE_SWITCH : TILE_FLOOR;

                            // 2) Move player onto target tile
                            wr1_en   <= 1'b1;
                            wr1_addr <= to_addr(tx[2:0], ty[2:0]);
                            wr1_data <= TILE_PLAYER;

                            player_on_switch <= (logic_q == TILE_SWITCH);
                            px               <= tx[2:0];
                            py               <= ty[2:0];
                            wr_step          <= 2'd0;
                            state            <= S_APPLY_WRITES;
                        end

                        TILE_BOX, TILE_BOX_SW: begin
                            // Check tile beyond the box
                            pushing_box <= 1'b1;
                            bx          <= tx + dx;
                            by          <= ty + dy;
                            if (!in_bounds(tx + dx, ty + dy)) begin
                                state <= S_IDLE;
                            end else begin
                                state <= S_CHECK_BEYOND;
                            end
                        end

                        default: begin
                            state <= S_IDLE;
                        end
                    endcase
                end

                S_CHECK_BEYOND: begin
                    logic_addr <= to_addr(bx[2:0], by[2:0]);
                    state      <= S_WAIT_BEYOND;
                end

                S_WAIT_BEYOND: begin
                    state <= S_EVAL_BEYOND;
                end

                S_EVAL_BEYOND: begin
                    beyond_tile <= logic_q;

                    // Box can only be pushed onto empty floor (0) or empty switch (2)
                    if (logic_q == TILE_FLOOR || logic_q == TILE_SWITCH) begin
                        // 1) Tile player vacates
                        wr0_en   <= 1'b1;
                        wr0_addr <= to_addr(px, py);
                        wr0_data <= player_on_switch ? TILE_SWITCH : TILE_FLOOR;

                        // 2) Player steps into box's old tile (which becomes player tile)
                        wr1_en   <= 1'b1;
                        wr1_addr <= to_addr(tx[2:0], ty[2:0]);
                        wr1_data <= TILE_PLAYER;

                        // 3) Box moves into beyond tile (box-on-switch if beyond was switch, else box)
                        wr2_en   <= 1'b1;
                        wr2_addr <= to_addr(bx[2:0], by[2:0]);
                        wr2_data <= (logic_q == TILE_SWITCH) ? TILE_BOX_SW : TILE_BOX;

                        // Player is now on the tile the box left:
                        // if box was on a switch (TILE_BOX_SW), player now stands on that switch!
                        player_on_switch <= (target_tile == TILE_BOX_SW);
                        px               <= tx[2:0];
                        py               <= ty[2:0];
                        wr_step          <= 2'd0;
                        state            <= S_APPLY_WRITES;
                    end else begin
                        state <= S_IDLE;
                    end
                end

                S_APPLY_WRITES: begin
                    case (wr_step)
                        2'd0: begin
                            if (wr0_en) begin
                                logic_addr <= wr0_addr;
                                logic_data <= wr0_data;
                                logic_wren <= 1'b1;
                            end
                            wr_step <= 2'd1;
                        end
                        2'd1: begin
                            if (wr1_en) begin
                                logic_addr <= wr1_addr;
                                logic_data <= wr1_data;
                                logic_wren <= 1'b1;
                            end
                            wr_step <= 2'd2;
                        end
                        2'd2: begin
                            if (wr2_en) begin
                                logic_addr <= wr2_addr;
                                logic_data <= wr2_data;
                                logic_wren <= 1'b1;
                            end
                            win_idx             <= 6'd0;
                            saw_unsolved_switch <= 1'b0;
                            state               <= S_WIN_SCAN_ADDR;
                        end
                        default: state <= S_WIN_SCAN_ADDR;
                    endcase
                end

                // Check all 49 tiles: won if no empty switches (TILE_SWITCH) remain
                S_WIN_SCAN_ADDR: begin
                    logic_addr <= win_idx;
                    state      <= S_WIN_WAIT_RAM;
                end

                S_WIN_WAIT_RAM: begin
                    state <= S_WIN_EVAL;
                end

                S_WIN_EVAL: begin
                    if (logic_q == TILE_SWITCH) begin
                        saw_unsolved_switch <= 1'b1;
                    end

                    if (win_idx == 6'd48) begin
						  //added so it doesnt account for player on switch
                        level_won <= !(saw_unsolved_switch ||
											(logic_q == TILE_SWITCH) ||
												player_on_switch);
                        state     <= S_DONE;
                    end else begin
                        win_idx <= win_idx + 6'd1;
                        state   <= S_WIN_SCAN_ADDR;
                    end
                end

                S_DONE: begin
                    update <= 1'b1;
                    state  <= S_IDLE;
                end

                default: begin
                    state <= S_IDLE;
                end
            endcase
        end
    end

endmodule