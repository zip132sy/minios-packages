-- reactor 1.4 - reactor monitor and control (adds: reactor; deps: ui)
-- Usage: reactor [component-address]
-- Works with Big Reactors / Extreme Reactors (br_reactor) and other OC reactor
-- components exposing the same getter methods.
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

local function draw(p, addr, typ, msg, screen)
  local act = call(p, "isActive")
  if act == nil then act = call(p, "getActive") end
  local state = act == true and TR("ACTIVE", "运行中") or (act == false and TR("OFF", "关闭") or "n/a")
  local out = {}
  local function add(s) out[#out + 1] = s end
  add(TR("Reactor ", "反应堆 ") .. tostring(typ) .. " @" .. tostring(addr) .. "  [" .. state .. "]")
  local es = call(p, "getEnergyStored") or call(p, "getEnergy")
  local ec = call(p, "getEnergyCapacity") or call(p, "getMaxEnergyStored")
  local ev, eb = amount(es, ec)
  add(string.format("%-11s%s  %s", TR("Energy", "能量"), ev, eb))
  local fuel = call(p, "getFuelAmount") or call(p, "getFuel")
  local fmax = call(p, "getFuelAmountMax") or call(p, "getFuelMax")
  local fv, fb = amount(fuel, fmax)
  add(string.format("%-11s%s  %s", TR("Fuel", "燃料"), fv, fb))
  local waste = call(p, "getWasteAmount")
  local wmax = call(p, "getWasteAmountMax")
  if waste ~= nil or wmax ~= nil then
    local wv, wb = amount(waste, wmax)
    add(string.format("%-11s%s  %s", TR("Waste", "废料"), wv, wb))
  end
  local ft = call(p, "getFuelTemperature") or call(p, "getTemperature")
  local ct = call(p, "getCasingTemperature")
  add(string.format("%-11s%s", TR("Fuel temp", "燃料温度"), type(ft) == "number" and (num(ft) .. TR(" C", " °C")) or "n/a"))
  add(string.format("%-11s%s", TR("Casing temp", "外壳温度"), type(ct) == "number" and (num(ct) .. TR(" C", " °C")) or "n/a"))
  local heat = call(p, "getReactorHeat") or call(p, "getHeat")
  local hmax = call(p, "getMaxHeat") or call(p, "getReactorHeatMax") or call(p, "getHeatMax")
  if heat ~= nil or hmax ~= nil then
    local hv, hb = amount(heat, hmax)
    add(string.format("%-11s%s  %s", TR("Heat", "热量"), hv, hb))
  end
  local prod = call(p, "getEnergyProducedLastTick") or call(p, "getPowerOutput") or call(p, "getOutput")
  add(string.format("%-11s%s", TR("Output", "输出"), type(prod) == "number" and (num(prod) .. TR(" RF/t", " RF/t")) or "n/a"))
  local rods = call(p, "getNumberOfControlRods") or call(p, "getControlRodCount")
  if type(rods) == "number" then
    local sum, n = 0, 0
    for i = 0, rods - 1 do
      local v = call(p, "getControlRodLevel", i)
      if type(v) == "number" then sum = sum + v n = n + 1 end
    end
    local s = TR("rods ", "控制棒 ") .. num(rods)
    if n > 0 then s = s .. TR("  avg %s%%", "  平均 %s%%", num(sum / n)) end
    add(s)
  end
  if msg and msg ~= "" then add(msg) end
  add(TR("t toggle active   r refresh   q quit", "t 切换开关   r 刷新   q 退出"))
  screen(out)
end

D.reactor = function(a)
  local addr, p, typ = find("reactor", a)
  if not p then W(TR("no reactor\n", "未找到反应堆\n")) return end
  local screen = UI.screen()
  local msg = ""
  while true do
    draw(p, addr, typ, msg, screen)
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if ch == "t" then
        local act = call(p, "isActive")
        if act == nil then act = call(p, "getActive") end
        if p.setActive then
          local ok, r = pcall(p.setActive, not act)
          msg = ok and r ~= false and TR("toggled", "已切换") or TR("toggle failed", "切换失败")
        else
          msg = TR("no setActive", "无 setActive")
        end
      end
    end
  end
  clr()
  W(TR("reactor: closed\n", "reactor: 已关闭\n"))
end
