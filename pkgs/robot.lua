-- robot 1.0 - remote control panel for OC robots (adds: robot; deps: ui)
-- Usage: robot [component-address]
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
  if type(m) ~= "function" then return nil end
  local ok, r = pcall(m, ...)
  if ok then return r end
end

-- Run a component method and describe the result for the status line.
local function run(p, label, name, ...)
  local m = p[name]
  if type(m) ~= "function" then return label .. ": n/a" end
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

local function draw(p, addr, typ, msg)
  clr()
  local out = {}
  local function add(s) out[#out + 1] = s end
  local name = call(p, "name")
  add("Robot " .. tostring(type(name) == "string" and name or typ) .. " @" .. tostring(addr))
  local e = call(p, "energy")
  local em = call(p, "maxEnergy")
  if type(e) == "number" then
    local pct = (type(em) == "number" and em > 0) and math.floor(e * 100 / em) or nil
    add(string.format("%-10s%d / %d%s", "Energy", math.floor(e),
      type(em) == "number" and math.floor(em) or 0,
      pct and (" (" .. pct .. "%)") or ""))
  else
    add(string.format("%-10s%s", "Energy", "n/a"))
  end
  local inv = call(p, "inventorySize")
  local slot = call(p, "selectedSlot")
  local slots = type(inv) == "number" and tostring(math.floor(inv)) or "n/a"
  if type(slot) == "number" then slots = slots .. " (slot " .. math.floor(slot) .. ")" end
  add(string.format("%-10s%s", "Slots", slots))
  local dur = "n/a"
  if type(p.durability) == "function" then
    local ok, d, err = pcall(p.durability)
    if ok and type(d) == "number" then dur = tostring(d)
    elseif ok and err then dur = tostring(err) end
  end
  add(string.format("%-10s%s", "Tool", dur))
  add(string.format("%-10s%s", "Light", hex(call(p, "getLightColor"))))
  if msg and msg ~= "" then add("Last  " .. msg:sub(1, math.max(1, W0 - 6))) end
  add("arrows/wasd move and turn   u up   j down")
  add("e dig   t use   p place   k suck   g drop")
  add("r refresh   q quit")
  for i = 1, math.min(#out, H0) do
    W(out[i]:sub(1, W0) .. "\n")
  end
end

D.robot = function(a)
  local addr, p, typ = find("robot", a)
  if not p then W("no robot\n") return end
  clr()
  local msg = ""
  while true do
    draw(p, addr, typ, msg)
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if k == 200 or c == 200 or ch == "w" then msg = run(p, "fwd", "move", 3)
      elseif k == 208 or c == 208 or ch == "s" then msg = run(p, "back", "move", 2)
      elseif k == 203 or c == 203 or ch == "a" then msg = run(p, "left", "turn", false)
      elseif k == 205 or c == 205 or ch == "d" then msg = run(p, "right", "turn", true)
      elseif ch == "u" then msg = run(p, "up", "move", 1)
      elseif ch == "j" then msg = run(p, "down", "move", 0)
      elseif ch == "e" then msg = run(p, "dig", "swing", 3)
      elseif ch == "t" then msg = run(p, "use", "use", 3)
      elseif ch == "p" then msg = run(p, "place", "place", 3)
      elseif ch == "k" then msg = run(p, "suck", "suck", 3)
      elseif ch == "g" then msg = run(p, "drop", "drop", 3, 64)
      end
    end
  end
  clr()
  W("robot: closed\n")
end
