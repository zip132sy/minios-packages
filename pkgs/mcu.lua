-- mcu 1.3 - OpenComputers microcontroller / Mods device monitor (adds: mcu; deps: ui)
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

local function call(p, name, ...)
  local m = p and p[name]
  if not m then return nil end
  local r = { pcall(m, ...) }
  if not r[1] then return nil, tostring(r[2]) end
  return r[2], r[3]
end

local function eachComponent(fn)
  if not component or not component.list then return end
  local ok, it = pcall(function() return component.list() end)
  if not ok or not it then return end
  if type(it) == "function" then
    while true do
      local a, t = it()
      if not a then break end
      if fn(a, t) == true then break end
    end
  elseif type(it) == "table" then
    for a, t in pairs(it) do if fn(a, t) == true then break end end
  end
end

local function findMcu()
  local res
  eachComponent(function(a, t)
    if t == "microcontroller" then
      local ok, p = pcall(component.proxy, a)
      if ok and p then res = { addr = a, p = p, typ = t } return true end
    end
  end)
  if res then return res.addr, res.p end
  local m = fd("mods")
  if m then
    local dt = call(m, "getDeviceType")
    if dt == "microcontroller" then return (m.address or "mods"), m end
  end
end

local SIDES = { [0] = "down", [1] = "up", [2] = "north", [3] = "south", [4] = "west", [5] = "east" }

local function draw(addr, p, msg, screen)
  local running = call(p, "isRunning")
  local state = running == true and TR("RUNNING", "运行中") or (running == false and TR("STOPPED", "已停止") or "n/a")
  local err = call(p, "lastError")
  local out = {}
  local function add(s) out[#out + 1] = s end
  add(TR("Microcontroller @", "微控制器 @") .. cut(tostring(addr), W0 - 18))
  add(TR("State: ", "状态: ") .. state)
  if err and err ~= "" then add(TR("LastError: ", "最近错误: ") .. tostring(err)) else add(TR("LastError: -", "最近错误: -")) end
  add("")
  add(TR("Sides:", "侧面:"))
  for i = 0, 5 do
    local open = call(p, "isSideOpen", i)
    local lab = open == true and TR("OPEN", "打开") or (open == false and TR("closed", "关闭") or "n/a")
    add(string.format("  %d %-5s  %s", i, SIDES[i], lab))
  end
  add("")
  add(TR("s start/stop  0-5 toggle side  r refresh  q quit", "s 启动/停止  0-5 切换侧面  r 刷新  q 退出"))
  if msg and msg ~= "" then add(" " .. msg) end
  screen(out)
end

D.mcu = function()
  local addr, p = findMcu()
  if not p then W(TR("no microcontroller found\n", "未找到微控制器\n")) return end
  local screen = UI.screen()
  local msg = ""
  while true do
    draw(addr, p, msg, screen)
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif ch == "r" then msg = TR("refreshed", "已刷新")
      elseif ch == "s" then
        local running = call(p, "isRunning")
        if running then
          local ok, v, e = call(p, "stop")
          if v == false or (v == nil and e) then msg = TR("stop failed: ", "停止失败: ") .. tostring(e or v) else msg = TR("stopped", "已停止") end
        else
          local ok, v, e = call(p, "start")
          if v == false or (v == nil and e) then msg = TR("start failed: ", "启动失败: ") .. tostring(e or v) else msg = TR("started", "已启动") end
        end
      elseif ch >= "0" and ch <= "5" then
        local side = tonumber(ch)
        local open = call(p, "isSideOpen", side)
        local ok, v, e = call(p, "setSideOpen", side, not (open == true))
        if v == false or (v == nil and e) then
          msg = TR("side ", "侧面 ") .. side .. TR(" failed: ", " 操作失败: ") .. tostring(e or v)
        else
          msg = TR("side ", "侧面 ") .. side .. " " .. ((open == true) and TR("closed", "已关闭") or TR("opened", "已打开"))
        end
      end
    end
  end
  clr()
  W(TR("mcu: closed\n", "mcu: 已关闭\n"))
end
