-- Bosses: The Lattice (level 5), The Brood Mother (level 10), The Overmind (level 15).
local U = require "src.util"
local F = require "src.fx"
local E = require "src.enemies"
local lg = love.graphics
local T = E.types
local PI2 = math.pi * 2
local steer, move, col, target = E.steer, E.move, E.col, E.target
local CX, CY = U.AX + U.AW / 2, U.AY + U.AH / 2

local function entry(e, dt, ty)
  if e.entry > 0 then
    e.entry = e.entry - dt
    e.y = U.lerp(e.y, ty, math.min(1, dt * 2.2))
    e.immune = true
    return true
  end
  return false
end

local function partsAlive(e)
  local n = 0
  for _, p in ipairs(e.parts) do if not p.dead then n = n + 1 end end
  return n
end

local function ring(G, x, y, n, speed, off, c)
  for i = 0, n - 1 do
    local a = off + i * PI2 / n
    G:shoot(x + math.cos(a) * 20, y + math.sin(a) * 20, math.cos(a) * speed, math.sin(a) * speed, c)
  end
end

-- THE LATTICE: a core guarded by six nodes. Break the nodes, then the core. ---
T.lattice = {
  name = "THE LATTICE", boss = true, r = 50, hp = 420, score = 15000, color = U.hex("#5ee7ff"),
  touch = 2, coreHit = true,
  init = function(e, G)
    e.entry = 2.2
    e.parts = {}
    for i = 1, 6 do e.parts[i] = { r = 20, hp = 70 * e.hpMul } end
    e.rot, e.nodeT, e.ringT, e.spT, e.idx = 0, 1.5, 3.5, 0, 1
  end,
  update = function(e, dt, G)
    local alive = partsAlive(e)
    e.rot = e.rot + (alive > 0 and 0.45 or 1.0) * dt
    for i, p in ipairs(e.parts) do
      local a = e.rot + (i - 1) * PI2 / 6
      p.x, p.y = e.x + math.cos(a) * 135, e.y + math.sin(a) * 135
    end
    if entry(e, dt, CY - 60) then return end
    e.immune = alive > 0
    if alive > 0 then
      steer(e, CX + math.sin(e.t * 0.27) * 300, CY + math.sin(e.t * 0.41) * 150, 120, 1.5, dt)
    else
      local tx, ty = target(e, G)
      steer(e, tx, ty, 75 * G.diff.speed, 1, dt)
    end
    move(e, dt)
    local spd = G.diff.speed
    e.nodeT = e.nodeT - dt
    if e.nodeT <= 0 and alive > 0 then
      e.nodeT = 0.4
      for _ = 1, 6 do
        e.idx = e.idx % 6 + 1
        local p = e.parts[e.idx]
        if not p.dead then
          local tx, ty = target(p, G)
          local nx, ny = U.norm(tx - p.x, ty - p.y)
          G:shoot(p.x, p.y, nx * 250 * spd, ny * 250 * spd, e.color)
          break
        end
      end
    end
    e.ringT = e.ringT - dt
    if e.ringT <= 0 then
      e.ringT = alive > 0 and 4.2 or 2.6
      ring(G, e.x, e.y, 20, 190 * spd, e.rot, { 1, 0.4, 0.9, 1 })
    end
    if alive == 0 then
      e.spT = e.spT - dt
      if e.spT <= 0 then
        e.spT = 0.12
        local a = e.t * 2.3
        for k = 0, 1 do
          local b = a + k * math.pi
          G:shoot(e.x, e.y, math.cos(b) * 230 * spd, math.sin(b) * 230 * spd, { 1, 0.85, 0.3, 1 })
        end
      end
    end
  end,
  draw = function(e)
    lg.setLineWidth(1.5)
    for _, p in ipairs(e.parts) do
      if not p.dead and p.x then
        lg.setColor(0.4, 0.9, 1, 0.35)
        lg.line(e.x, e.y, p.x, p.y)
      end
    end
    for i, p in ipairs(e.parts) do
      if not p.dead and p.x then
        local f = (p.flash or 0) > 0 and 0.5 or 0
        lg.setColor(0.4 + 0.6 * f, 0.9, 1, 1)
        lg.setLineWidth(3)
        lg.polygon("line", U.poly(p.x, p.y, p.r, 4, e.rot * 2))
        lg.circle("fill", p.x, p.y, 4)
      end
    end
    col(e)
    lg.setLineWidth(4)
    lg.polygon("line", U.poly(e.x, e.y, e.r, 6, -e.rot))
    lg.setLineWidth(2.5)
    lg.polygon("line", U.poly(e.x, e.y, e.r * 0.6, 6, e.rot * 1.5))
    lg.circle("fill", e.x, e.y, 8 + math.sin(e.t * 5) * 2)
    if e.immune then
      lg.setColor(0.5, 0.9, 1, 0.25 + 0.1 * math.sin(e.t * 8))
      lg.setLineWidth(2)
      lg.circle("line", e.x, e.y, e.r + 14)
    end
  end,
}

-- THE BROOD MOTHER: a roaming triangle that hatches flocks and charges. -----
T.brood = {
  name = "THE BROOD MOTHER", boss = true, r = 62, hp = 1150, score = 25000, color = U.hex("#ff4fa0"),
  touch = 2, coreHit = true,
  init = function(e, G)
    e.entry = 2.2
    e.parts = {}
    for i = 1, 3 do e.parts[i] = { r = 18, hp = 60 * e.hpMul } end
    e.hatch, e.burst, e.chargeT, e.st, e.mineT = 3, 2, 5, "roam", 0
  end,
  update = function(e, dt, G)
    for i, p in ipairs(e.parts) do
      local a = e.ang + (i - 1) * PI2 / 3
      p.x, p.y = e.x + math.cos(a) * e.r * 1.1, e.y + math.sin(a) * e.r * 1.1
    end
    e.ang = e.ang + dt * 0.5
    if entry(e, dt, CY - 80) then return end
    e.immune = false
    local spd = G.diff.speed
    local enraged = e.hp < e.maxhp * 0.5
    if e.st == "roam" then
      steer(e, CX + math.sin(e.t * 0.23) * 520, CY + math.sin(e.t * 0.37) * 230, 170 * spd, 1.5, dt)
      if enraged then
        e.chargeT = e.chargeT - dt
        if e.chargeT <= 0 then
          e.st, e.timer = "tele", 0.9
          local tx, ty = target(e, G)
          e.cx, e.cy = U.norm(tx - e.x, ty - e.y)
        end
      end
    elseif e.st == "tele" then
      e.vx, e.vy = e.vx * (1 - 6 * dt), e.vy * (1 - 6 * dt)
      e.timer = e.timer - dt
      if e.timer <= 0 then
        e.st, e.timer = "charge", 0.75
        e.vx, e.vy = e.cx * 760 * spd, e.cy * 760 * spd
        G.audio.play("alarm", 0.4, 1.6)
      end
    else
      e.timer = e.timer - dt
      e.mineT = e.mineT - dt
      if e.mineT <= 0 then e.mineT = 0.12; G:spawn("mine", e.x, e.y, { instant = true }) end
      if e.timer <= 0 then e.st = "roam"; e.chargeT = 4.5 end
    end
    move(e, dt, true)
    e.hatch = e.hatch - dt
    if e.hatch <= 0 then
      e.hatch = enraged and 5 or 6.5
      for _, p in ipairs(e.parts) do
        if not p.dead and G:enemyCount() < 130 then
          local grp = {}
          for _ = 1, 4 do
            local s = G:spawn("swarmling", p.x + U.rf(-10, 10), p.y + U.rf(-10, 10), { instant = true })
            s.group = grp; grp[#grp + 1] = s
          end
          F.burst(p.x, p.y, e.color, 14, 220, 0.4, 2)
        end
      end
    end
    e.burst = e.burst - dt
    if e.burst <= 0 and e.st ~= "charge" then
      e.burst = enraged and 1.8 or 2.4
      local tx, ty = target(e, G)
      local base = math.atan2(ty - e.y, tx - e.x)
      for k = -2, 2 do
        local a = base + k * 0.16
        G:shoot(e.x, e.y, math.cos(a) * 290 * spd, math.sin(a) * 290 * spd, { 1, 0.5, 0.8, 1 })
      end
    end
  end,
  draw = function(e)
    if e.st == "tele" then
      lg.setColor(1, 0.3, 0.6, 0.5 + 0.5 * math.sin(e.t * 40))
      lg.setLineWidth(2)
      lg.line(e.x, e.y, e.x + e.cx * 900, e.y + e.cy * 900)
    end
    col(e)
    lg.setLineWidth(4)
    lg.polygon("line", U.poly(e.x, e.y, e.r, 3, e.ang))
    lg.setLineWidth(2.5)
    local pulse = 0.5 + 0.12 * math.sin(e.t * 4)
    lg.polygon("line", U.poly(e.x, e.y, e.r * pulse, 3, e.ang + math.pi))
    lg.circle("fill", e.x, e.y, 9)
    for _, p in ipairs(e.parts) do
      if not p.dead and p.x then
        local f = (p.flash or 0) > 0 and 0.5 or 0
        lg.setColor(1, 0.5 + 0.5 * f, 0.75 + 0.25 * f, 1)
        lg.setLineWidth(2.5)
        lg.circle("line", p.x, p.y, p.r)
        lg.circle("line", p.x, p.y, p.r * 0.5 + math.sin(e.t * 6) * 3)
      end
    end
  end,
}

-- THE OVERMIND: a great star with sweeping laser arms. ------------------------
T.overmind = {
  name = "THE OVERMIND", boss = true, r = 70, hp = 1900, score = 50000, color = U.hex("#ffd23f"),
  touch = 2, coreHit = true,
  init = function(e)
    e.entry = 2.5
    e.arms, e.armAng, e.lst, e.ltimer = 2, 0, "off", 2.5
    e.ringT, e.summonT = 2, 6
  end,
  update = function(e, dt, G)
    if entry(e, dt, CY) then return end
    e.immune = false
    local spd = G.diff.speed
    local k = e.hp / e.maxhp
    local phase = k > 0.66 and 1 or (k > 0.33 and 2 or 3)
    e.phase = phase
    e.arms = phase == 3 and 4 or 2
    e.armAng = e.armAng + (phase == 1 and 0.32 or (phase == 2 and 0.46 or 0.4)) * dt * spd
    e.ang = e.ang - dt * 0.3
    if phase < 3 then
      steer(e, CX, CY, 60, 1, dt)
    else
      local tx, ty = target(e, G)
      steer(e, tx, ty, 45 * spd, 1, dt)
    end
    move(e, dt)
    e.ltimer = e.ltimer - dt
    if e.ltimer <= 0 then
      if e.lst == "off" then e.lst, e.ltimer = "tele", 1.0
      elseif e.lst == "tele" then e.lst, e.ltimer = "on", 3.2; G.audio.play("alarm", 0.25, 2)
      else e.lst, e.ltimer = "off", phase == 1 and 2.6 or 1.8 end
    end
    e.lasers = {}
    for i = 0, e.arms - 1 do
      local a = e.armAng + i * PI2 / e.arms
      local c, s = math.cos(a), math.sin(a)
      e.lasers[#e.lasers + 1] = { e.x + c * e.r, e.y + s * e.r, e.x + c * 1800, e.y + s * 1800 }
    end
    e.laserLive = e.lst == "on"
    if e.laserLive and U.chance(0.6) then
      local l = e.lasers[U.ri(1, #e.lasers)]
      local t = U.rf(0, 0.5)
      F.spark(U.lerp(l[1], l[3], t), U.lerp(l[2], l[4], t), U.rf(-80, 80), U.rf(-80, 80), { 1, 0.3, 0.2, 1 }, 0.4, 2)
    end
    e.ringT = e.ringT - dt
    if e.ringT <= 0 then
      e.ringT = phase == 3 and 1.5 or 2.2
      ring(G, e.x, e.y, phase == 1 and 16 or 22, 200 * spd, e.t * 0.7, { 1, 0.8, 0.3, 1 })
    end
    if phase >= 2 then
      e.summonT = e.summonT - dt
      if e.summonT <= 0 and G:enemyCount() < 60 then
        e.summonT = 7
        for _ = 1, 2 do
          local a = U.rf(0, PI2)
          G:spawn("wraith", e.x + math.cos(a) * 140, e.y + math.sin(a) * 140)
        end
      end
    end
  end,
  draw = function(e)
    if e.lasers and e.lst ~= "off" then
      for _, l in ipairs(e.lasers) do
        if e.lst == "tele" then
          lg.setColor(1, 0.35, 0.25, 0.35 + 0.3 * math.sin(e.t * 30))
          lg.setLineWidth(1.5)
          lg.line(l)
        else
          lg.setColor(1, 0.25, 0.15, 0.9)
          lg.setLineWidth(9)
          lg.line(l)
          lg.setColor(1, 0.9, 0.8, 1)
          lg.setLineWidth(3)
          lg.line(l)
        end
      end
    end
    col(e)
    local pts = {}
    for i = 0, 15 do
      local rr = (i % 2 == 0) and e.r or e.r * 0.55
      local a = e.ang + i * math.pi / 8
      pts[#pts + 1] = e.x + math.cos(a) * rr
      pts[#pts + 1] = e.y + math.sin(a) * rr
    end
    lg.setLineWidth(4)
    lg.polygon("line", pts)
    lg.setLineWidth(2.5)
    lg.circle("line", e.x, e.y, e.r * 0.42)
    lg.setColor(1, 0.3 + 0.2 * math.sin(e.t * 6), 0.2, 1)
    lg.circle("fill", e.x, e.y, 12 + 3 * math.sin(e.t * 6))
  end,
}

return T
