-- Enemy kinds. Each kind has: r, hp, score, color, touch damage, init/update/draw.
local U = require "src.util"
local F = require "src.fx"
local lg = love.graphics
local E = { types = {} }
local T = E.types
local PI2 = math.pi * 2

-- helpers ------------------------------------------------------------------
local function steer(e, tx, ty, spd, acc, dt)
  local nx, ny = U.norm(tx - e.x, ty - e.y)
  e.vx = e.vx + (nx * spd - e.vx) * math.min(1, acc * dt)
  e.vy = e.vy + (ny * spd - e.vy) * math.min(1, acc * dt)
end
E.steer = steer

local function move(e, dt, bounce)
  e.x = e.x + e.vx * dt
  e.y = e.y + e.vy * dt
  local r = e.r
  if e.x < U.AX + r then e.x = U.AX + r; if bounce then e.vx = math.abs(e.vx) end end
  if e.x > U.AX + U.AW - r then e.x = U.AX + U.AW - r; if bounce then e.vx = -math.abs(e.vx) end end
  if e.y < U.AY + r then e.y = U.AY + r; if bounce then e.vy = math.abs(e.vy) end end
  if e.y > U.AY + U.AH - r then e.y = U.AY + U.AH - r; if bounce then e.vy = -math.abs(e.vy) end end
end
E.move = move

local function col(e, a)
  local c = e.color
  local f = e.flash and e.flash > 0 and (e.boss and 0.45 or 1) or 0
  lg.setColor(c[1] + (1 - c[1]) * f, c[2] + (1 - c[2]) * f, c[3] + (1 - c[3]) * f, a or 1)
end
E.col = col

local function target(e, G)
  local p = G:target(e.x, e.y)
  if p then return p.x, p.y, p end
  return U.AX + U.AW / 2, U.AY + U.AH / 2, nil
end
E.target = target

local function outline(pts, w)
  lg.setLineWidth(w or 2.5)
  lg.setLineJoin("miter")
  lg.polygon("line", pts)
end

-- MOTE: small cyan triangle that steadily homes in --------------------------
T.mote = {
  name = "Mote", tip = "drifts straight at you",
  r = 12, hp = 1, score = 50, color = U.hex("#3ee8ff"), touch = 1, drop = 0.04,
  init = function(e) e.spd = 150 end,
  update = function(e, dt, G)
    local tx, ty = target(e, G)
    steer(e, tx, ty, e.spd * G.diff.speed, 2.5, dt)
    move(e, dt)
    e.ang = math.atan2(e.vy, e.vx)
  end,
  draw = function(e)
    col(e)
    outline(U.shape(e.x, e.y, e.ang, e.r, { 1.2, 0, -0.8, 0.85, -0.8, -0.85 }))
  end,
}

-- DARTER: orange chevron; stops, charges, then dashes in a line -------------
T.darter = {
  name = "Darter", tip = "pauses, then dashes in a straight line",
  r = 14, hp = 2, score = 100, color = U.hex("#ff8a1f"), touch = 1, drop = 0.06,
  init = function(e) e.st = "aim"; e.timer = U.rf(0.6, 1.4) end,
  update = function(e, dt, G)
    e.timer = e.timer - dt
    local tx, ty = target(e, G)
    if e.st == "aim" then
      e.vx, e.vy = e.vx * (1 - 4 * dt), e.vy * (1 - 4 * dt)
      local want = math.atan2(ty - e.y, tx - e.x)
      local d = (want - e.ang + math.pi) % PI2 - math.pi
      e.ang = e.ang + d * math.min(1, 6 * dt)
      if e.timer <= 0 then
        e.st = "dash"; e.timer = 0.55
        local s = 640 * G.diff.speed
        e.vx, e.vy = math.cos(e.ang) * s, math.sin(e.ang) * s
      end
    else
      if e.timer <= 0 then e.st = "aim"; e.timer = U.rf(0.7, 1.2) end
      if U.chance(0.5) then F.spark(e.x, e.y, -e.vx * 0.2, -e.vy * 0.2, e.color, 0.25, 2) end
    end
    move(e, dt, true)
  end,
  draw = function(e)
    local charge = e.st == "aim" and math.max(0, 1 - e.timer / 0.5) or 0
    col(e)
    outline(U.shape(e.x, e.y, e.ang, e.r, { 1.3, 0, -0.9, 0.9, -0.4, 0, -0.9, -0.9 }))
    if charge > 0 then
      lg.setColor(1, 0.9, 0.6, charge)
      lg.circle("fill", e.x, e.y, 3 + 3 * charge)
    end
  end,
}

-- ORBITER: yellow ring that circles a player while closing in ---------------
T.orbiter = {
  name = "Orbiter", tip = "circles you and slowly closes in",
  r = 14, hp = 2, score = 120, color = U.hex("#ffe03a"), touch = 1, drop = 0.06,
  init = function(e, G)
    local tx, ty = target(e, G)
    e.orad = U.dist(e.x, e.y, tx, ty)
    e.oang = math.atan2(e.y - ty, e.x - tx)
    e.odir = U.chance(0.5) and 1 or -1
  end,
  update = function(e, dt, G)
    local tx, ty = target(e, G)
    e.orad = math.max(0, e.orad - 55 * G.diff.speed * dt)
    if e.orad > 60 then
      e.oang = e.oang + e.odir * dt * math.min(2.4, 260 / e.orad)
      local dx, dy = tx + math.cos(e.oang) * e.orad, ty + math.sin(e.oang) * e.orad
      -- an orbit that runs off the arena shrinks quickly so orbiters never hug the wall
      if not U.inArena(dx, dy, 20) then e.orad = math.max(0, e.orad - 220 * dt) end
      steer(e, dx, dy, 330 * G.diff.speed, 5, dt)
    else
      steer(e, tx, ty, 220 * G.diff.speed, 3, dt)
    end
    move(e, dt)
  end,
  draw = function(e)
    col(e)
    lg.setLineWidth(2.5)
    lg.circle("line", e.x, e.y, e.r)
    local a = e.t * 6
    lg.circle("fill", e.x + math.cos(a) * 6, e.y + math.sin(a) * 6, 3.5)
    lg.circle("fill", e.x - math.cos(a) * 6, e.y - math.sin(a) * 6, 3.5)
  end,
}

-- SPLITTER: magenta pentagon that bursts into three shards ------------------
T.splitter = {
  name = "Splitter", tip = "bursts into three fast shards",
  r = 20, hp = 3, score = 150, color = U.hex("#ff3fd2"), touch = 1, drop = 0.1,
  init = function(e) e.spd = 105 end,
  update = function(e, dt, G)
    local tx, ty = target(e, G)
    steer(e, tx, ty, e.spd * G.diff.speed, 2, dt)
    move(e, dt)
    e.ang = e.ang + dt * 1.5
  end,
  draw = function(e)
    col(e)
    outline(U.poly(e.x, e.y, e.r, 5, e.ang))
    outline(U.poly(e.x, e.y, e.r * 0.45, 5, -e.ang), 2)
  end,
  death = function(e, G)
    for i = 0, 2 do
      local a = e.ang + i * PI2 / 3
      local s = G:spawn("shard", e.x + math.cos(a) * 10, e.y + math.sin(a) * 10, { instant = true })
      s.vx, s.vy = math.cos(a) * 320, math.sin(a) * 320
    end
  end,
}

T.shard = {
  name = "Shard", r = 8, hp = 1, score = 40, color = U.hex("#ff7ae6"), touch = 1, drop = 0.02,
  init = function(e) e.wob = U.rf(0, 6) end,
  update = function(e, dt, G)
    local tx, ty = target(e, G)
    local s = 240 * G.diff.speed
    local w = math.sin(e.t * 7 + e.wob) * 120
    local nx, ny = U.norm(tx - e.x, ty - e.y)
    steer(e, tx - ny * w, ty + nx * w, s, 2.2, dt)
    move(e, dt)
    e.ang = math.atan2(e.vy, e.vx)
  end,
  draw = function(e)
    col(e)
    outline(U.shape(e.x, e.y, e.ang, e.r, { 1.2, 0, -0.8, 0.7, -0.8, -0.7 }), 2)
  end,
}

-- WEAVER: lime hourglass that side-steps incoming shots ---------------------
T.weaver = {
  name = "Weaver", tip = "side-steps your shots",
  r = 15, hp = 2, score = 140, color = U.hex("#7dff3a"), touch = 1, drop = 0.07,
  init = function(e) e.cd = 0; e.dodge = 0 end,
  update = function(e, dt, G)
    e.cd = e.cd - dt
    e.dodge = e.dodge - dt
    if e.cd <= 0 then
      for _, b in ipairs(G.pbullets) do
        local dx, dy = e.x - b.x, e.y - b.y
        local d2 = dx * dx + dy * dy
        if d2 < 130 * 130 then
          local bx, by, bl = U.norm(b.vx, b.vy)
          local nx, ny, l = U.norm(dx, dy)
          if l > 0 and bx * nx + by * ny > 0.9 then
            local side = (bx * dy - by * dx) > 0 and 1 or -1
            local s = 420 * G.diff.speed
            e.vx, e.vy = -by * s * side, bx * s * side
            e.dodge, e.cd = 0.22, U.rf(0.5, 0.9)
            break
          end
        end
      end
    end
    if e.dodge <= 0 then
      local tx, ty = target(e, G)
      steer(e, tx, ty, 175 * G.diff.speed, 2.5, dt)
    end
    move(e, dt, true)
    e.ang = e.ang + dt * 2
  end,
  draw = function(e)
    col(e)
    local c, s = math.cos(e.ang), math.sin(e.ang)
    local r = e.r
    local pts = { e.x - c * r - s * r * 0.8, e.y - s * r + c * r * 0.8,
      e.x + c * r - s * r * 0.8, e.y + s * r + c * r * 0.8,
      e.x - c * r + s * r * 0.8, e.y - s * r - c * r * 0.8,
      e.x + c * r + s * r * 0.8, e.y + s * r - c * r * 0.8 }
    lg.setLineWidth(2.5)
    lg.line(pts[1], pts[2], pts[3], pts[4], pts[5], pts[6], pts[7], pts[8], pts[1], pts[2])
  end,
}

-- SPITTER: red octagon that parks and lobs slow orbs -------------------------
T.spitter = {
  name = "Spitter", tip = "parks and fires slow orbs at you",
  r = 18, hp = 4, score = 180, color = U.hex("#ff3b3b"), touch = 1, drop = 0.12,
  init = function(e)
    e.shot = U.rf(1.0, 2.2)
    e.gx, e.gy = U.rf(U.AX + 100, U.AX + U.AW - 100), U.rf(U.AY + 100, U.AY + U.AH - 100)
  end,
  update = function(e, dt, G)
    if U.dist(e.x, e.y, e.gx, e.gy) > 12 then
      steer(e, e.gx, e.gy, 100 * G.diff.speed, 2, dt)
    else
      e.vx, e.vy = e.vx * (1 - 3 * dt), e.vy * (1 - 3 * dt)
    end
    move(e, dt)
    e.shot = e.shot - dt
    if e.shot <= 0 then
      local tx, ty = target(e, G)
      local nx, ny = U.norm(tx - e.x, ty - e.y)
      local s = 260 * G.diff.speed
      G:shoot(e.x + nx * e.r, e.y + ny * e.r, nx * s, ny * s, e.color)
      e.shot = U.rf(2.0, 2.8)
      if U.chance(0.3) then e.gx, e.gy = U.rf(U.AX + 100, U.AX + U.AW - 100), U.rf(U.AY + 100, U.AY + U.AH - 100) end
    end
    e.ang = e.ang + dt * 0.6
  end,
  draw = function(e)
    col(e)
    outline(U.poly(e.x, e.y, e.r, 8, e.ang))
    local warn = math.max(0, 1 - e.shot / 0.5)
    lg.setColor(1, 0.5 + 0.5 * warn, 0.5 + 0.5 * warn, 0.5 + 0.5 * warn)
    lg.circle("fill", e.x, e.y, 4 + warn * 5)
  end,
}

-- BULWARK: heavy blue block, slow and tough ----------------------------------
T.bulwark = {
  name = "Bulwark", tip = "slow and heavily armored",
  r = 26, hp = 14, score = 400, color = U.hex("#4a7dff"), touch = 2, drop = 0.35, heavy = true,
  init = function(e) end,
  update = function(e, dt, G)
    local tx, ty = target(e, G)
    steer(e, tx, ty, 68 * G.diff.speed, 1.2, dt)
    move(e, dt)
    e.ang = e.ang + dt * 0.4
  end,
  draw = function(e)
    col(e)
    outline(U.poly(e.x, e.y, e.r, 4, e.ang), 3.5)
    outline(U.poly(e.x, e.y, e.r * 0.62, 4, e.ang + math.pi / 4), 2.5)
    local k = e.hp / e.maxhp
    lg.setColor(e.color[1], e.color[2], e.color[3], 0.6)
    lg.circle("fill", e.x, e.y, 3 + 5 * k)
  end,
}

-- TETHER: two nodes joined by a spinning beam --------------------------------
T.tether = {
  name = "Tether", tip = "two nodes with a beam between them; break a node",
  r = 11, hp = 3, score = 250, color = U.hex("#c48bff"), touch = 1, drop = 0.15,
  init = function(e)
    e.len = 120
    e.spin = U.chance(0.5) and 1.3 or -1.3
    e.parts = { { r = 11, hp = 3 }, { r = 11, hp = 3 } }
  end,
  update = function(e, dt, G)
    local alive = 0
    for _, p in ipairs(e.parts) do if not p.dead then alive = alive + 1 end end
    if alive == 1 and e.len > 0 then
      -- collapse onto the surviving node
      for i, p in ipairs(e.parts) do
        if not p.dead then e.x, e.y = p.x, p.y; e.solo = i end
      end
      e.len = 0
    end
    local tx, ty = target(e, G)
    steer(e, tx, ty, (alive == 2 and 75 or 150) * G.diff.speed, 1.5, dt)
    move(e, dt)
    e.ang = e.ang + e.spin * dt * G.diff.speed
    local c, s = math.cos(e.ang), math.sin(e.ang)
    local p1, p2 = e.parts[1], e.parts[2]
    p1.x, p1.y = e.x + c * e.len / 2, e.y + s * e.len / 2
    p2.x, p2.y = e.x - c * e.len / 2, e.y - s * e.len / 2
    if alive == 2 then e.beam = { p1.x, p1.y, p2.x, p2.y } else e.beam = nil end
  end,
  draw = function(e)
    if e.beam then
      local fl = 0.6 + 0.4 * math.sin(e.t * 30)
      lg.setColor(0.85, 0.6, 1, fl)
      lg.setLineWidth(3)
      lg.line(e.beam)
      lg.setColor(1, 1, 1, 0.5 * fl)
      lg.setLineWidth(1)
      lg.line(e.beam)
    end
    for _, p in ipairs(e.parts) do
      if not p.dead and p.x then
        col(e)
        lg.setLineWidth(2.5)
        lg.circle("line", p.x, p.y, p.r)
        outline(U.poly(p.x, p.y, p.r * 0.55, 3, e.t * 3), 2)
      end
    end
  end,
}

-- SOWER: white star that roams and leaves mines -----------------------------
T.sower = {
  name = "Sower", tip = "roams the arena dropping mines",
  r = 16, hp = 3, score = 220, color = U.hex("#f2f2ff"), touch = 1, drop = 0.14,
  init = function(e)
    local a = U.rf(0, PI2)
    e.vx, e.vy = math.cos(a) * 130, math.sin(a) * 130
    e.drop_t = 1.2
    e.mines = 0
  end,
  update = function(e, dt, G)
    local nx, ny = U.norm(e.vx, e.vy)
    local s = 130 * G.diff.speed
    e.vx, e.vy = nx * s, ny * s
    move(e, dt, true)
    e.ang = e.ang + dt * 3
    e.drop_t = e.drop_t - dt
    if e.drop_t <= 0 then
      e.drop_t = 1.5
      if e.mines < 6 then
        local m = G:spawn("mine", e.x, e.y, { instant = true })
        m.owner = e
        e.mines = e.mines + 1
      end
    end
  end,
  draw = function(e)
    col(e)
    local pts = {}
    for i = 0, 7 do
      local rr = (i % 2 == 0) and e.r or e.r * 0.4
      local a = e.ang + i * math.pi / 4
      pts[#pts + 1] = e.x + math.cos(a) * rr
      pts[#pts + 1] = e.y + math.sin(a) * rr
    end
    outline(pts, 2.5)
  end,
}

T.mine = {
  name = "Mine", r = 8, hp = 1, score = 20, color = U.hex("#ff5a6e"), touch = 1, drop = 0.0, noClear = true,
  init = function(e) e.life = 14 end,
  update = function(e, dt, G)
    e.vx, e.vy = 0, 0
    e.life = e.life - dt
    e.armed = e.t > 0.8
    if e.life <= 0 then G:removeEnemy(e) end
  end,
  draw = function(e)
    local a = e.armed and (0.6 + 0.4 * math.sin(e.t * 8)) or 0.3
    col(e, a)
    outline(U.poly(e.x, e.y, e.r, 4, 0), 2)
    lg.circle("fill", e.x, e.y, 2.5)
  end,
  death = function(e) if e.owner then e.owner.mines = e.owner.mines - 1 end end,
}

-- WRAITH: violet double-chevron that fades out, reappears, then lunges -------
T.wraith = {
  name = "Wraith", tip = "fades out, reappears beside you, then lunges",
  r = 15, hp = 3, score = 260, color = U.hex("#9d5cff"), touch = 1, drop = 0.12,
  init = function(e) e.st = "fade"; e.timer = U.rf(0.8, 1.6); e.ghost = true end,
  update = function(e, dt, G)
    e.timer = e.timer - dt
    local tx, ty = target(e, G)
    if e.st == "fade" then
      e.ghost = true
      if not e.gx then
        local a = U.rf(0, PI2)
        e.gx = U.clamp(tx + math.cos(a) * 170, U.AX + 30, U.AX + U.AW - 30)
        e.gy = U.clamp(ty + math.sin(a) * 170, U.AY + 30, U.AY + U.AH - 30)
      end
      steer(e, e.gx, e.gy, 320 * G.diff.speed, 4, dt)
      if e.timer <= 0 then e.st = "show"; e.timer = 0.55; e.ghost = false end
    elseif e.st == "show" then
      e.vx, e.vy = e.vx * (1 - 8 * dt), e.vy * (1 - 8 * dt)
      e.ang = math.atan2(ty - e.y, tx - e.x)
      if e.timer <= 0 then
        e.st = "lunge"; e.timer = 0.45
        local s = 560 * G.diff.speed
        e.vx, e.vy = math.cos(e.ang) * s, math.sin(e.ang) * s
      end
    else
      if e.timer <= 0 then e.st = "fade"; e.timer = U.rf(1.0, 1.6); e.gx = nil end
    end
    move(e, dt, true)
    if e.st ~= "show" and (e.vx ~= 0 or e.vy ~= 0) then e.ang = math.atan2(e.vy, e.vx) end
  end,
  draw = function(e)
    local a = e.ghost and 0.22 or 1
    col(e, a)
    lg.setLineWidth(2.5)
    local p1 = U.shape(e.x, e.y, e.ang, e.r, { 1.1, 0, -0.6, 0.9, -0.1, 0, -0.6, -0.9, 1.1, 0 })
    local p2 = U.shape(e.x, e.y, e.ang, e.r, { 0.3, 0, -1.2, 0.8, -0.8, 0, -1.2, -0.8, 0.3, 0 })
    lg.line(p1); lg.line(p2)
    if e.st == "show" then
      lg.setColor(1, 0.8, 1, 0.7)
      lg.setLineWidth(1)
      lg.line(e.x, e.y, e.x + math.cos(e.ang) * 120, e.y + math.sin(e.ang) * 120)
    end
  end,
}

-- SWARMLING: tiny teal flock -------------------------------------------------
T.swarmling = {
  name = "Swarmling", tip = "comes in flocks",
  r = 7, hp = 1, score = 30, color = U.hex("#2affb8"), touch = 1, drop = 0.015,
  init = function(e) e.wob = U.rf(0, 6) end,
  update = function(e, dt, G)
    local tx, ty = target(e, G)
    local sx, sy = 0, 0
    if e.group then
      for _, o in ipairs(e.group) do
        if o ~= e and not o.dead then
          local dx, dy = e.x - o.x, e.y - o.y
          local d2 = dx * dx + dy * dy
          if d2 < 26 * 26 and d2 > 0.01 then
            sx, sy = sx + dx / d2 * 26, sy + dy / d2 * 26
          end
        end
      end
    end
    local nx, ny = U.norm(tx - e.x, ty - e.y)
    local w = math.sin(e.t * 4 + e.wob) * 0.5
    local s = 215 * G.diff.speed
    local dx, dy = U.norm(nx - ny * w + sx, ny + nx * w + sy)
    e.vx = e.vx + (dx * s - e.vx) * math.min(1, 3 * dt)
    e.vy = e.vy + (dy * s - e.vy) * math.min(1, 3 * dt)
    move(e, dt)
    e.ang = math.atan2(e.vy, e.vx)
  end,
  draw = function(e)
    col(e)
    lg.setLineWidth(2)
    lg.polygon("line", U.shape(e.x, e.y, e.ang, e.r, { 1.2, 0, -0.7, 0.7, -0.7, -0.7 }))
  end,
}

E.order = { "mote", "darter", "swarmling", "orbiter", "splitter", "weaver", "spitter",
  "bulwark", "tether", "sower", "wraith" }

return E
