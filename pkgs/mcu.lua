-- mcu 1.2 - OpenComputers microcontroller / Mods device monitor (adds: mcu; deps: ui)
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

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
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

local function draw(addr, p, msg)
  clr()
  local running = call(p, "isRunning")
  local state = running == true and TR("RUNNING", "运行中") or (running == false and TR("STOPPED", "已停止") or "n/a")
  local err = call(p, "lastError")
  W(cut(TR("Microcontroller @", "微控制器 @") .. cut(tostring(addr), W0 - 18), W0) .. "\n")
  W(cut(TR("State: ", "状态: ") .. state, W0) .. "\n")
  if err and err ~= "" then W(cut(TR("LastError: ", "最近错误: ") .. tostring(err), W0 - 1) .. "\n") else W(TR("LastError: -\n", "最近错误: -\n")) end
  W(TR("\nSides:\n", "\n侧面:\n"))
  for i = 0, 5 do
    local open = call(p, "isSideOpen", i)
    local lab = open == true and TR("OPEN", "打开") or (open == false and TR("closed", "关闭") or "n/a")
    W(string.format("  %d %-5s  %s\n", i, SIDES[i], lab))
  end
  W(TR("\ns start/stop  0-5 toggle side  r refresh  q quit\n", "\ns 启动/停止  0-5 切换侧面  r 刷新  q 退出\n"))
  if msg and msg ~= "" then W(cut(" " .. msg, W0) .. "\n") end
end

D.mcu = function()
  local addr, p = findMcu()
  if not p then W(TR("no microcontroller found\n", "未找到微控制器\n")) return end
  local msg = ""
  clr()
  while true do
    draw(addr, p, msg)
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
