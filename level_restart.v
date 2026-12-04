module level_restart (
    input wire clk, rst, start,
    input wire [2:0] level_sel,
    output reg busy, done,
    output reg [5:0] addr,
    output reg [2:0] data,
    output wire wren
);
    reg [2:0] saved_level;
    assign wren = busy;
    always @(*) begin
        data = 3'd1;
        case (saved_level)
            3'd0: begin
                case (addr)
                    6'd8, 6'd9, 6'd10, 6'd11, 6'd12, 6'd15, 6'd16, 6'd17, 6'd18, 6'd19, 6'd22, 6'd23, 6'd24, 6'd25, 6'd29, 6'd30, 6'd31, 6'd33, 6'd37, 6'd38: data = 3'd0;
                    6'd0, 6'd1, 6'd2, 6'd3, 6'd4, 6'd5, 6'd6, 6'd7, 6'd13, 6'd14, 6'd20, 6'd21, 6'd27, 6'd28, 6'd32, 6'd34, 6'd35, 6'd39, 6'd41, 6'd42, 6'd43, 6'd44, 6'd45, 6'd46, 6'd47, 6'd48: data = 3'd1;
                    6'd40: data = 3'd2;
                    6'd26: data = 3'd3;
                    6'd36: data = 3'd4;
                    default: data = 3'd1;
                endcase
            end
            3'd1: begin
                case (addr)
                    6'd18, 6'd22, 6'd31, 6'd33: data = 3'd0;
                    6'd0, 6'd1, 6'd2, 6'd3, 6'd4, 6'd5, 6'd6, 6'd7, 6'd8, 6'd9, 6'd11, 6'd12, 6'd13, 6'd14, 6'd15, 6'd19, 6'd20, 6'd21, 6'd27, 6'd28, 6'd34, 6'd35, 6'd36, 6'd37, 6'd38, 6'd40, 6'd41, 6'd42, 6'd43, 6'd44, 6'd45, 6'd46, 6'd47, 6'd48: data = 3'd1;
                    6'd10, 6'd16, 6'd26, 6'd29, 6'd39: data = 3'd2;
                    6'd17, 6'd23, 6'd25, 6'd30, 6'd32: data = 3'd3;
                    6'd24: data = 3'd4;
                    default: data = 3'd1;
                endcase
            end
            3'd2: begin
                case (addr)
                    6'd8, 6'd10, 6'd11, 6'd12, 6'd15, 6'd18, 6'd22, 6'd23, 6'd26, 6'd32, 6'd33, 6'd36, 6'd40: data = 3'd0;
                    6'd0, 6'd1, 6'd2, 6'd3, 6'd4, 6'd5, 6'd6, 6'd7, 6'd13, 6'd14, 6'd20, 6'd21, 6'd27, 6'd28, 6'd31, 6'd34, 6'd35, 6'd41, 6'd42, 6'd43, 6'd44, 6'd45, 6'd46, 6'd47, 6'd48: data = 3'd1;
                    6'd9, 6'd19, 6'd29, 6'd37, 6'd39: data = 3'd2;
                    6'd16, 6'd17, 6'd25, 6'd30, 6'd38: data = 3'd3;
                    6'd24: data = 3'd4;
                    default: data = 3'd1;
                endcase
            end
            3'd3: begin
                case (addr)
                    6'd8, 6'd11, 6'd12, 6'd15, 6'd16, 6'd18, 6'd23, 6'd26, 6'd29, 6'd32, 6'd33, 6'd36, 6'd37, 6'd39, 6'd40: data = 3'd0;
                    6'd0, 6'd1, 6'd2, 6'd3, 6'd4, 6'd5, 6'd6, 6'd7, 6'd10, 6'd13, 6'd14, 6'd20, 6'd21, 6'd22, 6'd27, 6'd28, 6'd31, 6'd34, 6'd35, 6'd41, 6'd42, 6'd43, 6'd44, 6'd45, 6'd46, 6'd47, 6'd48: data = 3'd1;
                    6'd9, 6'd19, 6'd38: data = 3'd2;
                    6'd17, 6'd25, 6'd30: data = 3'd3;
                    6'd24: data = 3'd4;
                    default: data = 3'd1;
                endcase
            end
            3'd4: begin
                case (addr)
                    6'd8, 6'd9, 6'd16, 6'd17, 6'd23, 6'd25, 6'd26, 6'd29, 6'd31, 6'd33, 6'd37, 6'd38, 6'd40: data = 3'd0;
                    6'd0, 6'd1, 6'd2, 6'd3, 6'd4, 6'd5, 6'd6, 6'd7, 6'd13, 6'd14, 6'd19, 6'd20, 6'd21, 6'd27, 6'd28, 6'd30, 6'd32, 6'd34, 6'd35, 6'd41, 6'd42, 6'd43, 6'd44, 6'd45, 6'd46, 6'd47, 6'd48: data = 3'd1;
                    6'd10, 6'd12, 6'd36, 6'd39: data = 3'd2;
                    6'd11, 6'd18, 6'd22, 6'd24: data = 3'd3;
                    6'd15: data = 3'd4;
                    default: data = 3'd1;
                endcase
            end
            default: data = 3'd1;
        endcase
    end
    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            busy <= 0;
            done <= 0;
            addr <= 0;
            saved_level <= 0;
        end else begin
            done <= 0;
            if (!busy) begin
                if (start) begin
                    saved_level <= level_sel;
                    addr <= 0;
                    busy <= 1;
                end
            end else if (addr == 6'd48) begin
                busy <= 0;
                done <= 1;
            end else begin
                addr <= addr + 6'd1;
            end
        end
    end
endmodule
