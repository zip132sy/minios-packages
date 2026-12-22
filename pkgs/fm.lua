-- fm 1.5 - file manager with file sizes and two-mode run (Lua script / MiniOS application) (adds: fm; deps: ui)
-- Usage: fm [path]
-- Keys: arrows move, enter open, x run .lua file (1 Lua script / 2 MiniOS app), backspace up, r reload, q quit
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

local function strw(s)
  if STRW then return STRW(s) end
  return #tostring(s or "")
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

local function bg(c) if g.setBackground then g.setBackground(c) end end
local function fg(c) if g.setForeground then g.setForeground(c) end end

local function flat(s)
  return (tostring(s or ""):gsub("%s+", " "))
end

local function resetScreen()
  bg(0) fg(0xFFFFFF)
  if UI and UI.clear then UI.clear() else L() end
end

local function waitReturn()
  bg(0) fg(0xFFFFFF)
  W(TR("Press any key to return to fm...", "按任意键返回文件管理..."))
  pk()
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

local function fileSize(path)
  local ok, n = pcall(fs.size, path)
  if ok and type(n) == "number" then return n end
  local d = R(path)
  if type(d) == "string" then return #d end
  return nil
end

local function fmtSize(n)
  n = tonumber(n) or 0
  if n < 1024 then return string.format("%dB", n) end
  if n < 1024 * 1024 then return string.format("%.1fK", n / 1024) end
  if n < 1024 * 1024 * 1024 then return string.format("%.2fM", n / (1024 * 1024)) end
  return string.format("%.2fG", n / (1024 * 1024 * 1024))
end

local cwd, cursor, entries = "/", 1, {}

local function reload()
  entries = {}
  if cwd ~= "/" then entries[#entries + 1] = { name = "..", dir = true, up = true } end
  local dirs, files = {}, {}
  for _, n in ipairs(listDir(cwd)) do
    local p = join(cwd, n)
    if isDir(p) then dirs[#dirs + 1] = { name = n, dir = true }
    else files[#files + 1] = { name = n, dir = false, size = fileSize(p) } end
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
    out[#out + 1] = TR("fm: ", "文件管理: ") .. path .. "  " ..
      TR("size: ", "大小: ") .. fmtSize(#d) .. " (" .. tostring(#d) .. TR(" bytes)", " 字节)")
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

local function askRunMode(path)
  local items = {
    { key = "script", title = TR("1. Run as Lua script", "1. 作为 Lua 脚本运行"),
      desc = TR("Execute the file directly as Lua code", "直接作为 Lua 代码执行文件内容") },
    { key = "app", title = TR("2. Run as MiniOS application", "2. 作为 MiniOS 应用程序运行"),
      desc = TR("Load the file and launch its MiniOS command", "加载文件并启动对应的 MiniOS 应用命令") },
  }
  local sel = 1
  local screen = UI.screen()
  while true do
    local out = {}
    local function add(s) out[#out + 1] = s end
    add(TR("Run: ", "运行: ") .. cut(path, math.max(1, W0 - 6)))
    add(string.rep("-", math.min(W0, 40)))
    add("")
    for i, it in ipairs(items) do
      add((i == sel and "> " or "  ") .. it.title)
      add("    " .. cut(it.desc, math.max(1, W0 - 4)))
      add("")
    end
    add(TR("Up/Down select   Enter run   1/2 quick choose   Esc cancel",
      "上下选择   回车运行   1/2 快速选择   Esc 取消"))
    screen(out)
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then return nil end
      if k == 200 or c == 200 or ch == "w" or ch == "k" then
        sel = sel > 1 and sel - 1 or #items
      elseif k == 208 or c == 208 or ch == "s" or ch == "j" then
        sel = sel < #items and sel + 1 or 1
      elseif ch == "1" then return "script"
      elseif ch == "2" then return "app"
      elseif k == 28 or k == 156 or c == 13 or c == 28 or c == 32 or k == 57 or ch == " " then
        return items[sel].key
      end
    end
  end
end

local function runAsScript(path)
  local src = R(path)
  if src == nil then return false, TR("cannot read file", "无法读取文件") end
  local chunk, err = load(src, "@" .. path, "t", _ENV)
  if not chunk then return false, tostring(err) end
  resetScreen()
  local ok, e = pcall(chunk)
  bg(0) fg(0xFFFFFF)
  if ok then
    W(TR("fm: script finished.\n", "fm: 脚本执行完毕。\n"))
  else
    W(TR("fm: script error: ", "fm: 脚本错误: ") .. flat(e) .. "\n")
  end
  waitReturn()
  if UI and UI.invalidate then UI.invalidate() end
  if ok then return true, "" end
  return false, flat(e)
end

local function runAsApp(path)
  local fileName = path:match("([^/]+)$") or path
  local appName = fileName:match("^(.-)%.[Ll][Uu][Aa]$") or fileName
  local cmd = (D and type(D[appName]) == "function") and D[appName] or nil
  if not cmd then
    local src = R(path)
    if src == nil then return false, TR("cannot read file", "无法读取文件") end
    local chunk, err = load(src, "@" .. path, "t", _ENV)
    if not chunk then return false, tostring(err) end
    local before = {}
    for k, v in pairs(D) do before[k] = v end
    local ok, e = pcall(chunk)
    if not ok then
      resetScreen()
      bg(0) fg(0xFFFFFF)
      W(TR("fm: app load error: ", "fm: 应用加载错误: ") .. flat(e) .. "\n")
      waitReturn()
      return false, flat(e)
    end
    cmd = (type(D[appName]) == "function") and D[appName] or nil
    if not cmd then
      local added = {}
      for k, v in pairs(D) do
        if type(v) == "function" and before[k] ~= v then added[#added + 1] = k end
      end
      table.sort(added)
      if #added == 1 then
        appName = added[1]
        cmd = D[appName]
      end
    end
  end
  if not cmd then
    return false, TR("no MiniOS command named '", "找不到对应的 MiniOS 命令: ") .. appName .. "'"
  end
  resetScreen()
  local ok, e = pcall(cmd, "")
  bg(0) fg(0xFFFFFF)
  if not ok then
    W(TR("fm: app error: ", "fm: 应用错误: ") .. flat(e) .. "\n")
  end
  waitReturn()
  if UI and UI.invalidate then UI.invalidate() end
  if ok then return true, appName end
  return false, flat(e)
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
  local notice = ""
  local screen = UI.screen()
  local function draw()
    local out = {}
    local function add(s) out[#out + 1] = s end
    local sel = entries[cursor]
    local head = TR("fm ", "文件管理 ") .. cwd
    if sel and not sel.dir and sel.size then
      head = head .. "  " .. fmtSize(sel.size) .. " (" .. tostring(sel.size) .. TR(" B)", " 字节)")
    end
    add(head)
    local rows = math.max(1, H0 - 2)
    local top = 1
    if cursor > rows then top = cursor - rows + 1 end
    for i = top, top + rows - 1 do
      local e = entries[i]
      if not e then break end
      local prefix = i == cursor and "> " or "  "
      local label = e.name .. (e.dir and "/" or "")
      local sz = (not e.dir and e.size ~= nil) and fmtSize(e.size) or ""
      local maxName = math.max(1, W0 - strw(sz) - 3)
      local line = prefix .. cut(label, maxName)
      if sz ~= "" then
        local pad = W0 - strw(line) - strw(sz)
        if pad < 1 then pad = 1 end
        line = line .. string.rep(" ", pad) .. sz
      end
      add(line)
    end
    if notice ~= "" then
      add(cut(flat(notice), W0))
    else
      add(TR("%d/%d  arrows move  enter open  x run  backspace up  r reload  q quit",
        "%d/%d  方向键 移动  回车 打开  x 运行  退格 上级  r 刷新  q 退出",
        cursor, #entries))
    end
    screen(out)
  end
  while true do
    draw()
    local c, k = pk()
    if c or k then
      notice = ""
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
      elseif ch == "x" then
        local e = entries[cursor]
        if not e or e.up then
          notice = TR("select a file to run", "请选择一个要运行的文件")
        elseif e.dir then
          notice = TR("select a file, not a folder", "请选择文件而不是文件夹")
        elseif not e.name:lower():match("%.lua$") then
          notice = TR("only .lua files can be run", "只能运行 .lua 文件")
        else
          local p = join(cwd, e.name)
          local mode = askRunMode(p)
          if mode == "script" then
            local ok, err = runAsScript(p)
            if not ok then notice = "script error: " .. tostring(err) end
          elseif mode == "app" then
            local ok, info = runAsApp(p)
            if ok then
              notice = TR("ran ", "已运行 ") .. tostring(info)
            else
              notice = TR("app error: ", "应用错误: ") .. tostring(info)
            end
          end
          if mode then
            reload()
            if UI and UI.invalidate then UI.invalidate() end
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
