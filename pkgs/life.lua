-- life 1.0 - Conway's Game of Life (adds: life; deps: ui)
-- Keys: space pause/resume, n step, r random, c clear, q quit
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()
local cols = W0
local rows = math.max(4, H0 - 2)

local function clr()
  if UI and UI.clear then UI.clear() else L() end
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local function randomCells(p)
  local cells = {}
  for y = 1, rows do
    local row = {}
    for x = 1, cols do row[x] = math.random() < p end
    cells[y] = row
  end
  return cells
end

local function clearCells()
  local cells = {}
  for y = 1, rows do
    local row = {}
    for x = 1, cols do row[x] = false end
    cells[y] = row
  end
  return cells
end

local function step(cells)
  local nextCells = {}
  for y = 1, rows do
    local row, up, dn = {}, cells[(y - 2) % rows + 1], cells[y % rows + 1]
    local same = cells[y]
    for x = 1, cols do
      local xm = (x - 2) % cols + 1
      local xp = x % cols + 1
      local n = 0
      if up[xm] then n = n + 1 end
      if up[x] then n = n + 1 end
      if up[xp] then n = n + 1 end
      if same[xm] then n = n + 1 end
      if same[xp] then n = n + 1 end
      if dn[xm] then n = n + 1 end
      if dn[x] then n = n + 1 end
      if dn[xp] then n = n + 1 end
      row[x] = same[x] and (n == 2 or n == 3) or (n == 3)
    end
    nextCells[y] = row
  end
  return nextCells
end

local function draw(cells, gen, auto)
  if g.setBackground then g.setBackground(0) end
  if g.setForeground then g.setForeground(0xFFFFFF) end
  local title = "Game of Life  gen " .. tostring(gen) .. "  " .. (auto and "running" or "paused")
  g.set(1, 1, title:sub(1, cols))
  for y = 1, rows do
    local line = {}
    local row = cells[y]
    for x = 1, cols do line[x] = row[x] and "#" or "." end
    g.set(1, y + 1, table.concat(line))
  end
  local help = "space pause  n step  r random  c clear  q quit"
  g.set(1, H0, help:sub(1, cols))
end

D.life = function()
  pcall(math.randomseed, math.floor(computer.uptime() * 1000) + 12345)
  local cells = randomCells(0.32)
  local gen = 0
  local auto = true
  local interval = 0.3
  local nextRun = computer.uptime() + interval
  clr()
  while true do
    draw(cells, gen, auto)
    local now = computer.uptime()
    local wt = auto and math.max(0, nextRun - now) or nil
    local ev, _, c, k = computer.pullSignal(wt)
    while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(wt) end
    if ev == "key_down" then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif ch == " " or c == 32 or k == 57 then
        auto = not auto
        nextRun = computer.uptime() + interval
      elseif ch == "n" then
        cells = step(cells)
        gen = gen + 1
      elseif ch == "r" then
        cells = randomCells(0.32)
        gen = 0
        nextRun = computer.uptime() + interval
      elseif ch == "c" then
        cells = clearCells()
        gen = 0
      end
    end
    if auto and ev ~= "key_down" then
      local t = computer.uptime()
      if t >= nextRun then
        cells = step(cells)
        gen = gen + 1
        nextRun = t + interval
      end
    end
  end
  if g.setBackground then g.setBackground(0) end
  if g.setForeground then g.setForeground(0xFFFFFF) end
  clr()
  W("life: closed\n")
end
