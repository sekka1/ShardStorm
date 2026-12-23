-- All sounds and music are synthesized at startup; there are no audio files.
-- Neon Geometry uses the synth set below; Storybook Critters has its own cute set
-- (the c_ sounds) and a music-box loop. Game code always asks for the neon name.
local A = { on = false, sfx = {}, last = {}, musicOn = true, volume = 0.8, theme = "neon", tracks = {} }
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
  menu = function() return gen(0.06, function(t, p) return sin(2 * pi * 880 * t) * 0.25 * (1 - p) end) end,
}

-- Storybook Critters: soft, bouncy, bell-like versions of every sound ----------
local function bell(f, t, k)
  return (sin(2 * pi * f * t) + 0.45 * sin(2 * pi * 2.01 * f * t) + 0.2 * sin(2 * pi * 3.98 * f * t)) * math.exp(-t * (k or 6))
end
local function pluck(f, t, k)
  return (sin(2 * pi * f * t) + 0.3 * sin(4 * pi * f * t)) * math.exp(-t * (k or 14))
end

local cdefs = {
  -- a soft "fwip" as something is tossed
  shoot = function() local lp, ph = 0, 0 return gen(0.09, function(t, p)
    lp = lp + (noise() - lp) * 0.12; ph = ph + (420 + 700 * p) / RATE
    return (lp * 0.6 + sin(2 * pi * ph) * 0.22) * math.sin(pi * p) * 0.45 end) end,
  -- a little "boop" when a throw lands
  hit = function() local ph = 0 return gen(0.06, function(t, p)
    ph = ph + (950 - 380 * p) / RATE
    return sin(2 * pi * ph) * (1 - p) ^ 2 * 0.3 end) end,
  -- squeaky pop and a puff of air when a critter is knocked out
  explode = function() local lp, ph = 0, 0 return gen(0.28, function(t, p)
    lp = lp + (noise() - lp) * 0.08; ph = ph + (1500 * math.exp(-t * 25) + 260) / RATE
    return (sin(2 * pi * ph) * (1 - p) ^ 3 * 0.55 + lp * (1 - p) ^ 2 * 0.5) end) end,
  -- boss knocked out: a big poof and a falling run of chimes
  big = function() local lp = 0 return gen(1.4, function(t, p)
    lp = lp + (noise() - lp) * 0.06
    local v = lp * math.exp(-t * 4) * 0.8
    local notes = { 1568, 1319, 1047, 784, 659, 523 }
    for i, f in ipairs(notes) do
      local st = (i - 1) * 0.16
      if t > st then v = v + bell(f, t - st, 5) * 0.16 end
    end
    return v end) end,
  -- two-note sparkle chime for pickups
  pickup = function() return gen(0.45, function(t, p)
    local v = bell(1319, t, 9) * 0.25
    if t > 0.07 then v = v + bell(1976, t - 0.07, 8) * 0.25 end
    return v end) end,
  -- bubble pop when a shield segment breaks
  shield = function() local ph = 0 return gen(0.22, function(t, p)
    ph = ph + (280 + 1600 * p * p) / RATE
    local v = sin(2 * pi * ph) * math.sin(pi * math.min(1, p * 1.6)) * 0.4
    if t > 0.13 and t < 0.15 then v = v + (noise() * 0.5) end
    return v end) end,
  -- sad slide-whistle when a hero is knocked out
  die = function() local ph = 0 return gen(0.95, function(t, p)
    ph = ph + (1250 - 900 * p + sin(t * 38) * 25) / RATE
    return sin(2 * pi * ph) * 0.35 * (1 - p * 0.7) * math.min(1, t * 30) end) end,
  -- nova: a springy "boing" with sparkles
  bomb = function() local ph = 0 return gen(1.3, function(t, p)
    ph = ph + (170 + 90 * sin(t * 30) * math.exp(-t * 3)) / RATE
    local v = sin(2 * pi * ph) * math.exp(-t * 2.5) * 0.6
    for i = 0, 4 do
      local st = 0.1 + i * 0.12
      if t > st then v = v + bell(1760 + i * 220, t - st, 10) * 0.08 end
    end
    return v end) end,
  -- warning: a soft cuckoo-clock "coo-coo", twice
  alarm = function() return gen(1.4, function(t, p)
    local v = 0
    for i, st in ipairs({ 0, 0.28, 0.7, 0.98 }) do
      local f = (i % 2 == 1) and 784 or 659
      local d = t - st
      if d > 0 and d < 0.26 then v = v + (sin(2 * pi * f * d) + 0.35 * sin(4 * pi * f * d)) * math.sin(pi * d / 0.26) * 0.3 end
    end
    return v end) end,
  -- level start / clear: a music-box arpeggio
  level = function() return gen(1.1, function(t, p)
    local v = 0
    for i, f in ipairs({ 1047, 1319, 1568, 2093 }) do
      local st = (i - 1) * 0.11
      if t > st then v = v + bell(f, t - st, 5) * 0.18 end
    end
    return v end) end,
  -- a tiny squeak as a critter pops out of its burrow
  spawn = function() local ph = 0 return gen(0.1, function(t, p)
    ph = ph + (1500 + 900 * p) / RATE
    return sin(2 * pi * ph) * math.sin(pi * p) * 0.12 end) end,
  -- menu: a plucked note
  menu = function() return gen(0.15, function(t) return pluck(1175, t, 22) * 0.3 end) end,
}

-- music-box loop in a major key: bell melody, plucked bass and a soft shaker
local function makeCritterMusic()
  local bpm = 112
  local beat = 60 / bpm
  local bars = 4
  local dur = beat * 4 * bars
  local C5, D5, E5, G5, A5, C6, D6, E6 = 523.3, 587.3, 659.3, 784, 880, 1046.5, 1174.7, 1318.5
  -- eighth-note melody, 0 = rest
  local mel = {
    E5, G5, C6, 0, A5, G5, E5, 0,   D5, E5, G5, 0, E5, D5, C5, 0,
    E5, G5, A5, C6, D6, C6, A5, 0,  G5, E5, D5, E5, C5, 0, 0, 0,
  }
  local bass = { 130.8, 174.6, 196.0, 130.8 } -- C3 F3 G3 C3, one per bar
  local lp = 0
  return gen(dur, function(t)
    local b = t / beat
    local e8 = math.floor(b * 2)
    local et = (b * 2 - e8) * beat / 2
    local v = 0
    local f = mel[e8 % #mel + 1]
    if f > 0 then v = v + bell(f, et, 4.5) * 0.16 end
    -- let the previous note ring under the new one
    local pf = mel[(e8 - 1) % #mel + 1]
    if pf > 0 then v = v + bell(pf, et + beat / 2, 4.5) * 0.16 end
    local bar = math.floor(b / 4) % bars + 1
    local bt = (b % 1) * beat
    if math.floor(b) % 2 == 0 then v = v + pluck(bass[bar], bt, 6) * 0.22
    else v = v + pluck(bass[bar] * 1.5, bt, 6) * 0.14 end
    if et < 0.05 and e8 % 2 == 1 then
      lp = lp + (noise() - lp) * 0.7
      v = v + (noise() - lp) * (1 - et / 0.05) * 0.04
    end
    return v
  end)
end
A.defs, A.cdefs = defs, cdefs

-- which loaded sound a neon name maps to in the current theme
function A.resolve(name)
  if A.theme == "critters" and cdefs[name] then return "c_" .. name end
  return name
end

local minGap = { c_shoot = 0.07, c_hit = 0.03, c_explode = 0.04, c_spawn = 0.08, c_pickup = 0.05, shoot = 0.07, hit = 0.03, explode = 0.04, spawn = 0.08, pickup = 0.05 }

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
    local function load(name, fn)
      local base = love.audio.newSource(fn(), "static")
      local pool = { base }
      for i = 2, 6 do pool[i] = base:clone() end
      A.sfx[name] = { pool = pool, i = 1 }
    end
    for name, fn in pairs(defs) do load(name, fn) end
    for name, fn in pairs(cdefs) do load("c_" .. name, fn) end
    A.tracks.neon = love.audio.newSource(makeMusic(), "static")
    A.tracks.critters = love.audio.newSource(makeCritterMusic(), "static")
    for _, m in pairs(A.tracks) do m:setLooping(true); m:setVolume(0.38) end
    A.music = A.tracks[A.theme]
  end)
  A.on = ok
end

-- Switch sound set and music to match the visual theme.
function A.setTheme(name)
  if A.theme == name then return end
  local playing = A.on and A.music and A.music:isPlaying()
  A.theme = name
  if not A.on then return end
  if A.music then A.music:stop() end
  A.music = A.tracks[name]
  if playing and A.musicOn and A.music then A.music:play() end
end

function A.play(name, vol, pitch)
  if not A.on then return end
  name = A.resolve(name)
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
