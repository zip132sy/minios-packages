-- calendar 1.3 - month calendar viewer (adds: calendar; deps: ui)
-- Usage: calendar [month year]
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

local MONTHS = {
  { "January", "一月" }, { "February", "二月" }, { "March", "三月" },
  { "April", "四月" }, { "May", "五月" }, { "June", "六月" },
  { "July", "七月" }, { "August", "八月" }, { "September", "九月" },
  { "October", "十月" }, { "November", "十一月" }, { "December", "十二月" },
}

local function daysIn(y, m)
  local dm = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
  if m == 2 and ((y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0) then return 29 end
  return dm[m] or 30
end

-- Sakamoto's algorithm; returns 0 for Sunday .. 6 for Saturday.
local function weekday(y, m, d)
  local t = { 0, 3, 2, 5, 0, 3, 5, 1, 4, 6, 2, 4 }
  if m < 3 then y = y - 1 end
  return (y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400) + t[m] + d) % 7
end

D.calendar = function(a)
  local ty, tm, td
  if os and os.date then
    local ok, d = pcall(os.date, "*t")
    if ok and type(d) == "table" and d.year then
      ty, tm, td = d.year, d.month, d.day
    end
  end
  local am, ay = (a or ""):match("^%s*(%d+)%s+(%d+)")
  local y = tonumber(ay) or ty or 2026
  local m = tonumber(am) or tm or 1
  if m < 1 or m > 12 then m = tm or 1 end

  local function norm()
    while m < 1 do m = m + 12 y = y - 1 end
    while m > 12 do m = m - 12 y = y + 1 end
  end
  norm()

  local screen = UI.screen()
  local function draw()
    local today = (ty and y == ty and m == tm) and td or nil
    local out = {}
    local function add(s) out[#out + 1] = s end
    add(TR("  %s %d", "  %s %d", TR(MONTHS[m][1], MONTHS[m][2]), y))
    add("")
    add(TR(" Su Mo Tu We Th Fr Sa", " 日 一 二 三 四 五 六"))
    local first = weekday(y, m, 1)
    local n = daysIn(y, m)
    local line = ""
    for _ = 1, first do line = line .. "   " end
    for d = 1, n do
      if d == today then
        line = line .. string.format("%2d*", d)
      else
        line = line .. string.format("%2d ", d)
      end
      if (first + d) % 7 == 0 or d == n then
        add(line)
        line = ""
      end
    end
    add("")
    if today then
      add(TR("Today: %04d-%02d-%02d", "今天: %04d-%02d-%02d", ty, tm, td))
    end
    add(TR("arrows month/year   t today   q quit", "方向键 切换月份/年份   t 今天   q 退出"))
    screen(out)
  end

  while true do
    draw()
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if k == 203 or c == 203 then m = m - 1 norm()
      elseif k == 205 or c == 205 then m = m + 1 norm()
      elseif k == 200 or c == 200 then y = y - 1
      elseif k == 208 or c == 208 then y = y + 1
      elseif ch == "t" then
        if ty then y, m = ty, tm end
      end
    end
  end
  clr()
  W(TR("calendar: closed\n", "日历: 已关闭\n"))
end
