-- robot 1.3 - robot center: install EFI and control local/remote robots and drones
-- (adds: robot; deps: ui)
-- Main menu:
--   1. Install EFI  - build the MR1 firmware for robots/drones and flash EEPROM
--   2. Control      - discover local and remote robots/drones and pick one
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()

local REMOTE_PORT = 7788

-- MR1 firmware: runs from the EEPROM of a robot or drone, listens on a
-- wireless modem and executes remote control commands.
local FW = [[-- MiniOS Robot EFI (MR1)
local PORT=7788
local function first(t)
  local ok,it=pcall(component.list,t)
  if not ok or not it then return nil end
  local a=it()
  if not a then return nil end
  local okp,p=pcall(component.proxy,a)
  if okp then return p,a end
end
local p=first("robot")
local kind="robot"
if not p then p=first("drone") kind="drone" end
if not p then
  while true do computer.pullSignal(1) end
end
local label=kind
local okn,n=pcall(p.name)
if okn and type(n)=="string" and n~="" then label=n end
local m=first("modem")
if m and m.open then pcall(m.open,PORT) end
local mo=first("mods")
local function send(a,...)
  if m and m.send then pcall(m.send,a,PORT,"MR1",...) end
end
local function get(f,...)
  if not f then return nil end
  local ok,r=pcall(f,...)
  if ok then return r end
end
local function eng(name)
  if mo and mo.getEnergy then
    local ok,e,me=pcall(mo.getEnergy)
    if ok and type(e)=="number" then
      if name=="energy" then return e end
      if type(me)=="number" then return me end
      if mo.getMaxEnergy then
        local ok2,m2=pcall(mo.getMaxEnergy)
        if ok2 and type(m2)=="number" then return m2 end
      end
    end
  end
  local f=computer and computer[name]
  if f then
    local ok,v=pcall(f)
    if ok and type(v)=="number" then return v end
  end
  return get(p[name])
end
local function status()
  local e=eng("energy") or -1
  local em=eng("maxEnergy") or -1
  local lc=get(p.getLightColor) or -1
  return math.floor(e),math.floor(em),math.floor(lc)
end
local function rep(to,act,ok,v,err)
  local s
  if not ok then s=tostring(v)
  elseif v==false then s="fail"
  elseif v==nil then s=tostring(err or "ok")
  else s=tostring(v) end
  send(to,"A",act,ok and 1 or 0,s)
end
while true do
  local ev,_,from,port,_,tag,cmd,a1,a2,a3=computer.pullSignal()
  if ev=="modem_message" and port==PORT and tag=="MR1" then
    if cmd=="P" then
      send(from,"H",kind,label)
    elseif cmd=="S" then
      local e,em,lc=status()
      send(from,"S",kind,label,e,em,lc)
    elseif cmd=="M" then
      local ok,v,e
      if kind=="robot" then ok,v,e=pcall(p.move,a1)
      else ok,v,e=pcall(p.move,a1,a2,a3) end
      rep(from,"M",ok,v,e)
    elseif cmd=="T" then
      local ok,v,e=pcall(p.turn,a1==1 or a1==true)
      rep(from,"T",ok,v,e)
    elseif cmd=="E" then
      local ok,v,e=pcall(p.swing,3) rep(from,"E",ok,v,e)
    elseif cmd=="U" then
      local ok,v,e=pcall(p.use,3) rep(from,"U",ok,v,e)
    elseif cmd=="L" then
      local ok,v,e=pcall(p.place,3) rep(from,"L",ok,v,e)
    elseif cmd=="K" then
      local ok,v,e=pcall(p.suck,3) rep(from,"K",ok,v,e)
    elseif cmd=="G" then
      local ok,v,e=pcall(p.drop,3,64) rep(from,"G",ok,v,e)
    elseif cmd=="C" then
      local cur=get(p.getAcceleration)
      local ok,v,e
      if type(cur)=="number" then
        local nv=cur+(tonumber(a1) or 0)
        if nv<0 then nv=0 end
        ok,v,e=pcall(p.setAcceleration,nv)
      else
        ok,v,e=false,nil,"no accel"
      end
      rep(from,"C",ok,v,e)
    end
  end
end
]]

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

-- ---------- local control pages ----------

local function drawLocalRobot(p, addr, msg)
  clr()
  local out = {}
  local function add(s) out[#out + 1] = s end
  local name = call(p, "name")
  add("Robot " .. tostring(type(name) == "string" and name or "robot") .. " @" .. tostring(addr))
  local e, em = energyOf(p)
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
  if p.durability then
    local ok, d, err = pcall(p.durability)
    if ok and type(d) == "number" then dur = tostring(d)
    elseif ok and err then dur = tostring(err) end
  end
  add(string.format("%-10s%s", "Tool", dur))
  add(string.format("%-10s%s", "Light", hex(call(p, "getLightColor"))))
  if msg and msg ~= "" then add("Last  " .. msg:sub(1, math.max(1, W0 - 6))) end
  add("arrows/wasd move and turn   u up   j down")
  add("e dig   t use   p place   k suck   g drop")
  add("r refresh   q back")
  for i = 1, math.min(#out, H0) do W(out[i]:sub(1, W0) .. "\n") end
end

local function controlLocalRobot(addr, p)
  clr()
  local msg = ""
  while true do
    drawLocalRobot(p, addr, msg)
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
end

local function drawLocalDrone(p, addr, msg)
  clr()
  local out = {}
  local function add(s) out[#out + 1] = s end
  local name = call(p, "name")
  add("Drone " .. tostring(type(name) == "string" and name or "drone") .. " @" .. tostring(addr))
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
  add(string.format("%-9s%s / %s m/s", "Velocity", fnum(call(p, "getVelocity")), fnum(call(p, "getMaxVelocity"))))
  add(string.format("%-9s%s m", "Offset", fnum(call(p, "getOffset"))))
  add(string.format("%-9s%s m/s2", "Accel", fnum(call(p, "getAcceleration"))))
  add(string.format("%-9s%s", "Light", hex(call(p, "getLightColor"))))
  if msg and msg ~= "" then add("Last  " .. msg:sub(1, math.max(1, W0 - 6))) end
  add("arrows/wasd move   u up   j down   +/- accel")
  add("e dig   t use   p place   k suck   g drop")
  add("r refresh   q back")
  for i = 1, math.min(#out, H0) do W(out[i]:sub(1, W0) .. "\n") end
end

local function controlLocalDrone(addr, p)
  clr()
  local msg = ""
  while true do
    drawLocalDrone(p, addr, msg)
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
end

-- ---------- install EFI ----------

local function installEFI()
  clr()
  local path = "/robot-efi.lua"
  local saved = V(path, FW)
  W("Install Robot/Drone EFI (MR1)\n\n")
  W("Firmware size: " .. #FW .. " / 4096 bytes\n")
  if saved then W("Saved to: " .. path .. "\n") else W("Save failed: " .. path .. "\n") end
  local ea = component.list and component.list("eeprom") and component.list("eeprom")()
  local e = ea and component.proxy and component.proxy(ea)
  if not e then
    W("\nNo EEPROM component found.\n")
    W("Copy the file to a computer with an EEPROM and use flash.\n")
    W("\npress any key...")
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
  W("\nEEPROM: " .. lab .. " (" .. #cur .. " bytes)\n")
  if cur:sub(1, 8) == "--MiniOS" then
    W("Warning: this EEPROM contains MiniOS!\n")
  end
  W("Flash this EFI to the EEPROM? (y/n) ")
  local ans = (I() or ""):match("^%s*(%a)")
  if not ans or ans:lower() ~= "y" then
    W("Cancelled. Firmware file saved as " .. path .. "\n")
    W("\npress any key...")
    pk()
    return
  end
  if #FW > 4096 then
    W("Firmware too large for EEPROM.\n")
    W("\npress any key...")
    pk()
    return
  end
  if cur:sub(1, 8) == "--MiniOS" then
    if V("/minios.lua", cur) then W("Backup saved: /minios.lua\n") end
  end
  if not e.set then
    W("This EEPROM cannot be written (no set method).\n")
    W("\npress any key...")
    pk()
    return
  end
  local ok, r, m = pcall(e.set, FW)
  if ok and r ~= false then
    local label = "RobotEFI"
    if e.setLabel then
      local lo, lr, le = pcall(e.setLabel, label)
      if lo and lr ~= false and lr ~= nil then
        W("Flash ok. Label: " .. tostring(lr) .. ". Put this EEPROM into the robot or drone.\n")
      else
        W("Flash ok. Label failed: " .. tostring(lo and le or lr) .. "\n")
      end
    else
      W("Flash ok. Put this EEPROM into the robot or drone.\n")
    end
  else
    W("Flash failed: " .. tostring(ok and m or r) .. "\n")
  end
  W("\npress any key...")
  pk()
end

-- ---------- discovery and remote control ----------

local ACTNAME = { M = "move", T = "turn", E = "dig", U = "use", L = "place", K = "suck", G = "drop", C = "accel" }

local function sendCmd(m, target, ...)
  if not m or not m.send then return false end
  local r = { pcall(m.send, target, REMOTE_PORT, "MR1", ...) }
  return r[1]
end

local function discover()
  local list = {}
  eachComponent(function(addr, typ)
    if typ == "robot" or typ == "drone" then
      local ok, p = pcall(component.proxy, addr)
      if ok and p then
        local nm = call(p, "name")
        list[#list + 1] = {
          kind = typ, addr = addr, label = tostring(type(nm) == "string" and nm or addr),
          local_ = true, proxy = p
        }
      end
    end
  end)
  local m = fd("modem")
  if m then
    if m.open then pcall(m.open, REMOTE_PORT) end
    if m.broadcast then pcall(m.broadcast, REMOTE_PORT, "MR1", "P") end
    local deadline = computer.uptime() + 1.2
    local seen = {}
    while computer.uptime() < deadline do
      local wt = deadline - computer.uptime()
      if wt > 0.25 then wt = 0.25 end
      local ev, _, from, port, _, tag, cmd, kind, label = computer.pullSignal(wt)
      if ev == "modem_message" and port == REMOTE_PORT and tag == "MR1" and cmd == "H" then
        if from and not seen[from] then
          seen[from] = true
          list[#list + 1] = {
            kind = tostring(kind or "robot"), addr = tostring(from),
            label = tostring(label or from), remote = true, target = from
          }
        end
      end
    end
  end
  return list, m
end

local function controlRemote(m, d)
  local info = { kind = d.kind, label = d.label, addr = d.addr }
  local msg = ""
  local function draw()
    clr()
    local out = {}
    local function add(s) out[#out + 1] = s end
    add("Remote " .. info.kind .. " " .. tostring(info.label) .. " @" .. tostring(info.addr))
    if type(info.e) == "number" and info.e >= 0 then
      local em = type(info.em) == "number" and info.em >= 0 and info.em or 0
      local pct = em > 0 and math.floor(info.e * 100 / em) or nil
      add(string.format("%-10s%d / %d%s", "Energy", math.floor(info.e), math.floor(em),
        pct and (" (" .. pct .. "%)") or ""))
    else
      add(string.format("%-10s%s", "Energy", "n/a"))
    end
    if type(info.light) == "number" and info.light >= 0 then
      add(string.format("%-10s0x%06X", "Light", math.floor(info.light) % 0x1000000))
    end
    if msg ~= "" then add("Last  " .. msg:sub(1, math.max(1, W0 - 6))) end
    if info.kind == "robot" then
      add("arrows/wasd move and turn   u up   j down")
    else
      add("arrows/wasd move   u up   j down   +/- accel")
    end
    add("e dig   t use   p place   k suck   g drop")
    add("r refresh   q back")
    for i = 1, math.min(#out, H0) do W(out[i]:sub(1, W0) .. "\n") end
  end
  local function status()
    sendCmd(m, d.target, "S")
    msg = "status sent"
  end
  clr()
  status()
  while true do
    draw()
    local a = { computer.pullSignal(0.5) }
    local ev = a[1]
    if ev == "key_down" then
      local c, k = a[3], a[4]
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if k == 200 or c == 200 or ch == "w" then
        if info.kind == "robot" then sendCmd(m, d.target, "M", 3) msg = "fwd sent"
        else sendCmd(m, d.target, "M", 0, 0, -1) msg = "north sent" end
      elseif k == 208 or c == 208 or ch == "s" then
        if info.kind == "robot" then sendCmd(m, d.target, "M", 2) msg = "back sent"
        else sendCmd(m, d.target, "M", 0, 0, 1) msg = "south sent" end
      elseif k == 203 or c == 203 or ch == "a" then
        if info.kind == "robot" then sendCmd(m, d.target, "T", 0) msg = "left sent"
        else sendCmd(m, d.target, "M", -1, 0, 0) msg = "west sent" end
      elseif k == 205 or c == 205 or ch == "d" then
        if info.kind == "robot" then sendCmd(m, d.target, "T", 1) msg = "right sent"
        else sendCmd(m, d.target, "M", 1, 0, 0) msg = "east sent" end
      elseif ch == "u" then
        if info.kind == "robot" then sendCmd(m, d.target, "M", 1) else sendCmd(m, d.target, "M", 0, 1, 0) end
        msg = "up sent"
      elseif ch == "j" then
        if info.kind == "robot" then sendCmd(m, d.target, "M", 0) else sendCmd(m, d.target, "M", 0, -1, 0) end
        msg = "down sent"
      elseif info.kind == "drone" and (ch == "=" or ch == "+") then
        sendCmd(m, d.target, "C", 1) msg = "accel + sent"
      elseif info.kind == "drone" and ch == "-" then
        sendCmd(m, d.target, "C", -1) msg = "accel - sent"
      elseif ch == "e" then sendCmd(m, d.target, "E") msg = "dig sent"
      elseif ch == "t" then sendCmd(m, d.target, "U") msg = "use sent"
      elseif ch == "p" then sendCmd(m, d.target, "L") msg = "place sent"
      elseif ch == "k" then sendCmd(m, d.target, "K") msg = "suck sent"
      elseif ch == "g" then sendCmd(m, d.target, "G") msg = "drop sent"
      elseif ch == "r" then status() end
    elseif ev == "modem_message" then
      local from, port, tag, cmd = a[3], a[4], a[6], a[7]
      if from == d.target and port == REMOTE_PORT and tag == "MR1" then
        if cmd == "S" then
          info.kind = tostring(a[8] or info.kind)
          info.label = tostring(a[9] or info.label)
          info.e = tonumber(a[10])
          info.em = tonumber(a[11])
          info.light = tonumber(a[12])
          msg = ""
        elseif cmd == "A" then
          local act, okflag, mtext = a[8], a[9], a[10]
          msg = (ACTNAME[act] or tostring(act)) .. ": " ..
            (okflag == 1 and "" or "fail ") .. tostring(mtext or "")
        end
      end
    end
  end
end

local function controlDevices()
  local m
  local quit = false
  while not quit do
    clr()
    W("Scanning robots and drones...\n")
    local list
    list, m = discover()
    local sel = 1
    while true do
      clr()
      if #list == 0 then
        W("No robot or drone found.\n\n")
        W("r rescan   q back\n")
      else
        W("Select device\n\n")
        for i, d in ipairs(list) do
          local prefix = i == sel and "> " or "  "
          local src = d.local_ and "local" or "remote"
          W((prefix .. i .. ". " .. d.kind .. " " .. d.label .. " @" .. d.addr .. " (" .. src .. ")"):sub(1, W0) .. "\n")
        end
        W("\narrows select   enter control   r rescan   q back\n")
      end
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

local function drawMenu(sel)
  clr()
  W("MiniOS Robot Center\n\n")
  W((sel == 1 and "> " or "  ") .. "1. Install EFI (robot/drone firmware)\n")
  W((sel == 2 and "> " or "  ") .. "2. Control devices\n\n")
  W("arrows select   enter confirm   q quit\n")
end

D.robot = function()
  local sel = 1
  while true do
    drawMenu(sel)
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
  W("robot: closed\n")
end
