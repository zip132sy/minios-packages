-- fm 1.3 - simple file manager (adds: fm; deps: ui)
-- Usage: fm [path]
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

local function listDir(path)
  local ok, t = pcall(fs.list, path)
  if ok and t then return t end
  return {}
end

local function isDir(path)
  local ok, r = pcall(fs.isDirectory, path)
  return ok and r
end

local function join(dir, name)
  if dir == "/" then return "/" .. name end
  return dir .. "/" .. name
end

local function parent(dir)
  if dir == "/" or dir == "" then return "/" end
  local p = dir:match("^(.*)/[^/]+$")
  if not p or p == "" then return "/" end
  return p
end

local cwd, cursor, entries = "/", 1, {}

local function reload()
  entries = {}
  if cwd ~= "/" then entries[#entries + 1] = { name = "..", dir = true, up = true } end
  local dirs, files = {}, {}
  for _, n in ipairs(listDir(cwd)) do
    local p = join(cwd, n)
    if isDir(p) then dirs[#dirs + 1] = { name = n, dir = true }
    else files[#files + 1] = { name = n, dir = false } end
  end
  table.sort(dirs, function(a, b) return a.name < b.name end)
  table.sort(files, function(a, b) return a.name < b.name end)
  for _, e in ipairs(dirs) do entries[#entries + 1] = e end
  for _, e in ipairs(files) do entries[#entries + 1] = e end
  if cursor > #entries then cursor = math.max(1, #entries) end
end

local function viewFile(path)
  local d = R(path)
  if d == nil then return end
  local lines = {}
  if d ~= "" then
    for l in (d .. "\n"):gmatch("(.-)\n") do
      lines[#lines + 1] = (l:gsub("\r$", ""))
    end
    if #lines > 1 and lines[#lines] == "" then table.remove(lines) end
  end
  if #lines == 0 then lines[1] = "" end
  local rows = math.max(1, H0 - 2)
  local off = 0
  local screen = UI.screen()
  while true do
    local out = {}
    out[#out + 1] = TR("fm: ", "文件管理: ") .. path
    for i = 1, rows do
      local l = lines[off + i]
      out[#out + 1] = l or ""
    end
    out[#out + 1] = TR("-- %d-%d/%d  up/down scroll  q back", "-- %d-%d/%d  上下滚动  q 返回", off + 1,
      math.min(#lines, off + rows), #lines)
    screen(out)
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if k == 200 or c == 200 or ch == "k" or ch == "w" then
        if off > 0 then off = off - 1 end
      elseif k == 208 or c == 208 or ch == "j" or ch == "s" then
        if off + rows < #lines then off = off + 1 end
      elseif k == 201 or c == 201 then
        off = math.max(0, off - rows)
      elseif k == 209 or c == 209 then
        off = math.min(math.max(0, #lines - rows), off + rows)
      end
    end
  end
end

D.fm = function(a)
  local arg = (a or ""):match("^%s*(.-)%s*$")
  if arg ~= "" then
    local p = A(arg)
    if isDir(p) then cwd = p end
  elseif P and P ~= "" then
    local p = A(P)
    if isDir(p) then cwd = p end
  end
  if not cwd or cwd == "" then cwd = "/" end
  cursor = 1
  reload()
  local screen = UI.screen()
  local function draw()
    local out = {}
    local function add(s) out[#out + 1] = s end
    add(TR("fm ", "文件管理 ") .. cwd)
    local rows = math.max(1, H0 - 2)
    local top = 1
    if cursor > rows then top = cursor - rows + 1 end
    for i = top, top + rows - 1 do
      local e = entries[i]
      if not e then break end
      local prefix = i == cursor and "> " or "  "
      add(prefix .. e.name .. (e.dir and "/" or ""))
    end
    add(TR("%d/%d  arrows move  enter open  backspace up  r reload  q quit", "%d/%d  方向键 移动  回车 打开  退格 上级  r 刷新  q 退出",
      cursor, #entries))
    screen(out)
  end
  while true do
    draw()
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if k == 200 or c == 200 or ch == "k" then
        if cursor > 1 then cursor = cursor - 1 end
      elseif k == 208 or c == 208 or ch == "j" then
        if cursor < #entries then cursor = cursor + 1 end
      elseif k == 199 or c == 199 then
        cursor = 1
      elseif k == 207 or c == 207 then
        cursor = math.max(1, #entries)
      elseif k == 14 or c == 14 or c == 8 or c == 127 or k == 203 or c == 203 then
        cwd = parent(cwd) cursor = 1 reload()
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local e = entries[cursor]
        if e then
          if e.up then
            cwd = parent(cwd) cursor = 1 reload()
          else
            local p = join(cwd, e.name)
            if e.dir then
              cwd = p cursor = 1 reload()
            else
              viewFile(p)
            end
          end
        end
      elseif ch == "r" then
        reload()
      end
    end
  end
  clr()
  W(TR("fm: closed\n", "文件管理: 已关闭\n"))
end
