module button #(parameter LIMIT=99999)(input clk, raw, output reg level=0, output reg rise=0);
    reg meta=0, synced=0;
    localparam COUNT_BITS = LIMIT > 0 ? $clog2(LIMIT + 1) : 1;
    reg [COUNT_BITS-1:0] count=0;
    always @(posedge clk) begin
        meta <= raw;
        synced <= meta;
        rise <= 0;
        if (level == synced) count <= 0;
        else if (count == LIMIT) begin
            count <= 0;
            level <= synced;
            rise <= synced;
        // Use 1-bit literal to avoid 32-bit width truncation warnings.
        end else count <= count + 1'b1;
    end
endmodule

// Sequential double dabble, latch all digits together.
// Initialize registers to prevent X-propagation on HEX outputs at simulation start.
module decimal_score(input clk, input [15:0] value, output reg [23:0] digits=0);
    reg [15:0] bits=0;
    reg [23:0] acc=0, adjusted;
    reg [4:0] step=0;
    integer i;
    always @* begin
        adjusted = acc;
        for(i=0;i<6;i=i+1)
            if(acc[i*4+:4]>=5) adjusted[i*4+:4]=acc[i*4+:4]+4'd3;
    end
    always @(posedge clk) begin
        if(step==0) begin
            digits <= acc;
            acc <= 0;
            bits <= value;
            step <= 5'd16;
        end else begin
            acc <= {adjusted[22:0],bits[15]};
            bits <= bits << 1;
            step <= step - 5'd1;
        end
    end
endmodule

// LIMIT counts from zero, so 99999 means 2 ms at 50 MHz.
module pulse #(parameter integer BUTTON_LIMIT=99999)(
             input MAX10_CLK1_50, input [1:0] KEY, SW,
             output [7:0] HEX0,HEX1,HEX2,HEX3,HEX4,HEX5,
             // Default sync signals high (inactive) and RGB dark before first pixel clock.
             output [5:0] LEDR, output reg VGA_HS=1, VGA_VS=1,
             output reg [3:0] VGA_R=0, VGA_G=0, VGA_B=0);
    wire clk=MAX10_CLK1_50;
    reg pixel=0;
    reg [9:0] x=0,y=0;
    wire frame=pixel && x==799 && y==479;
    always @(posedge clk) begin
        pixel <= ~pixel;
        if(pixel) begin
            x <= x==10'd799 ? 10'd0 : x + 10'd1;
            if(x==10'd799) y <= y==10'd524 ? 10'd0 : y + 10'd1;
        end
    end

    wire reset_sw, start;
    wire [1:0] hit;
    button #(.LIMIT(BUTTON_LIMIT)) b0(clk,SW[0],reset_sw,);
    button #(.LIMIT(BUTTON_LIMIT)) b1(clk,SW[1],,start);
    button #(.LIMIT(BUTTON_LIMIT)) bl(clk,~KEY[0],,hit[0]);
    button #(.LIMIT(BUTTON_LIMIT)) br(clk,~KEY[1],,hit[1]);
    reg boot=1;
    wire reset=boot || reset_sw;
    reg [1:0] pending=0;
    always @(posedge clk) begin
        boot <= 0;
        if(reset || start || frame) pending <= 0;
        else pending <= pending | hit;
    end
    wire [1:0] state,fl,fr;
    wire [3:0] phase;
    wire [20:0] left,right;
    wire [15:0] score;
    wire [7:0] beat;
    game core(clk,reset,frame,start,pending|hit,state,phase,left,right,score,fl,fr,beat);
    assign LEDR={fr==3,fr==2,fr==1,fl==3,fl==2,fl==1};
    wire [23:0] digits;
    decimal_score convert(clk,score,digits);
    function [7:0] seg;
        input [3:0] n;
        begin
            case(n)
                0: seg=8'hc0; 1: seg=8'hf9; 2: seg=8'ha4; 3: seg=8'hb0;
                4: seg=8'h99; 5: seg=8'h92; 6: seg=8'h82; 7: seg=8'hf8;
                8: seg=8'h80; 9: seg=8'h90; default: seg=8'hff;
            endcase
        end
    endfunction
    assign HEX0=seg(digits[0+:4]);
    assign HEX1=seg(digits[4+:4]);
    assign HEX2=seg(digits[8+:4]);
    assign HEX3=seg(digits[12+:4]);
    assign HEX4=seg(digits[16+:4]);
    assign HEX5=seg(digits[20+:4]);

    // Render six 24 x 44 segment digits in the side panel.
    function numeral;
        input [7:0] mask;
        input [9:0] u,v;
        begin
            numeral=0;
            if(u<24 && v<44) begin
                if(v<4) numeral=~mask[0];
                else if(v>=40) numeral=~mask[3];
                else if(v>=20 && v<24) numeral=~mask[6];
                else if(u<4) numeral=v<20 ? ~mask[5] : ~mask[4];
                else if(u>=20) numeral=v<20 ? ~mask[1] : ~mask[2];
            end
        end
    endfunction
    wire number=numeral(HEX5,x-406,y-112) ||
                numeral(HEX4,x-438,y-112) ||
                numeral(HEX3,x-470,y-112) ||
                numeral(HEX2,x-502,y-112) ||
                numeral(HEX1,x-534,y-112) ||
                numeral(HEX0,x-566,y-112);
    localparam CYAN=12'h4ef, GOLD=12'hfc4, RED=12'hf46, PURPLE=12'hb8f;
    function [11:0] light;
        input [1:0] f;
        begin
            case(f)
                1:light=CYAN; 2:light=GOLD; 3:light=RED; default:light=12'h568;
            endcase
        end
    endfunction
    wire lane=x>=192;
    wire [9:0] u=lane ? x-192 : x-32;
    wire [20:0] notes=lane ? right : left;
    wire [1:0] flash=lane ? fr : fl;
    `include "labels.vh"
    reg [11:0] rgb;
    integer j;
    reg [2:0] kind;
    reg [9:0] dy;
    always @* begin
        rgb=12'h101;
        kind=0;
        j=0;
        dy=0;
        if(u<152) begin
            rgb=lane ? 12'h212 : 12'h123;
            if(y==36 || y==96 || y==156 || y==216 || y==276 ||
               y==336 || y==396 || y==456) rgb=12'h334;
            if(y>=376 && y<=416) rgb=12'h345;
            if(y>=394 && y<=398) rgb=12'hfff;
            if(u<3 || u>=149 || (y>=440 && y<448)) rgb=light(flash);
            for(j=0;j<7;j=j+1) begin
                kind=notes[3*j+:3];
                dy=y+8-(60*j+phase*4);
                if(kind!=0 && dy<17 && u>=14 && u<138 &&
                   !(kind==4 && 60*j+phase*4>=300)) begin
                    case(kind)
                        2:rgb=RED;
                        3:rgb=GOLD;
                        4:rgb=PURPLE;
                        default:rgb=CYAN;
                    endcase
                    if(dy<2) rgb=12'hfff;
                    if(kind==2 && (u==68+dy || u+dy==84)) rgb=0;
                    if(kind==3 && (u==76 || (dy==8 && u>=68 && u<=84))) rgb=0;
                end
            end
        end
        if(x>=388 && x<612 && y>=84 && y<182) rgb=12'h224;
        if(number) rgb=12'hfff;
        if(x>=404 && x<596 && y>=192 && y<198)
            rgb=x-404 < beat+(beat>>1) ? CYAN : 12'h335;
        if(label_on) rgb=label_color;
    end
    always @(posedge clk) if(pixel) begin
        VGA_HS <= !(x>=656 && x<752);
        VGA_VS <= !(y>=490 && y<492);
        {VGA_R,VGA_G,VGA_B} <= x<640 && y<480 ? rgb : 12'b0;
    end

endmodule
