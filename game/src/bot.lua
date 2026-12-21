-- Simple computer pilots, used for the attract demo, screenshots and automated tests.
local U = require "src.util"
local Bot = {}
Bot.__index = Bot

function Bot.new(G, slot)
  return setmetatable({ G = G, slot = slot, phase = slot * 1.7 }, Bot)
end

function Bot:read(s)
  local G = self.G
  local r = { mx = 0, my = 0, ax = nil, ay = nil, fire = false, bomb = false }
  if not s or not s.alive then return r end
  local mx, my = 0, 0
  local close = 0
  local best, bd = nil, 1e18
  for _, e in ipairs(G.enemies) do
    if not e.dead and e.spawnT <= 0 then
      local dx, dy = s.x - e.x, s.y - e.y
      local d2 = dx * dx + dy * dy
      local rad = 230 + e.r * 3
      if d2 < rad * rad and d2 > 1 then
        local d = math.sqrt(d2)
        local f = (rad - d) / rad
        mx, my = mx + dx / d * f * 2.2, my + dy / d * f * 2.2
        if d < 150 then close = close + 1 end
      end
      if not e.ghost and not (e.immune and not e.parts) and d2 < bd then best, bd = e, d2 end
      if e.laserLive then
        for _, l in ipairs(e.lasers) do
          local d2l = U.segDist2(s.x, s.y, l[1], l[2], l[3], l[4])
          if d2l < 120 * 120 then
            local ex, ey = l[3] - l[1], l[4] - l[2]
            local nx, ny = U.norm(-ey, ex)
            local side = (s.x - l[1]) * nx + (s.y - l[2]) * ny > 0 and 1 or -1
            mx, my = mx + nx * side * 3, my + ny * side * 3
          end
        end
      end
    end
  end
  for _, b in ipairs(G.ebullets) do
    local dx, dy = s.x - b.x, s.y - b.y
    local d2 = dx * dx + dy * dy
    if d2 < 140 * 140 and d2 > 1 then
      local d = math.sqrt(d2)
      mx, my = mx + dx / d * (140 - d) / 140 * 3, my + dy / d * (140 - d) / 140 * 3
    end
  end
  -- pickups, arena centre and a slow personal drift keep bots spread out
  local pk, pd = nil, 500 * 500
  for _, p in ipairs(G.pickups) do
    local d2 = U.dist2(s.x, s.y, p.x, p.y)
    if d2 < pd then pk, pd = p, d2 end
  end
  if pk then
    local nx, ny = U.norm(pk.x - s.x, pk.y - s.y)
    mx, my = mx + nx * 0.9, my + ny * 0.9
  end
  local t = G.time * 0.35 + self.phase
  local hx = U.AX + U.AW / 2 + math.cos(t) * U.AW * 0.3
  local hy = U.AY + U.AH / 2 + math.sin(t * 1.3) * U.AH * 0.28
  local nx, ny, d = U.norm(hx - s.x, hy - s.y)
  mx, my = mx + nx * math.min(1, d / 200) * 0.7, my + ny * math.min(1, d / 200) * 0.7
  local m = 60
  if s.x < U.AX + m then mx = mx + 2 end
  if s.x > U.AX + U.AW - m then mx = mx - 2 end
  if s.y < U.AY + m then my = my + 2 end
  if s.y > U.AY + U.AH - m then my = my - 2 end
  local l = U.len(mx, my)
  if l > 1 then mx, my = mx / l, my / l end
  r.mx, r.my = mx, my
  if best then
    local lead = math.sqrt(bd) / 1150
    local tx, ty = best.x + best.vx * lead, best.y + best.vy * lead
    r.ax, r.ay = U.norm(tx - s.x, ty - s.y)
    r.fire = true
    if self.lazy then r.fire = (G.time * 1.1 + self.phase) % 1 < 0.4 end
  end
  if close >= 6 and s.shield <= 1 and s.bombs > 0 and not G.noBotBombs then r.bomb = true end
  return r
end

return Bot
