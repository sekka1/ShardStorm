-- The game modules expect LÖVE. These stand-ins let the pure game logic load in
-- plain Lua: a seeded random generator and an empty graphics table.
local function newRandomGenerator(seed)
  local state = seed or 1
  local g = {}
  local function nextf()
    state = (state * 1103515245 + 12345) % 2147483648
    return state / 2147483648
  end
  function g:setSeed(s) state = s % 2147483648 end
  function g:random(a, b)
    local r = nextf()
    if not a then return r end
    if not b then a, b = 1, a end
    return a + math.floor(r * (b - a + 1))
  end
  return g
end

_G.love = {
  math = { newRandomGenerator = newRandomGenerator },
  graphics = {},
  timer = { getTime = os.clock },
}
