-- Shardstorm: a 1-4 player neon arena shooter (LÖVE 11.5)
function love.conf(t)
  t.identity = "shardstorm"
  t.version = "11.5"
  t.console = false
  t.window.title = "Shardstorm"
  t.window.width = 1280
  t.window.height = 720
  t.window.minwidth = 640
  t.window.minheight = 360
  t.window.resizable = true
  t.window.vsync = 1
  t.window.highdpi = false
  t.modules.physics = false
  t.modules.video = false
  t.modules.touch = false
  -- Test and screenshot modes run without a sound device.
  for _, a in ipairs(arg or {}) do
    if a == "--selftest" or a == "--shots" or a == "--mute" then
      t.modules.audio = false
    end
  end
end
