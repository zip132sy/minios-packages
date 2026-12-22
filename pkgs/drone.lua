-- drone 1.5 - remote control panel for OC drones (adds: drone; deps: ui)
-- Usage: drone [component-address]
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

local function eachComponent(fn)
  if not component.list then return end
  local ok, it = pcall(function() return component.list() end)
  if not ok or not it then return end
  if type(it) == "function" then
    while true do
      local a, t = it()
      if not a then break end
      if fn(a, t) == true then break end
    end
  elseif type(it) == "table" then
    for a, t in pairs(it) do
      if fn(a, t) == true then break end
    end
  end
end

local function find(kind, arg)
  arg = (arg or ""):match("^%s*(%S*)") or ""
  if arg ~= "" then
    local ok, p = pcall(component.proxy, arg)
    if ok and p then return arg, p, arg end
  end
  local res
  eachComponent(function(a, t)
    if not res and type(t) == "string" and t:lower():find(kind, 1, true) then
      local ok, p = pcall(component.proxy, a)
      if ok and p then
        res = { addr = a, proxy = p, typ = t }
        return true
      end
    end
  end)
  if res then return res.addr, res.proxy, res.typ end
end

local function call(p, name, ...)
  local m = p[name]
  if not m then return nil end
  local ok, r = pcall(m, ...)
  if ok then return r end
end

local function run(p, label, name, ...)
  local m = p[name]
  if not m then return label .. TR(": n/a", ": 不可用") end
  local r = { pcall(m, ...) }
  if not r[1] then return label .. TR(": err", ": 错误") end
  local v = r[2]
  if v == false then return label .. TR(": fail", ": 失败") end
  if v == nil then
    local e = r[3]
    if e then return label .. ": " .. tostring(e) end
    return label .. TR(": ok", ": 成功")
  end
  return label .. ": " .. tostring(v)
end

local function hex(v)
  if type(v) ~= "number" then return "n/a" end
  return string.format("0x%06X", math.floor(v) % 0x1000000)
end

local function fnum(v, fmt)
  if type(v) ~= "number" then return "n/a" end
  return string.format(fmt or "%.1f", v)
end

local function energyOf(p)
  local e = call(p, "energy")
  if type(e) == "number" then return e, call(p, "maxEnergy") end
  local mp = fd("mods")
  if mp and mp.getEnergy then
    local ok, a, b = pcall(mp.getEnergy)
    if ok and type(a) == "number" then
      if type(b) ~= "number" then b = call(mp, "getMaxEnergy") end
      return a, b
    end
  end
  if computer and computer.energy then
    local ok, ce = pcall(computer.energy)
    if ok and type(ce) == "number" then
      local cm
      if computer.maxEnergy then
        local okm, v = pcall(computer.maxEnergy)
        if okm and type(v) == "number" then cm = v end
      end
      return ce, cm
    end
  end
end

local function draw(p, addr, typ, msg, screen)
  local out = {}
  local function add(s) out[#out + 1] = s end
  local name = call(p, "name")
  add(TR("Drone ", "无人机 ") .. tostring(type(name) == "string" and name or typ) .. " @" .. tostring(addr))
  local st = call(p, "getStatusText")
  if type(st) == "string" and st ~= "" then add(string.format("%-9s%s", TR("Status", "状态"), st)) end
  local e, em = energyOf(p)
  if type(e) == "number" then
    local pct = (type(em) == "number" and em > 0) and math.floor(e * 100 / em) or nil
    add(string.format("%-9s%d / %d%s", TR("Energy", "能量"), math.floor(e),
      type(em) == "number" and math.floor(em) or 0,
      pct and (" (" .. pct .. "%)") or ""))
  else
    add(string.format("%-9s%s", TR("Energy", "能量"), "n/a"))
  end
  local v = call(p, "getVelocity")
  local vm = call(p, "getMaxVelocity")
  add(string.format("%-9s%s / %s" .. TR(" m/s", " 米/秒"), TR("Velocity", "速度"), fnum(v), fnum(vm)))
  add(string.format("%-9s%s" .. TR(" m", " 米"), TR("Offset", "偏移"), fnum(call(p, "getOffset"))))
  add(string.format("%-9s%s" .. TR(" m/s2", " 米/秒2"), TR("Accel", "加速度"), fnum(call(p, "getAcceleration"))))
  add(string.format("%-9s%s", TR("Light", "灯光"), hex(call(p, "getLightColor"))))
  if msg and msg ~= "" then add(TR("Last  ", "最近  ") .. cut(msg, math.max(1, W0 - 6))) end
  add(TR("arrows/wasd move   u up   j down   +/- accel", "方向键/wasd 移动   u 上升   j 下降   +/- 加速度"))
  add(TR("e dig   t use   p place   k suck   g drop", "e 挖掘   t 使用   p 放置   k 吸取   g 丢弃"))
  add(TR("r refresh   q quit", "r 刷新   q 退出"))
  screen(out)
end

D.drone = function(a)
  local addr, p, typ = find("drone", a)
  if not p then W(TR("no drone\n", "未找到无人机\n")) return end
  local screen = UI.screen()
  local msg = ""
  while true do
    draw(p, addr, typ, msg, screen)
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if k == 200 or c == 200 or ch == "w" then msg = run(p, TR("north", "北"), "move", 0, 0, -1)
      elseif k == 208 or c == 208 or ch == "s" then msg = run(p, TR("south", "南"), "move", 0, 0, 1)
      elseif k == 203 or c == 203 or ch == "a" then msg = run(p, TR("west", "西"), "move", -1, 0, 0)
      elseif k == 205 or c == 205 or ch == "d" then msg = run(p, TR("east", "东"), "move", 1, 0, 0)
      elseif ch == "u" then msg = run(p, TR("up", "上"), "move", 0, 1, 0)
      elseif ch == "j" then msg = run(p, TR("down", "下"), "move", 0, -1, 0)
      elseif ch == "=" or ch == "+" then
        local a0 = call(p, "getAcceleration")
        if type(a0) == "number" then msg = run(p, TR("accel", "加速度"), "setAcceleration", a0 + 1)
        else msg = TR("accel: n/a", "加速度: 不可用") end
      elseif ch == "-" then
        local a0 = call(p, "getAcceleration")
        if type(a0) == "number" then msg = run(p, TR("accel", "加速度"), "setAcceleration", math.max(0, a0 - 1))
        else msg = TR("accel: n/a", "加速度: 不可用") end
      elseif ch == "e" then msg = run(p, TR("dig", "挖掘"), "swing", 3)
      elseif ch == "t" then msg = run(p, TR("use", "使用"), "use", 3)
      elseif ch == "p" then msg = run(p, TR("place", "放置"), "place", 3)
      elseif ch == "k" then msg = run(p, TR("suck", "吸取"), "suck", 3)
      elseif ch == "g" then msg = run(p, TR("drop", "丢弃"), "drop", 3, 64)
      end
    end
  end
  clr()
  W(TR("drone: closed\n", "drone: 已关闭\n"))
end
