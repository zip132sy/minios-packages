-- chat 1.21 - MiniOS social: refreshed layout with post/comment publish times, UTF-8/Chinese/Traditional Chinese input in posts/comments/chat, like/unlike hint toggles, centered loading spinner, low color depth/monochrome safe rendering (inverse spinner and input bar), auth fallback for cards without custom headers, feed, Markdown, comments/likes, friends, blacklist, groups, PM (adds: chat; deps: ui)
-- Server: Cloudflare Worker + D1 (default https://m.zip132sy.asia/chat)
-- Usage: chat                 interactive app (guest can view public posts)
--        chat register <account> <password> | login <account|uid> <password> | logout | whoami
--        chat feed [public|friends|all|mine] | post [public|friends] <text>
--        chat view <id> | like <id> | comment <id> <text> | delete <id>
--        chat users <q> | user <uid> | friends | addfriend <uid> | accept <uid>
--        chat reject <uid> | cancel <uid> | unfriend <uid>
--        chat blocks | block <uid> | unblock <uid>
--        chat groups | gnew <name> | ginfo <id> | gadd <id> <uid> | gremove <id> <uid>
--        chat gleave <id> | gmsgs <id> [after] | gsend <id> <text>
--        chat chats | pm <uid> <text> | msgs <uid> [after]
--        chat server [url] | help
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()
local DEFAULT_BASE = "https://m.zip132sy.asia/chat"
local forceH0 = false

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

-- ---------- tiny JSON ----------
local function utf8char(code)
  if code < 0x80 then return string.char(code) end
  if code < 0x800 then
    return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
  end
  if code < 0x10000 then
    return string.char(0xE0 + math.floor(code / 0x1000),
      0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
  end
  return string.char(0xF0 + math.floor(code / 0x40000),
    0x80 + math.floor(code / 0x1000) % 0x40,
    0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
end

local function jdec(s)
  local pos = 1
  local parse
  local function skip()
    local i = s:find("[^ \t\r\n]", pos)
    pos = i or (#s + 1)
  end
  local function parseString()
    pos = pos + 1
    local out = {}
    while pos <= #s do
      local c = s:sub(pos, pos)
      if c == '"' then
        pos = pos + 1
        return table.concat(out)
      elseif c == "\\" then
        local n = s:sub(pos + 1, pos + 1)
        if n == '"' or n == "\\" or n == "/" then out[#out + 1] = n pos = pos + 2
        elseif n == "b" then out[#out + 1] = "\b" pos = pos + 2
        elseif n == "f" then out[#out + 1] = "\f" pos = pos + 2
        elseif n == "n" then out[#out + 1] = "\n" pos = pos + 2
        elseif n == "r" then out[#out + 1] = "\r" pos = pos + 2
        elseif n == "t" then out[#out + 1] = "\t" pos = pos + 2
        elseif n == "u" then
          local code = tonumber(s:sub(pos + 2, pos + 5), 16)
          if not code then error("bad unicode") end
          pos = pos + 6
          if code >= 0xD800 and code <= 0xDBFF and s:sub(pos, pos + 1) == "\\u" then
            local c2 = tonumber(s:sub(pos + 2, pos + 5), 16)
            if c2 and c2 >= 0xDC00 and c2 <= 0xDFFF then
              code = 0x10000 + (code - 0xD800) * 0x400 + (c2 - 0xDC00)
              pos = pos + 6
            end
          end
          out[#out + 1] = utf8char(code)
        else
          error("bad escape")
        end
      else
        out[#out + 1] = c
        pos = pos + 1
      end
    end
    error("unterminated string")
  end
  parse = function()
    skip()
    local c = s:sub(pos, pos)
    if c == '"' then
      return parseString()
    elseif c == "{" then
      pos = pos + 1
      local obj = {}
      skip()
      if s:sub(pos, pos) == "}" then pos = pos + 1 return obj end
      while true do
        skip()
        if s:sub(pos, pos) ~= '"' then error("bad key") end
        local k = parseString()
        skip()
        if s:sub(pos, pos) ~= ":" then error("bad colon") end
        pos = pos + 1
        obj[k] = parse()
        skip()
        local d = s:sub(pos, pos)
        if d == "}" then pos = pos + 1 return obj
        elseif d == "," then pos = pos + 1
        else error("bad object") end
      end
    elseif c == "[" then
      pos = pos + 1
      local arr = {}
      local n = 0
      skip()
      if s:sub(pos, pos) == "]" then pos = pos + 1 return arr end
      while true do
        n = n + 1
        arr[n] = parse()
        skip()
        local d = s:sub(pos, pos)
        if d == "]" then pos = pos + 1 return arr
        elseif d == "," then pos = pos + 1
        else error("bad array") end
      end
    elseif s:sub(pos, pos + 3) == "true" then pos = pos + 4 return true
    elseif s:sub(pos, pos + 4) == "false" then pos = pos + 5 return false
    elseif s:sub(pos, pos + 3) == "null" then pos = pos + 4 return nil
    else
      local start = pos
      while pos <= #s and s:sub(pos, pos):match("[%-+%.eE0-9]") do pos = pos + 1 end
      local num = tonumber(s:sub(start, pos - 1))
      if not num then error("bad value") end
      return num
    end
  end
  return parse()
end

local function jesc(s)
  s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\b", "\\b"):gsub("\f", "\\f")
  s = s:gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
  s = s:gsub("[%z\1-\31]", function(c) return string.format("\\u%04x", c:byte()) end)
  return s
end

local function jenc(v)
  local t = type(v)
  if t == "nil" then return "null"
  elseif t == "boolean" then return v and "true" or "false"
  elseif t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "null" end
    return tostring(v)
  elseif t == "string" then return '"' .. jesc(v) .. '"'
  elseif t == "table" then
    local n, isArr = 0, true
    for k in pairs(v) do
      n = n + 1
      if type(k) ~= "number" or k < 1 or k ~= math.floor(k) then isArr = false break end
    end
    if n == 0 then return "{}" end
    if isArr then
      local mx = 0
      for k in pairs(v) do if k > mx then mx = k end end
      local out = {}
      for i = 1, mx do out[i] = jenc(v[i]) end
      return "[" .. table.concat(out, ",") .. "]"
    end
    local out = {}
    for k, val in pairs(v) do
      if type(k) == "string" then out[#out + 1] = '"' .. jesc(k) .. '":' .. jenc(val) end
    end
    return "{" .. table.concat(out, ",") .. "}"
  end
  return "null"
end

-- ---------- state and HTTP ----------
local ST = { base = DEFAULT_BASE, uid = nil, username = nil, token = nil }

local function trim(s) return (s or ""):match("^%s*(.-)%s*$") end

local function loadState()
  local sv = R("/chat.server")
  if sv then
    local u = trim(sv)
    if u ~= "" then ST.base = u:gsub("/+$", "") end
  end
  local ss = R("/chat.session")
  if ss then
    for line in ss:gmatch("[^\n]+") do
      local k, v = line:match("^([%w_]+)=(.*)$")
      if k == "uid" and v ~= "" then ST.uid = v
      elseif k == "username" then ST.username = v
      elseif k == "token" and v ~= "" then ST.token = v end
    end
  end
end

local function saveSession()
  if ST.uid and ST.token then
    V("/chat.session", "uid=" .. ST.uid .. "\nusername=" .. (ST.username or "") .. "\ntoken=" .. ST.token .. "\n")
  else
    V("/chat.session", "")
  end
end

local function saveServer()
  V("/chat.server", ST.base .. "\n")
end

loadState()

local function isLogin()
  return type(ST.token) == "string" and ST.token ~= "" and type(ST.uid) == "string" and ST.uid ~= ""
end
local function clearAuth()
  ST.uid, ST.username, ST.token = nil, nil, nil
  saveSession()
end

local function applyAuth(d)
  ST.uid, ST.username, ST.token = d.uid, d.username, d.token
  saveSession()
end

local function urlq(s)
  return (tostring(s or ""):gsub("[^%w%-%._~]", function(c)
    return string.format("%%%02X", c:byte())
  end))
end

local function statusErr(code)
  if code == 401 then return TR("login required or session expired, please login again", "需要登录或登录已过期，请重新登录") end
  if code == 400 then return TR("bad request (HTTP 400)", "请求参数错误 (HTTP 400)") end
  if code == 403 then return TR("forbidden (HTTP 403)", "没有权限 (HTTP 403)") end
  if code == 404 then return TR("not found (HTTP 404)", "资源不存在 (HTTP 404)") end
  if code == 429 then return TR("too many requests (HTTP 429)", "请求过于频繁 (HTTP 429)") end
  if code and code >= 500 then return TR("server error (HTTP %d)", "服务器错误 (HTTP %d)", code) end
  return TR("HTTP %s", "HTTP %s", tostring(code or "?"))
end

local function errCodeFromText(s)
  s = tostring(s or "")
  return tonumber(s:match("HTTP response code:%s*(%d+)") or s:match("HTTP/%d%.%d%s*(%d%d%d)") or s:match("(%d%d%d)"))
end

-- ---------- loading spinner ----------
local SPIN_FRAMES = { "|", "/", "-", "\\" }
local SPIN_W = 12
local SPIN_X = math.max(1, math.floor((W0 - SPIN_W) / 2) + 1)
local SPIN_Y = math.max(1, math.ceil(H0 / 2))
local spinActive, spinN = false, 0
local forceSpin = false
local function spinDraw()
  if not g then return end
  local f = SPIN_FRAMES[(spinN % 4) + 1]
  local txt = cut(TR(" loading ", " 加载中 ") .. f .. " ", SPIN_W)
  if UI and UI.mono and UI.mono() then
    -- Low depth / monochrome screens: inverse video instead of custom colors.
    if g.setBackground then g.setBackground(0xFFFFFF) end
    if g.setForeground then g.setForeground(0) end
  else
    if g.setBackground then g.setBackground(0x1F2937) end
    if g.setForeground then g.setForeground(0xFFD166) end
  end
  g.set(SPIN_X, SPIN_Y, txt .. string.rep(" ", math.max(0, SPIN_W - strw(txt))))
  if g.setBackground then g.setBackground(0) end
  if g.setForeground then g.setForeground(0xFFFFFF) end
end
local function spinStart()
  spinActive = true
  spinN = 0
  spinDraw()
end
local function spinTick()
  if not spinActive then return end
  spinN = spinN + 1
  spinDraw()
end
local function spinStop()
  if not spinActive then return end
  spinActive = false
  if not g then return end
  if g.setBackground then g.setBackground(0) end
  if g.setForeground then g.setForeground(0xFFFFFF) end
  g.set(SPIN_X, SPIN_Y, string.rep(" ", SPIN_W))
  forceSpin = true
end

local function apiRaw(method, path, body)
  local it = fd("internet")
  if not it then return nil, TR("no internet", "无网络") end
  local post = false
  if method == "POST" then post = jenc(body or {}) end
  -- Cloudflare rejects the Java/1.x default User-Agent used by OpenComputers'
  -- internet card with 403 (error 1010), so always send a custom one.
  local useQueryToken = false
  local lastCode, lastData
  for attempt = 1, 2 do
    local headers = {
      ["Content-Type"] = "application/json",
      ["User-Agent"] = "MiniOS-Chat/1.19",
    }
    if ST.token then
      headers["Authorization"] = "Bearer " .. ST.token
      headers["X-Token"] = ST.token
    end
    local url = ST.base .. path
    if useQueryToken and ST.token then
      url = url .. (path:find("?", 1, true) and "&" or "?") .. "_token=" .. urlq(ST.token)
    end
    -- Pass false instead of nil for GET body so the headers table keeps its
    -- argument slot on OpenComputers (nil placeholders can be dropped there).
    local h, e = it.request(url, post, headers)
    if not h then
      if useQueryToken then break end
      return nil, tostring(e or TR("request failed", "请求失败"))
    end
    -- OpenComputers returns a handle immediately; wait for the response before
    -- reading. finishConnect can throw on failed HTTP status codes (4xx/5xx).
    local connErr
    if h.finishConnect then
      for _ = 1, 200 do
        local ok, ready = pcall(h.finishConnect)
        if not ok then connErr = tostring(ready) break end
        if ready then break end
        computer.pullSignal(0.05)
        spinTick()
      end
    end
    local code
    if h.response then
      local ok, c = pcall(h.response)
      if ok and type(c) == "number" then code = c end
    end
    if not code and connErr then code = errCodeFromText(connErr) end
    local chunks, k, readErr = {}, 0, nil
    while k < 600 do
      local ok, chunk = pcall(h.read, 4096)
      if not ok then readErr = tostring(chunk) break end
      if chunk == nil then break end
      if chunk ~= "" then chunks[#chunks + 1] = chunk end
      k = k + 1
      if chunk == "" then computer.pullSignal(0.05) spinTick() end
    end
    pcall(h.close)
    local raw = table.concat(chunks)
    local okj, data = pcall(jdec, raw)
    if not okj or type(data) ~= "table" then data = nil end
    if not code then
      if readErr and not connErr then connErr = readErr end
      return nil, TR("request failed: ", "请求失败: ") .. tostring(connErr or TR("no response", "无响应"))
    end
    -- Some OpenComputers setups drop custom HTTP headers on the internet card.
    -- If an authenticated call comes back 401, retry once with the token in the
    -- query string so the server can still identify the session.
    if code == 401 and ST.token and path ~= "/login" and path ~= "/register" and not useQueryToken then
      useQueryToken = true
      lastCode, lastData = code, data or {}
    else
      -- Keep the saved session on 401: a single rejected request (wrong server,
      -- temporary proxy/auth problem) must not silently turn the user into a guest.
      -- Only an explicit logout or a new login/register changes the session.
      if code == 401 and ST.token and path ~= "/login" and path ~= "/register" then
        return nil, statusErr(code), code, data or {}
      end
      if code < 200 or code >= 300 or (data and data.ok == false) then
        local msg = data and data.error and tostring(data.error) or readErr or statusErr(code)
        if code == 401 and not (data and data.error) and (path == "/login" or path == "/register") then
          msg = TR("account/UID or password incorrect", "账号/UID 或密码错误")
        end
        return nil, msg, code, data or {}
      end
      if not data then
        return nil, TR("invalid server response (not JSON)", "服务器返回内容无法解析"), code
      end
      return data
    end
  end
  return nil, statusErr(lastCode or 401), lastCode or 401, lastData or {}
end

local pack = table.pack or function(...) return { n = select("#", ...), ... } end
local unpack = table.unpack or unpack
local function api(...)
  spinStart()
  local r = pack(pcall(apiRaw, ...))
  spinStop()
  if not r[1] then error(r[2], 0) end
  return unpack(r, 2, r.n)
end

-- ---------- text helpers ----------
local function fdate(ts)
  if type(ts) ~= "number" then return "" end
  if os and os.date then
    local ok, s = pcall(os.date, "%m-%d %H:%M", math.floor(ts / 1000))
    if ok and type(s) == "string" then return s end
  end
  return ""
end

local function fdatetime(ts)
  if type(ts) ~= "number" then return TR("unknown time", "未知时间") end
  if os and os.date then
    local ok, s = pcall(os.date, "%Y-%m-%d %H:%M", math.floor(ts / 1000))
    if ok and type(s) == "string" then return s end
  end
  return fdate(ts)
end

local function wrap(s, w)
  local out = {}
  w = math.max(4, w or W0)
  s = tostring(s or "")
  for paraRaw in (s .. "\n"):gmatch("(.-)\n") do
    local para = paraRaw:gsub("\r$", "")
    if #para == 0 then
      out[#out + 1] = ""
    else
      local line, lw = {}, 0
      for ch in para:gmatch(".[\128-\191]*") do
        local cw = strw(ch)
        if lw + cw > w and lw > 0 then
          out[#out + 1] = table.concat(line)
          line, lw = {}, 0
        end
        line[#line + 1] = ch
        lw = lw + cw
      end
      if lw > 0 then out[#out + 1] = table.concat(line) end
    end
  end
  if #out == 0 then out[1] = "" end
  return out
end

local function oneLine(s)
  return (tostring(s or ""):gsub("[\r\n]+", " "))
end

-- Terminal Markdown renderer: headings, lists, quotes, code blocks, inline code,
-- bold/italic/strike, links and images.
local function mdInline(s)
  s = tostring(s or "")
  local codes = {}
  s = s:gsub("`([^`\n]+)`", function(c)
    codes[#codes + 1] = c
    return "\1" .. #codes .. "\1"
  end)
  s = s:gsub("%*%*([^*\n]+)%*%*", "%1")
  s = s:gsub("__([^_\n]+)__", "%1")
  s = s:gsub("~~([^~\n]+)~~", "%1")
  s = s:gsub("%*([^*\n]+)%*", "%1")
  s = s:gsub("_([^_\n]+)_", "%1")
  s = s:gsub("!%[([^%]]*)%]%(([^%)]+)%)", function(alt, url)
    if alt == "" then return url end
    if alt == url then return alt end
    return alt .. " (" .. url .. ")"
  end)
  s = s:gsub("%[([^%]]+)%]%(([^%)]+)%)", function(label, url)
    if label == url then return label end
    return label .. " (" .. url .. ")"
  end)
  s = s:gsub("\1(%d+)\1", function(i)
    return "[" .. (codes[tonumber(i)] or "") .. "]"
  end)
  return s
end

local function mdRender(md, width)
  width = math.max(8, width or W0)
  local raw = tostring(md or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
  local parts = {}
  for line in (raw .. "\n"):gmatch("(.-)\n") do parts[#parts + 1] = line end
  local lines = {}
  local function add(s) lines[#lines + 1] = s end
  local function addWrap(text, prefix)
    local w = math.max(4, width - strw(prefix))
    for _, l in ipairs(wrap(text, w)) do add(prefix .. l) end
  end
  local i = 1
  while i <= #parts do
    local line = parts[i]
    if line:match("^%s*```") then
      i = i + 1
      local any = false
      while i <= #parts and not parts[i]:match("^%s*```") do
        any = true
        local sub = parts[i]
        if sub == "" then
          add("  |")
        else
          for _, l in ipairs(wrap(sub, math.max(4, width - 4))) do add("  | " .. l) end
        end
        i = i + 1
      end
      if i <= #parts then i = i + 1 end
      if not any then add("  |") end
    elseif line:match("^%s*#+%s+") then
      local hashes, title = line:match("^%s*(#+)%s+(.*)$")
      local txt = mdInline(title)
      addWrap(txt, "")
      if #hashes <= 2 then
        local t = txt:gsub("^%s+", ""):gsub("%s+$", "")
        add(string.rep(#hashes == 1 and "=" or "-", math.min(strw(t), width)))
      end
      i = i + 1
    elseif line:match("^%s*%-%-%-+%s*$") or line:match("^%s*%*%*%*+%s*$") or line:match("^%s*___+%s*$") then
      add(string.rep("-", math.min(width, 40)))
      i = i + 1
    elseif line:match("^%s*>") then
      local inner = line:gsub("^%s*>%s?", "")
      addWrap(mdInline(inner), "| ")
      i = i + 1
    elseif line:match("^%s*[-%*+]%s+") then
      local item = line:gsub("^%s*[-%*+]%s+", "")
      if item:match("^%[ %]%s+") then
        item = "[ ] " .. (item:gsub("^%[ %]%s+", ""))
      elseif item:match("^%[[xX]%]%s+") then
        item = "[x] " .. (item:gsub("^%[[xX]%]%s+", ""))
      end
      addWrap(mdInline(item), "  * ")
      i = i + 1
    elseif line:match("^%s*%d+%.%s+") then
      local num, item = line:match("^%s*(%d+)%.%s+(.*)$")
      addWrap(mdInline(item), "  " .. num .. ". ")
      i = i + 1
    elseif line:match("^%s*$") then
      if #lines > 0 and lines[#lines] ~= "" then add("") end
      i = i + 1
    else
      addWrap(mdInline(line), "")
      i = i + 1
    end
  end
  while #lines > 0 and lines[#lines] == "" do table.remove(lines) end
  if #lines == 0 then lines[1] = "" end
  return lines
end

local function visLabel(v)
  if v == "friends" then return TR("friends", "好友") end
  if v == "selected" then return TR("selected", "指定") end
  return TR("public", "公开")
end
local function acctLine()
  if isLogin() then return tostring(ST.username) .. " (" .. ST.uid .. ")" end
  return TR("Guest", "访客")
end
local function scopeLabel(s)
  if s == "public" then return TR("public", "公开") end
  if s == "friends" then return TR("friends", "好友") end
  if s == "mine" then return TR("mine", "我的") end
  return TR("all", "全部")
end
local function divider()
  return string.rep("-", math.min(W0, 40))
end

-- ---------- key helpers ----------
-- Seamless text frame: in interactive UI mode W() builds a virtual screen and
-- flushes only changed rows through UI.screen(), so screens never blank/flicker.
local realW = W
local uiActive = false
local screen
local function makeScreen()
  if UI and UI.screen then return UI.screen() end
  -- Fallback for an older ui package: diff full-width rows locally so chat
  -- still refreshes seamlessly instead of failing to load.
  local prev = {}
  return function(lines, force)
    if not g then return end
    if force == true then prev = {}
    elseif type(force) == "table" then
      for y in pairs(force) do prev[y] = nil end
    end
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
    lines = lines or {}
    for y = 1, H0 do
      local line = cut(lines[y] or "", W0)
      if STRW then
        local d = W0 - STRW(line)
        if d > 0 then line = line .. string.rep(" ", d) end
      elseif #line < W0 then
        line = line .. string.rep(" ", W0 - #line)
      end
      if prev[y] ~= line then
        prev[y] = line
        g.set(1, y, line)
      end
    end
  end
end
local fRow, fCol, fLines = 1, 1, {}
local function frameReset()
  fLines = {}
  for y = 1, H0 do fLines[y] = {} end
  fRow, fCol = 1, 1
end
frameReset()
local function frameScroll()
  table.remove(fLines, 1)
  fLines[H0] = {}
  fRow = H0
end
local function frameFlush()
  local lines = {}
  for y = 1, H0 do lines[y] = table.concat(fLines[y]) end
  local force
  if forceH0 or forceSpin then
    force = {}
    if forceH0 then force[H0] = true end
    if forceSpin then force[SPIN_Y] = true end
  end
  forceH0 = false
  forceSpin = false
  if not screen then screen = makeScreen() end
  screen(lines, force)
end
local W = function(s)
  if not uiActive then return realW(s) end
  for ch in tostring(s or ""):gmatch(".[\128-\191]*") do
    if ch == "\n" then
      fRow = fRow + 1
      fCol = 1
      if fRow > H0 then frameScroll() end
    else
      local cw = 1
      if CHW then
        local okw, n = pcall(CHW, ch)
        if okw and type(n) == "number" and n > 0 then cw = n end
      end
      if fCol + cw - 1 > W0 then
        fRow = fRow + 1
        fCol = 1
        if fRow > H0 then frameScroll() end
      end
      local row = fLines[fRow]
      row[#row + 1] = ch
      fCol = fCol + cw
    end
  end
  frameFlush()
end

local function clr()
  if uiActive then
    frameReset()
  elseif UI and UI.clear then
    UI.clear()
  else
    L()
  end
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
  if t == nil then
    while true do
      local ev, _, c, k = computer.pullSignal()
      if ev == "key_down" then
        if (not c or c == 0) and k then c = KEYALT[k] or c end
        return c, k
      end
    end
  end
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  if (not c or c == 0) and k then c = KEYALT[k] or c end
  return c, k
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local function ask(prompt)
  -- Self-contained input bar on the bottom screen line: does not use the shell
  -- line editor, so passwords keep $VAR text, are not stored in shell history,
  -- and Enter/Backspace/Cancel work the same on every client.
  local buf = {}
  local function strw(s)
    if STRW then return STRW(s) end
    return #tostring(s or "")
  end
  local function clearBar()
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
    g.fill(1, H0, W0, 1, " ")
    forceH0 = true
  end
  local function trimLeft(s, maxw)
    while strw(s) > maxw do
      local ch = s:match("^.[\128-\191]*")
      if not ch then break end
      s = s:sub(#ch + 1)
    end
    return s
  end
  local function disp()
    local txt = table.concat(buf)
    local avail = W0 - strw(prompt)
    if avail < 4 then avail = 4 end
    txt = trimLeft(txt, avail)
    if UI and UI.mono and UI.mono() then
      -- Low depth / monochrome screens: inverse input bar.
      if g.setBackground then g.setBackground(0xFFFFFF) end
      if g.setForeground then g.setForeground(0) end
    else
      if g.setBackground then g.setBackground(0x1F2937) end
      if g.setForeground then g.setForeground(0xFFFFFF) end
    end
    g.fill(1, H0, W0, 1, " ")
    g.set(1, H0, cut(prompt .. txt, W0))
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
  end
  disp()
  while true do
    local ev, _, c, k = computer.pullSignal()
    if ev == "key_down" then
      if k == 28 or k == 156 or c == 13 or c == 28 then
        clearBar()
        return table.concat(buf)
      elseif k == 67 or k == 68 or k == 1 or c == 1 or c == 27 or c == 3 then
        clearBar()
        return nil
      elseif k == 14 or c == 14 or c == 8 or c == 127 then
        if #buf > 0 then table.remove(buf) disp() end
      elseif type(c) == "number" and c >= 32 and c ~= 127
        and c <= 0x10FFFF and not (c >= 0xD800 and c <= 0xDFFF) then
        buf[#buf + 1] = utf8char(c)
        disp()
      end
    end
  end
end

local function pause(msg)
  if msg and msg ~= "" then W(msg .. "\n") end
  W(TR("press any key...", "按任意键继续..."))
  pk()
end

local function showErr(prefix, err)
  return TR(prefix or "err", "错误") .. ": " .. tostring(err)
end

local function clampSel(sel, n)
  if n < 1 then return 1 end
  if sel < 1 then return 1 end
  if sel > n then return n end
  return sel
end

-- ---------- shared CLI output ----------
local function firstToken(s)
  return tostring(s or ""):match("^(%S*)") or ""
end

local function printPost(p, full)
  W(TR("#%d [%s] %s (%s) %s  L:%d C:%d%s\n", "#%d [%s] %s (%s) %s  赞:%d 评:%d%s\n",
    tonumber(p.id) or 0, visLabel(p.visibility), tostring(p.username), tostring(p.uid),
    fdate(p.created_at), tonumber(p.like_count) or 0, tonumber(p.comment_count) or 0,
    p.liked and TR(" *liked", " *已赞") or ""))
  if full then
    for _, line in ipairs(mdRender(p.content, W0)) do W(line .. "\n") end
  else
    for _, line in ipairs(wrap(cut(oneLine(mdInline(p.content)), 100), W0)) do W(line .. "\n") end
  end
end

local function printMessages(list, prefix)
  if not list or #list == 0 then W(TR("(no messages)\n", "(暂无消息)\n")) return end
  for _, m in ipairs(list) do
    local who = (m.mine and TR("me", "我") or firstToken(m.username or m.from_uid or m.uid))
    W(string.format("[%s] %s: %s\n", fdate(m.created_at), who, oneLine(mdInline(m.content))))
  end
end

local function splitTwo(rest)
  local a, b = trim(rest):match("^(%S+)%s+(.+)$")
  if not a then a = trim(rest) b = "" end
  return a, trim(b)
end

local function splitUidRest(rest)
  local uid, txt = trim(rest):match("^(%S+)%s+(.+)$")
  if not uid then uid = trim(rest) txt = "" end
  return uid:upper(), txt
end

-- ---------- screens: feed ----------
local function postDetailScreen(id)
  local post, comments, msg = nil, {}, ""
  local lines, scroll = {}, 0
  local function load()
    local d, err = api("GET", "/posts/" .. tostring(id))
    if not d then msg = showErr("err", err) return false end
    post, comments = d.post, d.comments or {}
    lines = {}
    local function add(s) lines[#lines + 1] = s end
    add(TR("By %s (%s)  |  %s", "作者 %s (%s)  |  %s", tostring(post.username), tostring(post.uid), fdatetime(post.created_at)))
    add(TR("Likes %d  |  Comments %d%s", "赞 %d  |  评论 %d%s", tonumber(post.like_count) or 0, tonumber(post.comment_count) or 0, post.liked and TR("  |  liked", "  |  已赞") or ""))
    add(divider())
    for _, l in ipairs(mdRender(post.content, W0)) do add(l) end
    add("")
    add(TR("Comments (", "评论 (") .. #comments .. "):")
    if #comments == 0 then add(TR("  (no comments)", "  (暂无评论)")) end
    for i, c in ipairs(comments) do
      add(cut(string.format("  %d. %s (%s)  |  %s", i, tostring(c.username), tostring(c.uid), fdatetime(c.created_at)), W0))
      for _, l in ipairs(wrap(oneLine(mdInline(c.content)), math.max(8, W0 - 5))) do
        add("     " .. l)
      end
    end
    if scroll > #lines then scroll = math.max(0, #lines - 1) end
    return true
  end
  clr()
  load()
  local rows = math.max(2, H0 - 3)
  while true do
    clr()
    local p = post
    W(cut(TR("Post #", "帖子 #") .. tostring(id) .. (p and ("  [" .. visLabel(p.visibility) .. "]") or ""), W0) .. "\n")
    local likeHint = p and p.liked and TR("l unlike", "l 取消赞") or TR("l like", "l 赞")
    W(TR("%s  c comment  d delete  r refresh  up/down scroll  q back\n", "%s  c 评论  d 删除  r 刷新  上下滚动  q 返回\n", likeHint))
    if not p then
      W(cut(msg ~= "" and msg or TR("not loaded", "未加载"), W0) .. "\n")
    else
      for i = scroll + 1, math.min(#lines, scroll + rows) do
        W(cut(lines[i] or "", W0) .. "\n")
      end
    end
    W(cut(msg ~= "" and msg or "", W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then
        if scroll > 0 then scroll = scroll - 1 end
      elseif k == 208 or c == 208 or ch == "j" then
        if scroll + rows < #lines then scroll = scroll + 1 end
      elseif ch == "r" then msg = "" load()
      elseif ch == "l" then
        if not isLogin() then msg = TR("guest mode: login required", "访客模式: 请先登录")
        elseif not p then msg = TR("no post", "帖子不存在")
        else
          local d, err = api("POST", "/posts/" .. tostring(id) .. "/like", {})
          if not d then msg = showErr("err", err)
          else msg = (d.liked and TR("liked", "已赞") or TR("unliked", "取消赞")) .. " (" .. tostring(d.like_count) .. ")" load() end
        end
      elseif ch == "c" then
        if not isLogin() then msg = TR("guest mode: cannot comment", "访客模式: 无法评论")
        elseif not p then msg = TR("no post", "帖子不存在")
        else
          local txt = ask(TR("Comment: ", "评论: "))
          if not txt then msg = TR("cancelled", "已取消")
          elseif trim(txt) == "" then msg = TR("empty comment", "评论为空")
          else
            local d, err = api("POST", "/posts/" .. tostring(id) .. "/comments", { content = txt })
            if not d then msg = showErr("err", err)
            else msg = TR("comment added", "评论已发布") load() end
          end
        end
      elseif ch == "d" then
        if not p then msg = TR("no post", "帖子不存在")
        elseif not isLogin() then msg = TR("guest mode: login required", "访客模式: 请先登录")
        elseif not p.mine then msg = TR("only author can delete", "仅作者可删除")
        else
          local yn = ask(TR("Delete this post? (y/n): ", "删除这条帖子? (y/n): "))
          if yn and yn:lower():match("^%s*y") then
            local d, err = api("POST", "/posts/" .. tostring(id) .. "/delete", {})
            if not d then msg = showErr("err", err)
            else return true end
          else msg = TR("cancelled", "已取消") end
        end
      end
    end
  end
  return false
end

local function feedScreen()
  local scope, sel, off, msg, posts = "all", 1, 1, "", {}
  local function load()
    local d, err = api("GET", "/posts?scope=" .. scope .. "&limit=50")
    if not d then msg = showErr("err", err) posts = {} return false end
    posts = d.posts or {}
    sel = clampSel(sel, #posts)
    return true
  end
  clr()
  load()
  local listRows = math.max(1, math.floor((H0 - 3) / 3))
  while true do
    clr()
    W(cut(TR("Feed  ", "动态  ") .. scopeLabel(scope) .. "  |  " .. acctLine(), W0) .. "\n")
    local selPost = posts[sel]
    local likeHint = selPost and selPost.liked and TR("l unlike", "l 取消赞") or TR("l like", "l 赞")
    W(TR("n new  %s  enter view  f scope  r refresh  q back\n", "n 发帖  %s  回车查看  f 范围  r 刷新  q 返回\n", likeHint))
    if #posts == 0 then
      W(TR("(no posts)  n: write a post\n", "(暂无帖子)  n: 发帖\n"))
    end
    local first = math.floor((sel - 1) / listRows) * listRows + 1
    for i = first, math.min(#posts, first + listRows - 1) do
      local p = posts[i]
      local pre = i == sel and "> " or "  "
      W(cut(string.format("%s%s (%s)  [%s]  %s", pre, tostring(p.username), tostring(p.uid),
        visLabel(p.visibility), fdatetime(p.created_at)), W0) .. "\n")
      W(cut("   " .. oneLine(mdInline(p.content)), W0) .. "\n")
      W(cut(TR("   Likes %d  |  Comments %d%s", "   赞 %d  |  评论 %d%s",
        tonumber(p.like_count) or 0, tonumber(p.comment_count) or 0,
        p.liked and TR("  |  liked", "  |  已赞") or ""), W0) .. "\n")
    end
    local footer = msg ~= ""
    if not footer and not isLogin() then footer = TR("guest view: public posts only", "访客仅可浏览公开帖子") end
    W(cut(footer or "", W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then
        if sel > 1 then sel = sel - 1 end
      elseif k == 208 or c == 208 or ch == "j" then
        if sel < #posts then sel = sel + 1 end
      elseif ch == "r" then msg = "" load()
      elseif ch == "f" then
        if scope == "all" then scope = "public"
        elseif scope == "public" then scope = "friends"
        elseif scope == "friends" then scope = "mine"
        else scope = "all" end
        sel = 1
        msg = TR("scope: ", "范围: ") .. scopeLabel(scope)
        if not isLogin() and (scope == "friends" or scope == "mine") then
          msg = TR("login required for ", "访客无法使用 ") .. scope .. TR(" scope", " 范围")
          scope = "public"
        end
        load()
      elseif ch == "n" then
        if not isLogin() then msg = TR("guest mode: login required to post", "访客模式: 请先登录后发帖")
        else
          local v = ask(TR("Visibility [1=public 2=friends] (1): ", "可见范围 [1=公开 2=好友] (1): ")) or ""
          local vis = (v:match("^%s*2") or v:lower():find("friend", 1, true)) and "friends" or "public"
          local txt = ask(TR("Post: ", "发布: "))
          if not txt or trim(txt) == "" then msg = TR("cancelled", "已取消")
          else
            local d, err = api("POST", "/posts", { content = txt, visibility = vis })
            if not d then msg = showErr("err", err)
            else msg = TR("posted #", "已发布 #") .. tostring(d.id) sel = 1 off = 1 load() end
          end
        end
      elseif ch == "l" then
        local p = posts[sel]
        if not p then msg = TR("no post", "帖子不存在")
        elseif not isLogin() then msg = TR("guest mode: cannot like", "访客模式: 无法点赞")
        else
          local d, err = api("POST", "/posts/" .. tostring(p.id) .. "/like", {})
          if not d then msg = showErr("err", err)
          else msg = (d.liked and TR("liked", "已赞") or TR("unliked", "取消赞")) .. " (" .. tostring(d.like_count) .. ")" load() end
        end
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local p = posts[sel]
        if p then
          if postDetailScreen(p.id) then feedScreen() return end
          clr()
          load()
        end
      end
    end
  end
end

-- ---------- screens: messages/chat ----------
local function chatLines(msgs)
  local lines = {}
  for _, m in ipairs(msgs) do
    local who = tostring(m.username or m.uid or "?")
    if m.mine then who = who .. TR(" (me)", " (我)") end
    local head = "[" .. fdate(m.created_at) .. "] " .. who .. ": "
    local wl = wrap(oneLine(mdInline(m.content)), math.max(8, W0 - 2))
    lines[#lines + 1] = ("  " .. head .. wl[1])
    for i = 2, #wl do lines[#lines + 1] = "    " .. wl[i] end
  end
  if #lines == 0 then lines[1] = TR("(no messages)", "(暂无消息)") end
  return lines
end

local function drawMsgScreen(title, help, lines, scroll, msg)
  clr()
  W(cut(title, W0) .. "\n")
  W(cut(help, W0) .. "\n")
  local rows = math.max(2, H0 - 3)
  local maxTop = math.max(1, #lines - rows + 1)
  local top = math.max(1, math.min(maxTop, #lines - rows + 1 - (scroll or 0)))
  for i = top, math.min(#lines, top + rows - 1) do
    W(cut(lines[i] or "", W0) .. "\n")
  end
  for _ = math.min(#lines, top + rows - 1) + 1, top + rows - 1 do W("\n") end
  W(cut(msg ~= "" and msg or "", W0) .. "\n")
end

local function updateScroll(k, c, ch, scroll, lines, rows)
  if k == 200 or c == 200 or ch == "k" then return math.max(0, scroll - 1)
  elseif k == 208 or c == 208 or ch == "j" then return math.min(math.max(0, #lines - rows), scroll + 1)
  elseif k == 201 or c == 201 then return math.min(math.max(0, #lines - rows), scroll + rows)
  elseif k == 209 or c == 209 then return 0 end
  return nil
end

local function privateChatScreen(peerUid, peerName)
  peerUid = tostring(peerUid or ""):upper()
  local msgs, lastId, msg, scroll = {}, 0, "", 0
  local function append(list)
    local added = false
    if type(list) ~= "table" then return false end
    for _, m in ipairs(list) do
      if (tonumber(m.id) or 0) > lastId then
        msgs[#msgs + 1] = m
        lastId = tonumber(m.id) or lastId
        added = true
      end
    end
    return added
  end
  local function poll(after)
    local path = "/private/" .. urlq(peerUid) .. "/messages?limit=100"
    if after and after > 0 then path = path .. "&after=" .. tostring(after) end
    local d, err = api("GET", path)
    if not d then msg = showErr("err", err) return false end
    if not peerName and d.messages and d.messages[1] then
      for i = #d.messages, 1, -1 do
        local m = d.messages[i]
        if not m.mine then peerName = m.username break end
      end
    end
    local added = append(d.messages)
    return true, added
  end
  clr()
  poll(0)
  local rows = math.max(2, H0 - 3)
  while true do
    local title = TR("PM ", "私聊 ") .. (peerName or TR("user", "用户")) .. " (" .. peerUid .. ")"
    drawMsgScreen(title, TR("s send  up/down scroll  r refresh  q back", "s 发送  上下滚动  r 刷新  q 返回"), chatLines(msgs), scroll, msg)
    local ev, _, c, k = computer.pullSignal(1)
    if ev == "key_down" then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then scroll = math.min(math.max(0, #chatLines(msgs) - rows), scroll + 1)
      elseif k == 208 or c == 208 or ch == "j" then scroll = math.max(0, scroll - 1)
      elseif ch == "r" then msg = "" poll(lastId)
      elseif ch == "s" then
        local txt = ask(TR("Message: ", "消息: "))
        if not txt or trim(txt) == "" then msg = TR("cancelled", "已取消")
        else
          local d, err = api("POST", "/private/" .. urlq(peerUid) .. "/messages", { content = txt })
          if not d then msg = showErr("err", err)
          else
            msg = TR("sent", "已发送")
            poll(lastId)
            scroll = 0
          end
        end
      end
    elseif ev == nil then
      local _, added = poll(lastId)
      if added then scroll = 0 msg = "" end
    end
  end
end

local function groupChatScreen(id, gname)
  local msgs, lastId, msg, scroll = {}, 0, "", 0
  local function append(list)
    local added = false
    if type(list) ~= "table" then return false end
    for _, m in ipairs(list) do
      if (tonumber(m.id) or 0) > lastId then
        msgs[#msgs + 1] = m
        lastId = tonumber(m.id) or lastId
        added = true
      end
    end
    return added
  end
  local function poll(after)
    local path = "/groups/" .. tostring(id) .. "/messages?limit=100"
    if after and after > 0 then path = path .. "&after=" .. tostring(after) end
    local d, err = api("GET", path)
    if not d then msg = showErr("err", err) return false, false end
    return true, append(d.messages)
  end
  clr()
  poll(0)
  local rows = math.max(2, H0 - 3)
  while true do
    local title = TR("Group ", "群组 ") .. tostring(gname or "?") .. " #" .. tostring(id)
    drawMsgScreen(title, TR("s send  a add  x remove  l leave  up/down  q back", "s 发送  a 加人  x 移出  l 退群  上下  q 返回"), chatLines(msgs), scroll, msg)
    local ev, _, c, k = computer.pullSignal(1)
    if ev == "key_down" then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then scroll = math.min(math.max(0, #chatLines(msgs) - rows), scroll + 1)
      elseif k == 208 or c == 208 or ch == "j" then scroll = math.max(0, scroll - 1)
      elseif ch == "r" then msg = "" poll(lastId)
      elseif ch == "s" then
        local txt = ask(TR("Message: ", "消息: "))
        if not txt or trim(txt) == "" then msg = TR("cancelled", "已取消")
        else
          local d, err = api("POST", "/groups/" .. tostring(id) .. "/messages", { content = txt })
          if not d then msg = showErr("err", err)
          else msg = TR("sent", "已发送") poll(lastId) scroll = 0 end
        end
      elseif ch == "a" then
        local u = ask(TR("Add member UID: ", "添加成员 UID: "))
        if not u or trim(u) == "" then msg = TR("cancelled", "已取消")
        else
          local d, err = api("POST", "/groups/" .. tostring(id) .. "/members/add", { uid = trim(u):upper() })
          if not d then msg = showErr("err", err) else msg = TR("member added", "成员已添加") end
        end
      elseif ch == "x" then
        local u = ask(TR("Remove member UID: ", "移除成员 UID: "))
        if not u or trim(u) == "" then msg = TR("cancelled", "已取消")
        else
          local d, err = api("POST", "/groups/" .. tostring(id) .. "/members/remove", { uid = trim(u):upper() })
          if not d then msg = showErr("err", err) else msg = TR("member removed", "成员已移除") end
        end
      elseif ch == "l" then
        local yn = ask(TR("Leave group? (y/n): ", "退出群组? (y/n): "))
        if yn and yn:lower():match("^%s*y") then
          local d, err = api("POST", "/groups/" .. tostring(id) .. "/leave", {})
          if not d then msg = showErr("err", err) else break end
        else msg = TR("cancelled", "已取消") end
      end
    elseif ev == nil then
      local _, added = poll(lastId)
      if added then scroll = 0 msg = "" end
    end
  end
end

local function inboxScreen()
  local chats, sel, msg = {}, 1, ""
  local function load()
    local d, err = api("GET", "/chats")
    if not d then msg = showErr("err", err) chats = {} return false end
    chats = d.chats or {}
    sel = clampSel(sel, #chats)
    return true
  end
  clr()
  load()
  local listRows = math.max(2, math.floor((H0 - 3) / 2))
  while true do
    clr()
    W(cut(TR("Private chats  ", "私聊  ") .. acctLine(), W0) .. "\n")
    W(TR("enter open  n new chat  r refresh  q back\n", "回车打开  n 新会话  r 刷新  q 返回\n"))
    if #chats == 0 then W(TR("(no chats)  n: message a UID\n", "(暂无会话)  n: 给某个 UID 发消息\n")) end
    local first = math.floor((sel - 1) / listRows) * listRows + 1
    for i = first, math.min(#chats, first + listRows - 1) do
      local c = chats[i]
      local pre = i == sel and "> " or "  "
      local un = (tonumber(c.unread) or 0) > 0 and ("  [" .. tostring(c.unread) .. TR(" new]", " 条新消息]")) or ""
      local when = c.last_at and ("  |  " .. fdatetime(c.last_at)) or ""
      W(cut(string.format("%s%s (%s)%s%s", pre, tostring(c.username), tostring(c.uid), when, un), W0) .. "\n")
      W(cut("  " .. oneLine(c.last_message or ""), W0) .. "\n")
    end
    W(cut(msg ~= "" and msg or (TR("chats: ", "会话: ") .. #chats), W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then
        if sel > 1 then sel = sel - 1 end
      elseif k == 208 or c == 208 or ch == "j" then
        if sel < #chats then sel = sel + 1 end
      elseif ch == "r" then msg = "" load()
      elseif ch == "n" then
        local u = ask(TR("User UID: ", "用户 UID: "))
        if u and trim(u) ~= "" then
          privateChatScreen(trim(u):upper())
          clr()
          load()
        end
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local c0 = chats[sel]
        if c0 then
          privateChatScreen(c0.uid, c0.username)
          clr()
          load()
        end
      end
    end
  end
end

local function groupsScreen()
  local groups, sel, msg = {}, 1, ""
  local function load()
    local d, err = api("GET", "/groups")
    if not d then msg = showErr("err", err) groups = {} return false end
    groups = d.groups or {}
    sel = clampSel(sel, #groups)
    return true
  end
  clr()
  load()
  local listRows = math.max(2, math.floor((H0 - 3) / 2))
  while true do
    clr()
    W(cut(TR("Groups  ", "群组  ") .. acctLine(), W0) .. "\n")
    W(TR("enter open  n create group  r refresh  q back\n", "回车打开  n 创建群组  r 刷新  q 返回\n"))
    if #groups == 0 then W(TR("(no groups)  n: create group\n", "(暂无群组)  n: 创建群组\n")) end
    local first = math.floor((sel - 1) / listRows) * listRows + 1
    for i = first, math.min(#groups, first + listRows - 1) do
      local gr = groups[i]
      local pre = i == sel and "> " or "  "
      local when = gr.last_at and ("  |  " .. fdatetime(gr.last_at)) or ""
      W(cut(TR("%s#%d %s  members:%d", "%s#%d %s  成员:%d", pre, tonumber(gr.id) or 0,
        tostring(gr.name), tonumber(gr.member_count) or 0) .. when, W0) .. "\n")
      W(cut("  " .. oneLine(gr.last_message or TR("(no messages)", "(暂无消息)")), W0) .. "\n")
    end
    W(cut(msg ~= "" and msg or (TR("groups: ", "群组: ") .. #groups), W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then
        if sel > 1 then sel = sel - 1 end
      elseif k == 208 or c == 208 or ch == "j" then
        if sel < #groups then sel = sel + 1 end
      elseif ch == "r" then msg = "" load()
      elseif ch == "n" then
        local name = ask(TR("Group name: ", "群组名称: "))
        if not name or trim(name) == "" then msg = TR("cancelled", "已取消")
        else
          local d, err = api("POST", "/groups", { name = name })
          if not d then msg = showErr("err", err)
          else msg = TR("group created #", "已创建群组 #") .. tostring(d.id) sel = 1 load() end
        end
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local gr = groups[sel]
        if gr then
          groupChatScreen(gr.id, gr.name)
          clr()
          load()
        end
      end
    end
  end
end

local function chatMenu()
  local sel, msg = 1, ""
  while true do
    clr()
    W(cut(TR("Chat  ", "聊天  ") .. acctLine(), W0) .. "\n")
    W(divider() .. "\n")
    W((sel == 1 and "> " or "  ") .. TR("1. Private chats (inbox)\n", "1. 私聊 (收件箱)\n"))
    W((sel == 2 and "> " or "  ") .. TR("2. Groups\n\n", "2. 群组\n\n"))
    W(TR("arrows select  enter open  q back\n", "方向键选择  回车打开  q 返回\n"))
    if msg ~= "" then W(cut(msg .. "\n", W0)) end
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "w" or ch == "k" then sel = sel == 1 and 2 or 1
      elseif k == 208 or c == 208 or ch == "s" or ch == "j" then sel = sel == 1 and 2 or 1
      elseif ch == "1" then inboxScreen()
      elseif ch == "2" then groupsScreen()
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        if sel == 1 then inboxScreen() else groupsScreen() end
      end
    end
  end
end

-- ---------- screens: user picker/friends/blocks ----------
local function pickUserScreen(query, title)
  local users, sel, msg = {}, 1, ""
  local d, err = api("GET", "/users?q=" .. urlq(query))
  if not d then pause(showErr("err", err)) return nil end
  users = d.users or {}
  if #users == 0 then pause(TR("no users found", "未找到用户")) return nil end
  while true do
    clr()
    W(cut(title or TR("Select user", "选择用户"), W0) .. "\n")
    W(TR("arrows select  enter choose  q cancel\n", "方向键选择  回车确认  q 取消\n"))
    local rows = math.max(1, H0 - 3)
    local first = math.floor((sel - 1) / rows) * rows + 1
    for i = first, math.min(#users, first + rows - 1) do
      local u = users[i]
      W(cut((i == sel and "> " or "  ") .. tostring(u.username) .. " (" .. tostring(u.uid) .. ")", W0) .. "\n")
    end
    W(cut(msg ~= "" and msg or (TR("results: ", "结果: ") .. #users), W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then return nil
      elseif k == 200 or c == 200 or ch == "k" then sel = clampSel(sel - 1, #users)
      elseif k == 208 or c == 208 or ch == "j" then sel = clampSel(sel + 1, #users)
      elseif k == 28 or k == 156 or c == 13 or c == 28 then return users[sel] end
    end
  end
end

local function friendsScreen()
  local items, sel, msg = {}, 1, ""
  local function load()
    local d, err = api("GET", "/friends")
    if not d then msg = showErr("err", err) items = {} return false end
    items = {}
    for _, r in ipairs(d.incoming or {}) do
      items[#items + 1] = { kind = "in", uid = r.uid, username = r.username }
    end
    for _, f in ipairs(d.friends or {}) do
      items[#items + 1] = { kind = "friend", uid = f.uid, username = f.username }
    end
    for _, r in ipairs(d.outgoing or {}) do
      items[#items + 1] = { kind = "out", uid = r.uid, username = r.username }
    end
    sel = clampSel(sel, #items)
    return true
  end
  clr()
  load()
  while true do
    clr()
    W(cut(TR("Friends  ", "好友  ") .. acctLine(), W0) .. "\n")
    W(TR("n add  a accept  x reject/remove/cancel  r refresh  q back\n", "n 添加  a 接受  x 拒绝/删除/取消  r 刷新  q 返回\n"))
    if #items == 0 then W(TR("(no friends or requests)  n: add friend\n", "(暂无好友或请求)  n: 添加好友\n")) end
    local rows = math.max(1, H0 - 3)
    local first = math.floor((sel - 1) / rows) * rows + 1
    for i = first, math.min(#items, first + rows - 1) do
      local it = items[i]
      local tag = it.kind == "in" and TR("[REQ]", "[请求]") or (it.kind == "out" and TR("[SENT]", "[已发]") or TR("[FR]", "[好友]"))
      W(cut((i == sel and "> " or "  ") .. tag .. " " .. tostring(it.username) .. " (" .. tostring(it.uid) .. ")", W0) .. "\n")
    end
    W(cut(msg ~= "" and msg or (TR("entries: ", "条目: ") .. #items), W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then sel = clampSel(sel - 1, #items)
      elseif k == 208 or c == 208 or ch == "j" then sel = clampSel(sel + 1, #items)
      elseif ch == "r" then msg = "" load()
      elseif ch == "n" then
        local q = ask(TR("Search username or UID: ", "搜索用户名或 UID: "))
        if not q or trim(q) == "" then msg = TR("cancelled", "已取消")
        else
          local u = pickUserScreen(trim(q), TR("Add friend", "添加好友"))
          if not u then msg = TR("cancelled", "已取消")
          else
            local d, err = api("POST", "/friends/request", { uid = u.uid })
            if not d then msg = showErr("err", err)
            else msg = (d.status == "accepted" and TR("now friends", "已成为好友") or (d.status == "friends" and TR("already friends", "已是好友") or TR("request sent", "好友请求已发送"))) load() end
          end
        end
      elseif ch == "a" then
        local it = items[sel]
        if not it or it.kind ~= "in" then msg = TR("select an incoming request", "请选择一条收到的请求")
        else
          local d, err = api("POST", "/friends/accept", { uid = it.uid })
          if not d then msg = showErr("err", err) else msg = TR("accepted", "已接受") load() end
        end
      elseif ch == "x" then
        local it = items[sel]
        if not it then msg = TR("nothing selected", "未选择任何项")
        else
          local path = it.kind == "in" and "/friends/reject" or (it.kind == "out" and "/friends/cancel" or "/friends/remove")
          local d, err = api("POST", path, { uid = it.uid })
          if not d then msg = showErr("err", err)
          else msg = (it.kind == "friend" and TR("friend removed", "已删除好友") or (it.kind == "in" and TR("rejected", "已拒绝") or TR("cancelled", "已取消"))) load() end
        end
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local it = items[sel]
        if it and it.kind == "in" then
          local d, err = api("POST", "/friends/accept", { uid = it.uid })
          if not d then msg = showErr("err", err) else msg = TR("accepted", "已接受") load() end
        end
      end
    end
  end
end

local function blocksScreen()
  local blocks, sel, msg = {}, 1, ""
  local function load()
    local d, err = api("GET", "/blocks")
    if not d then msg = showErr("err", err) blocks = {} return false end
    blocks = d.blocks or {}
    sel = clampSel(sel, #blocks)
    return true
  end
  clr()
  load()
  while true do
    clr()
    W(cut(TR("Blacklist  ", "黑名单  ") .. acctLine(), W0) .. "\n")
    W(TR("n block user  x unblock selected  r refresh  q back\n", "n 屏蔽用户  x 取消屏蔽选中项  r 刷新  q 返回\n"))
    if #blocks == 0 then W(TR("(blacklist empty)\n", "(黑名单为空)\n")) end
    local rows = math.max(1, H0 - 3)
    local first = math.floor((sel - 1) / rows) * rows + 1
    for i = first, math.min(#blocks, first + rows - 1) do
      local b = blocks[i]
      W(cut((i == sel and "> " or "  ") .. tostring(b.username) .. " (" .. tostring(b.uid) .. ")", W0) .. "\n")
    end
    W(cut(msg ~= "" and msg or (TR("blocked: ", "已屏蔽: ") .. #blocks), W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then sel = clampSel(sel - 1, #blocks)
      elseif k == 208 or c == 208 or ch == "j" then sel = clampSel(sel + 1, #blocks)
      elseif ch == "r" then msg = "" load()
      elseif ch == "n" then
        local q = ask(TR("Search username or UID: ", "搜索用户名或 UID: "))
        if not q or trim(q) == "" then msg = TR("cancelled", "已取消")
        else
          local u = pickUserScreen(trim(q), TR("Block user", "屏蔽用户"))
          if not u then msg = TR("cancelled", "已取消")
          else
            local d, err = api("POST", "/blocks/add", { uid = u.uid })
            if not d then msg = showErr("err", err) else msg = TR("blocked ", "已屏蔽 ") .. u.username load() end
          end
        end
      elseif ch == "x" then
        local b = blocks[sel]
        if not b then msg = TR("nothing selected", "未选择任何项")
        else
          local d, err = api("POST", "/blocks/remove", { uid = b.uid })
          if not d then msg = showErr("err", err) else msg = TR("unblocked", "已取消屏蔽") load() end
        end
      end
    end
  end
end

-- ---------- screens: account ----------
local function accountScreen()
  local msg, me = "", nil
  local function loadMe()
    if not isLogin() then me = nil return end
    local d, err = api("GET", "/me")
    if not d then msg = showErr("err", err) me = nil else me = d end
  end
  local function doLogin()
    local acct = ask(TR("Account name (or UID): ", "账户名 (或 UID): "))
    if not acct or trim(acct) == "" then msg = TR("cancelled", "已取消") return end
    local pw = ask(TR("Password: ", "密码: ")) or ""
    local d, err = api("POST", "/login", { account = trim(acct), password = pw })
    if not d then msg = showErr("err", err)
    else
      applyAuth(d)
      msg = TR("logged in as ", "已登录为 ") .. tostring(d.username)
      loadMe()
    end
  end
  clr()
  loadMe()
  while true do
    clr()
    W(TR("Account\n\n", "账户\n\n"))
    if not isLogin() then
      W(TR("Status: Guest (not registered)\n", "状态: 访客 (未注册)\n"))
      W(TR("Guests can read public posts, but cannot post, comment, like or chat.\n\n", "访客可浏览公开帖子，但不能发帖、评论、点赞或聊天。\n\n"))
      W(TR("r register   l login   q back\n", "r 注册   l 登录   q 返回\n"))
    else
      W(TR("UID: ", "UID: ") .. tostring(ST.uid) .. "\n")
      W(TR("Username: ", "用户名: ") .. tostring(ST.username) .. "\n")
      if me then
        W(TR("Friends: %d  Pending: %d  Blocks: %d\n", "好友: %d  待处理: %d  黑名单: %d\n",
          tonumber(me.friends) or 0, tonumber(me.pending_friends) or 0, tonumber(me.blocks) or 0))
      end
      W(TR("\nl switch account   n rename   o logout   r refresh   q back\n", "\nl 切换账号   n 改名   o 退出登录   r 刷新   q 返回\n"))
    end
    if msg ~= "" then W("\n" .. cut(msg, W0) .. "\n") end
    W(TR("\nAccount names are unique; UID can be used as a login fallback.\n", "\n账户名唯一；可用 UID 作为登录备用方式。\n"))
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif not isLogin() then
        if ch == "r" then
          local name = ask(TR("Account name (unique): ", "账户名 (唯一): "))
          if not name or trim(name) == "" then msg = TR("cancelled", "已取消")
          else
            local pw = ask(TR("Password (4-64 chars): ", "密码 (4-64 位): ")) or ""
            local pw2 = ask(TR("Confirm password: ", "确认密码: ")) or ""
            if pw ~= pw2 then msg = TR("passwords do not match", "两次密码不一致")
            else
              local d, err = api("POST", "/register", { username = trim(name), password = pw })
              if not d then msg = showErr("err", err)
              else applyAuth(d) msg = TR("registered. Your UID: ", "注册成功。你的 UID: ") .. tostring(d.uid) loadMe() end
            end
          end
        elseif ch == "l" then doLogin() end
      else
        if ch == "r" then msg = "" loadMe()
        elseif ch == "l" then doLogin()
        elseif ch == "n" then
          local name = ask(TR("New username: ", "新用户名: "))
          if not name or trim(name) == "" then msg = TR("cancelled", "已取消")
          else
            local d, err = api("POST", "/me/rename", { username = trim(name) })
            if not d then msg = showErr("err", err)
            else ST.username = d.username saveSession() msg = TR("renamed", "已改名") loadMe() end
          end
        elseif ch == "o" then
          local yn = ask(TR("Logout? (y/n): ", "退出登录? (y/n): "))
          if yn and yn:lower():match("^%s*y") then clearAuth() me = nil msg = TR("logged out", "已退出登录") end
        end
      end
    end
  end
end

-- ---------- main menu ----------
local function menuItems()
  local items = {
    { key = "feed", label = TR("Feed / Posts", "动态 / 帖子") },
    { key = "chat", label = TR("Chats (private & groups)", "聊天 (私聊与群组)") },
  }
  if isLogin() then
    items[#items + 1] = { key = "friends", label = TR("Friends", "好友") }
    items[#items + 1] = { key = "blocks", label = TR("Blacklist", "黑名单") }
  end
  items[#items + 1] = { key = "account", label = isLogin() and TR("Account / Profile", "账户 / 个人资料")
    or TR("Account (register / login)", "账户 (注册/登录)") }
  return items
end

local function mainMenu()
  local sel, msg = 1, ""
  while true do
    local items = menuItems()
    sel = clampSel(sel, #items)
    clr()
    W(cut(TR("MiniOS Social  |  ", "MiniOS 社交  |  ") .. acctLine(), W0) .. "\n")
    W(divider() .. "\n")
    for i, it in ipairs(items) do
      W(cut((i == sel and "> " or "  ") .. i .. ". " .. it.label, W0) .. "\n")
    end
    W("\n")
    if not isLogin() then W(TR("Guest mode: public posts only. Register in Account to post/chat.\n", "访客模式: 仅可浏览公开帖子。请在账户中注册后发帖/聊天。\n")) end
    W(TR("arrows select  enter open  q quit\n", "方向键选择  回车打开  q 退出\n"))
    if msg ~= "" then W(cut(" " .. msg, W0) .. "\n") end
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "w" or ch == "k" then sel = clampSel(sel - 1, #items)
      elseif k == 208 or c == 208 or ch == "s" or ch == "j" then sel = clampSel(sel + 1, #items)
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local key = items[sel].key
        if key == "feed" then
          msg = ""
          feedScreen()
        elseif key == "account" then
          msg = ""
          accountScreen()
        elseif not isLogin() then
          msg = TR("login required: use Account to register or login", "需要登录: 请在账户中注册或登录")
        else
          msg = ""
          if key == "chat" then chatMenu()
          elseif key == "friends" then friendsScreen()
          elseif key == "blocks" then blocksScreen() end
        end
      end
    end
  end
  uiActive = false
  if UI and UI.clear then UI.clear() else L() end
  W(TR("chat: closed\n", "chat: 已关闭\n"))
end

-- ---------- CLI commands ----------
local function cliRegister(rest)
  local name, pw = splitTwo(rest)
  if name == "" or pw == "" then W(TR("usage: chat register <account> <password>\n", "用法: chat register <account> <password>\n")) return end
  local d, err = api("POST", "/register", { username = name, password = pw })
  if not d then W(TR("reg err: ", "注册失败: ") .. tostring(err) .. "\n") return end
  applyAuth(d)
  W(TR("registered uid=", "注册成功 uid=") .. tostring(d.uid) .. TR(" username=", " 用户名=") .. tostring(d.username) .. "\n")
  W(TR("session saved. Account names are unique; keep your UID as login fallback.\n", "会话已保存。账户名唯一；请保留 UID 作为登录备用方式。\n"))
end

local function cliLogin(rest)
  local acct, pw = splitTwo(rest)
  if acct == "" or pw == "" then W(TR("usage: chat login <account|uid> <password>\n", "用法: chat login <account|uid> <password>\n")) return end
  local d, err = api("POST", "/login", { account = acct, password = pw })
  if not d then W(TR("login err: ", "登录失败: ") .. tostring(err) .. "\n") return end
  applyAuth(d)
  W(TR("logged in uid=", "已登录 uid=") .. tostring(d.uid) .. TR(" username=", " 用户名=") .. tostring(d.username) .. "\n")
end

local function cliFeed(rest)
  local scope = trim(rest):lower()
  if scope == "" then scope = "all" end
  local d, err = api("GET", "/posts?scope=" .. urlq(scope) .. "&limit=50")
  if not d then W(TR("feed err: ", "动态加载失败: ") .. tostring(err) .. "\n") return end
  local posts = d.posts or {}
  if #posts == 0 then W(TR("(no posts)\n", "(暂无帖子)\n")) return end
  for _, p in ipairs(posts) do printPost(p, false) end
end

local function cliPost(rest)
  local first, txt = splitTwo(rest)
  local vis = "public"
  if first:lower() == "public" then txt = trim(txt)
  elseif first:lower() == "friends" then vis = "friends" txt = trim(txt)
  else txt = trim(rest) end
  if txt == "" then W(TR("usage: chat post [public|friends] <text>\n", "用法: chat post [public|friends] <text>\n")) return end
  local d, err = api("POST", "/posts", { content = txt, visibility = vis })
  if not d then W(TR("post err: ", "发帖失败: ") .. tostring(err) .. "\n") return end
  W(TR("ok #", "成功 #") .. tostring(d.id) .. " [" .. vis .. "]\n")
end

local function cliView(rest)
  local id = tonumber(firstToken(rest))
  if not id then W(TR("usage: chat view <id>\n", "用法: chat view <id>\n")) return end
  local d, err = api("GET", "/posts/" .. tostring(math.floor(id)))
  if not d then W(TR("view err: ", "查看失败: ") .. tostring(err) .. "\n") return end
  printPost(d.post, true)
  local cs = d.comments or {}
  W(TR("comments: ", "评论: ") .. #cs .. "\n")
  for _, c in ipairs(cs) do
    W(string.format("  %s (%s): %s\n", tostring(c.username), tostring(c.uid), oneLine(mdInline(c.content))))
  end
end

local function cliLike(rest)
  local id = tonumber(firstToken(rest))
  if not id then W(TR("usage: chat like <post-id>\n", "用法: chat like <post-id>\n")) return end
  local d, err = api("POST", "/posts/" .. tostring(math.floor(id)) .. "/like", {})
  if not d then W(TR("like err: ", "点赞失败: ") .. tostring(err) .. "\n") return end
  W((d.liked and TR("liked", "已赞") or TR("unliked", "取消赞")) .. TR(" count=", " 总数=") .. tostring(d.like_count) .. "\n")
end

local function cliComment(rest)
  local idtxt, txt = splitTwo(rest)
  local id = tonumber(idtxt)
  if not id or trim(txt) == "" then W(TR("usage: chat comment <id> <text>\n", "用法: chat comment <id> <text>\n")) return end
  local d, err = api("POST", "/posts/" .. tostring(math.floor(id)) .. "/comments", { content = txt })
  if not d then W(TR("comment err: ", "评论失败: ") .. tostring(err) .. "\n") return end
  W(TR("ok comment #", "评论成功 #") .. tostring(d.id) .. "\n")
end

local function cliUsers(rest)
  local q = trim(rest)
  if q == "" then W(TR("usage: chat users <query>\n", "用法: chat users <query>\n")) return end
  local d, err = api("GET", "/users?q=" .. urlq(q))
  if not d then W(TR("users err: ", "用户查询失败: ") .. tostring(err) .. "\n") return end
  local us = d.users or {}
  if #us == 0 then W(TR("(none)\n", "(无)\n")) return end
  for _, u in ipairs(us) do W(tostring(u.username) .. " (" .. tostring(u.uid) .. ")\n") end
end

local function cliFriends()
  local d, err = api("GET", "/friends")
  if not d then W(TR("friends err: ", "好友查询失败: ") .. tostring(err) .. "\n") return end
  W(TR("friends:\n", "好友:\n"))
  for _, f in ipairs(d.friends or {}) do W("  " .. tostring(f.username) .. " (" .. tostring(f.uid) .. ")\n") end
  W(TR("incoming:\n", "收到的请求:\n"))
  for _, f in ipairs(d.incoming or {}) do W("  " .. tostring(f.username) .. " (" .. tostring(f.uid) .. ")\n") end
  W(TR("outgoing:\n", "发出的请求:\n"))
  for _, f in ipairs(d.outgoing or {}) do W("  " .. tostring(f.username) .. " (" .. tostring(f.uid) .. ")\n") end
end

local function cliBlocks()
  local d, err = api("GET", "/blocks")
  if not d then W(TR("blocks err: ", "黑名单查询失败: ") .. tostring(err) .. "\n") return end
  local bs = d.blocks or {}
  if #bs == 0 then W(TR("(blacklist empty)\n", "(黑名单为空)\n")) return end
  for _, b in ipairs(bs) do W(tostring(b.username) .. " (" .. tostring(b.uid) .. ")\n") end
end

local function cliGroups(rest)
  local sub, rest2 = rest:match("^%s*(%S*)%s*(.*)$")
  sub = (sub or ""):lower()
  rest2 = rest2 or ""
  if sub == "" or sub == "groups" then
    local d, err = api("GET", "/groups")
    if not d then W(TR("groups err: ", "群组查询失败: ") .. tostring(err) .. "\n") return end
    for _, gr in ipairs(d.groups or {}) do
      W(TR("#%d %s members:%d last:%s\n", "#%d %s 成员:%d 最新:%s\n", tonumber(gr.id) or 0,
        tostring(gr.name), tonumber(gr.member_count) or 0, oneLine(gr.last_message or "")))
    end
    return
  end
  if sub == "gnew" or sub == "create" then
    local name = trim(rest2)
    if name == "" then W(TR("usage: chat gnew <name>\n", "用法: chat gnew <name>\n")) return end
    local d, err = api("POST", "/groups", { name = name })
    if not d then W(TR("gnew err: ", "创建群组失败: ") .. tostring(err) .. "\n") else W(TR("ok group #", "已创建群组 #") .. tostring(d.id) .. "\n") end
    return
  end
  if sub == "ginfo" then
    local id = tonumber(firstToken(rest2))
    if not id then W(TR("usage: chat ginfo <id>\n", "用法: chat ginfo <id>\n")) return end
    local d, err = api("GET", "/groups/" .. tostring(math.floor(id)))
    if not d then W(TR("ginfo err: ", "群组信息查询失败: ") .. tostring(err) .. "\n") return end
    local gr = d.group
    W("#" .. tostring(gr.id) .. " " .. tostring(gr.name) .. TR(" owner=", " 群主=") .. tostring(gr.owner_uid) .. "\n")
    for _, m in ipairs(gr.members or {}) do
      W(string.format("  %s [%s] (%s)\n", tostring(m.username), tostring(m.role), tostring(m.uid)))
    end
    return
  end
  if sub == "gadd" or sub == "gremove" then
    local idtxt, uid = splitTwo(rest2)
    local id = tonumber(idtxt)
    if not id or trim(uid) == "" then W(TR("usage: chat ", "用法: chat ") .. sub .. " <id> <uid>\n") return end
    local path = "/groups/" .. tostring(math.floor(id)) .. (sub == "gadd" and "/members/add" or "/members/remove")
    local d, err = api("POST", path, { uid = trim(uid):upper() })
    if not d then W(sub .. TR(" err: ", " 失败: ") .. tostring(err) .. "\n") else W(TR("ok\n", "成功\n")) end
    return
  end
  if sub == "gleave" then
    local id = tonumber(firstToken(rest2))
    if not id then W(TR("usage: chat gleave <id>\n", "用法: chat gleave <id>\n")) return end
    local d, err = api("POST", "/groups/" .. tostring(math.floor(id)) .. "/leave", {})
    if not d then W(TR("gleave err: ", "退出群组失败: ") .. tostring(err) .. "\n") else W(TR("ok\n", "成功\n")) end
    return
  end
  if sub == "gmsgs" then
    local idtxt, after = splitTwo(rest2)
    local id = tonumber(idtxt)
    if not id then W(TR("usage: chat gmsgs <id> [after-id]\n", "用法: chat gmsgs <id> [after-id]\n")) return end
    local path = "/groups/" .. tostring(math.floor(id)) .. "/messages"
    if tonumber(after) and tonumber(after) > 0 then path = path .. "?after=" .. tostring(math.floor(tonumber(after))) end
    local d, err = api("GET", path)
    if not d then W(TR("gmsgs err: ", "群消息查询失败: ") .. tostring(err) .. "\n") return end
    printMessages(d.messages)
    return
  end
  if sub == "gsend" then
    local idtxt, txt = splitTwo(rest2)
    local id = tonumber(idtxt)
    if not id or trim(txt) == "" then W(TR("usage: chat gsend <id> <text>\n", "用法: chat gsend <id> <text>\n")) return end
    local d, err = api("POST", "/groups/" .. tostring(math.floor(id)) .. "/messages", { content = txt })
    if not d then W(TR("gsend err: ", "发送群消息失败: ") .. tostring(err) .. "\n") else W(TR("ok #", "成功 #") .. tostring(d.id) .. "\n") end
    return
  end
  W(TR("usage: chat groups | gnew <name> | ginfo <id> | gadd <id> <uid> | gremove <id> <uid> | gleave <id> | gmsgs <id> [after] | gsend <id> <text>\n", "用法: chat groups | gnew <name> | ginfo <id> | gadd <id> <uid> | gremove <id> <uid> | gleave <id> | gmsgs <id> [after] | gsend <id> <text>\n"))
end

local function cliChats(rest)
  local sub, rest2 = rest:match("^%s*(%S*)%s*(.*)$")
  sub = (sub or ""):lower()
  rest2 = rest2 or ""
  if sub == "chats" then
    local d, err = api("GET", "/chats")
    if not d then W(TR("chats err: ", "会话查询失败: ") .. tostring(err) .. "\n") return end
    for _, c in ipairs(d.chats or {}) do
      W(TR("%s (%s) unread:%d last:%s\n", "%s (%s) 未读:%d 最新:%s\n", tostring(c.username), tostring(c.uid),
        tonumber(c.unread) or 0, oneLine(c.last_message or "")))
    end
    return
  end
  if sub == "pm" then
    local uid, txt = splitTwo(rest2)
    if uid == "" or trim(txt) == "" then W(TR("usage: chat pm <uid> <text>\n", "用法: chat pm <uid> <text>\n")) return end
    local d, err = api("POST", "/private/" .. urlq(uid:upper()) .. "/messages", { content = txt })
    if not d then W(TR("pm err: ", "私信发送失败: ") .. tostring(err) .. "\n") else W(TR("ok #", "成功 #") .. tostring(d.id) .. "\n") end
    return
  end
  if sub == "msgs" then
    local uid, after = splitTwo(rest2)
    if uid == "" then W(TR("usage: chat msgs <uid> [after-id]\n", "用法: chat msgs <uid> [after-id]\n")) return end
    local path = "/private/" .. urlq(uid:upper()) .. "/messages"
    if tonumber(after) and tonumber(after) > 0 then path = path .. "?after=" .. tostring(math.floor(tonumber(after))) end
    local d, err = api("GET", path)
    if not d then W(TR("msgs err: ", "私信查询失败: ") .. tostring(err) .. "\n") return end
    printMessages(d.messages)
    return
  end
  W(TR("usage: chat chats | pm <uid> <text> | msgs <uid> [after]\n", "用法: chat chats | pm <uid> <text> | msgs <uid> [after]\n"))
end

local function cliHelp()
  W(TR("chat - MiniOS social (server: ", "chat - MiniOS 社交 (服务器: ") .. ST.base .. ")\n")
  W(TR("markdown: **bold**, *italic*, `code`, # headings, lists, > quotes, ``` blocks, [links](url)\n", "markdown: **粗体**, *斜体*, `代码`, # 标题, 列表, > 引用, ``` 代码块, [链接](url)\n"))
  W(TR("account: register <account> <pw> | login <account|uid> <pw> | logout | whoami | server [url]\n", "账户: register <account> <pw> | login <account|uid> <pw> | logout | whoami | server [url]\n"))
  W(TR("feed: feed [public|friends|all|mine] | post [public|friends] <text> | view <id> | like <id> | comment <id> <text> | delete <id>\n", "动态: feed [public|friends|all|mine] | post [public|friends] <text> | view <id> | like <id> | comment <id> <text> | delete <id>\n"))
  W(TR("users: users <query> | user <uid> | friends | addfriend <uid> | accept <uid> | reject <uid> | cancel <uid> | unfriend <uid>\n", "用户: users <query> | user <uid> | friends | addfriend <uid> | accept <uid> | reject <uid> | cancel <uid> | unfriend <uid>\n"))
  W(TR("blocks: blocks | block <uid> | unblock <uid>\n", "黑名单: blocks | block <uid> | unblock <uid>\n"))
  W(TR("groups: groups | gnew <name> | ginfo <id> | gadd <id> <uid> | gremove <id> <uid> | gleave <id> | gmsgs <id> [after] | gsend <id> <text>\n", "群组: groups | gnew <name> | ginfo <id> | gadd <id> <uid> | gremove <id> <uid> | gleave <id> | gmsgs <id> [after] | gsend <id> <text>\n"))
  W(TR("chat: chats | pm <uid> <text> | msgs <uid> [after]\n", "聊天: chats | pm <uid> <text> | msgs <uid> [after]\n"))
end

D.chat = function(a)
  local sub, rest = (a or ""):match("^%s*(%S*)%s*(.*)$")
  sub = (sub or ""):lower()
  rest = rest or ""
  if sub == "" then
    uiActive = true
    frameReset()
    mainMenu()
    return
  end
  if sub == "help" or sub == "-h" or sub == "--help" then cliHelp()
  elseif sub == "server" then
    local u = trim(rest)
    if u == "" then W(ST.base .. "\n")
    elseif u == "default" then ST.base = DEFAULT_BASE saveServer() W(TR("server=", "服务器=") .. ST.base .. "\n")
    else ST.base = u:gsub("/+$", "") saveServer() W(TR("server=", "服务器=") .. ST.base .. "\n") end
  elseif sub == "register" or sub == "reg" then cliRegister(rest)
  elseif sub == "login" then cliLogin(rest)
  elseif sub == "logout" then clearAuth() W(TR("logged out (guest mode)\n", "已退出登录 (访客模式)\n"))
  elseif sub == "whoami" or sub == "me" then
    if not isLogin() then W(TR("guest\n", "访客\n"))
    else
      local d, err = api("GET", "/me")
      if not d then W(TR("me err: ", "账户信息查询失败: ") .. tostring(err) .. "\n")
      else
        W(TR("uid=%s username=%s friends=%d pending=%d blocks=%d\n", "uid=%s 用户名=%s 好友=%d 待处理=%d 黑名单=%d\n",
          tostring(d.uid), tostring(d.username), tonumber(d.friends) or 0,
          tonumber(d.pending_friends) or 0, tonumber(d.blocks) or 0))
      end
    end
  elseif sub == "feed" then cliFeed(rest)
  elseif sub == "post" then cliPost(rest)
  elseif sub == "view" then cliView(rest)
  elseif sub == "like" then cliLike(rest)
  elseif sub == "comment" then cliComment(rest)
  elseif sub == "delete" then
    local id = tonumber(firstToken(rest))
    if not id then W(TR("usage: chat delete <id>\n", "用法: chat delete <id>\n")) return end
    local d, err = api("POST", "/posts/" .. tostring(math.floor(id)) .. "/delete", {})
    if not d then W(TR("delete err: ", "删除失败: ") .. tostring(err) .. "\n") else W(TR("ok\n", "成功\n")) end
  elseif sub == "users" then cliUsers(rest)
  elseif sub == "user" then
    local uid = firstToken(rest):upper()
    if uid == "" then W(TR("usage: chat user <uid>\n", "用法: chat user <uid>\n")) return end
    local d, err = api("GET", "/users/" .. urlq(uid))
    if not d then W(TR("user err: ", "用户查询失败: ") .. tostring(err) .. "\n")
    else
      W(TR("%s (%s) joined=%s", "%s (%s) 加入=%s", tostring(d.username), tostring(d.uid), fdate(d.created_at)))
      if d.is_friend then W(TR(" friend", " 好友")) end
      if d.is_blocked then W(TR(" blocked", " 已屏蔽")) end
      W("\n")
    end
  elseif sub == "friends" then cliFriends()
  elseif sub == "addfriend" or sub == "accept" or sub == "reject" or sub == "cancel" or sub == "unfriend" then
    local uid = firstToken(rest):upper()
    if uid == "" then W(TR("usage: chat ", "用法: chat ") .. sub .. " <uid>\n") return end
    local map = { addfriend = "request", accept = "accept", reject = "reject", cancel = "cancel", unfriend = "remove" }
    local d, err = api("POST", "/friends/" .. map[sub], { uid = uid })
    if not d then W(sub .. TR(" err: ", " 失败: ") .. tostring(err) .. "\n")
    else W(TR("ok", "成功") .. (d.status and (" " .. d.status) or "") .. "\n") end
  elseif sub == "blocks" then cliBlocks()
  elseif sub == "block" or sub == "unblock" then
    local uid = firstToken(rest):upper()
    if uid == "" then W(TR("usage: chat ", "用法: chat ") .. sub .. " <uid>\n") return end
    local d, err = api("POST", "/blocks/" .. (sub == "block" and "add" or "remove"), { uid = uid })
    if not d then W(sub .. TR(" err: ", " 失败: ") .. tostring(err) .. "\n") else W(TR("ok\n", "成功\n")) end
  elseif sub == "groups" or sub == "gnew" or sub == "ginfo" or sub == "gadd" or sub == "gremove" or sub == "gleave" or sub == "gmsgs" or sub == "gsend" then
    cliGroups(a)
  elseif sub == "chats" or sub == "pm" or sub == "msgs" then
    cliChats(a)
  else
    W(TR("unknown command. try: chat help\n", "未知命令，请尝试: chat help\n"))
  end
end
