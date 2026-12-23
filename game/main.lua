-- Shardstorm: original 1-4 player neon arena shooter.
local U = require "src.util"
local I = require "src.input"
local A = require "src.audio"
local F = require "src.fx"
local UI = require "src.ui"
local P = require "src.player"
local Game = require "src.game"
local Save = require "src.save"
local Bot = require "src.bot"
local Th = require "src.theme"
local C = require "src.critters"
local lg = love.graphics

local state = "lobby"
local lobby = { slots = {}, startLevel = 1, row = 1 }
local game, paused, pauseSel = nil, false, 1
local fonts
local clock = 0
local STEP = 1 / 60
local acc = 0
local mode = "play"
local Shots, Test

-- Switch the look of the game; the rules don't change.
local function applyTheme(name)
  Th.set(name)
  F.glowAmt = Th.critters() and 0.18 or 1
  A.setTheme(name)
end
_G.applyTheme = applyTheme

local function hasArg(args, a) for _, v in ipairs(args) do if v == a then return true end end return false end

function love.load(args)
  args = args or {}
  lg.setDefaultFilter("linear", "linear")
  lg.setLineStyle("smooth")
  fonts = UI.fonts()
  if hasArg(args, "--shots") then mode = "shots" elseif hasArg(args, "--selftest") then mode = "test" end
  if mode ~= "play" then Save.enabled = false end
  Save.read()
  applyTheme(Save.data.theme == 2 and "critters" or "neon")
  A.init()
  F.initGlow()
  F.initGrid()
  love.mouse.setVisible(true)
  if mode == "shots" then
    love.window.setMode(1600, 900, { resizable = false, vsync = 0 })
    Shots = require("src.shots")
    Shots.start({ setState = function(s, g, l) state, game, lobby = s, g, l or lobby end, fonts = fonts })
  elseif mode == "test" then
    Test = require("src.selftest")
    local ok = Test.run({ draw = function(g) state, game = "game", g; love.draw() end })
    love.event.quit(ok and 0 or 1)
  else
    A.startMusic()
  end
end

-- lobby ------------------------------------------------------------------------
local function joinedPad(j)
  for i = 1, 4 do
    local s = lobby.slots[i]
    if s and s.kind == "pad" and s.joy == j then return i end
  end
end
local function joinedKb()
  for i = 1, 4 do if lobby.slots[i] and lobby.slots[i].kind == "kb" then return i end end
end
local function freeSlot() for i = 1, 4 do if not lobby.slots[i] then return i end end end

local function startGame()
  local devs = {}
  for i = 1, 4 do if lobby.slots[i] then devs[#devs + 1] = lobby.slots[i] end end
  if #devs == 0 then return end
  game = Game.new(devs, { level = lobby.startLevel })
  state, paused = "game", false
  I.mouseAim = false
end

local function padLabel(j)
  local n = j:getName() or "Controller"
  if #n > 26 then n = n:sub(1, 26) end
  return n
end

local function updateLobby()
  local m = I.menu()
  for _, j in ipairs(love.joystick.getJoysticks()) do
    if j:isGamepad() then
      local slot = joinedPad(j)
      if not slot and (I.padPressed(j, "a") or I.padPressed(j, "start")) then
        local f = freeSlot()
        if f then lobby.slots[f] = { kind = "pad", joy = j, label = padLabel(j) }; A.play("pickup", 0.6) end
      elseif slot and I.padPressed(j, "b") then
        lobby.slots[slot] = nil; A.play("menu")
      elseif slot and I.padPressed(j, "start") then
        startGame(); return
      end
    end
  end
  local kb = joinedKb()
  if not kb and (I.keys["return"] or I.keys.kpenter or I.mouse[1]) then
    local f = freeSlot()
    if f then lobby.slots[f] = { kind = "kb", label = "Keyboard + Mouse" }; A.play("pickup", 0.6) end
  elseif kb and (I.keys["return"] or I.keys.kpenter) then
    startGame(); return
  elseif kb and I.keys.escape then
    lobby.slots[kb] = nil; A.play("menu")
  elseif not kb and I.keys.escape then
    local any = false
    for i = 1, 4 do if lobby.slots[i] then any = true end end
    if not any then love.event.quit() end
  end
  if m.up or m.down then lobby.row = (lobby.row == 1) and 2 or 1; A.play("menu") end
  if m.left or m.right then
    if lobby.row == 2 then
      applyTheme(Th.next())
      Save.data.theme = Th.critters() and 2 or 1
      Save.write()
    elseif m.left then
      lobby.startLevel = math.max(1, lobby.startLevel - 1)
    else
      lobby.startLevel = math.min(Save.data.best, lobby.startLevel + 1)
    end
    A.play("menu")
  end
end

-- game -------------------------------------------------------------------------
local function dropIn()
  if #game.players >= 4 then return end
  for _, j in ipairs(love.joystick.getJoysticks()) do
    if j:isGamepad() and I.padPressed(j, "start") then
      local used = false
      for _, p in ipairs(game.players) do if p.dev.kind == "pad" and p.dev.joy == j then used = true end end
      if not used then
        local p = P.new(#game.players + 1, { kind = "pad", joy = j, label = padLabel(j) })
        p.snap = { score = 0, wlevel = 1, bombs = 2, mult = 1 }
        game.players[#game.players + 1] = p
        F.ring(p.x, p.y, p.color, 120, 0.6)
        A.play("pickup", 0.8)
        I.pads[j:getID()] = nil
        return
      end
    end
  end
  if I.keys["return"] then
    for _, p in ipairs(game.players) do if p.dev.kind == "kb" then return end end
    local p = P.new(#game.players + 1, { kind = "kb", label = "Keyboard + Mouse" })
    p.snap = { score = 0, wlevel = 1, bombs = 2, mult = 1 }
    game.players[#game.players + 1] = p
    A.play("pickup", 0.8)
  end
end

local function toLobby()
  state, game, paused = "lobby", nil, false
  lobby.startLevel = math.min(lobby.startLevel, Save.data.best)
end

local function menuNav(m, n, sel)
  if m.up then sel = (sel - 2) % n + 1; A.play("menu") end
  if m.down then sel = sel % n + 1; A.play("menu") end
  return sel
end

local function updateGame(dt)
  local m = I.menu()
  if game.state == "gameover" then
    game.menuSel = menuNav(m, 3, game.menuSel)
    if m.confirm then
      if game.menuSel == 1 then game:retry() elseif game.menuSel == 2 then game:restart() else toLobby() end
      return
    end
    game:update(dt)
    return
  elseif game.state == "victory" then
    game.menuSel = menuNav(m, 2, game.menuSel)
    if m.confirm then
      if game.menuSel == 1 then game:startLevel(game.level + 1) else toLobby() end
      return
    end
    game:update(dt)
    return
  end
  if paused then
    pauseSel = menuNav(m, 4, pauseSel)
    if m.confirm then
      if pauseSel == 1 then paused = false
      elseif pauseSel == 2 then paused = false; game:retry()
      elseif pauseSel == 3 then paused = false; game:restart()
      else toLobby() end
    elseif m.back and not m.confirm then paused = false end
    return
  end
  if I.keys.escape or I.keys.p then paused, pauseSel = true, 1; return end
  for _, p in ipairs(game.players) do
    if p.dev.kind == "pad" and I.padPressed(p.dev.joy, "start") then paused, pauseSel = true, 1; return end
  end
  dropIn()
  game:update(dt)
end

-- love callbacks ---------------------------------------------------------------
function love.update(dt)
  clock = clock + dt
  if mode == "shots" then Shots.update(); return end
  if mode == "test" then return end
  acc = math.min(acc + dt, STEP * 4)
  while acc >= STEP do
    acc = acc - STEP
    if state == "lobby" then updateLobby(); F.update(STEP) else updateGame(STEP) end
    I.endFrame()
    if state ~= "game" and state ~= "lobby" then break end
  end
end

local function drawScene()
  lg.setCanvas(F.scene)
  lg.clear(0.012, 0.012, 0.035, 1)
  lg.setColor(1, 1, 1, 1)
  if state == "lobby" then
    if Th.critters() then C.drawBackground(clock) else F.drawGrid() end
    UI.drawLobby(lobby, fonts, clock)
  elseif game then
    game:drawWorld(fonts)
    UI.drawHUD(game, fonts)
    UI.drawBanner(game, fonts)
    if game.state == "gameover" then
      UI.drawMenu(fonts, "TEAM DOWN ON LEVEL " .. game.level, "Team score " .. game:teamScore(),
        { "Respawn at level " .. game.level, "Restart from level 1", "Quit to title" }, game.menuSel,
        { 1, 0.4, 0.4, 1 }, "Respawning restores 3 lives and full shields, and puts your score back to where it was when this level began.")
    elseif game.state == "victory" then
      UI.drawMenu(fonts, "THE OVERMIND IS DOWN", "You cleared all 15 levels. Team score " .. game:teamScore(),
        { "Continue into Overdrive (level " .. (game.level + 1) .. ")", "Quit to title" }, game.menuSel, { 1, 0.85, 0.3, 1 },
        "Overdrive replays the levels with tougher, faster enemies.")
    elseif paused then
      UI.drawMenu(fonts, "PAUSED", nil, { "Resume", "Restart this level", "Restart from level 1", "Quit to title" }, pauseSel)
    end
  end
  lg.setCanvas()
end

function love.draw()
  drawScene()
  F.buildGlow()
  local ww, wh = lg.getDimensions()
  local s = math.min(ww / U.W, wh / U.H)
  local ox, oy = (ww - U.W * s) / 2, (wh - U.H * s) / 2
  lg.clear(0, 0, 0, 1)
  F.compose(ox, oy, s)
  if mode == "shots" then Shots.afterDraw() end
end

local function toVirtual(x, y)
  local ww, wh = lg.getDimensions()
  local s = math.min(ww / U.W, wh / U.H)
  local ox, oy = (ww - U.W * s) / 2, (wh - U.H * s) / 2
  return (x - ox) / s, (y - oy) / s
end

function love.keypressed(k)
  if k == "f11" or (k == "return" and (love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt"))) then
    love.window.setFullscreen(not love.window.getFullscreen(), "desktop")
    return
  end
  if k == "m" then A.toggleMusic() end
  I.keypressed(k)
end
function love.gamepadpressed(j, b) I.gamepadpressed(j, b) end
function love.mousepressed(x, y, b) I.vmx, I.vmy = toVirtual(x, y); I.mousepressed(b) end
function love.mousemoved(x, y) I.vmx, I.vmy = toVirtual(x, y); I.mousemoved() end

-- A controller that drops and reconnects gets a new id; hand it back to its player.
function love.joystickadded(j)
  if not j:isGamepad() then return end
  local list = game and game.players or {}
  for _, p in ipairs(list) do
    if p.dev.kind == "pad" and not p.dev.joy:isConnected() then p.dev.joy = j; return end
  end
  for i = 1, 4 do
    local s = lobby.slots[i]
    if s and s.kind == "pad" and not s.joy:isConnected() then s.joy = j; return end
  end
end
function love.joystickremoved(j)
  if state == "lobby" then
    for i = 1, 4 do
      local s = lobby.slots[i]
      if s and s.kind == "pad" and s.joy == j then lobby.slots[i] = nil end
    end
  end
end

function love.focus(f)
  if not f and state == "game" and game and game.state == "play" and mode == "play" then paused, pauseSel = true, 1 end
end

-- exposed for the screenshot and test scripts
_G.SHARD = { drawScene = drawScene, getState = function() return state end, Bot = Bot, Game = Game, P = P }
