-- tetris 1.4 - falling blocks puzzle game (adds: tetris; deps: ui)
local realG = fd("gpu")
if not realG then return end
local W0, H0 = realG.getResolution()
local g

local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local function cut(s, n)
  if CUTW then return CUTW(s, n) end
  return tostring(s or ""):sub(1, n)
end

local BW = 10
local BH = math.min(16, H0 - 2)
if BH < 8 then W(TR("scr small\n", "屏幕太小\n")) return end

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

local fakeT = 0
local function now()
  if computer.uptime then return computer.uptime() end
  fakeT = fakeT + 0.05
  return fakeT
end

local PIECES = {
  { name = "I", size = 4, color = 0x00D8D8, cells = { { 0, 1 }, { 1, 1 }, { 2, 1 }, { 3, 1 } } },
  { name = "O", size = 2, color = 0xE0D000, cells = { { 0, 0 }, { 1, 0 }, { 0, 1 }, { 1, 1 } } },
  { name = "T", size = 3, color = 0xB040E0, cells = { { 1, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
  { name = "S", size = 3, color = 0x40C040, cells = { { 1, 0 }, { 2, 0 }, { 0, 1 }, { 1, 1 } } },
  { name = "Z", size = 3, color = 0xE04040, cells = { { 0, 0 }, { 1, 0 }, { 1, 1 }, { 2, 1 } } },
  { name = "J", size = 3, color = 0x4060E0, cells = { { 0, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
  { name = "L", size = 3, color = 0xE09020, cells = { { 2, 0 }, { 0, 1 }, { 1, 1 }, { 2, 1 } } },
}

local totalW = BW * 2 + 3 + 12
local ox = math.max(1, math.floor((W0 - totalW) / 2) + 1)
local oy = math.max(2, math.floor((H0 - BH) / 2) + 1)
if oy > H0 - BH then oy = math.max(1, H0 - BH) end

local board, cur, nextP, px, py, score, lines, level, over, paused = nil, nil, nil, 0, 0, 0, 0, 1, false, false

local function emptyRow()
  local r = {}
  for x = 1, BW do r[x] = 0 end
  return r
end

local function newPiece()
  local src = PIECES[math.random(#PIECES)]
  local cells = {}
  for i, p in ipairs(src.cells) do cells[i] = { p[1], p[2] } end
  return { name = src.name, size = src.size, color = src.color, cells = cells }
end

local function hit(cells, bx, by)
  for _, p in ipairs(cells) do
    local x = bx + p[1]
    local y = by + p[2]
    if x < 0 or x >= BW or y >= BH then return true end
    if y >= 0 and board[y + 1][x + 1] ~= 0 then return true end
  end
  return false
end

local function spawn()
  cur = nextP or newPiece()
  nextP = newPiece()
  px = math.floor((BW - cur.size) / 2)
  py = (cur.name == "I") and -1 or 0
  if hit(cur.cells, px, py) then over = true end
end

local function rotated(cells, n)
  local t = {}
  for i, p in ipairs(cells) do t[i] = { n - 1 - p[2], p[1] } end
  return t
end

local function speed()
  return math.max(0.08, 0.65 - (level - 1) * 0.06)
end

-- Move the piece down one row; lock and spawn a new piece when it cannot move.
-- Returns true when the piece moved, false when it locked or the game ended.
local function step()
  if not cur then return false end
  if not hit(cur.cells, px, py + 1) then
    py = py + 1
    return true
  end
  for _, p in ipairs(cur.cells) do
    local x, y = px + p[1], py + p[2]
    if y < 0 then over = true else board[y + 1][x + 1] = cur.color end
  end
  if over then return false end
  local cleared = 0
  for y = BH, 1, -1 do
    local full = true
    for x = 1, BW do
      if board[y][x] == 0 then full = false break end
    end
    if full then
      table.remove(board, y)
      table.insert(board, 1, emptyRow())
      cleared = cleared + 1
    end
  end
  if cleared > 0 then
    local pts = ({ 100, 300, 500, 800 })[cleared] or 800
    lines = lines + cleared
    score = score + pts * level
    level = math.floor(lines / 10) + 1
  end
  spawn()
  return false
end

local function draw()
  local mono = (UI and UI.mono and UI.mono()) or false
  bg(0) fg(0xFFFFFF)
  g.fill(1, 1, W0, H0, " ")
  g.set(ox, 1, cut(TR("TETRIS  score ", "俄罗斯方块  得分 ") .. score, W0))
  for y = 0, BH - 1 do
    for x = 0, BW - 1 do
      local v = board[y + 1][x + 1]
      if mono then
        -- Low depth / monochrome screens: no colored cells, use characters.
        bg(0) fg(0xFFFFFF)
        g.set(ox + x * 2, oy + y, v ~= 0 and "##" or " .")
      else
        if v ~= 0 then bg(v) else bg(0x141414) end
        g.set(ox + x * 2, oy + y, "  ")
      end
    end
  end
  if cur and not over then
    for _, p in ipairs(cur.cells) do
      local x, y = px + p[1], py + p[2]
      if y >= 0 then
        if mono then
          bg(0) fg(0xFFFFFF)
          g.set(ox + x * 2, oy + y, "[]")
        else
          bg(cur.color)
          g.set(ox + x * 2, oy + y, "  ")
        end
      end
    end
  end
  bg(0) fg(0xFFFFFF)
  local tx = ox + BW * 2 + 3
  g.set(tx, oy, TR("score ", "得分 ") .. score)
  g.set(tx, oy + 1, TR("lines ", "行数 ") .. lines)
  g.set(tx, oy + 2, TR("level ", "等级 ") .. level)
  g.set(tx, oy + 4, TR("next:", "下一个:"))
  if nextP then
    for _, p in ipairs(nextP.cells) do
      if mono then
        bg(0) fg(0xFFFFFF)
        g.set(tx + p[1] * 2, oy + 5 + p[2], "[]")
      else
        bg(nextP.color)
        g.set(tx + p[1] * 2, oy + 5 + p[2], "  ")
      end
    end
    bg(0) fg(0xFFFFFF)
  end
  local fy = oy + BH
  if over then
    g.set(ox + 1, oy + math.floor(BH / 2), TR(" GAME OVER ", " 游戏结束 "))
    g.set(ox, fy, cut(TR("r restart  q quit - score ", "r 重新开始  q 退出 - 得分 ") .. score, W0))
  elseif paused then
    g.set(ox + 1, oy + math.floor(BH / 2), TR("  PAUSED  ", "  已暂停  "))
    g.set(ox, fy, TR("p resume  q quit", "p 继续  q 退出"))
  else
    g.set(ox, fy, cut(TR("arrows move  up rotate  space drop  p pause  q quit", "方向键 移动  上 旋转  空格 落下  p 暂停  q 退出"), W0))
  end
  g.flush()
end

local function newgame()
  board = {}
  for y = 1, BH do board[y] = emptyRow() end
  score, lines, level, over, paused = 0, 0, 1, false, false
  nextP = newPiece()
  spawn()
end

D.tetris = function()
  g = UI.canvas()
  newgame()
  draw()
  local nextDrop = now() + speed()
  while true do
    if over then
      local c, k = pk()
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if ch == "r" then newgame() draw() nextDrop = now() + speed() end
    elseif paused then
      local c, k = pk()
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if ch == "p" then paused = false nextDrop = now() + speed() draw() end
    else
      local wait = nextDrop - now()
      if wait < 0 then wait = 0 end
      local c, k = pk(wait)
      if c or k then
        local ch = chof(c)
        if k == 1 or c == 1 or c == 27 or ch == "q" then
          break
        elseif ch == "p" then
          paused = true
          draw()
        elseif k == 200 or c == 200 or ch == "w" then
          local r = rotated(cur.cells, cur.size)
          for _, kick in ipairs({ 0, -1, 1, -2, 2 }) do
            if not hit(r, px + kick, py) then
              cur.cells = r
              px = px + kick
              break
            end
          end
          draw()
        elseif k == 203 or c == 203 or ch == "a" then
          if cur and not hit(cur.cells, px - 1, py) then
            px = px - 1
            draw()
          end
        elseif k == 205 or c == 205 or ch == "d" then
          if cur and not hit(cur.cells, px + 1, py) then
            px = px + 1
            draw()
          end
        elseif k == 208 or c == 208 or ch == "s" then
          if step() then nextDrop = now() + speed() end
          draw()
        elseif c == 32 or c == 57 or k == 57 or k == 28 or c == 13 or c == 28 then
          while step() do end
          nextDrop = now() + speed()
          draw()
        end
      end
      if not over and not paused and now() >= nextDrop - 0.0001 then
        step()
        nextDrop = now() + speed()
        draw()
      end
    end
  end
  bg(0) fg(0xFFFFFF)
  clr()
  W(TR("tetris: score ", "tetris: 得分 ") .. score .. TR(" lines ", " 行数 ") .. lines .. "\n")
end
