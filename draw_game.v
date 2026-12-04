module draw_game (
	input wire clk,
	input wire rst,
	input wire start,
	input wire [2:0] level_sel,
	input wire [2:0] q_lvl1,
	input wire [2:0] q_lvl2,
	input wire [2:0] q_lvl3,
	input wire [2:0] q_lvl4,
	input wire [2:0] q_lvl5,
	
	output wire [5:0] level_addr,
	output wire drawing_out,
	output reg [14:0] mem_addr,
	output reg [23:0] mem_data,
	output reg write_en
);
	// Screen:			160x120 virtual pixels
	// Tile:				16x16 virtual pixels
	// Playing Grid:	7x7 tiles / 112x112 virtual pixels
	
	

	// Screen offsets for a centered grid
	localparam X_OFF = 24; // (160 - 112) / 2
	localparam Y_OFF = 4;  // (120 - 112) / 2
	
	// Virtual x and y pos for easier calculations and later converted back to the addr
	reg [7:0] vx;
	reg [6:0] vy;
	reg drawing; // Enable reg for iterating
	
	assign drawing_out = drawing;
	
	// Checks if current x and y values are inside the grid
	wire inside_grid = (vx >= X_OFF) && (vx < X_OFF + 112) && (vy >= Y_OFF) && (vy < Y_OFF + 112);
	
	// x and y pos relative to grid start pos
	wire [7:0] grid_x = vx - X_OFF;
	wire [6:0] grid_y = vy - Y_OFF;
	
	// Current tile
	wire [2:0] tile_col = grid_x / 16;
	wire [2:0] tile_row = grid_y / 16;
	
	// Current virtual pixel within tile
	wire [3:0] pix_x = grid_x % 16;
	wire [3:0] pix_y = grid_y % 16;
	
	// Converts tile row and col to addr for the .mif
	assign level_addr = tile_row * 7 + tile_col;
	
	// Duplicate regs used to hold values for the next clock cycle (for delay 1)
	reg drawing_d1;
	reg inside_grid_d1;
	reg [7:0] vx_d1;
	reg [6:0] vy_d1;
	reg [7:0] sprite_addr_d1;
	reg [2:0] level_sel_d1;
	
	/*
	 * Always block for incrementing vx and vy.
	 * Increments x until it reaches end of screen, then resets to zero while incrementing y.
	 */
	always @(posedge clk or negedge rst) begin
		if (rst == 1'b0) begin
			vx <= 8'd0;
			vy <= 7'd0;
			drawing <= 1'b0;
			drawing_d1 <= 1'b0;
			inside_grid_d1 <= 1'b0;
			vx_d1 <= 8'd0;
			vy_d1 <= 7'd0;
			sprite_addr_d1 <= 8'd0;
			level_sel_d1 <= 3'd0;
		end
		else begin
			drawing_d1 <= drawing;
			inside_grid_d1 <= inside_grid;
			vx_d1 <= vx;
			vy_d1 <= vy;
			sprite_addr_d1 <= pix_y * 16 + pix_x; // Converts the current pixel to adress for the T_x.mif files
			level_sel_d1 <= level_sel;
			
			if (drawing == 1'b0) begin
				if (start) begin
					vx <= 8'd0;
					vy <= 7'd0;
					drawing <= 1'b1;
				end
			end
			else begin
				if (vx == 8'd159) begin
					vx <= 8'd0;
					if (vy == 7'd119) begin
						vy <= 7'd0;
						drawing <= 1'b0;
					end
					else begin
						vy <= vy+ 7'd1;
					end
				end
				else begin
					vx <= vx + 8'd1;
				end
			end
		end
	end
	
	// Picks correct tile based on current level
	reg [2:0] selected_tile;
	always @(*) begin
		case (level_sel_d1)
			3'd0: selected_tile = q_lvl1;
			3'd1: selected_tile = q_lvl2;
			3'd2: selected_tile = q_lvl3;
			3'd3: selected_tile = q_lvl4;
			3'd4: selected_tile = q_lvl5;
			
			default: selected_tile = q_lvl1;
		endcase
	end
	
	wire [23:0] color_floor, color_wall, color_switch, color_box, color_player, color_box_final;
	
	reg drawing_d2;
	reg inside_grid_d2;
	reg [7:0] vx_d2;
	reg [6:0] vy_d2;
	reg [2:0] tile_d2;
	
	T_floor u_floor (.clock(clk), .address(sprite_addr_d1), .q(color_floor));
	T_wall u_wall (.clock(clk), .address(sprite_addr_d1), .q(color_wall));
	T_switch u_switch (.clock(clk), .address(sprite_addr_d1), .q(color_switch));
	T_box u_box (.clock(clk), .address(sprite_addr_d1), .q(color_box));
	T_player u_player (.clock(clk), .address(sprite_addr_d1), .q(color_player));
	T_box_final u_box_final (.clock(clk), .address(sprite_addr_d1), .q(color_box_final));
	
	
	always @(posedge clk or negedge rst) begin
		if (rst == 1'b0) begin
			drawing_d2 <= 1'b0;
			inside_grid_d2 <= 1'b0;
			vx_d2 <= 8'd0;
			vy_d2 <= 7'd0;
			tile_d2 <= 3'd0;
			mem_addr <= 15'd0;
			mem_data <= 24'd0;
			write_en <= 1'b0;
		end
		else begin
			drawing_d2 <= drawing_d1;
			inside_grid_d2 <= inside_grid_d1;
			vx_d2 <= vx_d1;
			vy_d2 <= vy_d1;
			tile_d2 <= selected_tile;
			
			mem_addr <= vx_d2 * 120  + vy_d2; // Converts virtual pixel to memory address
			write_en <= drawing_d2; // Enables writing
			
			if (inside_grid_d2 == 1'b0) begin
				mem_data <= 24'h000000; // Color outside of grid
			end
			else begin
				case (tile_d2)
					3'd0: mem_data <= color_floor;
					3'd1: mem_data <= color_wall;
					3'd2: mem_data <= color_switch;
					3'd3: mem_data <= color_box;
					3'd4: mem_data <= color_player;
					3'd5: mem_data <= color_box_final;
					
					default: mem_data <= color_floor;
				endcase
			end
		end
	end
	
endmodule