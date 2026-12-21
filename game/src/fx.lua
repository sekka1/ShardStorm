-- Particles, the reactive dot field, screen shake, floating text and glow.
local U = require "src.util"
local F = { parts = {}, texts = {}, rings = {}, shakeAmt = 0, sx = 0, sy = 0, glowAmt = 1 }
local MAXP = 3500
local lg = love.graphics

-- dot field ---------------------------------------------------------------
local SP = 44
function F.initGrid()
  local g = { pts = {} }
  local cols = math.floor(U.AW / SP)
  local rows = math.floor(U.AH / SP)
  local ox = U.AX + (U.AW - (cols - 1) * SP) / 2
  local oy = U.AY + (U.AH - (rows - 1) * SP) / 2
  for r = 0, rows - 1 do
    for c = 0, cols - 1 do
      local hx = ox + c * SP + ((r % 2 == 1) and SP / 2 or 0)
      if hx < U.AX + U.AW - 4 then
        g.pts[#g.pts + 1] = { hx = hx, hy = oy + r * SP, ox = 0, oy = 0, vx = 0, vy = 0, glow = 0 }
      end
    end
  end
  F.grid = g
end

function F.shock(x, y, strength, radius)
  if not F.grid then return end
  local r2 = radius * radius
  for _, p in ipairs(F.grid.pts) do
    local dx, dy = p.hx + p.ox - x, p.hy + p.oy - y
    local d2 = dx * dx + dy * dy
    if d2 < r2 and d2 > 1 then
      local d = math.sqrt(d2)
      local f = strength * (1 - d / radius)
      p.vx = p.vx + dx / d * f
      p.vy = p.vy + dy / d * f
      p.glow = math.min(1, p.glow + f / 400)
    end
  end
end

local function updateGrid(dt)
  for _, p in ipairs(F.grid.pts) do
    p.vx = p.vx + (-p.ox * 60 - p.vx * 7) * dt
    p.vy = p.vy + (-p.oy * 60 - p.vy * 7) * dt
    p.ox = p.ox + p.vx * dt
    p.oy = p.oy + p.vy * dt
    p.glow = math.max(0, p.glow - dt * 1.2)
  end
end

F.gridTint = { 0.35, 0.45, 1.0 }
function F.drawGrid()
  local pts = {}
  local t = F.gridTint
  for _, p in ipairs(F.grid.pts) do
    local d = math.min(1, U.len(p.ox, p.oy) / 18 + p.glow)
    pts[#pts + 1] = { p.hx + p.ox, p.hy + p.oy, t[1] * (0.5 + d), t[2] * (0.5 + d), t[3] * (0.55 + d * 0.45), 0.5 + 0.5 * d }
  end
  lg.setPointSize(2.5)
  lg.points(pts)
end

-- particles ---------------------------------------------------------------
function F.spark(x, y, vx, vy, col, life, size)
  if #F.parts >= MAXP then return end
  F.parts[#F.parts + 1] = { x = x, y = y, vx = vx, vy = vy, c = col, life = life, max = life, s = size or 2 }
end

function F.burst(x, y, col, n, speed, life, size)
  for _ = 1, n do
    local a = U.rf(0, math.pi * 2)
    local s = speed * U.rf(0.25, 1)
    F.spark(x, y, math.cos(a) * s, math.sin(a) * s, col, life * U.rf(0.5, 1), size)
  end
end

function F.explode(x, y, col, scale)
  scale = scale or 1
  F.burst(x, y, col, math.floor(28 * scale), 520 * math.sqrt(scale), 0.75, 2.5)
  F.burst(x, y, { 1, 1, 1, 1 }, math.floor(8 * scale), 300, 0.35, 2)
  F.rings[#F.rings + 1] = { x = x, y = y, r = 6, max = 60 * scale, c = col, t = 0, d = 0.35 }
  F.shock(x, y, 260 * scale, 150 * math.sqrt(scale))
end

function F.ring(x, y, col, maxr, dur)
  F.rings[#F.rings + 1] = { x = x, y = y, r = 4, max = maxr, c = col, t = 0, d = dur or 0.4 }
end

function F.text(x, y, s, col, size)
  F.texts[#F.texts + 1] = { x = x, y = y, s = s, c = col or { 1, 1, 1, 1 }, t = 0, size = size or 1 }
end

function F.shake(a) F.shakeAmt = math.min(22, F.shakeAmt + a) end

function F.update(dt)
  local ps = F.parts
  local j = 1
  for i = 1, #ps do
    local p = ps[i]
    p.life = p.life - dt
    if p.life > 0 then
      p.x = p.x + p.vx * dt
      p.y = p.y + p.vy * dt
      local damp = 1 - 2.6 * dt
      p.vx = p.vx * damp
      p.vy = p.vy * damp
      if p.x < U.AX or p.x > U.AX + U.AW then p.vx = -p.vx end
      if p.y < U.AY or p.y > U.AY + U.AH then p.vy = -p.vy end
      ps[j] = p; j = j + 1
    end
  end
  for i = j, #ps do ps[i] = nil end
  for _, r in ipairs(F.rings) do
    r.t = r.t + dt
    r.dead = r.t > r.d
  end
  U.compact(F.rings)
  for _, t in ipairs(F.texts) do
    t.t = t.t + dt
    t.y = t.y - 40 * dt
    t.dead = t.t > 1.0
  end
  U.compact(F.texts)
  if F.grid then updateGrid(dt) end
  F.shakeAmt = math.max(0, F.shakeAmt - dt * 40)
  F.sx = U.rf(-1, 1) * F.shakeAmt
  F.sy = U.rf(-1, 1) * F.shakeAmt
end

function F.clear()
  F.parts, F.texts, F.rings = {}, {}, {}
end

function F.drawParticles()
  lg.setLineWidth(2)
  for _, p in ipairs(F.parts) do
    local a = p.life / p.max
    lg.setColor(p.c[1], p.c[2], p.c[3], a)
    lg.setLineWidth(p.s)
    lg.line(p.x, p.y, p.x - p.vx * 0.03, p.y - p.vy * 0.03)
  end
  for _, r in ipairs(F.rings) do
    local k = r.t / r.d
    lg.setColor(r.c[1], r.c[2], r.c[3], 1 - k)
    lg.setLineWidth(3 * (1 - k) + 1)
    lg.circle("line", r.x, r.y, r.r + (r.max - r.r) * k)
  end
end

function F.drawTexts(font)
  lg.setFont(font)
  for _, t in ipairs(F.texts) do
    lg.setColor(t.c[1], t.c[2], t.c[3], 1 - t.t)
    lg.printf(t.s, t.x - 100, t.y, 200, "center")
  end
end

-- glow (bloom) ------------------------------------------------------------
local blurSrc = [[
extern vec2 dir;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
  vec4 s = Texel(tex, tc) * 0.227027;
  s += Texel(tex, tc + dir * 1.3846153846) * 0.3162162162;
  s += Texel(tex, tc - dir * 1.3846153846) * 0.3162162162;
  s += Texel(tex, tc + dir * 3.2307692308) * 0.0702702703;
  s += Texel(tex, tc - dir * 3.2307692308) * 0.0702702703;
  return s * color;
}]]

function F.initGlow()
  F.scene = lg.newCanvas(U.W, U.H)
  F.halfA = lg.newCanvas(U.W / 2, U.H / 2)
  F.halfB = lg.newCanvas(U.W / 2, U.H / 2)
  F.qA = lg.newCanvas(U.W / 4, U.H / 4)
  F.qB = lg.newCanvas(U.W / 4, U.H / 4)
  local ok, sh = pcall(lg.newShader, blurSrc)
  F.blur = ok and sh or nil
  F.glowOn = F.blur ~= nil
end

local function blurPass(src, dst, dx, dy)
  lg.setCanvas(dst)
  lg.clear(0, 0, 0, 0)
  F.blur:send("dir", { dx / src:getWidth(), dy / src:getHeight() })
  lg.setShader(F.blur)
  lg.draw(src)
  lg.setShader()
end

-- Builds the glow canvases from F.scene. Returns nothing; F.compose draws them.
function F.buildGlow()
  if not F.glowOn then return end
  lg.push("all")
  lg.origin()
  lg.setBlendMode("alpha", "premultiplied")
  lg.setColor(1, 1, 1, 1)
  lg.setCanvas(F.halfA); lg.clear(0, 0, 0, 0); lg.draw(F.scene, 0, 0, 0, 0.5, 0.5)
  blurPass(F.halfA, F.halfB, 1, 0)
  blurPass(F.halfB, F.halfA, 0, 1)
  lg.setCanvas(F.qA); lg.clear(0, 0, 0, 0); lg.draw(F.halfA, 0, 0, 0, 0.5, 0.5)
  for _ = 1, 2 do
    blurPass(F.qA, F.qB, 1.5, 0)
    blurPass(F.qB, F.qA, 0, 1.5)
  end
  lg.pop()
end

function F.compose(x, y, s)
  lg.setColor(1, 1, 1, 1)
  lg.setBlendMode("alpha", "premultiplied")
  lg.draw(F.scene, x, y, 0, s, s)
  if F.glowOn and F.glowAmt > 0 then
    local g = F.glowAmt
    lg.setBlendMode("add", "premultiplied")
    lg.setColor(0.9 * g, 0.9 * g, 0.9 * g, 0.9 * g)
    lg.draw(F.halfA, x, y, 0, s * 2, s * 2)
    lg.setColor(g, g, g, g)
    lg.draw(F.qA, x, y, 0, s * 4, s * 4)
    lg.draw(F.qA, x, y, 0, s * 4, s * 4)
  end
  lg.setBlendMode("alpha")
end

return F
