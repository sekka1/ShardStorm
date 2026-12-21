-- Screenshot mode (love . --shots): plays the real game with computer pilots and saves PNGs
-- into the save folder (shardstorm/shots/). Each scene plays from level 1 up to its level,
-- finds the busiest moment, then replays the same seeded run to that moment for the picture.
local U = require "src.util"
local F = require "src.fx"
local Game = require "src.game"
local Bot = require "src.bot"
local Th = require "src.theme"
local S = {}
local scenes, idx, phase, ctx = {}, 1, "setup", nil
local DT = 1 / 60

local function newRun(np, seed)
  U.seed(seed)
  F.clear()
  local devs = {}
  for i = 1, np do devs[i] = { kind = "bot" } end
  local g = Game.new(devs, { level = 1, godmode = true, deterministic = true })
  for i, p in ipairs(g.players) do p.dev.bot = Bot.new(g, i) end
  g.noBotBombs = true
  return g
end

-- Returns a game positioned at the highest-scoring step within `window` seconds of level `target`.
local function capture(target, np, seed, window, score)
  local function playTo(stopAt)
    local g = newRun(np, seed)
    local steps = 0
    while g.level < target and steps < 60 * 4000 do g:update(DT); steps = steps + 1 end
    for _, p in ipairs(g.players) do p.dev.bot.lazy = true end
    local best, bestStep = -1, 0
    for i = 1, math.floor(window * 60) do
      if stopAt and i > stopAt then break end
      g:update(DT)
      if not stopAt and g.level == target then
        local s = score(g)
        if s > best then best, bestStep = s, i end
      end
    end
    return g, bestStep, best
  end
  local _, step, best = playTo(nil)
  print(("  busiest moment at %.1fs (score %d)"):format(step / 60, best))
  return (playTo(step))
end

local function crowd(g)
  local n = 0
  for _, e in ipairs(g.enemies) do
    if e.spawnT <= 0 and e.t > 1.2 then
      n = n + ((e.kind == "mine" or e.kind == "wraith" or e.kind == "sower") and 2 or 1)
    end
  end
  return n + #g.ebullets * 0.5
end

local function bossFight(minT, extra)
  return function(g)
    if not g.boss or g.boss.dead or g.boss.t < minT then return -1 end
    return crowd(g) + (extra and extra(g) or 0)
  end
end

local base = {
  { name = "01_title_lobby", setup = function()
    F.clear()
    F.initGrid()
    ctx.setState("lobby", nil, { startLevel = 1, slots = {
      { kind = "pad", label = "Xbox Wireless Controller" }, { kind = "pad", label = "Xbox Wireless Controller" },
      { kind = "pad", label = "Xbox Wireless Controller" }, { kind = "kb", label = "Keyboard + Mouse" } } })
  end },
  { name = "02_level3_four_players", setup = function()
    local g = capture(3, 4, 11, 40, crowd)
    g.players[2].shield = 2
    g.players[3].shield = 1
    ctx.setState("game", g)
  end },
  { name = "03_level7_minefield", setup = function()
    local g = capture(7, 4, 21, 45, crowd)
    g.players[2].shield = 3
    g.players[1].special, g.players[1].specialT = "lance", 9
    ctx.setState("game", g)
  end },
  { name = "04_boss_lattice", setup = function()
    local g = capture(5, 4, 31, 30, bossFight(5))
    g.players[1].shield = 2
    ctx.setState("game", g)
  end },
  { name = "05_boss_brood_mother", setup = function()
    local g = capture(10, 3, 41, 40, bossFight(8))
    g.players[2].shield = 1
    ctx.setState("game", g)
  end },
  { name = "06_boss_overmind", setup = function()
    local g = capture(15, 4, 51, 45, bossFight(8, function(g) return g.boss.lst == "on" and 40 or 0 end))
    g.players[3].shield = 2
    ctx.setState("game", g)
  end },
  { name = "07_game_over_respawn_choice", setup = function()
    local g = capture(9, 3, 61, 30, crowd)
    for _, p in ipairs(g.players) do p.alive, p.out, p.lives = false, true, 0 end
    g.state, g.menuSel = "gameover", 1
    g.ban, g.tipMsg = nil, nil
    ctx.setState("game", g)
  end },
}

-- every scene is shot in both themes: 01-07 in Neon Geometry, 11-17 in Storybook Critters
scenes = {}
for _, theme in ipairs({ "neon", "critters" }) do
  for i, sc in ipairs(base) do
    local name = theme == "neon" and sc.name or ("1" .. sc.name:sub(2, 2) .. "_critters" .. sc.name:sub(3))
    scenes[#scenes + 1] = { name = name, setup = function() _G.applyTheme(theme); sc.setup() end }
  end
end

function S.start(c)
  ctx = c
  love.filesystem.createDirectory("shots")
end

function S.update()
  if phase == "setup" then
    local sc = scenes[idx]
    if not sc then love.event.quit(0); return end
    print("scene " .. sc.name)
    sc.setup()
    phase = "draw"
  elseif phase == "next" then
    idx = idx + 1
    phase = "setup"
  end
end

function S.afterDraw()
  if phase == "draw" then
    local name = "shots/" .. scenes[idx].name .. ".png"
    love.graphics.captureScreenshot(function(img) img:encode("png", name) end)
    phase = "next"
  end
end

return S
