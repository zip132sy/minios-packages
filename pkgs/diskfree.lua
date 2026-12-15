-- diskfree 1.1 - view disk capacity and remaining space (adds: diskfree, dfree, df)
local HOME = fs

local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local function cut(s, n)
  if CUTW then return CUTW(s, n) end
  return tostring(s or ""):sub(1, n)
end

local function trim(s)
  return (tostring(s or ""):match("^%s*(.-)%s*$"))
end

local function readHome(path)
  if not (HOME and HOME.open) then return nil end
  local ok, f = pcall(HOME.open, path, "r")
  if not ok or not f then return nil end
  local t = {}
  while true do
    local o, c = pcall(HOME.read, f, 4096)
    if not o or not c or c == "" then break end
    t[#t + 1] = c
  end
  pcall(HOME.close, f)
  return table.concat(t)
end

local function letters()
  local out = {}
  local d = readHome("/toolkits/letters")
  if d then
    for l, a in d:gmatch("(%a)=([^\r\n]+)") do
      a = trim(a)
      if a ~= "" then out[a] = l:upper() end
    end
  end
  return out
end

local function eachFilesystem(fn)
  if not component or not component.list then return end
  local ok, it = pcall(component.list, "filesystem")
  if not ok or not it then return end
  local seen = {}
  local function one(a)
    if a and not seen[a] then
      seen[a] = true
      fn(a)
    end
  end
  if type(it) == "function" then
    while true do
      local a = it()
      if not a then break end
      one(a)
    end
  else
    for a in pairs(it) do one(a) end
  end
end

local function fmt(n)
  if type(n) ~= "number" then return "-" end
  if n >= 1048576 then return string.format("%.1fM", n / 1048576) end
  if n >= 1024 then return string.format("%dK", math.floor(n / 1024)) end
  return string.format("%dB", math.floor(n))
end

local function labelOf(p)
  if not (p and p.getLabel) then return "" end
  local ok, l = pcall(p.getLabel)
  if ok and l ~= nil then return trim(l) end
  return ""
end

local function capOf(p)
  local u, t
  if p and p.spaceUsed then
    local ok, v = pcall(p.spaceUsed)
    if ok and type(v) == "number" then u = v end
  end
  if p and p.spaceTotal then
    local ok, v = pcall(p.spaceTotal)
    if ok and type(v) == "number" then t = v end
  end
  return u, t
end

local function show()
  local let = letters()
  local curLetter = P and P:match("^(%a):")
  local curProxy = fs
  local curAddr = curProxy and curProxy.address
  local rows, seen = {}, {}

  local function addRow(addr, p, isCur)
    if not p then return end
    local key = addr and ("a:" .. tostring(addr)) or nil
    if key then
      if seen[key] then return end
      seen[key] = true
    end
    local u, t = capOf(p)
    if type(t) ~= "number" or t <= 0 then return end
    if type(u) ~= "number" or u < 0 then u = 0 end
    if u > t then u = t end
    local letter = (addr and let[addr]) or (isCur and curLetter) or nil
    local label = labelOf(p)
    if label == "" then label = TR("(no label)", "(无标签)") end
    if not key then
      key = "n:" .. label .. "|" .. tostring(p)
      if seen[key] then return end
      seen[key] = true
    end
    rows[#rows + 1] = {
      addr = addr, letter = letter, label = label,
      used = u, total = t, free = t - u, current = isCur, key = key,
    }
  end

  if curProxy then addRow(curAddr, curProxy, true) end
  eachFilesystem(function(addr)
    local ok, p = pcall(component.proxy, addr)
    if not ok or not p then return end
    local isCur = (p == curProxy) or (curAddr ~= nil and addr == curAddr)
    addRow(addr, p, isCur)
  end)

  if #rows == 0 then
    W(TR("diskfree: no disk capacity information\n", "diskfree: 没有可用的磁盘容量信息\n"))
    return
  end

  table.sort(rows, function(a, b)
    if a.current ~= b.current then return a.current end
    local ka = (a.letter or "~") .. a.label .. a.key
    local kb = (b.letter or "~") .. b.label .. b.key
    return ka < kb
  end)

  W(TR("Disks (used/total, free, use%):\n", "磁盘 (已用/总计, 剩余, 使用率):\n"))
  for _, r in ipairs(rows) do
    local name = r.letter and (r.letter .. ":") or cut(tostring(r.addr or "?"), 8)
    local pct = math.floor(r.used * 100 / r.total + 0.5)
    W(string.format("%s%-4s %-16s %6s/%-6s %s %6s %3d%%\n",
      r.current and "* " or "  ", name, cut(r.label, 16),
      fmt(r.used), fmt(r.total), TR("free", "剩余"), fmt(r.free), pct))
  end
end

D.diskfree = function(a) show() end
D.dfree = D.diskfree
D.df = D.diskfree
