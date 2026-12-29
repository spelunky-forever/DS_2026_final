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
    bit [1:0] keys=2'b11, switches=0;
    pulse #(.BUTTON_LIMIT(2)) board(.MAX10_CLK1_50(clk),.KEY(keys),.SW(switches),
                .HEX0(),.HEX1(),.HEX2(),.HEX3(),.HEX4(),.HEX5(),.LEDR(),
                .VGA_HS(),.VGA_VS(),.VGA_R(),.VGA_G(),.VGA_B());
    // Skip inactive pixels while keeping the real input and frame logic.
    task next_frame;
        begin
            board.x=799; board.y=479; board.pixel=1;
            tick();
        end
    endtask
    task check_inputs;
        begin
            switches=2'b10; repeat(7) tick();
            if(board.state!==1) $fatal(1,"SW1 start");
            keys=2'b10; repeat(2) tick();
            keys=2'b11; repeat(7) tick();
            if(board.pending!==0) $fatal(1,"key bounce");

            // Slot 8 is the first pair. Advance six more slots to the line.
            repeat((9+6)*15+9) next_frame();
            keys=2'b10; repeat(7) tick();
            keys=2'b11; repeat(7) tick();
            if(board.pending!==2'b01) $fatal(1,"lost short left press");
            // Two synchronizer cycles plus three stable samples. The right
            // edge arrives exactly when the buffered left press is consumed.
            keys=2'b01; repeat(5) tick();
            if(board.hit!==2'b10) $fatal(1,"right edge timing");
            next_frame();
            if(board.score!==200 || board.LEDR!==6'b001001 || board.pending!==0)
                $fatal(1,"buffered and live double hit");
            repeat(46) next_frame();
            if(board.score!==200) $fatal(1,"held right key scored again");

            keys=2'b00; repeat(7) tick();
            if(board.pending!==2'b01) $fatal(1,"left key did not rearm");
            switches=2'b11; repeat(7) tick();
            if(board.pending!==0 || board.state!==0 || board.score!==0 || board.LEDR!==0)
                $fatal(1,"SW0 did not clear play and queued input");

            // Verify 16-bit max score (65535) BCD conversion and HEX5..HEX0 7-segment decoding.
            switches=2'b00; repeat(7) tick();
            board.core.score=16'd65535;
            repeat(34) tick();
            if(board.digits!==24'h065535) $fatal(1,"bcd max: %h",board.digits);
            if(board.HEX5!==8'hc0 || board.HEX4!==8'h82 || board.HEX3!==8'h92 ||
               board.HEX2!==8'h92 || board.HEX1!==8'hb0 || board.HEX0!==8'h92)
                $fatal(1,"hex 65535");
        end
    endtask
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
        // Additional judge edge cases: empty slot, trap at good edges, bonus miss, hidden good/miss.
        check_j(0,9,1,0,0,0);
        check_j(2,4,1,-2,3,1);
        check_j(2,14,1,-2,3,1);
        check_j(3,14,0,0,3,1);
        check_j(4,4,1,1,2,1);
        check_j(4,14,0,0,3,1);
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
        // Verify reset takes priority when reset and start are asserted together.
        reset=1; start=1; tick(); reset=0; start=0;
        if(state!==0 || score!==0 || beat!==0) $fatal(1,"reset priority");
        // Verify feedback_l holds for 14 frames after a hit and clears on the 15th frame.
        start=1; tick(); start=0;
        g.left=1<<18; g.phase=9; press=2'b01; tick(); press=0;
        if(fl!==1) $fatal(1,"feedback set");
        repeat(13) tick();
        if(fl!==1) $fatal(1,"feedback cleared early");
        tick();
        if(fl!==0) $fatal(1,"feedback stuck");
        reset=1; tick(); reset=0;
        board.core.left=4<<12;
        board.core.phase=0;
        board.x=80; board.y=240; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'hb8f) $fatal(1,"visible");
        board.core.left=4<<15;
        board.y=300; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'h123) $fatal(1,"hidden");
        // Verify judge line white band when lane is empty.
        board.core.left=0; board.core.right=0;
        board.x=80; board.y=396; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'hfff) $fatal(1,"judge line");
        // Verify TRAP note body (RED) and center black X mark at slot 4 (y=240, dy=8).
        board.core.left=2<<12; board.core.phase=0;
        board.x=82; board.y=240; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'hf46) $fatal(1,"trap body");
        board.x=108; board.y=240; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'h000) $fatal(1,"trap mark");
        // Verify BONUS note body (GOLD) and center black '+' mark on right lane.
        board.core.right=3<<12;
        board.x=242; board.y=240; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'hfc4) $fatal(1,"bonus body");
        board.x=268; board.y=240; board.pixel=1;
        tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'h000) $fatal(1,"bonus mark");
        // Verify progress bar fill boundary at beat=64 (width = 64 + 32 = 96 px from x=404).
        board.core.beat=8'd64;
        board.x=499; board.y=194; board.pixel=1; tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'h4ef) $fatal(1,"progress fill");
        board.x=500; board.y=194; board.pixel=1; tick();
        if({board.VGA_R,board.VGA_G,board.VGA_B}!==12'h335) $fatal(1,"progress empty");
        board.x=799; board.y=524; board.pixel=1;
        tick();
        if(board.x!==0 || board.y!==0) $fatal(1,"wrap");
        board.x=656; board.y=490; board.pixel=1;
        tick();
        if({board.VGA_HS,board.VGA_VS,board.VGA_R,board.VGA_G,board.VGA_B}!==0)
            $fatal(1,"sync/blank");
        check_inputs();
        $display("PASS: logic, full chart, VGA and board inputs");
        passed=1;
    end
endmodule
