`timescale 1ns/1ps
// Note management in game.v: spawning, shifting, removal and clearing of the
// two seven-slot lanes. Each octal digit of a lane is one slot, written with
// slot 6 (the judge line) first.
module tb_notes;
    bit clk, reset, frame, start;
    bit [1:0] press;
    always #10 clk = ~clk;
    wire [1:0] state, fl, fr;
    wire [3:0] phase;
    wire [20:0] l, r;
    wire [15:0] score;
    wire [7:0] beat;
    game g(.clk(clk), .reset(reset), .frame(frame), .start(start), .press(press),
           .state(state), .phase(phase), .left(l), .right(r), .score(score),
           .feedback_l(fl), .feedback_r(fr), .beat(beat));
    integer frames, held;
    bit [2:0] kind;
    bit [20:0] el, er;
    bit passed;
    task tick;
        @(negedge clk);
    endtask
    task restart;
        begin
            start=1; tick(); start=0;
        end
    endtask
    // Load both lanes at phase p, run one frame with keys held, then compare.
    task step(input [20:0] il, ir, input [3:0] p, input [1:0] keys,
              input [20:0] wl, wr, input [8*24-1:0] what);
        begin
            g.left=il; g.right=ir; g.phase=p; press=keys; tick(); press=0;
            if(l!==wl || r!==wr) $fatal(1,"%0s: %o %o",what,l,r);
        end
    endtask
    initial begin
        reset=1; tick(); reset=0;

        // Notes hold still while idle, and while playing between frames.
        g.left=21'o1234123; g.right=21'o4321432; g.phase=9;
        frame=1; press=3; repeat(30) tick(); press=0;
        if(state!==0 || l!==21'o1234123 || r!==21'o4321432 || phase!==9)
            $fatal(1,"idle moved notes");
        frame=0; restart();
        g.left=21'o1234123; g.right=21'o4321432; g.phase=9;
        press=3; repeat(30) tick(); press=0;
        if(l!==21'o1234123 || r!==21'o4321432 || phase!==9 || beat!==0)
            $fatal(1,"moved without frame");

        // A hit clears slot 6 of its own lane only, for every note kind.
        frame=1; restart();
        for(kind=1; kind<=4; kind++) begin
            el={kind,18'o234123};
            step(el,21'o2143214,9,2'b01,{3'd0,el[17:0]},21'o2143214,"left hit");
            step(21'o3214321,el,9,2'b10,21'o3214321,{3'd0,el[17:0]},"right hit");
        end
        step(21'o1234123,21'o4321432,9,2'b11,21'o0234123,21'o0321432,"double hit");
        step(21'o0234123,21'o1234123,9,2'b11,21'o0234123,21'o0234123,"empty slot 6");
        step(21'o1234123,21'o4321432,3,2'b11,21'o1234123,21'o4321432,"early press");
        step(21'o1234123,21'o4321432,10,2'b00,21'o1234123,21'o4321432,"no press");

        // A removed note stays gone, and the next shift brings slot 5 down.
        step(21'o1234123,21'o4321432,9,2'b01,21'o0234123,21'o4321432,"hit before shift");
        press=2'b01; repeat(4) tick(); press=0;
        if(l!==21'o0234123 || phase!==14) $fatal(1,"extra presses removed notes");
        g.beat=20; tick(); // chart 20 spawns a right bonus
        if(l!==21'o2341230 || r!==21'o3214323 || beat!==21) $fatal(1,"shift after hit");

        // On the last frame a note is judged and shifted out together.
        g.beat=22; // chart 22 spawns a left bonus
        step(21'o1234123,21'o4321432,14,2'b11,21'o2341233,21'o3214320,"hit on last frame");

        // Whole song without input: match a shadow shift register every
        // frame, spot-check each note kind, then the lanes must drain.
        restart();
        el=0; er=0; frames=0;
        while(state==1) begin
            if(phase==14) begin
                el={el[17:0],g.spawn[5:3]};
                er={er[17:0],g.spawn[2:0]};
            end
            tick(); frames++;
            if(l!==el || r!==er) $fatal(1,"frame %0d: %o %o",frames,l,r);
            // After k shifts the note of beat b sits in slot k-1-b.
            if(frames==15 && (l!==21'o0000001 || r!==0)) $fatal(1,"first spawn");
            if(frames==45 && (l!==21'o0000100 || r!==21'o0000001)) $fatal(1,"beats 0-2");
            if(frames==105 && (l!==21'o1000100 || r!==21'o0010001)) $fatal(1,"beat 0 at line");
            if(frames==345 && (l[2:0]!==3 || r[8:6]!==3)) $fatal(1,"bonus spawn");
            if(frames==495 && (l[2:0]!==1 || r[2:0]!==2)) $fatal(1,"trap spawn");
            if(frames==735 && l[2:0]!==4) $fatal(1,"hidden spawn");
            if(frames>3000) $fatal(1,"song never ended");
        end
        // Beat 126 spawns on shift 127 and leaves on shift 134 (frame 2010).
        // The empty lanes are seen one frame later.
        if(state!==2 || frames!==2011 || l!==0 || r!==0 || beat!==128)
            $fatal(1,"drain at frame %0d",frames);
        held=phase; repeat(30) tick();
        if(phase!==held || l!==0 || r!==0) $fatal(1,"done not frozen");

        // Restart and reset both empty the lanes mid-song.
        restart(); repeat(200) tick();
        if(l==0 && r==0) $fatal(1,"no notes before restart");
        restart();
        if(state!==1 || l!==0 || r!==0 || phase!==0 || beat!==0) $fatal(1,"restart");
        repeat(200) tick();
        reset=1; tick(); reset=0;
        if(state!==0 || l!==0 || r!==0 || phase!==0 || beat!==0) $fatal(1,"reset");

        $display("PASS: spawn, shift, removal and clear");
        passed=1;
    end
endmodule
