-- paint 1.4 - simple drawing app with save/load (adds: paint; deps: ui)
-- Usage: paint [file]   (default /paint.txt)
local realG = fd("gpu")
if not realG then return end
local W0, H0 = realG.getResolution()
local g
local bw = math.max(8, math.min(W0, 60))
local bh = math.max(4, math.min(H0 - 3, 20))
local ox = math.max(1, math.floor((W0 - bw) / 2) + 1)
local oy = 2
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

local function bg(c) if g.setBackground then g.setBackground(c) end end
local function fg(c) if g.setForeground then g.setForeground(c) end end

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  return c, k
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local COLORS = { 0xFF5555, 0x55FF55, 0x5588FF, 0xFFFF55, 0xFF66FF, 0x55FFFF, 0xFFFFFF, 0xFF9944 }

local canvas = {}
local fn, sel, cx, cy, msg = "/paint.txt", 1, 1, 1, ""
local mono = false

local function clearAll()
  for y = 1, bh do
    canvas[y] = {}
    for x = 1, bw do canvas[y][x] = 0 end
  end
end

local function drawCell(x, y, cur)
  local v = canvas[y][x]
  if mono then
    -- Low depth / monochrome screens: colors cannot be told apart, so each
    -- painted cell shows its color number; the cursor is inverse video.
    local ch = v > 0 and tostring(v) or " "
    if cur then
      bg(0xFFFFFF) fg(0)
      g.set(ox + x - 1, oy + y - 1, v > 0 and ch or "+")
    else
      bg(0) fg(0xFFFFFF)
      g.set(ox + x - 1, oy + y - 1, ch)
    end
    bg(0) fg(0xFFFFFF)
    return
  end
  local col = v > 0 and COLORS[v] or 0
  bg(col) fg(0xFFFFFF)
  g.set(ox + x - 1, oy + y - 1, cur and "+" or " ")
  bg(0) fg(0xFFFFFF)
end

local function title()
  bg(0) fg(0xFFFFFF)
  local cl = sel == 0 and TR("eraser", "橡皮") or tostring(sel)
  local line = TR("paint ", "画板 ") .. fn .. TR("  color ", "  颜色 ") .. cl .. (msg ~= "" and ("  " .. msg) or "")
  g.set(1, 1, cut(line, W0))
  local tip = TR("arrows move  space paint  1-8 color  0/e erase  c clear  s save  l load  q quit", "方向键 移动  空格 绘制  1-8 颜色  0/e 橡皮  c 清空  s 保存  l 读取  q 退出")
  g.set(1, H0, cut(tip, W0))
end

local function drawAll()
  bg(0) fg(0xFFFFFF)
  g.fill(1, 2, W0, H0 - 1, " ")
  for y = 1, bh do
    for x = 1, bw do
      if canvas[y][x] > 0 then drawCell(x, y, false) end
    end
  end
  drawCell(cx, cy, true)
  title()
  g.flush()
end

local function save()
  local rows = {}
  for y = 1, bh do
    local r = {}
    for x = 1, bw do r[x] = tostring(canvas[y][x]) end
    rows[y] = table.concat(r)
  end
  local p = A(fn)
  if V(p, table.concat(rows, "\n")) then
    msg = TR("saved ", "已保存 ") .. p
  else
    msg = TR("save failed", "保存失败")
  end
end

local function load()
  local p = A(fn)
  local d = R(p)
  if not d then msg = TR("not found", "未找到") return end
  for y = 1, bh do
    for x = 1, bw do canvas[y][x] = 0 end
  end
  local y = 0
  for line in (d .. "\n"):gmatch("(.-)\r?\n") do
    y = y + 1
    if y > bh then break end
    for x = 1, math.min(#line, bw) do
      local v = tonumber(line:sub(x, x))
      if v and v >= 0 and v <= 8 then canvas[y][x] = v end
    end
  end
  msg = TR("loaded ", "已加载 ") .. p
end

local function move(dx, dy)
  local nx, ny = cx + dx, cy + dy
  if nx < 1 or nx > bw or ny < 1 or ny > bh then return end
  drawCell(cx, cy, false)
  cx, cy = nx, ny
  drawCell(cx, cy, true)
end

local function paintAt()
  canvas[cy][cx] = sel
  drawCell(cx, cy, true)
end

D.paint = function(a)
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  local arg = (a or ""):match("^%s*(.-)%s*$")
  if arg ~= "" then fn = arg end
  clearAll()
  bg(0) fg(0xFFFFFF)
  drawAll()
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      msg = ""
      if k == 200 or c == 200 then move(0, -1)
      elseif k == 208 or c == 208 then move(0, 1)
      elseif k == 203 or c == 203 then move(-1, 0)
      elseif k == 205 or c == 205 then move(1, 0)
      elseif c == 32 or k == 57 or c == 57 then paintAt()
      elseif ch == "e" or ch == "0" then sel = 0
      elseif ch >= "1" and ch <= "8" then sel = tonumber(ch)
      elseif ch == "c" then clearAll() drawAll()
      elseif ch == "s" then save()
      elseif ch == "l" then load() drawAll()
      end
      title()
      g.flush()
    end
  end
  bg(0) fg(0xFFFFFF)
  clr()
  W(TR("paint: closed ", "画板: 已关闭 ") .. fn .. "\n")
end
