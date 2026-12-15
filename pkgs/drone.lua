-- drone 1.2 - remote control panel for OC drones (adds: drone; deps: ui)
-- Usage: drone [component-address]
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()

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
  if not m then return label .. ": n/a" end
  local r = { pcall(m, ...) }
  if not r[1] then return label .. ": err" end
  local v = r[2]
  if v == false then return label .. ": fail" end
  if v == nil then
    local e = r[3]
    if e then return label .. ": " .. tostring(e) end
    return label .. ": ok"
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

local function draw(p, addr, typ, msg)
  clr()
  local out = {}
  local function add(s) out[#out + 1] = s end
  local name = call(p, "name")
  add("Drone " .. tostring(type(name) == "string" and name or typ) .. " @" .. tostring(addr))
  local st = call(p, "getStatusText")
  if type(st) == "string" and st ~= "" then add(string.format("%-9s%s", "Status", st)) end
  local e, em = energyOf(p)
  if type(e) == "number" then
    local pct = (type(em) == "number" and em > 0) and math.floor(e * 100 / em) or nil
    add(string.format("%-9s%d / %d%s", "Energy", math.floor(e),
      type(em) == "number" and math.floor(em) or 0,
      pct and (" (" .. pct .. "%)") or ""))
  else
    add(string.format("%-9s%s", "Energy", "n/a"))
  end
  local v = call(p, "getVelocity")
  local vm = call(p, "getMaxVelocity")
  add(string.format("%-9s%s / %s m/s", "Velocity", fnum(v), fnum(vm)))
  add(string.format("%-9s%s m", "Offset", fnum(call(p, "getOffset"))))
  add(string.format("%-9s%s m/s2", "Accel", fnum(call(p, "getAcceleration"))))
  add(string.format("%-9s%s", "Light", hex(call(p, "getLightColor"))))
  if msg and msg ~= "" then add("Last  " .. msg:sub(1, math.max(1, W0 - 6))) end
  add("arrows/wasd move   u up   j down   +/- accel")
  add("e dig   t use   p place   k suck   g drop")
  add("r refresh   q quit")
  for i = 1, math.min(#out, H0) do
    W(out[i]:sub(1, W0) .. "\n")
  end
end

D.drone = function(a)
  local addr, p, typ = find("drone", a)
  if not p then W("no drone\n") return end
  clr()
  local msg = ""
  while true do
    draw(p, addr, typ, msg)
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if k == 200 or c == 200 or ch == "w" then msg = run(p, "north", "move", 0, 0, -1)
      elseif k == 208 or c == 208 or ch == "s" then msg = run(p, "south", "move", 0, 0, 1)
      elseif k == 203 or c == 203 or ch == "a" then msg = run(p, "west", "move", -1, 0, 0)
      elseif k == 205 or c == 205 or ch == "d" then msg = run(p, "east", "move", 1, 0, 0)
      elseif ch == "u" then msg = run(p, "up", "move", 0, 1, 0)
      elseif ch == "j" then msg = run(p, "down", "move", 0, -1, 0)
      elseif ch == "=" or ch == "+" then
        local a0 = call(p, "getAcceleration")
        if type(a0) == "number" then msg = run(p, "accel", "setAcceleration", a0 + 1)
        else msg = "accel: n/a" end
      elseif ch == "-" then
        local a0 = call(p, "getAcceleration")
        if type(a0) == "number" then msg = run(p, "accel", "setAcceleration", math.max(0, a0 - 1))
        else msg = "accel: n/a" end
      elseif ch == "e" then msg = run(p, "dig", "swing", 3)
      elseif ch == "t" then msg = run(p, "use", "use", 3)
      elseif ch == "p" then msg = run(p, "place", "place", 3)
      elseif ch == "k" then msg = run(p, "suck", "suck", 3)
      elseif ch == "g" then msg = run(p, "drop", "drop", 3, 64)
      end
    end
  end
  clr()
  W("drone: closed\n")
end
