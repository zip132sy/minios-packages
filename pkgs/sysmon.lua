-- sysmon 1.4 - system dashboard: memory, disks, energy, devices (adds: sysmon; deps: ui)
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

local function each(list, fn)
  if type(list) == "function" then
    while true do
      local a, b = list()
      if not a then break end
      if fn(a, b) == true then break end
    end
  elseif type(list) == "table" then
    for a, b in pairs(list) do
      if fn(a, b) == true then break end
    end
  end
end

local function wrap(text, width)
  local out, cur = {}, ""
  for word in text:gmatch("%S+") do
    if cur == "" then cur = word
    elseif #cur + 1 + #word <= width then cur = cur .. " " .. word
    else out[#out + 1] = cur cur = word end
  end
  if cur ~= "" then out[#out + 1] = cur end
  return out
end

local function num(v)
  if type(v) ~= "number" then return "n/a" end
  local a = math.abs(v)
  if a >= 1e9 then return string.format("%.2fG", v / 1e9) end
  if a >= 1e6 then return string.format("%.2fM", v / 1e6) end
  if a >= 1e4 then return string.format("%.1fK", v / 1e3) end
  return string.format("%.0f", v)
end

local function fmtTime(s)
  if type(s) ~= "number" then return "n/a" end
  s = math.floor(s)
  local h = math.floor(s / 3600)
  local m = math.floor(s / 60) % 60
  return TR("%dh %02dm %02ds", "%d时 %02d分 %02d秒", h, m, s % 60)
end

-- Same used-memory logic as sys.lua free: trust real freeMemory(), otherwise
-- use the Lua heap or estimate reachable Lua objects when collectgarbage is
-- hidden by the OC LuaJ sandbox.
local function memUsed(t, f, arch)
  if type(t) ~= "number" then return nil end
  local stub
  if arch == "LuaJ" then stub = true
  elseif arch then stub = false
  else stub = type(f) == "number" and f > 0 and f * 2 == t end
  if type(f) == "number" and f >= 0 and not stub then return t - f end
  if arch ~= "LuaJ" then
    local ok, gc = pcall(function() return collectgarbage("count") end)
    if ok and type(gc) == "number" and gc > 0 then
      local v = math.floor(gc * 1024)
      if v <= t then return v end
    end
  end
  local seen, total = {}, 0
  local function add(v)
    local ty = type(v)
    if ty == "string" then
      if not seen[v] then seen[v] = true total = total + #v + 40 end
    elseif ty == "table" then
      if not seen[v] then
        seen[v] = true
        total = total + 40
        for k, x in pairs(v) do
          total = total + 24
          add(k)
          add(x)
        end
      end
    elseif ty == "function" then
      if not seen[v] then
        seen[v] = true
        total = total + 120
        if debug and debug.getupvalue then
          for i = 1, 80 do
            local ok, n, x = pcall(debug.getupvalue, v, i)
            if not ok or not n then break end
            if n ~= "_ENV" then add(x) end
          end
        end
      end
    elseif ty == "userdata" then
      total = total + 48
    elseif ty == "number" then
      total = total + 8
    elseif ty == "thread" then
      total = total + 256
    end
  end
  local root = _G
  if type(root) ~= "table" then root = { D = D } end
  add(root)
  return total
end

local function draw(screen)
  local out = {}
  local function add(s) out[#out + 1] = s end
  add(TR("MiniOS system monitor", "MiniOS 系统监视器"))
  local up = computer.uptime and select(2, pcall(computer.uptime))
  add(TR("Uptime    ", "运行时间  ") .. fmtTime(up or nil))
  local addr = select(2, pcall(computer.address))
  add(TR("Address   ", "地址      ") .. tostring(type(addr) == "string" and addr or "n/a"))
  local arch = nil
  if computer.getArchitecture then
    local ok, a = pcall(computer.getArchitecture)
    if ok and type(a) == "string" then arch = a end
  end
  add(TR("Arch      ", "架构      ") .. tostring(arch or "n/a"))

  local t = select(2, pcall(computer.totalMemory or function() error("n/a") end))
  local f = select(2, pcall(computer.freeMemory or function() error("n/a") end))
  if type(t) == "number" then
    local used = memUsed(t, f, arch)
    if type(used) == "number" then
      local pct = t > 0 and math.floor(used * 100 / t) or 0
      add(TR("Memory    %dK / %dK (%d%%)%s", "内存      %dK / %dK (%d%%)%s", math.floor(used / 1024),
        math.floor(t / 1024), pct, arch == "LuaJ" and TR(" est.", " 估算") or ""))
    else
      add(TR("Memory    ", "内存      ") .. math.floor(t / 1024) .. TR("K total", "K 总计"))
    end
  else
    add(TR("Memory    n/a", "内存      n/a"))
  end

  local e = select(2, pcall(computer.energy or function() error("n/a") end))
  local em = select(2, pcall(computer.maxEnergy or function() error("n/a") end))
  if type(e) == "number" then
    local pct = type(em) == "number" and em > 0 and math.floor(e * 100 / em) or nil
    add(TR("Energy    ", "能源      ") .. num(e) .. (type(em) == "number" and (" / " .. num(em)) or "") ..
      (pct and (" (" .. pct .. "%)") or ""))
  else
    add(TR("Energy    n/a", "能源      n/a"))
  end

  -- filesystems
  local disks = {}
  local ok, fsList = pcall(function()
    if not component.list then return nil end
    return component.list("filesystem")
  end)
  if ok and fsList then
    each(fsList, function(a)
      local okp, p = pcall(component.proxy, a)
      if okp and p then
        local label = "fs"
        if p.getLabel then
          local o, l = pcall(p.getLabel)
          if o and type(l) == "string" and l ~= "" then label = l end
        end
        local used, total
        if p.spaceUsed then
          local o1, u = pcall(p.spaceUsed)
          if o1 then used = u end
        end
        if p.spaceTotal then
          local o2, tt = pcall(p.spaceTotal)
          if o2 then total = tt end
        end
        if type(used) == "number" and type(total) == "number" and total > 0 then
          disks[#disks + 1] = string.format("%s %dK/%dK (%d%%)", label,
            math.floor(used / 1024), math.floor(total / 1024),
            math.floor(used * 100 / total))
        else
          disks[#disks + 1] = label
        end
      end
    end)
  end
  if #disks == 0 then
    add(TR("Disks     none", "磁盘      无"))
  else
    add(TR("Disks     ", "磁盘      ") .. disks[1])
    for i = 2, #disks do add("          " .. disks[i]) end
  end

  -- components by type
  local count, order, hit = {}, {}, 0
  local okc, all = pcall(function()
    if not component.list then return nil end
    return component.list()
  end)
  if okc and all then
    each(all, function(a, ty)
      if type(ty) == "string" then
        if not count[ty] then count[ty] = 0 order[#order + 1] = ty end
        count[ty] = count[ty] + 1
        hit = hit + 1
      end
    end)
  end
  table.sort(order)
  local parts = {}
  for _, ty in ipairs(order) do parts[#parts + 1] = ty .. ":" .. count[ty] end
  if hit == 0 then
    add(TR("Devices   none", "设备      无"))
  else
    local lines = wrap(table.concat(parts, " "), math.max(10, W0 - 10))
    add(TR("Devices   ", "设备      ") .. (lines[1] or ""))
    for i = 2, #lines do add("          " .. lines[i]) end
  end
  add(TR("r refresh   q quit", "r 刷新   q 退出"))
  screen(out)
end

D.sysmon = function()
  local screen = UI.screen()
  while true do
    draw(screen)
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
    end
  end
  clr()
  W(TR("sysmon: closed\n", "sysmon: 已关闭\n"))
end
