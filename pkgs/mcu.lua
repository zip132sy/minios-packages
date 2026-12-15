-- mcu 1.0 - OpenComputers microcontroller / Mods device monitor (adds: mcu; deps: ui)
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
  local state = running == true and "RUNNING" or (running == false and "STOPPED" or "n/a")
  local err = call(p, "lastError")
  W(("Microcontroller @" .. tostring(addr):sub(1, W0 - 18)):sub(1, W0) .. "\n")
  W(("State: " .. state):sub(1, W0) .. "\n")
  if err and err ~= "" then W(("LastError: " .. tostring(err)):sub(1, W0 - 1) .. "\n") else W("LastError: -\n") end
  W("\nSides:\n")
  for i = 0, 5 do
    local open = call(p, "isSideOpen", i)
    local lab = open == true and "OPEN" or (open == false and "closed" or "n/a")
    W(string.format("  %d %-5s  %s\n", i, SIDES[i], lab))
  end
  W("\ns start/stop  0-5 toggle side  r refresh  q quit\n")
  if msg and msg ~= "" then W((" " .. msg):sub(1, W0) .. "\n") end
end

D.mcu = function()
  local addr, p = findMcu()
  if not p then W("no microcontroller found\n") return end
  local msg = ""
  clr()
  while true do
    draw(addr, p, msg)
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif ch == "r" then msg = "refreshed"
      elseif ch == "s" then
        local running = call(p, "isRunning")
        if running then
          local ok, v, e = call(p, "stop")
          if v == false or (v == nil and e) then msg = "stop failed: " .. tostring(e or v) else msg = "stopped" end
        else
          local ok, v, e = call(p, "start")
          if v == false or (v == nil and e) then msg = "start failed: " .. tostring(e or v) else msg = "started" end
        end
      elseif ch >= "0" and ch <= "5" then
        local side = tonumber(ch)
        local open = call(p, "isSideOpen", side)
        local ok, v, e = call(p, "setSideOpen", side, not (open == true))
        if v == false or (v == nil and e) then
          msg = "side " .. side .. " failed: " .. tostring(e or v)
        else
          msg = "side " .. side .. " " .. ((open == true) and "closed" or "opened")
        end
      end
    end
  end
  clr()
  W("mcu: closed\n")
end
