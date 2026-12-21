local U = {}

U.W, U.H = 1600, 900                 -- virtual screen
U.AX, U.AY, U.AW, U.AH = 30, 78, 1540, 800   -- arena rectangle
U.rng = love.math.newRandomGenerator(os.time())

function U.seed(s) U.rng:setSeed(s) end
function U.rf(a, b) return a + (b - a) * U.rng:random() end
function U.ri(a, b) return U.rng:random(a, b) end
function U.chance(p) return U.rng:random() < p end
function U.pick(t) return t[U.rng:random(1, #t)] end

function U.clamp(v, a, b) if v < a then return a elseif v > b then return b end return v end
function U.lerp(a, b, t) return a + (b - a) * t end
function U.len(x, y) return math.sqrt(x * x + y * y) end
function U.norm(x, y)
  local l = math.sqrt(x * x + y * y)
  if l < 1e-6 then return 0, 0, 0 end
  return x / l, y / l, l
end
function U.dist(ax, ay, bx, by) local dx, dy = bx - ax, by - ay return math.sqrt(dx * dx + dy * dy) end
function U.dist2(ax, ay, bx, by) local dx, dy = bx - ax, by - ay return dx * dx + dy * dy end

-- squared distance from point p to segment a-b
function U.segDist2(px, py, ax, ay, bx, by)
  local dx, dy = bx - ax, by - ay
  local l2 = dx * dx + dy * dy
  local t = 0
  if l2 > 0 then t = U.clamp(((px - ax) * dx + (py - ay) * dy) / l2, 0, 1) end
  local cx, cy = ax + dx * t, ay + dy * t
  return U.dist2(px, py, cx, cy)
end

function U.weighted(tbl)
  local total = 0
  for _, w in pairs(tbl) do total = total + w end
  local r = U.rng:random() * total
  -- stable order so seeded runs repeat
  local keys = {}
  for k in pairs(tbl) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    r = r - tbl[k]
    if r <= 0 then return k end
  end
  return keys[#keys]
end

-- regular polygon vertex list
function U.poly(x, y, r, n, rot)
  local pts = {}
  for i = 0, n - 1 do
    local a = rot + i * math.pi * 2 / n
    pts[#pts + 1] = x + math.cos(a) * r
    pts[#pts + 1] = y + math.sin(a) * r
  end
  return pts
end

-- transform a local point list (facing +x) to world
function U.shape(x, y, ang, s, list)
  local c, sn = math.cos(ang), math.sin(ang)
  local out = {}
  for i = 1, #list, 2 do
    local lx, ly = list[i] * s, list[i + 1] * s
    out[#out + 1] = x + lx * c - ly * sn
    out[#out + 1] = y + lx * sn + ly * c
  end
  return out
end

function U.inArena(x, y, m)
  m = m or 0
  return x >= U.AX + m and x <= U.AX + U.AW - m and y >= U.AY + m and y <= U.AY + U.AH - m
end

function U.compact(list)
  local j = 1
  for i = 1, #list do
    local v = list[i]
    if not v.dead then list[j] = v; j = j + 1 end
  end
  for i = j, #list do list[i] = nil end
end

function U.hex(h, a)
  local r = tonumber(h:sub(2, 3), 16) / 255
  local g = tonumber(h:sub(4, 5), 16) / 255
  local b = tonumber(h:sub(6, 7), 16) / 255
  return { r, g, b, a or 1 }
end

return U
