`timescale 1ns/1ps
module dragon_tb;
    reg clk=0, tick=0, left=0, right=0, down=0, jump=0, run=0, attack=0, start=0, new_game=0;
    always #5 clk=~clk;
    dragon_game dut (.clk(clk),.frame_tick(tick),.left(left),.right(right),.down(down),
                     .jump(jump),.run(run),.attack(attack),.start(start),.new_game(new_game));
    integer short_peak, long_peak;
    reg saw_bounce, saw_fall, saw_landing;
    reg [4:0] stride_seen;
    integer intro_frames, bubble_frame;
    reg [3:0] sound_count;
    task frame;
        begin
            @(negedge clk); tick=1;
            @(negedge clk); tick=0;
            repeat(40) @(negedge clk);
        end
    endtask
    task put_player;
        input [10:0] x;
        input [8:0] y;
        begin
            dut.player_x=x; dut.feet=y; dut.x_fp=x*16; dut.y_fp=y*16;
            dut.vx=0; dut.vy=0; dut.grounded=1; dut.jump_hold=0; dut.camera=0;
        end
    endtask
    initial begin
        frame();
        start=1; frame(); start=0; frame();
        if (!dut.wait_for_movement || dut.playing || dut.audio_state!=0 || dut.time_left!=12'h300)
            $fatal(1,"title holds until movement");
        jump=1; frame(); jump=0; short_peak=208;
        if (dut.grounded || !dut.rising || dut.wait_for_movement || dut.audio_state!=1)
            $fatal(1,"jump should start the game and take off on the same frame");
        saw_fall=0; saw_landing=0;
        repeat(45) begin
            frame();
            if(dut.feet<short_peak) short_peak=dut.feet;
            if(!dut.grounded && !dut.rising) saw_fall=1;
            if(dut.landing) saw_landing=1;
        end
        if (!saw_fall || !saw_landing || dut.landing) $fatal(1,"fall and landing poses");
        if (!dut.grounded) $fatal(1,"short jump did not land");
        jump=1; long_peak=208;
        repeat(35) begin frame(); if(dut.feet<long_peak) long_peak=dut.feet; end
        jump=0; repeat(15) frame();
        if (short_peak-long_peak < 24 || !dut.grounded) $fatal(1,"jump height/landing");
        $display("variable jump min feet short=%0d long=%0d",short_peak,long_peak);

        dut.estate[0]=0;
        put_player(96,208); jump=1;
        repeat(14) frame();
        if (!dut.spent[0] || dut.item!=2) $fatal(1,"milk box");
        jump=0; repeat(30) frame();
        put_player(dut.item_x,dut.item_y+14);
        dut.grounded=0;
        frame();
        if (dut.form!=1) $fatal(1,"milk pickup");
        put_player(72,208); frame();
        if (dut.height!=32) $fatal(1,"super height");
        down=1; frame();
        if (dut.height!=16) $fatal(1,"crouch");
        down=0; frame();

        put_player(200,176); down=1; frame();
        if (!dut.cellar || dut.player_x!=24) $fatal(1,"pipe entry");
        down=0; frame();
        put_player(280,176); down=1; frame();
        if (dut.cellar || dut.player_x!=616) $fatal(1,"pipe exit");
        down=0; frame();

        put_player(48,208);
        dut.coins=8'h99;
        dut.spent=0;
        dut.form=0; dut.height=16;
        put_player(112,208); jump=1; repeat(12) frame(); jump=0;
        if (dut.coins!=0 || dut.lives!=4 || !dut.spent[1]) $fatal(1,"coin-to-life rollover");

        put_player(380,208);
        right=1; run=1;
        repeat(8) frame();
        if (dut.vx < 40 || dut.camera == 0) $fatal(1,"run or camera");
        right=0; run=0; frame();
        if (dut.vx <= 0) $fatal(1,"inertia");

        put_player(80,208);
        dut.form=2;
        dut.estate[0]=0; dut.estate[1]=0;
        run=1; frame();
        if (!dut.bubble_blowing) $fatal(1,"first bubble starts the attack pose");
        attack=1; frame(); attack=0; run=0; frame();
        if (dut.fire_live!=2'b11) $fatal(1,"two fireball slots");
        saw_bounce=0;
        for (bubble_frame=0; bubble_frame<20; bubble_frame=bubble_frame+1) begin
            // The second launch refreshes the pose. A press with both slots full does not.
            attack=bubble_frame==4;
            frame();
            if (dut.bubble_blowing !== (bubble_frame<4))
                $fatal(1,"attack pose must hold for six frames after a successful launch");
            if (attack && dut.fire_live!=2'b11) $fatal(1,"blocked launch requires full slots");
            if ((dut.fire_live[0] && dut.fvy[0]<0) || (dut.fire_live[1] && dut.fvy[1]<0))
                saw_bounce=1;
        end
        if (!saw_bounce) $fatal(1,"fireball bounce");

        put_player(120,194);
        dut.form=0; dut.height=16; dut.grounded=0; dut.vy=16;
        dut.ex[0]=124; dut.estate[0]=1;
        frame();
        if (dut.estate[0]!=0 || dut.vy>=0) $fatal(1,"enemy stomp and rebound");

        // Blue box pickup requires the milk-bottle form first.
        put_player(304,208);
        dut.form=1; dut.height=32; dut.item=0;
        jump=1; repeat(12) frame(); jump=0;
        if (dut.item!=3 || !dut.spent[3]) $fatal(1,"blue box should release bubble");
        repeat(14) frame();
        put_player(dut.item_x,dut.item_y+14);
        frame();
        if (dut.form!=2) $fatal(1,"bubble should transform into the powered milk dragon");

        put_player(1692,208); frame();
        if (dut.status!=4 || dut.rescue_frame!=0) $fatal(1,"rescue scene start");
        repeat(84) frame();
        if (dut.status!=4 || dut.rescue_frame!=84) $fatal(1,"rescue scene playback");
        repeat(37) frame();
        if (dut.status!=3 || dut.audio_state!=2) $fatal(1,"rescue scene should end in win with clear audio");
        repeat(8) frame();
        if (dut.status!=3 || dut.rescue_frame!=96 || dut.audio_state!=2)
            $fatal(1,"the ending animation must loop while the win screen is held");
        start=1; frame(); start=0; frame();
        if (dut.status!=0 || dut.audio_state!=0 || dut.rescue_frame!=0)
            $fatal(1,"restart resets to silent cover");
        dut.time_left=1; dut.elapsed_pixels=24580000; right=1; frame();
        if (dut.status!=5 || dut.lives!=2 || dut.death_frame!=0 || dut.audio_state!=3)
            $fatal(1,"timeout should trigger death animation and consume one life");
        right=0;
        repeat(7) frame();
        if (dut.feet!=208 || dut.status!=5) $fatal(1,"hit-stop");
        repeat(8) frame();
        if (dut.feet>=208 || dut.status!=5) $fatal(1,"death hop");
        repeat(60) frame();
        if (dut.status!=1 || dut.lives!=2 || dut.feet<240) $fatal(1,"death should fall out and end");
        right=0; new_game=1; frame();
        if (dut.status!=0 || dut.score!=0 || dut.coins!=0 ||
            dut.form!=0 || dut.time_left!=12'h300 || dut.lives!=3 || dut.player_x!=dut.INTRO_SPAWN)
            $fatal(1,"new game from lost state");
        new_game=0; frame();
        put_player(32,208);
        jump=1; repeat(10) frame(); jump=0;
        if (dut.ex[0]!=155) $fatal(1,"enemy should move five pixels per ten frames");
        dut.estate[1]=3;
        repeat(10) frame();
        if (dut.ex[1]!=252) $fatal(1,"moving shell should travel 15 pixels per ten frames");
        new_game=1; frame();
        if (dut.feet!=208 || dut.ex[0]!=160 || dut.estate[1]!=1 || dut.playing)
            $fatal(1,"new game during play");
        new_game=0; frame();
        right=1; stride_seen=0;
        repeat(26) begin
            frame();
            stride_seen[dut.stride]=1'b1;
        end
        if (stride_seen[4:1]!=4'b1111) $fatal(1,"four running poses");
        right=0;
        put_player(404,231);
        dut.grounded=0; dut.vy=112;
        repeat(2) frame();
        if (dut.status!=5 || dut.vy<=0 || dut.lives!=2 || dut.audio_state!=1)
            $fatal(1,"pit death should keep BGM while visible");
        while (dut.feet < 240+dut.height) begin
            frame();
            if (dut.audio_state!=1) $fatal(1,"pit sound started before leaving the screen");
        end
        frame();
        if (dut.audio_state!=3) $fatal(1,"pit death audio starts once off screen");
        repeat(40) frame();
        if (dut.status!=1 || dut.lives!=2) $fatal(1,"pit death should end once");
        new_game=1; frame(); new_game=0; right=1; frame(); right=0;
        // Stomp, kick from the left, and watch the bucket descend into the first gap.
        dut.estate[0]=0; dut.estate[2]=0;
        put_player(380,194);
        dut.grounded=0; dut.vy=16;
        dut.ex[1]=383; dut.estate[1]=1;
        frame();
        if (dut.estate[1]!=2) $fatal(1,"stomp should put the worker into its bucket");
        put_player(370,208); frame();
        if (dut.estate[1]!=3 || !dut.edir[1]) $fatal(1,"kick should send bucket right");
        repeat(8) frame();
        if (dut.enemy_drop[1]==0 || !dut.edir[1]) $fatal(1,"bucket should drop without turning");
        repeat(24) frame();
        if (dut.estate[1]!=0 || dut.status!=0) $fatal(1,"fallen bucket should leave play");

        // The same gap should also swallow a bucket sent from the opposite bank.
        put_player(460,208);
        dut.ex[1]=433; dut.estate[1]=3; dut.edir[1]=0;
        repeat(8) frame();
        if (dut.enemy_drop[1]==0 || dut.edir[1]) $fatal(1,"leftward bucket should drop");
        repeat(24) frame();
        if (dut.estate[1]!=0) $fatal(1,"leftward bucket should leave play");

        put_player(360,208);
        dut.ex[1]=386; dut.estate[1]=1; dut.edir[1]=1;
        repeat(4) frame();
        if (dut.edir[1] || dut.enemy_drop[1]!=0) $fatal(1,"walking enemy still turns at pits");

        put_player(552,208);
        dut.ex[1]=594; dut.estate[1]=3; dut.edir[1]=1;
        repeat(4) frame();
        if (dut.edir[1] || dut.enemy_drop[1]!=0) $fatal(1,"rolling bucket bounces off a solid pipe");
        // At the bottom of a descent, floor contact clears vy before ENEMY runs.
        // The player's old feet can already be below the bucket's rim tolerance.
        put_player(240,204); dut.grounded=0; dut.vy=112; dut.invincible=0;
        dut.ex[1]=251; dut.estate[1]=3;
        frame();
        if (dut.status!=0 || dut.estate[1]!=2 || dut.vy>=0 || dut.feet!=199)
            $fatal(1,"descending onto moving bucket should stop it and rebound safely");
        frame();
        if (dut.status!=0 || dut.feet>=199) $fatal(1,"safe rebound after stopping a bucket");

        put_player(240,204); dut.grounded=0; dut.vy=112; dut.invincible=0;
        dut.ex[1]=251; dut.estate[1]=2;
        frame();
        if (dut.status!=0 || dut.estate[1]!=3 || dut.vy>=0 || !dut.edir[1])
            $fatal(1,"descending onto parked bucket should kick it safely");
        put_player(237,208); dut.invincible=0;
        frame();
        if (dut.status!=5 || dut.audio_state!=3)
            $fatal(1,"lethal contact with rolling bucket starts death audio immediately");
        new_game=1; frame(); new_game=0; frame();
        if (!dut.wait_for_movement) $fatal(1,"new game should show the cover");
        right=1; repeat(3) frame();
        if (dut.wait_for_movement || dut.player_x<=dut.INTRO_SPAWN)
            $fatal(1,"direction key starts and moves player");
        run=1; intro_frames=0;
        while(dut.player_x<0 && intro_frames<100) begin
            frame(); intro_frames=intro_frames+1;
        end
        if (dut.player_x<0 || dut.camera!=dut.player_x-136 ||
            dut.feet!=208 || !dut.grounded || dut.score!=0 || dut.status!=0)
            $fatal(1,"opening should join the original level continuously");

        right=0; run=0;
        sound_count=dut.enemy_audio_count;
        put_player(120,194); dut.grounded=0; dut.vy=16;
        dut.ex[0]=124; dut.estate[0]=1;
        frame();
        if (dut.estate[0]!=0 || dut.enemy_defeat[0]!=7'd1 || dut.enemy_audio_count!=((sound_count+1)&15) || dut.audio_state!=1 || dut.score!=24'h000100)
            $fatal(1,"stomp should start squash animation");
        put_player(120,208);
        repeat(5) frame();
        if (dut.status!=0 || dut.enemy_defeat[0][4:0]!=6 || dut.enemy_audio_count!=((sound_count+1)&15) || dut.score!=24'h000100)
            $fatal(1,"squashed enemy cannot hurt or score twice");
        repeat(13) frame();
        if (dut.enemy_defeat[0]!=0 || dut.estate[0]!=0) $fatal(1,"squash effect should expire");

        put_player(240,208);
        dut.ex[1]=272; dut.estate[1]=2;
        dut.fx[0]=272; dut.fy[0]=200; dut.fire_age[0]=4;
        frame();
        if (dut.estate[1]!=0 || dut.enemy_defeat[1]!={2'b11,5'd1} ||
            dut.score!=24'h000300 || dut.enemy_audio_count!=((sound_count+2)&15) || dut.fire_age[0]!=0)
            $fatal(1,"a bubble hit on a bucket should start bubble defeat once");
        repeat(28) frame();
        if (dut.enemy_defeat[1]!=0 || dut.estate[1]!=0 || dut.score!=24'h000300)
            $fatal(1,"bubble defeat should end without reawakening the bucket");
        $display("PASS: enemy squash and bubble defeats, cover, rescue and bucket physics");
        $finish;
    end
endmodule


module dragon_io_tb;
    reg clk=0, ps2_clk=1, ps2_data=1;
    always #5 clk=~clk;
    wire [3:0] red, green, blue;
    wire hs,vs;
    dragon top (.clk(clk),.btn_up(1'b0),.btn_down(1'b0),.btn_left(1'b0),.btn_right(1'b0),
        .btn_center(1'b0),.restart_switch(1'b0),.new_game_switch(1'b0),.ps2_clk(ps2_clk),.ps2_data(ps2_data),.pc_uart_rx(1'b1),
        .vga_r(red),.vga_g(green),.vga_b(blue),.vga_hs(hs),.vga_vs(vs));
    task ps2_edge;
        input bit_value;
        begin
            ps2_data=bit_value;
            repeat(12) @(negedge top.pixel_clk);
            ps2_clk=0;
            repeat(16) @(negedge top.pixel_clk);
            ps2_clk=1;
            repeat(16) @(negedge top.pixel_clk);
        end
    endtask
    task ps2_byte;
        input [7:0] data;
        integer bit_index;
        begin
            ps2_edge(0);
            for(bit_index=0;bit_index<8;bit_index=bit_index+1) ps2_edge(data[bit_index]);
            ps2_edge(~^data);
            ps2_edge(1);
        end
    endtask
    task sample_pixel;
        input [9:0] px, py;
        begin
            top.video.h=px; top.video.v=py;
            repeat(2) @(negedge top.pixel_clk);
        end
    endtask
    reg [11:0] hud_pixel;
    integer x,y,fd,pose_pixels,player_pixels,pose,changed_rows;
    initial begin
        if (top.video.power_dragon_pixel(22,9,0)==0 ||
            top.video.power_dragon_pixel(1,0,0)!=0) $fatal(1,"wide milk dragon pose");
        if (top.video.egg_pixel(11,12)!=6 || top.video.egg_pixel(0,0)!=0)
            $fatal(1,"egg sprite eye and transparency");
        for(pose=1;pose<8;pose=pose+1) begin
            changed_rows=0;
            for(y=0;y<45;y=y+1)
                if(top.video.stage2_rows[pose*64+y]!=top.video.stage2_rows[(pose-1)*64+y])
                    changed_rows=changed_rows+1;
            if(changed_rows<5) $fatal(1,"neighboring stage-two poses lack upper-body motion");
        end
        ps2_byte(8'he0); ps2_byte(8'h74);
        if(!top.keys[1]) $fatal(1,"PS/2 arrow make");
        ps2_byte(8'he0); ps2_byte(8'hf0); ps2_byte(8'h74);
        if(top.keys[1]) $fatal(1,"PS/2 arrow break");
        ps2_byte(8'h1c); ps2_byte(8'h32);
        if(top.keys[4:3]!=2'b11) $fatal(1,"PS/2 simultaneous A/B");
        ps2_byte(8'hf0); ps2_byte(8'h1c); ps2_byte(8'hf0); ps2_byte(8'h32);
        if(top.keys[4:3]!=0) $fatal(1,"PS/2 letter break");
        ps2_byte(8'h2d);
        if(!top.keys[6]) $fatal(1,"PS/2 R make");
        ps2_byte(8'hf0); ps2_byte(8'h2d);
        if(top.keys[6]) $fatal(1,"PS/2 R break");
        @(negedge top.pixel_clk);
        top.video.h=0; top.video.v=0;
        while(top.video.v!=0 || top.video.h!=2) @(negedge top.pixel_clk);
        fd=$fopen("/tmp/dragon-frame.ppm","wb");
        if (!fd) $fatal(1,"could not save simulation image");
        $fwrite(fd,"P6\n640 480\n255\n");
        for(y=0;y<525;y=y+1) begin
            for(x=0;x<800;x=x+1) begin
                if(hs !== !(x>=656 && x<752) || vs !== !(y>=490 && y<492))
                    $fatal(1,"incorrect VGA sync at %0d,%0d",x,y);
                if(x<640 && y<480)
                    $fwrite(fd,"%c%c%c",{red,red},{green,green},{blue,blue});
                if((x>=640 || y>=480) && {red,green,blue}!==0)
                    $fatal(1,"nonzero RGB during blanking");
                @(negedge top.pixel_clk);
            end
        end
        $fclose(fd);
        sample_pixel(90,110);
        if ({red,green,blue}!=12'h156) $fatal(1,"opening sign must be visible before movement");
        sample_pixel(200,328);
        if (top.video.tile!=0 || top.video.coin_here) $fatal(1,"level content must start beyond the opening");
        sample_pixel(320,394);
        if (top.video.enemy_here) $fatal(1,"opening must hide level enemies");
        sample_pixel(32,0);
        hud_pixel={red,green,blue};
        sample_pixel(0,110);
        if ({red,green,blue}==12'h156) $fatal(1,"sign must begin at its world coordinate");

        top.game.wait_for_movement=0;
        sample_pixel(90,110);
        if ({red,green,blue}!=12'h156) $fatal(1,"opening sign must survive movement");
        top.game.camera=-240;
        sample_pixel(0,110);
        if ({red,green,blue}!=12'h156) $fatal(1,"opening sign must scroll with the world");
        sample_pixel(32,0);
        if ({red,green,blue}!=hud_pixel) $fatal(1,"HUD should remain fixed while scrolling");
        top.game.camera=-100;
        sample_pixel(0,110);
        if ({red,green,blue}!=12'h156) $fatal(1,"opening and level should share the transition frame");
        sample_pixel(400,328);
        if ({red,green,blue}!=12'he65) $fatal(1,"original supply box enters from the right");
        top.game.camera=0;
        sample_pixel(90,110);
        if ({red,green,blue}==12'h156) $fatal(1,"opening sign must exit the viewport");
        top.game.camera=512;
        sample_pixel(90,110);
        if ({red,green,blue}==12'h156) $fatal(1,"opening sign must not wrap further in the level");
        top.game.camera=320;
        top.game.ex[1]=404; top.game.estate[1]=3; top.game.enemy_drop[1]=18;
        top.video.h=182; top.video.v=440;
        @(negedge top.pixel_clk);
        if (!top.video.enemy_here || !top.video.shell_here || top.video.enemy_py!=3 ||
            top.video.enemy_rgb==0) $fatal(1,"falling bucket should render below ground height");
        top.game.enemy_drop[1]=0;

        top.game.camera=0;
        top.game.ex[0]=124; top.game.estate[0]=0; top.game.enemy_defeat[0]=7'd7;
        sample_pixel(262,412);
        if (top.video.enemy_here || !top.video.defeat_here || top.video.defeat_rgb==0)
            $fatal(1,"squashed enemy remains visible after collision is disabled");

        top.game.ex[1]=272; top.game.estate[1]=0; top.game.enemy_defeat[1]={2'b11,5'd8};
        sample_pixel(556,366);
        if ({red,green,blue}!=12'h6ed) $fatal(1,"bubble rim renders above the enemy");

        top.game.form=1;
        top.game.player_x=96; top.game.feet=208; top.game.height=32;
        top.game.grounded=1; top.game.facing_left=0;
        sample_pixel(204,415);
        if (top.video.stage2_pose!=0 || {red,green,blue}!=12'h754)
            $fatal(1,"stage-two idle foot must meet the floor on the final sprite row");
        sample_pixel(206,415);
        if ({red,green,blue}!=12'hacd) $fatal(1,"transparent pixel beside the stage-two foot");
        top.game.facing_left=1;
        sample_pixel(219,415);
        if ({red,green,blue}!=12'h754) $fatal(1,"stage-two sprite must mirror around the hitbox");
        top.game.facing_left=0;
        top.game.stride=3;
        sample_pixel(220,415);
        if (top.video.stage2_pose!=3 || {red,green,blue}!=12'h754)
            $fatal(1,"stage-two running pose follows the stride");
        top.game.grounded=0; top.game.vy=-9'sd16;
        sample_pixel(212,368);
        if (top.video.stage2_pose!=5) $fatal(1,"stage-two rising pose");
        top.game.vy=9'sd16;
        sample_pixel(212,368);
        if (top.video.stage2_pose!=6) $fatal(1,"stage-two falling pose");
        top.game.grounded=1; top.game.vy=0; top.game.landing_frames=3;
        sample_pixel(202,415);
        if (top.video.stage2_pose!=7 || {red,green,blue}!=12'h754)
            $fatal(1,"stage-two landing pose keeps the feet planted");
        top.game.landing_frames=0; top.game.height=16;
        sample_pixel(202,415);
        if (top.video.stage2_pose!=7 || {red,green,blue}!=12'h754)
            $fatal(1,"stage-two crouch keeps the last sprite row aligned with the floor");
        top.game.height=32; top.game.stride=0;

        top.game.form=2; top.game.stride=3;
        sample_pixel(224,410);
        if ({red,green,blue}!=12'hfc5) $fatal(1,"stage-three run draws the advancing foot");
        top.game.bubble_pose_frames=6;
        sample_pixel(224,374);
        if ({red,green,blue}!=12'h121) $fatal(1,"stage-three blow overrides the running pose");
        top.game.facing_left=1;
        sample_pixel(190,374);
        if ({red,green,blue}!=12'h121) $fatal(1,"stage-three blow mirrors with facing");
        top.game.bubble_pose_frames=0; top.game.stride=0; top.game.facing_left=0;

        // Render the final scene at the same camera position used in gameplay.
        top.game.camera=1472;
        top.game.player_x=1681;
        top.game.form=1;
        top.game.height=32;
        top.game.status=4; top.game.rescue_frame=83;
        sample_pixel(470,370);
        if (top.video.ending_laugh) $fatal(1,"keep the walk animation until the characters meet");
        top.game.rescue_frame=84;
        sample_pixel(470,370);
        if (!top.video.ending_laugh) $fatal(1,"start laughing once the walk ends");
        top.game.status=3;
        top.game.rescue_frame=120;
        top.video.h=0; top.video.v=238;
        while(top.video.v!=240 || top.video.h!=2) @(negedge top.pixel_clk);
        if (top.video.gate_bottom != 165) $fatal(1,"raised gate position");
        fd=$fopen("/tmp/dragon-rescue.ppm","wb");
        if (!fd) $fatal(1,"could not save rescue simulation");
        $fwrite(fd,"P6\n640 190\n255\n");
        pose_pixels=0; player_pixels=0;
        for(y=240;y<430;y=y+1) begin
            for(x=0;x<800;x=x+1) begin
                if(x<640) begin
                    $fwrite(fd,"%c%c%c",{red,red},{green,green},{blue,blue});
                    if (top.video.ending_here && top.video.ending_rgb != 0)
                        if (x >= 466) pose_pixels=pose_pixels+1;
                        else player_pixels=player_pixels+1;
                end
                @(negedge top.pixel_clk);
            end
        end
        $fclose(fd);
        if (pose_pixels < 100 || player_pixels < 100)
            $fatal(1,"both characters must be laughing in the final scene");
        $display("PASS: PS/2 make/break, full VGA raster and rescue station");
        $finish;
    end
endmodule

module BUFG (input I, output O);
    assign O=I;
endmodule


module dragon_tilt_tb;
    reg clk=0, frame_tick=0, miso=0;
    always #5 clk=~clk;
    wire sclk, mosi, cs_n, left, right, jump, sample_valid;
    wire [7:0] part_id;
    wire signed [15:0] x_mg, y_mg, z_mg;
    dragon_tilt #(.CLOCK_HZ(1000)) dut (
        .clk(clk), .frame_tick(frame_tick), .miso(miso), .sclk(sclk), .mosi(mosi),
        .cs_n(cs_n), .left(left), .right(right), .jump(jump), .sample_valid(sample_valid),
        .part_id(part_id), .x_mg(x_mg), .y_mg(y_mg), .z_mg(z_mg)
    );

    integer transaction=0, edges=0;
    reg [63:0] received=0;
    reg [15:0] sx=0, sy=0, sz=1000;
    wire [63:0] sensor_data = {16'd0,sx[7:0],sx[15:8],sy[7:0],sy[15:8],sz[7:0],sz[15:8]};
    localparam [39:0] ID_REPLY = 40'h0000ad1df2;
    always @(negedge cs_n) begin
        edges=0; received=0; miso=0;
    end
    always @(posedge sclk) begin
        if (cs_n) $fatal(1,"SPI clock while chip is deselected");
        received={received[62:0],mosi};
        edges=edges+1;
    end
    always @(negedge sclk) begin
        if (!cs_n) begin
            if (transaction==1 && edges<40) miso=ID_REPLY[39-edges];
            else if (transaction>=4 && edges<64) miso=sensor_data[63-edges];
            else miso=0;
        end
    end
    always @(posedge cs_n) begin
        if (edges!=0) begin
            case (transaction)
                0: if (edges!=24 || received[23:0]!=24'h0a1f52) $fatal(1,"SPI reset");
                1: if (edges!=40 || received[39:24]!=16'h0b00) $fatal(1,"SPI ID read");
                2: if (edges!=24 || received[23:0]!=24'h0a2c13) $fatal(1,"SPI filter write");
                3: if (edges!=24 || received[23:0]!=24'h0a2d02) $fatal(1,"SPI measurement write");
                default: if (edges!=64 || received[63:48]!=16'h0b0e) $fatal(1,"SPI XYZ burst");
            endcase
            transaction=transaction+1;
        end
    end

    task sample;
        input signed [15:0] x,y,z;
        begin
            sx=x; sy=y; sz=z;
            while (!sample_valid) @(negedge clk);
            if (x_mg!==x || y_mg!==y || z_mg!==z || part_id!=8'hf2)
                $fatal(1,"XYZ byte ordering or sign: got %0d %0d %0d",x_mg,y_mg,z_mg);
            @(negedge clk);
        end
    endtask

    task next_frame;
        begin
            frame_tick=1;
            @(negedge clk);
            frame_tick=0;
        end
    endtask

    initial begin
        @(negedge clk);
        sample(-299,299,1000);
        if ({jump,right,left}!=0) $fatal(1,"just below 0.3 g is inactive");
        sample(300,-299,20);
        if ({jump,right,left}!=0) $fatal(1,"positive X does not jump");
        sample(0,300,20);
        if ({jump,right,left}!=3'b001) $fatal(1,"positive Y at 0.3 g moves left");
        sample(0,270,87);
        if ({jump,right,left}!=3'b001) $fatal(1,"left holds at the release boundary");
        sample(0,269,87);
        if ({jump,right,left}!=0) $fatal(1,"left releases inside 0.27 g");
        sample(-300,-300,-400);
        if ({jump,right,left}!=3'b110) $fatal(1,"negative Y moves right and negative X jumps");
        sample(0,-270,1000);
        if (!jump || !right) $fatal(1,"right hysteresis and short jump capture");
        next_frame();
        if (jump || left || !right) $fatal(1,"jump releases after the captured frame");
        sample(-300,-269,0);
        if (!jump || right || left) $fatal(1,"right releases and jump rearms");
        next_frame();
        sample(-270,0,0);
        if (!jump) $fatal(1,"jump hold hysteresis");
        sample(-269,0,1000);
        if (jump) $fatal(1,"jump releases inside 0.27 g");
        $display("PASS: ADXL362 mode 0 SPI, Y +/-0.3 g movement and X -0.3 g jump");
        $finish;
    end

    initial begin
        #500000;
        $fatal(1,"accelerometer test timed out: op=%0d transaction=%0d edges=%0d reply=%h",dut.operation,transaction,edges,dut.response);
    end
endmodule


module dragon_pc_input_tb;
    reg clk=0, frame_tick=0, rx=1;
    wire tx;
    wire [5:0] keys;
    reg [1:0] audio_state=0;
    reg [3:0] enemy_audio_count=0;
    always #5 clk=~clk;
    dragon_pc_input dut(clk,frame_tick,rx,audio_state,enemy_audio_count,tx,keys);

    task send;
        input [7:0] value;
        input stop_bit;
        integer i;
        begin
            rx=0;
            repeat(217) @(negedge clk);
            for(i=0;i<8;i=i+1) begin
                rx=value[i];
                repeat(217) @(negedge clk);
            end
            rx=stop_bit;
            repeat(217) @(negedge clk);
            rx=1;
            repeat(400) @(negedge clk);
        end
    endtask

    task frame;
        begin
            frame_tick=1;
            @(negedge clk);
            frame_tick=0;
        end
    endtask

    task expect_reply;
        input [7:0] expected;
        reg [7:0] received;
        integer i;
        begin
            @(negedge tx);
            repeat(108) @(negedge clk);
            if (tx!==0) $fatal(1,"reply start");
            for(i=0;i<8;i=i+1) begin
                repeat(217) @(negedge clk);
                received[i]=tx;
            end
            repeat(217) @(negedge clk);
            if (tx!==1 || received!==expected)
                $fatal(1,"expected UART reply %h, got %h",expected,received);
        end
    endtask

    initial begin
        @(negedge clk);
        fork send(8'h81,1); begin expect_reply(8'h81); expect_reply(8'he0); expect_reply(8'hd0); end join
        audio_state=1; enemy_audio_count=2;
        fork send(8'h81,1); begin expect_reply(8'h81); expect_reply(8'he1); expect_reply(8'hd2); end join
        audio_state=2;
        fork send(8'h81,1); begin expect_reply(8'h81); expect_reply(8'he2); expect_reply(8'hd2); end join
        audio_state=3;
        fork send(8'h81,1); begin expect_reply(8'h81); expect_reply(8'he3); expect_reply(8'hd2); end join
        if (keys!=5'b00001) $fatal(1,"left");
        send(8'h86,1);
        if (keys!=5'b00110) $fatal(1,"right/down and left release");
        send(8'h03,1);
        if (keys!=5'b00110) $fatal(1,"reject invalid header");
        send(8'h81,0);
        if (keys!=5'b00110) $fatal(1,"reject invalid stop bit");
        send(8'hb8,1);
        if (keys!=6'b111000) $fatal(1,"jump and Enter");
        send(8'h80,1);
        if (keys!=6'b111000) $fatal(1,"short jump and Enter must survive to frame");
        frame();
        if (keys!=0) $fatal(1,"jump and Enter must release after frame");
        send(8'h82,1);
        dut.alive=2;
        repeat(3) @(negedge clk);
        if (keys!=0) $fatal(1,"serial disconnect must release movement");
        $display("PASS: PC UART arrows, Z, Enter, short taps, disconnect and audio replies");
        $finish;
    end
endmodule
