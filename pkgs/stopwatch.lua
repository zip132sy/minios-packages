-- stopwatch 1.3 - simple stopwatch (adds: stopwatch)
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

local function fit(s)
  s = cut(s, W0)
  if STRW then
    local d = W0 - STRW(s)
    if d > 0 then s = s .. string.rep(" ", d) end
  elseif #s < W0 then
    s = s .. string.rep(" ", W0 - #s)
  end
  return s
end

local function clr()
  if UI and UI.clear then UI.clear() else L() end
end

local KEYALT = {
  [0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
  [0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
  [0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
  [0x15]=121,[0x2C]=122,
  [0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,[0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,
  [0x39]=32,
}

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  if (not c or c == 0) and k then c = KEYALT[k] or c end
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
  local prev = {}
  if g.setBackground then g.setBackground(0) end
  if g.setForeground then g.setForeground(0xFFFFFF) end
  local function setRow(y, text)
    local line = fit(text)
    if prev[y] ~= line then
      prev[y] = line
      g.set(1, y, line)
    end
  end
  local function draw()
    local y = math.max(1, math.floor(H0 / 2) - 1)
    local text = fmt(elapsed())
    local x = math.max(1, math.floor((W0 - #text) / 2) + 1)
    setRow(y, string.rep(" ", x - 1) .. text)
    local tip = running and TR("s stop   r reset   q quit", "s 停止   r 重置   q 退出") or TR("s start   r reset   q quit", "s 开始   r 重置   q 退出")
    setRow(math.min(H0, y + 1), "")
    setRow(math.min(H0, y + 2), tip)
    for row = 1, H0 do
      if row ~= y and row ~= math.min(H0, y + 1) and row ~= math.min(H0, y + 2) then
        setRow(row, "")
      end
    end
  end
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
