-- Progress file: highest level reached (for the start-level picker) and best team score.
-- Stored in %APPDATA%\shardstorm\progress.txt on Windows.
local S = { data = { best = 1, hi = 0, theme = 1 }, enabled = true }
local FILE = "progress.txt"

function S.read()
  if not S.enabled then return end
  local ok, txt = pcall(love.filesystem.read, FILE)
  if not ok or not txt then return end
  for k, v in txt:gmatch("(%w+)=(%d+)") do S.data[k] = tonumber(v) end
end

function S.write()
  if not S.enabled then return end
  pcall(love.filesystem.write, FILE, ("best=%d\nhi=%d\ntheme=%d\n"):format(S.data.best, S.data.hi, S.data.theme))
end

return S
