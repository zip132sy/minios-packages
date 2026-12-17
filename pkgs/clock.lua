-- clock 1.2 - live clock until a key is pressed (adds: clock)
-- Seamless refresh: only changed rows are written via gpu.set, never L()+W redraw.
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()

local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local function fit(s)
  s = tostring(s or "")
  if CUTW then s = CUTW(s, W0) elseif #s > W0 then s = s:sub(1, W0) end
  if STRW then
    local d = W0 - STRW(s)
    if d > 0 then s = s .. string.rep(" ", d) end
  elseif #s < W0 then
    s = s .. string.rep(" ", W0 - #s)
  end
  return s
end

D.clock = function()
  if g.setBackground then g.setBackground(0) end
  if g.setForeground then g.setForeground(0xFFFFFF) end
  local prev = {}
  while true do
    local d
    if os.date then
      local ok, s = pcall(os.date, "%Y-%m-%d %H:%M:%S")
      if ok then d = s end
    end
    if not d then
      d = TR("uptime %ds", "已运行 %d 秒", math.floor(computer.uptime()))
    end
    for y = 1, H0 do
      local line = fit(y == 1 and d or "")
      if prev[y] ~= line then
        prev[y] = line
        g.set(1, y, line)
      end
    end
    local ev = computer.pullSignal(1)
    if ev == "key_down" then break end
  end
end
