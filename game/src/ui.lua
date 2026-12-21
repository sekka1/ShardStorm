-- Screens and overlays: lobby, HUD, boss bar, banners and menus.
local U = require "src.util"
local P = require "src.player"
local L = require "src.levels"
local Save = require "src.save"
local Th = require "src.theme"
local C = require "src.critters"
local lg = love.graphics
local UI = {}

function UI.fonts()
  return {
    tiny = lg.newFont(14), small = lg.newFont(18), med = lg.newFont(26),
    big = lg.newFont(46), huge = lg.newFont(110),
  }
end

local function glowText(font, text, x, y, w, align, c)
  lg.setFont(font)
  lg.setColor(c[1], c[2], c[3], 0.25)
  for dx = -2, 2, 2 do for dy = -2, 2, 2 do lg.printf(text, x + dx, y + dy, w, align) end end
  lg.setColor(c)
  lg.printf(text, x, y, w, align)
end
UI.glowText = glowText

-- lobby ------------------------------------------------------------------------
function UI.drawLobby(lobby, fonts, t)
  local W = U.W
  local crit = Th.critters()
  glowText(fonts.huge, "SHARDSTORM", 0, 70, W, "center", crit and { 1, 0.85, 0.55, 1 } or { 0.45, 0.85, 1, 1 })
  lg.setFont(fonts.med)
  lg.setColor(crit and 1 or 0.8, crit and 0.92 or 0.8, crit and 0.8 or 1, 0.85)
  lg.printf(crit and "storybook critters  ·  1 to 4 players" or "neon arena shooter  ·  1 to 4 players", 0, 200, W, "center")

  for i = 1, 4 do
    local x = 130 + (i - 1) * 350
    local y = 280
    local slot = lobby.slots[i]
    local c = P.COLORS[i]
    if crit then
      lg.setColor(0.1, 0.07, 0.09, 0.72)
      lg.rectangle("fill", x, y, 300, 300, 10)
    end
    lg.setLineWidth(2)
    lg.setColor(c[1], c[2], c[3], slot and 0.9 or 0.25)
    lg.rectangle("line", x, y, 300, 300, 10)
    glowText(fonts.big, "P" .. i, x, y + 18, 300, "center", slot and c or { c[1], c[2], c[3], 0.35 })
    if slot and crit then
      local wx = math.sin(t * 0.8 + i) * 30
      C.drawHero(i, x + 150 + wx, y + 150, math.cos(t * 0.8 + i), 0.2, t + i, 60, 1, 2.3)
      lg.setFont(fonts.small)
      lg.setColor(c)
      lg.printf(Th.heroes[i], x, y + 200, 300, "center")
    elseif slot then
      lg.setColor(c)
      lg.setLineWidth(3)
      lg.polygon("line", U.shape(x + 150, y + 150, t * 1.5 + i, 36, P.SHIP))
      lg.setColor(0.55, 0.9, 1, 0.6)
      for k = 0, 3 do
        local a0 = t + k * math.pi / 2 + 0.2
        lg.arc("line", "open", x + 150, y + 150, 62, a0, a0 + math.pi / 2 - 0.4, 12)
      end
      lg.setFont(fonts.small)
      lg.setColor(1, 1, 1, 0.9)
      lg.printf(slot.label, x, y + 232, 300, "center")
      lg.setColor(1, 1, 1, 0.45)
      lg.setFont(fonts.tiny)
      lg.printf(slot.kind == "kb" and "Esc to leave" or "B to leave", x, y + 262, 300, "center")
    else
      lg.setFont(fonts.small)
      lg.setColor(1, 1, 1, 0.45 + 0.25 * math.sin(t * 3 + i))
      lg.printf("Press A on a controller\nor ENTER for keyboard\n+ mouse to join", x + 10, y + 125, 280, "center")
    end
  end

  local n = 0
  for i = 1, 4 do if lobby.slots[i] then n = n + 1 end end
  lg.setFont(fonts.med)
  local lvl = lobby.startLevel
  local rows = {
    "Start at level   <  " .. lvl .. "  ·  " .. Th.levelName(L.get(lvl)) .. "  >",
    "Theme   <  " .. Th.label[Th.current] .. "  >",
  }
  for r, text in ipairs(rows) do
    local y = 598 + (r - 1) * 40
    local on = (lobby.row or 1) == r
    if on then
      lg.setColor(crit and 1 or 0.45, crit and 0.85 or 0.85, crit and 0.5 or 1, 0.16)
      lg.rectangle("fill", W / 2 - 360, y - 5, 720, 36, 8)
    end
    lg.setColor(1, 1, 1, on and 1 or 0.6)
    lg.printf(text, 0, y, W, "center")
  end
  lg.setFont(fonts.tiny)
  lg.setColor(1, 1, 1, 0.55)
  lg.printf("Up / down to choose a row, left / right to change it (best level reached: " .. Save.data.best .. ")", 0, 680, W, "center")
  lg.setFont(fonts.med)
  if n > 0 then
    lg.setColor(0.5, 1, 0.7, 0.7 + 0.3 * math.sin(t * 4))
    lg.printf("Press START or ENTER to play", 0, 708, W, "center")
  else
    lg.setColor(1, 1, 1, 0.6)
    lg.printf("Join with any controller or the keyboard", 0, 708, W, "center")
  end
  lg.setFont(fonts.tiny)
  lg.setColor(0.75, 0.8, 1, 0.65)
  lg.printf("Controller: left stick move · right stick aim and fire (or RT) · LB / RB / LT nova bomb · START pause", 0, 760, W, "center")
  lg.printf("Keyboard + mouse: WASD move · mouse aim · left click fire (or arrow keys to aim and fire) · Space or right click nova · Esc pause", 0, 782, W, "center")
  lg.printf("F11 fullscreen · M music on/off · Best team score " .. Save.data.hi, 0, 804, W, "center")
  if crit then
    lg.printf("In this theme the heroes walk and throw things. Bubble shields soak hits: each hit pops one segment. Pick up + and S to repair. With no bubble left, the next hit knocks your hero out.", 0, 840, W, "center")
  else
    lg.printf("Shields soak hits: each hit wears one segment away. Pick up + and S cells to repair. When a ship's shield is gone, the next hit destroys it.", 0, 840, W, "center")
  end
end

-- HUD --------------------------------------------------------------------------
local function pips(x, y, n, max, w, h, gap, on, off)
  for i = 1, max do
    lg.setColor(i <= n and on or off)
    lg.rectangle("fill", x + (i - 1) * (w + gap), y, w, h, 2)
  end
end

function UI.drawHUD(g, fonts)
  for i = 1, 4 do
    local p = g.players[i]
    local x = 14 + (i - 1) * 396
    local c = P.COLORS[i]
    if p then
      local a = (p.alive or not p.out) and 1 or 0.35
      lg.setFont(fonts.med)
      lg.setColor(c[1], c[2], c[3], a)
      lg.print("P" .. i, x, 6)
      lg.setColor(1, 1, 1, a)
      lg.printf(tostring(p.score), x + 40, 6, 200, "left")
      lg.setFont(fonts.small)
      lg.setColor(c[1], c[2], c[3], a)
      lg.print("x" .. p.mult, x + 200, 10)
      -- lives
      for k = 1, math.min(5, p.lives) do
        if Th.critters() then
          C.heart(x + 268 + (k - 1) * 20, 20, 7, c, a)
        else
          lg.setLineWidth(1.5)
          lg.polygon("line", U.shape(x + 268 + (k - 1) * 20, 22, -math.pi / 2, 8, P.SHIP))
        end
      end
      -- shield
      lg.setFont(fonts.tiny)
      lg.setColor(0.6, 0.9, 1, a * 0.8)
      lg.print("SHIELD", x, 42)
      local on = p.shield <= 1 and { 1, 0.35, 0.35, a } or { 0.45, 0.9, 1, a }
      pips(x + 56, 45, p.shield, P.MAX_SHIELD, 20, 10, 3, on, { 1, 1, 1, 0.12 * a })
      lg.setColor(1, 0.85, 0.3, a * 0.8)
      lg.print("PWR", x + 156, 42)
      pips(x + 188, 45, p.wlevel, P.MAX_LEVEL, 10, 10, 2, { 1, 0.85, 0.3, a }, { 1, 1, 1, 0.12 * a })
      lg.setColor(1, 0.45, 0.3, a)
      for k = 1, p.bombs do lg.circle("fill", x + 260 + (k - 1) * 14, 50, 5) end
      if p.special then
        local s = P.SPECIALS[p.special]
        lg.setColor(s.color)
        lg.print(s.name, x + 306, 42)
        lg.rectangle("fill", x + 306, 60, 70 * p.specialT / P.SPECIAL_TIME, 3)
      end
      if not p.alive then
        lg.setFont(fonts.tiny)
        lg.setColor(1, 0.4, 0.4, 0.9)
        lg.print(p.out and "OUT · next level" or "RESPAWNING", x + 250, 6)
      end
    else
      lg.setFont(fonts.small)
      lg.setColor(c[1], c[2], c[3], 0.2)
      lg.print("P" .. i .. "  ·  press START to drop in", x, 18)
    end
  end
  -- level label
  lg.setFont(fonts.tiny)
  local t = g.def and (("LEVEL %d  ·  %s"):format(g.level, Th.levelName(g.def))) or ""
  lg.setColor(1, 1, 1, 0.45)
  lg.printf(t, 0, U.AY + U.AH + 4, U.W, "center")
  -- boss bar
  local b = g.boss
  if b and not b.dead and b.t > 0 then
    local hp, max = math.max(0, b.hp), b.maxhp
    if b.parts then
      for _, q in ipairs(b.parts) do hp = hp + math.max(0, q.hp); max = max + q.maxhp end
    end
    local w = 760
    local x = (U.W - w) / 2
    local y = U.AY + 14
    lg.setColor(1, 1, 1, 0.12)
    lg.rectangle("fill", x, y + 22, w, 10, 3)
    lg.setColor(b.color)
    lg.rectangle("fill", x, y + 22, w * hp / max, 10, 3)
    lg.setFont(fonts.small)
    lg.printf(Th.enemyName(b.kind, b.def), x, y, w, "center")
  end
end

function UI.drawBanner(g, fonts)
  local b = g.ban
  if b then
    local a = math.min(1, b.t * 4, (b.dur - b.t) * 2)
    local c = b.color
    glowText(fonts.big, b.text, 0, 330, U.W, "center", { c[1], c[2], c[3], a })
    if b.sub then
      lg.setFont(fonts.med)
      lg.setColor(1, 1, 1, a * 0.8)
      lg.printf(b.sub, 0, 395, U.W, "center")
    end
  end
  local tp = g.tipMsg
  if tp then
    local a = math.min(1, tp.t * 3, (4.5 - tp.t) * 2)
    lg.setFont(fonts.small)
    lg.setColor(0, 0, 0, 0.5 * a)
    local w = fonts.small:getWidth(tp.text) + 40
    lg.rectangle("fill", (U.W - w) / 2, U.AY + U.AH - 52, w, 34, 8)
    lg.setColor(1, 0.95, 0.6, a)
    lg.printf(tp.text, 0, U.AY + U.AH - 45, U.W, "center")
  end
end

-- menus ------------------------------------------------------------------------
function UI.drawMenu(fonts, title, sub, items, sel, color, foot)
  lg.setColor(0, 0, 0, 0.6)
  lg.rectangle("fill", 0, 0, U.W, U.H)
  glowText(fonts.big, title, 0, 230, U.W, "center", color or { 1, 1, 1, 1 })
  if sub then
    lg.setFont(fonts.med)
    lg.setColor(1, 1, 1, 0.8)
    lg.printf(sub, 0, 300, U.W, "center")
  end
  lg.setFont(fonts.med)
  for i, it in ipairs(items) do
    local y = 390 + (i - 1) * 58
    if i == sel then
      lg.setColor(0.45, 0.85, 1, 0.18)
      lg.rectangle("fill", U.W / 2 - 330, y - 10, 660, 48, 8)
      lg.setColor(0.6, 0.95, 1, 1)
      lg.setLineWidth(2)
      lg.rectangle("line", U.W / 2 - 330, y - 10, 660, 48, 8)
      lg.printf(">  " .. it .. "  <", 0, y, U.W, "center")
    else
      lg.setColor(1, 1, 1, 0.65)
      lg.printf(it, 0, y, U.W, "center")
    end
  end
  if foot then
    lg.setFont(fonts.small)
    lg.setColor(1, 1, 1, 0.55)
    lg.printf(foot, 0, 390 + #items * 58 + 30, U.W, "center")
  end
end

return UI
