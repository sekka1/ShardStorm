-- One run of the game: players, enemies, bullets, pickups, levels, collisions.
local U = require "src.util"
local F = require "src.fx"
local A = require "src.audio"
local I = require "src.input"
local E = require "src.enemies"
require "src.bosses"
local P = require "src.player"
local L = require "src.levels"
local Save = require "src.save"
local Th = require "src.theme"
local C = require "src.critters"
local lg = love.graphics

local Game = {}
Game.__index = Game
local PI2 = math.pi * 2

local THEMES = {
  { 0.35, 0.45, 1.0 }, { 0.75, 0.35, 1.0 }, { 0.2, 0.9, 0.85 }, { 1.0, 0.45, 0.3 }, { 1.0, 0.3, 0.6 },
}

local PICKUPS = {
  shield = { label = "+", color = U.hex("#6fe8ff"), name = "+2 SHIELD" },
  shieldfull = { label = "S", color = U.hex("#bdf6ff"), name = "SHIELD FULL" },
  power = { label = "P", color = U.hex("#ffe14d"), name = "POWER UP" },
  special = { label = "?", color = U.hex("#ff8af0"), name = "" },
  bomb = { label = "B", color = U.hex("#ff6b4a"), name = "+1 NOVA" },
  life = { label = "1UP", color = U.hex("#7dff6b"), name = "EXTRA LIFE" },
}
Game.PICKUPS = PICKUPS

function Game.new(devices, opts)
  opts = opts or {}
  local g = setmetatable({}, Game)
  g.audio = A
  g.players = {}
  for i, dev in ipairs(devices) do g.players[i] = P.new(i, dev) end
  g.godmode = opts.godmode
  g.deterministic = opts.deterministic
  g.seen = {}
  g.time = 0
  g.diff = { hp = 1, speed = 1 }
  F.initGrid()
  g:startLevel(opts.level or 1)
  return g
end

function Game:np() return #self.players end

-- level flow ---------------------------------------------------------------
function Game:startLevel(n)
  self.level = n
  self.enemies, self.pbullets, self.ebullets, self.pickups, self.novas = {}, {}, {}, {}, {}
  local waves, def, loop = L.waves(n, self:np())
  if not self.deterministic then U.seed(os.time() + n) end
  self.waves, self.def, self.loop = waves, def, loop
  self.diff.hp = 1 + 0.35 * loop
  self.diff.speed = math.min(1.6, 1 + 0.12 * loop)
  self.bossScale = self:np() ^ 0.9
  self.levelT, self.waveIdx = 0, 1
  self.state = "play"
  self.boss, self.bossSpawned, self.bossDead = nil, false, false
  self.supportT = 6
  self.dry = 0
  self.overT, self.clearT = nil, nil
  F.gridTint = THEMES[(n - 1) % #THEMES + 1]
  for _, p in ipairs(self.players) do
    if not p.alive then
      if p.out then p.lives = math.max(1, p.lives) end
      P.resetForLevel(p, false)
    end
    p.inv = math.max(p.inv, 1.5)
    p.snap = { score = p.score, wlevel = p.wlevel, bombs = p.bombs, mult = p.mult }
  end
  local title = "LEVEL " .. n
  if loop > 0 then title = title .. "  ·  OVERDRIVE " .. loop end
  self:banner(title, Th.levelName(def), 2.6, def.boss and { 1, 0.35, 0.35, 1 } or { 0.7, 0.9, 1, 1 })
  A.play("level", 0.6)
  if Save.data.best < n then Save.data.best = n; Save.write() end
end

function Game:banner(text, sub, dur, color)
  self.ban = { text = text, sub = sub, t = 0, dur = dur or 2.5, color = color or { 1, 1, 1, 1 } }
end

function Game:tip(text)
  self.tipMsg = { text = text, t = 0 }
end

function Game:retry()
  for _, p in ipairs(self.players) do
    p.score, p.wlevel, p.mult = p.snap.score, p.snap.wlevel, 1
    p.bombs = math.max(2, p.snap.bombs)
    p.special = nil
    P.resetForLevel(p, true)
  end
  F.clear()
  self:startLevel(self.level)
end

function Game:restart()
  for _, p in ipairs(self.players) do
    p.score, p.wlevel, p.mult, p.bombs, p.special, p.kills = 0, 1, 1, 2, nil, 0
    P.resetForLevel(p, true)
  end
  self.seen = {}
  F.clear()
  self:startLevel(1)
end

function Game:countClear()
  local n = 0
  for _, e in ipairs(self.enemies) do if not e.dead and not e.noClear then n = n + 1 end end
  return n
end

function Game:enemyCount() return #self.enemies end

function Game:levelClear()
  self.state = "clear"
  self.clearT = 3.2
  for _, e in ipairs(self.enemies) do
    if not e.dead then e.dead = true; F.burst(e.x, e.y, e.color, 8, 200, 0.4, 2) end
  end
  self.ebullets = {}
  local bonus = 1000 * self.level
  for _, p in ipairs(self.players) do
    if p.alive then
      p.score = p.score + bonus
      p.shield = math.min(P.MAX_SHIELD, p.shield + 1)
    end
  end
  self:banner("LEVEL CLEAR", "+" .. bonus .. " bonus  ·  +1 shield", 3, { 0.5, 1, 0.7, 1 })
  A.play("level", 1)
  if Save.data.best < self.level + 1 then Save.data.best = self.level + 1 end
  Save.write()
end

-- spawning -----------------------------------------------------------------
function Game:spawn(kind, x, y, opts)
  local d = E.types[kind]
  local e = { kind = kind, def = d, x = x, y = y, vx = 0, vy = 0, r = d.r, t = 0, ang = U.rf(0, PI2),
    color = d.color, touch = d.touch, score = d.score, boss = d.boss, coreHit = d.coreHit,
    noClear = d.noClear, flash = 0 }
  e.hpMul = self.diff.hp * (d.boss and self.bossScale or 1)
  e.hp = d.hp * e.hpMul
  e.maxhp = e.hp
  e.spawnT = (opts and opts.instant) and 0 or 0.7
  if d.init then d.init(e, self) end
  if e.parts then
    for _, p in ipairs(e.parts) do p.maxhp = p.hp; p.x, p.y = x, y end
  end
  self.enemies[#self.enemies + 1] = e
  if d.tip and not self.seen[kind] then
    self.seen[kind] = true
    self:tip("NEW: " .. string.upper(Th.enemyName(kind, d)) .. "  ·  " .. Th.enemyTip(kind, d))
  end
  return e
end

function Game:spawnPos(pattern, i, n, side)
  local x, y
  local ax, ay, aw, ah = U.AX + 40, U.AY + 40, U.AW - 80, U.AH - 80
  if pattern == "edges" then
    local s = U.ri(1, 4)
    local t = U.rf(0, 1)
    if s == 1 then x, y = ax + aw * t, ay elseif s == 2 then x, y = ax + aw * t, ay + ah
    elseif s == 3 then x, y = ax, ay + ah * t else x, y = ax + aw, ay + ah * t end
  elseif pattern == "corners" then
    local c = (i - 1) % 4
    x = (c % 2 == 0) and ax + 30 or ax + aw - 30
    y = (c < 2) and ay + 30 or ay + ah - 30
    x, y = x + U.rf(-40, 40), y + U.rf(-40, 40)
  elseif pattern == "ring" then
    local a = (i / n) * PI2 + self.levelT
    x = U.AX + U.AW / 2 + math.cos(a) * 360
    y = U.AY + U.AH / 2 + math.sin(a) * 330
  elseif pattern == "line" then
    local t = (i - 0.5) / n
    if side == 1 then x, y = ax + aw * t, ay elseif side == 2 then x, y = ax + aw * t, ay + ah
    elseif side == 3 then x, y = ax, ay + ah * t else x, y = ax + aw, ay + ah * t end
  else
    x, y = U.rf(ax, ax + aw), U.rf(ay, ay + ah)
  end
  return x, y
end

function Game:farFromPlayers(x, y, d)
  for _, p in ipairs(self.players) do
    if p.alive and U.dist2(x, y, p.x, p.y) < d * d then return false end
  end
  return true
end

function Game:spawnWave(w)
  local side = U.ri(1, 4)
  if w.kind == "swarmling" or w.kind == "shard" then
    local cx, cy
    for _ = 1, 15 do
      cx, cy = self:spawnPos("random", 1, 1)
      if self:farFromPlayers(cx, cy, 320) then break end
    end
    local grp = {}
    for _ = 1, w.count do
      local e = self:spawn(w.kind, cx + U.rf(-40, 40), cy + U.rf(-40, 40))
      e.group = grp; grp[#grp + 1] = e
    end
  else
    for i = 1, w.count do
      local x, y
      for try = 1, 15 do
        x, y = self:spawnPos(w.pattern, i, w.count, side)
        if self:farFromPlayers(x, y, 240) then break end
        if try > 6 then w.pattern = "edges" end
      end
      self:spawn(w.kind, x, y)
    end
  end
  A.play("spawn", 0.5)
end

-- helpers used by enemies / players ------------------------------------------
function Game:target(x, y)
  local best, bd = nil, 1e18
  for _, p in ipairs(self.players) do
    if p.alive then
      local d = U.dist2(x, y, p.x, p.y)
      if d < bd then best, bd = p, d end
    end
  end
  return best, bd
end

function Game:shoot(x, y, vx, vy, c, r)
  self.ebullets[#self.ebullets + 1] = { x = x, y = y, vx = vx, vy = vy, r = r or 7, c = c or { 1, 0.4, 0.4, 1 }, life = 9 }
end

function Game:clearBulletsNear(x, y, r)
  for _, b in ipairs(self.ebullets) do
    if U.dist2(x, y, b.x, b.y) < r * r then
      b.dead = true
      F.spark(b.x, b.y, U.rf(-60, 60), U.rf(-60, 60), b.c, 0.3, 2)
    end
  end
end

function Game:pushEnemies(x, y, r)
  for _, e in ipairs(self.enemies) do
    if not e.boss then
      local dx, dy, d = U.norm(e.x - x, e.y - y)
      if d < r then
        if d < 1 then dx, dy = 1, 0 end
        e.x, e.y = x + dx * r, y + dy * r
        e.vx, e.vy = dx * 200, dy * 200
      end
    end
  end
end

function Game:removeEnemy(e)
  if e.dead then return end
  e.dead = true
  F.burst(e.x, e.y, e.color, 6, 120, 0.3, 2)
  if e.def.death and e.kind == "mine" then e.def.death(e, self) end
end

function Game:nova(p)
  self.novas[#self.novas + 1] = { x = p.x, y = p.y, r = 0, owner = p, hit = {} }
  F.ring(p.x, p.y, p.color, 900, 0.7)
  F.ring(p.x, p.y, { 1, 1, 1, 1 }, 700, 0.5)
  F.shock(p.x, p.y, 1100, 800)
  F.shake(14)
  A.play("bomb", 1)
  p.inv = math.max(p.inv, 0.8)
end

-- damage & kills -------------------------------------------------------------
function Game:award(p, pts)
  if not p then return end
  p.score = p.score + math.floor(pts * p.mult)
end

function Game:killEnemy(e, p)
  if e.dead then return end
  e.dead = true
  local d = e.def
  if p then
    self:award(p, e.score)
    p.kills = p.kills + 1
    p.multKills = p.multKills + 1
    if p.mult < 10 and p.multKills >= 12 + p.mult * 4 then
      p.mult, p.multKills = p.mult + 1, 0
      F.text(p.x, p.y - 46, "x" .. p.mult, p.color)
    end
    if e.score >= 200 then F.text(e.x, e.y - 10, tostring(math.floor(e.score * p.mult)), self:fxColor(e)) end
  end
  if e.boss then
    self:bossDown(e, p)
  else
    F.explode(e.x, e.y, self:fxColor(e), (d.heavy and 1.8) or (e.r > 15 and 1.1 or 0.8))
    A.play(Th.critters() and "poof" or "explode", d.heavy and 0.9 or 0.5, U.rf(0.85, 1.2))
    if d.heavy then F.shake(5) end
  end
  if d.death then d.death(e, self) end
  -- drops
  if not e.boss and d.drop > 0 then
    local c = d.drop * (1 + self.dry / 22)
    if U.chance(c) then self.dry = 0; self:dropPickup(e.x, e.y) else self.dry = self.dry + 1 end
  end
end

function Game:fxColor(e)
  if Th.critters() then return C.fxColor[e.kind] or e.color end
  return e.color
end

function Game:bossDown(e, p)
  self.bossDead = true
  F.explode(e.x, e.y, self:fxColor(e), 5)
  F.explode(e.x, e.y, { 1, 1, 1, 1 }, 3)
  for i = 1, 6 do
    local a = i * PI2 / 6
    F.explode(e.x + math.cos(a) * 80, e.y + math.sin(a) * 80, self:fxColor(e), 1.5)
  end
  F.shake(22)
  A.play("big", 1)
  self:banner(Th.enemyName(e.kind, e.def) .. (Th.critters() and " IS DOWN" or " DESTROYED"), "+" .. e.score .. " points", 2.5, { 1, 0.85, 0.4, 1 })
  for _, k in ipairs({ "shieldfull", "power", "life", "bomb", "special" }) do
    self:dropPickup(e.x + U.rf(-60, 60), e.y + U.rf(-60, 60), k)
  end
  -- everything else on screen goes up with the boss
  for _, o in ipairs(self.enemies) do
    if o ~= e and not o.dead then self:killEnemy(o, p) end
  end
  self.ebullets = {}
end

function Game:damage(e, part, dmg, owner, bx, by)
  if part then
    part.hp = part.hp - dmg
    part.flash = 0.06
    if part.hp <= 0 and not part.dead then
      part.dead = true
      F.explode(part.x, part.y, self:fxColor(e), 1.3)
      A.play("explode", 0.8, 0.8)
      self:award(owner, 300)
      local any = false
      for _, q in ipairs(e.parts) do if not q.dead then any = true end end
      if not any and not e.coreHit then self:killEnemy(e, owner) end
    end
  else
    e.hp = e.hp - dmg
    e.flash = 0.05
    if e.hp <= 0 then self:killEnemy(e, owner) end
  end
  A.play("hit", 0.25, U.rf(0.9, 1.3))
end

-- pickups --------------------------------------------------------------------
function Game:dropPickup(x, y, kind)
  if not kind then
    local low, maxed = 0, true
    for _, p in ipairs(self.players) do
      if p.alive and p.shield <= 2 then low = low + 1 end
      if p.wlevel < P.MAX_LEVEL then maxed = false end
    end
    kind = U.weighted({ shield = 34 + 14 * low, power = maxed and 4 or 24, special = 16, bomb = 9,
      shieldfull = 5 + 3 * low, life = 2 })
  end
  local pk = { kind = kind, x = x, y = y, vx = U.rf(-60, 60), vy = U.rf(-60, 60), t = 0, life = 11 }
  if kind == "special" then pk.sp = U.pick(P.SPECIAL_KEYS) end
  self.pickups[#self.pickups + 1] = pk
  return pk
end

function Game:collect(p, pk)
  pk.dead = true
  local info = PICKUPS[pk.kind]
  local msg = info.name
  if pk.kind == "shield" then p.shield = math.min(P.MAX_SHIELD, p.shield + 2)
  elseif pk.kind == "shieldfull" then p.shield = P.MAX_SHIELD
  elseif pk.kind == "power" then
    if p.wlevel < P.MAX_LEVEL then p.wlevel = p.wlevel + 1; msg = "POWER " .. p.wlevel
    else self:award(p, 1000); msg = "MAX POWER +1000" end
  elseif pk.kind == "special" then
    p.special, p.specialT = pk.sp, P.SPECIAL_TIME
    msg = P.SPECIALS[pk.sp].name .. "!"
  elseif pk.kind == "bomb" then p.bombs = math.min(3, p.bombs + 1)
  elseif pk.kind == "life" then p.lives = math.min(5, p.lives + 1) end
  F.text(p.x, p.y - 36, msg, info.color)
  F.ring(pk.x, pk.y, info.color, 50, 0.3)
  A.play("pickup", 0.7)
end

-- update ---------------------------------------------------------------------
function Game:update(dt)
  self.time = self.time + dt
  if self.ban then self.ban.t = self.ban.t + dt; if self.ban.t > self.ban.dur then self.ban = nil end end
  if self.tipMsg then self.tipMsg.t = self.tipMsg.t + dt; if self.tipMsg.t > 4.5 then self.tipMsg = nil end end
  if self.state == "gameover" or self.state == "victory" then F.update(dt); return end

  for _, p in ipairs(self.players) do
    local inp = I.read(p.dev, p)
    P.update(p, self, inp, dt)
  end

  self.levelT = self.levelT + dt
  if self.state == "play" then self:updateLevel(dt) end
  if self.state == "clear" then
    self.clearT = self.clearT - dt
    if self.clearT <= 0 then
      if self.level == L.CAMPAIGN then
        self.state = "victory"
        self.menuSel = 1
      else
        self:startLevel(self.level + 1)
      end
    end
  end

  self:updateEnemies(dt)
  self:updateBullets(dt)
  self:collide()
  self:updatePickups(dt)
  self:updateNovas(dt)
  F.update(dt)

  U.compact(self.enemies)
  U.compact(self.pbullets)
  U.compact(self.ebullets)
  U.compact(self.pickups)
  U.compact(self.novas)

  -- team wipe
  if self.state == "play" or self.state == "clear" then
    local anyone = false
    for _, p in ipairs(self.players) do if p.alive or not p.out then anyone = true end end
    if not anyone then
      self.overT = (self.overT or 2.2) - dt
      if self.overT <= 0 then
        self.state = "gameover"
        self.menuSel = 1
        Save.data.hi = math.max(Save.data.hi, self:teamScore())
        Save.write()
      end
    end
  end
end

function Game:teamScore()
  local s = 0
  for _, p in ipairs(self.players) do s = s + p.score end
  return s
end

function Game:updateLevel(dt)
  local def = self.def
  local w = self.waves[self.waveIdx]
  -- skip dead air when the arena is empty
  if w and self.levelT > 1.5 and self:countClear() == 0 and w.t - self.levelT > 0.8 then
    self.levelT = w.t - 0.8
  end
  while w and w.t <= self.levelT do
    self:spawnWave(w)
    self.waveIdx = self.waveIdx + 1
    w = self.waves[self.waveIdx]
  end
  if def.boss then
    if not self.bossSpawned and self.levelT > 2.0 then
      self.bossSpawned = true
      self.boss = self:spawn(def.boss, U.AX + U.AW / 2, U.AY - 80, { instant = true })
      self:banner("WARNING", Th.levelName(def) .. " APPROACHES", 2.5, { 1, 0.3, 0.3, 1 })
      A.play("alarm", 0.9)
    end
    if self.boss and not self.bossDead then
      self.supportT = self.supportT - dt
      if self.supportT <= 0 then
        self.supportT = def.gap * U.rf(0.8, 1.2)
        if self:countClear() < 25 then self:spawnWave(L.supportWave(def, self:np())) end
      end
    end
    if self.bossDead and self:countClear() == 0 then self:levelClear() end
  else
    if not w and self:countClear() == 0 then self:levelClear() end
  end
end

function Game:updateEnemies(dt)
  for _, e in ipairs(self.enemies) do
    if not e.dead then
      if e.spawnT > 0 then
        e.spawnT = e.spawnT - dt
      else
        e.t = e.t + dt
        e.flash = math.max(0, e.flash - dt)
        if e.parts then for _, p in ipairs(e.parts) do p.flash = math.max(0, (p.flash or 0) - dt) end end
        e.def.update(e, dt, self)
      end
    end
  end
end

function Game:nearestEnemy(x, y, maxd)
  local best, bd = nil, maxd * maxd
  for _, e in ipairs(self.enemies) do
    if not e.dead and e.spawnT <= 0 and not e.ghost and not (e.immune and not e.parts) then
      local d = U.dist2(x, y, e.x, e.y)
      if d < bd then best, bd = e, d end
    end
  end
  return best
end

function Game:updateBullets(dt)
  for _, b in ipairs(self.pbullets) do
    b.life = b.life - dt
    if b.life <= 0 then b.dead = true end
    if b.homing then
      if not b.tgt or b.tgt.dead then b.tgt = self:nearestEnemy(b.x, b.y, 700) end
      if b.tgt then
        local s = U.len(b.vx, b.vy)
        local want = math.atan2(b.tgt.y - b.y, b.tgt.x - b.x)
        local cur = math.atan2(b.vy, b.vx)
        local d = (want - cur + math.pi) % PI2 - math.pi
        cur = cur + U.clamp(d, -8 * dt, 8 * dt)
        s = math.min(900, s + 600 * dt)
        b.vx, b.vy = math.cos(cur) * s, math.sin(cur) * s
      end
      if U.chance(0.5) then F.spark(b.x, b.y, -b.vx * 0.1, -b.vy * 0.1, b.color, 0.25, 1.5) end
    end
    b.x = b.x + b.vx * dt
    b.y = b.y + b.vy * dt
    if not U.inArena(b.x, b.y) then
      if b.bounce and b.bounce > 0 then
        b.bounce = b.bounce - 1
        if b.x < U.AX or b.x > U.AX + U.AW then b.vx = -b.vx end
        if b.y < U.AY or b.y > U.AY + U.AH then b.vy = -b.vy end
        b.x = U.clamp(b.x, U.AX, U.AX + U.AW)
        b.y = U.clamp(b.y, U.AY, U.AY + U.AH)
      else
        b.dead = true
        F.spark(U.clamp(b.x, U.AX, U.AX + U.AW), U.clamp(b.y, U.AY, U.AY + U.AH), -b.vx * 0.2, -b.vy * 0.2, b.color, 0.2, 2)
      end
    end
  end
  for _, b in ipairs(self.ebullets) do
    b.life = b.life - dt
    b.x = b.x + b.vx * dt
    b.y = b.y + b.vy * dt
    if b.life <= 0 or not U.inArena(b.x, b.y, -10) then b.dead = true end
  end
end

local function circ(ax, ay, ar, bx, by, br)
  local dx, dy = bx - ax, by - ay
  local r = ar + br
  return dx * dx + dy * dy < r * r
end

function Game:collide()
  -- player bullets vs enemies
  for _, b in ipairs(self.pbullets) do
    if not b.dead then
      for _, e in ipairs(self.enemies) do
        if not e.dead and e.spawnT <= 0 and not e.ghost and not (e.entry and e.entry > 0) then
          if e.parts then
            for _, part in ipairs(e.parts) do
              if not part.dead and part.x and circ(b.x, b.y, b.r, part.x, part.y, part.r) and not (b.hits and b.hits[part]) then
                self:damage(e, part, b.dmg, b.owner, b.x, b.y)
                if b.pierce then b.hits[part] = true else b.dead = true; break end
              end
            end
          end
          if not b.dead and (not e.parts or e.coreHit) and circ(b.x, b.y, b.r, e.x, e.y, e.r)
            and not (b.hits and b.hits[e]) then
            if e.immune then
              b.dead = true
              F.spark(b.x, b.y, -b.vx * 0.3 + U.rf(-80, 80), -b.vy * 0.3 + U.rf(-80, 80), { 0.7, 0.9, 1, 1 }, 0.25, 2)
            else
              if not e.boss and not e.def.heavy then
                e.vx, e.vy = e.vx + b.vx * 0.015, e.vy + b.vy * 0.015
              end
              F.spark(b.x, b.y, -b.vx * 0.2, -b.vy * 0.2, self:fxColor(e), 0.2, 2)
              self:damage(e, nil, b.dmg, b.owner, b.x, b.y)
              if b.pierce then b.hits[e] = true else b.dead = true end
            end
          end
          if b.dead then break end
        end
      end
    end
  end
  -- enemies vs players
  for _, p in ipairs(self.players) do
    if p.alive then
      for _, e in ipairs(self.enemies) do
        if not e.dead and e.spawnT <= 0 and not e.ghost and not (e.kind == "mine" and not e.armed) then
          local touched = false
          if e.parts then
            for _, part in ipairs(e.parts) do
              if not part.dead and part.x and circ(p.x, p.y, p.r, part.x, part.y, part.r) then touched = true end
            end
            if e.beam and U.segDist2(p.x, p.y, e.beam[1], e.beam[2], e.beam[3], e.beam[4]) < (p.r + 3) ^ 2 then
              touched = true
            end
          end
          if (not e.parts or e.coreHit) and circ(p.x, p.y, p.r, e.x, e.y, e.r) then touched = true end
          if touched then
            P.hit(p, self, e.touch, e.x, e.y)
            if not e.boss and not e.def.heavy and not e.parts then
              self:killEnemy(e, p)
            else
              local nx, ny = U.norm(e.x - p.x, e.y - p.y)
              e.vx, e.vy = nx * 260, ny * 260
            end
          end
          if e.laserLive and p.alive then
            for _, l in ipairs(e.lasers) do
              if U.segDist2(p.x, p.y, l[1], l[2], l[3], l[4]) < (p.r + 6) ^ 2 then
                P.hit(p, self, 1, e.x, e.y)
              end
            end
          end
        end
        if not p.alive then break end
      end
    end
  end
  -- enemy bullets vs players
  for _, b in ipairs(self.ebullets) do
    if not b.dead then
      for _, p in ipairs(self.players) do
        if p.alive and circ(b.x, b.y, b.r - 2, p.x, p.y, p.r) then
          b.dead = true
          P.hit(p, self, 1, b.x, b.y)
          break
        end
      end
    end
  end
end

function Game:updatePickups(dt)
  for _, pk in ipairs(self.pickups) do
    pk.t = pk.t + dt
    if pk.t > pk.life then pk.dead = true end
    local p, d2 = self:target(pk.x, pk.y)
    if p and d2 < 150 * 150 then
      local nx, ny = U.norm(p.x - pk.x, p.y - pk.y)
      pk.vx, pk.vy = nx * 520, ny * 520
    else
      pk.vx, pk.vy = pk.vx * (1 - dt * 1.5), pk.vy * (1 - dt * 1.5)
    end
    pk.x = U.clamp(pk.x + pk.vx * dt, U.AX + 16, U.AX + U.AW - 16)
    pk.y = U.clamp(pk.y + pk.vy * dt, U.AY + 16, U.AY + U.AH - 16)
    if p and not pk.dead and d2 < (p.r + 16) ^ 2 then self:collect(p, pk) end
  end
end

function Game:updateNovas(dt)
  for _, n in ipairs(self.novas) do
    n.r = n.r + 1500 * dt
    local r2 = n.r * n.r
    for _, e in ipairs(self.enemies) do
      if not e.dead and U.dist2(n.x, n.y, e.x, e.y) < r2 and not n.hit[e] then
        n.hit[e] = true
        if e.boss then
          if not e.immune then self:damage(e, nil, e.maxhp * 0.05, n.owner) end
          if e.parts then
            for _, part in ipairs(e.parts) do
              if not part.dead then self:damage(e, part, part.maxhp * 0.35, n.owner) end
            end
          end
        else
          self:killEnemy(e, n.owner)
        end
      end
    end
    for _, b in ipairs(self.ebullets) do
      if U.dist2(n.x, n.y, b.x, b.y) < r2 then b.dead = true end
    end
    if n.r > 1900 then n.dead = true end
  end
end

-- drawing --------------------------------------------------------------------
function Game:drawWorld(fonts)
  if Th.critters() then return self:drawCritters(fonts) end
  lg.push()
  lg.translate(F.sx, F.sy)
  local t = F.gridTint
  lg.setColor(t[1], t[2], t[3], 0.9)
  lg.setLineWidth(3)
  lg.rectangle("line", U.AX - 4, U.AY - 4, U.AW + 8, U.AH + 8)
  lg.setScissor(U.AX - 2 + F.sx, U.AY - 2 + F.sy, U.AW + 4, U.AH + 4)
  F.drawGrid()

  -- pickups
  lg.setFont(fonts.small)
  for _, pk in ipairs(self.pickups) do
    if not (pk.life - pk.t < 3 and math.floor(pk.t * 8) % 2 == 0) then
      local info = PICKUPS[pk.kind]
      local c = info.color
      local label = info.label
      if pk.kind == "special" then c = P.SPECIALS[pk.sp].color; label = P.SPECIALS[pk.sp].letter end
      lg.setColor(c)
      lg.setLineWidth(2.5)
      lg.polygon("line", U.poly(pk.x, pk.y, 15 + math.sin(pk.t * 6) * 1.5, 6, pk.t))
      lg.printf(label, pk.x - 30, pk.y - 9, 60, "center")
    end
  end

  -- enemies
  for _, e in ipairs(self.enemies) do
    if not e.dead then
      if e.spawnT > 0 then
        local k = 1 - e.spawnT / 0.7
        lg.setColor(e.color[1], e.color[2], e.color[3], k)
        lg.setLineWidth(2)
        lg.circle("line", e.x, e.y, e.r * (1 + (1 - k) * 3))
        lg.circle("fill", e.x, e.y, 2 + 2 * k)
      else
        e.def.draw(e)
      end
    end
  end

  -- bullets
  lg.setBlendMode("add")
  for _, b in ipairs(self.pbullets) do
    local nx, ny = U.norm(b.vx, b.vy)
    local L = b.long and 30 or 14
    lg.setColor(b.color)
    lg.setLineWidth(b.r * 0.8)
    lg.line(b.x, b.y, b.x - nx * L, b.y - ny * L)
    lg.setColor(1, 1, 1, 0.8)
    lg.setLineWidth(1.5)
    lg.line(b.x, b.y, b.x - nx * L * 0.6, b.y - ny * L * 0.6)
  end
  for _, b in ipairs(self.ebullets) do
    lg.setColor(b.c[1], b.c[2], b.c[3], 0.9)
    lg.circle("fill", b.x, b.y, b.r)
    lg.setColor(1, 1, 1, 0.9)
    lg.circle("fill", b.x, b.y, b.r * 0.45)
  end
  F.drawParticles()
  lg.setBlendMode("alpha")

  for _, p in ipairs(self.players) do P.draw(p, fonts.tiny) end
  F.drawTexts(fonts.small)
  lg.setScissor()
  lg.pop()
end

function Game:drawCritters(fonts)
  lg.push()
  lg.translate(F.sx, F.sy)
  C.drawBackground(self.time)
  lg.setScissor(U.AX - 2 + F.sx, U.AY - 2 + F.sy, U.AW + 4, U.AH + 4)
  lg.setFont(fonts.small)
  for _, pk in ipairs(self.pickups) do
    if not (pk.life - pk.t < 3 and math.floor(pk.t * 8) % 2 == 0) then
      local info = PICKUPS[pk.kind]
      local c, label = info.color, info.label
      if pk.kind == "special" then c = P.SPECIALS[pk.sp].color; label = P.SPECIALS[pk.sp].letter end
      C.drawPickup(pk, info, label, c, fonts.small)
    end
  end
  -- draw back to front so characters lower on screen overlap the ones behind them
  local list = {}
  for _, e in ipairs(self.enemies) do if not e.dead then list[#list + 1] = e end end
  for _, p in ipairs(self.players) do if p.alive then list[#list + 1] = p end end
  table.sort(list, function(a, b) return a.y < b.y end)
  for _, o in ipairs(list) do
    if o.slot then
      C.drawPlayer(o, fonts.tiny, P)
    elseif o.spawnT > 0 then
      C.drawSpawn(o, 1 - o.spawnT / 0.7)
    else
      C.drawEnemy(o)
    end
  end
  for _, b in ipairs(self.pbullets) do C.drawPlayerBullet(b) end
  for _, b in ipairs(self.ebullets) do C.drawEnemyBullet(b) end
  C.drawParticles(F)
  F.drawTexts(fonts.small)
  lg.setScissor()
  lg.pop()
end

return Game
