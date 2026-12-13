-- ============ КОНСТАНТЫ ============
W, H = 600, 420
GROUND = H - 10          -- уровень земли
NET_X = W / 2
NET_TOP = 260            -- верх сетки
HEAD_R = 24              --  РАДИУС ГОЛОВЫ 
BALL_R = 10              --  мяч

-- ============ СОСТОЯНИЕ ============
-- Позиция x,y  центр головы
left  = { x = 80,  y = GROUND - HEAD_R - 10, vy = 0, dir = 1 }
right = { x = W - 80, y = GROUND - HEAD_R - 10, vy = 0, dir = -1 }

ball = {
    x = 0, y = 0, vx = 0, vy = 0,
    active = false,
    hits = 0,
    side = 0
}

score_l, score_r = 0, 0
server = 1
game_over = false
winner = ""
msg_timer = 0

GRAVITY = 400
PUSH    = 240

-- ============ УТИЛИТЫ ============
function clamp(v, lo, hi) return v < lo and lo or (v > hi and hi or v) end

-- Отрисовка 
function draw_player(p)
    -- Тело (круг)
    circle(p.x, p.y, HEAD_R)
    
    -- Глаз (просто точка)
    local eye_offset = p.dir * 6
    circle(p.x + eye_offset, p.y - 6, 4)
    
    -- Нос (треугольник, торчащий вбок)
    local nx = p.x + (p.dir * HEAD_R)
    local ny = p.y
    line(nx, ny, nx + p.dir*10, ny - 6)
    line(nx + p.dir*10, ny - 6, nx + p.dir*10, ny + 6)
    line(nx + p.dir*10, ny + 6, nx, ny)
    
    -- Ножки (две короткие палочки)
    line(p.x - 8, p.y + HEAD_R - 4, p.x - 8, p.y + HEAD_R + 10)
    line(p.x + 8, p.y + HEAD_R - 4, p.x + 8, p.y + HEAD_R + 10)
end

-- Вывод числа из квадратиков
function draw_number(n, x, y, scale)
    local segs = {
        [0] = "abcdef", [1] = "bc", [2] = "abdeg", [3] = "abcdg",
        [4] = "bcfg",   [5] = "acdfg", [6] = "acdefg",
        [7] = "abc",    [8] = "abcdefg", [9] = "abcdfg"
    }
    local pattern = segs[n] or ""
    local w, h = 8*scale, 14*scale
    local function seg(sx, sy, sw, sh)
        rect(x + sx*scale, y + sy*scale, sw*scale, sh*scale)
    end
    if pattern:find("a") then seg(1, 0, w-2, 2) end
    if pattern:find("b") then seg(w-2, 1, 2, h/2-1) end
    if pattern:find("c") then seg(w-2, h/2, 2, h/2-1) end
    if pattern:find("d") then seg(1, h-2, w-2, 2) end
    if pattern:find("e") then seg(0, h/2, 2, h/2-1) end
    if pattern:find("f") then seg(0, 1, 2, h/2-1) end
    if pattern:find("g") then seg(1, h/2-1, w-2, 2) end
end

function draw_score()
    local s = tostring(score_l)
    for i = 1, #s do
        draw_number(tonumber(s:sub(i,i)), 20 + (i-1)*24, 10, 1.5)
    end
    s = tostring(score_r)
    for i = 1, #s do
        draw_number(tonumber(s:sub(i,i)), W - 20 - (#s-i+1)*24, 10, 1.5)
    end
end

-- ============ ПОДАЧА / РЕСТАРТ ============
function serve()
    ball.active = true
    ball.hits = 0
    ball.side = 0
    ball.vy = 0
    if server == 1 then
        ball.x = left.x + 40
        ball.y = NET_TOP - 80
        ball.vx = 80
    else
        ball.x = right.x - 40
        ball.y = NET_TOP - 80
        ball.vx = -80
    end
end

function reset_round(scorer)
    if scorer == 1 then score_l = score_l + 1 else score_r = score_r + 1 end
    server = (scorer == 1) and 1 or 2
    if score_l >= 15 or score_r >= 15 then
        game_over = true
        winner = (score_l >= 15) and "LEFT" or "RIGHT"
    else
        ball.active = false
        msg_timer = 1.0
    end
end

-- ============ ФИЗИКА ============
function ball_physics(dt)
    if not ball.active then return end
    ball.vy = ball.vy + GRAVITY * dt
    ball.x = ball.x + ball.vx * dt
    ball.y = ball.y + ball.vy * dt

    if ball.x < 0 then
        ball.x = 0; ball.vx = -ball.vx
    end
    if ball.x + BALL_R*2 > W then
        ball.x = W - BALL_R*2; ball.vx = -ball.vx
    end
    if ball.y < 0 then
        ball.y = 0; ball.vy = -ball.vy
    end

    if ball.y + BALL_R*2 >= GROUND then
        ball.y = GROUND - BALL_R*2
        ball.active = false
        if ball.x + BALL_R < NET_X then
            reset_round(2)
        else
            reset_round(1)
        end
    end
end

function player_hit_ball(p, is_left)
    if not ball.active then return end
    -- Столкновение с круглой головой
    local dist_x = (p.x) - (ball.x + BALL_R)
    local dist_y = (p.y) - (ball.y + BALL_R)
    local dist_sq = dist_x*dist_x + dist_y*dist_y
    local radius_sum = HEAD_R + BALL_R
    
    if dist_sq < radius_sum * radius_sum then
        ball.vy = -PUSH
        ball.vx = ball.vx * 0.3 + p.dir * 120
        local side = (ball.x + BALL_R < NET_X) and 1 or 2
        if side ~= ball.side then
            ball.side = side
            ball.hits = 0
        end
        ball.hits = ball.hits + 1
    end
end

function move_player(p, up, down, dt)
    local speed = 140
    if up   then p.y = p.y - speed*dt end
    if down then p.y = p.y + speed*dt end
    -- Ограничения по высоте с учетом  радиуса головы
    p.y = clamp(p.y, NET_TOP - 10, GROUND - HEAD_R - 10)
end

function update(dt)
    if game_over then
        if key("Return") then
            score_l, score_r = 0, 0
            game_over = false
            server = 1
            msg_timer = 0
            left.y  = GROUND - HEAD_R - 10
            right.y = GROUND - HEAD_R - 10
            ball.active = false
        end
        return
    end

    local spd_x = 100
    if key("a") then left.x  = clamp(left.x  - spd_x*dt, 30, NET_X-50) end
    if key("d") then left.x  = clamp(left.x  + spd_x*dt, 30, NET_X-50) end
    if key("Left")  then right.x = clamp(right.x - spd_x*dt, NET_X+50, W-30) end
    if key("Right") then right.x = clamp(right.x + spd_x*dt, NET_X+50, W-30) end

    move_player(left,  key("w"), key("s"), dt)
    move_player(right, key("Up"), key("Down"), dt)

    if key("d") then left.dir = 1 end
    if key("a") then left.dir = -1 end
    if key("Right") then right.dir = 1 end
    if key("Left")  then right.dir = -1 end

    if not ball.active and not game_over then
        msg_timer = msg_timer - dt
        if msg_timer <= 0 then serve() end
    end

    ball_physics(dt)
    player_hit_ball(left,  true)
    player_hit_ball(right, false)
end

-- ============ РИСОВАНИЕ ============
function draw()
    -- Сетка
    for y = NET_TOP, GROUND, 8 do
        line(NET_X, y, NET_X, math.min(y+4, GROUND))
    end
    -- Земля
    line(0, GROUND, W, GROUND)

    draw_player(left)
    draw_player(right)

    -- Мяч
    if ball.active then
        circle(ball.x + BALL_R, ball.y + BALL_R, BALL_R)
        line(ball.x + BALL_R, ball.y + 2, ball.x + BALL_R, ball.y + BALL_R*2 - 2)
        line(ball.x + 2, ball.y + BALL_R, ball.x + BALL_R*2 - 2, ball.y + BALL_R)
        local offset = BALL_R * 0.7
        line(ball.x + BALL_R - offset, ball.y + BALL_R - offset, 
             ball.x + BALL_R + offset, ball.y + BALL_R + offset)
        line(ball.x + BALL_R - offset, ball.y + BALL_R + offset, 
             ball.x + BALL_R + offset, ball.y + BALL_R - offset)
    end

    draw_score()

    if game_over then
        rect(W/2 - 60, H/2 - 10, 120, 20)
    elseif not ball.active then
        local blink = (math.floor(msg_timer * 4) % 2 == 0)
        if blink then rect(W/2 - 4, H/2 - 4, 8, 8) end
    end
end