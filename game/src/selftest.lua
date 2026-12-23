-- Automated checks (love . --selftest). Plays every level with computer pilots and checks
-- shields, pickups, the respawn-at-this-level option and restarting from level 1.
local U = require "src.util"
local F = require "src.fx"
local Game = require "src.game"
local Bot = require "src.bot"
local P = require "src.player"
local E = require "src.enemies"
local L = require "src.levels"
local Th = require "src.theme"
local T = {}

local fails, checks = 0, 0
local function check(cond, msg)
  checks = checks + 1
  if cond then print("PASS " .. msg) else print("FAIL " .. msg); fails = fails + 1 end
end

local function botGame(level, np, god)
  U.seed(level * 3 + np)
  local devs = {}
  for i = 1, np do devs[i] = { kind = "bot" } end
  F.clear()
  local g = Game.new(devs, { level = level, godmode = god, deterministic = true })
  for i, p in ipairs(g.players) do p.dev.bot = Bot.new(g, i) end
  return g
end

function T.run(ctx)
  local t0 = os.clock()
  local seen, bosses = {}, {}
  print("Playing all " .. L.CAMPAIGN .. " levels with 4 computer pilots...")
  for lvl = 1, L.CAMPAIGN do
    -- even levels are drawn in the Storybook Critters theme, odd ones in Neon Geometry
    _G.applyTheme(lvl % 2 == 0 and "critters" or "neon")
    local g = botGame(lvl, 4, true)
    for _, p in ipairs(g.players) do p.wlevel = math.min(5, 1 + math.floor(lvl / 3)) end
    local steps, maxSteps, cleared, peak = 0, 60 * 420, false, 0
    while steps < maxSteps do
      g:update(1 / 60)
      steps = steps + 1
      for _, e in ipairs(g.enemies) do
        seen[e.kind] = true
        if e.boss then bosses[e.kind] = bosses[e.kind] or "seen" end
      end
      peak = math.max(peak, #g.enemies)
      if steps % 300 == 0 then ctx.draw(g) end
      if g.state == "clear" or g.state == "victory" then cleared = true; break end
    end
    if g.bossDead and g.boss then bosses[g.boss.kind] = "beaten" end
    check(cleared, ("level %2d %-17s cleared in %5.1fs (peak %d enemies)"):format(lvl, L.defs[lvl].name, steps / 60, peak))
  end
  for _, k in ipairs(E.order) do check(seen[k], "enemy kind appeared: " .. k) end
  for _, k in ipairs({ "lattice", "brood", "overmind" }) do check(bosses[k] == "beaten", "boss beaten: " .. k) end

  print("Storybook Critters theme...")
  for _, k in ipairs(E.order) do check(Th.names[k] ~= nil and Th.tips[k] ~= nil, "critter name and tip for " .. k) end
  for _, k in ipairs({ "lattice", "brood", "overmind", "shard", "mine" }) do check(Th.names[k] ~= nil, "critter name for " .. k) end
  for lvl = 5, 15, 5 do
    _G.applyTheme("critters")
    local gb = botGame(lvl, 4, true)
    for _ = 1, 60 * 12 do gb:update(1 / 60) end
    local ok = pcall(ctx.draw, gb)
    check(ok and gb.boss ~= nil, "critter boss level " .. lvl .. " draws (" .. Th.levelName(gb.def) .. ")")
  end
  _G.applyTheme("critters")
  local gt = botGame(3, 1, true)
  local tp = gt.players[1]
  tp.fireT = 0
  P.fire(tp, gt)
  local bt = gt.pbullets[#gt.pbullets]
  check(bt.style == "seed" and math.abs(bt.vx * bt.life - 1150 * 1.2 * math.cos(tp.ang)) < 1, "thrown seeds keep the same range as neon shots")
  _G.applyTheme("neon")

  print("Sounds...")
  local A = require "src.audio"
  for name in pairs(A.defs) do check(A.cdefs[name] ~= nil, "critter version of the " .. name .. " sound") end
  Th.set("critters"); A.theme = "critters"
  check(A.resolve("shoot") == "c_shoot" and A.resolve("explode") == "c_explode", "critter theme plays the critter sounds")
  Th.set("neon"); A.theme = "neon"
  check(A.resolve("shoot") == "shoot", "neon theme keeps the neon sounds")
  local names = {}
  for name in pairs(A.cdefs) do names[#names + 1] = name end
  table.sort(names)
  for _, name in ipairs(names) do
    local sd = A.cdefs[name]()
    local peak, n = 0, sd:getSampleCount()
    for i = 0, n - 1, 3 do peak = math.max(peak, math.abs(sd:getSample(i))) end
    check(peak > 0.05 and peak <= 1, ("critter sound %-8s %.2fs, peak %.2f"):format(name, sd:getDuration(), peak))
  end

  print("Shields and lives...")
  local g = botGame(1, 1, false)
  local p = g.players[1]
  p.inv = 0
  P.hit(p, g, 1, p.x, p.y)
  check(p.shield == 3 and p.alive, "one hit wears one shield segment (4 -> 3)")
  P.hit(p, g, 1, p.x, p.y)
  check(p.shield == 3, "no extra damage while briefly invulnerable after a hit")
  p.shield, p.inv = 0, 0
  local lives = p.lives
  P.hit(p, g, 1, p.x, p.y)
  check(not p.alive and p.lives == lives - 1, "a hit with no shield destroys the ship and costs a life")
  for _ = 1, 60 * 3 do g:update(1 / 60) end
  check(p.alive and p.shield == P.MAX_SHIELD, "ship respawns on the same level with a full shield")

  print("Pickups...")
  local g2 = botGame(2, 1, false)
  local q = g2.players[1]
  q.shield = 1
  local function take(kind)
    local pk = g2:dropPickup(q.x, q.y, kind)
    pk.vx, pk.vy = 0, 0
    g2:updatePickups(1 / 60)
    return pk
  end
  take("shield"); check(q.shield == 3, "shield cell repairs two segments")
  q.shield = 0; take("shieldfull"); check(q.shield == P.MAX_SHIELD, "full shield cell repairs all segments")
  local wl = q.wlevel; take("power"); check(q.wlevel == wl + 1, "power-up raises the gun level")
  take("special"); check(q.special ~= nil and q.specialT > 0, "special weapon pickup equips " .. tostring(q.special))
  local b = q.bombs; take("bomb"); check(q.bombs == math.min(3, b + 1), "nova pickup adds a bomb")
  local lv = q.lives; take("life"); check(q.lives == lv + 1, "1UP adds a life")
  for _, sp in ipairs(P.SPECIAL_KEYS) do
    q.special, q.specialT, q.fireT = sp, 5, 0
    local n = #g2.pbullets
    P.fire(q, g2)
    check(#g2.pbullets > n, "special weapon fires: " .. sp)
  end

  print("Respawn at the level you died on...")
  local g3 = botGame(6, 2, false)
  for _ = 1, 60 * 8 do g3:update(1 / 60) end
  for _, pl in ipairs(g3.players) do
    pl.score = pl.score + 5000
    while pl.lives > 0 do pl.alive = true; pl.inv = 0; pl.shield = 0; P.hit(pl, g3, 1) end
  end
  for _ = 1, 60 * 4 do g3:update(1 / 60) end
  check(g3.state == "gameover", "losing every life opens the game-over menu")
  g3:retry()
  local allBack = true
  for _, pl in ipairs(g3.players) do
    if not pl.alive or pl.lives ~= 3 or pl.shield ~= P.MAX_SHIELD then allBack = false end
  end
  check(g3.level == 6 and g3.state == "play", "Respawn at level 6 restarts level 6")
  check(allBack, "every player is back with 3 lives and a full shield")
  check(g3.players[1].score == g3.players[1].snap.score, "score goes back to its value when the level began")
  for _ = 1, 60 * 5 do g3:update(1 / 60) end
  check(#g3.enemies > 0, "enemies spawn again after respawning")
  g3:restart()
  check(g3.level == 1 and g3.players[1].score == 0, "Restart from level 1 resets level and score")

  print("A normal-difficulty run (ships can die)...")
  local g4 = botGame(4, 2, false)
  for _ = 1, 60 * 90 do g4:update(1 / 60); if g4.state ~= "play" then break end end
  check(true, ("level 4 with 2 pilots ran 90s without errors (state: %s)"):format(g4.state))
  ctx.draw(g4)

  print(("SELFTEST: %d checks, %d failures (%.1fs)"):format(checks, fails, os.clock() - t0))
  return fails == 0
end

return T
