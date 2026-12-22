`timescale 1ns/1ps
module tb;
    bit clk, reset, start, raw;
    bit [1:0] press;
    always #10 clk = ~clk;
    wire [1:0] state,fl,fr;
    wire [3:0] phase;
    wire [20:0] l,r;
    wire [15:0] score;
    wire [7:0] beat;
    wire [23:0] digits;
    wire rise;
    button #(2) btn(clk,raw,,rise);
    game g(clk,reset,1'b1,start,press,state,phase,l,r,score,fl,fr,beat);
    decimal_score dec(clk,score,digits);
    bit [2:0] kind;
    bit [3:0] p;
    bit hit;
    wire remove;
    wire [1:0] v;
    wire signed [4:0] delta;
    judge j(kind,p,hit,remove,v,delta);
    task check_j(input integer k,t,h,d,f,rm);
        kind=k; p=t; hit=h; #1;
        if(delta!==d || v!==f || remove!==rm) $fatal(1,"judge %d %d",k,t);
    endtask
    task tick;
        @(negedge clk);
    endtask
    integer i,edges;
    bit passed;
    pulse board(.MAX10_CLK1_50(clk),.KEY(2'b11),.SW(2'b00),
                .HEX0(),.HEX1(),.HEX2(),.HEX3(),.HEX4(),.HEX5(),.LEDR(),
                .VGA_HS(),.VGA_VS(),.VGA_R(),.VGA_G(),.VGA_B());
    initial begin
        reset=1;
        check_j(1,3,1,0,0,0);
        check_j(1,4,1,1,2,1);
        check_j(1,7,1,2,1,1);
        check_j(1,11,1,2,1,1);
        check_j(1,12,1,1,2,1);
        check_j(1,14,1,1,2,1);
        check_j(1,14,0,0,3,1);
        check_j(2,14,0,0,0,1);
        check_j(2,9,1,-2,3,1);
        check_j(3,4,1,2,2,1);
        check_j(3,9,1,4,1,1);
        check_j(4,9,1,2,1,1);
        tick();
        raw=1; edges=0;
        repeat(20) begin tick(); if(rise) edges++; end
        if(edges!=1 || state!==0) $fatal(1,"hold/reset");
        reset=0; start=1; tick(); start=0;
        // Inject a trap plus bonus, then two traps.
        g.left=2<<18; g.right=3<<18; g.phase=9; press=3; tick();
        if(score!==100 || fl!==3 || fr!==1) $fatal(1,"net");
        tick(); if(score!==100) $fatal(1,"duplicate");
        g.left=2<<18; g.right=2<<18; tick();
        if(score!==0) $fatal(1,"floor");
        start=1; press=0; tick(); start=0;
        repeat(2100) begin
            press[0]=phase==9 && l[20:18]!=2;
            press[1]=phase==9 && r[20:18]!=2;
            tick();
        end
        if(state!==2 || score!==12700 || digits!==24'h012700 || l!==0 || r!==0)
            $fatal(1,"full chart: %d %h",score,digits);
        start=1; tick(); start=0; press=0;
        if(state!==1 || score!==0 || beat!==0) $fatal(1,"restart");
        repeat(2100) tick();
        if(state!==2 || score!==0) $fatal(1,"no input");
        reset=1; tick();
        if(state!==0) $fatal(1,"idle");
        board.core.left=4<<12;
        board.core.phase=0;
        board.x=80; board.y=240; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'hb8f) $fatal(1,"visible");
        board.core.left=4<<15;
        board.y=300; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'h123) $fatal(1,"hidden");
        board.x=799; board.y=524; board.pixel=1;
        tick();
        if(board.x!==0 || board.y!==0) $fatal(1,"wrap");
        board.x=656; board.y=490; board.pixel=1;
        tick();
        if({board.VGA_HS,board.VGA_VS,board.VGA_R,board.VGA_G,board.VGA_B}!==0)
            $fatal(1,"sync/blank");
        $display("PASS: logic, full chart and VGA");
        passed=1;
    end
endmodule
