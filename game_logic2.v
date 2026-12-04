module game_logic2 (
	input  wire       clk,
	input  wire       rst,
	input  wire       load_level,
	input  wire       move_up,
	input  wire       move_down,
	input  wire       move_left,
	input  wire       move_right,
	input  wire [2:0] logic_q,

	output reg  [5:0] logic_addr,
	output reg  [2:0] logic_data,
	output reg        logic_wren,

	output reg        update,
	output reg        level_won
);
	// States:
	// 0 = IDLE
	// 1 = SCAN_SET
	// 2 = SCAN_READ
	// 3 = NEXT_SET
	// 4 = NEXT_READ
	// 5 = PUSH_SET
	// 6 = PUSH_READ
	// 7 = WRITE
	// 8 = WIN_SET
	// 9 = WIN_READ
	//
	// Tiles:
	// 0 = floor, 1 = wall, 2 = switch, 3 = box, 4 = player, 5 = box on switch

	reg [3:0] S;
	reg [3:0] NS;

	reg [5:0] idx;

	reg [2:0]  player_row;
	reg [2:0]  player_col;
	reg [48:0] switch_mask;

	reg signed [3:0] step_row, step_col;
	reg signed [3:0] next_row, next_col;
	reg signed [3:0] push_row, push_col;

	reg       push_box;
	reg [2:0] beyond_tile;
	reg [1:0] write_step;
	reg       any_uncovered_switch;

	wire [5:0] old_addr  = player_row * 7 + player_col;
	wire [5:0] next_addr = next_row[2:0] * 7 + next_col[2:0];
	wire [5:0] push_addr = push_row[2:0] * 7 + push_col[2:0];

	// 1. State register
	always @(posedge clk or negedge rst) begin
		if (rst == 1'b0)
			S <= 4'd0;
		else
			S <= NS;
	end

	// 2. Combinational next-state logic (default NS = S prevents latches)
	always @(*) begin
		NS = S;

		case (S)
			4'd0: begin // IDLE
				if (load_level)
					NS = 4'd1;
				else if (move_up || move_down || move_left || move_right)
					NS = 4'd3;
			end

			4'd1: begin // SCAN_SET
				NS = 4'd2;
			end

			4'd2: begin // SCAN_READ
				if (idx == 6'd48)
					NS = 4'd0;
				else
					NS = 4'd1;
			end

			4'd3: begin // NEXT_SET
				if (next_row < 4'sd0 || next_row > 4'sd6 || next_col < 4'sd0 || next_col > 4'sd6)
					NS = 4'd0;
				else
					NS = 4'd4;
			end

			4'd4: begin // NEXT_READ
				if (logic_q == 3'd0 || logic_q == 3'd2)
					NS = 4'd7;
				else if (logic_q == 3'd3 || logic_q == 3'd5) begin
					if (push_row < 4'sd0 || push_row > 4'sd6 || push_col < 4'sd0 || push_col > 4'sd6)
						NS = 4'd0;
					else
						NS = 4'd5;
				end
				else
					NS = 4'd0;
			end

			4'd5: begin // PUSH_SET
				NS = 4'd6;
			end

			4'd6: begin // PUSH_READ
				if (logic_q == 3'd0 || logic_q == 3'd2)
					NS = 4'd7;
				else
					NS = 4'd0;
			end

			4'd7: begin // WRITE
				if (write_step == 2'd2)
					NS = 4'd8;
				else
					NS = 4'd7;
			end

			4'd8: begin // WIN_SET
				NS = 4'd9;
			end

			4'd9: begin // WIN_READ
				if (idx == 6'd48)
					NS = 4'd0;
				else
					NS = 4'd8;
			end

			default: NS = 4'd0;
		endcase
	end

	// 3. Sequential datapath & output register updates
	always @(posedge clk or negedge rst) begin
		if (rst == 1'b0) begin
			idx                  <= 6'd0;
			logic_addr           <= 6'd0;
			logic_data           <= 3'd0;
			logic_wren           <= 1'b0;
			update               <= 1'b0;
			level_won            <= 1'b0;
			player_row           <= 3'd0;
			player_col           <= 3'd0;
			switch_mask          <= 49'd0;
			step_row             <= 4'sd0;
			step_col             <= 4'sd0;
			next_row             <= 4'sd0;
			next_col             <= 4'sd0;
			push_row             <= 4'sd0;
			push_col             <= 4'sd0;
			push_box             <= 1'b0;
			beyond_tile          <= 3'd0;
			write_step           <= 2'd0;
			any_uncovered_switch <= 1'b0;
		end
		else begin
			logic_wren <= 1'b0;
			update     <= 1'b0;

			case (S)
				4'd0: begin // IDLE
					if (load_level) begin
						idx         <= 6'd0;
						switch_mask <= 49'd0;
						level_won   <= 1'b0;
					end
					else if (move_up || move_down || move_left || move_right) begin
						if (move_up) begin
							step_row <= -4'sd1;
							step_col <=  4'sd0;
							next_row <= {1'b0, player_row} - 4'sd1;
							next_col <= {1'b0, player_col};
							push_row <= {1'b0, player_row} - 4'sd2;
							push_col <= {1'b0, player_col};
						end
						else if (move_down) begin
							step_row <=  4'sd1;
							step_col <=  4'sd0;
							next_row <= {1'b0, player_row} + 4'sd1;
							next_col <= {1'b0, player_col};
							push_row <= {1'b0, player_row} + 4'sd2;
							push_col <= {1'b0, player_col};
						end
						else if (move_left) begin
							step_row <=  4'sd0;
							step_col <= -4'sd1;
							next_row <= {1'b0, player_row};
							next_col <= {1'b0, player_col} - 4'sd1;
							push_row <= {1'b0, player_row};
							push_col <= {1'b0, player_col} - 4'sd2;
						end
						else begin
							step_row <=  4'sd0;
							step_col <=  4'sd1;
							next_row <= {1'b0, player_row};
							next_col <= {1'b0, player_col} + 4'sd1;
							push_row <= {1'b0, player_row};
							push_col <= {1'b0, player_col} + 4'sd2;
						end

						push_box <= 1'b0;
					end
				end

				4'd1: begin // SCAN_SET
					logic_addr <= idx;
				end

				4'd2: begin // SCAN_READ
					if (logic_q == 3'd4) begin
						player_row <= idx / 7;
						player_col <= idx % 7;
					end
					if (logic_q == 3'd2 || logic_q == 3'd5) begin
						switch_mask[idx] <= 1'b1;
					end

					if (idx == 6'd48)
						idx <= 6'd0;
					else
						idx <= idx + 6'd1;
				end

				4'd3: begin // NEXT_SET
					if (next_row >= 4'sd0 && next_row <= 4'sd6 && next_col >= 4'sd0 && next_col <= 4'sd6)
						logic_addr <= next_addr;
				end

				4'd4: begin // NEXT_READ
					if (logic_q == 3'd0 || logic_q == 3'd2) begin
						push_box   <= 1'b0;
						write_step <= 2'd0;
					end
					else if (logic_q == 3'd3 || logic_q == 3'd5) begin
						if (push_row >= 4'sd0 && push_row <= 4'sd6 && push_col >= 4'sd0 && push_col <= 4'sd6)
							push_box <= 1'b1;
					end
				end

				4'd5: begin // PUSH_SET
					logic_addr <= push_addr;
				end

				4'd6: begin // PUSH_READ
					if (logic_q == 3'd0 || logic_q == 3'd2) begin
						beyond_tile <= logic_q;
						write_step  <= 2'd0;
					end
				end

				4'd7: begin // WRITE
					case (write_step)
						2'd0: begin
							if (push_box) begin
								logic_addr <= push_addr;
								logic_data <= (beyond_tile == 3'd2) ? 3'd5 : 3'd3;
								logic_wren <= 1'b1;
								write_step <= 2'd1;
							end
							else begin
								logic_addr <= next_addr;
								logic_data <= 3'd4;
								logic_wren <= 1'b1;
								write_step <= 2'd2;
							end
						end

						2'd1: begin
							logic_addr <= next_addr;
							logic_data <= 3'd4;
							logic_wren <= 1'b1;
							write_step <= 2'd2;
						end

						2'd2: begin
							logic_addr <= old_addr;
							logic_data <= switch_mask[old_addr] ? 3'd2 : 3'd0;
							logic_wren <= 1'b1;

							player_row <= next_row[2:0];
							player_col <= next_col[2:0];
							update     <= 1'b1;

							idx                  <= 6'd0;
							any_uncovered_switch <= 1'b0;
							write_step           <= 2'd0;
						end

						default: write_step <= 2'd0;
					endcase
				end

				4'd8: begin // WIN_SET
					logic_addr <= idx;
				end

				4'd9: begin // WIN_READ
					if (idx == 6'd48) begin
						if (switch_mask != 49'd0) begin
							level_won <= ~(any_uncovered_switch ||
							               (switch_mask[idx] && (logic_q != 3'd5)));
						end
						else begin
							level_won <= 1'b0;
						end
						idx <= 6'd0;
					end
					else begin
						if (switch_mask[idx] && (logic_q != 3'd5)) begin
							any_uncovered_switch <= 1'b1;
						end
						idx <= idx + 6'd1;
					end
				end

				default: idx <= 6'd0;
			endcase
		end
	end
endmodule