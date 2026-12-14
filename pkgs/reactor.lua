-- reactor 1.0 - reactor monitor and control (adds: reactor; deps: ui)
-- Usage: reactor [component-address]
-- Works with Big Reactors / Extreme Reactors (br_reactor) and other OC reactor
-- components exposing the same getter methods.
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

local function num(v)
  if type(v) ~= "number" then return "n/a" end
  local a = math.abs(v)
  if a >= 1e9 then return string.format("%.2fG", v / 1e9) end
  if a >= 1e6 then return string.format("%.2fM", v / 1e6) end
  if a >= 1e4 then return string.format("%.1fK", v / 1e3) end
  return string.format("%.0f", v)
end

local function bar(p)
  if not p then return "" end
  if p < 0 then p = 0 elseif p > 100 then p = 100 end
  local n = math.floor(p * 20 / 100 + 0.5)
  return "[" .. string.rep("#", n) .. string.rep("-", 20 - n) .. "] " .. string.format("%.0f%%", p)
end

local function amount(a, b)
  if type(a) == "number" and type(b) == "number" and b > 0 then
    return num(a) .. " / " .. num(b), bar(a / b * 100)
  elseif type(a) == "number" then
    return num(a), ""
  elseif type(b) == "number" then
    return "n/a / " .. num(b), ""
  end
  return "n/a", ""
end

local function draw(p, addr, typ, msg)
  clr()
  local act = call(p, "isActive")
  if act == nil then act = call(p, "getActive") end
  local state = act == true and "ACTIVE" or (act == false and "OFF" or "n/a")
  local out = {}
  local function add(s) out[#out + 1] = s end
  add("Reactor " .. tostring(typ) .. " @" .. tostring(addr) .. "  [" .. state .. "]")
  local es = call(p, "getEnergyStored") or call(p, "getEnergy")
  local ec = call(p, "getEnergyCapacity") or call(p, "getMaxEnergyStored")
  local ev, eb = amount(es, ec)
  add(string.format("%-11s%s  %s", "Energy", ev, eb))
  local fuel = call(p, "getFuelAmount") or call(p, "getFuel")
  local fmax = call(p, "getFuelAmountMax") or call(p, "getFuelMax")
  local fv, fb = amount(fuel, fmax)
  add(string.format("%-11s%s  %s", "Fuel", fv, fb))
  local waste = call(p, "getWasteAmount")
  local wmax = call(p, "getWasteAmountMax")
  if waste ~= nil or wmax ~= nil then
    local wv, wb = amount(waste, wmax)
    add(string.format("%-11s%s  %s", "Waste", wv, wb))
  end
  local ft = call(p, "getFuelTemperature") or call(p, "getTemperature")
  local ct = call(p, "getCasingTemperature")
  add(string.format("%-11s%s", "Fuel temp", type(ft) == "number" and (num(ft) .. " C") or "n/a"))
  add(string.format("%-11s%s", "Casing temp", type(ct) == "number" and (num(ct) .. " C") or "n/a"))
  local heat = call(p, "getReactorHeat") or call(p, "getHeat")
  local hmax = call(p, "getMaxHeat") or call(p, "getReactorHeatMax") or call(p, "getHeatMax")
  if heat ~= nil or hmax ~= nil then
    local hv, hb = amount(heat, hmax)
    add(string.format("%-11s%s  %s", "Heat", hv, hb))
  end
  local prod = call(p, "getEnergyProducedLastTick") or call(p, "getPowerOutput") or call(p, "getOutput")
  add(string.format("%-11s%s", "Output", type(prod) == "number" and (num(prod) .. " RF/t") or "n/a"))
  local rods = call(p, "getNumberOfControlRods") or call(p, "getControlRodCount")
  if type(rods) == "number" then
    local sum, n = 0, 0
    for i = 0, rods - 1 do
      local v = call(p, "getControlRodLevel", i)
      if type(v) == "number" then sum = sum + v n = n + 1 end
    end
    local s = "rods " .. num(rods)
    if n > 0 then s = s .. string.format("  avg %s%%", num(sum / n)) end
    add(s)
  end
  if msg and msg ~= "" then add(msg) end
  add("t toggle active   r refresh   q quit")
  for i = 1, math.min(#out, H0) do
    W(out[i]:sub(1, W0) .. "\n")
  end
end

D.reactor = function(a)
  local addr, p, typ = find("reactor", a)
  if not p then W("no reactor\n") return end
  clr()
  local msg = ""
  while true do
    draw(p, addr, typ, msg)
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if ch == "t" then
        local act = call(p, "isActive")
        if act == nil then act = call(p, "getActive") end
        if type(p.setActive) == "function" then
          local ok, r = pcall(p.setActive, not act)
          msg = ok and r ~= false and "toggled" or "toggle failed"
        else
          msg = "no setActive"
        end
      end
    end
  end
  clr()
  W("reactor: closed\n")
end
