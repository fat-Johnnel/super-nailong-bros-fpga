module dragon_game (
    input clk, frame_tick,
    input left, right, down, jump, run, attack, start, new_game,
    output reg signed [11:0] player_x, camera,
    output reg [8:0] feet,
    output reg [5:0] height,
    output reg facing_left, grounded, braking,
    output reg [1:0] form,
    output reg [2:0] stride,
    output wire rising, landing, bubble_blowing,
    output reg [6:0] invincible,
    output reg cellar,
    output reg [2:0] status,
    output wire [1:0] audio_state,
    output reg [3:0] enemy_audio_count,
    output reg [6:0] rescue_frame, death_frame,
    output reg [23:0] score,
    output reg [7:0] coins,
    output reg [11:0] time_left,
    output reg [3:0] lives,
    output reg [9:0] spent,
    output wire [15:0] collected,
    output reg [3:0] bump_id,
    output reg [3:0] bump_age,
    output reg [10:0] item_x,
    output reg [8:0] item_y,
    output reg [2:0] item,
    output wire [54:0] enemy_positions,
    output wire [9:0] enemy_states,
    output wire [29:0] enemy_drops,
    output wire [34:0] enemy_defeats,
    output wire [21:0] fire_positions,
    output wire [17:0] fire_heights,
    output wire [1:0] fire_live
);
    `include "dragon_map.vh"

    initial begin
        player_x = INTRO_SPAWN;
        camera = INTRO_CAMERA;
        feet = 208;
        height = 16;
        facing_left = 0;
        grounded = 1;
        braking = 0;
        form = 0;
        stride = 0;
        invincible = 0;
        death_frame = 0;
        enemy_audio_count = 0;
        cellar = 0;
        status = 0;
        rescue_frame = 0;
        score = 0;
        coins = 0;
        time_left = 12'h300;
        lives = 3;
        spent = 0;
        bump_id = 0;
        bump_age = 0;
        item_x = 0;
        item_y = 0;
        item = 0;
    end
    localparam IDLE=0, INPUTS=1, MOVE_X=2, MOVE_Y=3, BUMP=4, COLLECT=5,
               ITEM=6, ENEMY=7, FIRE=8, FINISH=9;
    localparam PLAY=0, LOST=1, WON=3, RESCUE=4, DYING=5;
    localparam BOTTLE=2, BLUE_BUBBLE=3, BEAN_POP=4;
    reg [3:0] phase = IDLE;
    reg [4:0] scan = 0;
    reg [15:0] field_coins = 0, cellar_coins = 0;
    assign collected = cellar ? cellar_coins : field_coins;

    // Positions and velocities retain four fractional bits between frames.
    reg signed [15:0] x_fp = INTRO_SPAWN*16, y_fp = 3328;
    reg signed [7:0] vx = 0;
    reg signed [8:0] vy = 0;
    reg last_attack = 0, last_jump = 0, last_run = 0, last_down = 0, last_start = 0;
    reg last_new_game = 0, enemy_move_frame = 0;
    reg jump_edge = 0, fire_edge = 0;
    reg [4:0] jump_hold = 0;
    reg [3:0] walk_clock = 0;
    reg [2:0] landing_frames = 0;
    assign rising = vy < 0;
    assign landing = grounded && landing_frames != 0;
    reg [24:0] elapsed_pixels = 0;
    reg playing = 0;
    reg death_audio_started = 0;
    assign audio_state = death_audio_started ? 2'd3 :
                         status == WON ? 2'd2 : playing ? 2'd1 : 2'd0;
    reg wait_for_movement = 1;
    reg [6:0] item_age = 0;
    reg [3:0] hit_tile = 0;
    reg [10:0] exit_x = 0;
    reg signed [11:0] exit_camera = 0;
    reg [10:0] ex [0:ENEMIES-1];
    reg [1:0] estate [0:ENEMIES-1];
    reg [5:0] enemy_drop [0:ENEMIES-1];
    // {bubble hit, bucket when hit, animation frame}; zero frame is idle.
    reg [6:0] enemy_defeat [0:ENEMIES-1];
    reg [ENEMIES-1:0] edir = 0;
    reg [7:0] shell_time [0:ENEMIES-1];
    reg [10:0] fx [0:1];
    reg [8:0] fy [0:1];
    reg signed [5:0] fvy [0:1];
    reg [6:0] fire_age [0:1];
    reg [1:0] fire_dir = 0;
    reg [2:0] bubble_pose_frames = 0;
    assign bubble_blowing = bubble_pose_frames != 0;
    reg fell = 0, lethal = 0;
    reg [8:0] old_feet = 208;
    reg old_grounded = 1;
    integer j;
    initial begin
        for (j=0; j<ENEMIES; j=j+1) begin
            ex[j] = {enemy_home(j), 4'b0};
            estate[j] = 1;
            enemy_drop[j] = 0;
            enemy_defeat[j] = 0;
            shell_time[j] = 0;
        end
        for (j=0; j<2; j=j+1) begin
            fx[j]=0; fy[j]=0; fvy[j]=0; fire_age[j]=0;
        end
    end
    genvar g;
    generate
        for (g=0; g<ENEMIES; g=g+1) begin: enemies_to_video
            assign enemy_positions[g*11+:11] = ex[g];
            assign enemy_states[g*2+:2] = estate[g];
            assign enemy_drops[g*6+:6] = enemy_drop[g];
            assign enemy_defeats[g*7+:7] = enemy_defeat[g];
        end
        for (g=0; g<2; g=g+1) begin: fire_to_video
            assign fire_positions[g*11+:11] = fx[g];
            assign fire_heights[g*9+:9] = fy[g];
            assign fire_live[g] = fire_age[g] != 0;
        end
    endgenerate

    function solid;
        input signed [11:0] x;
        input [8:0] y;
        input current_stage, current_cellar;
        input [9:0] blocks_used;
        begin
            solid = y < 240 && (x < 0 ? y >= FLOOR :
                tile_at(x[10:4], y[7:4], current_stage, current_cellar, blocks_used) != EMPTY);
        end
    endfunction

    function [23:0] add_score;
        input [23:0] current, amount;
        reg [4:0] sum;
        reg carry;
        integer digit;
        begin
            carry=0;
            for (digit=0; digit<6; digit=digit+1) begin
                sum = {1'b0,current[digit*4+:4]} + {1'b0,amount[digit*4+:4]} + carry;
                carry = sum >= 10;
                add_score[digit*4+:4] = carry ? sum - 10 : sum;
            end
            if (carry) add_score = 24'h999999;
        end
    endfunction

    task gain_coin;
        begin
            score <= add_score(score, 24'h000200);
            if (coins == 8'h99) begin
                coins <= 0;
                if (lives < 9) lives <= lives + 1'b1;
            end else if (coins[3:0] == 9) coins <= {coins[7:4]+4'd1, 4'd0};
            else coins <= coins + 1'b1;
        end
    endtask

    task spawn_player;
        input signed [11:0] x;
        input [8:0] y;
        begin
            x_fp <= {x,4'b0}; y_fp <= {3'b0,y,4'b0};
            player_x <= x; feet <= y; vx <= 0; vy <= 0;
            grounded <= 1; jump_hold <= 0; braking <= 0; stride <= 0;
            walk_clock <= 0; landing_frames <= 0;
            fire_age[0] <= 0; fire_age[1] <= 0;
            bubble_pose_frames <= 0;
        end
    endtask

    task reset_stage;
        input require_movement;
        begin
            wait_for_movement <= require_movement;
            spawn_player(require_movement ? INTRO_SPAWN : 12'sd32, FLOOR);
            camera <= require_movement ? INTRO_CAMERA : 12'sd0; cellar <= 0; field_coins <= 0; cellar_coins <= 0;
            rescue_frame <= 0; death_frame <= 0; death_audio_started <= 0;
            spent <= 0; bump_age <= 0; time_left <= 12'h300; elapsed_pixels <= 0; playing <= 0;
            item <= 0; invincible <= 0; facing_left <= 0; status <= PLAY;
            for (j=0; j<ENEMIES; j=j+1) begin
                ex[j] <= {enemy_home(j),4'b0};
                estate[j] <= 1;
                enemy_drop[j] <= 0;
                enemy_defeat[j] <= 0;
                shell_time[j] <= 0;
            end
            edir <= 0; enemy_move_frame <= 0;
        end
    endtask

    wire signed [7:0] speed_limit = run ? 8'sd68 : 8'sd40;
    wire signed [7:0] accel = grounded ? 8'sd8 : 8'sd5;
    wire [8:0] head = feet - height;
    wire [5:0] next_height = form != 0 && !down ? 32 : 16;
    wire [5:0] usable_height = next_height == 32 && height != 32 &&
        (solid(player_x, feet-32, 1'b0, cellar, spent) ||
         solid(player_x+12'sd15, feet-32, 1'b0, cellar, spent)) ? 6'd16 : next_height;

    wire signed [15:0] want_x = x_fp + vx;
    wire signed [11:0] max_x = cellar ? 12'sd310 : 12'sd1776;
    wire signed [11:0] bounded_x = want_x < $signed({camera,4'b0}) ? camera :
        want_x > $signed({max_x,4'b0}) ? max_x : $signed(want_x[15:4]);
    wire signed [11:0] side_x = vx > 0 ? bounded_x+12'sd15 : bounded_x;
    wire wall = solid(side_x,head,1'b0,cellar,spent) ||
                solid(side_x,feet-1'b1,1'b0,cellar,spent) ||
                (height == 32 && solid(side_x,feet-16,1'b0,cellar,spent));
    wire signed [15:0] want_y = y_fp + vy;
    wire [8:0] candidate_feet = want_y[12:4];
    wire [8:0] candidate_head = candidate_feet - height;
    wire [8:0] vertical_edge = vy < 0 ? candidate_head : candidate_feet;
    wire signed [11:0] right_x = player_x + 12'sd15;
    wire solid_left = solid(player_x,vertical_edge,1'b0,cellar,spent);
    wire solid_right = solid(right_x,vertical_edge,1'b0,cellar,spent);
    wire [15:0] scanned_block = block_at(1'b0,scan[3:0]);
    wire [15:0] scanned_coin = coin_at(cellar,1'b0,scan[3:0]);
    wire signed [11:0] coin_x = {1'b0,scanned_coin[14:8],4'b0};
    wire [8:0] coin_y = {1'b0,scanned_coin[3:0],4'b0};

    wire [2:0] enemy_index = scan[2:0];
    wire [10:0] enemy_x = ex[enemy_index];
    wire signed [11:0] enemy_level_x = {1'b0,enemy_x};
    wire signed [11:0] item_level_x = {1'b0,item_x};
    wire [1:0] enemy_state = estate[enemy_index];
    wire [6:0] defeat = enemy_defeat[enemy_index];
    wire [4:0] defeat_frame = defeat[4:0];
    wire [8:0] enemy_top = enemy_state == 2 || enemy_state == 3 ? 199 : 194;
    wire [10:0] enemy_next = edir[enemy_index] ? enemy_x+1'b1 : enemy_x-1'b1;
    wire [10:0] enemy_edge = edir[enemy_index] ? enemy_next+11'd13 : enemy_next;
    wire enemy_wall = solid(enemy_edge,201,1'b0,1'b0,spent);
    wire enemy_pit = !solid(enemy_edge,FLOOR,1'b0,1'b0,spent);
    wire [5:0] drop = enemy_drop[enemy_index];
    wire [10:0] roll_x = edir[enemy_index] ? enemy_next+11'd2 : enemy_next-11'd2;
    wire [10:0] roll_edge = edir[enemy_index] ? roll_x+11'd13 : roll_x;
    wire [10:0] roll_destination = solid(roll_edge,201,1'b0,1'b0,spent) ? enemy_next : roll_x;
    wire roll_unsupported = !solid(roll_destination+11'd7,FLOOR,1'b0,1'b0,spent);
    wire is_bucket = enemy_state[1];
    wire stomp_from_above = vy >= 0 && feet >= old_feet &&
        (old_feet <= enemy_top+9'd3 || (is_bucket && !old_grounded && old_feet < FLOOR));
    wire movement_requested = (left != right) || jump;
    wire enemy_overlap = player_x < enemy_level_x+12'sd14 && right_x >= enemy_level_x &&
        feet >= enemy_top && head < FLOOR;
    wire fire_hits_enemy =
        ((fire_age[0] != 0 && fx[0]+11'd5 >= enemy_x && fx[0] < enemy_x+11'd14 && fy[0]>=enemy_top) ||
         (fire_age[1] != 0 && fx[1]+11'd5 >= enemy_x && fx[1] < enemy_x+11'd14 && fy[1]>=enemy_top));
    wire fire_index = scan[0];
    wire [10:0] fire_next_x = fire_dir[fire_index] ? fx[fire_index]-11'd4 : fx[fire_index]+11'd4;
    wire signed [11:0] fire_level_x = {1'b0,fire_next_x};
    wire [8:0] fire_next_y = fy[fire_index] + {{3{fvy[fire_index][5]}},fvy[fire_index]};

    always @(posedge clk) begin
        case (phase)
            IDLE: if (frame_tick) begin
                last_jump <= jump; last_run <= run; last_down <= down; last_start <= start;
                last_new_game <= new_game;
                jump_edge <= jump && !last_jump;
                last_attack <= attack;
                fire_edge <= (run && !last_run) || (attack && !last_attack);
                if (bubble_blowing) bubble_pose_frames <= bubble_pose_frames-1'b1;
                scan <= 0; old_feet <= feet; old_grounded <= grounded;
                fell <= 0; lethal <= 0;
                if (new_game && !last_new_game) begin
                    reset_stage(1'b1);
                    lives <= 3; coins <= 0; score <= 0; form <= 0; height <= 16;
                end else if (status == DYING) begin
                    death_frame <= death_frame+1'b1;
                    if (feet >= 9'd240+{3'b0,height}) death_audio_started <= 1;
                    if (death_frame >= 7) begin
                        y_fp <= want_y;
                        feet <= candidate_feet;
                        if (vy < 112) vy <= vy+9'sd10;
                    end
                    if ((death_frame >= 34 && feet > 272) || death_frame == 73) begin
                        status <= LOST;
                        death_audio_started <= 1;
                        form <= 0; height <= 16;
                    end
                end else if (status == RESCUE) begin
                    if (rescue_frame == 120) status <= WON;
                    else rescue_frame <= rescue_frame+1'b1;
                end else if (status != PLAY) begin
                    if (start && !last_start) begin
                        reset_stage(status == WON || lives == 0);
                        if (status == WON || (status == LOST && lives == 0)) begin
                            lives <= 3; coins <= 0; score <= 0; form <= 0; height <= 16;
                        end
                    end else if (status == WON) begin
                        // Loop the last 32 frames without closing the gate or replaying the clear sound.
                        rescue_frame <= rescue_frame == 127 ? 7'd96 : rescue_frame+1'b1;
                    end
                end else if (!playing && !(movement_requested || (start && !wait_for_movement))) begin
                    phase <= IDLE;
                end else if (down && !last_down && !cellar && feet == 176 &&
                             player_x >= 192 && player_x <= 208) begin
                    exit_x <= 38*16+8; exit_camera <= camera;
                    cellar <= 1; camera <= 0; spawn_player(24,FLOOR);
                end else if (down && !last_down && cellar && feet == 176 &&
                             player_x >= 272 && player_x <= 288) begin
                    cellar <= 0;
                    camera <= $signed({1'b0,exit_x})-12'sd136 > exit_camera ?
                        $signed({1'b0,exit_x})-12'sd136 : exit_camera;
                    spawn_player($signed({1'b0,exit_x}),192);
                end else begin
                    playing <= 1;
                    wait_for_movement <= 0;
                    enemy_move_frame <= !enemy_move_frame;
                    phase <= INPUTS;
                end
            end
            INPUTS: begin
                height <= usable_height;
                braking <= grounded && ((left && vx > 0) || (right && vx < 0));
                if (left && !right) begin
                    facing_left <= 1;
                    vx <= vx > -speed_limit+accel ? vx-accel : -speed_limit;
                end else if (right && !left) begin
                    facing_left <= 0;
                    vx <= vx < speed_limit-accel ? vx+accel : speed_limit;
                end else if (vx > 3) vx <= vx-4;
                else if (vx < -3) vx <= vx+4;
                else vx <= 0;

                if (landing_frames != 0) landing_frames <= landing_frames-1'b1;
                if (grounded && jump_edge) begin
                    vy <= -9'sd102; grounded <= 0; jump_hold <= 12; landing_frames <= 0;
                end else if (!grounded && vy < 0 && jump && jump_hold != 0) begin
                    vy <= vy+9'sd4; jump_hold <= jump_hold-1'b1;
                end else if (!grounded && vy < -9'sd40 && !jump) begin
                    vy <= -9'sd40; jump_hold <= 0;
                end else if (vy < 112) vy <= vy+9'sd10;

                if (invincible != 0) invincible <= invincible-1'b1;
                if (bump_age != 0) bump_age <= bump_age-1'b1;
                if (elapsed_pixels >= 25'd24580000) begin
                    elapsed_pixels <= elapsed_pixels-25'd24580000;
                    if (time_left == 1) begin
                        time_left <= 0; lethal <= 1;
                    end else if (time_left[3:0] != 0) time_left <= time_left-1'b1;
                    else if (time_left[7:4] != 0) time_left <= time_left-12'h007;
                    else time_left <= time_left-12'h067;
                end else elapsed_pixels <= elapsed_pixels+25'd420000;

                phase <= MOVE_X;
            end
            MOVE_X: begin
                if (vx != 0 && wall) begin
                    if (vx > 0) begin
                        player_x <= {side_x[11:4]-8'd1,4'b0};
                        x_fp <= {side_x[11:4]-8'd1,8'b0};
                    end else begin
                        player_x <= {side_x[11:4]+8'd1,4'b0};
                        x_fp <= {side_x[11:4]+8'd1,8'b0};
                    end
                    vx <= 0;
                end else begin
                    player_x <= bounded_x;
                    x_fp <= bounded_x == $signed(want_x[15:4]) ? want_x : {bounded_x,4'b0};
                end
                phase <= MOVE_Y;
            end
            MOVE_Y: begin
                phase <= right_x < 0 ? FINISH : COLLECT;
                if (vy >= 0 && (solid_left || solid_right)) begin
                    feet <= {vertical_edge[8:4],4'b0};
                    y_fp <= {3'b0,vertical_edge[8:4],8'b0};
                    if (!grounded && vy >= 24) landing_frames <= 4;
                    vy <= 0; grounded <= 1;
                end else if (vy < 0 && (solid_left || solid_right)) begin
                    feet <= {vertical_edge[8:4]+5'd1,4'b0}+height;
                    y_fp <= ({3'b0,vertical_edge[8:4]+5'd1,8'b0})+{6'b0,height,4'b0};
                    vy <= 0; jump_hold <= 0;
                    hit_tile <= vertical_edge[7:4];
                    if (!cellar && right_x >= 0) phase <= BUMP;
                end else begin
                    y_fp <= want_y; feet <= candidate_feet; grounded <= 0;
                    if (candidate_feet >= 239 || want_y < 0) fell <= 1;
                end
            end
            BUMP: begin
                if (!spent[scan] && scanned_block[6:3] == hit_tile &&
                    ((player_x >= 0 && scanned_block[13:7] == player_x[10:4]) ||
                     (right_x >= 0 && scanned_block[13:7] == right_x[10:4]))) begin
                    bump_id <= scan[3:0]; bump_age <= 8;
                    if (scanned_block[2:0] != 0 || form != 0) begin
                        spent[scan] <= 1;
                        if (scanned_block[2:0] == 1) gain_coin();
                        else score <= add_score(score, scanned_block[2:0] == 0 ? 24'h000050 : 24'h000100);
                        if (scanned_block[2:0] >= 2 || (scanned_block[2:0] == 1 && item == 0)) begin
                            item <= scanned_block[2:0] == 1 ? BEAN_POP : scanned_block[2:0];
                            item_x <= {scanned_block[13:7],4'b0}+1'b1;
                            item_y <= {1'b0,scanned_block[6:3],4'b0}-5;
                            item_age <= 0;
                        end
                    end
                    scan <= 0; phase <= COLLECT;
                end else if (scan == BLOCKS-1) begin scan <= 0; phase <= COLLECT; end
                else scan <= scan+1'b1;
            end
            COLLECT: begin
                if (!collected[scan] && player_x < coin_x+12'sd13 && right_x >= coin_x+12'sd3 &&
                    feet > coin_y+9'd2 && head < coin_y+9'd14) begin
                    if (cellar) cellar_coins[scan] <= 1;
                    else field_coins[scan] <= 1;
                    gain_coin();
                end
                if (scan == COINS-1) begin scan <= 0; phase <= ITEM; end
                else scan <= scan+1'b1;
            end
            ITEM: begin
                if (!cellar && item != 0) begin
                    if (item_age < 127) item_age <= item_age+1'b1;
                    if (item == BEAN_POP) begin
                        if (item_age == 23) item <= 0;
                        else if (item_age < 12) item_y <= item_y-1'b1;
                        else item_y <= item_y+1'b1;
                    end else if (item_age < 9) item_y <= item_y-1'b1;
                    else if ((item == BOTTLE || form != 0) &&
                        player_x < item_level_x+12'sd14 && right_x >= item_level_x && feet > item_y && head < item_y+9'd14) begin
                        if (item == BOTTLE && form == 0) form <= 1;
                        if (item == BLUE_BUBBLE) form <= 2;
                        score <= add_score(score,24'h001000); item <= 0;
                    end
                end
                if (player_x >= 0 && form == 2 && fire_edge && (fire_age[0] == 0 || fire_age[1] == 0)) begin
                    bubble_pose_frames <= 3'd6;
                    if (fire_age[0] == 0) begin
                        fx[0] <= player_x+11'd7; fy[0] <= head+9'd12; fvy[0] <= 1;
                        fire_age[0] <= 85; fire_dir[0] <= facing_left;
                    end else begin
                        fx[1] <= player_x+11'd7; fy[1] <= head+9'd12; fvy[1] <= 1;
                        fire_age[1] <= 85; fire_dir[1] <= facing_left;
                    end
                end
                phase <= cellar ? FIRE : ENEMY;
            end
            ENEMY: begin
                if (defeat_frame != 0) begin
                    if (defeat_frame == (defeat[6] ? BUBBLE_FRAMES : SQUASH_FRAMES))
                        enemy_defeat[scan] <= 0;
                    else enemy_defeat[scan] <= {defeat[6:5],defeat_frame+5'd1};
                end else if (enemy_state != 0) begin
                    if (drop != 0) begin
                        // A kicked bucket carries its momentum until it drops out of view.
                        if (drop >= 41) begin
                            estate[scan] <= 0;
                            enemy_drop[scan] <= 0;
                            enemy_audio_count <= enemy_audio_count+1'b1;
                        end else begin
                            if (enemy_move_frame) ex[scan] <= roll_x;
                            enemy_drop[scan] <= drop+(drop < 8 ? 6'd1 : drop < 16 ? 6'd2 : 6'd4);
                        end
                    end else if (fire_hits_enemy) begin
                        estate[scan] <= 0;
                        enemy_defeat[scan] <= {1'b1,is_bucket,5'd1};
                        enemy_audio_count <= enemy_audio_count+1'b1;
                        score <= add_score(score,24'h000200);
                        if (fire_age[0] != 0 && fx[0]+11'd5 >= enemy_x && fx[0] < enemy_x+11'd14 && fy[0]>=enemy_top)
                            fire_age[0] <= 0;
                        else fire_age[1] <= 0;
                    end else if (enemy_overlap && stomp_from_above) begin
                        vy <= -9'sd66; grounded <= 0; jump_hold <= 0;
                        if (is_bucket) begin
                            // Resolve at the rim before starting the rebound.
                            feet <= enemy_top;
                            y_fp <= {3'b0,enemy_top,4'b0};
                            invincible <= invincible < 8 ? 8 : invincible;
                        end
                        if (scan[0] && enemy_state == 1) begin
                            estate[scan] <= 2; shell_time[scan] <= 0;
                        end else if (enemy_state == 2) begin
                            estate[scan] <= 3; edir[scan] <= player_x <= enemy_level_x;
                        end else if (enemy_state == 3) begin
                            estate[scan] <= 2; shell_time[scan] <= 0;
                        end else begin
                            estate[scan] <= 0;
                            enemy_defeat[scan] <= 7'd1;
                            enemy_audio_count <= enemy_audio_count+1'b1;
                        end
                        score <= add_score(score,24'h000100);
                    end else if (enemy_overlap && enemy_state == 2) begin
                        estate[scan] <= 3; edir[scan] <= player_x <= enemy_level_x;
                        invincible <= invincible < 12 ? 12 : invincible;
                    end else if (enemy_overlap && invincible == 0) begin
                        if (form == 0) lethal <= 1;
                        else begin form <= 0; height <= 16; invincible <= 100; end
                    end else if (enemy_state == 2) begin
                        if (shell_time[scan] == 210) estate[scan] <= 1;
                        else shell_time[scan] <= shell_time[scan]+1'b1;
                    end else if (enemy_move_frame && enemy_state == 3) begin
                        if (enemy_wall) edir[scan] <= !edir[scan];
                        else begin
                            ex[scan] <= roll_destination;
                            if (roll_unsupported) enemy_drop[scan] <= 1;
                        end
                    end else if (enemy_move_frame && player_x+12'sd300 > enemy_level_x && player_x < enemy_level_x+12'sd350) begin
                        if (enemy_wall || enemy_pit) edir[scan] <= !edir[scan];
                        else ex[scan] <= enemy_next;
                    end
                end
                if (scan == ENEMIES-1) begin scan <= 0; phase <= FIRE; end
                else scan <= scan+1'b1;
            end
            FIRE: begin
                if (fire_age[fire_index] != 0) begin
                    fire_age[fire_index] <= fire_age[fire_index]-1'b1;
                    if (fire_level_x < camera || fire_level_x >= camera+12'sd320 || fire_next_y >= 235 ||
                        solid(fire_next_x,fy[fire_index],1'b0,cellar,spent))
                        fire_age[fire_index] <= 0;
                    else begin
                        fx[fire_index] <= fire_next_x;
                        if (solid(fire_next_x,fire_next_y+9'd5,1'b0,cellar,spent)) fvy[fire_index] <= -6'sd5;
                        else begin
                            fy[fire_index] <= fire_next_y;
                            if (fvy[fire_index] < 6) fvy[fire_index] <= fvy[fire_index]+1'b1;
                        end
                    end
                end
                if (fire_index) phase <= FINISH;
                else scan <= 1;
            end
            FINISH: begin
                phase <= IDLE;
                if (grounded && (vx > 4 || vx < -4)) begin
                    if (stride == 0 || walk_clock >= (vx > 40 || vx < -40 ? 3 : 5)) begin
                        stride <= stride == 4 ? 1 : stride+1'b1;
                        walk_clock <= 0;
                    end else walk_clock <= walk_clock+1'b1;
                end else begin
                    stride <= 0;
                    walk_clock <= 0;
                end
                if (fell || lethal) begin
                    if (lives != 0) lives <= lives-1'b1;
                    status <= DYING; death_frame <= 0;
                    death_audio_started <= !fell;
                    invincible <= 0; grounded <= 0; braking <= 0; stride <= 0;
                    landing_frames <= 0; fire_age[0] <= 0; fire_age[1] <= 0;
                    bubble_pose_frames <= 0;
                    vy <= fell ? 9'sd64 : -9'sd96;
                end else if (!cellar && player_x+12'sd15 >= GOAL_X && grounded && feet == FLOOR) begin
                    score <= add_score(score,24'h005000);
                    status <= RESCUE;
                    rescue_frame <= 0;
                end else if (!cellar && player_x > camera+12'sd136 && camera < 12'sd1472)
                    camera <= player_x-12'sd136 > 12'sd1472 ? 12'sd1472 : player_x-12'sd136;
            end
            default: phase <= IDLE;
        endcase
    end
endmodule
