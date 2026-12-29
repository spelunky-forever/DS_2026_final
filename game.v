// Each lane is a seven-slot shift register. Adjacent slots are 60 px
// apart, so only slot 6 can intersect the inclusive 40 px hit window.
module judge(input [2:0] kind, input [3:0] phase, input press,
             output reg remove, output reg [1:0] verdict,
             output reg signed [4:0] points);
    // verdict: none, perfect, good, miss/trap. Points in units of 50.
    wire perfect = phase >= 7 && phase <= 11;
    always @* begin
        remove = 0;
        verdict = 0;
        points = 0;
        if (kind != 0) begin
            if (press && phase >= 4) begin
                remove = 1;
                if (kind == 2) begin
                    points = -2;
                    verdict = 3;
                end else begin
                    verdict = perfect ? 1 : 2;
                    points = (kind == 3) ? (perfect ? 4 : 2) : (perfect ? 2 : 1);
                end
            end else if (phase == 14) begin
                remove = 1;
                if (kind != 2) verdict = 3;
            end
        end
    end
endmodule

module game(input clk, reset, frame, start, input [1:0] press,
            output reg [1:0] state, output reg [3:0] phase,
            output reg [20:0] left, right, output reg [15:0] score,
            output reg [1:0] feedback_l, feedback_r, output reg [7:0] beat);
    localparam IDLE=0, PLAY=1, DONE=2;
    // Eighth notes. Left/right digits: rest, normal, trap, bonus, hidden.
    function [5:0] chart;
        input [7:0] index;
        begin
            case(index)
                0: chart = 6'o10;
                2: chart = 6'o01;
                4: chart = 6'o10;
                6: chart = 6'o01;
                8: chart = 6'o11;
                10: chart = 6'o10;
                11: chart = 6'o01;
                13: chart = 6'o10;
                14: chart = 6'o11;
                16: chart = 6'o01;
                18: chart = 6'o10;
                20: chart = 6'o03;
                22: chart = 6'o30;
                24: chart = 6'o10;
                25: chart = 6'o10;
                26: chart = 6'o01;
                27: chart = 6'o01;
                28: chart = 6'o11;
                30: chart = 6'o33;
                32: chart = 6'o12;
                34: chart = 6'o21;
                36: chart = 6'o02;
                37: chart = 6'o10;
                38: chart = 6'o20;
                39: chart = 6'o01;
                40: chart = 6'o13;
                42: chart = 6'o31;
                44: chart = 6'o22;
                46: chart = 6'o11;
                48: chart = 6'o40;
                50: chart = 6'o04;
                52: chart = 6'o10;
                53: chart = 6'o04;
                54: chart = 6'o40;
                55: chart = 6'o01;
                56: chart = 6'o44;
                58: chart = 6'o11;
                60: chart = 6'o40;
                61: chart = 6'o04;
                62: chart = 6'o33;
                64: chart = 6'o10;
                65: chart = 6'o01;
                66: chart = 6'o10;
                67: chart = 6'o01;
                68: chart = 6'o20;
                69: chart = 6'o03;
                70: chart = 6'o30;
                71: chart = 6'o02;
                72: chart = 6'o41;
                74: chart = 6'o14;
                76: chart = 6'o32;
                78: chart = 6'o23;
                80: chart = 6'o11;
                82: chart = 6'o10;
                83: chart = 6'o10;
                84: chart = 6'o01;
                85: chart = 6'o01;
                86: chart = 6'o11;
                88: chart = 6'o42;
                90: chart = 6'o24;
                92: chart = 6'o33;
                94: chart = 6'o11;
                96: chart = 6'o30;
                97: chart = 6'o04;
                98: chart = 6'o20;
                99: chart = 6'o01;
                100: chart = 6'o03;
                101: chart = 6'o40;
                102: chart = 6'o02;
                103: chart = 6'o10;
                104: chart = 6'o11;
                106: chart = 6'o44;
                108: chart = 6'o12;
                109: chart = 6'o21;
                110: chart = 6'o33;
                112: chart = 6'o10;
                113: chart = 6'o01;
                114: chart = 6'o11;
                116: chart = 6'o40;
                117: chart = 6'o04;
                118: chart = 6'o44;
                120: chart = 6'o32;
                121: chart = 6'o23;
                122: chart = 6'o11;
                124: chart = 6'o33;
                126: chart = 6'o33;
                default: chart = 0;
            endcase
        end
    endfunction
    wire [5:0] spawn = chart(beat);
    wire drop_l, drop_r;
    wire [1:0] vl, vr;
    wire signed [4:0] dl, dr;
    judge jl(left[20:18],phase,press[0],drop_l,vl,dl);
    judge jr(right[20:18],phase,press[1],drop_r,vr,dr);
    wire signed [17:0] total = $signed({2'b0,score}) + (dl + dr) * 18'sd50;
    reg [4:0] timer_l, timer_r;
    always @(posedge clk) begin
        if (reset || start) begin
            state <= reset ? IDLE : PLAY;
            phase <= 0;
            beat <= 0;
            left <= 0;
            right <= 0;
            score <= 0;
            feedback_l <= 0;
            feedback_r <= 0;
            timer_l <= 0;
            timer_r <= 0;
        end else if (frame) begin
            // Sized literals avoid Quartus 10230 (32-bit to N-bit truncation) warnings.
            if (timer_l != 0) timer_l <= timer_l - 5'd1;
            else feedback_l <= 0;
            if (timer_r != 0) timer_r <= timer_r - 5'd1;
            else feedback_r <= 0;
            if (state == PLAY) begin
                score <= total < 0 ? 16'd0 : total[15:0];
                if (vl != 0) begin feedback_l <= vl; timer_l <= 5'd13; end
                if (vr != 0) begin feedback_r <= vr; timer_r <= 5'd13; end
                if (phase == 14) begin
                    phase <= 4'd0;
                    left <= {left[17:0],spawn[5:3]};
                    right <= {right[17:0],spawn[2:0]};
                    if (beat < 8'd128) beat <= beat + 8'd1;
                end else begin
                    phase <= phase + 4'd1;
                    if (drop_l) left[20:18] <= 0;
                    if (drop_r) right[20:18] <= 0;
                end
                if (beat == 128 && left == 0 && right == 0) state <= DONE;
            end
        end
    end
endmodule
