-- devkit 1.2 - MiniOS app development tool: projects, import, version bump, editor Tab completion, tests, lint, hints/snippets, packaging and review publishing (adds: dev, devkit; deps: ui)
-- Usage: dev [new|list|import|edit|bump|test|lint|hint|snip|pack|publish|status|submissions|config|repo|help]
DEV = {}
DEV.VERSION = "1.2"
DEV.ROOT = "/dev"
DEV.PROJECTS = "/dev/projects"
DEV.DIST = "/dev/dist"
DEV.CONFIG = "/dev/.config"
DEV.SUBMISSIONS = "/dev/.submissions"
DEV.API_DEFAULT = "https://m.zip132sy.asia/devkit"
DEV.REPO_URL = "https://m.zip132sy.asia/devkit/repo"

local function trim(s)
  return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end
local function cut(s, n)
  if CUTW then return CUTW(tostring(s or ""), n) end
  s = tostring(s or "")
  if #s > n then return s:sub(1, n) end
  return s
end
local function strw(s)
  if STRW then return STRW(tostring(s or "")) end
  return #tostring(s or "")
end
local function u8width(ch)
  if not ch or ch == "" then return 0 end
  local b = ch:byte(1) or 0
  if b >= 0xE0 then return 2 end
  return 1
end
local function u8len(s)
  s = tostring(s or "")
  local n = 0
  for i = 1, #s do
    local b = s:byte(i)
    if not b or b < 0x80 or b >= 0xC0 then n = n + 1 end
  end
  return n
end
local function u8sub(s, i, j)
  s = tostring(s or "")
  i = i or 1
  j = j or u8len(s)
  if j < i then return "" end
  local out, idx, pos = {}, 0, 1
  while pos <= #s do
    local b = s:byte(pos)
    local len = 1
    if b >= 0xF0 then len = 4 elseif b >= 0xE0 then len = 3 elseif b >= 0xC0 then len = 2 end
    idx = idx + 1
    if idx >= i and idx <= j then out[#out + 1] = s:sub(pos, pos + len - 1) end
    if idx >= j then break end
    pos = pos + len
  end
  return table.concat(out)
end
local function u8byteIndex(s, ci)
  s = tostring(s or "")
  if ci <= 1 then return 1 end
  local idx, pos = 0, 1
  while pos <= #s do
    idx = idx + 1
    if idx >= ci then return pos end
    local b = s:byte(pos)
    local len = 1
    if b >= 0xF0 then len = 4 elseif b >= 0xE0 then len = 3 elseif b >= 0xC0 then len = 2 end
    pos = pos + len
  end
  return #s + 1
end
local function u8char(code)
  if code < 0x80 then return string.char(code) end
  if code < 0x800 then return string.char(0xC0 + math.floor(code / 0x40), 0x80 + (code % 0x40)) end
  if code < 0x10000 then return string.char(0xE0 + math.floor(code / 0x1000), 0x80 + (math.floor(code / 0x40) % 0x40), 0x80 + (code % 0x40)) end
  return string.char(0xF0 + math.floor(code / 0x40000), 0x80 + (math.floor(code / 0x1000) % 0x40), 0x80 + (math.floor(code / 0x40) % 0x40), 0x80 + (code % 0x40))
end
local function isInputChar(c)
  return type(c) == "number" and c >= 32 and c ~= 127 and c <= 0x10FFFF and not (c >= 0xD800 and c <= 0xDFFF)
end
local function splitLines(d)
  d = tostring(d or "")
  local t, p = {}, 1
  while true do
    local i = d:find("\n", p, true)
    if not i then t[#t + 1] = d:sub(p):gsub("\r$", ""); break end
    t[#t + 1] = d:sub(p, i - 1):gsub("\r$", "")
    p = i + 1
    if p > #d then t[#t + 1] = ""; break end
  end
  return t
end
local function forLines(src, fn)
  src = tostring(src or "")
  local i, n = 1, 0
  while i <= #src do
    local j = src:find("\n", i, true)
    local line
    if j then line = src:sub(i, j - 1); i = j + 1 else line = src:sub(i); i = #src + 1 end
    n = n + 1
    fn(n, line:gsub("\r$", ""))
  end
end
local function luaStr(s)
  s = tostring(s or "")
  s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r", "\\r"):gsub("\n", "\\n"):gsub("\t", "\\t")
  return '"' .. s .. '"'
end
local function hashStr(s)
  s = tostring(s or "")
  local h = 5381
  for i = 1, #s do h = (h * 33 + s:byte(i)) % 4294967291 end
  return string.format("%08x", h)
end
local function urlenc(s)
  s = tostring(s or "")
  return (s:gsub("[^%w%-%._~]", function(ch)
    return string.format("%%%02X", ch:byte())
  end))
end
local function splitCsv(s)
  local out = {}
  for w in tostring(s or ""):gmatch("[^,;%s]+") do out[#out + 1] = w end
  return out
end
local function loadChunk(src, name, env)
  local f, err = load(src, "@" .. name, "t", env)
  if not f then
    local ok, ls = pcall(function() return loadstring end)
    if ok and type(ls) == "function" then
      local g, e = ls(src, "@" .. name)
      if g then
        if setfenv then pcall(setfenv, g, env) end
        return g
      end
      return nil, e or err
    end
  end
  return f, err
end
local function langEnabled() return LANG == "zh" end

-- ============================================================
-- i18n + basic info
-- ============================================================
function DEV.tr(en, zh, ...)
  local s = langEnabled() and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
local TR = DEV.tr

function DEV.nowStamp()
  local ok, t = pcall(function() return os and os.time and os.time() end)
  if ok and type(t) == "number" then return tostring(t) end
  local u = type(computer) == "table" and computer.uptime and computer.uptime() or 0
  return tostring(math.floor(u * 1000))
end

function DEV.isDir(path)
  local ok, r = pcall(fs.isDirectory, path)
  return ok and r and true or false
end
function DEV.readFile(path)
  local ok, d = pcall(R, path)
  if ok and type(d) == "string" then return d end
  return nil
end
function DEV.mkdirp(path)
  path = tostring(path or ""):gsub("/+$", "")
  if path == "" or path == "/" then return true end
  if DEV.isDir(path) then return true end
  local parts = {}
  for seg in path:gmatch("[^/]+") do parts[#parts + 1] = seg end
  if #parts == 0 then return true end
  local cur = path:sub(1, 1) == "/" and "" or ""
  for i, seg in ipairs(parts) do
    cur = cur .. "/" .. seg
    if not DEV.isDir(cur) then pcall(fs.makeDirectory, cur) end
  end
  return DEV.isDir(path)
end
function DEV.writeFile(path, data)
  local parent = path:match("^(.*)/[^/]+$")
  if parent and parent ~= "" then DEV.mkdirp(parent) end
  local ok, r = pcall(V, path, tostring(data or ""))
  return ok and r ~= false and r ~= nil
end
function DEV.listDir(path)
  local ok, t = pcall(fs.list, path)
  if ok and type(t) == "table" then return t end
  return {}
end
function DEV.listFiles(dir)
  local out = {}
  for _, f in ipairs(DEV.listDir(dir)) do
    if not DEV.isDir(dir .. "/" .. f) then out[#out + 1] = f end
  end
  table.sort(out)
  return out
end

-- ============================================================
-- config
-- ============================================================
function DEV.loadConfig()
  local cfg = {}
  local src = DEV.readFile(DEV.CONFIG) or ""
  for line in src:gmatch("[^\n]+") do
    local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
    if k then cfg[k] = v end
  end
  return cfg
end
function DEV.saveConfig(cfg)
  local keys = {}
  for k in pairs(cfg) do keys[#keys + 1] = k end
  table.sort(keys)
  local out = {}
  for _, k in ipairs(keys) do
    if cfg[k] ~= nil and cfg[k] ~= "" then out[#out + 1] = k .. "=" .. tostring(cfg[k]) end
  end
  return DEV.writeFile(DEV.CONFIG, table.concat(out, "\n") .. "\n")
end
function DEV.getConfig(key)
  return DEV.loadConfig()[key]
end
function DEV.setConfig(key, val)
  local cfg = DEV.loadConfig()
  cfg[key] = val
  DEV.saveConfig(cfg)
end
function DEV.apiBase()
  local u = trim(DEV.getConfig("api") or "")
  if u == "" then u = DEV.API_DEFAULT end
  return (u:gsub("/+$", ""))
end
function DEV.currentProject()
  local c = trim(DEV.getConfig("current") or "")
  if c ~= "" and DEV.isDir(DEV.PROJECTS .. "/" .. c) then return c end
  local list = DEV.listProjects()
  if #list > 0 then
    DEV.setConfig("current", list[1].name)
    return list[1].name
  end
  return nil
end

-- ============================================================
-- project metadata & templates
-- ============================================================
function DEV.loadMeta(name)
  local dir = DEV.PROJECTS .. "/" .. name
  local meta
  local msrc = DEV.readFile(dir .. "/meta.lua")
  if msrc then
    local env = setmetatable({}, { __index = _G })
    local f = loadChunk(msrc, dir .. "/meta.lua", env)
    if f then
      local ok, t = pcall(f)
      if ok and type(t) == "table" then meta = t end
    end
  end
  local app = DEV.readFile(dir .. "/app.lua") or ""
  local hname, hver, hdesc = app:match("^%-%-%s*(%S+)%s+(%S+)%s*%-%s*(.-)\r?\n")
  if not meta then meta = {} end
  meta.name = meta.name or hname or name
  meta.ver = meta.ver or hver or "1.0"
  meta.desc = meta.desc or hdesc or ""
  meta.desc_zh = meta.desc_zh or ""
  meta.cmd = meta.cmd or name
  meta.author = meta.author or ""
  meta.notes = meta.notes or ""
  if type(meta.deps) ~= "table" then
    local ds = app:match("deps:%s*([^%)%n]+)")
    meta.deps = {}
    if ds then
      for w in ds:gmatch("[%w_]+") do meta.deps[#meta.deps + 1] = w end
    end
  end
  return meta
end
function DEV.serializeMeta(meta)
  local deps = {}
  for _, d in ipairs(meta.deps or {}) do deps[#deps + 1] = luaStr(d) end
  local lines = {
    "return {",
    "  name = " .. luaStr(meta.name) .. ",",
    "  ver = " .. luaStr(meta.ver) .. ",",
    "  desc = " .. luaStr(meta.desc) .. ",",
    "  desc_zh = " .. luaStr(meta.desc_zh or "") .. ",",
    "  cmd = " .. luaStr(meta.cmd or meta.name) .. ",",
    "  deps = { " .. table.concat(deps, ", ") .. " },",
    "  author = " .. luaStr(meta.author or "") .. ",",
    "  notes = " .. luaStr(meta.notes or "") .. ",",
    "}",
  }
  return table.concat(lines, "\n") .. "\n"
end
function DEV.indexEntry(meta)
  local deps = {}
  for _, d in ipairs(meta.deps or {}) do deps[#deps + 1] = luaStr(d) end
  return table.concat({
    "  [" .. luaStr(meta.name) .. "] = {",
    "    ver = " .. luaStr(meta.ver) .. ",",
    "    desc = " .. luaStr(meta.desc) .. ",",
    "    desc_zh = " .. luaStr(meta.desc_zh ~= "" and meta.desc_zh or meta.desc) .. ",",
    "    file = " .. luaStr("pkgs/" .. meta.name .. ".lua") .. ",",
    "    deps = { " .. table.concat(deps, ", ") .. " },",
    "  },",
  }, "\n")
end
function DEV.readmeRow(meta)
  local deps = (meta.deps and #meta.deps > 0) and ("`" .. table.concat(meta.deps, "`, `") .. "`") or "-"
  return "| `" .. meta.name .. "` | " .. meta.ver .. " | " .. deps .. " | " .. tostring(meta.desc or "") .. " |"
end

DEV.templates = {}
DEV.templates.command = {
  desc = "single command app (D.<name> + TR + tests)",
  desc_zh = "单命令应用（D.<名字> + 中英文本地化 + 测试）",
  meta_zh = "命令示例应用",
  app = [=[-- @NAME@ @VER@ - @DESC@ (adds: @CMD@; deps: ui)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

D.@CMD@ = function(a)
  if a == "" then
    W(TR("hello from @NAME@\n", "来自 @NAME@ 的命令\n"))
  else
    W(TR("hello ", "你好 ") .. a .. "\n")
  end
end
]=],
  tests = [=[-- Tests for @NAME@ (run: dev test @NAME@)
T.test("command prints greeting", function()
  T.clearOutput()
  D.@CMD@("world")
  T.contains(T.output(), "world")
end)

T.test("command with empty args", function()
  T.clearOutput()
  D.@CMD@("")
  T.ok(#T.output() > 0, "expected some output")
end)
]=],
}

DEV.templates.ui = {
  desc = "full-screen UI app (UI.screen seamless renderer + keys + cleanup)",
  desc_zh = "全屏 UI 应用（UI.screen 无缝刷新 + 按键 + 退出清理）",
  meta_zh = "全屏界面示例应用",
  app = [=[-- @NAME@ @VER@ - @DESC@ (adds: @CMD@; deps: ui)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local KEYALT = { [0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
  [0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
  [0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
  [0x15]=121,[0x2C]=122,[0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,
  [0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,[0x39]=32 }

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

D.@CMD@ = function()
  local g = fd("gpu")
  if not g then W("nmg\n") return end
  local w, h = g.getResolution()
  local screen = UI and UI.screen and UI.screen() or nil
  local count = 0
  local msg = TR("Press Up/Down to change, Q or Esc to quit", "按上/下键改变，Q 或 Esc 退出")
  while true do
    local lines = {}
    lines[1] = " @NAME@ @VER@  " .. TR("MiniOS UI app", "MiniOS 界面应用")
    lines[2] = string.rep("-", w)
    lines[3] = string.format(TR(" Value: %d", " 当前值: %d"), count)
    lines[4] = ""
    lines[5] = " " .. msg
    lines[h] = TR(" Up/Down: change   Q/Esc: quit", " 上/下: 改变   Q/Esc: 退出")
    if screen then screen(lines)
    else
      L()
      for i = 1, h do if lines[i] then W(lines[i] .. "\n") end end
    end
    local c, k = pk()
    if c == 113 or c == 27 or k == 1 then break end
    if k == 200 or c == 119 then count = count + 1 end
    if k == 208 or c == 115 then count = count - 1 end
  end
  if UI and UI.clear then UI.clear() else L() end
  W(TR("closed\n", "已退出\n"))
end
]=],
  tests = [=[-- Tests for @NAME@ (run: dev test @NAME@)
T.test("command is registered", function()
  T.ok(type(D.@CMD@) == "function", "expected D.@CMD@ function")
end)

T.test("quit key closes cleanly", function()
  T.clearOutput()
  T.key(113, 113)
  D.@CMD@()
  T.ok(#T.output() > 0, "expected a cleanup message")
end)
]=],
}

function DEV.templateNames()
  local t = {}
  for n in pairs(DEV.templates) do t[#t + 1] = n end
  table.sort(t)
  return t
end
local function fillTemplate(s, meta)
  s = s:gsub("@NAME@", meta.name):gsub("@VER@", meta.ver):gsub("@DESC@", meta.desc)
  s = s:gsub("@DESC_ZH@", meta.desc_zh or ""):gsub("@CMD@", meta.cmd or meta.name)
  return s
end
function DEV.validName(name)
  return type(name) == "string" and name:match("^[a-z][a-z0-9_]*$") ~= nil and #name >= 2 and #name <= 24
end
function DEV.newProject(name, tpl)
  if not DEV.validName(name) then return false, TR("invalid name (use lowercase letters, digits, _, 2-24 chars)", "名称无效（小写字母开头，可含数字/下划线，2-24 字符）") end
  tpl = tpl or "command"
  local t = DEV.templates[tpl]
  if not t then return false, TR("unknown template: ", "未知模板: ") .. tostring(tpl) end
  local dir = DEV.PROJECTS .. "/" .. name
  if DEV.isDir(dir) then return false, TR("project already exists: ", "项目已存在: ") .. name end
  if not DEV.mkdirp(dir) then return false, TR("cannot create directory (read-only filesystem?)", "无法创建目录（文件系统只读？）") end
  local zhDesc = tpl == "command" and "MiniOS 命令应用" or ("MiniOS 界面应用（" .. tpl .. " 模板）")
  local enDesc = t.desc
  local meta = { name = name, ver = "1.0", desc = enDesc, desc_zh = zhDesc, cmd = name, deps = { "ui" }, author = "" }
  local files = {
    ["meta.lua"] = DEV.serializeMeta(meta),
    ["app.lua"] = fillTemplate(t.app, meta),
    ["tests.lua"] = fillTemplate(t.tests, meta),
    ["README.md"] = "# " .. name .. "\n\n" .. tostring(meta.desc) .. "\n\n- Version: " .. meta.ver .. "\n- Template: " .. tpl .. "\n- Test: `dev test " .. name .. "`\n- Package: `dev pack " .. name .. "`\n- Publish: `dev publish " .. name .. "`\n",
  }
  for fn, data in pairs(files) do
    if not DEV.writeFile(dir .. "/" .. fn, data) then return false, TR("write failed: ", "写入失败: ") .. fn end
  end
  DEV.setConfig("current", name)
  return true, meta
end
function DEV.listProjects()
  local out = {}
  if not DEV.isDir(DEV.PROJECTS) then return out end
  for _, n in ipairs(DEV.listDir(DEV.PROJECTS)) do
    if DEV.isDir(DEV.PROJECTS .. "/" .. n) then
      local m = DEV.loadMeta(n)
      out[#out + 1] = { name = n, meta = m }
    end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end
function DEV.projectFiles(name)
  local dir = DEV.PROJECTS .. "/" .. name
  local out = {}
  for _, f in ipairs(DEV.listFiles(dir)) do
    local data = DEV.readFile(dir .. "/" .. f)
    out[#out + 1] = { name = f, size = data and #data or 0 }
  end
  return out
end
function DEV.headerLine(meta)
  local deps = (meta.deps and #meta.deps > 0) and table.concat(meta.deps, ", ") or "none"
  return "-- " .. tostring(meta.name) .. " " .. tostring(meta.ver) .. " - " .. tostring(meta.desc or "") .. " (adds: " .. tostring(meta.cmd or meta.name) .. "; deps: " .. deps .. ")"
end
function DEV.importPackage(name)
  name = tostring(name or "")
  if not DEV.validName(name) then return false, TR("invalid name (use lowercase letters, digits, _, 2-24 chars)", "名称无效（小写字母开头，可含数字/下划线，2-24 字符）") end
  local dir = DEV.PROJECTS .. "/" .. name
  if DEV.isDir(dir) then return false, TR("project already exists: ", "项目已存在: ") .. name end
  local src = DEV.readFile("/packages/" .. name .. ".lua")
  local origin = "installed"
  if not src or #src < 10 then
    origin = "repo"
    src = DEV.http("GET", DEV.REPO_URL .. "/pkgs/" .. name .. ".lua")
  end
  if not src or #src < 10 then
    return false, TR("package not found (install it first or check the network/repo)", "未找到该应用包（请先安装，或检查网络与审核仓库）")
  end
  local first = src:match("^([^\n]*)") or ""
  local hname, hver, rest = first:match("^%-%-%s*(%S+)%s+(%S+)%s*%-%s*(.-)%s*$")
  hver = hver or "1.0"
  if not hver:match("^%d+%.%d+") then hver = "1.0" end
  local hdesc = rest or ""
  local adds = hdesc:match("%(adds:%s*([^;%)]+)") or ""
  local depsRaw = hdesc:match("deps:%s*([^%)]*)") or ""
  hdesc = hdesc:gsub("%s*%(adds:.*$", ""):gsub("%s+$", "")
  if #hdesc < 6 then hdesc = "imported MiniOS package " .. name end
  local cmd = adds:match("([%a_][%w_]*)") or name
  if not cmd:match("^[%a_][%w_]*$") then cmd = name end
  local deps = {}
  for _, d in ipairs(splitCsv(depsRaw)) do
    d = d:lower()
    if DEV.validName(d) then deps[#deps + 1] = d end
  end
  local meta = {
    name = name, ver = hver, desc = hdesc, desc_zh = "从现有应用导入: " .. name,
    cmd = cmd, deps = deps, author = "", notes = "imported from " .. origin,
  }
  local header = DEV.headerLine(meta)
  if src:match("^%-%-") then
    src = src:gsub("^%-%-[^\n]*", function() return header end, 1)
  else
    src = header .. "\n" .. src
  end
  if src:sub(-1) ~= "\n" then src = src .. "\n" end
  local cmdPat = cmd:gsub("([^%w_])", "%%%1")
  local hasCmd = src:find("D%s*[%.%[]%s*" .. cmdPat, 1) ~= nil or src:find("D%s*%[") ~= nil
  local tests = "-- Tests for " .. name .. " (imported by DevKit; run: dev test " .. name .. ")\n" ..
    "T.test(\"package loads\", function()\n  T.ok(true, \"loaded\")\nend)\n"
  if hasCmd then
    tests = tests .. "\nT.test(\"command is registered\", function()\n  T.ok(type(D." .. cmd .. ") == \"function\", \"expected D." .. cmd .. " function\")\nend)\n"
  end
  local readme = "# " .. name .. "\n\n" .. meta.desc .. "\n\n- Version: " .. meta.ver .. "\n- Imported from: " .. origin .. "\n- Command: `" .. meta.cmd .. "`\n- Test: `dev test " .. name .. "`\n- Package: `dev pack " .. name .. "`\n- Publish: `dev publish " .. name .. "`\n"
  local files = { ["meta.lua"] = DEV.serializeMeta(meta), ["app.lua"] = src, ["tests.lua"] = tests, ["README.md"] = readme }
  if not DEV.mkdirp(dir) then return false, TR("cannot create project directory (read-only filesystem?)", "无法创建项目目录（文件系统只读？）") end
  for fn, data in pairs(files) do
    if not DEV.writeFile(dir .. "/" .. fn, data) then return false, TR("write failed: ", "写入失败: ") .. fn end
  end
  DEV.setConfig("current", name)
  return true, meta
end
function DEV.bumpVersion(name, part)
  if not DEV.isDir(DEV.PROJECTS .. "/" .. tostring(name or "")) then return false, TR("project not found: ", "项目不存在: ") .. tostring(name) end
  local meta = DEV.loadMeta(name)
  local cur = tostring(meta.ver or "1.0")
  local a, b, c = cur:match("^(%d+)%.(%d+)%.?(%d*)$")
  if not a then return false, TR("invalid current version: ", "当前版本无效: ") .. cur end
  local na, nb, nc = tonumber(a), tonumber(b), (c ~= "" and tonumber(c)) or 0
  local newver
  local p = tostring(part or "patch")
  if p:match("^%d+%.%d+") then
    newver = p
  elseif p == "major" or p == "minor" then
    if p == "major" then na = na + 1; nb = 0; nc = 0
    else nb = nb + 1; nc = 0 end
    newver = string.format("%d.%d.%d", na, nb, nc)
  else
    nc = nc + 1
    newver = string.format("%d.%d.%d", na, nb, nc)
  end
  if newver == cur then return false, TR("version unchanged", "版本未变化") end
  meta.ver = newver
  if not DEV.writeFile(DEV.PROJECTS .. "/" .. name .. "/meta.lua", DEV.serializeMeta(meta)) then
    return false, TR("cannot write meta.lua", "无法写入 meta.lua")
  end
  local app = DEV.readFile(DEV.PROJECTS .. "/" .. name .. "/app.lua")
  if app then
    app = app:gsub("^(%-%-[^\n]*)", function(line)
      local head, tail = line:match("^(%-%-%s*%S+%s+)%S+(.*)$")
      if head then return head .. newver .. tail end
      return DEV.headerLine(meta)
    end, 1)
    DEV.writeFile(DEV.PROJECTS .. "/" .. name .. "/app.lua", app)
  end
  return true, meta
end

-- ============================================================
-- snippets & contextual hints
-- ============================================================
DEV.snippets = {
  { id = "command", title = "D command + TR", title_zh = "命令入口 + 本地化", tags = "command d w tr i18n", code = [=[local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

D.mycmd = function(a)
  W(TR("hello\n", "你好\n"))
end]=] },
  { id = "fullscreen", title = "Full-screen UI.screen app", title_zh = "全屏 UI.screen 模板", tags = "ui screen fullscreen menu", code = [=[local g = fd("gpu")
if not g then return end
local w, h = g.getResolution()
local screen = UI and UI.screen and UI.screen() or nil

D.menu = function()
  local sel = 1
  while true do
    local lines = { " My App", string.rep("-", w) }
    for i, item in ipairs({ "Start", "About", "Quit" }) do
      lines[#lines + 1] = (i == sel and " > " or "   ") .. item
    end
    lines[h] = " Up/Down move  Enter select  Q quit"
    if screen then screen(lines) else L(); W(table.concat(lines, "\n") .. "\n") end
    local ev, _, c, k = computer.pullSignal(0.05)
    if ev == "key_down" then
      if c == 113 or c == 27 or k == 1 then break end
      if k == 200 then sel = math.max(1, sel - 1) end
      if k == 208 then sel = math.min(3, sel + 1) end
    end
  end
  if UI and UI.clear then UI.clear() else L() end
end]=] },
  { id = "canvas", title = "UI.canvas cell renderer", title_zh = "UI.canvas 格子画布", tags = "ui canvas gpu draw", code = [=[local g = UI.canvas()
local W0, H0 = g.getResolution()
g.setBackground(0x101820)
g.setForeground(0x6EE7F2)
g.fill(1, 1, W0, H0, " ")
g.set(3, 2, "canvas demo")
g.flush()]=] },
  { id = "keyboard", title = "Keyboard event loop", title_zh = "键盘事件循环", tags = "key pullSignal key_down", code = [=[local ev, _, c, k = computer.pullSignal(0.05)
if ev == "key_down" then
  -- c: character code, k: key code; check both for real OC/emulator
  if c == 113 or c == 27 or k == 1 then return end
  if k == 200 then -- up
  elseif k == 208 then -- down
  end
end]=] },
  { id = "http", title = "HTTP GET/POST with UA + polling", title_zh = "HTTP 请求（UA + 轮询读取）", tags = "internet http request network", code = [=[local it = fd("internet")
if not it then return nil, "nw" end
local headers = { ["User-Agent"] = "MiniOS-App/1.0", ["Content-Type"] = "application/json" }
local h, e = it.request("https://example.com/api", false, headers)
if not h then return nil, e end
if h.finishConnect then
  for _ = 1, 200 do
    local ok, ready = pcall(h.finishConnect)
    if not ok or ready then break end
    computer.pullSignal(0.05)
  end
end
local chunks, idle = {}, 0
while idle < 100 do
  local ok, c = pcall(h.read, 4096)
  if not ok or c == nil then break end
  if c ~= "" then chunks[#chunks + 1] = c; idle = 0 else idle = idle + 1; computer.pullSignal(0.05) end
end
pcall(h.close)
return table.concat(chunks)]=] },
  { id = "storage", title = "File IO + directory ensure", title_zh = "文件读写 + 建目录", tags = "fs files r v a save", code = [=[local path = A("notes/data.txt")
local parent = path:match("^(.*)/[^/]+$")
if parent and not fs.isDirectory(parent) then fs.makeDirectory(parent) end
local ok, data = pcall(R, path)
if ok and data then W(data) end
V(path, "new content\n")]=] },
  { id = "timer", title = "Fixed-rate timer loop", title_zh = "固定节奏定时循环", tags = "timer uptime loop game", code = [=[local nextTick = computer.uptime() + 0.1
while true do
  local wait = nextTick - computer.uptime()
  if wait > 0 then
    local ev = computer.pullSignal(wait)
    if ev == "key_down" then -- handle key end
  end
  if computer.uptime() >= nextTick then
    nextTick = nextTick + 0.1
    -- run fixed step
  end
end]=] },
  { id = "test", title = "tests.lua example", title_zh = "测试文件示例", tags = "test tests t assert", code = [=[T.test("example", function()
  T.eq(1 + 1, 2)
  T.clearOutput()
  D.mycmd("hi")
  T.contains(T.output(), "hi")
end)]=] },
  { id = "meta", title = "meta.lua example", title_zh = "meta.lua 元数据示例", tags = "meta package info", code = [=[return {
  name = "myapp",
  ver = "1.0",
  desc = "short description",
  desc_zh = "简短描述",
  cmd = "myapp",
  deps = { "ui" },
  author = "your name",
}]=] },
  { id = "package", title = "Package publish checklist", title_zh = "打包发布检查清单", tags = "pack publish review repo", code = [=[-- 1. app.lua header: -- name version - description (adds: cmd; deps: ui)
-- 2. meta.lua filled (name/ver/desc/desc_zh/deps/author)
-- 3. tests.lua passes: dev test <name>
-- 4. lint clean: dev lint <name>
-- 5. package: dev pack <name>
-- 6. submit for review: dev publish <name>
-- 7. wait for reviewer approval: dev status <id>
-- 8. users: pkg source add https://m.zip132sy.asia/devkit/repo]=] },
}
DEV.apiHints = {
  { key = "D", text = "D.name = function(args) ... end registers a shell command; args is the rest of the input line." },
  { key = "W", text = "W(text) writes output with wrapping/scrolling; use it so pipes and redirection work." },
  { key = "R/V/A", text = "R(path) reads a whole file, V(path,data) writes it, A(path) normalizes a path." },
  { key = "fd", text = "fd(\"gpu\") / fd(\"internet\") returns the first component proxy or nil; guard nil." },
  { key = "computer.pullSignal", text = "Returns ev, addr, char, code; handle key_down and check both char and key code." },
  { key = "UI.screen", text = "Seamless full-screen text renderer: pass a table of lines, only changed rows repaint." },
  { key = "UI.canvas", text = "Buffered cell canvas with setBackground/setForeground/set/fill/flush; use for colored graphics." },
  { key = "TR/LANG", text = "Support English and Chinese: local function TR(en,zh,...) LANG==\"zh\" and zh or en ..." },
  { key = "User-Agent", text = "Always send a custom User-Agent with internet.request; Cloudflare blocks Java default UA." },
  { key = "load", text = "Use pcall/load for user data; avoid io/os.exit/require/package/debug/luajava on real OC." },
}
function DEV.contextHint(line)
  line = tostring(line or "")
  if line:match("fd%s*%(%s*[\"']gpu") or line:match("UI%.canvas") then
    return TR("GPU/UI hint: guard nil gpu; use UI.screen()/UI.canvas(); clean up with L() or UI.clear().", "界面提示：先判断 gpu 非空；用 UI.screen()/UI.canvas() 无缝刷新；退出时 L()/UI.clear() 清理。")
  elseif line:match("pullSignal") or line:match("key_down") or line:match("key") then
    return TR("Keyboard hint: check ev==\"key_down\" and both char c and key code k; arrows: 200/208/203/205.", "按键提示：检查 ev==\"key_down\"，同时判断字符 c 和键码 k；方向键 200/208/203/205。")
  elseif line:match("request") or line:match("http") or line:match("https?://") then
    return TR("Network hint: custom User-Agent required; use finishConnect/read polling and pcall(h.close).", "网络提示：必须自定义 User-Agent；用 finishConnect/read 轮询读取并 pcall(h.close)。")
  elseif line:match("R%s*%(") or line:match("V%s*%(") or line:match("fs%.") then
    return TR("FS hint: R(path)/V(path,data) work on current fs; create parent dirs with fs.makeDirectory first.", "文件提示：R(path)/V(path,data) 作用于当前文件系统；写嵌套路径前先 fs.makeDirectory 建目录。")
  elseif line:match("TR%s*%(") or line:match("LANG") then
    return TR("i18n hint: keep TR(en, zh) format placeholders identical; don't translate command names.", "本地化提示：TR(en, zh) 两边的格式占位符必须一致；不要翻译命令名。")
  elseif line:match("^%s*D[%.:%[]") or line:match("^%s*local%s+function%s+D") then
    return TR("Command hint: D.<name> = function(args) ... end; press F8 to insert a full command snippet.", "命令提示：D.<名字> = function(args) ... end；按 F8 可插入完整命令片段。")
  elseif line:match("function") or line:match("for%s") or line:match("if%s") then
    return TR("Lua hint: avoid goto/bitwise ops for LuaJ 5.1 compatibility; keep top-level locals low.", "Lua 提示：为兼容 LuaJ 5.1 避免 goto/位运算；顶层 local 不要太多。")
  end
  return TR("F1: context help   F8: snippet   Tab: complete   F5: save   F6: file   F9/Esc: back", "F1: 上下文提示   F8: 插入片段   Tab: 补齐   F5: 保存   F6: 切换文件   F9/Esc: 返回")
end
function DEV.findSnippet(id)
  id = tostring(id or ""):lower()
  for _, s in ipairs(DEV.snippets) do
    if s.id == id then return s end
  end
  for _, s in ipairs(DEV.snippets) do
    if s.title:lower():find(id, 1, true) or s.title_zh:find(id, 1, true) then return s end
  end
  return nil
end
function DEV.hints(term)
  term = trim(term or ""):lower()
  local out = {}
  if term == "" then
    out[#out + 1] = TR("Coding hints / snippets (use: dev snip <id> or F8 in editor):", "编写提示 / 代码片段（用法: dev snip <id> 或在编辑器按 F8）:")
    for _, s in ipairs(DEV.snippets) do
      out[#out + 1] = string.format("  %-12s %s | %s", s.id, s.title, s.title_zh)
    end
    out[#out + 1] = ""
    out[#out + 1] = TR("API quick hints (dev hint <word> to filter):", "API 速查（dev hint <词> 过滤）:")
    for _, h in ipairs(DEV.apiHints) do out[#out + 1] = "  " .. h.key .. " — " .. h.text end
    return out
  end
  for _, s in ipairs(DEV.snippets) do
    local hay = (s.id .. " " .. s.title .. " " .. s.title_zh .. " " .. s.tags):lower()
    if hay:find(term, 1, true) then
      out[#out + 1] = string.format("[snippet %s] %s | %s", s.id, s.title, s.title_zh)
      out[#out + 1] = s.code
      out[#out + 1] = ""
    end
  end
  for _, h in ipairs(DEV.apiHints) do
    if (h.key .. " " .. h.text):lower():find(term, 1, true) then
      out[#out + 1] = "[" .. h.key .. "] " .. h.text
    end
  end
  if #out == 0 then out[#out + 1] = TR("no matches for: ", "没有匹配: ") .. term end
  return out
end

-- ============================================================
-- static lint / code check
-- ============================================================
local FORBIDDEN = {
  { pat = "io%s*%.", level = "error", code = "forbidden-io", msg = "io.* is not available on real OpenComputers" },
  { pat = "os%s*%.exit", level = "error", code = "forbidden-os-exit", msg = "os.exit is not available in the MiniOS sandbox" },
  { pat = "require%s*%(", level = "error", code = "forbidden-require", msg = "require/package is not available on real OpenComputers; use globals/UI" },
  { pat = "package%s*%.", level = "error", code = "forbidden-package", msg = "package.* is not available on real OpenComputers" },
  { pat = "debug%s*%.", level = "error", code = "forbidden-debug", msg = "debug.* is restricted; avoid it in packages" },
  { pat = "luajava", level = "error", code = "forbidden-luajava", msg = "luajava is not allowed in packages" },
  { pat = "dofile%s*%(", level = "error", code = "forbidden-dofile", msg = "dofile is not available; use load/R" },
  { pat = "collectgarbage", level = "warn", code = "emulator-only-gc", msg = "collectgarbage is emulator-only; pcall-guard it if used" },
  { pat = "goto%s+[%a_]", level = "error", code = "luaj-compat-goto", msg = "goto is not supported on LuaJ 5.1 (real OC)" },
  { pat = "::[%a_][%w_]*::", level = "error", code = "luaj-compat-label", msg = "labels/goto are not supported on LuaJ 5.1" },
}
local function lineOfErr(err)
  err = tostring(err or "")
  local n = err:match(":(%d+):")
  return n and tonumber(n) or nil
end
function DEV.lint(name)
  local res = { items = {}, errors = 0, warnings = 0, infos = 0 }
  local function add(level, code, msg, line)
    res.items[#res.items + 1] = { level = level, code = code, msg = msg, line = line }
    if level == "error" then res.errors = res.errors + 1
    elseif level == "warn" then res.warnings = res.warnings + 1
    else res.infos = res.infos + 1 end
  end
  local dir = DEV.PROJECTS .. "/" .. name
  if not DEV.isDir(dir) then add("error", "project", TR("project not found: ", "项目不存在: ") .. name) return res end
  local meta = DEV.loadMeta(name)
  local app = DEV.readFile(dir .. "/app.lua")
  if not app then add("error", "app-missing", "app.lua is missing") app = "" end
  if not DEV.validName(meta.name or "") then add("error", "meta-name", "invalid package name") end
  if meta.name and meta.name ~= name then add("warn", "meta-name-mismatch", "meta.name (" .. tostring(meta.name) .. ") differs from project dir (" .. name .. ")") end
  if not tostring(meta.ver or ""):match("^%d+%.%d+") then add("error", "meta-ver", "version must look like 1.0 or 1.2.3") end
  if #tostring(meta.desc or "") < 6 then add("error", "meta-desc", "description is too short") end
  if not meta.desc_zh or trim(meta.desc_zh) == "" then add("warn", "meta-desc-zh", "desc_zh is empty (Chinese description recommended)") end
  if not meta.author or trim(meta.author) == "" then add("warn", "meta-author", "author is empty") end
  if type(meta.deps) == "table" then
    for _, d in ipairs(meta.deps) do
      if not DEV.validName(d) then add("error", "meta-deps", "bad dependency name: " .. tostring(d)) end
    end
  end
  local first = app:match("^([^\n]*)") or ""
  if not first:match("^%-%-%s*%S+") then add("error", "header", "first line must be a version header comment: -- name version - description") end
  if meta.name and first:lower():find(tostring(meta.name):lower(), 1, true) == nil then add("error", "header-name", "header comment must contain package name " .. tostring(meta.name)) end
  if meta.ver and first:find(tostring(meta.ver), 1, true) == nil then add("warn", "header-ver", "header comment does not contain version " .. tostring(meta.ver)) end
  local f, err = loadChunk(app, dir .. "/app.lua", {})
  if not f then add("error", "syntax", "Lua syntax/compile error: " .. tostring(err), lineOfErr(err)) end
  local topLocals = 0
  local hasD, hasCleanup, hasPull, hasNet, hasUA, hasNonAscii, hasTR = false, false, false, false, false, false, false
  forLines(app, function(ln, line)
    local stripped = line:gsub("%-%-.*$", "")
    if line:match("^local%s") or line:match("^local%s+function%s") then topLocals = topLocals + 1 end
    for _, r in ipairs(FORBIDDEN) do
      if stripped:find(r.pat) then add(r.level, r.code, r.msg, ln) end
    end
    if #line > 140 then add("warn", "long-line", "line is longer than 140 columns", ln) end
    if line:find("\t", 1, true) then add("info", "tab", "tab character found (2-space indent recommended)", ln) end
    if line:match("[ \t]+$") then add("info", "trailing-space", "trailing whitespace", ln) end
    if line:match("TODO") or line:match("FIXME") then add("info", "todo", "TODO/FIXME found", ln) end
    if stripped:match("D%s*[%.%[]") then hasD = true end
    if stripped:match("L%s*%(") or stripped:match("UI%.clear") or stripped:match("UI%.invalidate") then hasCleanup = true end
    if stripped:match("pullSignal") then hasPull = true end
    if stripped:match("request%s*%(") or stripped:match("https?://") then hasNet = true end
    if stripped:match("User%-Agent") then hasUA = true end
    if stripped:match("TR%s*%(") or stripped:match("LANG") then hasTR = true end
    if stripped:find("[\128-\255]") then hasNonAscii = true end
  end)
  if not hasD then add("warn", "no-command", "no D.<command> registration found") end
  if meta.cmd and type(meta.cmd) == "string" and meta.cmd ~= "" then
    local cmdPat = meta.cmd:gsub("([^%w_])", "%%%1")
    if not app:find("D%s*[%.%[]%s*" .. cmdPat, 1) and not app:find("D%s*%[") then
      add("warn", "cmd-missing", "D." .. tostring(meta.cmd) .. " not found in app.lua")
    end
  end
  if hasNet and not hasUA then add("warn", "net-ua", "internet.request without custom User-Agent (Cloudflare may block Java UA)") end
  if hasPull and not app:find("key_down") then add("warn", "keys", "pullSignal used without checking key_down/key_up") end
  if (app:find("gpu") or app:find("g%.set") or app:find("UI%.canvas")) and not hasCleanup then add("warn", "cleanup", "full-screen drawing without L()/UI.clear()/UI.invalidate() cleanup") end
  if hasNonAscii and not hasTR then add("warn", "i18n", "non-ASCII text found but no TR()/LANG localization helper") end
  if topLocals > 120 then
    if topLocals > 160 then add("error", "luaj-locals", "too many top-level locals (" .. topLocals .. "); LuaJ limit is ~200 incl. nested slots — consolidate into a table", 1)
    else add("warn", "luaj-locals", "many top-level locals (" .. topLocals .. "); LuaJ main-chunk limit is ~200 — consider a table", 1) end
  end
  if #app > 250000 then add("warn", "size", "app.lua is large (" .. #app .. " bytes)") end
  local tests = DEV.readFile(dir .. "/tests.lua")
  if tests then
    local tf, terr = loadChunk(tests, dir .. "/tests.lua", {})
    if not tf then add("error", "tests-syntax", "tests.lua syntax error: " .. tostring(terr), lineOfErr(terr)) end
  else
    add("warn", "no-tests", "tests.lua is missing (add tests for dev test)") end
  if not DEV.readFile(dir .. "/README.md") then add("info", "readme", "README.md is missing") end
  -- sort items by line then level
  table.sort(res.items, function(a, b)
    local la, lb = a.line or 0, b.line or 0
    if la ~= lb then return la < lb end
    return tostring(a.code) < tostring(b.code)
  end)
  return res
end
function DEV.lintLines(res)
  local out = {}
  if res.errors == 0 and res.warnings == 0 and #res.items == 0 then
    out[#out + 1] = TR("lint OK: no problems found", "代码检查通过：未发现问题")
    return out
  end
  for _, it in ipairs(res.items) do
    local tag = it.level == "error" and "ERROR" or (it.level == "warn" and "WARN " or "INFO ")
    local loc = it.line and ("L" .. it.line .. " ") or ""
    out[#out + 1] = string.format("[%s] %s%s: %s", tag, loc, tostring(it.code), tostring(it.msg))
  end
  out[#out + 1] = string.format(TR("summary: %d error(s), %d warning(s), %d info", "汇总: %d 个错误, %d 个警告, %d 条信息"), res.errors, res.warnings, res.infos)
  return out
end

-- ============================================================
-- test runner (sandbox + T.* framework)
-- ============================================================
local function normVPath(p)
  p = tostring(p or "")
  p = p:gsub("//+", "/")
  if p:sub(1, 2) == "./" then p = p:sub(3) end
  return p
end
local function deepStr(v)
  if type(v) == "string" then return string.format("%q", v) end
  if type(v) == "table" then
    local parts = {}
    for k, x in pairs(v) do parts[#parts + 1] = tostring(k) .. "=" .. tostring(x) end
    return "{" .. table.concat(parts, ", ") .. "}"
  end
  return tostring(v)
end
function DEV.buildTestEnv(name)
  local root = DEV.PROJECTS .. "/" .. name
  local files, baseFiles = {}, {}
  local function seed(rel, data)
    files[rel] = data
    files["/" .. rel] = data
    files[root .. "/" .. rel] = data
  end
  for _, fn in ipairs(DEV.listFiles(root)) do
    local d = DEV.readFile(root .. "/" .. fn)
    if d then seed(fn, d) end
  end
  for k, v in pairs(files) do baseFiles[k] = v end
  local env = {}
  local function vget(p)
    p = normVPath(p)
    if files[p] ~= nil then return files[p] end
    if p:sub(1, 1) ~= "/" and files["/" .. p] ~= nil then return files["/" .. p] end
    if files[root .. "/" .. p] ~= nil then return files[root .. "/" .. p] end
    return nil
  end
  local function vset(p, d)
    p = normVPath(p)
    files[p] = tostring(d or "")
    return true
  end
  local function vlist(dir)
    dir = normVPath(dir):gsub("/+$", "")
    local seen, out = {}, {}
    for p in pairs(files) do
      local np = normVPath(p)
      local rest = np:sub(#dir + 2)
      if np:sub(1, #dir + 1) == dir .. "/" and rest ~= "" then
        local child = rest:match("^([^/]+)")
        if child and not seen[child] then seen[child] = true; out[#out + 1] = child end
      end
    end
    return out
  end
  local function vdir(dir)
    dir = normVPath(dir):gsub("/+$", "")
    for p in pairs(files) do
      local np = normVPath(p)
      if np:sub(1, #dir + 1) == dir .. "/" then return true end
    end
    return dir == "/" or dir == root
  end
  local out = { text = "" }
  env._G = env
  env.D = {}
  env._FILES = files
  env.math, env.string, env.table = math, string, table
  env.pairs, env.ipairs, env.type, env.tostring, env.tonumber = pairs, ipairs, type, tostring, tonumber
  env.pcall, env.xpcall, env.select, env.error, env.assert, env.next = pcall, xpcall, select, error, assert, next
  env.setmetatable, env.getmetatable, env.rawget, env.rawset = setmetatable, getmetatable, rawget, rawset
  env.unpack = unpack or table.unpack
  env.load = function(src, nm, mode, e)
    if type(src) == "string" then return loadChunk(src, nm or "chunk", e or env) end
    return load(src, nm, mode, e)
  end
  env.print = function(...)
    local t = {}
    for i = 1, select("#", ...) do t[#t + 1] = tostring(select(i, ...)) end
    out.text = out.text .. table.concat(t, "\t") .. "\n"
  end
  env.LANG = LANG or "en"
  env.W = function(s) out.text = out.text .. tostring(s or "") end
  env.L = function() end
  env.R = function(p) return vget(p) end
  env.V = function(p, d) return vset(p, d) end
  env.A = function(p) return normVPath(p) end
  env.I = function() return env.__inputs and table.remove(env.__inputs, 1) or nil end
  env.CUTW = CUTW or function(s, n)
    local r, w = {}, 0
    s = tostring(s or "")
    local i = 1
    while i <= #s do
      local b = s:byte(i)
      local len = 1
      if b >= 0xF0 then len = 4 elseif b >= 0xE0 then len = 3 elseif b >= 0xC0 then len = 2 end
      local ch = s:sub(i, i + len - 1)
      local cw = u8width(ch)
      if w + cw > n then break end
      w = w + cw
      r[#r + 1] = ch
      i = i + len
    end
    return table.concat(r)
  end
  env.STRW = STRW or function(s) local w = 0; s = tostring(s or ""); local i = 1; while i <= #s do local b = s:byte(i); local len = 1; if b >= 0xF0 then len = 4 elseif b >= 0xE0 then len = 3 elseif b >= 0xC0 then len = 2 end; w = w + u8width(s:sub(i, i + len - 1)); i = i + len end; return w end
  env.PADW = PADW or function(s, n) return tostring(s or "") .. string.rep(" ", math.max(0, n - env.STRW(s))) end
  env.RPADW = RPADW or function(s, n) return string.rep(" ", math.max(0, n - env.STRW(s))) .. tostring(s or "") end
  env.fs = {
    list = function(d) return vlist(d) end,
    isDirectory = function(d) return vdir(d) end,
    makeDirectory = function(p) files[normVPath(p) .. "/"] = "" return true end,
    remove = function(p) files[normVPath(p)] = nil return true end,
    spaceUsed = function() return #out.text end,
    spaceTotal = function() return 1048576 end,
    getLabel = function() return "testfs" end,
    open = function(p, mode)
      local h = { buf = mode == "r" and (vget(p) or "") or "", pos = 1, closed = false, p = p }
      function h:read(n) if self.closed then return nil end local chunk = self.buf:sub(self.pos, self.pos + (n or 4096) - 1); if chunk == "" then return nil end; self.pos = self.pos + #chunk; return chunk end
      function h:write(d) if self.closed then return nil end; self.buf = self.buf .. tostring(d or ""); vset(self.p, self.buf); return true end
      function h:close() self.closed = true end
      return h
    end,
  }
  env.fs.read = function(h, n) return h:read(n) end
  env.fs.write = function(h, d) return h:write(d) end
  env.fs.close = function(h) return h:close() end
  env.ram = env.fs
  local gpu
  gpu = {
    getResolution = function() return 80, 25 end,
    getDepth = function() return 8 end,
    maxDepth = function() return 8 end,
    setBackground = function() end, setForeground = function() end,
    set = function(x, y, s) out.text = out.text .. tostring(s or "") end,
    fill = function() end, clear = function() end,
  }
  env.fd = function(typ)
    if typ == "gpu" then return gpu end
    if typ == "internet" then return nil end
    return nil
  end
  local screenLines = nil
  env.UI = {
    width = function() return 80 end,
    mono = function() return true end,
    highColor = function() return false end,
    colorDepth = function() return 1 end,
    maxColorDepth = function() return 1 end,
    clear = function() end,
    invalidate = function() end,
    line = function() end,
    pause = function() end,
    ask = function() return env.I() end,
    tr = function(en, zh, ...) local s = env.LANG == "zh" and zh or en; if select("#", ...) > 0 then return string.format(s, ...) end; return s end,
    screen = function() return function(lines) screenLines = lines; env.__lastScreen = lines end end,
    canvas = function()
      local c = { getResolution = function() return 80, 25 end, flush = function() end }
      c.setBackground = function() end; c.setForeground = function() end
      c.set = function(x, y, s) out.text = out.text .. tostring(s or "") end
      c.fill = function() end
      return c
    end,
  }
  local events = {}
  env.__keys = events
  env.__inputs = {}
  env.computer = {
    uptime = function() return 1000 end,
    pullSignal = function(t)
      local e = table.remove(events, 1)
      if e then return "key_down", "", e[1], e[2] end
      return nil
    end,
    beep = function() end,
    address = "test",
    totalMemory = function() return 1048576 end,
    freeMemory = function() return 524288 end,
    getArchitecture = function() return "Lua 5.3" end,
  }
  env.component = {
    list = function() return function() return nil end end,
    proxy = function() return nil end,
    invoke = function() return nil end,
  }
  env.lf = function(path) local d = env.R(path); if not d then return false end; local f = loadChunk(d, path, env); if not f then return false end; return pcall(f) end
  -- test framework
  local pending, results = {}, {}
  local T = { env = env, D = nil }
  env.T = T
  T.test = function(tname, fn) pending[#pending + 1] = { name = tname, fn = fn } end
  T.output = function() return out.text end
  T.clearOutput = function() out.text = "" end
  T.input = function(s) env.__inputs[#env.__inputs + 1] = tostring(s or "") end
  T.key = function(c, k) events[#events + 1] = { c or 0, k or c or 0 } end
  T.fail = function(msg) error("TEST: " .. tostring(msg or "failed"), 2) end
  T.ok = function(v, msg) if not v then error("TEST: " .. tostring(msg or "expected truthy, got " .. tostring(v)), 2) end end
  T.falsy = function(v, msg) if v then error("TEST: " .. tostring(msg or "expected falsy, got " .. tostring(v)), 2) end end
  T.eq = function(a, b, msg) if a ~= b then error("TEST: " .. tostring(msg or "expected equal") .. " (got " .. deepStr(a) .. ", want " .. deepStr(b) .. ")", 2) end end
  T.neq = function(a, b, msg) if a == b then error("TEST: " .. tostring(msg or "expected not equal") .. " (both " .. deepStr(a) .. ")", 2) end end
  T.near = function(a, b, eps, msg) eps = eps or 0.0001; if type(a) ~= "number" or type(b) ~= "number" or math.abs(a - b) > eps then error("TEST: " .. tostring(msg or "expected near") .. " (" .. tostring(a) .. " vs " .. tostring(b) .. ")", 2) end end
  T.contains = function(s, sub, msg) s = tostring(s or ""); sub = tostring(sub or ""); if not s:find(sub, 1, true) then error("TEST: " .. tostring(msg or "expected output to contain") .. " " .. string.format("%q", sub) .. " in " .. string.format("%q", s), 2) end end
  T.match = function(s, pat, msg) s = tostring(s or ""); if not s:match(pat) then error("TEST: " .. tostring(msg or "expected match") .. " " .. tostring(pat) .. " in " .. string.format("%q", s), 2) end end
  T.truthy = T.ok
  T.error = function(fn, msg) local ok = pcall(fn); if ok then error("TEST: " .. tostring(msg or "expected function to raise an error"), 2) end end
  T.done = function() end
  local function runPending()
    for _, tc in ipairs(pending) do
      -- isolate virtual files and output for each test
      for k in pairs(files) do files[k] = nil end
      for k, v in pairs(baseFiles) do files[k] = v end
      out.text = ""
      events = {}
      env.__keys = events
      env.__inputs = {}
      local ok, err = pcall(tc.fn)
      results[#results + 1] = { name = tc.name, ok = ok, err = ok and "" or tostring(err), output = out.text }
    end
  end
  env._runPending = runPending
  env._results = results
  return env, out
end

function DEV.testFiles(name)
  local dir = DEV.PROJECTS .. "/" .. name
  local out = {}
  for _, f in ipairs(DEV.listFiles(dir)) do
    if f == "tests.lua" or f:match("^test_.*%.lua$") or f:match("_test%.lua$") then out[#out + 1] = f end
  end
  table.sort(out, function(a, b)
    if a == "tests.lua" then return true end
    if b == "tests.lua" then return false end
    return a < b
  end)
  return out
end
function DEV.test(name, opts)
  opts = opts or {}
  local dir = DEV.PROJECTS .. "/" .. name
  local res = { pass = 0, fail = 0, total = 0, results = {}, errors = {} }
  if not DEV.isDir(dir) then res.errors[#res.errors + 1] = TR("project not found: ", "项目不存在: ") .. name; return res end
  local tfiles = DEV.testFiles(name)
  if #tfiles == 0 then res.noTests = true; return res end
  local app = DEV.readFile(dir .. "/app.lua")
  for _, tf in ipairs(tfiles) do
    local env = DEV.buildTestEnv(name)
    local appOk, appErr = true, nil
    if app then
      local f, ferr = loadChunk(app, dir .. "/app.lua", env)
      if not f then appOk = false; appErr = "app.lua compile error: " .. tostring(ferr)
      else
        local ok, e = pcall(f)
        if not ok then appOk = false; appErr = "app.lua load error: " .. tostring(e) end
      end
    else
      appOk = false; appErr = "app.lua not found"
    end
    if not appOk then
      res.fail = res.fail + 1; res.total = res.total + 1
      res.results[#res.results + 1] = { file = tf, name = "(app load)", ok = false, err = appErr, output = "" }
    else
      local tsrc = DEV.readFile(dir .. "/" .. tf) or ""
      local tfn, terr = loadChunk(tsrc, dir .. "/" .. tf, env)
      if not tfn then
        res.fail = res.fail + 1; res.total = res.total + 1
        res.results[#res.results + 1] = { file = tf, name = "(test compile)", ok = false, err = tostring(terr), output = "" }
      else
        local ok, e = pcall(tfn)
        if not ok then
          res.fail = res.fail + 1; res.total = res.total + 1
          res.results[#res.results + 1] = { file = tf, name = "(test load)", ok = false, err = tostring(e), output = "" }
        else
          if #env.__keys == 0 and #env.__inputs == 0 then end
          local before = #env._results
          env._runPending()
          if #env._results == before then
            -- script without T.test: implicit pass
            res.pass = res.pass + 1; res.total = res.total + 1
            res.results[#res.results + 1] = { file = tf, name = "(script)", ok = true, err = "", output = "" }
          else
            for i = before + 1, #env._results do
              local r = env._results[i]
              r.file = tf
              res.results[#res.results + 1] = r
              res.total = res.total + 1
              if r.ok then res.pass = res.pass + 1 else res.fail = res.fail + 1 end
            end
          end
        end
      end
    end
  end
  return res
end
function DEV.testLines(res, verbose)
  local out = {}
  if res.noTests then
    out[#out + 1] = TR("no tests found (create tests.lua)", "未找到测试（请创建 tests.lua）")
    return out
  end
  for _, r in ipairs(res.results) do
    local loc = r.file and (r.file .. " :: ") or ""
    if r.ok then
      out[#out + 1] = "[PASS] " .. loc .. tostring(r.name)
      if verbose and r.output and r.output ~= "" then
        for line in tostring(r.output):gmatch("[^\n]+") do out[#out + 1] = "       " .. line end
      end
    else
      out[#out + 1] = "[FAIL] " .. loc .. tostring(r.name) .. " — " .. tostring(r.err):gsub("\n", " ")
    end
  end
  out[#out + 1] = string.format(TR("tests: %d passed, %d failed (%d total)", "测试: %d 通过, %d 失败（共 %d）"), res.pass, res.fail, res.total)
  return out
end

-- ============================================================
-- packaging
-- ============================================================
function DEV.pack(name, opts)
  opts = opts or {}
  local dir = DEV.PROJECTS .. "/" .. name
  if not DEV.isDir(dir) then return false, TR("project not found: ", "项目不存在: ") .. name end
  local meta = DEV.loadMeta(name)
  local lint = DEV.lint(name)
  if lint.errors > 0 then
    return false, TR("lint failed with ", "代码检查失败，共 ") .. lint.errors .. TR(" error(s)", " 个错误"), { lint = lint }
  end
  local tests = opts.skipTests and { pass = 0, fail = 0, total = 0, results = {}, skipped = true } or DEV.test(name)
  if not opts.skipTests and (tests.fail > 0 or tests.noTests) then
    return false, TR("tests failed or missing (run dev test)", "测试失败或缺失（请先运行 dev test）"), { lint = lint, tests = tests }
  end
  local app = DEV.readFile(dir .. "/app.lua")
  if not app then return false, "app.lua missing" end
  if app:sub(-1) ~= "\n" then app = app .. "\n" end
  local outDir = DEV.DIST .. "/" .. name
  if not DEV.mkdirp(outDir) then return false, TR("cannot create dist dir", "无法创建打包目录") end
  local hash = hashStr(app)
  local manifest = table.concat({
    "return {",
    "  name = " .. luaStr(meta.name) .. ",",
    "  ver = " .. luaStr(meta.ver) .. ",",
    "  hash = " .. luaStr(hash) .. ",",
    "  size = " .. tostring(#app) .. ",",
    "  tests = " .. luaStr(string.format("%d passed, %d failed", tests.pass or 0, tests.fail or 0)) .. ",",
    "  lint = " .. luaStr(string.format("%d errors, %d warnings", lint.errors or 0, lint.warnings or 0)) .. ",",
    "}",
  }, "\n") .. "\n"
  DEV.writeFile(outDir .. "/" .. name .. ".lua", app)
  DEV.writeFile(outDir .. "/index_entry.lua", DEV.indexEntry(meta))
  DEV.writeFile(outDir .. "/README_row.md", DEV.readmeRow(meta) .. "\n")
  DEV.writeFile(outDir .. "/manifest.lua", manifest)
  return true, TR("packaged to ", "已打包到 ") .. outDir, { dir = outDir, hash = hash, size = #app, lint = lint, tests = tests, meta = meta, source = app }
end

-- ============================================================
-- network + review publish
-- ============================================================
function DEV.http(method, url, body, headers)
  local it = fd("internet")
  if not it then return nil, TR("no internet card", "无网络（缺少网卡）") end
  headers = headers or {}
  if not headers["User-Agent"] then headers["User-Agent"] = "MiniOS-DevKit/" .. DEV.VERSION end
  if method == "POST" and not headers["Content-Type"] then headers["Content-Type"] = "application/x-www-form-urlencoded" end
  local post = method == "POST" and tostring(body or "") or false
  local h, e = it.request(url, post, headers)
  if not h then return nil, tostring(e or TR("request failed", "请求失败")) end
  if h.finishConnect then
    for _ = 1, 300 do
      local ok, ready = pcall(h.finishConnect)
      if not ok then break end
      if ready then break end
      if computer and computer.pullSignal then computer.pullSignal(0.05) end
    end
  end
  local code
  if h.response then
    local ok, c = pcall(h.response)
    if ok and type(c) == "number" then code = c end
  end
  local chunks, idle = {}, 0
  while idle < 120 do
    local ok, chunk = pcall(h.read, 4096)
    if not ok or chunk == nil then break end
    if chunk ~= "" then chunks[#chunks + 1] = chunk; idle = 0
    else idle = idle + 1; if computer and computer.pullSignal then computer.pullSignal(0.05) end end
  end
  pcall(h.close)
  local raw = table.concat(chunks)
  if code and code >= 400 then
    return nil, "HTTP " .. tostring(code) .. ": " .. raw, code, raw
  end
  return raw, nil, code, raw
end
function DEV.recordSubmission(id, name, ver)
  local path = DEV.SUBMISSIONS
  local old = DEV.readFile(path) or ""
  local line = table.concat({ tostring(id), tostring(name), tostring(ver), DEV.nowStamp(), "PENDING" }, "|")
  DEV.writeFile(path, old .. line .. "\n")
end
function DEV.submissions()
  local out = {}
  local src = DEV.readFile(DEV.SUBMISSIONS) or ""
  for line in src:gmatch("[^\n]+") do
    local id, name, ver, ts, st = line:match("^([^|]+)|([^|]+)|([^|]+)|([^|]+)|(.*)$")
    if id then out[#out + 1] = { id = id, name = name, ver = ver, ts = ts, status = st or "PENDING" } end
  end
  return out
end
function DEV.publish(name, opts)
  opts = opts or {}
  local dir = DEV.PROJECTS .. "/" .. name
  if not DEV.isDir(dir) then return false, TR("project not found: ", "项目不存在: ") .. name end
  local meta = DEV.loadMeta(name)
  if not meta.author or trim(meta.author) == "" then
    return false, TR("author is empty: set author in meta.lua before publishing", "author 为空：发布前请先在 meta.lua 填写 author")
  end
  local ok, msg, info = DEV.pack(name)
  if not ok then return false, msg, info end
  local changelog = opts.changelog or ""
  local tests = info.tests
  local lint = info.lint
  local fields = {
    op = "submit",
    name = meta.name,
    ver = meta.ver,
    author = meta.author,
    desc = meta.desc,
    desc_zh = meta.desc_zh or "",
    cmd = meta.cmd or meta.name,
    deps = table.concat(meta.deps or {}, ","),
    hash = info.hash,
    tests = string.format("%d passed, %d failed", tests.pass or 0, tests.fail or 0),
    lint = string.format("%d errors, %d warnings", lint.errors or 0, lint.warnings or 0),
    changelog = changelog,
    notes = meta.notes or "",
    source = info.source,
  }
  local parts = {}
  for _, k in ipairs({ "op", "name", "ver", "author", "desc", "desc_zh", "cmd", "deps", "hash", "tests", "lint", "changelog", "notes", "source" }) do
    parts[#parts + 1] = k .. "=" .. urlenc(fields[k] or "")
  end
  local body = table.concat(parts, "&")
  local raw, err = DEV.http("POST", DEV.apiBase() .. "/api", body, { ["User-Agent"] = "MiniOS-DevKit/" .. DEV.VERSION })
  if not raw then return false, err or TR("publish failed", "发布失败"), info end
  local st, id = raw:match("^([^|]+)|?([^|]*)")
  if st == "PENDING" and id and id ~= "" then
    id = id:match("^([^|]+)") or id
    DEV.recordSubmission(id, meta.name, meta.ver)
    return true, TR("submitted for review: ", "已提交审核: ") .. id .. " (pending admin approval)", info, id
  else
    return false, TR("server: ", "服务器: ") .. tostring(raw), info
  end
end
function DEV.status(id)
  id = trim(id or "")
  if id == "" then return nil, TR("usage: dev status <submission id>", "用法: dev status <提交编号>") end
  local raw, err = DEV.http("GET", DEV.apiBase() .. "/api?op=status&id=" .. urlenc(id))
  if not raw then return nil, err or "request failed" end
  raw = trim(raw)
  local st, msg = raw:match("^([^|]+)|?(.*)$")
  if st == "ERR" then return nil, msg end
  return st, msg
end

-- ============================================================
-- CLI output helpers
-- ============================================================
function DEV.printLines(lines)
  for _, l in ipairs(lines or {}) do W(l .. "\n") end
end
function DEV.printProjects()
  local list = DEV.listProjects()
  if #list == 0 then W(TR("no projects yet. Run: dev new myapp\n", "还没有项目。运行: dev new myapp\n")) return end
  local cur = DEV.currentProject()
  for _, p in ipairs(list) do
    local mark = (p.name == cur) and "*" or " "
    W(string.format("%s %-16s v%s  %s\n", mark, p.name, tostring(p.meta.ver or "?"), tostring(p.meta.desc or "")))
  end
end
function DEV.helpLines()
  return {
    "MiniOS DevKit " .. DEV.VERSION,
    "",
    TR("Projects:", "项目:"),
    "  dev new <name> [command|ui]   " .. TR("create project under /dev/projects", "在 /dev/projects 创建项目"),
    "  dev import <name>             " .. TR("import installed/repo package as a project", "导入已安装/仓库中的包为可编辑项目"),
    "  dev list                      " .. TR("list projects", "列出项目"),
    "  dev edit <name> [file]        " .. TR("editor with hints/snippets + Tab completion", "内置编辑器（提示/片段 + Tab 补齐）"),
    "  dev bump <name> [part]        " .. TR("bump version (patch/minor/major/x.y.z)", "升级版本号（patch/minor/major/x.y.z）"),
    "",
    TR("Check & test:", "检查与测试:"),
    "  dev test <name> [--verbose]   " .. TR("run tests.lua in sandbox", "在沙箱运行 tests.lua"),
    "  dev lint <name>               " .. TR("static code check", "静态代码检查"),
    "  dev hint [word]               " .. TR("coding hints / snippets", "编写提示 / 代码片段"),
    "  dev snip <id>                 " .. TR("print a code snippet", "输出代码片段"),
    "",
    TR("Package & publish:", "打包与发布:"),
    "  dev pack <name>               " .. TR("lint + test + build /dev/dist/<name>", "检查+测试+生成 /dev/dist/<name>"),
    "  dev publish <name> [notes]    " .. TR("submit to review repository", "提交到审核仓库"),
    "  dev status <id>               " .. TR("check review result", "查看审核结果"),
    "  dev submissions               " .. TR("local submission history", "本地提交记录"),
    "",
    TR("Other:", "其他:"),
    "  dev                           " .. TR("open full-screen DevKit workbench", "打开全屏开发工作台"),
    "  dev config [api <url>]        " .. TR("show/set review server URL", "查看/设置审核服务器地址"),
    "  dev repo                      " .. TR("reviewed repo address + pkg command", "审核仓库地址与安装命令"),
  }
end

-- ============================================================
-- command entry
-- ============================================================
function DEV.cli(a)
  local sub, rest = tostring(a or ""):match("^%s*(%S*)%s*(.*)$")
  sub = (sub or ""):lower()
  rest = rest or ""
  if sub == "" then
    return DEV.workbench()
  elseif sub == "help" or sub == "--help" or sub == "-h" then
    DEV.printLines(DEV.helpLines())
  elseif sub == "new" then
    local name, tpl = rest:match("^%s*(%S*)%s*(%S*)")
    if not name or name == "" then W("dev new <name> [command|ui]\n") return end
    local ok, res = DEV.newProject(name, tpl and tpl ~= "" and tpl or "command")
    if ok then
      W(TR("created project ", "已创建项目 ") .. name .. " (" .. (tpl or "command") .. ")\n")
      W(TR("next: dev edit ", "下一步: dev edit ") .. name .. "\n")
    else
      W("err: " .. tostring(res) .. "\n")
    end
  elseif sub == "import" then
    local name = rest:match("^%s*(%S*)")
    if not name or name == "" then W("dev import <name>\n") return end
    local ok, res = DEV.importPackage(name)
    if ok then
      W(TR("imported package as project: ", "已导入为项目: ") .. name .. "\n")
      W(TR("next: dev edit ", "下一步: dev edit ") .. name .. "\n")
    else
      W("err: " .. tostring(res) .. "\n")
    end
  elseif sub == "bump" then
    local name, part = rest:match("^%s*(%S*)%s*(%S*)")
    if not name or name == "" then name = DEV.currentProject() end
    if not name then W(TR("usage: dev bump <name> [major|minor|patch|x.y.z]\n", "用法: dev bump <项目名> [major|minor|patch|x.y.z]\n")) return end
    local ok, res = DEV.bumpVersion(name, part and part ~= "" and part or "patch")
    if ok then W(TR("version: ", "版本: ") .. tostring(res.ver) .. "\n")
    else W("err: " .. tostring(res) .. "\n") end
  elseif sub == "list" or sub == "projects" or sub == "ls" then
    DEV.printProjects()
  elseif sub == "edit" then
    local name, file = rest:match("^%s*(%S*)%s*(%S*)")
    if not name or name == "" then name = DEV.currentProject() end
    if not name then W(TR("no project selected\n", "未选择项目\n")) return end
    return DEV.editProject(name, file)
  elseif sub == "test" or sub == "tests" then
    local verbose = rest:find("%-%-verbose") ~= nil
    local name = rest:gsub("%-%-verbose", ""):match("^%s*(%S*)")
    if not name or name == "" then name = DEV.currentProject() end
    if not name then W(TR("usage: dev test <name>\n", "用法: dev test <项目名>\n")) return end
    W(TR("running tests: ", "运行测试: ") .. name .. "...\n")
    local r = DEV.test(name, { verbose = verbose })
    DEV.printLines(DEV.testLines(r, verbose))
  elseif sub == "lint" or sub == "check" or sub == "verify" then
    local name = rest:match("^%s*(%S*)")
    if not name or name == "" then name = DEV.currentProject() end
    if not name then W(TR("usage: dev lint <name>\n", "用法: dev lint <项目名>\n")) return end
    local r = DEV.lint(name)
    DEV.printLines(DEV.lintLines(r))
  elseif sub == "hint" or sub == "hints" or sub == "tips" then
    DEV.printLines(DEV.hints(rest))
  elseif sub == "snip" or sub == "snippet" or sub == "snippets" then
    local id = rest:match("^%s*(%S*)")
    if not id or id == "" then DEV.printLines(DEV.hints("")) return end
    local s = DEV.findSnippet(id)
    if not s then W(TR("snippet not found: ", "未找到片段: ") .. id .. "\n") return end
    W("-- snippet: " .. s.id .. " (" .. s.title .. " | " .. s.title_zh .. ")\n")
    W(s.code .. "\n")
  elseif sub == "pack" or sub == "package" then
    local name = rest:match("^%s*(%S*)")
    if not name or name == "" then name = DEV.currentProject() end
    if not name then W(TR("usage: dev pack <name>\n", "用法: dev pack <项目名>\n")) return end
    W(TR("packaging ", "正在打包 ") .. name .. "...\n")
    local ok, msg, info = DEV.pack(name)
    W(tostring(msg) .. "\n")
    if info then
      if info.lint then DEV.printLines(DEV.lintLines(info.lint)) end
      if info.tests then DEV.printLines(DEV.testLines(info.tests, false)) end
      if ok then
        W(TR("files: ", "产物: ") .. info.dir .. "/\n")
        W("  " .. name .. ".lua, index_entry.lua, README_row.md, manifest.lua\n")
      end
    end
  elseif sub == "publish" or sub == "submit" then
    local name, notes = rest:match("^%s*(%S*)%s*(.*)$")
    if not name or name == "" then name = DEV.currentProject() end
    if not name then W(TR("usage: dev publish <name> [changelog]\n", "用法: dev publish <项目名> [更新说明]\n")) return end
    W(TR("lint + test + upload to review server...\n", "检查 + 测试 + 上传到审核服务器...\n"))
    local ok, msg, info, id = DEV.publish(name, { changelog = notes or "" })
    W(tostring(msg) .. "\n")
    if ok and id then
      W(TR("review status: ", "审核状态: ") .. "dev status " .. id .. "\n")
      W(TR("after approval: ", "审核通过后: ") .. "pkg source add " .. DEV.REPO_URL .. "\n")
    end
  elseif sub == "status" then
    local id = rest:match("^%s*(%S*)")
    if not id or id == "" then W("dev status <id>\n") return end
    local st, msg = DEV.status(id)
    if not st then W("err: " .. tostring(msg) .. "\n")
    else W(tostring(id) .. " -> " .. tostring(st) .. (msg and msg ~= "" and (" (" .. msg .. ")") or "") .. "\n") end
  elseif sub == "submissions" or sub == "subs" then
    local list = DEV.submissions()
    if #list == 0 then W(TR("no local submissions\n", "暂无本地提交记录\n")) return end
    for _, s in ipairs(list) do W(string.format("%s  %s %s  %s\n", s.id, s.name, s.ver, s.status)) end
  elseif sub == "config" then
    local k, v = rest:match("^%s*(%S*)%s*(.*)$")
    if k and v and v ~= "" then
      DEV.setConfig(k, trim(v)); W(k .. "=" .. trim(v) .. "\n")
    elseif k and (k == "api" or k == "current") then
      W(k .. "=" .. tostring(DEV.getConfig(k) or "") .. "\n")
    else
      local cfg = DEV.loadConfig()
      W("api=" .. tostring(cfg.api or DEV.API_DEFAULT) .. "\n")
      W("current=" .. tostring(cfg.current or "") .. "\n")
      W("root=" .. DEV.ROOT .. "\n")
    end
  elseif sub == "repo" then
    W(TR("Reviewed package source:\n", "审核通过的应用源:\n"))
    W("  pkg source add " .. DEV.REPO_URL .. "\n")
    W(TR("Review portal:\n", "审核门户:\n"))
    W("  " .. DEV.apiBase() .. "\n")
  else
    W("dev: unknown subcommand '" .. sub .. "'\n")
    DEV.printLines(DEV.helpLines())
  end
end

-- ============================================================
-- built-in editor (with context hints + F8 snippet picker)
-- ============================================================
function DEV.editProject(name, file)
  local dir = DEV.PROJECTS .. "/" .. name
  if not DEV.isDir(dir) then W(TR("project not found: ", "项目不存在: ") .. tostring(name) .. "\n") return false end
  local realG = fd("gpu")
  if not realG then W("nmg\n") return false end
  local W0, H0 = realG.getResolution()
  local g = (UI and UI.canvas and UI.canvas()) or realG
  local files = { "app.lua", "tests.lua", "meta.lua" }
  local curFile = file or "app.lua"
  if not DEV.readFile(dir .. "/" .. curFile) then curFile = "app.lua" end
  local lines, dirty, msg = {}, false, ""
  local comp, edDrawComp = nil, nil
  local cy, cx, top, hoff = 1, 1, 1, 0
  local KEYALT = {
    [0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
    [0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
    [0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
    [0x15]=121,[0x2C]=122,[0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,
    [0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,[0x39]=32,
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
  local function cutw(s, n)
    s = tostring(s or "")
    local out, w = {}, 0
    local i = 1
    while i <= #s do
      local b = s:byte(i)
      local len = 1
      if b >= 0xF0 then len = 4 elseif b >= 0xE0 then len = 3 elseif b >= 0xC0 then len = 2 end
      local ch = s:sub(i, i + len - 1)
      local cw = u8width(ch)
      if w + cw > n then break end
      w = w + cw
      out[#out + 1] = ch
      i = i + len
    end
    if STRW then
      local sw = STRW(table.concat(out))
      if sw < n then out[#out + 1] = string.rep(" ", n - sw) end
    end
    return table.concat(out)
  end
  local function loadFile(f)
    curFile = f
    lines = splitLines(DEV.readFile(dir .. "/" .. f) or "")
    if #lines == 0 then lines = { "" } end
    cy, cx, top, hoff, dirty, msg = 1, 1, 1, 0, false, ""
  end
  loadFile(curFile)
  local function rows() return math.max(1, H0 - 4) end
  local function curLine() return lines[cy] or "" end
  local function scroll()
    local r = rows()
    if cy < top then top = cy end
    if cy > top + r - 1 then top = cy - r + 1 end
    if top < 1 then top = 1 end
    local l = curLine()
    local cw = math.max(1, W0 - 5)
    while hoff < cx - 1 and strw(u8sub(l, hoff + 1, cx - 1)) + 1 > cw do hoff = hoff + 1 end
    if cx <= hoff then hoff = cx - 1 end
    if hoff < 0 then hoff = 0 end
  end
  local function draw()
    local mono = UI and UI.mono and UI.mono() or false
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
    g.fill(1, 1, W0, H0, " ")
    local head = " DevKit edit: " .. name .. "/" .. curFile .. (dirty and " *" or "")
    if g.setBackground then g.setBackground(0xFFFFFF) end
    if g.setForeground then g.setForeground(0) end
    g.set(1, 1, cutw(head, W0))
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
    local r = rows()
    for i = 0, r - 1 do
      local n = top + i
      if n > #lines then break end
      local l = lines[n] or ""
      local num = string.format("%3d ", n)
      if g.setForeground and not mono then g.setForeground(0x5C7FA8) end
      g.set(1, i + 2, num)
      if g.setForeground then g.setForeground(0xEAF2FF) end
      local txt = cutw(u8sub(l, hoff + 1), math.max(1, W0 - 5))
      if txt ~= "" then g.set(6, i + 2, txt) end
    end
    local sy = cy - top + 2
    if sy >= 2 and sy <= r + 1 then
      local sx = 6 + strw(u8sub(curLine(), hoff + 1, cx - 1))
      if sx >= 6 and sx <= W0 then
        local ch = u8sub(curLine(), cx, cx)
        if ch == "" then ch = " " end
        if g.setBackground then g.setBackground(0xFFFFFF) end
        if g.setForeground then g.setForeground(0) end
        g.set(sx, sy, ch)
        if g.setBackground then g.setBackground(0) end
        if g.setForeground then g.setForeground(0xFFFFFF) end
      end
    end
    if g.setForeground and not mono then g.setForeground(0x9CDCFE) end
    g.set(1, H0 - 2, cutw(" " .. DEV.contextHint(curLine()), W0))
    if g.setForeground and not mono then g.setForeground(0xFFD166) end
    g.set(1, H0 - 1, cutw(" " .. (msg ~= "" and msg or (TR("lines: ", "行数: ") .. #lines .. "   " .. TR("press F1 for help, F8 inserts snippet", "按 F1 查看帮助，F8 插入代码片段"))), W0))
    if g.setForeground then g.setForeground(0xFFFFFF) end
    if g.setBackground then g.setBackground(0xFFFFFF) end
    if g.setForeground then g.setForeground(0) end
    g.set(1, H0, cutw(TR(" F1 help  F5 save  F6 file  F8 snippet  Tab complete  F9 back", " F1 帮助  F5 保存  F6 文件  F8 片段  Tab 补齐  F9 返回"), W0))
    if edDrawComp then edDrawComp() end
    if g.flush then g.flush() end
  end
  local function save(silent)
    local data = table.concat(lines, "\n") .. "\n"
    if DEV.writeFile(dir .. "/" .. curFile, data) then
      dirty = false
      if not silent then msg = TR("saved ", "已保存 ") .. curFile .. " (" .. #data .. " B)" end
      return true
    else
      msg = TR("save failed: ", "保存失败: ") .. dir .. "/" .. curFile
      return false
    end
  end
  local function insertAtCursor(text)
    local l = curLine()
    local b = u8byteIndex(l, cx)
    lines[cy] = l:sub(1, b - 1) .. text .. l:sub(b)
    cx = cx + u8len(text)
    dirty = true
  end
  local function insertSnippet(s)
    if not s then return end
    local sl = splitLines(s.code)
    local l = curLine()
    local b = u8byteIndex(l, cx)
    local left, tail = l:sub(1, b - 1), l:sub(b)
    lines[cy] = left .. (sl[1] or "")
    if #sl > 1 then
      for i = 2, #sl do
        table.insert(lines, cy + i - 1, sl[i])
      end
      local lastIdx = cy + #sl - 1
      lines[lastIdx] = (lines[lastIdx] or "") .. tail
      cy = lastIdx
      cx = u8len(sl[#sl] or "") + 1 + u8len(tail)
    else
      lines[cy] = lines[cy] .. tail
      cx = cx + u8len(sl[1] or "")
    end
    dirty = true
    msg = TR("inserted snippet: ", "已插入片段: ") .. s.id
  end
  -- ---------- Tab completion (keywords / MiniOS API / document words) ----------
  local ED_KEYWORDS = { "local", "function", "end", "if", "then", "else", "elseif", "for", "in", "do", "while", "repeat", "until", "return", "break", "nil", "true", "false", "and", "or", "not" }
  local ED_APIS = {
    "D.", "W(", "L()", "R(", "V(", "A(", "fd(\"gpu\")", "fd(\"internet\")",
    "UI.screen", "UI.canvas", "UI.clear", "UI.invalidate", "UI.mono", "UI.highColor", "UI.colorDepth", "UI.maxColorDepth", "UI.tr", "UI.ask", "UI.line", "UI.pause",
    "computer.pullSignal", "computer.uptime", "computer.beep", "computer.address", "computer.totalMemory", "computer.freeMemory", "computer.getArchitecture",
    "fs.isDirectory", "fs.makeDirectory", "fs.list", "fs.exists", "fs.open", "fs.read", "fs.write", "fs.close",
    "component.list", "component.proxy", "component.invoke",
    "T.test", "T.eq", "T.ok", "T.truthy", "T.falsy", "T.neq", "T.near", "T.contains", "T.match", "T.input", "T.key", "T.output", "T.clearOutput", "T.error", "T.fail",
    "TR(", "LANG", "unicode.len", "unicode.sub", "unicode.char",
  }
  local function edDocWords()
    local set, out = {}, {}
    for _, l in ipairs(lines) do
      for w in tostring(l):gmatch("[%a_][%w_]*") do
        if #w >= 2 and not set[w] then set[w] = true; out[#out + 1] = w end
      end
    end
    table.sort(out)
    return out
  end
  local function edTokenRange()
    local l = curLine()
    local start = cx
    while start > 1 do
      local ch = u8sub(l, start - 1, start - 1)
      if ch ~= "" and ch:match("[%w_%.]") then start = start - 1 else break end
    end
    return start, u8sub(l, start, cx - 1)
  end
  local function edCandidates(token)
    local out, seen = {}, {}
    local function add(t, kind)
      if t and t ~= token and not seen[t] and t:sub(1, #token) == token then
        seen[t] = true
        out[#out + 1] = { t = t, kind = kind }
      end
    end
    if token == "" then return out end
    if token:find(".", 1, true) then
      for _, a in ipairs(ED_APIS) do add(a, "API") end
      if token:sub(1, 2) == "D." then
        local m = DEV.loadMeta(name)
        add("D." .. trim((m and m.cmd) or name), "API")
      end
    else
      for _, k in ipairs(ED_KEYWORDS) do add(k, "kw") end
      for _, w in ipairs(edDocWords()) do add(w, "word") end
      for _, a in ipairs(ED_APIS) do if not a:find(".", 1, true) then add(a, "API") end end
    end
    local order = { kw = 1, API = 2, word = 3 }
    table.sort(out, function(x, y)
      local ox, oy = order[x.kind] or 9, order[y.kind] or 9
      if ox ~= oy then return ox < oy end
      return x.t < y.t
    end)
    if #out > 24 then
      local t = {}
      for i = 1, 24 do t[i] = out[i] end
      out = t
    end
    return out
  end
  local function edApply(text)
    local l = curLine()
    lines[cy] = u8sub(l, 1, comp.startCx - 1) .. text .. u8sub(l, comp.endCx)
    cx = comp.startCx + u8len(text)
    comp.endCx = cx
    dirty = true
  end
  local function edTabComplete()
    if comp and comp.line == cy then
      if #comp.cands > 1 then
        comp.idx = comp.idx % #comp.cands + 1
        local t = comp.cands[comp.idx].t
        edApply(t)
        msg = TR("complete ", "补齐 ") .. comp.idx .. "/" .. #comp.cands .. ": " .. t .. TR("  (Tab: next, type: accept)", "  (Tab 切换，继续输入确认)")
        return
      end
      comp = nil
      insertAtCursor("  ")
      return
    end
    local startCx, token = edTokenRange()
    local cands = edCandidates(token)
    if #cands == 0 then
      comp = nil
      insertAtCursor("  ")
      return
    end
    if #cands == 1 then
      local l = curLine()
      local t = cands[1].t
      lines[cy] = u8sub(l, 1, startCx - 1) .. t .. u8sub(l, cx)
      cx = startCx + u8len(t)
      dirty = true
      comp = nil
      msg = TR("completed: ", "已补齐: ") .. t
      return
    end
    comp = { line = cy, startCx = startCx, endCx = cx, cands = cands, idx = 1 }
    edApply(cands[1].t)
    msg = TR("complete 1/", "补齐 1/") .. #cands .. ": " .. cands[1].t .. TR("  (Tab: next, type: accept)", "  (Tab 切换，继续输入确认)")
  end
  edDrawComp = function()
    if not comp or comp.line ~= cy then return end
    local mono = UI and UI.mono and UI.mono() or false
    local n = math.min(#comp.cands, 8)
    local w = 14
    local title = TR(" Tab complete ", " Tab 补齐 ") .. comp.idx .. "/" .. #comp.cands
    if strw(title) > w then w = strw(title) end
    for i = 1, n do
      local sw = strw(comp.cands[i].t) + 3
      if sw > w then w = sw end
    end
    if w > W0 then w = W0 end
    local first = comp.idx - 1
    if first + n > #comp.cands then first = math.max(0, #comp.cands - n) end
    local y0 = (H0 - 3) - (n + 1) + 1
    if y0 < 2 then y0 = 2 end
    if g.setBackground then g.setBackground(mono and 0xFFFFFF or 0xFFD166) end
    if g.setForeground then g.setForeground(0) end
    g.set(1, y0, cutw(title .. string.rep(" ", w), w))
    for i = 1, n do
      local ci = first + i
      if ci > #comp.cands then break end
      local sel = (ci == comp.idx)
      if sel then
        if g.setBackground then g.setBackground(mono and 0xFFFFFF or 0x5C9CFF) end
        if g.setForeground then g.setForeground(mono and 0 or 0xFFFFFF) end
      else
        if g.setBackground then g.setBackground(0x0B1220) end
        if g.setForeground then g.setForeground(0xEAF2FF) end
      end
      local s = (sel and "> " or "  ") .. comp.cands[ci].t
      g.set(1, y0 + i, cutw(s .. string.rep(" ", w), w))
    end
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
  end
  local function showHelp()
    local ls = {
      TR("DevKit editor keys:", "DevKit 编辑器按键:"),
      "  arrows / Home / End / PgUp / PgDn  " .. TR("move cursor", "移动光标"),
      "  Enter: newline   Backspace/Delete: delete char",
      "  Tab: complete keyword / MiniOS API / word (repeat Tab cycles); no match inserts 2 spaces",
      "  F5: save   F6: next file (app/tests/meta)   F9/Esc: save and return (use F9 if Esc closes screen)",
      "  F1: this help",
      "  F8: snippet picker - inserts template at current cursor",
      "  " .. TR("Context hints appear above the status bar while typing.", "输入时状态栏上方会显示当前行的上下文编写提示。"),
      "",
      TR("Snippets:", "代码片段:"),
    }
    for _, s in ipairs(DEV.snippets) do ls[#ls + 1] = "  " .. s.id .. "  " .. s.title .. " | " .. s.title_zh end
    local mono = UI and UI.mono and UI.mono() or false
    g.fill(1, 1, W0, H0, " ")
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(mono and 0xFFFFFF or 0xEAF2FF) end
    for i = 1, math.min(#ls, H0 - 1) do g.set(1, i, cutw(ls[i], W0)) end
    if g.setBackground then g.setBackground(0xFFFFFF) end
    if g.setForeground then g.setForeground(0) end
    g.set(1, H0, cutw(TR(" Press any key to close help", " 按任意键关闭帮助"), W0))
    if g.flush then g.flush() end
    pk()
  end
  local function pickSnippet()
    local sel = 1
    while true do
      local ls = { TR("Insert snippet (Enter insert, Up/Down select, Esc/F9 cancel):", "选择要插入的代码片段（Enter 插入，上下选择，Esc/F9 取消）:"), string.rep("-", math.min(W0, 60)) }
      for i, s in ipairs(DEV.snippets) do
        ls[#ls + 1] = (i == sel and " > " or "   ") .. s.id .. " — " .. s.title .. " | " .. s.title_zh
      end
      local mono = UI and UI.mono and UI.mono() or false
      g.fill(1, 1, W0, H0, " ")
      if g.setBackground then g.setBackground(0) end
      if g.setForeground then g.setForeground(mono and 0xFFFFFF or 0xEAF2FF) end
      for i = 1, math.min(#ls, H0 - 2) do g.set(1, i, cutw(ls[i], W0)) end
      local code = splitLines(DEV.snippets[sel].code)
      local start = H0 - 5
      if g.setForeground and not mono then g.setForeground(0x9CDCFE) end
      for i = 0, 3 do
        local ln = start + i
        if code[i + 1] and ln <= H0 - 1 then g.set(1, ln, cutw("  | " .. code[i + 1], W0)) end
      end
      if g.setBackground then g.setBackground(0xFFFFFF) end
      if g.setForeground then g.setForeground(0) end
      g.set(1, H0, cutw(TR(" Up/Down select   Enter insert   Esc/F9 cancel", " 上/下选择   Enter 插入   Esc/F9 取消"), W0))
      if g.flush then g.flush() end
      local c, k = pk()
      if c == 27 or k == 1 or k == 67 then return end
      if k == 200 or c == 119 then sel = math.max(1, sel - 1) end
      if k == 208 or c == 115 then sel = math.min(#DEV.snippets, sel + 1) end
      if k == 28 or k == 156 or c == 13 or c == 28 then
        insertSnippet(DEV.snippets[sel])
        return
      end
    end
  end
  while true do
    scroll()
    draw()
    local c, k = pk()
    local ch = chof(c)
    local isTab = (k == 15 or c == 9)
    if not isTab then comp = nil end
    if k == 59 then
      showHelp()
    elseif k == 63 or k == 19 then
      save(false)
    elseif k == 64 then
      save(true)
      local idx = 1
      for i, f in ipairs(files) do if f == curFile then idx = i end end
      idx = idx % #files + 1
      loadFile(files[idx])
      msg = TR("opened ", "已打开 ") .. curFile
    elseif k == 66 then
      pickSnippet()
    elseif k == 67 or k == 1 or c == 1 or c == 27 then
      if dirty then save(true) end
      break
    elseif k == 200 or c == 200 then
      if cy > 1 then cy = cy - 1; cx = math.min(cx, u8len(curLine()) + 1) end
    elseif k == 208 or c == 208 then
      if cy < #lines then cy = cy + 1; cx = math.min(cx, u8len(curLine()) + 1) end
    elseif k == 203 or c == 203 then
      if cx > 1 then cx = cx - 1 elseif cy > 1 then cy = cy - 1; cx = u8len(curLine()) + 1 end
    elseif k == 205 or c == 205 then
      if cx <= u8len(curLine()) then cx = cx + 1 elseif cy < #lines then cy = cy + 1; cx = 1 end
    elseif k == 199 then cx = 1
    elseif k == 207 then cx = u8len(curLine()) + 1
    elseif k == 201 then cy = math.max(1, cy - rows()); cx = math.min(cx, u8len(curLine()) + 1)
    elseif k == 209 then cy = math.min(#lines, cy + rows()); cx = math.min(cx, u8len(curLine()) + 1)
    elseif k == 14 or c == 8 or c == 127 or c == 14 then
      if cx > 1 then
        local l = curLine()
        local a = u8byteIndex(l, cx - 1)
        local b = u8byteIndex(l, cx)
        lines[cy] = l:sub(1, a - 1) .. l:sub(b)
        cx = cx - 1
        dirty = true
      elseif cy > 1 then
        local prev = lines[cy - 1] or ""
        local cur = curLine()
        cx = u8len(prev) + 1
        lines[cy - 1] = prev .. cur
        table.remove(lines, cy)
        cy = cy - 1
        dirty = true
      end
    elseif k == 211 then
      local l = curLine()
      local n = u8len(l)
      if cx <= n then
        local a = u8byteIndex(l, cx)
        local b = u8byteIndex(l, cx + 1)
        lines[cy] = l:sub(1, a - 1) .. l:sub(b)
        dirty = true
      elseif cy < #lines then
        lines[cy] = l .. (lines[cy + 1] or "")
        table.remove(lines, cy + 1)
        dirty = true
      end
    elseif k == 28 or k == 156 or c == 13 or c == 28 then
      local l = curLine()
      local b = u8byteIndex(l, cx)
      local left, right = l:sub(1, b - 1), l:sub(b)
      lines[cy] = left
      table.insert(lines, cy + 1, right)
      cy = cy + 1
      cx = 1
      dirty = true
    elseif isTab then
      edTabComplete()
    elseif isInputChar(c) then
      insertAtCursor(u8char(c))
    end
  end
  if UI and UI.clear then UI.clear() else L() end
  W(TR("closed editor: ", "已关闭编辑器: ") .. name .. "/" .. curFile .. "\n")
  return true
end

-- ============================================================
-- full-screen workbench
-- ============================================================
function DEV.workbench()
  local g = fd("gpu")
  if not g then DEV.printLines(DEV.helpLines()) return end
  local W0, H0 = g.getResolution()
  local mono = UI and UI.mono and UI.mono() or false
  local function pk(t)
    local ev, _, c, k = computer.pullSignal(t)
    while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
    if (not c or c == 0) and k then
      local KEYALT = { [0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
        [0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
        [0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
        [0x15]=121,[0x2C]=122,[0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,
        [0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,[0x39]=32 }
      c = KEYALT[k] or c
    end
    return c, k
  end
  local function chof(c)
    if c and c >= 32 and c < 127 then return string.char(c):lower() end
    return ""
  end
  local function cutw(s, n)
    s = tostring(s or "")
    if CUTW then return CUTW(s, n) end
    if #s > n then return s:sub(1, n) end
    return s
  end
  local function promptLine(label, initial)
    initial = tostring(initial or "")
    local txt = initial
    local KEYALT = { [0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
      [0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
      [0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
      [0x15]=121,[0x2C]=122,[0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,
      [0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,[0x39]=32 }
    while true do
      if g.setBackground then g.setBackground(0xFFFFFF) end
      if g.setForeground then g.setForeground(0) end
      g.set(1, H0, cutw(" " .. label .. txt .. TR("  [Enter=OK F9=Cancel]", "  [回车=确定 F9=取消]"), W0))
      if g.flush then g.flush() end
      local ev, _, c, k = computer.pullSignal()
      if ev == "key_down" then
        if (not c or c == 0) and k then c = KEYALT[k] or c end
        if k == 28 or k == 156 or c == 13 or c == 28 then return txt end
        if k == 67 or k == 68 or k == 1 or c == 1 or c == 27 then return nil end
        if k == 14 or c == 8 or c == 127 then
          local n = u8len(txt)
          txt = u8sub(txt, 1, n - 1)
        elseif isInputChar(c) then
          txt = txt .. u8char(c)
        end
      end
    end
  end
  local mode = "menu"
  local sel = 0
  local resultLines, resultTitle, resultTop, resultBackMode = {}, "", 1, "menu"
  local pickMode = "menu"
  local project = DEV.currentProject()
  local function reloadProject()
    project = DEV.currentProject()
    sel = 0
  end
  local function showResult(title, lines, backMode)
    resultTitle = title
    resultLines = lines or {}
    resultTop = 1
    resultBackMode = backMode or "menu"
    mode = "result"
  end
  local function menuActions()
    local cur = project or "-"
    return {
      { key = "e", label = TR("Edit code (built-in editor + hints + F8 snippets)", "编辑代码（内置编辑器 + 提示 + F8 片段）"), run = function()
          if not project then return showResult(TR("No project", "没有项目"), { TR("Create a project first (n).", "请先创建项目（n）。") }) end
          local ok = DEV.editProject(project, "app.lua")
          reloadProject()
          if ok then return showResult(TR("Editor closed", "编辑器已关闭"), { TR("Project: ", "项目: ") .. project, TR("Run tests (t), lint (l), then pack (p) / publish (u).", "然后可运行测试 (t)、检查 (l)，再打包 (p) / 发布 (u)。") }) end
        end },
      { key = "t", label = TR("Run tests (sandbox tests.lua)", "运行测试（沙箱运行 tests.lua）"), run = function()
          if not project then return end
          local r = DEV.test(project)
          showResult(TR("Test results: ", "测试结果: ") .. project, DEV.testLines(r, true))
        end },
      { key = "l", label = TR("Code check (static lint)", "代码检查（静态 lint）"), run = function()
          if not project then return end
          local r = DEV.lint(project)
          showResult(TR("Lint results: ", "检查结果: ") .. project, DEV.lintLines(r))
        end },
      { key = "h", label = TR("Coding hints / snippet reference", "编写提示 / 代码片段速查"), run = function()
          showResult(TR("Coding hints & snippets", "编写提示与代码片段"), DEV.hints(""))
        end },
      { key = "p", label = TR("Package (lint + tests + /dev/dist)", "打包（检查 + 测试 + 生成 /dev/dist）"), run = function()
          if not project then return end
          local ok, msg, info = DEV.pack(project)
          local ls = { tostring(msg) }
          if info and info.lint then for _, l in ipairs(DEV.lintLines(info.lint)) do ls[#ls + 1] = l end end
          if info and info.tests then for _, l in ipairs(DEV.testLines(info.tests, false)) do ls[#ls + 1] = l end end
          if ok and info then
            ls[#ls + 1] = ""
            ls[#ls + 1] = TR("dist dir: ", "打包目录: ") .. info.dir
            ls[#ls + 1] = "  " .. project .. ".lua, index_entry.lua, README_row.md, manifest.lua"
          end
          showResult(TR("Package: ", "打包: ") .. project, ls)
        end },
      { key = "u", label = TR("Publish for review", "发布到审核仓库"), run = function()
          if not project then return end
          local note = promptLine(TR("Changelog / note (Enter to publish): ", "更新说明/备注（回车提交）: "), "")
          if note == nil then return end
          if UI and UI.invalidate then UI.invalidate() end
          local ok, msg, info, id = DEV.publish(project, { changelog = note or "" })
          local ls = { tostring(msg) }
          if ok and id then
            ls[#ls + 1] = ""
            ls[#ls + 1] = TR("Submission ID: ", "提交编号: ") .. id
            ls[#ls + 1] = TR("Check: dev status ", "查询: dev status ") .. id
            ls[#ls + 1] = TR("After approval: ", "审核通过后: ") .. "pkg source add " .. DEV.REPO_URL
          end
          showResult(TR("Publish: ", "发布: ") .. project, ls)
        end },
      { key = "s", label = TR("Submission review status", "查看提交审核状态"), run = function()
          local last = DEV.submissions()
          local def = last[#last] and last[#last].id or ""
          local id = promptLine(TR("Submission ID (Enter for default): ", "提交编号（回车默认）: "), def)
          if id == nil then return end
          if UI and UI.invalidate then UI.invalidate() end
          id = trim(id)
          if id == "" then showResult(TR("Status", "审核状态"), { TR("No submission id.", "没有提交编号。") }) return end
          local st, smsg = DEV.status(id)
          local ls = { id .. " -> " .. tostring(st or "?"):upper() .. (smsg and smsg ~= "" and (" (" .. smsg .. ")") or "") }
          if st == "APPROVED" then ls[#ls + 1] = TR("Install via: ", "可通过以下方式安装: ") .. "pkg source add " .. DEV.REPO_URL end
          showResult(TR("Review status", "审核状态"), ls)
        end },
      { key = "c", label = TR("Switch / new project", "切换 / 新建项目"), run = function()
          pickMode = "picker"
          mode = "picker"
        end },
      { key = "i", label = TR("Import installed/repo package as project", "导入已安装/仓库应用为项目"), run = function()
          local nm = promptLine(TR("Package name to import: ", "要导入的包名: "), "")
          if nm == nil then return end
          nm = trim(nm)
          if nm == "" then return end
          if UI and UI.invalidate then UI.invalidate() end
          local ok, res = DEV.importPackage(nm)
          if ok then
            project = nm
            showResult(TR("Imported: ", "已导入: ") .. nm, {
              TR("Project: ", "项目: ") .. DEV.PROJECTS .. "/" .. nm,
              TR("Version: ", "版本: ") .. tostring(res.ver),
              TR("Next: edit (e), test (t), lint (l), pack (p).", "下一步: 编辑 (e)、测试 (t)、检查 (l)、打包 (p)。"),
            })
          else
            showResult(TR("Import failed", "导入失败"), { tostring(res) })
          end
        end },
      { key = "b", label = TR("Bump project version (patch/minor/major/x.y.z)", "升级项目版本 (patch/minor/major/x.y.z)"), run = function()
          if not project then return showResult(TR("No project", "没有项目"), { TR("Select or create a project first.", "请先选择或创建项目。") }) end
          local part = promptLine(TR("Version part (Enter=patch): ", "版本部分（回车=patch）: "), "")
          if part == nil then return end
          part = trim(part)
          if part == "" then part = "patch" end
          if UI and UI.invalidate then UI.invalidate() end
          local ok, res = DEV.bumpVersion(project, part)
          if ok then
            reloadProject()
            showResult(TR("Version bumped: ", "版本已升级: ") .. project, {
              TR("New version: ", "新版本: ") .. tostring(res.ver),
              TR("Update changelog when publishing.", "发布时记得填写更新说明。"),
            })
          else
            showResult(TR("Bump failed", "升级失败"), { tostring(res) })
          end
        end },
      { key = "r", label = TR("Reviewed package source / portal info", "审核应用源 / 门户信息"), run = function()
          showResult(TR("Reviewed repository", "审核应用源"), {
            TR("Review portal: ", "审核门户: ") .. DEV.apiBase(),
            "",
            TR("Use in MiniOS:", "在 MiniOS 中使用:"),
            "  pkg source add " .. DEV.REPO_URL,
            "  pkg install <name>",
            "",
            TR("Local workspace: ", "本地工作区: ") .. DEV.PROJECTS,
          })
        end },
      { key = "?", label = TR("Help", "帮助"), run = function() showResult("DevKit help", DEV.helpLines()) end },
      { key = "q", label = TR("Quit workbench", "退出开发工作台"), run = function() mode = "quit" end },
    }
  end
  local function drawMenuLine(lines, s) lines[#lines + 1] = cutw(s, W0) end
  while mode ~= "quit" do
    local lines = {}
    if mode == "menu" then
      local m = project and DEV.loadMeta(project) or nil
      drawMenuLine(lines, " MINIOS DEVKIT " .. DEV.VERSION .. "  //  " .. (project and (project .. " v" .. tostring(m.ver or "?")) or TR("no project", "未选择项目")))
      drawMenuLine(lines, string.rep("-", math.min(W0, 72)))
      if project and m then
        drawMenuLine(lines, " " .. TR("Path: ", "路径: ") .. DEV.PROJECTS .. "/" .. project)
        drawMenuLine(lines, " " .. TR("Desc: ", "描述: ") .. tostring(m.desc or ""))
        drawMenuLine(lines, " " .. TR("Deps: ", "依赖: ") .. ((m.deps and #m.deps > 0) and table.concat(m.deps, ", ") or "-") .. "   " .. TR("Author: ", "作者: ") .. (m.author ~= "" and m.author or "-"))
        local fs_list = DEV.projectFiles(project)
        local names = {}
        for _, f in ipairs(fs_list) do names[#names + 1] = f.name end
        drawMenuLine(lines, " " .. TR("Files: ", "文件: ") .. table.concat(names, " "))
      else
        drawMenuLine(lines, " " .. TR("No project selected. Press c to create/select one.", "未选择项目。按 c 新建/选择项目。"))
      end
      drawMenuLine(lines, "")
      local actions = menuActions()
      if sel < 1 or sel > #actions then sel = 1 end
      local maxRows = math.max(1, H0 - 6 - #lines)
      local first = 1
      if sel > maxRows then first = sel - maxRows + 1 end
      for i = first, math.min(#actions, first + maxRows - 1) do
        local a = actions[i]
        drawMenuLine(lines, (i == sel and " > " or "   ") .. a.key .. "  " .. a.label)
      end
    elseif mode == "picker" then
      drawMenuLine(lines, " " .. TR("SELECT PROJECT", "选择项目"))
      drawMenuLine(lines, string.rep("-", math.min(W0, 60)))
      local list = DEV.listProjects()
      pickMode = pickMode or "picker"
      local pick = 1
      -- picker selection uses sel as index; keep 1-based
      sel = math.max(1, math.min(#list + 1, sel == 0 and 1 or sel))
      for i, p in ipairs(list) do
        drawMenuLine(lines, (i == sel and " > " or "   ") .. p.name .. " v" .. tostring(p.meta.ver or "?") .. "  " .. tostring(p.meta.desc or ""))
      end
      drawMenuLine(lines, (sel == #list + 1 and " > " or "   ") .. "+ " .. TR("New project", "新建项目"))
      drawMenuLine(lines, "")
      drawMenuLine(lines, " " .. TR("Up/Down select  Enter open  n new  Esc/F9 back", "上/下选择  Enter 打开  n 新建  Esc/F9 返回"))
    elseif mode == "result" then
      drawMenuLine(lines, " " .. resultTitle)
      drawMenuLine(lines, string.rep("-", math.min(W0, 72)))
      local r = math.max(1, H0 - 3)
      if resultTop < 1 then resultTop = 1 end
      if resultTop > math.max(1, #resultLines - r + 1) then resultTop = math.max(1, #resultLines - r + 1) end
      for i = 0, r - 1 do
        local l = resultLines[resultTop + i]
        if not l then break end
        drawMenuLine(lines, " " .. l)
      end
    end
    if #lines > H0 then
      while #lines > H0 do table.remove(lines) end
    end
    if mode == "result" then
      lines[H0] = cutw(TR(" Up/Down/PgUp/PgDn scroll   Esc/F9/q back", " 上/下/PgUp/PgDn 滚动   Esc/F9/q 返回"), W0)
    elseif mode == "menu" or mode == "picker" then
      lines[H0] = cutw(TR(" Up/Down select  Enter run  letter = shortcut  q quit", " 上/下选择  Enter 执行  字母=快捷键  q 退出"), W0)
    end
    if UI and UI.screen then
      local scr = UI.screen()
      scr(lines)
    else
      if g.setBackground then g.setBackground(0) end
      if g.setForeground then g.setForeground(0xFFFFFF) end
      g.fill(1, 1, W0, H0, " ")
      for i = 1, math.min(#lines, H0) do if lines[i] and lines[i] ~= "" then g.set(1, i, lines[i]) end end
      if g.flush then g.flush() end
    end
    local c, k = pk(0.05)
    local ch = chof(c)
    local actions = menuActions()
    if mode == "menu" then
      if k == 200 or ch == "w" then sel = math.max(1, sel - 1)
      elseif k == 208 then sel = math.min(#actions, sel + 1)
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        if actions[sel] then actions[sel].run() end
      elseif ch ~= "" then
        local hit = nil
        for _, a in ipairs(actions) do if a.key == ch then hit = a end end
        if hit then
          if hit.key == "s" then hit.run()
          elseif hit.key == "c" then sel = 8; hit.run()
          else hit.run() end
        end
      end
    elseif mode == "result" then
      if k == 200 or ch == "w" then resultTop = math.max(1, resultTop - 1)
      elseif k == 208 or ch == "s" then resultTop = resultTop + 1
      elseif k == 201 then resultTop = math.max(1, resultTop - math.max(1, H0 - 6))
      elseif k == 209 or ch == " " then resultTop = resultTop + math.max(1, H0 - 6)
      elseif k == 67 or k == 1 or c == 1 or c == 27 or ch == "q" then mode = resultBackMode or "menu" end
    elseif mode == "picker" then
      local list = DEV.listProjects()
      if k == 200 or ch == "w" then sel = math.max(1, sel - 1)
      elseif k == 208 or ch == "s" then sel = math.min(#list + 1, sel + 1)
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        if sel <= #list then
          project = list[sel].name
          DEV.setConfig("current", project)
          mode = "menu"; sel = 1
        else
          -- new project
          local nm = promptLine(TR("New project name (lowercase): ", "新项目名称（小写字母）: "), "")
          if UI and UI.invalidate then UI.invalidate() end
          if nm and trim(nm) ~= "" then
            local ok, res = DEV.newProject(trim(nm), "command")
            if ok then project = trim(nm); mode = "menu"; sel = 1
            else showResult(TR("New project failed", "新建项目失败"), { tostring(res) }, "picker") end
          end
        end
      elseif ch == "n" then
        local nm = promptLine(TR("New project name (lowercase): ", "新项目名称（小写字母）: "), "")
        if UI and UI.invalidate then UI.invalidate() end
        if nm and trim(nm) ~= "" then
          local ok, res = DEV.newProject(trim(nm), "command")
          if ok then project = trim(nm); mode = "menu"; sel = 1
          else showResult(TR("New project failed", "新建项目失败"), { tostring(res) }, "picker") end
        end
      elseif k == 67 or k == 1 or c == 1 or c == 27 then
        mode = "menu"; sel = 1
      end
    end
  end
  if UI and UI.clear then UI.clear() else L() end
  W(TR("DevKit closed\n", "DevKit 已关闭\n"))
end

D.dev = function(a) return DEV.cli(a) end
D.devkit = D.dev
