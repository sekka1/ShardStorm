-- Player ships: movement, weapons, shields, lives and bombs.
local U = require "src.util"
local F = require "src.fx"
local Th = require "src.theme"
local lg = love.graphics
local P = {}

P.COLORS = { U.hex("#3aa0ff"), U.hex("#ff4fd8"), U.hex("#ffd23f"), U.hex("#3dffa0") }
P.MAX_SHIELD = 4
P.MAX_LEVEL = 5
P.SPECIALS = {
  lance = { name = "LANCE", letter = "L", color = U.hex("#9ff3ff") },
  scatter = { name = "SCATTER", letter = "S", color = U.hex("#ffb347") },
  seeker = { name = "SEEKER", letter = "H", color = U.hex("#ff6bd5") },
  ricochet = { name = "RICOCHET", letter = "R", color = U.hex("#b6ff5c") },
}
P.SPECIAL_KEYS = { "lance", "scatter", "seeker", "ricochet" }
P.SPECIAL_TIME = 16

local SHIP = { 1.25, 0, 0.15, 0.5, -0.75, 0.95, -0.35, 0, -0.75, -0.95, 0.15, -0.5 }

function P.new(slot, dev)
  local p = {
    slot = slot, dev = dev, color = P.COLORS[slot],
    x = U.AX + U.AW / 2 + (slot - 2.5) * 90, y = U.AY + U.AH / 2 + 120,
    vx = 0, vy = 0, ang = -math.pi / 2, ax = 0, ay = -1, r = 13,
    lives = 3, shield = P.MAX_SHIELD, bombs = 2, wlevel = 1,
    special = nil, specialT = 0, fireT = 0, inv = 2, alive = true, out = false,
    respawnT = 0, score = 0, mult = 1, kills = 0, multKills = 0, t = 0,
  }
  return p
end

function P.resetForLevel(p, full)
  p.alive, p.out = true, false
  p.shield = P.MAX_SHIELD
  p.inv = 2
  p.vx, p.vy = 0, 0
  if full then p.lives = 3; p.bombs = math.max(p.bombs, 2) end
  p.x = U.AX + U.AW / 2 + (p.slot - 2.5) * 90
  p.y = U.AY + U.AH / 2 + 120
end

local function addBullet(G, p, x, y, a, spd, opts)
  local sk, lk = Th.projectileScale()
  local b = { x = x, y = y, vx = math.cos(a) * spd * sk, vy = math.sin(a) * spd * sk, r = 5, dmg = 1,
    owner = p, life = 1.2, color = p.color, style = "seed" }
  if opts then for k, v in pairs(opts) do b[k] = v end end
  b.life = b.life * lk
  G.pbullets[#G.pbullets + 1] = b
  return b
end

function P.fire(p, G)
  local a = p.ang
  local c, s = math.cos(a), math.sin(a)
  local nx, ny = p.x + c * 16, p.y + s * 16
  local sp = p.special
  if sp == "lance" then
    for k = -1, 1, 2 do
      addBullet(G, p, nx - s * 5 * k, ny + c * 5 * k, a, 1600, { dmg = 2, pierce = true, hits = {}, r = 4,
        color = P.SPECIALS.lance.color, long = true, style = "feather" })
    end
    p.fireT = 0.09
  elseif sp == "scatter" then
    for i = 1, 9 do
      addBullet(G, p, nx, ny, a + U.rf(-0.32, 0.32), U.rf(900, 1250), { life = 0.38, color = P.SPECIALS.scatter.color, style = "berry" })
    end
    p.fireT = 0.26
  elseif sp == "seeker" then
    for k = -1, 1, 2 do
      addBullet(G, p, nx, ny, a + k * 0.7, 620, { dmg = 3, homing = true, life = 2.0, r = 6,
        color = P.SPECIALS.seeker.color, style = "bee" })
    end
    p.fireT = 0.2
  else
    local spd = 1150
    local opts = nil
    if sp == "ricochet" then opts = { bounce = 3, life = 1.6, color = P.SPECIALS.ricochet.color, style = "ball" } end
    local L = p.wlevel
    if L == 1 then
      addBullet(G, p, nx, ny, a, spd, opts)
    elseif L == 2 then
      addBullet(G, p, nx - s * 7, ny + c * 7, a, spd, opts)
      addBullet(G, p, nx + s * 7, ny - c * 7, a, spd, opts)
    elseif L == 3 then
      for _, d in ipairs({ -0.12, 0, 0.12 }) do addBullet(G, p, nx, ny, a + d, spd, opts) end
    elseif L == 4 then
      for _, d in ipairs({ -0.2, -0.07, 0.07, 0.2 }) do addBullet(G, p, nx, ny, a + d, spd, opts) end
    else
      for _, d in ipairs({ -0.26, -0.13, 0, 0.13, 0.26 }) do addBullet(G, p, nx, ny, a + d, spd, opts) end
      addBullet(G, p, p.x - c * 12, p.y - s * 12, a + math.pi, spd * 0.8, opts)
    end
    p.fireT = L >= 5 and 0.085 or 0.1
  end
  G.audio.play(Th.critters() and "throw" or "shoot", 0.35, 0.9 + p.slot * 0.08)
end

function P.update(p, G, inp, dt)
  p.t = p.t + dt
  if not p.alive then
    if not p.out then
      p.respawnT = p.respawnT - dt
      if p.respawnT <= 0 then P.respawn(p, G) end
    end
    return
  end
  p.inv = math.max(0, p.inv - dt)
  local spd = 430
  local k = math.min(1, dt * 12)
  p.vx = p.vx + (inp.mx * spd - p.vx) * k
  p.vy = p.vy + (inp.my * spd - p.vy) * k
  p.x = U.clamp(p.x + p.vx * dt, U.AX + p.r, U.AX + U.AW - p.r)
  p.y = U.clamp(p.y + p.vy * dt, U.AY + p.r, U.AY + U.AH - p.r)
  if inp.ax then
    p.ax, p.ay = inp.ax, inp.ay
  elseif math.abs(inp.mx) + math.abs(inp.my) > 0.1 and not inp.fire then
    p.ax, p.ay = U.norm(inp.mx, inp.my)
  end
  local want = math.atan2(p.ay, p.ax)
  local d = (want - p.ang + math.pi) % (math.pi * 2) - math.pi
  p.ang = p.ang + d * math.min(1, dt * 25)
  if inp.fire and not inp.ax then p.ang = want end
  p.fireT = p.fireT - dt
  if inp.fire and p.fireT <= 0 then P.fire(p, G) end
  if p.special then
    p.specialT = p.specialT - dt
    if p.specialT <= 0 then p.special = nil end
  end
  if inp.bomb and p.bombs > 0 then
    p.bombs = p.bombs - 1
    G:nova(p)
  end
  -- engine trail
  if U.len(p.vx, p.vy) > 80 and U.chance(0.7) then
    local c, s = math.cos(p.ang), math.sin(p.ang)
    F.spark(p.x - c * 12, p.y - s * 12, -p.vx * 0.4 + U.rf(-40, 40), -p.vy * 0.4 + U.rf(-40, 40), p.color, 0.3, 2)
  end
end

-- Returns true if the ship was destroyed.
function P.hit(p, G, dmg, sx, sy)
  if not p.alive or p.inv > 0 or G.godmode then return false end
  if p.shield > 0 then
    p.shield = math.max(0, p.shield - dmg)
    p.inv = 1.0
    local nx, ny = U.norm(p.x - (sx or p.x), p.y - (sy or p.y + 1))
    p.vx, p.vy = nx * 600, ny * 600
    F.ring(p.x, p.y, p.color, 70, 0.35)
    F.burst(p.x, p.y, { 0.6, 0.9, 1, 1 }, 16, 300, 0.4, 2)
    F.shake(5)
    G.audio.play("shield", 0.8)
    if p.shield == 0 then F.text(p.x, p.y - 40, "SHIELD DOWN", { 1, 0.4, 0.4, 1 }) end
    G:clearBulletsNear(p.x, p.y, 90)
    return false
  end
  P.die(p, G)
  return true
end

function P.die(p, G)
  p.alive = false
  p.lives = p.lives - 1
  p.mult, p.multKills = 1, 0
  p.wlevel = math.max(1, p.wlevel - 1)
  p.special = nil
  F.explode(p.x, p.y, p.color, 2.2)
  F.burst(p.x, p.y, { 1, 1, 1, 1 }, 40, 700, 1.0, 3)
  F.shake(16)
  G.audio.play("die", 1)
  G:clearBulletsNear(p.x, p.y, 260)
  if p.lives > 0 then p.respawnT = 2.2 else p.out = true end
end

function P.respawn(p, G)
  p.alive = true
  p.shield = P.MAX_SHIELD
  p.inv = 2.5
  p.bombs = math.max(p.bombs, 1)
  -- respawn at the spot in the arena farthest from enemies (of a few candidates)
  local best, bx, by = -1, p.x, p.y
  for i = 1, 12 do
    local x = U.rf(U.AX + 150, U.AX + U.AW - 150)
    local y = U.rf(U.AY + 150, U.AY + U.AH - 150)
    local m = 1e9
    for _, e in ipairs(G.enemies) do m = math.min(m, U.dist2(x, y, e.x, e.y)) end
    if m > best then best, bx, by = m, x, y end
  end
  p.x, p.y, p.vx, p.vy = bx, by, 0, 0
  G:pushEnemies(p.x, p.y, 170)
  G:clearBulletsNear(p.x, p.y, 220)
  F.ring(p.x, p.y, p.color, 120, 0.6)
  G.audio.play("level", 0.5, 1.5)
end

function P.draw(p, font)
  if not p.alive then return end
  if p.inv > 0 and math.floor(p.t * 16) % 2 == 0 then
    lg.setColor(p.color[1], p.color[2], p.color[3], 0.35)
  else
    lg.setColor(p.color)
  end
  lg.setLineWidth(3)
  lg.setLineJoin("miter")
  lg.polygon("line", U.shape(p.x, p.y, p.ang, p.r, SHIP))
  lg.setColor(1, 1, 1, 0.9)
  lg.circle("fill", p.x - math.cos(p.ang) * 2, p.y - math.sin(p.ang) * 2, 3)
  -- shield: four arcs, one per remaining segment
  local R = p.r + 11
  if p.shield > 0 then
    lg.setLineWidth(2.5)
    for i = 0, P.MAX_SHIELD - 1 do
      local a0 = p.t * 1.5 + i * math.pi / 2 + 0.18
      local a1 = a0 + math.pi / 2 - 0.36
      if i < p.shield then
        lg.setColor(0.55, 0.9, 1, 0.75)
      else
        lg.setColor(0.55, 0.9, 1, 0.08)
      end
      lg.arc("line", "open", p.x, p.y, R, a0, a1, 10)
    end
  else
    lg.setColor(1, 0.25, 0.25, 0.4 + 0.4 * math.sin(p.t * 14))
    lg.setLineWidth(1.5)
    lg.circle("line", p.x, p.y, R)
  end
  if font then
    lg.setFont(font)
    lg.setColor(p.color[1], p.color[2], p.color[3], 0.8)
    lg.print("P" .. p.slot, p.x - 8, p.y - R - 20)
  end
end

P.SHIP = SHIP
return P
