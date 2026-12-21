-- All sounds and music are synthesized at startup; there are no audio files.
local A = { on = false, sfx = {}, last = {}, musicOn = true, volume = 0.8 }
local RATE = 22050
local rnd = love.math.newRandomGenerator(7)

local function gen(dur, fn)
  local n = math.floor(dur * RATE)
  local sd = love.sound.newSoundData(n, RATE, 16, 1)
  for i = 0, n - 1 do
    local t = i / RATE
    local v = fn(t, t / dur)
    if v > 1 then v = 1 elseif v < -1 then v = -1 end
    sd:setSample(i, v)
  end
  return sd
end

local function sq(ph) return (ph % 1) < 0.5 and 1 or -1 end
local function noise() return rnd:random() * 2 - 1 end
local sin, pi = math.sin, math.pi

local defs = {
  shoot = function() local ph = 0 return gen(0.07, function(t, p)
    ph = ph + (950 - 500 * p) / RATE
    return sq(ph) * (1 - p) ^ 2 * 0.18 end) end,
  hit = function() return gen(0.04, function(t, p) return noise() * (1 - p) * 0.25 end) end,
  explode = function() local lp = 0 return gen(0.45, function(t, p)
    lp = lp + (noise() - lp) * 0.35
    return (lp * 1.4 + sin(2 * pi * 90 * t) * 0.4) * (1 - p) ^ 3 end) end,
  big = function() local lp = 0 return gen(1.2, function(t, p)
    lp = lp + (noise() - lp) * 0.15
    return (lp * 1.8 + sin(2 * pi * (70 - 40 * p) * t) * 0.6) * (1 - p) ^ 2 end) end,
  pickup = function() return gen(0.22, function(t, p)
    local f = p < 0.33 and 660 or (p < 0.66 and 880 or 1320)
    return sin(2 * pi * f * t) * 0.35 * (1 - p * 0.6) end) end,
  shield = function() local ph = 0 return gen(0.3, function(t, p)
    ph = ph + (700 - 520 * p) / RATE
    return sin(2 * pi * ph) * 0.45 * (1 - p) * (0.6 + 0.4 * sin(t * 90)) end) end,
  die = function() local lp, ph = 0, 0 return gen(1.0, function(t, p)
    lp = lp + (noise() - lp) * 0.25; ph = ph + (500 - 440 * p) / RATE
    return (lp + sq(ph) * 0.3) * (1 - p) ^ 1.5 * 0.7 end) end,
  bomb = function() local lp = 0 return gen(1.4, function(t, p)
    lp = lp + (noise() - lp) * 0.08
    return (sin(2 * pi * (60 - 35 * p) * t) * 0.9 + lp * 1.5) * (1 - p) ^ 1.5 end) end,
  alarm = function() local ph = 0 return gen(1.6, function(t, p)
    local f = (math.floor(t * 5) % 2 == 0) and 440 or 330
    ph = ph + f / RATE
    return sq(ph) * 0.22 * (1 - p * 0.5) end) end,
  level = function() return gen(0.9, function(t, p)
    local notes = { 523, 659, 784, 1047 }
    local f = notes[math.min(4, math.floor(p * 5) + 1)]
    return (sin(2 * pi * f * t) + 0.3 * sin(4 * pi * f * t)) * 0.3 * (1 - p) end) end,
  spawn = function() return gen(0.16, function(t, p)
    return sin(2 * pi * (200 + 600 * p) * t) * 0.12 * (1 - p) end) end,
  throw = function() local lp = 0 return gen(0.09, function(t, p)
    lp = lp + (noise() - lp) * 0.3
    return (lp * 0.5 + sin(2 * pi * (300 + 500 * p) * t) * 0.25) * (1 - p) ^ 2 * 0.5 end) end,
  poof = function() local lp = 0 return gen(0.3, function(t, p)
    lp = lp + (noise() - lp) * 0.2
    return (lp * 0.9 + sin(2 * pi * (520 - 300 * p) * t) * 0.35) * (1 - p) ^ 2.5 end) end,
  menu = function() return gen(0.06, function(t, p) return sin(2 * pi * 880 * t) * 0.25 * (1 - p) end) end,
}

local minGap = { throw = 0.07, poof = 0.04, shoot = 0.07, hit = 0.03, explode = 0.04, spawn = 0.08, pickup = 0.05 }

local function makeMusic()
  local bpm = 124
  local beat = 60 / bpm
  local bars = 4
  local dur = beat * 4 * bars
  local roots = { 55.0, 55.0, 65.41, 49.0 }      -- A1 A1 C2 G1
  local pattern = { 1, 0, 1, 1, 0, 1, 0, 1 }     -- eighth notes
  local lp = 0
  return gen(dur, function(t)
    local b = t / beat
    local bar = math.floor(b / 4) % bars + 1
    local eighth = math.floor(b * 2)
    local et = (b * 2) % 1
    local v = 0
    -- bass
    if pattern[eighth % 8 + 1] == 1 then
      local f = roots[bar] * ((eighth % 8 == 5) and 2 or 1)
      local env = (1 - et) ^ 1.5
      v = v + (sin(2 * pi * f * t) + 0.5 * sin(4 * pi * f * t) + 0.25 * sin(6 * pi * f * t)) * 0.22 * env
    end
    -- kick on every beat
    local bt = b % 1
    local kt = bt * beat
    v = v + sin(2 * pi * (110 * math.exp(-kt * 18) + 40) * kt) * math.exp(-kt * 9) * 0.5
    -- hats on off-beats
    if et < 0.25 and eighth % 2 == 1 then
      lp = lp + (noise() - lp) * 0.9
      v = v + (noise() - lp) * (1 - et * 4) * 0.08
    end
    -- soft pad
    local pf = roots[bar] * 4
    v = v + (sin(2 * pi * pf * t) + sin(2 * pi * pf * 1.5 * t)) * 0.025
    return v
  end)
end

function A.init()
  if not love.audio then return end
  local ok = pcall(function()
    for name, fn in pairs(defs) do
      local sd = fn()
      local pool = {}
      local base = love.audio.newSource(sd, "static")
      pool[1] = base
      for i = 2, 6 do pool[i] = base:clone() end
      A.sfx[name] = { pool = pool, i = 1 }
    end
    A.music = love.audio.newSource(makeMusic(), "static")
    A.music:setLooping(true)
    A.music:setVolume(0.38)
  end)
  A.on = ok
end

function A.play(name, vol, pitch)
  if not A.on then return end
  local s = A.sfx[name]
  if not s then return end
  local now = love.timer.getTime()
  if minGap[name] and A.last[name] and now - A.last[name] < minGap[name] then return end
  A.last[name] = now
  local src = s.pool[s.i]
  s.i = s.i % #s.pool + 1
  src:stop()
  src:setVolume((vol or 1) * A.volume)
  src:setPitch(pitch or 1)
  src:play()
end

function A.startMusic()
  if A.on and A.music and A.musicOn and not A.music:isPlaying() then A.music:play() end
end

function A.toggleMusic()
  A.musicOn = not A.musicOn
  if not A.on or not A.music then return end
  if A.musicOn then A.music:play() else A.music:pause() end
end

return A
