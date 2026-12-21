-- Visual themes. The rules are identical in both; only names and drawing change.
--   neon      glowing geometric shapes in a dark arena
--   critters  storybook animals: heroes walk and throw things at critter enemies
local Th = { current = "neon" }

Th.list = { "neon", "critters" }
Th.label = { neon = "Neon Geometry", critters = "Storybook Critters" }

Th.names = {
  mote = "Mushling", darter = "Prickle", swarmling = "Ladybug", orbiter = "Batlet",
  splitter = "Mama Snail", shard = "Snailet", weaver = "Dustmoth", spitter = "Spitter Toad",
  bulwark = "Shellback Beetle", tether = "Glowbugs", sower = "Bandit Raccoon", mine = "Burr",
  wraith = "Wisp Fox",
  lattice = "THE OLD STUMP", brood = "MOTHER WEBWEAVER", overmind = "THE NIGHT OWL",
}
Th.tips = {
  mote = "waddles straight at you",
  darter = "curls up, then rolls at you in a straight line",
  swarmling = "comes in swarms",
  orbiter = "circles you and slowly closes in",
  splitter = "breaks into three fast snailets",
  weaver = "flutters out of the way of your throws",
  spitter = "sits still and spits slow spore balls",
  bulwark = "slow and very tough",
  tether = "two glowbugs joined by a thread; knock out one bug",
  sower = "scurries around dropping prickly burrs",
  wraith = "fades out, reappears beside you, then pounces",
}
Th.heroes = { "Bramble the bunny", "Miso the cat", "Pudding the duckling", "Moss the frog" }

function Th.set(name) Th.current = name end
function Th.critters() return Th.current == "critters" end
function Th.next()
  Th.current = (Th.current == "neon") and "critters" or "neon"
  return Th.current
end

function Th.enemyName(kind, def)
  if Th.critters() and Th.names[kind] then return Th.names[kind] end
  return def.name
end

function Th.enemyTip(kind, def)
  if Th.critters() and Th.tips[kind] then return Th.tips[kind] end
  return def.tip
end

function Th.levelName(def)
  if Th.critters() and def.boss then return Th.names[def.boss] end
  return def.name
end

-- thrown items fly a little slower than neon bolts, and a little longer, so range matches
function Th.projectileScale()
  if Th.critters() then return 0.8, 1.25 end
  return 1, 1
end

return Th
