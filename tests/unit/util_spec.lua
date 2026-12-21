-- Unit tests for game/src/util.lua (plain Lua, no LÖVE needed).
local U = require("src.util")

describe("clamp", function()
  it("keeps values in range", function()
    assert.are.equal(5, U.clamp(5, 1, 10))
    assert.are.equal(1, U.clamp(-3, 1, 10))
    assert.are.equal(10, U.clamp(42, 1, 10))
  end)
end)

describe("norm", function()
  it("returns a unit vector and the length", function()
    local x, y, l = U.norm(3, 4)
    assert.are.equal(5, l)
    assert.is_true(math.abs(x - 0.6) < 1e-9 and math.abs(y - 0.8) < 1e-9)
  end)
  it("returns zeros for a zero vector", function()
    local x, y, l = U.norm(0, 0)
    assert.are.same({ 0, 0, 0 }, { x, y, l })
  end)
end)

describe("segDist2", function()
  it("measures to the nearest point on a segment", function()
    assert.are.equal(25, U.segDist2(5, 5, 0, 0, 10, 0))
  end)
  it("clamps to the segment's ends", function()
    assert.are.equal(25, U.segDist2(-5, 0, 0, 0, 10, 0))
    assert.are.equal(9, U.segDist2(13, 0, 0, 0, 10, 0))
  end)
end)

describe("weighted", function()
  it("only picks keys with weight and repeats with the same seed", function()
    U.seed(42)
    local a = {}
    for i = 1, 200 do a[i] = U.weighted({ mote = 5, darter = 1, never = 0 }) end
    U.seed(42)
    for i = 1, 200 do assert.are.equal(a[i], U.weighted({ mote = 5, darter = 1, never = 0 })) end
    for _, k in ipairs(a) do assert.are_not.equal("never", k) end
  end)
end)

describe("arena", function()
  it("knows what is inside the arena", function()
    assert.is_true(U.inArena(U.AX + U.AW / 2, U.AY + U.AH / 2))
    assert.is_false(U.inArena(U.AX - 1, U.AY + 10))
    assert.is_false(U.inArena(U.AX + 5, U.AY + 5, 10))
  end)
end)

describe("compact", function()
  it("removes dead entries and keeps order", function()
    local t = { { id = 1 }, { id = 2, dead = true }, { id = 3 } }
    U.compact(t)
    assert.are.equal(2, #t)
    assert.are.equal(1, t[1].id)
    assert.are.equal(3, t[2].id)
  end)
end)

describe("poly", function()
  it("returns n points", function()
    assert.are.equal(12, #U.poly(0, 0, 10, 6, 0))
  end)
end)
