-- robot 2.12 - robot center: install EFI, control local/remote robots and drones,
-- realtime energy/coordinates/light/speed, online status, direct control keys
-- (detect/compare/inventory/recipes/craft/light/status/strafe/slot/facing/goto),
-- command console, goto, Lua scripts and waypoints, packed modem replies for OC's 8-arg limit;
-- v4 firmware addresses commands to the target modem so nearby devices ignore them;
-- the device list repeats discovery pings and keeps all known remote devices (offline too);
-- pages render incrementally through gpu only changed rows and wait for real key_down
-- events (OC-Emulator heartbeat ticks returning nil no longer trigger redraws) (deps: ui)
-- Main menu:
--   1. Install EFI  - build the MR1 firmware for robots/drones and flash EEPROM
--   2. Control      - discover local and remote robots/drones and pick one
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()

local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local function craftGuide()
  return TR(
    "Real OpenComputers crafting:\n1. Install the Crafting Upgrade on the robot/drone.\n2. Place ingredients in the top-left 3x3 inventory slots (same layout as a crafting table).\n3. Use craft / press m and enter the count (e.g. 1 or 2), or call craft(..., count) in scripts.\nReal OC has no recipe-list query API.",
    "真实 OpenComputers 合成：\n1. 为机器人/无人机安装合成升级（Crafting Upgrade）。\n2. 把材料按工作台配方摆在物品栏左上角 3×3 格中。\n3. 用 craft / 控制页 m 输入合成次数（如 1 或 2），脚本里调用 craft(..., 次数)。\n真实 OC 没有配方列表查询接口。")
end

local function cut(s, n)
  if CUTW then return CUTW(s, n) end
  return tostring(s or ""):sub(1, n)
end

local REMOTE_PORT = 7788

-- MR1 firmware: runs from the EEPROM of a robot or drone, listens on a
-- wireless modem and executes remote control commands.
local FW = [[local P,T,K,Y,N,J,C=7788,tostring,pcall,type,tonumber,math.floor,component local Z="n/a" local function u(x)return Y(x)=="number"end local function F(t)local o,i=K(C.list,t)if not(o and i)then return end local a=i()if not a then return end local p,q=K(C.proxy,a)if p then return q,a end end local p=F("robot")local k="robot"if not p then p=F("drone")k="drone"end while not p do computer.pullSignal(1)end local O=k local o,n=K(p.name)if o and Y(n)=="string"and n~=""then O=n end local m,ma=F("modem")if m then K(m.open,P)end local M=F("mods")local L=F("navigation")or M and M.navigation local function S(a,...)if m then K(m.send,a,P,"MR1",...)end end local function G(f,...)if not f then return end local o,r=K(f,...)if o then return r end end local function E(n)local o,e,x local q=M and M.getEnergy if q then o,e,x=K(q)if u(e)then if n=="energy"then return e end if u(x)then return x end end end if n~="energy"and M and M.getMaxEnergy then o,e=K(M.getMaxEnergy)if u(e)then return e end end local f=computer[n]if f then o,e=K(f)if u(e)then return e end end return G(p[n])end local function Q()local s=L local o,x,y,z if s then o,x,y,z=K(s.getPosition)end if not u(x)then if not(M and M.getPosition)then return-1,-1,-1,-1 end s=M o,x,y,z=K(M.getPosition)if not u(x)then return-1,-1,-1,-1 end local I,f=K(M.getFacing)if u(f)then f=({3,4,2,5})[J(f)]end return J(x),J(y or 0),J(z or 0),u(f)and J(f)or-1 end local I,f=K(s.getFacing)return J(x),J(y or 0),J(z or 0),I and u(f)and J(f)or-1 end local function R(t,a,k,v,e)S(t,"A",a,k and 1 or 0,T(k and(v==false and"fail"or v or e or"k")or v))end local A={E="swing",U="use",L="place",K="suck"}while true do local e,_,D,W,_,V,U,B,H,X,V1=computer.pullSignal()if e=="modem_message"and W==P and V=="MR1"then if U=="P"then S(D,"H",k,O,"v4")elseif U==ma then U,B,H,X=B,H,X,V1 if U=="S"then local e=E("energy")or-1 local r=E("maxEnergy")or-1 local l=G(p.getLightColor)or-1 local v=G(p.getVelocity)or-1 local x,y,z,f=Q()S(D,"S",k,O,table.concat({J(e),J(r),J(l),x,y,z,f,v},","))elseif U=="W"then local w=L and L.findWaypoints and G(L.findWaypoints,N(B)or 32)local n=Y(w)=="table"and#w or 0 if n==0 then S(D,"W",k,0,0)else for i,z in ipairs(w)do local q=Y(z)=="table"and Y(z.position)=="table"and z.position or{}local a,d,f=N(q[1]or q.x)or 0,N(q[2]or q.y)or 0,N(q[3]or q.z)or 0 local b=Y(z)=="table"and z.label or("wp"..i)S(D,"W",k,i,n,T(b),a..","..d..","..f)end end elseif U=="M"then local o,v,e if k=="robot"then o,v,e=K(p.move,B)else o,v,e=K(p.move,B,H,X)end R(D,U,o,v,e)elseif U=="T"then local o,v,e=K(p.turn,B==1 or B==true)R(D,U,o,v,e)elseif A[U]then local q=A[U]local o,v,e=K(p[q],3)R(D,U,o,v,e)elseif U=="G"then local o,v,e=K(p.drop,3,64)R(D,U,o,v,e)elseif U=="C"then local c=G(p.getAcceleration)local o,v,e if u(c)then local x=c+(N(B)or 0)if x<0 then x=0 end o,v,e=K(p.setAcceleration,x)else o,v,e=false,nil,Z end R(D,U,o,v,e)elseif U=="R"then local f=M and M.craft or p.craft if not f then local c=F("crafting")if c then f=function(_,n)return c.craft(n)end end end if f then local r={K(f,B,N(H)or 1)}if not r[1]then R(D,U,false,r[2])elseif r[2]==true then R(D,U,true,T(r[3]or"ok")..(r[4]and(" x"..T(r[4]))or""))else R(D,U,false,T(r[3]or"fail"))end else R(D,U,false,Z)end elseif U=="Q"or U=="I"then local f,o,v,t if U=="Q"then f=M and(M.recipeText or M.crafting and M.crafting.text)or p.recipeText else f=M and M.inventoryText or p.inventoryText end if f then o,v=K(f) v=Y(v)=="string"and v or T(v) elseif U=="I"then local c=F("inventory_controller")if c then t={}for i=1,G(p.inventorySize)or 0 do local s=G(c.getStackInInternalSlot,i)if s then t[#t+1]=i..": "..s.name.." x"..(N(s.size)or 1)end end o=true v=table.concat(t,"\n")end end R(D,U,o,v or Z) elseif U=="V"then local f=M and M.addWaypoint if not f then R(D,U,false,Z)else local x,y,z=Q()R(D,U,K(f,x,y,z,T(B or"wp")))end elseif U=="D"or U=="F"then local f=U=="D"and(p.detect or(M and M.detect))or(p.compare or(M and M.compare))if not f then R(D,U,false,Z)else local o,v,e=K(f,N(B)or 3)if not o then R(D,U,false,v)else R(D,U,true,T(v)..(e~=nil and(" "..T(e))or""))end end end end end end]]

local screenEpoch = 0
local function clr()
  screenEpoch = screenEpoch + 1
  if UI and UI.clear then UI.clear() else L() end
end

-- Incremental screen: writes each full-width row directly via gpu only when its
-- text changed, so telemetry updates and key presses never clear/redraw the whole
-- screen. Any other screen that called clr() bumps screenEpoch and forces a full
-- repaint when this screen is shown again.
local function newScreen()
  screenEpoch = screenEpoch + 1
  local prev = {}
  local seenEpoch
  return function(lines)
    if not g then return end
    if seenEpoch ~= screenEpoch then
      seenEpoch = screenEpoch
      prev = {}
    end
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
    for y = 1, H0 do
      local line = cut(lines[y] or "", W0)
      line = cut(line .. string.rep(" ", W0), W0)
      if prev[y] ~= line then
        prev[y] = line
        g.set(1, y, line)
      end
    end
  end
end

-- OC-Emulator returns nil from pullSignal() on its periodic heartbeat tick even
-- when no timeout was passed, so keep waiting until a real key_down arrives.
local KEYALT = {
  [0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
  [0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
  [0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
  [0x15]=121,[0x2C]=122,
  [0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,[0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,
  [0x39]=32,
}

local function pk()
  while true do
    local ev, _, c, k = computer.pullSignal()
    if ev == "key_down" then
      if (not c or c == 0) and k then c = KEYALT[k] or c end
      return c, k
    end
  end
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

local function call(p, name, ...)
  local m = p[name]
  if not m then return nil end
  local ok, r = pcall(m, ...)
  if ok then return r end
end

local function run(p, label, name, ...)
  local m = p[name]
  if not m then return label .. TR(": n/a", ": 无") end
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
  if type(v) ~= "number" then return TR("n/a", "无") end
  return string.format("0x%06X", math.floor(v) % 0x1000000)
end

local function fnum(v, fmt)
  if type(v) ~= "number" then return TR("n/a", "无") end
  return string.format(fmt or "%.1f", v)
end

local function modsProxy()
  local ok, mp = pcall(fd, "mods")
  if ok and mp then return mp end
  local okg, gm = pcall(function() return mods end)
  if okg and type(gm) == "table" then return gm end
  if component then
    local okc, cm = pcall(function() return component.mods end)
    if okc and cm then return cm end
  end
end

local function numCall(src, name)
  if not src then return nil end
  local m = src[name]
  if not m then return nil end
  local ok, v = pcall(m)
  if ok and type(v) == "number" then return v end
end

local function pairCall(src, name)
  if not src then return nil end
  local m = src[name]
  if not m then return nil end
  local ok, a, b = pcall(m)
  if ok and type(a) == "number" then return a, type(b) == "number" and b or nil end
end

local function energyOf(p)
  local e, em = pairCall(p, "getEnergy")
  if type(e) == "number" then return e, em or numCall(p, "getMaxEnergy") end
  e = numCall(p, "energy")
  if type(e) == "number" then return e, numCall(p, "maxEnergy") end
  local mp = modsProxy()
  e, em = pairCall(mp, "getEnergy")
  if type(e) == "number" then return e, em or numCall(mp, "getMaxEnergy") end
  if computer then
    e = numCall(computer, "energy")
    if type(e) == "number" then return e, numCall(computer, "maxEnergy") end
  end
end

-- ---------- navigation, command console and script runner ----------

local function callRaw(p, name, ...)
  local m = p and p[name]
  if not m then return nil end
  local r = { pcall(m, ...) }
  if not r[1] then return nil end
  return r[2], r[3], r[4], r[5]
end

local FACING_NAMES = { [2] = "north", [3] = "south", [4] = "west", [5] = "east" }
local FACING_IDX = { [2] = 1, [5] = 2, [3] = 3, [4] = 4 }
local FACING_CW = { [2] = 5, [5] = 3, [3] = 4, [4] = 2 }
local FACING_CCW = { [2] = 4, [4] = 3, [3] = 5, [5] = 2 }
local FACING_VEC = { [2] = { 0, -1 }, [5] = { 1, 0 }, [3] = { 0, 1 }, [4] = { -1, 0 } }
local RIGHT_OF = { [2] = 5, [5] = 3, [3] = 4, [4] = 2 }
local LEFT_OF = { [2] = 4, [4] = 3, [3] = 5, [5] = 2 }
local MODS_FACING = { [1] = 3, [2] = 4, [3] = 2, [4] = 5 }

local FACING_ZH = { north = "北", south = "南", west = "西", east = "东" }

local function facingName(f)
  if type(f) ~= "number" then return "-" end
  local n = FACING_NAMES[math.floor(f)]
  if not n then return tostring(math.floor(f)) end
  return TR(n, FACING_ZH[n] or n)
end

local function trimstr(s)
  return (tostring(s or ""):match("^%s*(.-)%s*$"))
end

local function nowSec()
  if computer and computer.uptime then
    local ok, v = pcall(computer.uptime)
    if ok and type(v) == "number" then return v end
  end
  return 0
end

local function onlineText(on)
  return on and TR("online", "在线") or TR("offline", "离线")
end

local function agoText(t, now)
  if type(t) ~= "number" then return TR("never", "从未") end
  local s = math.max(0, math.floor((now or nowSec()) - t))
  if s < 1 then return TR("just now", "刚刚") end
  if s < 60 then return TR("%ds ago", "%d秒前", s) end
  if s < 3600 then return TR("%dm ago", "%d分钟前", math.floor(s / 60)) end
  return TR("%dh ago", "%d小时前", math.floor(s / 3600))
end

local function statusLine(online, lastCheck, now)
  return onlineText(online) .. TR("  (last check ", "  (上次检测 ") .. agoText(lastCheck, now) .. ")"
end

local function readNavPos(p)
  local sources = {}
  local nav = fd("navigation")
  if nav then sources[#sources + 1] = { nav, "navigation" } end
  local mo = modsProxy()
  if mo then sources[#sources + 1] = { mo, "mods" } end
  if p and p.getPosition then sources[#sources + 1] = { p, "mods" } end
  for _, s in ipairs(sources) do
    local src, typ = s[1], s[2]
    local x, y, z = callRaw(src, "getPosition")
    if type(x) == "number" and type(y) == "number" and type(z) == "number" then
      local f = callRaw(src, "getFacing")
      if typ == "mods" and type(f) == "number" then f = MODS_FACING[math.floor(f)] end
      if type(f) == "number" and FACING_NAMES[math.floor(f)] then
        f = math.floor(f)
      else
        f = nil
      end
      return math.floor(x), math.floor(y), math.floor(z), f
    end
  end
end

local function normalizeWaypoints(wps)
  local out = {}
  for i, w in ipairs(wps or {}) do
    local pos = type(w) == "table" and w.position or nil
    local dx, dy, dz = 0, 0, 0
    if type(pos) == "table" then
      dx = tonumber(pos[1] or pos.x) or 0
      dy = tonumber(pos[2] or pos.y) or 0
      dz = tonumber(pos[3] or pos.z) or 0
    end
    local label = type(w) == "table" and w.label or nil
    if not label or label == "" then label = "wp" .. i end
    out[#out + 1] = { idx = i, label = tostring(label), dx = dx, dy = dy, dz = dz }
  end
  return out
end

local function localWaypoints(range, p)
  range = tonumber(range) or 32
  -- Waypoints may come from the standalone navigation upgrade, from the merged
  -- mods component (navigation namespace) or from the robot proxy itself.
  local sources = {}
  local nav = fd("navigation")
  if nav then sources[#sources + 1] = nav end
  local mo = modsProxy()
  if mo then
    if mo.findWaypoints then sources[#sources + 1] = mo end
    if mo.navigation then sources[#sources + 1] = mo.navigation end
  end
  if p and p.findWaypoints then sources[#sources + 1] = p end
  local empty = nil
  for _, src in ipairs(sources) do
    local w = callRaw(src, "findWaypoints", range)
    if type(w) == "table" then
      local wps = normalizeWaypoints(w)
      if #wps > 0 then return wps end
      empty = empty or wps
    end
  end
  return empty or {}
end

local function addWaypointTo(p, x, y, z, label)
  local function try(src)
    if not src then return nil end
    local fn, raw = nil, false
    if src.addWaypoint then
      fn = src.addWaypoint
    elseif src.world and src.world.addWaypoint then
      fn = src.world.addWaypoint
    elseif src.world and src.world.setBlock then
      fn, raw = src.world.setBlock, true
    end
    if not fn then return nil end
    local r
    if raw then r = { pcall(fn, x, y, z, "waypoint") } else r = { pcall(fn, x, y, z, label) } end
    if not r[1] then return false, tostring(r[2]) end
    if r[2] then return true end
    return false, tostring(r[3] or TR("fail", "失败"))
  end
  local ok, err = try(p)
  if ok ~= nil then return ok, err end
  local mo = modsProxy()
  if mo and mo ~= p then
    ok, err = try(mo)
    if ok ~= nil then return ok, err end
  end
  return false, TR("waypoints not available", "路径点不可用")
end

local function faceDirection(io, want)
  local f = io.getFacing()
  if not f then return false, TR("no facing", "无朝向") end
  local cur, target = FACING_IDX[f], FACING_IDX[want]
  if not cur or not target then return false, TR("facing n/a", "朝向不可用") end
  local diff = (target - cur) % 4
  if diff == 1 then return io.turn(true)
  elseif diff == 2 then
    local ok, err = io.turn(true)
    if not ok then return false, err end
    return io.turn(true)
  elseif diff == 3 then return io.turn(false) end
  return true
end

local function gotoCoord(io, tx, ty, tz)
  tx, ty, tz = tonumber(tx), tonumber(ty), tonumber(tz)
  if not tx or not ty or not tz then return false, TR("usage: goto <x> <y> <z>", "用法: goto <x> <y> <z>") end
  tx, ty, tz = math.floor(tx), math.floor(ty), math.floor(tz)
  if io.kind == "drone" then
    if io.refresh then io.refresh() end
    local x, y, z = io.getPos()
    if not x then return false, TR("no navigation", "无导航") end
    local dx, dy, dz = tx - math.floor(x), ty - math.floor(y), tz - math.floor(z)
    if dx == 0 and dy == 0 and dz == 0 then return true, TR("already there", "已在此处") end
    return io.moveDelta(dx, dy, dz)
  end
  if io.refresh then io.refresh() end
  local guard = 0
  while guard < 512 do
    guard = guard + 1
    local x, y, z = io.getPos()
    if not x then return false, TR("no navigation", "无导航") end
    if x == tx and y == ty and z == tz then return true, TR("arrived", "已到达") end
    local ok, err
    if y < ty then
      ok, err = io.moveSide(1, 1)
    elseif y > ty then
      ok, err = io.moveSide(0, 1)
    else
      local dx, dz = 0, 0
      if x ~= tx then dx = tx > x and 1 or -1
      elseif z ~= tz then dz = tz > z and 1 or -1 end
      local want = dx == 1 and 5 or dx == -1 and 4 or dz == 1 and 3 or 2
      ok, err = faceDirection(io, want)
      if ok then ok, err = io.moveSide(3, 1) end
    end
    if not ok then
      if io.refresh then io.refresh() end
      return false, tostring(err or TR("move failed", "移动失败"))
    end
  end
  return false, TR("too many moves", "移动次数过多")
end

local function pickWaypoint(io, spec, range)
  if io.refresh then io.refresh() end
  local wps = io.getWaypoints(range) or {}
  local idx = tonumber(spec)
  if idx and wps[idx] then return wps[idx], wps end
  local want = tostring(spec or ""):lower()
  for _, wp in ipairs(wps) do
    if tostring(wp.label):lower() == want then return wp, wps end
  end
  for _, wp in ipairs(wps) do
    if tostring(wp.label):lower():find(want, 1, true) then return wp, wps end
  end
  return nil, wps
end

local function makeLocalIO(kind, addr, p)
  local io = { kind = kind, addr = addr, label = kind, local_ = true, online = true, lastCheck = nowSec() }
  local nm = call(p, "name")
  if type(nm) == "string" and nm ~= "" then io.label = nm end
  function io.refresh()
    io.lastCheck = nowSec()
    return true
  end
  function io.getStatus()
    return true, io.lastCheck
  end
  function io.getPos()
    io.lastCheck = nowSec()
    local x, y, z, f = readNavPos(p)
    return x, y, z, f
  end
  function io.getFacing()
    local _, _, _, f = readNavPos(p)
    return f
  end
  function io.getEnergy()
    io.lastCheck = nowSec()
    local e, em = energyOf(p)
    return e, em
  end
  function io.getSpeed()
    local v = numCall(p, "getVelocity")
    if type(v) == "number" then return v end
    return numCall(modsProxy(), "getVelocity")
  end
  function io.moveSide(side, count)
    if kind ~= "robot" then return false, TR("not a robot", "不是机器人") end
    if not p.move then return false, TR("no move", "不可移动") end
    count = tonumber(count) or 1
    for _ = 1, count do
      local r = { pcall(p.move, side) }
      if not r[1] then return false, tostring(r[2]) end
      if r[2] == false then return false, tostring(r[3] or TR("move failed", "移动失败")) end
    end
    return true
  end
  function io.moveDelta(dx, dy, dz)
    if kind ~= "drone" then return io.moveSide(3, 1) end
    if not p.move then return false, TR("no move", "不可移动") end
    local r = { pcall(p.move, dx, dy, dz) }
    if not r[1] then return false, tostring(r[2]) end
    if r[2] == false then return false, tostring(r[3] or TR("move failed", "移动失败")) end
    return true, TR("moving", "移动中")
  end
  function io.turn(cw, count)
    if kind ~= "robot" then return false, TR("not a robot", "不是机器人") end
    if not p.turn then return false, TR("no turn", "不可转向") end
    count = tonumber(count) or 1
    for _ = 1, count do
      local r = { pcall(p.turn, cw and true or false) }
      if not r[1] then return false, tostring(r[2]) end
      if r[2] == false then return false, tostring(r[3] or TR("turn failed", "转向失败")) end
    end
    return true
  end
  function io.action(name, ...)
    local m = p[name]
    if not m then return false, TR("n/a", "无") end
    local r = { pcall(m, ...) }
    if not r[1] then return false, tostring(r[2]) end
    if r[2] == false then return false, tostring(r[3] or TR("fail", "失败")) end
    if r[2] == nil and r[3] ~= nil then return false, tostring(r[3]) end
    return true, r[2]
  end
  function io.getWaypoints(range)
    return localWaypoints(range, p)
  end
  function io.addWaypoint(x, y, z, label)
    if type(x) ~= "number" then return false, TR("no position", "无位置") end
    return addWaypointTo(p, math.floor(x), math.floor(y), math.floor(z), label)
  end
  function io.gotoCoord(tx, ty, tz)
    return gotoCoord(io, tx, ty, tz)
  end
  function io.gotoWaypoint(wp, range)
    if not wp then return false, TR("waypoint not found", "未找到路径点") end
    local x, y, z = io.getPos()
    if not x then return false, TR("no navigation", "无导航") end
    return io.gotoCoord(x + (tonumber(wp.dx) or 0), y + (tonumber(wp.dy) or 0), z + (tonumber(wp.dz) or 0))
  end
  function io.detect(side)
    side = tonumber(side) or 3
    local function go(obj)
      if not (obj and obj.detect) then return nil end
      local ok, a, b = pcall(obj.detect, side)
      if not ok then return nil end
      return tostring(a) .. (b ~= nil and (" " .. tostring(b)) or "")
    end
    local r = go(p)
    if r then return true, r end
    local mp = modsProxy()
    if mp and mp ~= p then r = go(mp); if r then return true, r end end
    return false, TR("detect not available", "检测不可用")
  end
  function io.compare(side)
    side = tonumber(side) or 3
    local function go(obj)
      if not (obj and obj.compare) then return nil end
      local ok, a, b = pcall(obj.compare, side)
      if not ok then return nil end
      return tostring(a) .. (b ~= nil and (" " .. tostring(b)) or "")
    end
    local r = go(p)
    if r then return true, r end
    local mp = modsProxy()
    if mp and mp ~= p then r = go(mp); if r then return true, r end end
    return false, TR("compare not available", "比较不可用")
  end
  function io.craft(name, count)
    local mp = modsProxy()
    local fn = (mp and mp.craft) or (p and p.craft)
    local n = tonumber(count) or 1
    if fn then
      local r = { pcall(fn, name, n) }
      if not r[1] then return false, tostring(r[2]) end
      if r[2] == true then
        return true, tostring(r[3] or name) .. (r[4] and (" x" .. tostring(r[4])) or "")
      end
      return false, tostring(r[3] or r[2] or "failed")
    end
    -- Real OpenComputers: the Crafting Upgrade exposes component.crafting
    local cr = fd("crafting")
    if cr and cr.craft then
      if n == 1 and tonumber(name) then n = tonumber(name) end
      local ok, r = pcall(cr.craft, n)
      if not ok then return false, tostring(r) end
      if r then return true, TR("ok", "成功") end
      return false, TR("crafting failed (check the 3x3 recipe layout in top-left inventory slots)",
        "合成失败（请检查物品栏左上角 3×3 配方摆放）")
    end
    return false, TR("crafting not available (real OC needs crafting upgrade; emulator needs Mods)",
      "合成不可用（真实 OC 需安装合成升级，模拟器需 Mods 组件）")
  end
  function io.recipes()
    local mp = modsProxy()
    local fn = (mp and (mp.recipeText or (mp.crafting and mp.crafting.text))) or (p and p.recipeText)
    if fn then
      local ok, r = pcall(fn)
      if not ok then return false, tostring(r) end
      return true, tostring(r or "")
    end
    local cr = fd("crafting")
    if cr and cr.craft then return true, craftGuide() end
    return false, TR("crafting not available (real OC needs crafting upgrade; emulator needs Mods)",
      "合成不可用（真实 OC 需安装合成升级，模拟器需 Mods 组件）")
  end
  local function invFromSections(src)
    if not (src and src.getInventory) then return nil end
    local ok, arr = pcall(src.getInventory)
    if not ok or type(arr) ~= "table" then return nil end
    local lines = {}
    for _, st in ipairs(arr) do
      if type(st) == "table" and st.name then
        lines[#lines + 1] = string.format("%2d: %s x%d", tonumber(st.slot) or (#lines + 1),
          tostring(st.name), tonumber(st.count) or 1)
      end
    end
    if #lines == 0 then return TR("empty", "空") end
    return table.concat(lines, "\n")
  end
  function io.inventory()
    local mp = modsProxy()
    local okg, gm = pcall(function() return mods end)
    local gmods = (okg and type(gm) == "table") and gm or nil
    local fn = (p and p.inventoryText) or (mp and mp.inventoryText) or (gmods and gmods.inventoryText)
    if fn then
      local ok, r = pcall(fn)
      if ok then return true, tostring(r or "") end
      return false, tostring(r)
    end
    for _, src in ipairs({ p, mp, gmods }) do
      local txt = invFromSections(src)
      if txt then return true, txt end
    end
    -- Real OpenComputers fallback: robot/drone inventorySize + inventory_controller
    local size = callRaw(p, "inventorySize")
    if type(size) == "number" and size > 0 then
      local n = math.floor(size)
      local ic = fd("inventory_controller")
      if ic and ic.getStackInInternalSlot then
        local lines = {}
        for i = 1, n do
          local st = callRaw(ic, "getStackInInternalSlot", i)
          if type(st) == "table" and st.name then
            lines[#lines + 1] = string.format("%2d: %s x%d", i, tostring(st.name),
              tonumber(st.size or st.count) or 1)
          end
        end
        if #lines == 0 then return true, TR("empty", "空") end
        return true, table.concat(lines, "\n")
      end
      if p and p.count then
        local lines = {}
        for i = 1, n do
          local cnt = callRaw(p, "count", i)
          if type(cnt) == "number" and cnt > 0 then
            lines[#lines + 1] = string.format("%2d: x%d", i, math.floor(cnt))
          end
        end
        if #lines == 0 then return true, TR("empty", "空") end
        return true, table.concat(lines, "\n") .. "\n" ..
          TR("(install inventory_controller upgrade to see item names)",
            "（安装 inventory_controller 升级后可显示物品名称）")
      end
    end
    return false, TR("inventory not available (install inventory_controller upgrade)",
      "物品栏不可用（请安装 inventory_controller 升级）")
  end
  return io
end

local function addLogLine(log, s, width)
  s = tostring(s or "")
  for line in (s .. "\n"):gmatch("(.-)\n") do
    log[#log + 1] = cut(line, width or W0)
    if #log > 400 then table.remove(log, 1) end
  end
end

local function runScript(io, path, log, width)
  local src = R(path)
  if not src and path:sub(1, 1) ~= "/" then src = R("/" .. path) end
  if not src then
    addLogLine(log, TR("err: file not found: ", "错误: 未找到文件: ") .. tostring(path), width)
    return false
  end
  local function emit(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
    addLogLine(log, table.concat(parts, "\t"), width)
  end
  local env = {
    print = emit,
    sleep = function(s)
      s = tonumber(s) or 0
      if s > 0 then computer.pullSignal(math.min(s, 2)) end
    end,
    type = type, tostring = tostring, tonumber = tonumber,
    math = math, string = string, table = table,
    ipairs = ipairs, pairs = pairs, next = next, select = select,
    pcall = pcall, error = error,
    move = function(side, count) return io.moveSide(tonumber(side), tonumber(count) or 1) end,
    forward = function(n) return io.moveSide(3, tonumber(n) or 1) end,
    back = function(n) return io.moveSide(2, tonumber(n) or 1) end,
    up = function(n) return io.moveSide(1, tonumber(n) or 1) end,
    down = function(n) return io.moveSide(0, tonumber(n) or 1) end,
    turn = function(cw, n) return io.turn(cw == true or cw == "right", tonumber(n) or 1) end,
    turnLeft = function(n) return io.turn(false, tonumber(n) or 1) end,
    turnRight = function(n) return io.turn(true, tonumber(n) or 1) end,
    strafeLeft = function(n) return io.moveSide(5, tonumber(n) or 1) end,
    strafeRight = function(n) return io.moveSide(4, tonumber(n) or 1) end,
    dig = function() return io.action("swing", 3) end,
    use = function() return io.action("use", 3) end,
    place = function() return io.action("place", 3) end,
    suck = function() return io.action("suck", 3) end,
    drop = function(n) return io.action("drop", 3, tonumber(n) or 64) end,
    pos = function() if io.refresh then io.refresh() end return io.getPos() end,
    energy = function() if io.refresh then io.refresh() end return io.getEnergy() end,
    speed = function() if io.refresh then io.refresh() end return io.getSpeed() end,
    goTo = function(x, y, z) return io.gotoCoord(x, y, z) end,
    moveTo = function(x, y, z) return io.gotoCoord(x, y, z) end,
    waypoints = function(range) if io.refresh then io.refresh() end return io.getWaypoints(range or 64) end,
    addWaypoint = function(x, y, z, label) return io.addWaypoint(x, y, z, label) end,
    gotoWaypoint = function(wp, range) if io.refresh then io.refresh() end return io.gotoWaypoint(wp, range) end,
    detect = function(side) return io.detect(tonumber(side) or 3) end,
    compare = function(side) return io.compare(tonumber(side) or 3) end,
    craft = function(name, count) return io.craft(name, count) end,
    recipes = function() return io.recipes() end,
    inventory = function() return io.inventory() end,
  }
  env.robot = env
  local fn, err = load(src, "@" .. tostring(path), "t", env)
  if not fn then addLogLine(log, TR("err: ", "错误: ") .. tostring(err), width); return false end
  local ok, r = pcall(fn)
  if not ok then addLogLine(log, TR("err: ", "错误: ") .. tostring(r), width); return false end
  addLogLine(log, TR("script ok: ", "脚本成功: ") .. tostring(path), width)
  return true
end

local function taskLabelOf(cmd, rest)
  if cmd == "goto" or cmd == "moveto" then
    local x, y, z = rest:match("^%s*(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s*$")
    if not x then return nil end
    return TR("go to ", "前往 ") .. x .. ", " .. y .. ", " .. z
  elseif cmd == "wp" or cmd == "waypoints" or cmd == "waypoint" then
    local sub, subrest = rest:match("^(%S*)%s*(.*)$")
    sub = (sub or ""):lower()
    if cmd == "waypoint" then sub = "goto"; subrest = rest end
    if sub == "" or sub == "list" or sub == "ls" then
      return TR("list waypoints", "列出路径点")
    elseif sub == "add" or sub == "new" or sub == "mark" then
      local label = trimstr(subrest)
      return TR("add waypoint", "添加路径点") .. (label ~= "" and (" " .. label) or "")
    elseif sub == "goto" or sub == "go" or sub == "tp" then
      local spec = subrest:match("^%s*(.-)%s+%d+%s*$") or trimstr(subrest)
      return TR("go to waypoint ", "前往路径点 ") .. (spec ~= "" and spec or "?")
    else
      return nil
    end
  elseif cmd == "run" or cmd == "load" or cmd == "exec" or cmd == "source" then
    local path = trimstr(rest)
    if path == "" then return nil end
    return TR("run script ", "运行脚本 ") .. path
  elseif cmd == "craft" or cmd == "make" then
    local name = rest:match("^%s*(%S+)")
    if not name then return nil end
    return TR("craft ", "合成 ") .. name
  elseif cmd == "move" then
    local ax, ay, az = rest:match("^%s*(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)")
    if ax then return TR("move to ", "移动到 ") .. ax .. ", " .. ay .. ", " .. az end
    local dir = (rest:match("^%s*(%S+)") or ""):lower()
    local map = { fwd = "fwd", forward = "fwd", front = "fwd", back = "back", up = "up", down = "down", right = "right", left = "left" }
    local zh  = { fwd = "前进", back = "后退", up = "上升", down = "下降", right = "右移", left = "左移" }
    if map[dir] then return TR("move " .. map[dir], "移动 " .. zh[map[dir]]) end
    return nil
  elseif cmd == "light" then
    if not (rest:match("0x(%x+)") or rest:match("^(%x+)")) then return nil end
    return TR("set light", "设置灯光")
  elseif cmd == "status" or cmd == "say" then
    if trimstr(rest) == "" then return nil end
    return TR("set status text", "设置状态文本")
  elseif cmd == "turn" then
    local dir = (rest:match("^%s*(%S+)") or ""):lower()
    if dir ~= "left" and dir ~= "right" then return nil end
    return TR("turn " .. dir, "转向 " .. (dir == "right" and "右" or "左"))
  elseif cmd == "strafe" then
    local dir = (rest:match("^%s*(%S+)") or ""):lower()
    if dir ~= "left" and dir ~= "right" then return nil end
    return TR("strafe " .. dir, "侧移 " .. (dir == "right" and "右" or "左"))
  elseif cmd == "left" then return TR("turn left", "左转")
  elseif cmd == "right" then return TR("turn right", "右转")
  elseif cmd == "fwd" or cmd == "forward" or cmd == "f" then return TR("move forward", "前进")
  elseif cmd == "back" or cmd == "b" then return TR("move back", "后退")
  elseif cmd == "up" or cmd == "u" then return TR("move up", "上升")
  elseif cmd == "down" or cmd == "dn" then return TR("move down", "下降")
  elseif cmd == "dig" or cmd == "swing" then return TR("dig", "挖掘")
  elseif cmd == "use" then return TR("use", "使用")
  elseif cmd == "place" then return TR("place", "放置")
  elseif cmd == "suck" then return TR("suck", "吸取")
  elseif cmd == "drop" then return TR("drop", "丢弃")
  elseif cmd == "detect" then return TR("detect", "检测")
  elseif cmd == "compare" then return TR("compare", "比较")
  elseif cmd == "inv" or cmd == "inventory" then return TR("inventory", "查看物品栏")
  elseif cmd == "recipes" then return TR("recipes", "查看配方")
  elseif cmd == "pos" or cmd == "where" or cmd == "position" then return TR("query position", "查询位置")
  elseif cmd == "energy" or cmd == "battery" then return TR("query energy", "查询能量")
  elseif cmd == "speed" or cmd == "vel" or cmd == "velocity" then return TR("query speed", "查询速度")
  end
  return nil
end
local function executeCommand(io, line, log, width)
  local function out(s) addLogLine(log, s, width) end
  line = trimstr(line)
  if line == "" then return end
  out("> " .. line)
  local cmd, rest = line:match("^(%S+)%s*(.*)$")
  cmd = (cmd or ""):lower()
  rest = rest or ""
  if cmd == "q" or cmd == "quit" or cmd == "exit" or cmd == "back" then return "exit" end
  if cmd == "clear" or cmd == "cls" then
    for i = #log, 1, -1 do log[i] = nil end
    return
  end
  if cmd == "help" or cmd == "?" then
    out(TR("fwd/back/up/down [n]  left/right or turn left|right [n]  strafe left|right [n]",
      "fwd/back/up/down [n]  left/right 或 turn left|right [n]  strafe left|right [n]"))
    out(TR("goto <x> <y> <z>   pos   energy   speed   wp [list [range] | add [label] | goto <idx|label>]",
      "goto <x> <y> <z>   pos 位置   energy 能量   speed 速度   wp [list [范围] | add [标签] | goto <序号|标签>]"))
    out(TR("run <script.lua>   dig   use   place   suck   drop [n]   clear   q",
      "run <script.lua> 运行脚本   dig 挖掘  use 使用  place 放置  suck 吸取  drop [n] 丢弃   clear 清屏   q 退出"))
    out(TR("light 0xRRGGBB   detect [side]   compare [side]   inv",
      "light 0xRRGGBB 灯光   detect [方向] 检测   compare [方向] 比较   inv 物品栏"))
    out(TR("craft <recipe> [n]   recipes", "craft <配方> [数量] 合成   recipes 配方列表"))
    return
  end
  local label = taskLabelOf(cmd, rest)
  if label then out(TR("Start task: ", "开始任务: ") .. label) end
  local function body()
    if cmd == "pos" or cmd == "where" or cmd == "position" then
      if io.refresh then io.refresh() end
      local x, y, z, f = io.getPos()
      if type(x) == "number" then
        out(string.format(TR("Position: %d, %d, %d  facing %s", "位置: %d, %d, %d  朝向 %s"), x, y, z, facingName(f)))
      else
        out(TR("Position: n/a (no navigation upgrade)", "位置: 无 (未安装导航升级)"))
      end
      return
    end
    if cmd == "energy" or cmd == "battery" then
      if io.refresh then io.refresh() end
      local e, em = io.getEnergy()
      if type(e) == "number" then
        local pct = type(em) == "number" and em > 0 and math.floor(e * 100 / em) or nil
        out(string.format(TR("Energy: %d / %d%s", "能量: %d / %d%s"), math.floor(e), math.floor(em or 0), pct and (" (" .. pct .. "%)") or ""))
      else
        out(TR("Energy: n/a", "能量: 无"))
      end
      return
    end
    if cmd == "speed" or cmd == "vel" or cmd == "velocity" then
      if io.refresh then io.refresh() end
      local v = io.getSpeed()
      if type(v) == "number" then
        out(string.format(TR("Speed: %.2f", "速度: %.2f"), v))
      else
        out(TR("Speed: n/a", "速度: 无"))
      end
      return
    end
    if cmd == "goto" or cmd == "moveto" then
      local x, y, z = rest:match("^%s*(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s*$")
      if not x then out(TR("usage: goto <x> <y> <z>", "用法: goto <x> <y> <z>")); return end
      local ok, err = io.gotoCoord(tonumber(x), tonumber(y), tonumber(z))
      local nx, ny, nz = io.getPos()
      local now = type(nx) == "number" and string.format(TR(" (now %d,%d,%d)", " (当前 %d,%d,%d)"), nx, ny, nz) or ""
      if ok then out(TR("Arrived", "已到达") .. now)
      else out(TR("Failed: ", "失败: ") .. tostring(err or TR("move failed", "移动失败")) .. now) end
      return
    end
    if cmd == "wp" or cmd == "waypoints" or cmd == "waypoint" then
      local sub, subrest = rest:match("^(%S*)%s*(.*)$")
      sub = (sub or ""):lower()
      if cmd == "waypoint" then sub = "goto" subrest = rest end
      if sub == "" or sub == "list" or sub == "ls" then
        local rtxt = sub == "" and rest or subrest
        local range = tonumber(rtxt:match("^(%d+)")) or 64
        if io.refresh then io.refresh() end
        local wps = io.getWaypoints(range) or {}
        if #wps == 0 then
          out(TR("No waypoints found within ", "在 ") .. range .. TR(" blocks.", " 格内未找到路径点。"))
        else
          out(TR("Waypoints within ", "在 ") .. range .. TR(" blocks:", " 格内的路径点:"))
          for i, wp in ipairs(wps) do
            out(string.format("%d. %s  d=(%d,%d,%d)", i, wp.label, wp.dx, wp.dy, wp.dz))
          end
          out(TR("Use: wp goto <index|label>   wp add [label]", "用法: wp goto <序号|标签>   wp add [标签]"))
        end
      elseif sub == "add" or sub == "new" or sub == "mark" then
        if io.refresh then io.refresh() end
        local x, y, z = io.getPos()
        if type(x) ~= "number" then
          out(TR("Position: n/a (no navigation upgrade)", "位置: 无 (未安装导航升级)"))
        else
          local label = trimstr(subrest)
          if label == "" then label = "wp" .. (#(io.getWaypoints(64) or {}) + 1) end
          local ok, err = io.addWaypoint(x, y, z, label)
          if ok then
            out(TR("Waypoint added: ", "已添加路径点: ") .. label .. string.format(" (%d,%d,%d)", x, y, z))
          else
            out(TR("Failed: ", "失败: ") .. tostring(err or TR("fail", "失败")))
          end
        end
      elseif sub == "goto" or sub == "go" or sub == "tp" then
        local spec, r = subrest:match("^%s*(.-)%s+(%d+)%s*$")
        if not spec or spec == "" then spec = trimstr(subrest) end
        local wp = pickWaypoint(io, spec, tonumber(r) or 64)
        if not wp then
          out(TR("Waypoint not found: ", "未找到路径点: ") .. tostring(spec))
        else
          local ok, err = io.gotoWaypoint(wp)
          local nx, ny, nz = io.getPos()
          out((ok and TR("Arrived at ", "已到达 ") or TR("Failed: ", "失败: ")) .. wp.label .. (type(nx) == "number" and string.format(TR(" (now %d,%d,%d)", " (当前 %d,%d,%d)"), nx, ny, nz) or ""))
        end
      else
        out(TR("usage: wp [list [range] | add [label] | goto <index|label> [range]]",
          "用法: wp [list [范围] | add [标签] | goto <序号|标签> [范围]]"))
      end
      return
    end
    if cmd == "run" or cmd == "load" or cmd == "exec" or cmd == "source" then
      local path = trimstr(rest)
      if path == "" then out(TR("usage: run <script.lua>", "用法: run <script.lua>")) else runScript(io, path, log, width) end
      return
    end
    if cmd == "fwd" or cmd == "forward" or cmd == "f" or cmd == "back" or cmd == "b" or cmd == "up" or cmd == "u" or cmd == "down" or cmd == "dn" then
      local sides = { fwd = 3, forward = 3, f = 3, back = 2, b = 2, up = 1, u = 1, down = 0, dn = 0 }
      local ok, err = io.moveSide(sides[cmd], tonumber(rest:match("^(%d+)")) or 1)
      out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      return
    end
    if cmd == "left" or cmd == "right" or cmd == "turn" then
      local cw, count
      if cmd == "left" then
        cw, count = false, tonumber(rest:match("^(%d+)")) or 1
      elseif cmd == "right" then
        cw, count = true, tonumber(rest:match("^(%d+)")) or 1
      else
        local dir, n = rest:match("^%s*(%S+)%s*(%d*)")
        dir = (dir or ""):lower()
        if dir ~= "left" and dir ~= "right" then out(TR("usage: turn <left|right> [n]", "用法: turn <left|right> [n]")); return end
        cw, count = dir == "right", tonumber(n) or 1
      end
      local ok, err = io.turn(cw, count)
      out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      return
    end
    if cmd == "strafe" then
      local dir, n = rest:match("^%s*(%S+)%s*(%d*)")
      dir = (dir or ""):lower()
      local side = dir == "left" and 5 or dir == "right" and 4 or nil
      if not side then out(TR("usage: strafe <left|right> [n]", "用法: strafe <left|right> [n]")); return end
      local ok, err = io.moveSide(side, tonumber(n) or 1)
      out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      return
    end
    if cmd == "move" then
      local ax, ay, az = rest:match("^%s*(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)")
      if ax then
        local ok, err = io.moveDelta(tonumber(ax), tonumber(ay), tonumber(az))
        out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      else
        local dir, n = rest:match("^%s*(%S+)%s*(%d*)")
        local sides = { fwd = 3, forward = 3, front = 3, back = 2, up = 1, down = 0, right = 4, left = 5 }
        local side = dir and sides[dir:lower()]
        if not side then out(TR("usage: move <fwd|back|up|down|left|right> [n] or move <dx> <dy> <dz>", "用法: move <fwd|back|up|down|left|right> [n] 或 move <dx> <dy> <dz>")); return end
        local ok, err = io.moveSide(side, tonumber(n) or 1)
        out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      end
      return
    end
    if cmd == "dig" or cmd == "swing" or cmd == "use" or cmd == "place" or cmd == "suck" then
      local methods = { dig = "swing", swing = "swing", use = "use", place = "place", suck = "suck" }
      local ok, err = io.action(methods[cmd], 3)
      out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      return
    end
    if cmd == "drop" then
      local ok, err = io.action("drop", 3, tonumber(rest:match("^(%d+)")) or 64)
      out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      return
    end
    if cmd == "light" then
      local hex = rest:match("0x(%x+)") or rest:match("^(%x+)")
      if not hex then out(TR("usage: light 0xRRGGBB", "用法: light 0xRRGGBB")); return end
      local ok, err = io.action("setLightColor", tonumber(hex, 16))
      out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      return
    end
    local function parseSide(txt)
      local s = trimstr(txt):lower()
      local n = tonumber(s)
      if n then n = math.floor(n) if n >= 0 and n <= 5 then return n end return nil end
      local map = { down = 0, bottom = 0, up = 1, top = 1, back = 2, rear = 2, front = 3, fwd = 3, forward = 3, right = 4, left = 5 }
      return map[s] or (s == "" and 3 or nil)
    end
    if cmd == "detect" then
      local side = parseSide(rest)
      if not side then out(TR("usage: detect [side]", "用法: detect [方向]")); return end
      local ok, res = io.detect(side)
      out(ok and (TR("Detect: ", "检测: ") .. tostring(res)) or (TR("err: ", "错误: ") .. tostring(res)))
      return
    end
    if cmd == "compare" then
      local side = parseSide(rest)
      if not side then out(TR("usage: compare [side]", "用法: compare [方向]")); return end
      local ok, res = io.compare(side)
      out(ok and (TR("Compare: ", "比较: ") .. tostring(res)) or (TR("err: ", "错误: ") .. tostring(res)))
      return
    end
    if cmd == "inv" or cmd == "inventory" then
      local ok, txt = io.inventory()
      if not ok then out(TR("err: ", "错误: ") .. tostring(txt))
      else
        for line in (tostring(txt) .. "\n"):gmatch("(.-)\n") do
          if line ~= "" then out(line) end
        end
      end
      return
    end
    if cmd == "recipes" then
      local ok, txt = io.recipes()
      if not ok then out(TR("err: ", "错误: ") .. tostring(txt))
      else
        for line in (tostring(txt) .. "\n"):gmatch("(.-)\n") do
          if line ~= "" then out(line) end
        end
      end
      return
    end
    if cmd == "craft" or cmd == "make" then
      local name, cnt = rest:match("^%s*(%S+)%s*(%d*)")
      if not name or name == "" then out(TR("usage: craft <recipe> [count]", "用法: craft <配方> [数量]")); return end
      local ok, res = io.craft(name, tonumber(cnt) or 1)
      out(ok and (TR("Crafted: ", "已合成: ") .. tostring(res)) or (TR("err: ", "错误: ") .. tostring(res)))
      return
    end
    if cmd == "status" or cmd == "say" then
      local txt = trimstr(rest)
      if txt == "" then out(TR("usage: status <text>", "用法: status <文本>")); return end
      local ok, err = io.action("setStatusText", txt)
      out(ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err)))
      return
    end
    out(TR("err: unknown command. Type help.", "错误: 未知命令。输入 help 查看帮助。"))
  end
  local ok, err = pcall(body)
  if not ok then out(TR("err: ", "错误: ") .. tostring(err)) end
  if label then out(label .. TR(" task complete", "任务完成")) end
end

local function commandConsole(io)
  local log = {}
  addLogLine(log, TR("Type 'help' for commands.", "输入 'help' 查看命令。"), W0)
  while true do
    if io.refresh then pcall(io.refresh) end
    local x, y, z, f = io.getPos()
    local e, em = io.getEnergy()
    local posTxt = type(x) == "number" and string.format("%d,%d,%d %s", x, y, z, facingName(f)) or TR("n/a", "无")
    local enTxt = type(e) == "number" and string.format("%d/%d", math.floor(e), math.floor(em or 0)) or TR("n/a", "无")
    clr()
    local online, lastCheck = true, nowSec()
    if io.getStatus then
      local okS, vS, tS = pcall(io.getStatus)
      if okS then
        online = vS == true
        lastCheck = tonumber(tS) or lastCheck
      end
    end
    W(cut(TR("Command Console - ", "命令控制台 - ") .. io.kind .. " " .. io.label .. " @" .. io.addr, W0) .. "\n")
    W(cut(TR("Pos ", "位置 ") .. posTxt .. TR("  Energy ", "  能量 ") .. enTxt, W0) .. "\n")
    W(cut(TR("Status: ", "状态: ") .. onlineText(online) .. TR("  (last check ", "  (上次检测 ") .. agoText(lastCheck) .. ")", W0) .. "\n")
    W(cut(TR("goto x y z | wp | run <file> | help | q back", "goto x y z | wp | run <文件> | help | q 返回"), W0) .. "\n")
    local rows = math.max(3, H0 - 5)
    local start = math.max(1, #log - rows + 1)
    for i = start, #log do W(cut(log[i] or "", W0) .. "\n") end
    W("> ")
    local line = I()
    if line == nil then break end
    if trimstr(line) ~= "" then
      if executeCommand(io, line, log, W0) == "exit" then break end
    end
  end
end

local function waypointScreen(io, range)
  range = tonumber(range) or 64
  local wps, sel, msg = {}, 1, ""
  local function reload()
    if io.refresh then pcall(io.refresh) end
    wps = io.getWaypoints(range) or {}
    if sel > #wps then sel = math.max(1, #wps) end
  end
  reload()
  local rows = math.max(1, H0 - 5)
  local screen = newScreen()
  while true do
    local x, y, z, f = io.getPos()
    local out = {}
    local function add(s) out[#out + 1] = s end
    add(TR("Waypoints - ", "路径点 - ") .. io.kind .. " " .. io.label .. " @" .. io.addr)
    local posTxt = type(x) == "number" and string.format(TR("Pos %d, %d, %d  facing %s  range %d", "位置 %d, %d, %d  朝向 %s  范围 %d"), x, y, z, facingName(f), range) or (TR("Pos n/a  range ", "位置 无  范围 ") .. range)
    add(posTxt)
    add(TR("arrows select   enter go to waypoint   a add here   r refresh   q back",
      "方向键选择   回车前往路径点   a 添加路径点   r 刷新   q 返回"))
    if #wps == 0 then add(TR("(no waypoints found within ", "(在 ") .. range .. TR(" blocks)", " 格内未找到路径点)")) end
    local first = math.floor((sel - 1) / rows) * rows + 1
    for i = first, math.min(#wps, first + rows - 1) do
      local wp = wps[i]
      local pre = i == sel and "> " or "  "
      local target = type(x) == "number" and string.format("-> %d,%d,%d", x + wp.dx, y + wp.dy, z + wp.dz) or string.format("d=%d,%d,%d", wp.dx, wp.dy, wp.dz)
      add(pre .. i .. ". " .. wp.label .. "  " .. target)
    end
    add(" " .. (msg ~= "" and msg or ""))
    screen(out)
    local c, k = pk()
    msg = ""
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "w" or ch == "k" then
        if sel > 1 then sel = sel - 1 end
      elseif k == 208 or c == 208 or ch == "s" or ch == "j" then
        if sel < #wps then sel = sel + 1 end
      elseif ch == "r" then
        reload()
        msg = TR("refreshed", "已刷新")
      elseif ch == "a" then
        local ax, ay, az = io.getPos()
        if type(ax) ~= "number" then
          msg = TR("position n/a", "位置不可用")
        else
          clr()
          W(cut(TR("label (empty = auto): ", "标签(留空自动命名): "), W0))
          local label = trimstr(I())
          if label == "" then label = "wp" .. (#wps + 1) end
          local ok, err = io.addWaypoint(ax, ay, az, label)
          msg = ok and (TR("Added: ", "已添加: ") .. label .. string.format(" (%d,%d,%d)", ax, ay, az))
            or (TR("Failed: ", "失败: ") .. tostring(err or TR("fail", "失败")))
          reload()
        end
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local wp = wps[sel]
        if wp then
          local ok, err = io.gotoWaypoint(wp, range)
          local nx, ny, nz = io.getPos()
          local base = ok and (TR("Arrived: ", "已到达: ") .. wp.label) or (TR("Failed: ", "失败: ") .. wp.label .. " - " .. tostring(err or TR("failed", "失败")))
          msg = base .. (type(nx) == "number" and string.format(" (%d,%d,%d)", nx, ny, nz) or "")
          reload()
        end
      end
    end
  end
end

-- ---------- control page helpers ----------

local function ctrlPrompt(label)
  clr()
  W(cut(label, W0))
  return trimstr(I())
end

local function showTextView(title, text)
  local lines = {}
  for line in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
    lines[#lines + 1] = line
  end
  if #lines == 0 then lines[1] = "" end
  local rows = math.max(1, H0 - 2)
  local off = 0
  local screen = newScreen()
  while true do
    local out = { title }
    for i = off + 1, math.min(#lines, off + rows) do
      out[#out + 1] = lines[i]
    end
    out[#out + 1] = TR("up/down scroll   q back", "上下键滚动   q 返回")
    screen(out)
    local c, k = pk()
    local ch = chof(c)
    if k == 1 or c == 1 or c == 27 or ch == "q" then break end
    if k == 200 or c == 200 or ch == "w" then
      if off > 0 then off = off - 1 end
    elseif k == 208 or c == 208 or ch == "s" then
      if off < math.max(0, #lines - rows) then off = off + 1 end
    elseif k == 28 or c == 13 then
      break
    end
  end
end

-- Runs a key-triggered operation through the device io abstraction so local and
-- remote devices share the same code. Returns nil when the key is not handled.
local function controlOp(io, ch, remote)
  if ch == "x" then
    local ok, res = io.detect(3)
    return ok and (TR("Detect: ", "检测: ") .. tostring(res)) or (TR("err: ", "错误: ") .. tostring(res))
  elseif ch == "v" then
    local ok, res = io.compare(3)
    return ok and (TR("Compare: ", "比较: ") .. tostring(res)) or (TR("err: ", "错误: ") .. tostring(res))
  elseif ch == "i" then
    local ok, txt = io.inventory()
    if not ok then return TR("err: ", "错误: ") .. tostring(txt) end
    showTextView(TR("Inventory - ", "物品栏 - ") .. io.kind .. " " .. io.label, txt)
    return ""
  elseif ch == "o" then
    local ok, txt = io.recipes()
    if not ok then return TR("err: ", "错误: ") .. tostring(txt) end
    showTextView(TR("Recipes", "配方列表"), txt)
    return ""
  elseif ch == "m" then
    local s = ctrlPrompt(TR("craft recipe/count: ", "合成 配方/次数: "))
    if s == "" then return "" end
    local name, cnt = s:match("^(%S+)%s*(%d*)$")
    if not name then return TR("usage: craft <recipe> [n]", "用法: craft <配方> [数量]") end
    local ok, res = io.craft(name, tonumber(cnt) or 1)
    return ok and (TR("Crafted: ", "已合成: ") .. tostring(res)) or (TR("err: ", "错误: ") .. tostring(res))
  elseif ch == "l" then
    if remote then return TR("light: not supported remotely", "灯光: 远程不支持") end
    local s = ctrlPrompt(TR("light 0xRRGGBB: ", "灯光 0xRRGGBB: "))
    if s == "" then return "" end
    local hexs = s:match("0x(%x+)") or s:match("^(%x+)$")
    if not hexs then return TR("usage: light 0xRRGGBB", "用法: light 0xRRGGBB") end
    local v = tonumber(hexs, 16)
    local ok, err = io.action("setLightColor", v)
    return ok and (TR("Light: ", "灯光: ") .. hex(v)) or (TR("err: ", "错误: ") .. tostring(err))
  elseif ch == "y" and io.kind == "drone" then
    if remote then return TR("status: not supported remotely", "状态文本: 远程不支持") end
    local s = ctrlPrompt(TR("status text: ", "状态文本: "))
    if s == "" then return "" end
    local ok, err = io.action("setStatusText", s)
    return ok and TR("ok", "成功") or (TR("err: ", "错误: ") .. tostring(err))
  elseif (ch == "," or ch == ".") and io.kind == "robot" then
    local left = ch == ","
    local ok, err = io.moveSide(left and 5 or 4, 1)
    if not ok then return TR("err: ", "错误: ") .. tostring(err) end
    return left and TR("strafe left", "左移") or TR("strafe right", "右移")
  elseif ch == "b" and io.kind == "robot" then
    local s = ctrlPrompt(TR("facing n/e/s/w: ", "朝向 n/e/s/w: "))
    if s == "" then return "" end
    local want = ({
      n = 2, north = 2, ["北"] = 2,
      e = 5, east = 5, ["东"] = 5,
      s = 3, south = 3, ["南"] = 3,
      w = 4, west = 4, ["西"] = 4,
      ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5,
    })[s:lower()]
    if not want then return TR("usage: facing n/e/s/w", "用法: 朝向 n/e/s/w") end
    local ok, err = faceDirection(io, want)
    return ok and (TR("Facing: ", "朝向: ") .. facingName(want)) or (TR("err: ", "错误: ") .. tostring(err))
  elseif ch == "h" then
    local s = ctrlPrompt(TR("goto x y z: ", "goto x y z: "))
    if s == "" then return "" end
    local gx, gy, gz = s:match("^%s*(%-?%d+)%s+(%-?%d+)%s+(%-?%d+)%s*$")
    if not gx then return TR("usage: goto <x> <y> <z>", "用法: goto <x> <y> <z>") end
    local ok, err = io.gotoCoord(tonumber(gx), tonumber(gy), tonumber(gz))
    local nx, ny, nz = io.getPos()
    local nowTxt = type(nx) == "number" and string.format(TR(" (now %d,%d,%d)", " (当前 %d,%d,%d)"), nx, ny, nz) or ""
    if ok then return TR("Arrived", "已到达") .. nowTxt end
    return TR("Failed: ", "失败: ") .. tostring(err or TR("move failed", "移动失败")) .. nowTxt
  end
  return nil
end

local function controlHintLines(kind, remote)
  local robot = kind == "robot"
  local lines = {}
  if robot then
    lines[#lines + 1] = TR("arrows/wasd move and turn   u up   j down", "方向键/wasd 移动转向   u 上升   j 下降")
  else
    lines[#lines + 1] = TR("arrows/wasd move   u up   j down   +/- accel", "方向键/wasd 移动   u 上升   j 下降   +/- 加速")
  end
  local line2 = TR("e dig   t use   p place   k suck   g drop", "e 挖掘   t 使用   p 放置   k 吸取   g 丢弃")
  if robot then
    if remote then line2 = line2 .. TR("   ,/. strafe", "   ,/. 侧移")
    else line2 = line2 .. TR("   ,/. strafe   [/] slot", "   ,/. 侧移   [/] 槽位") end
  end
  lines[#lines + 1] = line2
  lines[#lines + 1] = TR("x detect   v compare   i inventory   o recipes", "x 检测   v 比较   i 物品栏   o 配方")
  local line4 = TR("m craft   h goto", "m 合成   h 前往")
  if robot then line4 = line4 .. TR("   b facing", "   b 朝向") end
  if not remote then
    if robot then line4 = line4 .. TR("   l light", "   l 灯光")
    else line4 = line4 .. TR("   l light   y status", "   l 灯光   y 状态文本") end
  end
  lines[#lines + 1] = line4
  lines[#lines + 1] = TR("c console   n waypoints   r refresh   q back", "c 命令控制台   n 路径点   r 刷新   q 返回")
  return lines
end

-- ---------- local control pages ----------

local function drawLocalRobot(p, addr, msg, lastCheck, screen)
  local out = {}
  local function add(s) out[#out + 1] = s end
  local name = call(p, "name")
  add(TR("Robot ", "机器人 ") .. tostring(type(name) == "string" and name or "robot") .. " @" .. tostring(addr))
  add(string.format(TR("%-10s%s", "%-12s%s"), TR("Status", "状态"), statusLine(true, lastCheck or nowSec(), nowSec())))
  local e, em = energyOf(p)
  if type(e) == "number" then
    local pct = (type(em) == "number" and em > 0) and math.floor(e * 100 / em) or nil
    add(string.format("%-10s%d / %d%s", TR("Energy", "能量"), math.floor(e),
      type(em) == "number" and math.floor(em) or 0,
      pct and (" (" .. pct .. "%)") or ""))
  else
    add(string.format("%-10s%s", TR("Energy", "能量"), TR("n/a", "无")))
  end
  local px, py, pz, pf = readNavPos(p)
  if type(px) == "number" then
    add(string.format(TR("%-10s%d, %d, %d  %s", "%-12s%d, %d, %d  %s"), TR("Position", "位置"), px, py, pz, facingName(pf)))
  else
    add(string.format("%-10s%s", TR("Position", "位置"), TR("n/a", "无")))
  end
  local inv = call(p, "inventorySize")
  local slot = call(p, "selectedSlot") or call(p, "select")
  local slots = type(inv) == "number" and tostring(math.floor(inv)) or TR("n/a", "无")
  if type(slot) == "number" then slots = slots .. TR(" (slot ", " (槽位 ") .. math.floor(slot) .. ")" end
  add(string.format(TR("%-10s%s", "%-12s%s"), TR("Slots", "槽位"), slots))
  local dur = TR("n/a", "无")
  if p.durability then
    local ok, d, err = pcall(p.durability)
    if ok and type(d) == "number" then dur = tostring(d)
    elseif ok and err then dur = tostring(err) end
  end
  add(string.format(TR("%-10s%s", "%-12s%s"), TR("Tool", "工具"), dur))
  add(string.format(TR("%-10s%s", "%-12s%s"), TR("Light", "灯光"), hex(call(p, "getLightColor"))))
  if msg and msg ~= "" then add(TR("Last  ", "最近  ") .. cut(msg, math.max(1, W0 - 6))) end
  for _, h in ipairs(controlHintLines("robot", false)) do add(h) end
  screen(out)
end

local function controlLocalRobot(addr, p)
  local io = makeLocalIO("robot", addr, p)
  local screen = newScreen()
  local msg = ""
  local lastCheck = nowSec()
  local slot = tonumber(call(p, "selectedSlot")) or tonumber(call(p, "select")) or 1
  while true do
    drawLocalRobot(p, addr, msg, lastCheck, screen)
    msg = ""
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if ch == "[" or ch == "]" then
        local size = tonumber(call(p, "inventorySize")) or 0
        if size < 1 then
          msg = TR("no slots", "无槽位")
        else
          local nextSlot = ((slot - 1 + (ch == "]" and 1 or -1)) % size) + 1
          local ok, err = io.action("select", nextSlot)
          if ok then slot = nextSlot; msg = TR("Slot ", "槽位 ") .. nextSlot
          else msg = TR("err: ", "错误: ") .. tostring(err) end
        end
      end
      local op = controlOp(io, ch)
      if op ~= nil then msg = op
      elseif ch == "c" then commandConsole(io)
      elseif ch == "n" then waypointScreen(io)
      elseif k == 200 or c == 200 or ch == "w" then msg = run(p, "fwd", "move", 3)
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
    lastCheck = nowSec()
  end
end

local function drawLocalDrone(p, addr, msg, lastCheck, screen)
  local out = {}
  local function add(s) out[#out + 1] = s end
  local name = call(p, "name")
  add(TR("Drone ", "无人机 ") .. tostring(type(name) == "string" and name or "drone") .. " @" .. tostring(addr))
  add(string.format(TR("%-10s%s", "%-12s%s"), TR("Status", "状态"), statusLine(true, lastCheck or nowSec(), nowSec())))
  local st = call(p, "getStatusText")
  if type(st) == "string" and st ~= "" then add(string.format(TR("%-9s%s", "%-12s%s"), TR("Status", "状态"), st)) end
  local e, em = energyOf(p)
  if type(e) == "number" then
    local pct = (type(em) == "number" and em > 0) and math.floor(e * 100 / em) or nil
    add(string.format("%-9s%d / %d%s", TR("Energy", "能量"), math.floor(e),
      type(em) == "number" and math.floor(em) or 0,
      pct and (" (" .. pct .. "%)") or ""))
  else
    add(string.format("%-9s%s", TR("Energy", "能量"), TR("n/a", "无")))
  end
  local px, py, pz, pf = readNavPos(p)
  if type(px) == "number" then
    add(string.format(TR("%-9s%d, %d, %d  %s", "%-12s%d, %d, %d  %s"), TR("Position", "位置"), px, py, pz, facingName(pf)))
  else
    add(string.format("%-9s%s", TR("Position", "位置"), TR("n/a", "无")))
  end
  add(string.format(TR("%-9s%s / %s m/s", "%-12s%s / %s 米/秒"), TR("Velocity", "速度"), fnum(call(p, "getVelocity")), fnum(call(p, "getMaxVelocity"))))
  add(string.format(TR("%-9s%s m", "%-12s%s 米"), TR("Offset", "偏移"), fnum(call(p, "getOffset"))))
  add(string.format(TR("%-9s%s m/s2", "%-12s%s 米/秒2"), TR("Accel", "加速度"), fnum(call(p, "getAcceleration"))))
  add(string.format(TR("%-9s%s", "%-12s%s"), TR("Light", "灯光"), hex(call(p, "getLightColor"))))
  if msg and msg ~= "" then add(TR("Last  ", "最近  ") .. cut(msg, math.max(1, W0 - 6))) end
  for _, h in ipairs(controlHintLines("drone", false)) do add(h) end
  screen(out)
end

local function controlLocalDrone(addr, p)
  local io = makeLocalIO("drone", addr, p)
  local screen = newScreen()
  local msg = ""
  local lastCheck = nowSec()
  while true do
    drawLocalDrone(p, addr, msg, lastCheck, screen)
    msg = ""
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      local op = controlOp(io, ch)
      if op ~= nil then msg = op
      elseif ch == "c" then commandConsole(io)
      elseif ch == "n" then waypointScreen(io)
      elseif k == 200 or c == 200 or ch == "w" then msg = run(p, TR("north", "北"), "move", 0, 0, -1)
      elseif k == 208 or c == 208 or ch == "s" then msg = run(p, TR("south", "南"), "move", 0, 0, 1)
      elseif k == 203 or c == 203 or ch == "a" then msg = run(p, TR("west", "西"), "move", -1, 0, 0)
      elseif k == 205 or c == 205 or ch == "d" then msg = run(p, TR("east", "东"), "move", 1, 0, 0)
      elseif ch == "u" then msg = run(p, "up", "move", 0, 1, 0)
      elseif ch == "j" then msg = run(p, "down", "move", 0, -1, 0)
      elseif ch == "=" or ch == "+" then
        local a0 = call(p, "getAcceleration")
        if type(a0) == "number" then msg = run(p, "accel", "setAcceleration", a0 + 1)
        else msg = TR("accel: n/a", "加速: 无") end
      elseif ch == "-" then
        local a0 = call(p, "getAcceleration")
        if type(a0) == "number" then msg = run(p, "accel", "setAcceleration", math.max(0, a0 - 1))
        else msg = TR("accel: n/a", "加速: 无") end
      elseif ch == "e" then msg = run(p, "dig", "swing", 3)
      elseif ch == "t" then msg = run(p, "use", "use", 3)
      elseif ch == "p" then msg = run(p, "place", "place", 3)
      elseif ch == "k" then msg = run(p, "suck", "suck", 3)
      elseif ch == "g" then msg = run(p, "drop", "drop", 3, 64)
      end
    end
    lastCheck = nowSec()
  end
end

-- ---------- install EFI ----------

local function installEFI()
  clr()
  local path = "/robot-efi.lua"
  local saved = V(path, FW)
  W(TR("Install Robot/Drone EFI (MR1)\n\n", "安装机器人/无人机 EFI (MR1)\n\n"))
  W(TR("Firmware size: ", "固件大小: ") .. #FW .. TR(" / 4096 bytes\n", " / 4096 字节\n"))
  if saved then W(TR("Saved to: ", "已保存到: ") .. path .. "\n") else W(TR("Save failed: ", "保存失败: ") .. path .. "\n") end
  local ea = component.list and component.list("eeprom") and component.list("eeprom")()
  local e = ea and component.proxy and component.proxy(ea)
  if not e then
    W(TR("\nNo EEPROM component found.\n", "\n未找到 EEPROM 组件。\n"))
    W(TR("Copy the file to a computer with an EEPROM and use flash.\n", "请将文件复制到带 EEPROM 的电脑并使用 flash。\n"))
    W(TR("\npress any key...", "\n按任意键..."))
    pk()
    return
  end
  local cur = ""
  if e.get then
    local ok, x = pcall(e.get)
    if ok and type(x) == "string" then cur = x end
  end
  local lab = "eeprom"
  if e.getLabel then
    local ok, l = pcall(e.getLabel)
    if ok and type(l) == "string" and l ~= "" then lab = l end
  end
  W(TR("\nEEPROM: ", "\nEEPROM: ") .. lab .. TR(" (", " (") .. #cur .. TR(" bytes)\n", " 字节)\n"))
  if cur:sub(1, 8) == "--MiniOS" then
    W(TR("Warning: this EEPROM contains MiniOS!\n", "警告: 此 EEPROM 包含 MiniOS!\n"))
  end
  W(TR("Flash this EFI to the EEPROM? (y/n) ", "是否将此 EFI 刷入 EEPROM? (y/n) "))
  local ans = (I() or ""):match("^%s*(%a)")
  if not ans or ans:lower() ~= "y" then
    W(TR("Cancelled. Firmware file saved as ", "已取消。固件文件保存为 ") .. path .. "\n")
    W(TR("\npress any key...", "\n按任意键..."))
    pk()
    return
  end
  if #FW > 4096 then
    W(TR("Firmware too large for EEPROM.\n", "固件过大，无法写入 EEPROM。\n"))
    W(TR("\npress any key...", "\n按任意键..."))
    pk()
    return
  end
  if cur:sub(1, 8) == "--MiniOS" then
    if V("/minios.lua", cur) then W(TR("Backup saved: /minios.lua\n", "备份已保存: /minios.lua\n")) end
  end
  if not e.set then
    W(TR("This EEPROM cannot be written (no set method).\n", "此 EEPROM 无法写入 (无 set 方法)。\n"))
    W(TR("\npress any key...", "\n按任意键..."))
    pk()
    return
  end
  local ok, r, m = pcall(e.set, FW)
  if ok and r ~= false then
    local label = "RobotEFI"
    if e.setLabel then
      local lo, lr, le = pcall(e.setLabel, label)
      if lo and lr ~= false and lr ~= nil then
        W(TR("Flash ok. Label: ", "刷写成功。标签: ") .. tostring(lr) .. TR(". Put this EEPROM into the robot or drone.\n", "。请将此 EEPROM 装入机器人或无人机。\n"))
      else
        W(TR("Flash ok. Label failed: ", "刷写成功。标签设置失败: ") .. tostring(lo and le or lr) .. "\n")
      end
    else
      W(TR("Flash ok. Put this EEPROM into the robot or drone.\n", "刷写成功。请将此 EEPROM 装入机器人或无人机。\n"))
    end
  else
    W(TR("Flash failed: ", "刷写失败: ") .. tostring(ok and m or r) .. "\n")
  end
  W(TR("\npress any key...", "\n按任意键..."))
  pk()
end

-- ---------- discovery and remote control ----------

local ACTNAME = { M = "move", T = "turn", E = "dig", U = "use", L = "place", K = "suck", G = "drop", C = "accel", R = "craft", Q = "recipes", I = "inventory", D = "detect", F = "compare", V = "waypoint" }
local ACTNAME_ZH = { M = "移动", T = "转向", E = "挖掘", U = "使用", L = "放置", K = "吸取", G = "丢弃", C = "加速", R = "合成", Q = "配方", I = "物品栏", D = "检测", F = "比较", V = "路径点" }

-- Firmware v4+ expects the target modem address in the payload ("MR1", target,
-- cmd, ...) so nearby devices ignore wireless traffic addressed to others.
-- Old v3 firmware keeps the previous untargeted format for compatibility.
local REMOTE_TARGETED = {}
local remoteKnown = {}
local function sendCmd(m, target, ...)
  if not m or not m.send then return false end
  local r
  if REMOTE_TARGETED[target] then
    r = { pcall(m.send, target, REMOTE_PORT, "MR1", target, ...) }
  else
    r = { pcall(m.send, target, REMOTE_PORT, "MR1", ...) }
  end
  return r[1]
end

local function applyRemoteStatus(info, a)
  local now = nowSec()
  info.lastSeen = now
  info.lastCheck = now
  info.online = true
  info.kind = tostring(a[8] or info.kind)
  info.label = tostring(a[9] or info.label)
  if info.addr and remoteKnown[info.addr] then
    local k = remoteKnown[info.addr]
    k.lastSeen = now
    k.kind = info.kind
    k.label = info.label
  end
  local vals
  if type(a[10]) == "string" then
    -- Packed payload (firmware v3): "e,em,light,x,y,z,facing,v".
    -- OpenComputers limits modem.send to 8 extra arguments by default.
    vals = {}
    for s in a[10]:gmatch("[^,]+") do vals[#vals + 1] = tonumber(s) end
  else
    vals = { tonumber(a[10]), tonumber(a[11]), tonumber(a[12]), tonumber(a[13]),
      tonumber(a[14]), tonumber(a[15]), tonumber(a[16]), tonumber(a[17]) }
  end
  info.e, info.em, info.light = vals[1], vals[2], vals[3]
  local x, y, z, f, v = vals[4], vals[5], vals[6], vals[7], vals[8]
  info.v = v
  local noPos = not x or not y or not z
  if not noPos and x == -1 and y == -1 and z == -1 and (not f or f < 0) then noPos = true end
  if not noPos then
    info.x, info.y, info.z = math.floor(x), math.floor(y), math.floor(z)
  else
    info.x, info.y, info.z = nil, nil, nil
  end
  if f and f >= 2 and f <= 5 then info.facing = math.floor(f) else info.facing = nil end
end

local function applyPredictedMove(info, side)
  if type(info.x) ~= "number" or type(info.z) ~= "number" then return end
  if side == 1 then
    info.y = (tonumber(info.y) or 0) + 1
  elseif side == 0 then
    info.y = (tonumber(info.y) or 0) - 1
  else
    local f = info.facing
    local v = f and FACING_VEC[f]
    if not v then return end
    local dx, dz = 0, 0
    if side == 3 then
      dx, dz = v[1], v[2]
    elseif side == 2 then
      dx, dz = -v[1], -v[2]
    elseif side == 4 then
      local r = RIGHT_OF[f]
      local rv = r and FACING_VEC[r]
      if rv then dx, dz = rv[1], rv[2] end
    elseif side == 5 then
      local l = LEFT_OF[f]
      local lv = l and FACING_VEC[l]
      if lv then dx, dz = lv[1], lv[2] end
    else
      return
    end
    info.x = info.x + dx
    info.z = info.z + dz
  end
end

local function makeRemoteIO(m, target, info)
  local io = { kind = info.kind, label = info.label, addr = info.addr, target = target, remote = true, online = false, lastCheck = nowSec() }
  local function waitFor(test, timeout)
    local deadline = computer.uptime() + (timeout or 3)
    while computer.uptime() < deadline do
      local wt = deadline - computer.uptime()
      if wt > 0.2 then wt = 0.2 end
      local a = { computer.pullSignal(wt) }
      if a[1] == "modem_message" and a[3] == target and a[4] == REMOTE_PORT and a[6] == "MR1" then
        local res = test(a)
        if res ~= nil then return res, a end
      end
    end
    return nil
  end
  function io.refresh()
    info.lastCheck = nowSec()
    if not sendCmd(m, target, "S") then info.online = false; return false end
    local ok = waitFor(function(a)
      if a[7] == "S" then
        applyRemoteStatus(info, a)
        return true
      end
    end, 2)
    if not ok then info.online = false end
    return ok == true
  end
  function io.getStatus()
    return info.online == true, info.lastCheck or nowSec()
  end
  function io.getPos()
    return info.x, info.y, info.z, info.facing
  end
  function io.getFacing()
    return info.facing
  end
  function io.getEnergy()
    return info.e, info.em
  end
  function io.getSpeed()
    return info.v
  end
  local function remoteAction(act, ...)
    info.lastCheck = nowSec()
    if not sendCmd(m, target, act, ...) then info.online = false; return false, TR("no modem", "无调制解调器") end
    local res = waitFor(function(a)
      if a[7] == "S" then
        applyRemoteStatus(info, a)
        return nil
      end
      if a[7] == "A" and tostring(a[8]) == act then
        return { ok = a[9] == 1, text = a[10] }
      end
    end, 4)
    if not res then info.online = false; return false, TR("timeout", "超时") end
    info.online = true
    info.lastSeen = nowSec()
    return res.ok, res.text
  end
  function io.moveSide(side, count)
    if info.kind ~= "robot" then return false, TR("not a robot", "不是机器人") end
    count = tonumber(count) or 1
    for _ = 1, count do
      local ok, text = remoteAction("M", side)
      if not ok then
        io.refresh()
        return false, text
      end
      applyPredictedMove(info, side)
    end
    return true
  end
  function io.moveDelta(dx, dy, dz)
    if info.kind ~= "drone" then return io.moveSide(3, 1) end
    local ok, text = remoteAction("M", dx, dy, dz)
    if ok then
      io.refresh()
      return true, TR("moving", "移动中")
    end
    return false, text
  end
  function io.turn(cw, count)
    if info.kind ~= "robot" then return false, TR("not a robot", "不是机器人") end
    count = tonumber(count) or 1
    for _ = 1, count do
      local ok, text = remoteAction("T", cw and 1 or 0)
      if not ok then
        io.refresh()
        return false, text
      end
      if info.facing then
        info.facing = cw and FACING_CW[info.facing] or FACING_CCW[info.facing]
      end
    end
    return true
  end
  local actionMap = { swing = "E", use = "U", place = "L", suck = "K", drop = "G" }
  function io.action(name)
    local act = actionMap[name]
    if not act then return false, TR("n/a", "无") end
    local ok, text = remoteAction(act)
    return ok, text
  end
  function io.detect(side) return remoteAction("D", tonumber(side) or 3) end
  function io.compare(side) return remoteAction("F", tonumber(side) or 3) end
  local function naHint(ok, res, en, zh)
    if not ok and tostring(res) == "n/a" then return false, TR(en, zh) end
    return ok, res
  end
  function io.craft(name, count)
    local n = tonumber(count) or 1
    if n == 1 and tonumber(name) then n = tonumber(name) end
    local ok, res = remoteAction("R", name, n)
    ok, res = naHint(ok, res,
      "crafting unavailable: install Crafting Upgrade on the device and reinstall EFI (real OC)",
      "合成不可用：真实 OC 请在设备上安装合成升级并重装 EFI")
    if ok and res == "ok" then res = TR("ok", "成功") end
    return ok, res
  end
  function io.recipes()
    local ok, res = remoteAction("Q")
    if not ok and tostring(res) == "n/a" then return true, craftGuide() end
    return ok, res
  end
  function io.inventory()
    local ok, res = remoteAction("I")
    return naHint(ok, res,
      "inventory unavailable: restart device/update mods.lua, or in real OC install inventory_controller upgrade and reinstall EFI",
      "物品栏不可用：模拟器请重启设备/更新 mods.lua；真实 OC 请安装 inventory_controller 升级并重装 EFI")
  end
  function io.getWaypoints(range)
    if not sendCmd(m, target, "W", tonumber(range) or 32) then return {} end
    local list, total, deadline = {}, nil, computer.uptime() + 1.5
    while computer.uptime() < deadline do
      local wt = deadline - computer.uptime()
      if wt > 0.2 then wt = 0.2 end
      local a = { computer.pullSignal(wt) }
      if a[1] == "modem_message" and a[3] == target and a[4] == REMOTE_PORT and a[6] == "MR1" then
        if a[7] == "S" then
          applyRemoteStatus(info, a)
        elseif a[7] == "W" then
          total = tonumber(a[10]) or 0
          if total == 0 then return {} end
          local idx = tonumber(a[9]) or (#list + 1)
          local dx, dy, dz
          if type(a[12]) == "string" then
            local t = {}
            for s in a[12]:gmatch("[^,]+") do t[#t + 1] = tonumber(s) end
            dx, dy, dz = t[1], t[2], t[3]
          else
            dx, dy, dz = tonumber(a[12]), tonumber(a[13]), tonumber(a[14])
          end
          list[#list + 1] = {
            idx = idx,
            label = tostring(a[11] or ("wp" .. idx)),
            dx = dx or 0,
            dy = dy or 0,
            dz = dz or 0,
          }
          if #list >= total then break end
        end
      end
    end
    table.sort(list, function(a, b) return a.idx < b.idx end)
    return list
  end
  function io.addWaypoint(x, y, z, label)
    -- The firmware places the waypoint at the robot's own position.
    local ok, text = remoteAction("V", tostring(label or "wp"))
    return ok, text
  end
  function io.gotoCoord(tx, ty, tz)
    local ok, err = gotoCoord(io, tx, ty, tz)
    io.refresh()
    return ok, err
  end
  function io.gotoWaypoint(wp, range)
    if not wp then return false, TR("waypoint not found", "未找到路径点") end
    io.refresh()
    local x, y, z = io.getPos()
    if not x then return false, TR("no navigation", "无导航") end
    return io.gotoCoord(x + (tonumber(wp.dx) or 0), y + (tonumber(wp.dy) or 0), z + (tonumber(wp.dz) or 0))
  end
  return io
end

local function discover()
  local list = {}
  local scanAt = nowSec()
  eachComponent(function(addr, typ)
    if typ == "robot" or typ == "drone" then
      local ok, p = pcall(component.proxy, addr)
      if ok and p then
        local nm = call(p, "name")
        list[#list + 1] = {
          kind = typ, addr = addr, label = tostring(type(nm) == "string" and nm or addr),
          local_ = true, proxy = p, online = true, lastCheck = scanAt
        }
      end
    end
  end)
  local m = fd("modem")
  local seen = {}
  if m then
    if m.open then pcall(m.open, REMOTE_PORT) end
    local upd = computer.uptime
    local start = upd()
    local deadline = start + 2
    local nextPing = start
    while upd() < deadline do
      local now = upd()
      if now >= nextPing then
        if m.broadcast then pcall(m.broadcast, REMOTE_PORT, "MR1", "P") end
        nextPing = now + 0.4
      end
      local wt = deadline - now
      local untilPing = nextPing - now
      if untilPing > 0 and untilPing < wt then wt = untilPing end
      if wt > 0.25 then wt = 0.25 end
      if wt < 0.02 then wt = 0.02 end
      local ev, _, from, port, _, tag, cmd, kind, label, fwver = computer.pullSignal(wt)
      if ev == "modem_message" and port == REMOTE_PORT and tag == "MR1" and cmd == "H" and from then
        local key = tostring(from)
        seen[key] = true
        local kn = tostring(kind or "robot")
        local lb = tostring(label or from)
        local fw = type(fwver) == "string" and fwver or nil
        remoteKnown[key] = { kind = kn, label = lb, fw = fw, target = from, lastSeen = nowSec() }
        REMOTE_TARGETED[key] = (fw == "v4")
      end
    end
  end
  -- Show every known remote device: online if it answered this scan, offline otherwise.
  local addrs = {}
  for addr in pairs(remoteKnown) do addrs[#addrs + 1] = addr end
  table.sort(addrs)
  for _, addr in ipairs(addrs) do
    local info = remoteKnown[addr]
    local on = seen[addr] == true
    list[#list + 1] = {
      kind = info.kind, addr = addr, label = info.label, remote = true, target = info.target,
      fw = info.fw, online = on, lastCheck = on and nowSec() or (info.lastSeen or nowSec())
    }
    REMOTE_TARGETED[addr] = (info.fw == "v4")
  end
  return list, m
end

local function controlRemote(m, d)
  local info = { kind = d.kind, label = d.label, addr = d.addr, fw = d.fw, online = false, lastCheck = nowSec(), lastSeen = nil }
  local msg = ""
  local screen = newScreen()
  local function draw()
    local out = {}
    local function add(s) out[#out + 1] = s end
    add(TR("Remote ", "远程 ") .. info.kind .. " " .. tostring(info.label) .. " @" .. tostring(info.addr))
    add(string.format(TR("%-10s%s", "%-12s%s"), TR("Status", "状态"), statusLine(info.online == true, info.lastCheck, nowSec())))
    if type(info.e) == "number" and info.e >= 0 then
      local em = type(info.em) == "number" and info.em >= 0 and info.em or 0
      local pct = em > 0 and math.floor(info.e * 100 / em) or nil
      add(string.format("%-10s%d / %d%s", TR("Energy", "能量"), math.floor(info.e), math.floor(em),
        pct and (" (" .. pct .. "%)") or ""))
    else
      add(string.format("%-10s%s", TR("Energy", "能量"), TR("n/a", "无")))
    end
    if type(info.light) == "number" and info.light >= 0 then
      add(string.format("%-10s0x%06X", TR("Light", "灯光"), math.floor(info.light) % 0x1000000))
    else
      add(string.format(TR("%-10s%s", "%-12s%s"), TR("Light", "灯光"), TR("n/a", "无")))
    end
    if type(info.x) == "number" then
      add(string.format(TR("%-10s%d, %d, %d  %s", "%-12s%d, %d, %d  %s"), TR("Position", "位置"), math.floor(info.x), math.floor(info.y or 0), math.floor(info.z or 0), facingName(info.facing)))
    else
      add(string.format("%-10s%s", TR("Position", "位置"), TR("n/a", "无")))
    end
    if msg ~= "" then add(TR("Last  ", "最近  ") .. cut(msg, math.max(1, W0 - 6))) end
    if info.kind == "drone" then
      if type(info.v) == "number" and info.v >= 0 then
        add(string.format(TR("%-10s%.2f", "%-12s%.2f"), TR("Speed", "速度"), info.v))
      else
        add(string.format(TR("%-10s%s", "%-12s%s"), TR("Speed", "速度"), TR("n/a", "无")))
      end
    end
    if info.fw then
      add(string.format(TR("%-10s%s", "%-12s%s"), TR("Firmware", "固件"), tostring(info.fw)))
      if info.fw ~= "v4" then
        add(TR("Old EFI: reinstall EFI on the device to avoid interference with nearby devices",
          "旧版 EFI：请在设备上重装 EFI，避免附近多台设备互相干扰"))
      end
    else
      add(TR("Firmware unknown (old EFI)", "固件未知（旧版固件）"))
    end
    if info.lastSeen and (type(info.e) ~= "number" or info.e < 0)
      and (type(info.light) ~= "number" or info.light < 0) and type(info.x) ~= "number" then
      add(TR("Device reported no state: reinstall EFI on it", "设备未上报状态：请在设备上重新安装 EFI"))
    end
    for _, h in ipairs(controlHintLines(info.kind, true)) do add(h) end
    screen(out)
  end
  local io = makeRemoteIO(m, d.target, info)
  -- The device replies to our modem address on REMOTE_PORT, so the port has to
  -- be open here as well (discovery opens it, but a control session must not
  -- depend on that having succeeded).
  if m and m.open then pcall(m.open, REMOTE_PORT) end
  local dirty = true
  local lastPoll = 0
  local pin = false
  while true do
    local now = nowSec()
    if info.lastSeen and now - info.lastSeen > 3 and info.online then
      info.online = false
      dirty = true
    end
    if dirty then
      draw()
      dirty = false
    end
    if now - lastPoll >= 1 then
      sendCmd(m, d.target, "S")
      info.lastCheck = now
      lastPoll = now
    end
    local a = { computer.pullSignal(0.25) }
    local ev = a[1]
    if ev == "key_down" then
      dirty = true
      pin = false
      local c, k = a[3], a[4]
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      local op = controlOp(io, ch, true)
      if op ~= nil then
        if op ~= "" then msg = op; pin = true end
        lastPoll = 0
      elseif ch == "c" then
        commandConsole(io)
        lastPoll = 0
      elseif ch == "n" then
        waypointScreen(io)
        lastPoll = 0
      elseif k == 200 or c == 200 or ch == "w" then
        if info.kind == "robot" then sendCmd(m, d.target, "M", 3) msg = TR("fwd sent", "已发送前进")
        else sendCmd(m, d.target, "M", 0, 0, -1) msg = TR("north sent", "已发送向北") end
      elseif k == 208 or c == 208 or ch == "s" then
        if info.kind == "robot" then sendCmd(m, d.target, "M", 2) msg = TR("back sent", "已发送后退")
        else sendCmd(m, d.target, "M", 0, 0, 1) msg = TR("south sent", "已发送向南") end
      elseif k == 203 or c == 203 or ch == "a" then
        if info.kind == "robot" then sendCmd(m, d.target, "T", 0) msg = TR("left sent", "已发送左转")
        else sendCmd(m, d.target, "M", -1, 0, 0) msg = TR("west sent", "已发送向西") end
      elseif k == 205 or c == 205 or ch == "d" then
        if info.kind == "robot" then sendCmd(m, d.target, "T", 1) msg = TR("right sent", "已发送右转")
        else sendCmd(m, d.target, "M", 1, 0, 0) msg = TR("east sent", "已发送向东") end
      elseif ch == "u" then
        if info.kind == "robot" then sendCmd(m, d.target, "M", 1) else sendCmd(m, d.target, "M", 0, 1, 0) end
        msg = TR("up sent", "已发送上升")
      elseif ch == "j" then
        if info.kind == "robot" then sendCmd(m, d.target, "M", 0) else sendCmd(m, d.target, "M", 0, -1, 0) end
        msg = TR("down sent", "已发送下降")
      elseif info.kind == "drone" and (ch == "=" or ch == "+") then
        sendCmd(m, d.target, "C", 1) msg = TR("accel + sent", "已发送加速 +")
      elseif info.kind == "drone" and ch == "-" then
        sendCmd(m, d.target, "C", -1) msg = TR("accel - sent", "已发送加速 -")
      elseif ch == "e" then sendCmd(m, d.target, "E") msg = TR("dig sent", "已发送挖掘")
      elseif ch == "t" then sendCmd(m, d.target, "U") msg = TR("use sent", "已发送使用")
      elseif ch == "p" then sendCmd(m, d.target, "L") msg = TR("place sent", "已发送放置")
      elseif ch == "k" then sendCmd(m, d.target, "K") msg = TR("suck sent", "已发送吸取")
      elseif ch == "g" then sendCmd(m, d.target, "G") msg = TR("drop sent", "已发送丢弃")
      elseif ch == "r" then sendCmd(m, d.target, "S") msg = TR("status sent", "已发送状态请求") lastPoll = now end
    elseif ev == "modem_message" then
      local from, port, tag, cmd = a[3], a[4], a[6], a[7]
      if from == d.target and port == REMOTE_PORT and tag == "MR1" then
        if cmd == "S" then
          applyRemoteStatus(info, a)
          if not pin then msg = "" end
          dirty = true
        elseif cmd == "A" then
          local act, okflag, mtext = a[8], a[9], a[10]
          info.online = true
          info.lastSeen = nowSec()
          local an = ACTNAME[act] or tostring(act)
          msg = TR(an, ACTNAME_ZH[act] or an) .. ": " ..
            (okflag == 1 and "" or TR("fail ", "失败 ")) .. tostring(mtext or "")
          dirty = true
        end
      end
    end
  end
  d.online = info.online
  d.lastCheck = info.lastCheck
  d.lastSeen = info.lastSeen
end

local function controlDevices()
  local m
  local quit = false
  local screen = newScreen()
  while not quit do
    clr()
    W(TR("Scanning robots and drones...\n", "正在扫描机器人和无人机...\n"))
    local list
    list, m = discover()
    local sel = 1
    while true do
      local now = nowSec()
      local out = {}
      local function add(s) out[#out + 1] = s end
      if #list == 0 then
        add(TR("No robot or drone found.", "未找到机器人或无人机。"))
        add("")
        add(TR("r rescan   q back", "r 重新扫描   q 返回"))
      else
        add(TR("Select device", "选择设备"))
        add("")
        for i, d in ipairs(list) do
          local prefix = i == sel and "> " or "  "
          local src = d.local_ and TR("local", "本地") or TR("remote", "远程")
          local st = onlineText(d.online ~= false) .. " " .. agoText(d.lastCheck, now)
          local fwtxt = (d.remote and d.fw) and (" " .. d.fw) or ""
          add(cut(prefix .. i .. ". [" .. st .. "] " .. d.kind .. " " .. d.label .. " @" .. d.addr .. " (" .. src .. ")" .. fwtxt, W0))
        end
        add("")
        add(TR("arrows select   enter control   r rescan   q back", "方向键选择   回车控制   r 重新扫描   q 返回"))
      end
      screen(out)
      local c, k = pk()
      if c or k then
        local ch = chof(c)
        if k == 1 or c == 1 or c == 27 or ch == "q" then
          quit = true
          break
        elseif ch == "r" then
          break
        elseif #list > 0 then
          if k == 200 or c == 200 or ch == "w" then
            if sel > 1 then sel = sel - 1 end
          elseif k == 208 or c == 208 or ch == "s" then
            if sel < #list then sel = sel + 1 end
          elseif k == 28 or k == 156 or c == 13 or c == 28 then
            local d = list[sel]
            if d then
              if d.local_ then
                if d.kind == "robot" then controlLocalRobot(d.addr, d.proxy)
                else controlLocalDrone(d.addr, d.proxy) end
              else
                controlRemote(m, d)
              end
            end
          end
        end
      end
    end
  end
end

-- ---------- main menu ----------

local function drawMenu(sel, screen)
  local out = {}
  local function add(s) out[#out + 1] = s end
  add(TR("MiniOS Robot Center", "MiniOS 机器人中心"))
  local x, y, z, f = readNavPos()
  local posTxt = type(x) == "number" and string.format(TR("Position: %d, %d, %d  %s", "位置: %d, %d, %d  %s"), x, y, z, facingName(f)) or TR("Position: n/a", "位置: 无")
  add(cut(posTxt, W0))
  add("")
  add((sel == 1 and "> " or "  ") .. TR("1. Install EFI (robot/drone firmware)", "1. 安装 EFI (机器人/无人机固件)"))
  add((sel == 2 and "> " or "  ") .. TR("2. Control devices", "2. 控制设备"))
  add("")
  add(TR("arrows select   enter confirm   q quit", "方向键选择   回车确认   q 退出"))
  screen(out)
end

D.robot = function()
  local sel = 1
  local screen = newScreen()
  while true do
    drawMenu(sel, screen)
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if k == 200 or c == 200 or ch == "w" then
        sel = sel == 1 and 2 or 1
      elseif k == 208 or c == 208 or ch == "s" then
        sel = sel == 1 and 2 or 1
      elseif ch == "1" then
        sel = 1
        installEFI()
      elseif ch == "2" then
        sel = 2
        controlDevices()
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        if sel == 1 then installEFI() else controlDevices() end
      end
    end
  end
  local m = fd("modem")
  if m and m.close then pcall(m.close, REMOTE_PORT) end
  clr()
  W(TR("robot: closed\n", "机器人: 已关闭\n"))
end
