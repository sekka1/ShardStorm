-- Input: Xbox-style controllers (SDL gamepad), keyboard + mouse, and bots.
local U = require "src.util"
local I = {}

I.keys = {}          -- keys pressed this frame
I.pads = {}          -- [joystickID] = {button = true}
I.mouse = {}         -- mouse buttons pressed this frame
I.vmx, I.vmy = U.W / 2, U.H / 2
I.mouseAim = false   -- keyboard player aims with the mouse once it moves
local stickPrev = {} -- for menu navigation with sticks

function I.keypressed(k) I.keys[k] = true end
function I.gamepadpressed(j, b)
  local id = j:getID()
  I.pads[id] = I.pads[id] or {}
  I.pads[id][b] = true
end
function I.mousepressed(b) I.mouse[b] = true; I.mouseAim = true end
function I.mousemoved() I.mouseAim = true end
function I.endFrame() I.keys = {}; I.pads = {}; I.mouse = {} end

function I.padPressed(j, b)
  local p = I.pads[j:getID()]
  return p and p[b]
end

local DZ = 0.24
local function stick(j, ax, ay)
  local x, y = j:getGamepadAxis(ax), j:getGamepadAxis(ay)
  local l = U.len(x, y)
  if l < DZ then return 0, 0, 0 end
  local m = math.min(1, (l - DZ) / (1 - DZ))
  return x / l * m, y / l * m, m
end

-- Read one player's controls. Returns move (mx,my), optional aim (ax,ay), fire, bomb.
function I.read(dev, ship)
  local r = { mx = 0, my = 0, ax = nil, ay = nil, fire = false, bomb = false }
  if dev.kind == "pad" then
    local j = dev.joy
    if not j:isConnected() then return r end
    r.mx, r.my = stick(j, "leftx", "lefty")
    local dx, dy = 0, 0
    if j:isGamepadDown("dpleft") then dx = dx - 1 end
    if j:isGamepadDown("dpright") then dx = dx + 1 end
    if j:isGamepadDown("dpup") then dy = dy - 1 end
    if j:isGamepadDown("dpdown") then dy = dy + 1 end
    if dx ~= 0 or dy ~= 0 then r.mx, r.my = U.norm(dx, dy) end
    local ax, ay, m = stick(j, "rightx", "righty")
    if m > 0.25 then
      r.ax, r.ay = U.norm(ax, ay)
      r.fire = true
    end
    if j:getGamepadAxis("triggerright") > 0.5 or j:isGamepadDown("a") then r.fire = true end
    local lt = j:getGamepadAxis("triggerleft") > 0.5
    if (lt and not dev.ltPrev) or I.padPressed(j, "leftshoulder") or I.padPressed(j, "rightshoulder")
      or I.padPressed(j, "b") then
      r.bomb = true
    end
    dev.ltPrev = lt
  elseif dev.kind == "kb" then
    local kd = love.keyboard.isDown
    local x, y = 0, 0
    if kd("a") then x = x - 1 end
    if kd("d") then x = x + 1 end
    if kd("w") then y = y - 1 end
    if kd("s") then y = y + 1 end
    r.mx, r.my = U.norm(x, y)
    local ax, ay = 0, 0
    if kd("left") then ax = ax - 1 end
    if kd("right") then ax = ax + 1 end
    if kd("up") then ay = ay - 1 end
    if kd("down") then ay = ay + 1 end
    if ax ~= 0 or ay ~= 0 then
      r.ax, r.ay = U.norm(ax, ay)
      r.fire = true
      I.mouseAim = false
    elseif I.mouseAim and ship then
      local nx, ny, l = U.norm(I.vmx - ship.x, I.vmy - ship.y)
      if l > 4 then r.ax, r.ay = nx, ny end
      r.fire = love.mouse.isDown(1)
    end
    if I.keys["space"] or I.keys["lshift"] or I.keys["e"] or I.mouse[2] then r.bomb = true end
  elseif dev.kind == "bot" then
    return dev.bot:read(ship)
  end
  return r
end

-- Menu navigation from every device at once.
function I.menu()
  local m = {}
  local k = I.keys
  if k.up or k.w then m.up = true end
  if k.down or k.s then m.down = true end
  if k.left or k.a then m.left = true end
  if k.right or k.d then m.right = true end
  if k["return"] or k.kpenter or k.space then m.confirm = true end
  if k.escape or k.backspace then m.back = true end
  if k.escape or k.p then m.pause = true end
  for _, j in ipairs(love.joystick.getJoysticks()) do
    if j:isGamepad() then
      local p = I.pads[j:getID()] or {}
      if p.dpup then m.up = true end
      if p.dpdown then m.down = true end
      if p.dpleft then m.left = true end
      if p.dpright then m.right = true end
      if p.a then m.confirm = true end
      if p.start then m.confirm = true; m.pause = true; m.start = true end
      if p.b or p.back then m.back = true end
      -- left stick flicks
      local x, y = j:getGamepadAxis("leftx"), j:getGamepadAxis("lefty")
      local dir = nil
      if y < -0.6 then dir = "up" elseif y > 0.6 then dir = "down"
      elseif x < -0.6 then dir = "left" elseif x > 0.6 then dir = "right" end
      if dir and stickPrev[j:getID()] ~= dir then m[dir] = true end
      stickPrev[j:getID()] = dir
    end
  end
  return m
end

return I
