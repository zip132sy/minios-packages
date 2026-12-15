-- stopwatch 1.2 - simple stopwatch (adds: stopwatch)
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local function cut(s, n)
  if CUTW then return CUTW(s, n) end
  return tostring(s or ""):sub(1, n)
end

local function clr()
  if UI and UI.clear then UI.clear() else L() end
end

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  return c, k
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local function now()
  if computer.uptime then return computer.uptime() end
  return os.time and os.time() or 0
end

local function fmt(s)
  if s < 0 then s = 0 end
  local total = math.floor(s * 100 + 0.5)
  local cs = total % 100
  local sec = math.floor(total / 100)
  local m = math.floor(sec / 60)
  local h = math.floor(m / 60)
  return string.format("%02d:%02d:%02d.%02d", h, m % 60, sec % 60, cs)
end

D.stopwatch = function()
  local running = false
  local base = 0
  local start = now()
  local function elapsed()
    if running then return base + (now() - start) end
    return base
  end
  local function draw()
    local y = math.max(1, math.floor(H0 / 2) - 1)
    local text = fmt(elapsed())
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
    g.fill(1, 1, W0, H0, " ")
    local x = math.max(1, math.floor((W0 - #text) / 2) + 1)
    g.set(x, y, text)
    local tip = running and TR("s stop   r reset   q quit", "s 停止   r 重置   q 退出") or TR("s start   r reset   q quit", "s 开始   r 重置   q 退出")
    g.set(1, math.min(H0, y + 2), cut(tip, W0))
  end
  clr()
  draw()
  while true do
    local c, k = pk(running and 0.05 or nil)
    local ch = chof(c)
    if k == 1 or c == 1 or c == 27 or ch == "q" then
      break
    elseif ch == "s" then
      if running then
        base = base + (now() - start)
        running = false
      else
        start = now()
        running = true
      end
      draw()
    elseif ch == "r" then
      base = 0
      start = now()
      draw()
    elseif running then
      draw()
    end
  end
  clr()
  W(TR("stopwatch: ", "秒表: ") .. fmt(elapsed()) .. "\n")
end
