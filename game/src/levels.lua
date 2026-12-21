-- Level list and wave generation. Levels 5, 10 and 15 are boss fights.
-- After level 15 the campaign loops into Overdrive: same layouts, tougher enemies.
local U = require "src.util"
local L = {}

L.CAMPAIGN = 15
L.defs = {
  { name = "FIRST LIGHT", pool = { mote = 6, darter = 2 }, waves = 8, gap = 3.6 },
  { name = "SWARM SIGNAL", pool = { mote = 3, darter = 3, swarmling = 3 }, waves = 9, gap = 3.4 },
  { name = "FRACTURE", pool = { mote = 2, darter = 2, splitter = 3, orbiter = 3, swarmling = 1 }, waves = 10, gap = 3.3 },
  { name = "CROSSFIRE", pool = { weaver = 3, spitter = 2, splitter = 2, orbiter = 2, mote = 2 }, waves = 11, gap = 3.2 },
  { name = "THE LATTICE", boss = "lattice", pool = { mote = 3, darter = 2, swarmling = 2 }, waves = 99, gap = 7 },
  { name = "HEAVY METAL", pool = { bulwark = 2, tether = 3, darter = 2, weaver = 2, swarmling = 2 }, waves = 11, gap = 3.1 },
  { name = "MINEFIELD", pool = { sower = 3, wraith = 3, mote = 2, orbiter = 2, spitter = 1 }, waves = 12, gap = 3.0 },
  { name = "GHOST LIGHTS", pool = { wraith = 3, tether = 2, weaver = 2, splitter = 2, swarmling = 2 }, waves = 12, gap = 2.9 },
  { name = "PRESSURE", pool = { mote = 2, darter = 2, swarmling = 2, orbiter = 2, splitter = 2, weaver = 2,
    spitter = 2, bulwark = 1, tether = 1, sower = 1, wraith = 1 }, waves = 13, gap = 2.8 },
  { name = "THE BROOD MOTHER", boss = "brood", pool = { darter = 2, weaver = 2, orbiter = 2 }, waves = 99, gap = 8 },
  { name = "STORMFRONT", pool = { swarmling = 3, darter = 3, splitter = 2, orbiter = 2, spitter = 2, wraith = 1 },
    waves = 14, gap = 2.6, big = 1.2 },
  { name = "BLACK ICE", pool = { bulwark = 3, tether = 3, spitter = 3, sower = 2, mote = 2 }, waves = 14, gap = 2.7 },
  { name = "NEEDLE RAIN", pool = { darter = 4, weaver = 3, wraith = 3, shard = 2, orbiter = 2 }, waves = 14, gap = 2.5 },
  { name = "LAST STAND", pool = { mote = 2, darter = 2, swarmling = 2, orbiter = 2, splitter = 2, weaver = 2,
    spitter = 2, bulwark = 2, tether = 2, sower = 2, wraith = 2 }, waves = 16, gap = 2.4, big = 1.2 },
  { name = "THE OVERMIND", boss = "overmind", pool = { mote = 2, swarmling = 2, spitter = 1 }, waves = 99, gap = 9 },
}

local groupSize = {
  mote = { 5, 8 }, darter = { 3, 5 }, swarmling = { 10, 14 }, orbiter = { 4, 6 }, splitter = { 2, 4 },
  shard = { 6, 9 }, weaver = { 3, 5 }, spitter = { 2, 3 }, bulwark = { 1, 2 }, tether = { 1, 2 },
  sower = { 1, 2 }, wraith = { 2, 3 },
}
local patterns = { "edges", "corners", "ring", "random", "line" }

function L.get(n)
  local i = (n - 1) % L.CAMPAIGN + 1
  local loop = math.floor((n - 1) / L.CAMPAIGN)
  return L.defs[i], loop
end

-- Build the list of waves for level n with np players.
function L.waves(n, np)
  local def, loop = L.get(n)
  U.seed(n * 7919 + 17)
  local waves = {}
  local t = 1.5
  local count = def.boss and 0 or math.floor(def.waves * 1.25 + 0.5) + loop * 2
  local gap = def.gap * 0.85 * (0.9 ^ loop)
  local scale = 1.5 * (1 + 0.28 * (np - 1)) * (def.big or 1) * (1 + 0.15 * loop)
  for w = 1, count do
    local kind = U.weighted(def.pool)
    local g = groupSize[kind]
    local ramp = 0.7 + 0.5 * (w / count)
    local c = math.max(1, math.floor(U.ri(g[1], g[2]) * scale * ramp + 0.5))
    waves[#waves + 1] = { t = t, kind = kind, count = c, pattern = U.pick(patterns) }
    t = t + gap * U.rf(0.85, 1.15)
  end
  return waves, def, loop
end

-- Support waves for boss levels; spawned periodically while the boss lives.
function L.supportWave(def, np)
  local kind = U.weighted(def.pool)
  local g = groupSize[kind]
  local c = math.max(1, math.floor(U.ri(g[1], g[2]) * 0.6 * (1 + 0.2 * (np - 1))))
  return { kind = kind, count = c, pattern = U.pick(patterns) }
end

return L
