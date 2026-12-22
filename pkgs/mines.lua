-- mines 1.5 - minesweeper game with difficulty picker and flicker-free incremental redraw (adds: mines; deps: ui)
-- Usage: mines [easy|medium|hard]   (no argument opens the difficulty menu)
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

local function strw(s)
  if STRW then return STRW(s) end
  return #tostring(s or "")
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

local LEVELS = {
  easy = { 9, 9, 10 },
  medium = { 16, 16, 40 },
  hard = { 30, 16, 99 },
}
local LEVEL_ORDER = { "easy", "medium", "hard" }
local LEVEL_LABEL = {
  easy = { "Easy", "简单" },
  medium = { "Medium", "中等" },
  hard = { "Hard", "困难" },
}
local NUMCOL = {
  [1] = 0x5C9CFF,
  [2] = 0x4CD964,
  [3] = 0xFF5555,
  [4] = 0xC080FF,
  [5] = 0xFF9040,
  [6] = 0x40D0D0,
  [7] = 0xFFFFFF,
  [8] = 0xAAAAAA,
}

local nx, ny, nm, ox, oy, header
local mine, open, flag, near
local cx, cy = 1, 1
local placed, exploded, won, openedCount = false, false, false, 0

local function setup(name)
  local lv = LEVELS[name] or LEVELS.easy
  nx, ny, nm = lv[1], lv[2], lv[3]
  ox = math.max(1, math.floor((W0 - nx * 2) / 2) + 1)
  header = H0 >= ny + 3
  oy = header and 2 or 1
  mine, open, flag, near = {}, {}, {}, {}
  for y = 1, ny do
    mine[y], open[y], flag[y], near[y] = {}, {}, {}, {}
    for x = 1, nx do
      mine[y][x], open[y][x], flag[y][x], near[y][x] = false, false, false, 0
    end
  end
  cx, cy = 1, 1
  placed, exploded, won, openedCount = false, false, false, 0
end

local function place(sx, sy)
  placed = true
  local cells = {}
  for y = 1, ny do
    for x = 1, nx do
      if math.abs(x - sx) > 1 or math.abs(y - sy) > 1 then
        cells[#cells + 1] = { x, y }
      end
    end
  end
  for i = #cells, 2, -1 do
    local j = math.random(i)
    cells[i], cells[j] = cells[j], cells[i]
  end
  for i = 1, math.min(nm, #cells) do
    local p = cells[i]
    mine[p[2]][p[1]] = true
  end
  for y = 1, ny do
    for x = 1, nx do
      local n = 0
      for dy = -1, 1 do
        for dx = -1, 1 do
          if dx ~= 0 or dy ~= 0 then
            local xx, yy = x + dx, y + dy
            if xx >= 1 and xx <= nx and yy >= 1 and yy <= ny and mine[yy][xx] then
              n = n + 1
            end
          end
        end
      end
      near[y][x] = n
    end
  end
end

local function reveal(x, y)
  local stack = { { x, y } }
  while #stack > 0 do
    local p = table.remove(stack)
    local px, py = p[1], p[2]
    if px >= 1 and px <= nx and py >= 1 and py <= ny
      and not open[py][px] and not flag[py][px] then
      open[py][px] = true
      openedCount = openedCount + 1
      if mine[py][px] then
        exploded = true
        return
      elseif near[py][px] == 0 then
        for dy = -1, 1 do
          for dx = -1, 1 do
            if dx ~= 0 or dy ~= 0 then
              stack[#stack + 1] = { px + dx, py + dy }
            end
          end
        end
      end
    end
  end
end

local function action(x, y)
  if won or exploded or open[y][x] or flag[y][x] then return end
  if not placed then place(x, y) end
  reveal(x, y)
  if not exploded and openedCount == nx * ny - nm then won = true end
end

local function toggleFlag(x, y)
  if open[y][x] or won or exploded then return end
  flag[y][x] = not flag[y][x]
end

local function flagCount()
  local n = 0
  for y = 1, ny do
    for x = 1, nx do
      if flag[y][x] then n = n + 1 end
    end
  end
  return n
end

local cellCache, lastHeader, lastHelp = nil, nil, nil

local function draw(full)
  local mono = (UI and UI.mono and UI.mono()) or false
  local hy = oy + ny
  if hy > H0 then hy = H0 end
  local function putLine(y, txt)
    bg(0) fg(0xFFFFFF)
    local s = cut(txt, W0)
    local pad = W0 - strw(s)
    if pad > 0 then s = s .. string.rep(" ", pad) end
    g.set(1, y, s)
  end
  if full or not cellCache or cellCache.nx ~= nx or cellCache.ny ~= ny
    or cellCache.ox ~= ox or cellCache.oy ~= oy then
    bg(0) fg(0xFFFFFF)
    g.fill(1, 1, W0, H0, " ")
    cellCache = { nx = nx, ny = ny, ox = ox, oy = oy, cells = {} }
    lastHeader, lastHelp = nil, nil
  end
  if header then
    local htxt = TR("Mines ", "扫雷 ") .. nm .. TR("   flags ", "   旗子 ") .. flagCount() .. "/" .. nm
    if lastHeader ~= htxt then
      lastHeader = htxt
      putLine(1, htxt)
    end
  end
  for y = 1, ny do
    local crow = cellCache.cells[y]
    if not crow then crow = {} cellCache.cells[y] = crow end
    for x = 1, nx do
      local txt, fcol, bcol
      if mono then
        -- Low depth / monochrome screens: white on black, inverse video for
        -- the cursor; symbols (numbers, F, *, ##) replace color coding.
        fcol, bcol = 0xFFFFFF, 0
        if open[y][x] then
          if mine[y][x] then
            txt = " *"
          elseif near[y][x] > 0 then
            txt = " " .. near[y][x]
          else
            txt = "  "
          end
        elseif flag[y][x] then
          txt = " F"
        elseif exploded and mine[y][x] then
          txt = " *"
        elseif won and mine[y][x] then
          txt = " F"
        else
          txt = "##"
        end
        if x == cx and y == cy and not won and not exploded then
          bcol, fcol = 0xFFFFFF, 0
        end
      else
        if open[y][x] then
          if mine[y][x] then
            txt, fcol, bcol = " *", 0xFF4444, 0xA00000
          elseif near[y][x] > 0 then
            txt, fcol, bcol = " " .. near[y][x], NUMCOL[near[y][x]] or 0xFFFFFF, 0x222222
          else
            txt, fcol, bcol = "  ", 0xFFFFFF, 0x222222
          end
        elseif flag[y][x] then
          txt, fcol, bcol = " F", 0xFFFF00, 0x333333
        elseif exploded and mine[y][x] then
          txt, fcol, bcol = " *", 0xFF4444, 0xA00000
        elseif won and mine[y][x] then
          txt, fcol, bcol = " F", 0xFFFF00, 0x333333
        else
          txt, fcol, bcol = "##", 0xAAAAAA, 0x333333
        end
        if x == cx and y == cy and not won and not exploded then
          bcol = 0x556677
        end
      end
      local old = crow[x]
      if not old or old[1] ~= txt or old[2] ~= fcol or old[3] ~= bcol then
        crow[x] = { txt, fcol, bcol }
        bg(bcol) fg(fcol)
        g.set(ox + (x - 1) * 2, oy + y - 1, txt)
      end
    end
  end
  local help
  if exploded then
    help = TR("BOOM! r restart  m difficulty  q quit", "爆炸! r 重新开始  m 难度  q 退出")
  elseif won then
    help = TR("You win! r restart  m difficulty  q quit", "你赢了! r 重新开始  m 难度  q 退出")
  else
    help = TR("arrows move  enter open  f flag  r restart  m difficulty  q quit",
      "方向键 移动  回车 打开  f 插旗  r 重新开始  m 难度  q 退出")
  end
  if lastHelp ~= help then
    lastHelp = help
    putLine(hy, help)
  end
  bg(0) fg(0xFFFFFF)
end

local function pickLevel(cur)
  local mono = (UI and UI.mono and UI.mono()) or false
  local sel = 1
  for i, n in ipairs(LEVEL_ORDER) do
    if n == cur then sel = i break end
  end
  local msg = ""
  while true do
    bg(0) fg(0xFFFFFF)
    clr()
    g.fill(1, 1, W0, H0, " ")
    if mono then bg(0) fg(0xFFFFFF) else bg(0) fg(0x9CDCFE) end
    g.set(1, 1, cut(TR("Minesweeper - select difficulty", "扫雷 - 选择难度"), W0))
    for i, n in ipairs(LEVEL_ORDER) do
      local lv = LEVELS[n]
      local label = TR(LEVEL_LABEL[n][1], LEVEL_LABEL[n][2])
      local txt = string.format("%s %d. %-6s  %2dx%-2d  %2d %s",
        i == sel and ">" or " ", i, label, lv[1], lv[2], lv[3], TR("mines", "雷"))
      if i == sel then
        if mono then bg(0xFFFFFF) fg(0) else bg(0x2563EB) fg(0xFFFFFF) end
      else
        if mono then bg(0) fg(0xFFFFFF) else bg(0) fg(0xE6EDF3) end
      end
      g.set(1, 2 + i, cut(" " .. txt, W0))
    end
    bg(0) fg(0xFFFFFF)
    if msg ~= "" then
      if not mono then fg(0xFF6B6B) end
      g.set(1, 3 + #LEVEL_ORDER, cut(msg, W0))
      fg(0xFFFFFF)
    end
    g.set(1, 4 + #LEVEL_ORDER, cut(TR("up/down select   enter or 1-3 choose   q cancel",
      "上下键选择  回车或 1-3 确认  q 取消"), W0))
    local c, k = pk()
    local ch = chof(c)
    if k == 1 or c == 1 or c == 27 or ch == "q" then return nil end
    local chosen = false
    if k == 200 or c == 200 or ch == "w" then
      sel = sel > 1 and sel - 1 or #LEVEL_ORDER
    elseif k == 208 or c == 208 or ch == "s" then
      sel = sel < #LEVEL_ORDER and sel + 1 or 1
    elseif ch == "1" or ch == "e" then sel = 1 chosen = true
    elseif ch == "2" or ch == "m" then sel = 2 chosen = true
    elseif ch == "3" or ch == "h" then sel = 3 chosen = true
    elseif k == 28 or k == 156 or c == 13 or c == 28 or c == 32 or k == 57 then
      chosen = true
    end
    if chosen then
      local name = LEVEL_ORDER[sel]
      local lv = LEVELS[name]
      if lv[1] * 2 > W0 or lv[2] + 2 > H0 then
        msg = TR("screen too small for this level", "屏幕太小，无法使用该难度")
      else
        return name
      end
    end
  end
end

D.mines = function(a)
  local arg = (a or ""):lower():match("^%s*(%S*)") or ""
  local name
  if LEVELS[arg] then
    name = arg
  else
    name = pickLevel(nil)
    if not name then return end
  end
  local lv = LEVELS[name]
  if lv[1] * 2 > W0 or lv[2] + 2 > H0 then
    W(TR("scr small\n", "屏幕太小\n"))
    return
  end
  clr()
  setup(name)
  draw(true)
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then
        break
      elseif ch == "r" then
        setup(name)
        draw(true)
      elseif ch == "m" then
        local pick = pickLevel(name)
        if pick then
          name = pick
          setup(name)
        end
        clr()
        draw(true)
      elseif exploded or won then
        -- wait for restart or quit
      elseif k == 200 or c == 200 or ch == "w" then
        if cy > 1 then cy = cy - 1 draw() end
      elseif k == 208 or c == 208 or ch == "s" then
        if cy < ny then cy = cy + 1 draw() end
      elseif k == 203 or c == 203 or ch == "a" then
        if cx > 1 then cx = cx - 1 draw() end
      elseif k == 205 or c == 205 or ch == "d" then
        if cx < nx then cx = cx + 1 draw() end
      elseif ch == "f" then
        toggleFlag(cx, cy)
        draw()
      elseif c == 32 or c == 57 or k == 57 or k == 28 or k == 156 or c == 13 or c == 28 then
        action(cx, cy)
        draw()
      end
    end
  end
  bg(0) fg(0xFFFFFF)
  clr()
  if exploded then W(TR("mines: boom\n", "mines: 爆炸\n"))
  elseif won then W(TR("mines: win\n", "mines: 胜利\n"))
  else W(TR("mines: closed\n", "mines: 已关闭\n")) end
end
