-- Storybook Critters theme: hand-drawn-looking animals, thrown items and a meadow arena.
-- Every character here is an original design drawn from simple shapes.
local U = require "src.util"
local lg = love.graphics
local C = {}
local PI = math.pi
local INK = { 0.14, 0.09, 0.13 }
local CREAM = { 1, 0.95, 0.84 }
local sin, cos, abs = math.sin, math.cos, math.abs

-- colours -------------------------------------------------------------------
local K = {
  mushCap = { 0.86, 0.3, 0.38 }, mushCap2 = { 0.3, 0.68, 0.72 },
  hedge = { 0.55, 0.37, 0.24 }, hedgeSpike = { 0.32, 0.2, 0.14 }, tan = { 0.93, 0.78, 0.6 },
  bat = { 0.38, 0.27, 0.52 }, batWing = { 0.28, 0.19, 0.4 },
  snail = { 0.98, 0.76, 0.66 }, shell = { 0.66, 0.42, 0.72 },
  moth = { 0.85, 0.8, 0.98 }, mothBody = { 0.98, 0.92, 0.8 },
  toad = { 0.47, 0.6, 0.3 }, toadBelly = { 0.86, 0.85, 0.58 },
  beetle = { 0.2, 0.3, 0.6 }, beetleShine = { 0.5, 0.65, 1 },
  bug = { 0.25, 0.22, 0.28 }, glow = { 1, 0.9, 0.35 },
  coon = { 0.62, 0.62, 0.68 }, coonDark = { 0.25, 0.24, 0.3 },
  burr = { 0.55, 0.6, 0.25 }, ghost = { 0.75, 0.9, 1 },
  lady = { 0.9, 0.2, 0.22 },
  wood = { 0.55, 0.38, 0.24 }, woodTop = { 0.86, 0.7, 0.48 },
  spider = { 0.36, 0.2, 0.42 }, egg = { 0.97, 0.95, 0.9 },
  owl = { 0.42, 0.3, 0.42 }, owlChest = { 0.85, 0.72, 0.6 },
}
-- particle colour for each enemy kind
C.fxColor = {
  mote = K.mushCap, darter = K.hedge, orbiter = K.bat, splitter = K.shell, shard = K.snail,
  weaver = K.moth, spitter = K.toad, bulwark = K.beetle, tether = K.glow, sower = K.coon,
  mine = K.burr, wraith = K.ghost, swarmling = K.lady, lattice = K.woodTop, brood = K.spider,
  overmind = K.owlChest,
}

-- heroes: an original bunny, cat, duckling and frog, each in their player's colour
C.HEROES = {
  { kind = "bunny", fur = { 0.96, 0.93, 0.9 }, cloth = { 0.3, 0.55, 1 } },
  { kind = "cat", fur = { 1, 0.6, 0.82 }, cloth = { 0.95, 0.3, 0.7 } },
  { kind = "duck", fur = { 1, 0.86, 0.3 }, cloth = { 1, 0.55, 0.2 } },
  { kind = "frog", fur = { 0.45, 0.85, 0.5 }, cloth = { 0.2, 0.75, 0.6 } },
}

-- helpers ---------------------------------------------------------------------
local function set(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end
local function ink(a) lg.setColor(INK[1], INK[2], INK[3], a or 1) end
local function oval(x, y, rx, ry, c, a, lw)
  set(c, a); lg.ellipse("fill", x, y, rx, ry)
  ink(a); lg.setLineWidth(lw or 2); lg.ellipse("line", x, y, rx, ry)
end
local function circ(x, y, r, c, a, lw) oval(x, y, r, r, c, a, lw) end
local function poly(pts, c, a, lw)
  set(c, a); lg.polygon("fill", pts)
  ink(a); lg.setLineWidth(lw or 2); lg.polygon("line", pts)
end
local function eyes(x, y, gap, r, lx, ly, a)
  lx, ly = lx or 1, ly or 0
  for s = -1, 1, 2 do
    lg.setColor(1, 1, 1, a); lg.circle("fill", x + s * gap, y, r)
    ink(a); lg.circle("fill", x + s * gap + lx * r * 0.3, y + ly * r * 0.3, r * 0.6)
    lg.setColor(1, 1, 1, a); lg.circle("fill", x + s * gap + lx * r * 0.3 - r * 0.2, y + ly * r * 0.3 - r * 0.25, r * 0.22)
  end
end
local function face(e)
  if abs(e.vx) > 12 then e.face = e.vx > 0 and 1 or -1 end
  return e.face or 1
end
local function walkPhase(e) return e.t * (5 + U.len(e.vx, e.vy) / 35) end
local function feet(x, y, gap, ph, rx, a)
  ink(a)
  lg.ellipse("fill", x - gap, y + sin(ph) * 2, rx or 4, 2.5)
  lg.ellipse("fill", x + gap, y - sin(ph) * 2, rx or 4, 2.5)
end
local function flashAlpha(e) return (e.flash and e.flash > 0) and (e.boss and 0.12 or 0.55) or 0 end
local function hitTint(e, a)
  local f = flashAlpha(e)
  if f > 0 then lg.setColor(1, 1, 1, f * (a or 1)); return true end
end
local function begin(e, a)
  lg.push(); lg.translate(e.x, e.y)
  local f = face(e)
  lg.scale(f, 1)
  return a or 1
end

-- background --------------------------------------------------------------------
function C.buildBackground()
  local cv = lg.newCanvas(U.W, U.H)
  local r = love.math.newRandomGenerator(4242)
  local function rf(a, b) return a + (b - a) * r:random() end
  lg.push("all")
  lg.setCanvas(cv)
  lg.clear(0.16, 0.12, 0.14, 1)
  -- meadow floor with soft patches
  lg.setColor(0.2, 0.33, 0.26)
  lg.rectangle("fill", U.AX, U.AY, U.AW, U.AH, 18)
  for _ = 1, 70 do
    local g = rf(0.85, 1.12)
    lg.setColor(0.2 * g, 0.36 * g, 0.27 * g, 0.7)
    lg.ellipse("fill", rf(U.AX + 40, U.AX + U.AW - 40), rf(U.AY + 40, U.AY + U.AH - 40), rf(40, 140), rf(25, 70))
  end
  -- worn dirt paths
  for _ = 1, 8 do
    lg.setColor(0.33, 0.28, 0.2, 0.35)
    lg.ellipse("fill", rf(U.AX + 80, U.AX + U.AW - 80), rf(U.AY + 80, U.AY + U.AH - 80), rf(60, 120), rf(30, 50))
  end
  -- grass tufts, flowers, pebbles and tiny mushrooms
  lg.setLineWidth(2)
  for _ = 1, 260 do
    local x, y = rf(U.AX + 15, U.AX + U.AW - 15), rf(U.AY + 15, U.AY + U.AH - 15)
    local k = r:random()
    if k < 0.6 then
      lg.setColor(0.3, 0.5, 0.32, 0.8)
      lg.line(x, y, x - 4, y - 9); lg.line(x, y, x, y - 11); lg.line(x, y, x + 4, y - 8)
    elseif k < 0.72 then
      local pc = ({ { 0.75, 0.6, 0.7 }, { 0.7, 0.68, 0.45 }, { 0.55, 0.6, 0.75 } })[r:random(1, 3)]
      lg.setColor(pc[1], pc[2], pc[3], 0.35)
      for i = 0, 4 do lg.circle("fill", x + cos(i * 1.257) * 3, y + sin(i * 1.257) * 3, 2.2) end
    elseif k < 0.93 then
      lg.setColor(0.45, 0.47, 0.45, 0.6); lg.ellipse("fill", x, y, rf(3, 7), rf(2, 4))
    else
      lg.setColor(0.9, 0.85, 0.75, 0.7); lg.rectangle("fill", x - 1.5, y - 4, 3, 5)
      lg.setColor(0.8, 0.35, 0.35, 0.8); lg.arc("fill", "pie", x, y - 4, 5, PI, 2 * PI)
    end
  end
  -- soft vignette inside the arena
  for i = 1, 12 do
    lg.setColor(0.05, 0.03, 0.08, 0.035)
    lg.setLineWidth(10)
    lg.rectangle("line", U.AX + i * 5, U.AY + i * 5, U.AW - i * 10, U.AH - i * 10, 18)
  end
  -- wooden fence around the arena
  local function post(x, y)
    lg.setColor(0.48, 0.32, 0.2); lg.rectangle("fill", x - 5, y - 9, 10, 18, 3)
    ink(); lg.setLineWidth(1.5); lg.rectangle("line", x - 5, y - 9, 10, 18, 3)
  end
  lg.setColor(0.6, 0.42, 0.26)
  lg.setLineWidth(6)
  lg.rectangle("line", U.AX - 5, U.AY - 5, U.AW + 10, U.AH + 10, 14)
  ink(0.8); lg.setLineWidth(1.5)
  lg.rectangle("line", U.AX - 8, U.AY - 8, U.AW + 16, U.AH + 16, 16)
  lg.rectangle("line", U.AX - 2, U.AY - 2, U.AW + 4, U.AH + 4, 12)
  for x = U.AX, U.AX + U.AW, 70 do post(x, U.AY - 5); post(x, U.AY + U.AH + 5) end
  for y = U.AY, U.AY + U.AH, 70 do post(U.AX - 5, y); post(U.AX + U.AW + 5, y) end
  lg.pop()
  C.bg = cv
end

function C.drawBackground(t)
  if not C.bg then C.buildBackground() end
  lg.setColor(1, 1, 1, 1)
  lg.draw(C.bg, 0, 0)
  -- drifting fireflies
  for i = 1, 14 do
    local x = U.AX + (i * 397 + sin(t * 0.3 + i) * 120) % U.AW
    local y = U.AY + (i * 211 + cos(t * 0.25 + i * 2) * 90) % U.AH
    local a = 0.3 + 0.3 * sin(t * 2 + i)
    lg.setColor(1, 0.95, 0.5, a * 0.35); lg.circle("fill", x, y, 6)
    lg.setColor(1, 0.97, 0.7, a); lg.circle("fill", x, y, 2)
  end
end

-- heroes ------------------------------------------------------------------------
function C.drawHero(slot, x, y, aimx, aimy, t, speed, alpha, size)
  local h = C.HEROES[slot]
  local a = alpha or 1
  local s = (size or 1)
  lg.push(); lg.translate(x, y); lg.scale(s, s)
  local f = (aimx or 1) >= 0 and 1 or -1
  local ph = t * (speed > 20 and 14 or 3)
  local bob = speed > 20 and abs(sin(ph)) * 2.5 or sin(t * 3) * 0.8
  -- shadow
  lg.setColor(0, 0, 0, 0.25 * a); lg.ellipse("fill", 0, 15, 13, 4)
  feet(0, 13, 5, speed > 20 and ph or 0, 4, a)
  lg.push(); lg.translate(0, -bob); lg.scale(f, 1)
  -- back ears / tail first
  if h.kind == "bunny" then
    poly({ -7, -16, -11, -34, -3, -33, -1, -17 }, h.fur, a)
    poly({ 1, -17, 3, -36, 10, -33, 7, -16 }, h.fur, a)
    lg.setColor(1, 0.7, 0.75, a); lg.polygon("fill", -6, -19, -9, -30, -4, -30, -3, -19)
    lg.polygon("fill", 3, -19, 5, -32, 8, -30, 6, -19)
  elseif h.kind == "cat" then
    lg.setLineWidth(3); ink(a); lg.line(-10, 4, -17, 0 + sin(t * 3) * 3, -18, -8)
    set(h.fur, a); lg.setLineWidth(2); lg.line(-10, 4, -17, 0 + sin(t * 3) * 3, -18, -8)
  end
  -- body with a little cloak / scarf
  oval(0, 4, 10, 9, h.cloth, a)
  -- head
  if h.kind == "frog" then
    oval(0, -9, 13, 10, h.fur, a)
    circ(-6, -18, 5, h.fur, a); circ(6, -18, 5, h.fur, a)
    eyes(0, -18, 6, 3.2, 1, 0, a)
    ink(a); lg.setLineWidth(1.5); lg.arc("line", "open", 2, -8, 6, 0.3, PI - 0.3)
    lg.setColor(1, 0.55, 0.6, a * 0.7); lg.circle("fill", -8, -6, 2.2); lg.circle("fill", 10, -6, 2.2)
  elseif h.kind == "duck" then
    oval(0, -10, 11, 10, h.fur, a)
    poly({ -4, -23, 0, -19, 2, -25 }, h.fur, a, 1.5)
    poly({ 9, -10, 17, -8, 9, -5 }, { 1, 0.6, 0.2 }, a, 1.5)
    eyes(2, -12, 4, 2.6, 1, 0, a)
    lg.setColor(1, 0.55, 0.6, a * 0.7); lg.circle("fill", -6, -6, 2)
  else
    if h.kind == "cat" then
      poly({ -10, -14, -8, -26, -2, -18 }, h.fur, a)
      poly({ 3, -18, 8, -26, 10, -14 }, h.fur, a)
    end
    oval(0, -10, 11, 10, h.fur, a)
    eyes(2, -11, 4, 2.7, 1, 0, a)
    ink(a); lg.circle("fill", 7, -6, 1.3)
    lg.setColor(1, 0.55, 0.6, a * 0.7); lg.circle("fill", -6, -6, 2.2)
    if h.kind == "cat" then
      ink(a * 0.7); lg.setLineWidth(1)
      lg.line(9, -6, 16, -8); lg.line(9, -5, 16, -4)
    end
  end
  lg.pop()
  -- throwing hand in the aim direction
  local ax, ay = U.norm(aimx or 1, aimy or 0)
  circ(ax * 13, 2 - bob + ay * 10, 3.5, h.fur, a, 1.5)
  lg.pop()
end

C.HERO_SCALE = 1.5
C.ENEMY_SCALE = 1.35

function C.drawPlayer(p, font, P)
  if not p.alive then return end
  local a = (p.inv > 0 and math.floor(p.t * 16) % 2 == 0) and 0.4 or 1
  local spd = U.len(p.vx, p.vy)
  C.drawHero(p.slot, p.x, p.y + 4, math.cos(p.ang), math.sin(p.ang), p.t, spd, a, C.HERO_SCALE)
  -- bubble shield
  local R = p.r + 22
  if p.shield > 0 then
    lg.setColor(0.7, 0.92, 1, 0.1); lg.circle("fill", p.x, p.y - 2, R)
    lg.setLineWidth(2.5)
    for i = 0, P.MAX_SHIELD - 1 do
      local a0 = p.t * 1.2 + i * PI / 2 + 0.2
      lg.setColor(0.75, 0.95, 1, i < p.shield and 0.8 or 0.1)
      lg.arc("line", "open", p.x, p.y - 2, R, a0, a0 + PI / 2 - 0.4, 10)
    end
    lg.setColor(1, 1, 1, 0.6); lg.circle("fill", p.x - R * 0.5, p.y - 2 - R * 0.55, 2.5)
  else
    lg.setColor(1, 0.3, 0.3, 0.35 + 0.35 * sin(p.t * 14))
    lg.setLineWidth(1.5); lg.circle("line", p.x, p.y - 2, R)
  end
  if font then
    lg.setFont(font)
    set(p.color, 0.9)
    lg.print("P" .. p.slot, p.x - 8, p.y - 2 - R - 18)
  end
end

-- enemies -----------------------------------------------------------------------
local D = {}

D.mote = function(e, a) -- Mushling
  local ph = walkPhase(e)
  begin(e)
  local bob = abs(sin(ph)) * 2
  feet(0, 10, 4, ph, 3.5, a)
  oval(0, 3 - bob, 7, 8, CREAM, a)
  set(K.mushCap, a); lg.arc("fill", "pie", 0, -2 - bob, 13, PI, 2 * PI)
  ink(a); lg.setLineWidth(2); lg.arc("line", "closed", 0, -2 - bob, 13, PI, 2 * PI)
  lg.setColor(1, 0.95, 0.9, a); lg.circle("fill", -5, -8 - bob, 2.5); lg.circle("fill", 4, -10 - bob, 2); lg.circle("fill", 8, -5 - bob, 1.6)
  eyes(1, 3 - bob, 2.8, 2, 1, 0, a)
  if hitTint(e, a) then lg.circle("fill", 0, 0, 12) end
  lg.pop()
end

D.darter = function(e, a) -- Prickle the hedgehog
  lg.push(); lg.translate(e.x, e.y)
  local f = cos(e.ang) >= 0 and 1 or -1
  if e.st == "dash" then
    lg.rotate(e.t * 18)
    for i = 0, 11 do
      local an = i * PI / 6
      poly({ cos(an) * 10, sin(an) * 10, cos(an + 0.2) * 19, sin(an + 0.2) * 19, cos(an + 0.4) * 10, sin(an + 0.4) * 10 }, K.hedgeSpike, a, 1.5)
    end
    circ(0, 0, 11, K.hedge, a)
    lg.setColor(K.tan[1], K.tan[2], K.tan[3], a); lg.circle("fill", 4, 2, 4)
  else
    local charge = math.max(0, 1 - e.timer / 0.5)
    lg.translate(sin(e.t * 70) * charge * 2, 0)
    lg.scale(f, 1)
    feet(0, 10, 6, e.t * 4, 3.5, a)
    for i = 0, 6 do
      local an = PI * 0.55 + i * PI * 0.9 / 6
      poly({ cos(an) * 8, sin(an) * 6, cos(an + 0.15) * 18, sin(an + 0.15) * 14, cos(an + 0.3) * 8, sin(an + 0.3) * 6 }, K.hedgeSpike, a, 1.5)
    end
    oval(0, 0, 14, 10, K.hedge, a)
    oval(9, 2, 7, 6, K.tan, a, 1.5)
    ink(a); lg.circle("fill", 16, 1, 2)
    eyes(7, -2, 0, 2.2, 1, 0, a)
    if charge > 0 then lg.setColor(1, 0.4, 0.3, charge * 0.8); lg.circle("fill", 3, 4, 2) end
  end
  if hitTint(e, a) then lg.circle("fill", 0, 0, 13) end
  lg.pop()
end

D.orbiter = function(e, a) -- Batlet
  lg.push(); lg.translate(e.x, e.y + sin(e.t * 6) * 2)
  local flap = sin(e.t * 16)
  for s = -1, 1, 2 do
    poly({ s * 6, -2, s * 22, -10 - flap * 8, s * 18, 2, s * 22, 6 + flap * 4, s * 7, 5 }, K.batWing, a, 1.5)
  end
  poly({ -7, -6, -5, -15, -1, -8 }, K.bat, a, 1.5)
  poly({ 1, -8, 5, -15, 7, -6 }, K.bat, a, 1.5)
  circ(0, 0, 9, K.bat, a)
  lg.setColor(1, 0.85, 0.5, a); lg.circle("fill", -3, -1, 2.3); lg.circle("fill", 3, -1, 2.3)
  ink(a); lg.circle("fill", -3, -1, 1.1); lg.circle("fill", 3, -1, 1.1)
  lg.setColor(1, 1, 1, a); lg.polygon("fill", -2, 4, -1, 7, 0, 4)
  if hitTint(e, a) then lg.circle("fill", 0, 0, 10) end
  lg.pop()
end

local function snail(e, a, s)
  local ph = walkPhase(e)
  begin(e)
  lg.scale(s, s)
  local stretch = 1 + sin(ph) * 0.06
  oval(0, 6, 17 * stretch, 6, K.snail, a)
  -- eye stalks
  ink(a); lg.setLineWidth(1.5)
  lg.line(11, 3, 14, -8); lg.line(14, 3, 19, -6)
  circ(14, -9, 2.6, K.snail, a, 1); circ(19, -7, 2.6, K.snail, a, 1)
  ink(a); lg.circle("fill", 14.7, -9, 1.2); lg.circle("fill", 19.7, -7, 1.2)
  -- shell with spiral
  circ(-3, -3, 11, K.shell, a)
  ink(a); lg.setLineWidth(1.5)
  lg.arc("line", "open", -3, -3, 7, 0, PI * 1.5); lg.arc("line", "open", -2, -3, 3.5, PI * 1.5, PI * 3)
  if hitTint(e, a) then lg.circle("fill", 0, 0, 16) end
  lg.pop()
end
D.splitter = function(e, a) snail(e, a, 1.1) end
D.shard = function(e, a) snail(e, a, 0.5) end

D.weaver = function(e, a) -- Dustmoth
  lg.push(); lg.translate(e.x, e.y)
  local fl = 0.55 + 0.45 * abs(sin(e.t * 18))
  for s = -1, 1, 2 do
    lg.push(); lg.scale(s * fl, 1)
    oval(9, -6, 10, 8, K.moth, a, 1.5)
    oval(7, 7, 7, 5, K.moth, a, 1.5)
    lg.setColor(0.55, 0.45, 0.8, a); lg.circle("fill", 10, -6, 3)
    lg.setColor(1, 1, 1, a); lg.circle("fill", 10.5, -6.5, 1)
    lg.pop()
  end
  oval(0, 2, 5, 9, K.mothBody, a)
  ink(a); lg.setLineWidth(1.2)
  lg.line(-1, -6, -5, -15); lg.line(1, -6, 5, -15)
  eyes(0, -3, 2.5, 1.8, 0, 0.3, a)
  if hitTint(e, a) then lg.circle("fill", 0, 0, 14) end
  lg.pop()
end

D.spitter = function(e, a) -- Spitter Toad
  begin(e)
  local warn = math.max(0, 1 - e.shot / 0.5)
  local puff = 1 + warn * 0.12
  feet(0, 14, 9, 0, 5, a)
  oval(0, 2, 18 * puff, 13 * puff, K.toad, a)
  oval(2, 7, 12, 6, K.toadBelly, a, 1.5)
  set({ 0.36, 0.48, 0.22 }, a)
  lg.circle("fill", -9, -2, 2); lg.circle("fill", -4, -6, 1.6); lg.circle("fill", -12, 5, 1.6)
  circ(-1, -12, 5, K.toad, a); circ(9, -12, 5, K.toad, a)
  eyes(4, -12, 5, 3, 1, 0.2, a)
  if warn > 0 then
    lg.setColor(0.55, 0.15, 0.25, a); lg.ellipse("fill", 13, 2, 4, 1.5 + warn * 4)
  else
    ink(a); lg.setLineWidth(1.5); lg.line(6, 2, 16, 1)
  end
  if hitTint(e, a) then lg.circle("fill", 0, 0, 18) end
  lg.pop()
end

D.bulwark = function(e, a) -- Shellback Beetle
  begin(e)
  local ph = walkPhase(e)
  ink(a); lg.setLineWidth(2.5)
  for i = -1, 1 do
    local o = sin(ph + i) * 3
    lg.line(i * 9, 10, i * 9 - 5 + o, 22)
    lg.line(i * 9, -10, i * 9 - 5 - o, -22)
  end
  oval(20, 0, 9, 8, { 0.15, 0.15, 0.22 }, a)
  poly({ 25, -4, 38, -14, 30, 0 }, { 0.15, 0.15, 0.22 }, a, 1.5)
  eyes(24, -2, 3, 2, 1, 0, a)
  oval(-2, 0, 24, 20, K.beetle, a, 2.5)
  ink(a); lg.setLineWidth(2); lg.line(-26, 0, 22, 0)
  lg.setColor(K.beetleShine[1], K.beetleShine[2], K.beetleShine[3], 0.6 * a)
  lg.ellipse("fill", -8, -10, 9, 3); lg.ellipse("fill", -8, 10, 9, 3)
  local dmg = 1 - e.hp / e.maxhp
  ink(a); lg.setLineWidth(1.5)
  if dmg > 0.35 then lg.line(-14, -6, -8, -14, -2, -8) end
  if dmg > 0.65 then lg.line(0, 6, 6, 14, 12, 8) end
  if hitTint(e, a) then lg.circle("fill", 0, 0, 24) end
  lg.pop()
end

local function firefly(x, y, t, a, flash)
  lg.push(); lg.translate(x, y); lg.scale(C.ENEMY_SCALE); lg.translate(-x, -y)
  local fl = 0.6 + 0.4 * sin(t * 18)
  lg.setColor(0.85, 0.95, 1, 0.5 * a)
  lg.ellipse("fill", x - 4, y - 7, 5, 3 * fl); lg.ellipse("fill", x + 4, y - 7, 5, 3 * fl)
  lg.setColor(1, 0.92, 0.4, 0.3 * a); lg.circle("fill", x, y + 5, 11)
  circ(x, y + 4, 6, K.glow, a, 1.5)
  circ(x, y - 3, 6, K.bug, a, 1.5)
  eyes(x, y - 3, 2.4, 1.8, 0, 0.2, a)
  if flash then lg.setColor(1, 1, 1, 0.55); lg.circle("fill", x, y, 10) end
  lg.pop()
end
D.tether = function(e, a) -- Glowbugs
  if e.beam then
    local b = e.beam
    lg.setColor(1, 0.85, 0.4, 0.5 * a); lg.setLineWidth(5); lg.line(b)
    lg.setColor(1, 0.97, 0.75, a); lg.setLineWidth(2); lg.line(b)
    local k = (e.t * 1.5) % 1
    lg.setColor(1, 1, 0.85, a); lg.circle("fill", U.lerp(b[1], b[3], k), U.lerp(b[2], b[4], k), 3)
  end
  for _, p in ipairs(e.parts) do
    if not p.dead and p.x then firefly(p.x, p.y, e.t, a, (p.flash or 0) > 0) end
  end
end

D.sower = function(e, a) -- Bandit Raccoon
  begin(e)
  local ph = walkPhase(e)
  -- striped tail
  for i = 0, 3 do
    circ(-12 - i * 5, 2 - i * 3 + sin(e.t * 6) * 1.5, 5, (i % 2 == 0) and K.coon or K.coonDark, a, 1.2)
  end
  feet(0, 12, 6, ph, 4, a)
  oval(0, 2, 12, 10, K.coon, a)
  poly({ -6, -12, -8, -22, 0, -15 }, K.coon, a, 1.5)
  poly({ 4, -15, 10, -22, 10, -11 }, K.coon, a, 1.5)
  oval(3, -8, 11, 9, K.coon, a)
  lg.setColor(K.coonDark[1], K.coonDark[2], K.coonDark[3], a); lg.ellipse("fill", 4, -9, 10, 3.5)
  eyes(4, -9, 4, 2.2, 1, 0, a)
  ink(a); lg.circle("fill", 13, -5, 1.6)
  if hitTint(e, a) then lg.circle("fill", 0, 0, 16) end
  lg.pop()
end

D.mine = function(e, a) -- Burr
  lg.push(); lg.translate(e.x, e.y)
  local armed = e.armed
  lg.rotate(e.t * (armed and 1.5 or 0.3))
  lg.setLineWidth(1.5)
  for i = 0, 9 do
    local an = i * PI / 5
    ink(a); lg.line(cos(an) * 6, sin(an) * 6, cos(an) * 12, sin(an) * 12)
  end
  lg.pop()
  circ(e.x, e.y, 7, armed and { 0.62 + 0.2 * sin(e.t * 8), 0.55, 0.22 } or K.burr, a)
  if armed then
    ink(a); lg.setLineWidth(1.2)
    lg.line(e.x - 4, e.y - 3, e.x - 1, e.y - 2); lg.line(e.x + 4, e.y - 3, e.x + 1, e.y - 2)
    lg.circle("fill", e.x - 2, e.y, 1); lg.circle("fill", e.x + 2, e.y, 1)
  end
end

D.wraith = function(e, a) -- Wisp Fox
  local alpha = (e.ghost and 0.3 or 0.95) * a
  lg.push(); lg.translate(e.x, e.y)
  local f = cos(e.ang) >= 0 and 1 or -1
  lg.scale(f, 1)
  for i = -1, 1, 2 do
    local w = sin(e.t * 5 + i) * 4
    poly({ -6, 2, -22, i * 8 + w, -26, i * 4 + w, -18, i * 2, -8, 5 }, K.ghost, alpha, 1.2)
  end
  oval(-1, 3, 9, 7, K.ghost, alpha, 1.5)
  poly({ -4, -6, -2, -18, 4, -9 }, K.ghost, alpha, 1.5)
  poly({ 4, -9, 10, -18, 11, -5 }, K.ghost, alpha, 1.5)
  poly({ -5, -6, 11, -8, 19, -1, 11, 3, -5, 3 }, K.ghost, alpha, 1.5)
  lg.setColor(0.25, 0.4, 0.7, alpha); lg.circle("fill", 5, -4, 1.8)
  ink(alpha); lg.circle("fill", 19, -1, 1.5)
  lg.pop()
  if e.st == "show" then
    lg.setColor(0.8, 0.9, 1, 0.8 * a); lg.setLineWidth(2)
    for i = 0, 5 do
      local d0, d1 = 20 + i * 20, 30 + i * 20
      lg.line(e.x + cos(e.ang) * d0, e.y + sin(e.ang) * d0, e.x + cos(e.ang) * d1, e.y + sin(e.ang) * d1)
    end
  end
  if hitTint(e, a) then lg.circle("fill", e.x, e.y, 12) end
end

D.swarmling = function(e, a) -- Ladybug
  lg.push(); lg.translate(e.x, e.y); lg.rotate(e.ang)
  circ(5, 0, 3.5, INK, a, 1)
  circ(0, 0, 7, K.lady, a, 1.5)
  ink(a); lg.setLineWidth(1.2); lg.line(-7, 0, 5, 0)
  lg.circle("fill", -2, -3, 1.4); lg.circle("fill", -2, 3, 1.4); lg.circle("fill", 2, -4, 1.1); lg.circle("fill", 2, 4, 1.1)
  lg.setColor(1, 1, 1, a); lg.circle("fill", 6, -1.5, 1); lg.circle("fill", 6, 1.5, 1)
  lg.pop()
end

-- bosses ------------------------------------------------------------------------
local function guardShroom(x, y, t, a, flash)
  lg.setColor(0, 0, 0, 0.25 * a); lg.ellipse("fill", x, y + 14, 14, 4)
  oval(x, y + 5, 9, 10, CREAM, a)
  set(K.mushCap2, a); lg.arc("fill", "pie", x, y - 1, 19, PI, 2 * PI)
  ink(a); lg.setLineWidth(2); lg.arc("line", "closed", x, y - 1, 19, PI, 2 * PI)
  lg.setColor(1, 1, 1, 0.9 * a); lg.circle("fill", x - 8, y - 9, 3); lg.circle("fill", x + 6, y - 12, 2.5)
  eyes(x, y + 4, 3.5, 2.4, 0, 0.3, a)
  ink(a); lg.setLineWidth(1.5); lg.line(x - 7, y - 1, x - 2, y + 1); lg.line(x + 7, y - 1, x + 2, y + 1)
  if flash then lg.setColor(1, 1, 1, 0.5); lg.circle("fill", x, y, 18) end
end

D.lattice = function(e, a) -- The Old Stump
  for _, p in ipairs(e.parts) do
    if not p.dead and p.x then
      lg.setColor(0.32, 0.22, 0.14, a); lg.setLineWidth(7); lg.line(e.x, e.y + 10, p.x, p.y + 6)
      lg.setColor(0.5, 0.36, 0.22, a); lg.setLineWidth(3); lg.line(e.x, e.y + 10, p.x, p.y + 6)
    end
  end
  for _, p in ipairs(e.parts) do
    if not p.dead and p.x then guardShroom(p.x, p.y, e.t, a, (p.flash or 0) > 0) end
  end
  local x, y = e.x, e.y
  lg.setColor(0, 0, 0, 0.3 * a); lg.ellipse("fill", x, y + 40, 55, 12)
  poly({ x - 46, y - 18, x - 52, y + 38, x - 30, y + 30, x - 15, y + 44, x + 10, y + 34, x + 30, y + 44, x + 52, y + 36, x + 46, y - 18 }, K.wood, a, 2.5)
  oval(x, y - 18, 46, 16, K.woodTop, a, 2.5)
  ink(0.5 * a); lg.setLineWidth(1.5)
  for r = 1, 3 do lg.ellipse("line", x, y - 18, 46 - r * 11, 16 - r * 4) end
  -- sprout
  lg.setColor(0.35, 0.7, 0.35, a); lg.ellipse("fill", x + 18, y - 34, 8, 4); lg.ellipse("fill", x + 26, y - 38, 6, 3)
  -- face: sleepy while guarded, cross once the guards are gone
  ink(a); lg.setLineWidth(2.5)
  if e.immune then
    lg.arc("line", "open", x - 16, y + 6, 7, 0.2, PI - 0.2); lg.arc("line", "open", x + 16, y + 6, 7, 0.2, PI - 0.2)
    lg.setColor(0.8, 0.9, 1, 0.5 + 0.2 * sin(e.t * 3))
    lg.print("z", x + 34, y - 52 - (e.t * 12) % 14)
  else
    lg.line(x - 24, y - 2, x - 9, y + 3); lg.line(x + 24, y - 2, x + 9, y + 3)
    lg.setColor(1, 0.85, 0.3, a); lg.circle("fill", x - 15, y + 9, 4.5); lg.circle("fill", x + 15, y + 9, 4.5)
    ink(a); lg.circle("fill", x - 15, y + 9, 2); lg.circle("fill", x + 15, y + 9, 2)
    lg.arc("line", "open", x, y + 30, 9, PI + 0.4, 2 * PI - 0.4)
  end
  if e.immune then
    for i = 0, 7 do
      local an = e.t * 0.8 + i * PI / 4
      lg.setColor(1, 0.95, 0.6, 0.6); lg.circle("fill", x + cos(an) * 72, y + sin(an) * 60, 2.5)
    end
  end
  if hitTint(e, a) then lg.circle("fill", x, y, 40) end
end

D.brood = function(e, a) -- Mother Webweaver
  local x, y = e.x, e.y
  ink(a)
  for s = -1, 1, 2 do
    for i = 0, 3 do
      local base = -0.9 + i * 0.6
      local w = sin(e.t * 8 + i * 1.3 + (s > 0 and 0 or PI)) * 0.15
      local an = base + w
      local kx, ky = x + s * cos(an) * 58, y + sin(an) * 50 - 18
      local fx, fy = x + s * cos(an) * 92, y + sin(an) * 70 + 14
      lg.setLineWidth(5); ink(a); lg.line(x + s * 20, y + i * 6 - 6, kx, ky, fx, fy)
      lg.setLineWidth(2); set(K.spider, a); lg.line(x + s * 20, y + i * 6 - 6, kx, ky, fx, fy)
    end
  end
  oval(x, y + 22, 44, 36, K.spider, a, 2.5)
  lg.setColor(0.6, 0.35, 0.6, a); lg.ellipse("fill", x, y + 26, 18, 14)
  oval(x, y - 22, 32, 26, K.spider, a, 2.5)
  for i = -1, 1 do lg.setColor(1, 1, 1, a); lg.circle("fill", x + i * 12, y - 30, 2.5) end
  eyes(x, y - 20, 11, 6, 0, 0.3, a)
  lg.setColor(1, 0.55, 0.7, 0.8 * a); lg.circle("fill", x - 22, y - 10, 4); lg.circle("fill", x + 22, y - 10, 4)
  lg.setColor(1, 1, 1, a); lg.polygon("fill", x - 6, y - 4, x - 3, y + 4, x, y - 4); lg.polygon("fill", x, y - 4, x + 3, y + 4, x + 6, y - 4)
  for _, p in ipairs(e.parts) do
    if not p.dead and p.x then
      lg.setColor(0.9, 0.9, 0.95, 0.6 * a); lg.setLineWidth(1); lg.line(x, y, p.x, p.y)
      oval(p.x, p.y, p.r, p.r * 1.2, K.egg, a)
      ink(0.3 * a); lg.setLineWidth(1)
      lg.line(p.x - 10, p.y - 6, p.x + 10, p.y + 4); lg.line(p.x - 9, p.y + 8, p.x + 9, p.y - 8)
      if (p.flash or 0) > 0 then lg.setColor(1, 1, 1, 0.5); lg.circle("fill", p.x, p.y, p.r) end
    end
  end
  if e.st == "tele" then
    lg.setColor(1, 0.4, 0.6, 0.5 + 0.4 * sin(e.t * 40)); lg.setLineWidth(3)
    for i = 0, 9 do
      local d0 = 70 + i * 80
      lg.line(x + e.cx * d0, y + e.cy * d0, x + e.cx * (d0 + 40), y + e.cy * (d0 + 40))
    end
  end
  if hitTint(e, a) then lg.circle("fill", x, y, 50) end
end

D.overmind = function(e, a) -- The Night Owl
  local x, y = e.x, e.y
  if e.lasers and e.lst ~= "off" then
    for _, l in ipairs(e.lasers) do
      if e.lst == "tele" then
        lg.setColor(0.8, 0.85, 1, 0.45 + 0.3 * sin(e.t * 30)); lg.setLineWidth(2)
        local dx, dy = l[3] - l[1], l[4] - l[2]
        for k = 0, 40 do
          local t0, t1 = k / 40, k / 40 + 0.012
          lg.line(l[1] + dx * t0, l[2] + dy * t0, l[1] + dx * t1, l[2] + dy * t1)
        end
      else
        lg.setColor(0.6, 0.75, 1, 0.35); lg.setLineWidth(22); lg.line(l)
        lg.setColor(0.85, 0.92, 1, 0.8); lg.setLineWidth(9); lg.line(l)
        lg.setColor(1, 1, 1, 1); lg.setLineWidth(3); lg.line(l)
      end
    end
  end
  local flap = sin(e.t * 3) * 0.15
  for s = -1, 1, 2 do
    poly({ x + s * 40, y - 20, x + s * (90 + flap * 40), y + 10, x + s * 70, y + 40, x + s * 42, y + 46 }, { 0.34, 0.24, 0.34 }, a, 2.5)
  end
  oval(x, y + 10, 56, 54, K.owl, a, 3)
  oval(x, y + 28, 34, 30, K.owlChest, a, 2)
  ink(0.5 * a); lg.setLineWidth(1.5)
  for r = 0, 2 do for c = -1, 1 do
    local cx, cy = x + c * 14 + (r % 2) * 7 - 3, y + 18 + r * 12
    lg.line(cx - 4, cy, cx, cy + 4, cx + 4, cy)
  end end
  poly({ x - 44, y - 30, x - 40, y - 62, x - 20, y - 38 }, K.owl, a, 2.5)
  poly({ x + 44, y - 30, x + 40, y - 62, x + 20, y - 38 }, K.owl, a, 2.5)
  local glow = e.lst == "on" and 1 or 0.6
  for s = -1, 1, 2 do
    lg.setColor(1, 0.95, 0.6, 0.25 * glow); lg.circle("fill", x + s * 22, y - 18, 26)
    circ(x + s * 22, y - 18, 19, { 1, 0.85 * glow + 0.1, 0.35 }, a, 2.5)
    ink(a); lg.circle("fill", x + s * 22, y - 18, 9 + (e.phase == 3 and 3 or 0))
    lg.setColor(1, 1, 1, a); lg.circle("fill", x + s * 22 - 4, y - 22, 3)
  end
  poly({ x - 7, y - 6, x + 7, y - 6, x, y + 8 }, { 1, 0.65, 0.25 }, a, 2)
  if hitTint(e, a) then lg.circle("fill", x, y, 55) end
end

local function scaled(e, fn, a)
  if e.boss or e.kind == "tether" then return fn(e, a) end
  lg.push(); lg.translate(e.x, e.y); lg.scale(C.ENEMY_SCALE); lg.translate(-e.x, -e.y)
  fn(e, a)
  lg.pop()
end

function C.drawEnemy(e)
  local fn = D[e.kind]
  if fn then scaled(e, fn, 1) else e.def.draw(e) end
end

-- materializing: a little burrow opens and the critter pops out
function C.drawSpawn(e, k)
  lg.setColor(0.18, 0.12, 0.08, 0.7 * (1 - k * 0.5))
  lg.ellipse("fill", e.x, e.y + e.r * 0.7, e.r * 1.4 * math.min(1, k * 2), e.r * 0.5 * math.min(1, k * 2))
  if k > 0.35 then
    local s = (k - 0.35) / 0.65
    lg.push(); lg.translate(e.x, e.y + e.r * (1 - s)); lg.scale(s, s); lg.translate(-e.x, -e.y)
    local fn = D[e.kind]
    if fn then scaled(e, fn, s) end
    lg.pop()
  end
end

-- thrown items --------------------------------------------------------------------
function C.drawPlayerBullet(b)
  lg.push(); lg.translate(b.x, b.y); lg.scale(1.3); lg.translate(-b.x, -b.y)
  C.drawThrown(b)
  lg.pop()
end

function C.drawThrown(b)
  local st = b.style or "seed"
  local spin = b.life * 20
  if st == "feather" then
    local an = math.atan2(b.vy, b.vx)
    lg.push(); lg.translate(b.x, b.y); lg.rotate(an)
    oval(-8, 0, 12, 3.5, { 0.95, 0.98, 1 }, 1, 1.2)
    ink(); lg.setLineWidth(1); lg.line(-20, 0, 4, 0)
    lg.pop()
  elseif st == "berry" then
    circ(b.x, b.y, 4, { 0.6, 0.2, 0.55 }, 1, 1)
    lg.setColor(1, 1, 1, 0.8); lg.circle("fill", b.x - 1.2, b.y - 1.2, 1)
  elseif st == "bee" then
    local an = math.atan2(b.vy, b.vx)
    lg.push(); lg.translate(b.x, b.y); lg.rotate(an)
    lg.setColor(1, 1, 1, 0.7); lg.ellipse("fill", -1, -5, 3, 4 * abs(sin(spin * 2))); lg.ellipse("fill", -1, 5, 3, 4 * abs(sin(spin * 2)))
    oval(0, 0, 6, 4.5, { 1, 0.82, 0.2 }, 1, 1.2)
    ink(); lg.setLineWidth(1.5); lg.line(-2, -4, -2, 4); lg.line(2, -4, 2, 4)
    lg.pop()
  elseif st == "ball" then
    lg.push(); lg.translate(b.x, b.y); lg.rotate(spin)
    circ(0, 0, 5.5, { 0.75, 1, 0.45 }, 1, 1.2)
    lg.setColor(1, 0.45, 0.4); lg.arc("fill", "pie", 0, 0, 5, 0, PI)
    lg.pop()
  else
    -- a spinning star-shaped seed in the thrower's colour
    lg.push(); lg.translate(b.x, b.y); lg.rotate(spin)
    local pts = {}
    for i = 0, 9 do
      local r = (i % 2 == 0) and 6.5 or 3
      pts[#pts + 1] = cos(i * PI / 5) * r
      pts[#pts + 1] = sin(i * PI / 5) * r
    end
    local c = b.color
    poly(pts, { 0.55 + 0.45 * c[1], 0.55 + 0.45 * c[2], 0.55 + 0.45 * c[3] }, 1, 1.2)
    lg.pop()
  end
end

function C.drawEnemyBullet(b)
  local wob = sin(b.life * 12) * 0.8
  lg.setColor(0.45, 0.2, 0.55, 0.35); lg.circle("fill", b.x, b.y, b.r + 4)
  circ(b.x, b.y, b.r + wob, { 0.72, 0.42, 0.85 }, 1, 1.5)
  lg.setColor(0.95, 0.8, 1, 0.9); lg.circle("fill", b.x - 2, b.y - 2, b.r * 0.35)
end

function C.drawPickup(pk, info, label, c, font)
  local bob = sin(pk.t * 4) * 3
  lg.setColor(0, 0, 0, 0.25); lg.ellipse("fill", pk.x, pk.y + 16, 12, 3.5)
  circ(pk.x, pk.y + bob, 15, CREAM, 1, 2.5)
  lg.setColor(c[1], c[2], c[3], 0.9); lg.setLineWidth(3); lg.circle("line", pk.x, pk.y + bob, 11)
  lg.setFont(font)
  ink(); lg.printf(label, pk.x - 30, pk.y + bob - 9, 60, "center")
end

function C.drawParticles(F)
  for _, p in ipairs(F.parts) do
    local k = p.life / p.max
    lg.setColor(p.c[1], p.c[2], p.c[3], k)
    lg.circle("fill", p.x, p.y, p.s * (0.6 + k))
  end
  for _, r in ipairs(F.rings) do
    local k = r.t / r.d
    lg.setColor(1, 1, 0.95, 0.6 * (1 - k))
    lg.setLineWidth(4 * (1 - k) + 1)
    lg.circle("line", r.x, r.y, r.r + (r.max - r.r) * k)
  end
end

-- small heart for the HUD's life counter
function C.heart(x, y, s, c, a)
  lg.setColor(c[1], c[2], c[3], a or 1)
  lg.circle("fill", x - s * 0.5, y - s * 0.2, s * 0.55)
  lg.circle("fill", x + s * 0.5, y - s * 0.2, s * 0.55)
  lg.polygon("fill", x - s * 1.02, y, x + s * 1.02, y, x, y + s * 1.1)
end

return C
