-- Unit tests for the level list, wave generation, enemies and player defaults.
local L = require("src.levels")
local E = require("src.enemies")
require("src.bosses")
local P = require("src.player")

describe("campaign", function()
  it("has 15 levels with bosses on 5, 10 and 15", function()
    assert.are.equal(15, L.CAMPAIGN)
    assert.are.equal(15, #L.defs)
    for i, d in ipairs(L.defs) do
      local boss = (i == 5 or i == 10 or i == 15)
      assert.are.equal(boss, d.boss ~= nil, "level " .. i)
    end
    assert.are.equal("lattice", L.defs[5].boss)
    assert.are.equal("brood", L.defs[10].boss)
    assert.are.equal("overmind", L.defs[15].boss)
  end)

  it("only uses enemy kinds that exist", function()
    for i, d in ipairs(L.defs) do
      for kind in pairs(d.pool) do assert.is_not_nil(E.types[kind], kind .. " on level " .. i) end
      if d.boss then assert.is_true(E.types[d.boss].boss == true) end
    end
  end)

  it("uses every regular enemy kind somewhere", function()
    local used = {}
    for _, d in ipairs(L.defs) do for k in pairs(d.pool) do used[k] = true end end
    for _, k in ipairs(E.order) do assert.is_true(used[k] == true, k) end
  end)
end)

describe("waves", function()
  it("builds valid waves for every level and team size", function()
    for n = 1, 30 do
      for np = 1, 4 do
        local waves, def, loop = L.waves(n, np)
        if def.boss then
          assert.are.equal(0, #waves)
        else
          assert.is_true(#waves > 0)
          local t = 0
          for _, w in ipairs(waves) do
            assert.is_true(w.t > t, "wave times increase")
            t = w.t
            assert.is_true(w.count >= 1)
            assert.is_not_nil(E.types[w.kind])
          end
        end
        assert.are.equal(math.floor((n - 1) / 15), loop)
      end
    end
  end)

  it("sends more enemies to bigger teams", function()
    local function total(np)
      local s = 0
      for _, w in ipairs((L.waves(3, np))) do s = s + w.count end
      return s
    end
    assert.is_true(total(4) > total(1))
  end)

  it("repeats the same waves for the same level", function()
    local a = L.waves(7, 2)
    local b = L.waves(7, 2)
    assert.are.same(a, b)
  end)
end)

describe("players", function()
  it("start with 3 lives, a full 4-segment shield and 2 novas", function()
    local p = P.new(1, { kind = "kb" })
    assert.are.equal(3, p.lives)
    assert.are.equal(4, P.MAX_SHIELD)
    assert.are.equal(P.MAX_SHIELD, p.shield)
    assert.are.equal(2, p.bombs)
    assert.are.equal(1, p.wlevel)
  end)
  it("have four colours and four special weapons", function()
    assert.are.equal(4, #P.COLORS)
    assert.are.equal(4, #P.SPECIAL_KEYS)
    for _, k in ipairs(P.SPECIAL_KEYS) do assert.is_not_nil(P.SPECIALS[k]) end
  end)
end)

describe("themes", function()
  local Th = require("src.theme")
  it("gives every enemy kind and boss a Storybook Critters name", function()
    for _, k in ipairs(E.order) do
      assert.is_not_nil(Th.names[k], k)
      assert.is_not_nil(Th.tips[k], k)
    end
    for _, k in ipairs({ "lattice", "brood", "overmind", "shard", "mine" }) do assert.is_not_nil(Th.names[k], k) end
  end)
  it("switches names with the theme and back", function()
    Th.set("critters")
    assert.are.equal("THE OLD STUMP", Th.levelName(L.defs[5]))
    Th.set("neon")
    assert.are.equal("THE LATTICE", Th.levelName(L.defs[5]))
  end)
  it("keeps thrown items' range equal to neon shots", function()
    Th.set("critters")
    local s, l = Th.projectileScale()
    assert.is_true(math.abs(s * l - 1) < 1e-9)
    Th.set("neon")
  end)
end)
