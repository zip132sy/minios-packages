-- gomoku 1.2 - five in a row board game against the computer (adds: gomoku; deps: ui)
-- Usage: gomoku   (arrows/WASD move, enter place, u undo, r restart, q quit)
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

local function bg(c) if g.setBackground then g.setBackground(c) end end
local function fg(c) if g.setForeground then g.setForeground(c) end end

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

local N = 15
local DIRS = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 1, -1 } }

local board, hist, cx, cy, win, draw
local ox, oy
local mono = false

local function newGame()
  board, hist = {}, {}
  for y = 1, N do
    board[y] = {}
    for x = 1, N do board[y][x] = 0 end
  end
  cx, cy = math.floor(N / 2) + 1, math.floor(N / 2) + 1
  win, draw = nil, false
end

local function inb(x, y)
  return x >= 1 and x <= N and y >= 1 and y <= N
end

local function countDir(x, y, dx, dy, who)
  local n = 0
  local xx, yy = x + dx, y + dy
  while inb(xx, yy) and board[yy][xx] == who do
    n = n + 1
    xx, yy = xx + dx, yy + dy
  end
  return n
end

local function isWin(x, y, who)
  for _, d in ipairs(DIRS) do
    if 1 + countDir(x, y, d[1], d[2], who) + countDir(x, y, -d[1], -d[2], who) >= 5 then
      return true
    end
  end
  return false
end

local function lineScore(x, y, who)
  local total = 0
  for _, d in ipairs(DIRS) do
    local dx, dy = d[1], d[2]
    local c1 = countDir(x, y, dx, dy, who)
    local c2 = countDir(x, y, -dx, -dy, who)
    local n = 1 + c1 + c2
    local open = 0
    local ex, ey = x + (c1 + 1) * dx, y + (c1 + 1) * dy
    if inb(ex, ey) and board[ey][ex] == 0 then open = open + 1 end
    ex, ey = x - (c2 + 1) * dx, y - (c2 + 1) * dy
    if inb(ex, ey) and board[ey][ex] == 0 then open = open + 1 end
    local s
    if n >= 5 then s = 1000000
    elseif n == 4 then s = open >= 2 and 100000 or (open == 1 and 15000 or 0)
    elseif n == 3 then s = open >= 2 and 8000 or (open == 1 and 800 or 0)
    elseif n == 2 then s = open >= 2 and 300 or (open == 1 and 60 or 0)
    elseif n == 1 then s = open >= 2 and 12 or 1
    else s = 0 end
    total = total + s
  end
  return total
end

local function aiMove()
  local best, bx, by
  local hasStone = false
  for y = 1, N do
    for x = 1, N do
      if board[y][x] ~= 0 then hasStone = true end
    end
  end
  if not hasStone then return cx, cy end
  for y = 1, N do
    for x = 1, N do
      if board[y][x] == 0 then
        local near = false
        for dy = -2, 2 do
          for dx = -2, 2 do
            if inb(x + dx, y + dy) and board[y + dy][x + dx] ~= 0 then near = true end
          end
        end
        if near then
          local score = lineScore(x, y, 2) * 1.12 + lineScore(x, y, 1)
          local dist = math.abs(x - (N + 1) / 2) + math.abs(y - (N + 1) / 2)
          score = score - dist * 0.01
          if not best or score > best then best, bx, by = score, x, y end
        end
      end
    end
  end
  return bx, by
end

local function place(x, y, who)
  board[y][x] = who
  hist[#hist + 1] = { x = x, y = y, who = who }
  if isWin(x, y, who) then win = who
  elseif #hist >= N * N then draw = true end
end

local function undo()
  if #hist == 0 then return end
  local n = (#hist % 2 == 1) and 1 or 2
  for _ = 1, n do
    local m = table.remove(hist)
    if m then board[m.y][m.x] = 0 end
  end
  win, draw = nil, false
end

local prevG = {}
local function put(x, y, s, bcol, fcol)
  s = tostring(s or "")
  local key = y * 1000 + x
  local val = tostring(bcol) .. ":" .. tostring(fcol) .. ":" .. s
  if prevG[key] ~= val then
    prevG[key] = val
    if bcol then bg(bcol) end
    if fcol then fg(fcol) end
    g.set(x, y, s)
  end
end
local function fit(s)
  s = cut(s, W0)
  return s .. string.rep(" ", math.max(0, W0 - #s))
end

local function drawScreen()
  put(1, 1, fit(TR("Gomoku 15x15   You: X   AI: O", "五子棋 15x15   你: X   电脑: O")), 0, 0xFFFFFF)
  local status
  if win == 1 then status = TR("You win!", "你赢了!")
  elseif win == 2 then status = TR("AI wins!", "电脑获胜!")
  elseif draw then status = TR("Draw!", "平局!")
  else
    status = TR("Your turn  moves: %d  cursor %s%d", "轮到你  步数: %d  光标 %s%d",
      math.floor(#hist), string.char(64 + cx), cy)
  end
  put(1, 2, fit(status), 0, 0xFFFFFF)
  for y = 1, N do
    for x = 1, N do
      local v = board[y][x]
      local txt, col, bcol
      if mono then
        -- Low depth / monochrome screens: white symbols on black, inverse
        -- video for the cursor; X/O/. already tell cells apart.
        if v == 1 then txt = " X"
        elseif v == 2 then txt = " O"
        else txt = " ." end
        col, bcol = 0xFFFFFF, 0
        if x == cx and y == cy and not win and not draw then
          bcol, col = 0xFFFFFF, 0
        end
      else
        if v == 1 then txt, col, bcol = " X", 0x5C9CFF, 0x334455
        elseif v == 2 then txt, col, bcol = " O", 0xFF5555, 0x553333
        else txt, col, bcol = " .", 0x555555, 0x151515 end
        if x == cx and y == cy and not win and not draw then bcol = 0x556677 end
      end
      put(ox + (x - 1) * 2, oy + y - 1, txt, bcol, col)
    end
  end
  put(1, math.min(H0, oy + N + 1), fit(TR("arrows/WASD move  enter place  u undo  r restart  q quit",
    "方向键/WASD 移动  回车 落子  u 撤销  r 重新开始  q 退出")), 0, 0xFFFFFF)
end

D.gomoku = function()
  mono = (UI and UI.mono and UI.mono()) or false
  if H0 < 19 or W0 < 34 then
    W(TR("screen too small\n", "屏幕太小\n"))
    return
  end
  ox = math.max(1, math.floor((W0 - N * 2) / 2) + 1)
  oy = 3
  clr()
  prevG = {}
  newGame()
  drawScreen()
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      local changed = false
      if ch == "r" then
        newGame()
        changed = true
      elseif ch == "u" then
        undo()
        changed = true
      elseif (k == 200 or c == 200 or ch == "w") and cy > 1 then
        cy = cy - 1
        changed = true
      elseif (k == 208 or c == 208 or ch == "s") and cy < N then
        cy = cy + 1
        changed = true
      elseif (k == 203 or c == 203 or ch == "a") and cx > 1 then
        cx = cx - 1
        changed = true
      elseif (k == 205 or c == 205 or ch == "d") and cx < N then
        cx = cx + 1
        changed = true
      elseif (k == 28 or k == 156 or c == 13 or c == 28 or c == 32 or k == 57)
        and not win and not draw and board[cy][cx] == 0 then
        place(cx, cy, 1)
        if not win and not draw then
          local ax, ay = aiMove()
          if ax and ay then place(ax, ay, 2) end
        end
        changed = true
      end
      if changed then drawScreen() end
    end
  end
  bg(0) fg(0xFFFFFF)
  clr()
  W(TR("gomoku: closed\n", "gomoku: 已关闭\n"))
end
