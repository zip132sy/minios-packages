-- 2048 1.4 - slide and merge number tiles (adds: 2048; deps: ui)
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

local function dir(c, k)
  if k == 200 or c == 200 then return "u" end
  if k == 208 or c == 208 then return "d" end
  if k == 203 or c == 203 then return "l" end
  if k == 205 or c == 205 then return "r" end
  local ch = chof(c)
  if ch == "w" then return "u" elseif ch == "s" then return "d"
  elseif ch == "a" then return "l" elseif ch == "d" then return "r" end
end

local CW = 6
local BW = 4 * (CW + 1) + 1
local ox = math.max(1, math.floor((W0 - BW) / 2) + 1)
local oy = 2
local grid, score, best, msg, over, won = nil, 0, 0, "", false, false

local COLORS = {
  [2] = { 0xEEE4DA, 0x776E65 },
  [4] = { 0xEDE0C8, 0x776E65 },
  [8] = { 0xF2B179, 0xFFFFFF },
  [16] = { 0xF59563, 0xFFFFFF },
  [32] = { 0xF67C5F, 0xFFFFFF },
  [64] = { 0xF65E3B, 0xFFFFFF },
  [128] = { 0xEDCF72, 0xFFFFFF },
  [256] = { 0xEDCC61, 0xFFFFFF },
  [512] = { 0xEDC850, 0xFFFFFF },
  [1024] = { 0xEDC53F, 0xFFFFFF },
  [2048] = { 0xEDC22E, 0xFFFFFF },
}

local function addTile()
  local free = {}
  for y = 1, 4 do
    for x = 1, 4 do
      if grid[y][x] == 0 then free[#free + 1] = { x, y } end
    end
  end
  if #free == 0 then return false end
  local p = free[math.random(#free)]
  grid[p[2]][p[1]] = math.random(10) == 1 and 4 or 2
  return true
end

local function process(vals)
  local out = {}
  for _, v in ipairs(vals) do
    if v ~= 0 then out[#out + 1] = v end
  end
  local res = {}
  local gain = 0
  local i = 1
  while i <= #out do
    if i < #out and out[i] == out[i + 1] then
      local nv = out[i] * 2
      res[#res + 1] = nv
      gain = gain + nv
      i = i + 2
    else
      res[#res + 1] = out[i]
      i = i + 1
    end
  end
  while #res < 4 do res[#res + 1] = 0 end
  return res, gain
end

local function move(d)
  local moved, gain = false, 0
  if d == "l" or d == "r" then
    for y = 1, 4 do
      local vals = {}
      for i = 1, 4 do
        local x = d == "l" and i or (5 - i)
        vals[i] = grid[y][x]
      end
      local res, gn = process(vals)
      gain = gain + gn
      for i = 1, 4 do
        local x = d == "l" and i or (5 - i)
        if grid[y][x] ~= res[i] then moved = true end
        grid[y][x] = res[i]
      end
    end
  else
    for x = 1, 4 do
      local vals = {}
      for i = 1, 4 do
        local y = d == "u" and i or (5 - i)
        vals[i] = grid[y][x]
      end
      local res, gn = process(vals)
      gain = gain + gn
      for i = 1, 4 do
        local y = d == "u" and i or (5 - i)
        if grid[y][x] ~= res[i] then moved = true end
        grid[y][x] = res[i]
      end
    end
  end
  return moved, gain
end

local function canMove()
  for y = 1, 4 do
    for x = 1, 4 do
      if grid[y][x] == 0 then return true end
      if x < 4 and grid[y][x] == grid[y][x + 1] then return true end
      if y < 4 and grid[y][x] == grid[y + 1][x] then return true end
    end
  end
  return false
end

local function center(v)
  local s = tostring(v)
  if #s >= CW then return s:sub(1, CW) end
  local l = math.floor((CW - #s) / 2)
  return string.rep(" ", l) .. s .. string.rep(" ", CW - #s - l)
end

local function draw()
  local mono = (UI and UI.mono and UI.mono()) or false
  g.setBackground(0) g.setForeground(0xFFFFFF)
  g.fill(1, 1, W0, H0, " ")
  g.set(ox, 1, cut(TR("2048   score ", "2048   得分 ") .. score .. TR("   best ", "   最高 ") .. best, W0))
  local sep = "+" .. string.rep("-", CW) .. "+" .. string.rep("-", CW) .. "+" .. string.rep("-", CW) .. "+" .. string.rep("-", CW) .. "+"
  for y = 1, 4 do
    local ry = oy + (y - 1) * 2
    g.setBackground(0) g.setForeground(0xFFFFFF)
    g.set(ox, ry, sep)
    g.set(ox, ry + 2, sep)
    local ty = ry + 1
    g.setBackground(0) g.setForeground(0xFFFFFF)
    g.set(ox, ty, "|")
    for x = 1, 4 do
      local v = grid[y][x]
      local bcol, fcol
      if mono then
        -- Low depth / monochrome screens: white numbers on black, the grid
        -- borders and the numbers themselves carry the layout.
        bcol, fcol = 0, 0xFFFFFF
      else
        local col = COLORS[v]
        if v == 0 then
          bcol, fcol = 0xCDC1B4, 0x776E65
        elseif col then
          bcol, fcol = col[1], col[2]
        else
          bcol, fcol = 0x3C3A32, 0xFFFFFF
        end
      end
      g.setBackground(bcol) g.setForeground(fcol)
      g.set(ox + 1 + (x - 1) * (CW + 1), ty, v == 0 and string.rep(" ", CW) or center(v))
      g.setBackground(0) g.setForeground(0xFFFFFF)
      g.set(ox + x * (CW + 1), ty, "|")
    end
  end
  g.setBackground(0) g.setForeground(0xFFFFFF)
  local my = oy + 9
  if msg ~= "" then g.set(ox, my, cut(msg, W0)) end
  g.set(ox, my + 1, TR("arrows/WASD move  r restart  q quit", "方向键/WASD 移动  r 重新开始  q 退出"))
  g.flush()
end

local function newgame()
  grid = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 } }
  score, msg, over, won = 0, "", false, false
  addTile()
  addTile()
end

D["2048"] = function(a)
  g = UI.canvas()
  newgame()
  draw()
  while true do
    local c, k = pk()
    if c or k then
      local d = dir(c, k)
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then
        break
      elseif ch == "r" then
        newgame()
        draw()
      elseif d and not over then
        local moved, gain = move(d)
        if moved then
          score = score + gain
          if score > best then best = score end
          addTile()
          if not won then
            for y = 1, 4 do
              for x = 1, 4 do
                if grid[y][x] >= 2048 then
                  won = true msg = TR("2048! keep going", "2048! 继续加油")
                end
              end
            end
          end
          if not canMove() then over = true msg = TR("game over - r restart  q quit", "游戏结束 - r 重新开始  q 退出") end
          draw()
        end
      end
    end
  end
  g.setBackground(0) g.setForeground(0xFFFFFF)
  clr()
  W(TR("2048: score ", "2048: 得分 ") .. score .. "\n")
end
