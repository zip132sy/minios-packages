-- chat 1.4 - MiniOS social: feed, Markdown, comments/likes, friends, blacklist, groups, PM (adds: chat; deps: ui)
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
      if k == "uid" then ST.uid = v
      elseif k == "username" then ST.username = v
      elseif k == "token" then ST.token = v end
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

local function isLogin() return ST.token ~= nil and ST.uid ~= nil end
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

local function api(method, path, body)
  local it = fd("internet")
  if not it then return nil, "no internet" end
  local headers = { ["Content-Type"] = "application/json" }
  if ST.token then headers["Authorization"] = "Bearer " .. ST.token end
  local post = nil
  if method == "POST" then post = jenc(body or {}) end
  local h, e = it.request(ST.base .. path, post, headers)
  if not h then return nil, tostring(e or "request failed") end
  local code = 200
  if h.response then
    local ok, c = pcall(h.response)
    if ok and type(c) == "number" then code = c end
  end
  local chunks, k = {}, 0
  while k < 600 do
    local chunk = h.read(4096)
    if chunk == nil then break end
    if chunk ~= "" then chunks[#chunks + 1] = chunk end
    k = k + 1
    if chunk == "" then computer.pullSignal(0.05) end
  end
  pcall(h.close)
  local raw = table.concat(chunks)
  local ok, data = pcall(jdec, raw)
  if not ok or type(data) ~= "table" then data = {} end
  if code == 0 or code ~= 200 or data.ok == false then
    return nil, tostring(data.error or (code == 0 and "request failed" or ("HTTP " .. tostring(code)))), code, data
  end
  return data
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

local function wrap(s, w)
  local out = {}
  w = math.max(4, w or W0)
  s = tostring(s or "")
  for para in (s .. "\n"):gmatch("(.-)\n") do
    para = para:gsub("\r$", "")
    if #para == 0 then
      out[#out + 1] = ""
    else
      local i = 1
      while i <= #para do
        out[#out + 1] = para:sub(i, i + w - 1)
        i = i + w
      end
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
    local w = math.max(4, width - #prefix)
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
        add(string.rep(#hashes == 1 and "=" or "-", math.min(#t, width)))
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
  if v == "friends" then return "friends" end
  if v == "selected" then return "selected" end
  return "public"
end
local function acctLine()
  if isLogin() then return tostring(ST.username) .. " (" .. ST.uid .. ")" end
  return "Guest"
end

-- ---------- key helpers ----------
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

local function ask(prompt)
  W(prompt)
  local s = I()
  if s == nil then return nil end
  return s
end

local function pause(msg)
  if msg and msg ~= "" then W(msg .. "\n") end
  W("press any key...")
  pk()
end

local function showErr(prefix, err)
  return (prefix or "err") .. ": " .. tostring(err)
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
  W(string.format("#%d [%s] %s (%s) %s  L:%d C:%d%s\n",
    tonumber(p.id) or 0, visLabel(p.visibility), tostring(p.username), tostring(p.uid),
    fdate(p.created_at), tonumber(p.like_count) or 0, tonumber(p.comment_count) or 0,
    p.liked and " *liked" or ""))
  if full then
    for _, line in ipairs(mdRender(p.content, W0)) do W(line .. "\n") end
  else
    for _, line in ipairs(wrap(oneLine(mdInline(p.content)):sub(1, 100), W0)) do W(line .. "\n") end
  end
end

local function printMessages(list, prefix)
  if not list or #list == 0 then W("(no messages)\n") return end
  for _, m in ipairs(list) do
    local who = (m.mine and "me" or firstToken(m.username or m.from_uid or m.uid))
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
    add(string.format("by %s (%s)  [%s]  %s", tostring(post.username), tostring(post.uid), visLabel(post.visibility), fdate(post.created_at)))
    add(string.format("Likes: %d  Comments: %d%s", tonumber(post.like_count) or 0, tonumber(post.comment_count) or 0, post.liked and "  (liked)" or ""))
    add("")
    for _, l in ipairs(mdRender(post.content, W0)) do add(l) end
    add("")
    add("Comments (" .. #comments .. "):")
    if #comments == 0 then add("  (no comments)") end
    for _, c in ipairs(comments) do
      local head = "  " .. tostring(c.username) .. " (" .. tostring(c.uid) .. "): "
      local wl = wrap(oneLine(mdInline(c.content)), math.max(8, W0 - #head))
      add(head .. wl[1])
      for i = 2, #wl do add(string.rep(" ", math.min(#head, W0 - 4)) .. wl[i]) end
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
    W((("Post #" .. tostring(id) .. (p and ("  [" .. visLabel(p.visibility) .. "]") or ""))):sub(1, W0) .. "\n")
    W("l like  c comment  d delete  r refresh  up/down scroll  q back\n")
    if not p then
      W((msg ~= "" and msg or "not loaded"):sub(1, W0) .. "\n")
    else
      for i = scroll + 1, math.min(#lines, scroll + rows) do
        W((lines[i] or ""):sub(1, W0) .. "\n")
      end
    end
    W((msg ~= "" and msg or ""):sub(1, W0) .. "\n")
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
        if not isLogin() then msg = "guest mode: login required"
        elseif not p then msg = "no post"
        else
          local d, err = api("POST", "/posts/" .. tostring(id) .. "/like", {})
          if not d then msg = showErr("err", err)
          else msg = (d.liked and "liked" or "unliked") .. " (" .. tostring(d.like_count) .. ")" load() end
        end
      elseif ch == "c" then
        if not isLogin() then msg = "guest mode: cannot comment"
        elseif not p then msg = "no post"
        else
          local txt = ask("Comment: ")
          if not txt then msg = "cancelled"
          elseif trim(txt) == "" then msg = "empty comment"
          else
            local d, err = api("POST", "/posts/" .. tostring(id) .. "/comments", { content = txt })
            if not d then msg = showErr("err", err)
            else msg = "comment added" load() end
          end
        end
      elseif ch == "d" then
        if not p then msg = "no post"
        elseif not isLogin() then msg = "guest mode: login required"
        elseif not p.mine then msg = "only author can delete"
        else
          local yn = ask("Delete this post? (y/n): ")
          if yn and yn:lower():match("^%s*y") then
            local d, err = api("POST", "/posts/" .. tostring(id) .. "/delete", {})
            if not d then msg = showErr("err", err)
            else return true end
          else msg = "cancelled" end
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
  local listRows = math.max(2, math.floor((H0 - 3) / 2))
  while true do
    clr()
    W(("Feed [" .. scope .. "]  " .. acctLine()):sub(1, W0) .. "\n")
    W("n new  l like  enter view  f scope  r refresh  q back\n")
    if #posts == 0 then
      W("(no posts)  n: write a post\n")
    end
    local first = math.floor((sel - 1) / listRows) * listRows + 1
    for i = first, math.min(#posts, first + listRows - 1) do
      local p = posts[i]
      local pre = i == sel and "> " or "  "
      local head = string.format("%s%s (%s) [%s] L:%d C:%d%s",
        pre, tostring(p.username), tostring(p.uid), visLabel(p.visibility),
        tonumber(p.like_count) or 0, tonumber(p.comment_count) or 0, p.liked and " *" or "")
      W(head:sub(1, W0) .. "\n")
      W(("  " .. oneLine(mdInline(p.content))):sub(1, W0) .. "\n")
    end
    W((msg ~= "" and msg or ("guest view: public posts only"):sub(1, W0)):sub(1, W0) .. "\n")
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
        msg = "scope: " .. scope
        if not isLogin() and (scope == "friends" or scope == "mine") then
          msg = "login required for " .. scope .. " scope"
          scope = "public"
        end
        load()
      elseif ch == "n" then
        if not isLogin() then msg = "guest mode: login required to post"
        else
          local v = ask("Visibility [1=public 2=friends] (1): ") or ""
          local vis = (v:match("^%s*2") or v:lower():find("friend", 1, true)) and "friends" or "public"
          local txt = ask("Post: ")
          if not txt or trim(txt) == "" then msg = "cancelled"
          else
            local d, err = api("POST", "/posts", { content = txt, visibility = vis })
            if not d then msg = showErr("err", err)
            else msg = "posted #" .. tostring(d.id) sel = 1 off = 1 load() end
          end
        end
      elseif ch == "l" then
        local p = posts[sel]
        if not p then msg = "no post"
        elseif not isLogin() then msg = "guest mode: cannot like"
        else
          local d, err = api("POST", "/posts/" .. tostring(p.id) .. "/like", {})
          if not d then msg = showErr("err", err)
          else msg = (d.liked and "liked" or "unliked") .. " (" .. tostring(d.like_count) .. ")" load() end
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
    if m.mine then who = who .. " (me)" end
    local head = "[" .. fdate(m.created_at) .. "] " .. who .. ": "
    local wl = wrap(oneLine(mdInline(m.content)), math.max(8, W0 - 2))
    lines[#lines + 1] = ("  " .. head .. wl[1])
    for i = 2, #wl do lines[#lines + 1] = "    " .. wl[i] end
  end
  if #lines == 0 then lines[1] = "(no messages)" end
  return lines
end

local function drawMsgScreen(title, help, lines, scroll, msg)
  clr()
  W(title:sub(1, W0) .. "\n")
  W(help:sub(1, W0) .. "\n")
  local rows = math.max(2, H0 - 3)
  local maxTop = math.max(1, #lines - rows + 1)
  local top = math.max(1, math.min(maxTop, #lines - rows + 1 - (scroll or 0)))
  for i = top, math.min(#lines, top + rows - 1) do
    W((lines[i] or ""):sub(1, W0) .. "\n")
  end
  for _ = math.min(#lines, top + rows - 1) + 1, top + rows - 1 do W("\n") end
  W((msg ~= "" and msg or ""):sub(1, W0) .. "\n")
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
    local title = "PM " .. (peerName or "user") .. " (" .. peerUid .. ")"
    drawMsgScreen(title, "s send  up/down scroll  r refresh  q back", chatLines(msgs), scroll, msg)
    local ev, _, c, k = computer.pullSignal(1)
    if ev == "key_down" then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then scroll = math.min(math.max(0, #chatLines(msgs) - rows), scroll + 1)
      elseif k == 208 or c == 208 or ch == "j" then scroll = math.max(0, scroll - 1)
      elseif ch == "r" then msg = "" poll(lastId)
      elseif ch == "s" then
        local txt = ask("Message: ")
        if not txt or trim(txt) == "" then msg = "cancelled"
        else
          local d, err = api("POST", "/private/" .. urlq(peerUid) .. "/messages", { content = txt })
          if not d then msg = showErr("err", err)
          else
            msg = "sent"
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
    local title = "Group " .. tostring(gname or "?") .. " #" .. tostring(id)
    drawMsgScreen(title, "s send  a add  x remove  l leave  up/down  q back", chatLines(msgs), scroll, msg)
    local ev, _, c, k = computer.pullSignal(1)
    if ev == "key_down" then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then scroll = math.min(math.max(0, #chatLines(msgs) - rows), scroll + 1)
      elseif k == 208 or c == 208 or ch == "j" then scroll = math.max(0, scroll - 1)
      elseif ch == "r" then msg = "" poll(lastId)
      elseif ch == "s" then
        local txt = ask("Message: ")
        if not txt or trim(txt) == "" then msg = "cancelled"
        else
          local d, err = api("POST", "/groups/" .. tostring(id) .. "/messages", { content = txt })
          if not d then msg = showErr("err", err)
          else msg = "sent" poll(lastId) scroll = 0 end
        end
      elseif ch == "a" then
        local u = ask("Add member UID: ")
        if not u or trim(u) == "" then msg = "cancelled"
        else
          local d, err = api("POST", "/groups/" .. tostring(id) .. "/members/add", { uid = trim(u):upper() })
          if not d then msg = showErr("err", err) else msg = "member added" end
        end
      elseif ch == "x" then
        local u = ask("Remove member UID: ")
        if not u or trim(u) == "" then msg = "cancelled"
        else
          local d, err = api("POST", "/groups/" .. tostring(id) .. "/members/remove", { uid = trim(u):upper() })
          if not d then msg = showErr("err", err) else msg = "member removed" end
        end
      elseif ch == "l" then
        local yn = ask("Leave group? (y/n): ")
        if yn and yn:lower():match("^%s*y") then
          local d, err = api("POST", "/groups/" .. tostring(id) .. "/leave", {})
          if not d then msg = showErr("err", err) else break end
        else msg = "cancelled" end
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
    W(("Private chats  " .. acctLine()):sub(1, W0) .. "\n")
    W("enter open  n new chat  r refresh  q back\n")
    if #chats == 0 then W("(no chats)  n: message a UID\n") end
    local first = math.floor((sel - 1) / listRows) * listRows + 1
    for i = first, math.min(#chats, first + listRows - 1) do
      local c = chats[i]
      local pre = i == sel and "> " or "  "
      local un = (tonumber(c.unread) or 0) > 0 and ("  [" .. tostring(c.unread) .. " new]") or ""
      W(string.format("%s%s (%s)%s", pre, tostring(c.username), tostring(c.uid), un):sub(1, W0) .. "\n")
      W(("  " .. oneLine(c.last_message or "")):sub(1, W0) .. "\n")
    end
    W((msg ~= "" and msg or ("chats: " .. #chats)):sub(1, W0) .. "\n")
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
        local u = ask("User UID: ")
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
    W(("Groups  " .. acctLine()):sub(1, W0) .. "\n")
    W("enter open  n create group  r refresh  q back\n")
    if #groups == 0 then W("(no groups)  n: create group\n") end
    local first = math.floor((sel - 1) / listRows) * listRows + 1
    for i = first, math.min(#groups, first + listRows - 1) do
      local gr = groups[i]
      local pre = i == sel and "> " or "  "
      W(string.format("%s#%d %s  members:%d", pre, tonumber(gr.id) or 0,
        tostring(gr.name), tonumber(gr.member_count) or 0):sub(1, W0) .. "\n")
      W(("  " .. oneLine(gr.last_message or "(no messages)")):sub(1, W0) .. "\n")
    end
    W((msg ~= "" and msg or ("groups: " .. #groups)):sub(1, W0) .. "\n")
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
        local name = ask("Group name: ")
        if not name or trim(name) == "" then msg = "cancelled"
        else
          local d, err = api("POST", "/groups", { name = name })
          if not d then msg = showErr("err", err)
          else msg = "group created #" .. tostring(d.id) sel = 1 load() end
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
    W(("Chat  " .. acctLine()):sub(1, W0) .. "\n\n")
    W((sel == 1 and "> " or "  ") .. "1. Private chats (inbox)\n")
    W((sel == 2 and "> " or "  ") .. "2. Groups\n\n")
    W("arrows select  enter open  q back\n")
    if msg ~= "" then W((msg .. "\n"):sub(1, W0)) end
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
  if #users == 0 then pause("no users found") return nil end
  while true do
    clr()
    W((title or "Select user"):sub(1, W0) .. "\n")
    W("arrows select  enter choose  q cancel\n")
    local rows = math.max(1, H0 - 3)
    local first = math.floor((sel - 1) / rows) * rows + 1
    for i = first, math.min(#users, first + rows - 1) do
      local u = users[i]
      W(((i == sel and "> " or "  ") .. tostring(u.username) .. " (" .. tostring(u.uid) .. ")"):sub(1, W0) .. "\n")
    end
    W((msg ~= "" and msg or ("results: " .. #users)):sub(1, W0) .. "\n")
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
    W(("Friends  " .. acctLine()):sub(1, W0) .. "\n")
    W("n add  a accept  x reject/remove/cancel  r refresh  q back\n")
    if #items == 0 then W("(no friends or requests)  n: add friend\n") end
    local rows = math.max(1, H0 - 3)
    local first = math.floor((sel - 1) / rows) * rows + 1
    for i = first, math.min(#items, first + rows - 1) do
      local it = items[i]
      local tag = it.kind == "in" and "[REQ]" or (it.kind == "out" and "[SENT]" or "[FR]")
      W(((i == sel and "> " or "  ") .. tag .. " " .. tostring(it.username) .. " (" .. tostring(it.uid) .. ")"):sub(1, W0) .. "\n")
    end
    W((msg ~= "" and msg or ("entries: " .. #items)):sub(1, W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then sel = clampSel(sel - 1, #items)
      elseif k == 208 or c == 208 or ch == "j" then sel = clampSel(sel + 1, #items)
      elseif ch == "r" then msg = "" load()
      elseif ch == "n" then
        local q = ask("Search username or UID: ")
        if not q or trim(q) == "" then msg = "cancelled"
        else
          local u = pickUserScreen(trim(q), "Add friend")
          if not u then msg = "cancelled"
          else
            local d, err = api("POST", "/friends/request", { uid = u.uid })
            if not d then msg = showErr("err", err)
            else msg = (d.status == "accepted" and "now friends" or (d.status == "friends" and "already friends" or "request sent")) load() end
          end
        end
      elseif ch == "a" then
        local it = items[sel]
        if not it or it.kind ~= "in" then msg = "select an incoming request"
        else
          local d, err = api("POST", "/friends/accept", { uid = it.uid })
          if not d then msg = showErr("err", err) else msg = "accepted" load() end
        end
      elseif ch == "x" then
        local it = items[sel]
        if not it then msg = "nothing selected"
        else
          local path = it.kind == "in" and "/friends/reject" or (it.kind == "out" and "/friends/cancel" or "/friends/remove")
          local d, err = api("POST", path, { uid = it.uid })
          if not d then msg = showErr("err", err)
          else msg = (it.kind == "friend" and "friend removed" or (it.kind == "in" and "rejected" or "cancelled")) load() end
        end
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local it = items[sel]
        if it and it.kind == "in" then
          local d, err = api("POST", "/friends/accept", { uid = it.uid })
          if not d then msg = showErr("err", err) else msg = "accepted" load() end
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
    W(("Blacklist  " .. acctLine()):sub(1, W0) .. "\n")
    W("n block user  x unblock selected  r refresh  q back\n")
    if #blocks == 0 then W("(blacklist empty)\n") end
    local rows = math.max(1, H0 - 3)
    local first = math.floor((sel - 1) / rows) * rows + 1
    for i = first, math.min(#blocks, first + rows - 1) do
      local b = blocks[i]
      W(((i == sel and "> " or "  ") .. tostring(b.username) .. " (" .. tostring(b.uid) .. ")"):sub(1, W0) .. "\n")
    end
    W((msg ~= "" and msg or ("blocked: " .. #blocks)):sub(1, W0) .. "\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 200 or c == 200 or ch == "k" then sel = clampSel(sel - 1, #blocks)
      elseif k == 208 or c == 208 or ch == "j" then sel = clampSel(sel + 1, #blocks)
      elseif ch == "r" then msg = "" load()
      elseif ch == "n" then
        local q = ask("Search username or UID: ")
        if not q or trim(q) == "" then msg = "cancelled"
        else
          local u = pickUserScreen(trim(q), "Block user")
          if not u then msg = "cancelled"
          else
            local d, err = api("POST", "/blocks/add", { uid = u.uid })
            if not d then msg = showErr("err", err) else msg = "blocked " .. u.username load() end
          end
        end
      elseif ch == "x" then
        local b = blocks[sel]
        if not b then msg = "nothing selected"
        else
          local d, err = api("POST", "/blocks/remove", { uid = b.uid })
          if not d then msg = showErr("err", err) else msg = "unblocked" load() end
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
  clr()
  loadMe()
  while true do
    clr()
    W("Account\n\n")
    if not isLogin() then
      W("Status: Guest (not registered)\n")
      W("Guests can read public posts, but cannot post, comment, like or chat.\n\n")
      W("r register   l login   q back\n")
    else
      W("UID: " .. tostring(ST.uid) .. "\n")
      W("Username: " .. tostring(ST.username) .. "\n")
      if me then
        W(string.format("Friends: %d  Pending: %d  Blocks: %d\n",
          tonumber(me.friends) or 0, tonumber(me.pending_friends) or 0, tonumber(me.blocks) or 0))
      end
      W("\nn rename   o logout   r refresh   q back\n")
    end
    if msg ~= "" then W("\n" .. msg:sub(1, W0) .. "\n") end
    W("\nAccount names are unique; UID can be used as a login fallback.\n")
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif not isLogin() then
        if ch == "r" then
          local name = ask("Account name (unique): ")
          if not name or trim(name) == "" then msg = "cancelled"
          else
            local pw = ask("Password (4-64 chars): ") or ""
            local pw2 = ask("Confirm password: ") or ""
            if pw ~= pw2 then msg = "passwords do not match"
            else
              local d, err = api("POST", "/register", { username = trim(name), password = pw })
              if not d then msg = showErr("err", err)
              else applyAuth(d) msg = "registered. Your UID: " .. tostring(d.uid) loadMe() end
            end
          end
        elseif ch == "l" then
          local acct = ask("Account name (or UID): ")
          if not acct or trim(acct) == "" then msg = "cancelled"
          else
            local pw = ask("Password: ") or ""
            local d, err = api("POST", "/login", { account = trim(acct), password = pw })
            if not d then msg = showErr("err", err)
            else applyAuth(d) msg = "logged in as " .. tostring(d.username) loadMe() end
          end
        end
      else
        if ch == "r" then msg = "" loadMe()
        elseif ch == "n" then
          local name = ask("New username: ")
          if not name or trim(name) == "" then msg = "cancelled"
          else
            local d, err = api("POST", "/me/rename", { username = trim(name) })
            if not d then msg = showErr("err", err)
            else ST.username = d.username saveSession() msg = "renamed" loadMe() end
          end
        elseif ch == "o" then
          local yn = ask("Logout? (y/n): ")
          if yn and yn:lower():match("^%s*y") then clearAuth() me = nil msg = "logged out" end
        end
      end
    end
  end
end

-- ---------- main menu ----------
local function menuItems()
  local items = {
    { key = "feed", label = "Feed / Posts" },
    { key = "chat", label = "Chats (private & groups)" },
  }
  if isLogin() then
    items[#items + 1] = { key = "friends", label = "Friends" }
    items[#items + 1] = { key = "blocks", label = "Blacklist" }
  end
  items[#items + 1] = { key = "account", label = "Account (register / login)" }
  return items
end

local function mainMenu()
  local sel, msg = 1, ""
  while true do
    local items = menuItems()
    sel = clampSel(sel, #items)
    clr()
    W(("MiniOS Social  |  " .. acctLine()):sub(1, W0) .. "\n\n")
    for i, it in ipairs(items) do
      W(((i == sel and "> " or "  ") .. i .. ". " .. it.label):sub(1, W0) .. "\n")
    end
    W("\n")
    if not isLogin() then W("Guest mode: public posts only. Register in Account to post/chat.\n") end
    W("arrows select  enter open  q quit\n")
    if msg ~= "" then W((" " .. msg):sub(1, W0) .. "\n") end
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
          msg = "login required: use Account to register or login"
        else
          msg = ""
          if key == "chat" then chatMenu()
          elseif key == "friends" then friendsScreen()
          elseif key == "blocks" then blocksScreen() end
        end
      end
    end
  end
  clr()
  W("chat: closed\n")
end

-- ---------- CLI commands ----------
local function cliRegister(rest)
  local name, pw = splitTwo(rest)
  if name == "" or pw == "" then W("usage: chat register <account> <password>\n") return end
  local d, err = api("POST", "/register", { username = name, password = pw })
  if not d then W("reg err: " .. tostring(err) .. "\n") return end
  applyAuth(d)
  W("registered uid=" .. tostring(d.uid) .. " username=" .. tostring(d.username) .. "\n")
  W("session saved. Account names are unique; keep your UID as login fallback.\n")
end

local function cliLogin(rest)
  local acct, pw = splitTwo(rest)
  if acct == "" or pw == "" then W("usage: chat login <account|uid> <password>\n") return end
  local d, err = api("POST", "/login", { account = acct, password = pw })
  if not d then W("login err: " .. tostring(err) .. "\n") return end
  applyAuth(d)
  W("logged in uid=" .. tostring(d.uid) .. " username=" .. tostring(d.username) .. "\n")
end

local function cliFeed(rest)
  local scope = trim(rest):lower()
  if scope == "" then scope = "all" end
  local d, err = api("GET", "/posts?scope=" .. urlq(scope) .. "&limit=50")
  if not d then W("feed err: " .. tostring(err) .. "\n") return end
  local posts = d.posts or {}
  if #posts == 0 then W("(no posts)\n") return end
  for _, p in ipairs(posts) do printPost(p, false) end
end

local function cliPost(rest)
  local first, txt = splitTwo(rest)
  local vis = "public"
  if first:lower() == "public" then txt = trim(txt)
  elseif first:lower() == "friends" then vis = "friends" txt = trim(txt)
  else txt = trim(rest) end
  if txt == "" then W("usage: chat post [public|friends] <text>\n") return end
  local d, err = api("POST", "/posts", { content = txt, visibility = vis })
  if not d then W("post err: " .. tostring(err) .. "\n") return end
  W("ok #" .. tostring(d.id) .. " [" .. vis .. "]\n")
end

local function cliView(rest)
  local id = tonumber(firstToken(rest))
  if not id then W("usage: chat view <id>\n") return end
  local d, err = api("GET", "/posts/" .. tostring(math.floor(id)))
  if not d then W("view err: " .. tostring(err) .. "\n") return end
  printPost(d.post, true)
  local cs = d.comments or {}
  W("comments: " .. #cs .. "\n")
  for _, c in ipairs(cs) do
    W(string.format("  %s (%s): %s\n", tostring(c.username), tostring(c.uid), oneLine(mdInline(c.content))))
  end
end

local function cliLike(rest)
  local id = tonumber(firstToken(rest))
  if not id then W("usage: chat like <post-id>\n") return end
  local d, err = api("POST", "/posts/" .. tostring(math.floor(id)) .. "/like", {})
  if not d then W("like err: " .. tostring(err) .. "\n") return end
  W((d.liked and "liked" or "unliked") .. " count=" .. tostring(d.like_count) .. "\n")
end

local function cliComment(rest)
  local idtxt, txt = splitTwo(rest)
  local id = tonumber(idtxt)
  if not id or trim(txt) == "" then W("usage: chat comment <id> <text>\n") return end
  local d, err = api("POST", "/posts/" .. tostring(math.floor(id)) .. "/comments", { content = txt })
  if not d then W("comment err: " .. tostring(err) .. "\n") return end
  W("ok comment #" .. tostring(d.id) .. "\n")
end

local function cliUsers(rest)
  local q = trim(rest)
  if q == "" then W("usage: chat users <query>\n") return end
  local d, err = api("GET", "/users?q=" .. urlq(q))
  if not d then W("users err: " .. tostring(err) .. "\n") return end
  local us = d.users or {}
  if #us == 0 then W("(none)\n") return end
  for _, u in ipairs(us) do W(tostring(u.username) .. " (" .. tostring(u.uid) .. ")\n") end
end

local function cliFriends()
  local d, err = api("GET", "/friends")
  if not d then W("friends err: " .. tostring(err) .. "\n") return end
  W("friends:\n")
  for _, f in ipairs(d.friends or {}) do W("  " .. tostring(f.username) .. " (" .. tostring(f.uid) .. ")\n") end
  W("incoming:\n")
  for _, f in ipairs(d.incoming or {}) do W("  " .. tostring(f.username) .. " (" .. tostring(f.uid) .. ")\n") end
  W("outgoing:\n")
  for _, f in ipairs(d.outgoing or {}) do W("  " .. tostring(f.username) .. " (" .. tostring(f.uid) .. ")\n") end
end

local function cliBlocks()
  local d, err = api("GET", "/blocks")
  if not d then W("blocks err: " .. tostring(err) .. "\n") return end
  local bs = d.blocks or {}
  if #bs == 0 then W("(blacklist empty)\n") return end
  for _, b in ipairs(bs) do W(tostring(b.username) .. " (" .. tostring(b.uid) .. ")\n") end
end

local function cliGroups(rest)
  local sub, rest2 = rest:match("^%s*(%S*)%s*(.*)$")
  sub = (sub or ""):lower()
  rest2 = rest2 or ""
  if sub == "" or sub == "groups" then
    local d, err = api("GET", "/groups")
    if not d then W("groups err: " .. tostring(err) .. "\n") return end
    for _, gr in ipairs(d.groups or {}) do
      W(string.format("#%d %s members:%d last:%s\n", tonumber(gr.id) or 0,
        tostring(gr.name), tonumber(gr.member_count) or 0, oneLine(gr.last_message or "")))
    end
    return
  end
  if sub == "gnew" or sub == "create" then
    local name = trim(rest2)
    if name == "" then W("usage: chat gnew <name>\n") return end
    local d, err = api("POST", "/groups", { name = name })
    if not d then W("gnew err: " .. tostring(err) .. "\n") else W("ok group #" .. tostring(d.id) .. "\n") end
    return
  end
  if sub == "ginfo" then
    local id = tonumber(firstToken(rest2))
    if not id then W("usage: chat ginfo <id>\n") return end
    local d, err = api("GET", "/groups/" .. tostring(math.floor(id)))
    if not d then W("ginfo err: " .. tostring(err) .. "\n") return end
    local gr = d.group
    W("#" .. tostring(gr.id) .. " " .. tostring(gr.name) .. " owner=" .. tostring(gr.owner_uid) .. "\n")
    for _, m in ipairs(gr.members or {}) do
      W(string.format("  %s [%s] (%s)\n", tostring(m.username), tostring(m.role), tostring(m.uid)))
    end
    return
  end
  if sub == "gadd" or sub == "gremove" then
    local idtxt, uid = splitTwo(rest2)
    local id = tonumber(idtxt)
    if not id or trim(uid) == "" then W("usage: chat " .. sub .. " <id> <uid>\n") return end
    local path = "/groups/" .. tostring(math.floor(id)) .. (sub == "gadd" and "/members/add" or "/members/remove")
    local d, err = api("POST", path, { uid = trim(uid):upper() })
    if not d then W(sub .. " err: " .. tostring(err) .. "\n") else W("ok\n") end
    return
  end
  if sub == "gleave" then
    local id = tonumber(firstToken(rest2))
    if not id then W("usage: chat gleave <id>\n") return end
    local d, err = api("POST", "/groups/" .. tostring(math.floor(id)) .. "/leave", {})
    if not d then W("gleave err: " .. tostring(err) .. "\n") else W("ok\n") end
    return
  end
  if sub == "gmsgs" then
    local idtxt, after = splitTwo(rest2)
    local id = tonumber(idtxt)
    if not id then W("usage: chat gmsgs <id> [after-id]\n") return end
    local path = "/groups/" .. tostring(math.floor(id)) .. "/messages"
    if tonumber(after) and tonumber(after) > 0 then path = path .. "?after=" .. tostring(math.floor(tonumber(after))) end
    local d, err = api("GET", path)
    if not d then W("gmsgs err: " .. tostring(err) .. "\n") return end
    printMessages(d.messages)
    return
  end
  if sub == "gsend" then
    local idtxt, txt = splitTwo(rest2)
    local id = tonumber(idtxt)
    if not id or trim(txt) == "" then W("usage: chat gsend <id> <text>\n") return end
    local d, err = api("POST", "/groups/" .. tostring(math.floor(id)) .. "/messages", { content = txt })
    if not d then W("gsend err: " .. tostring(err) .. "\n") else W("ok #" .. tostring(d.id) .. "\n") end
    return
  end
  W("usage: chat groups | gnew <name> | ginfo <id> | gadd <id> <uid> | gremove <id> <uid> | gleave <id> | gmsgs <id> [after] | gsend <id> <text>\n")
end

local function cliChats(rest)
  local sub, rest2 = rest:match("^%s*(%S*)%s*(.*)$")
  sub = (sub or ""):lower()
  rest2 = rest2 or ""
  if sub == "chats" then
    local d, err = api("GET", "/chats")
    if not d then W("chats err: " .. tostring(err) .. "\n") return end
    for _, c in ipairs(d.chats or {}) do
      W(string.format("%s (%s) unread:%d last:%s\n", tostring(c.username), tostring(c.uid),
        tonumber(c.unread) or 0, oneLine(c.last_message or "")))
    end
    return
  end
  if sub == "pm" then
    local uid, txt = splitTwo(rest2)
    if uid == "" or trim(txt) == "" then W("usage: chat pm <uid> <text>\n") return end
    local d, err = api("POST", "/private/" .. urlq(uid:upper()) .. "/messages", { content = txt })
    if not d then W("pm err: " .. tostring(err) .. "\n") else W("ok #" .. tostring(d.id) .. "\n") end
    return
  end
  if sub == "msgs" then
    local uid, after = splitTwo(rest2)
    if uid == "" then W("usage: chat msgs <uid> [after-id]\n") return end
    local path = "/private/" .. urlq(uid:upper()) .. "/messages"
    if tonumber(after) and tonumber(after) > 0 then path = path .. "?after=" .. tostring(math.floor(tonumber(after))) end
    local d, err = api("GET", path)
    if not d then W("msgs err: " .. tostring(err) .. "\n") return end
    printMessages(d.messages)
    return
  end
  W("usage: chat chats | pm <uid> <text> | msgs <uid> [after]\n")
end

local function cliHelp()
  W("chat - MiniOS social (server: " .. ST.base .. ")\n")
  W("markdown: **bold**, *italic*, `code`, # headings, lists, > quotes, ``` blocks, [links](url)\n")
  W("account: register <account> <pw> | login <account|uid> <pw> | logout | whoami | server [url]\n")
  W("feed: feed [public|friends|all|mine] | post [public|friends] <text> | view <id> | like <id> | comment <id> <text> | delete <id>\n")
  W("users: users <query> | user <uid> | friends | addfriend <uid> | accept <uid> | reject <uid> | cancel <uid> | unfriend <uid>\n")
  W("blocks: blocks | block <uid> | unblock <uid>\n")
  W("groups: groups | gnew <name> | ginfo <id> | gadd <id> <uid> | gremove <id> <uid> | gleave <id> | gmsgs <id> [after] | gsend <id> <text>\n")
  W("chat: chats | pm <uid> <text> | msgs <uid> [after]\n")
end

D.chat = function(a)
  local sub, rest = (a or ""):match("^%s*(%S*)%s*(.*)$")
  sub = (sub or ""):lower()
  rest = rest or ""
  if sub == "" then mainMenu() return end
  if sub == "help" or sub == "-h" or sub == "--help" then cliHelp()
  elseif sub == "server" then
    local u = trim(rest)
    if u == "" then W(ST.base .. "\n")
    elseif u == "default" then ST.base = DEFAULT_BASE saveServer() W("server=" .. ST.base .. "\n")
    else ST.base = u:gsub("/+$", "") saveServer() W("server=" .. ST.base .. "\n") end
  elseif sub == "register" or sub == "reg" then cliRegister(rest)
  elseif sub == "login" then cliLogin(rest)
  elseif sub == "logout" then clearAuth() W("logged out (guest mode)\n")
  elseif sub == "whoami" or sub == "me" then
    if not isLogin() then W("guest\n")
    else
      local d, err = api("GET", "/me")
      if not d then W("me err: " .. tostring(err) .. "\n")
      else
        W(string.format("uid=%s username=%s friends=%d pending=%d blocks=%d\n",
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
    if not id then W("usage: chat delete <id>\n") return end
    local d, err = api("POST", "/posts/" .. tostring(math.floor(id)) .. "/delete", {})
    if not d then W("delete err: " .. tostring(err) .. "\n") else W("ok\n") end
  elseif sub == "users" then cliUsers(rest)
  elseif sub == "user" then
    local uid = firstToken(rest):upper()
    if uid == "" then W("usage: chat user <uid>\n") return end
    local d, err = api("GET", "/users/" .. urlq(uid))
    if not d then W("user err: " .. tostring(err) .. "\n")
    else
      W(string.format("%s (%s) joined=%s", tostring(d.username), tostring(d.uid), fdate(d.created_at)))
      if d.is_friend then W(" friend") end
      if d.is_blocked then W(" blocked") end
      W("\n")
    end
  elseif sub == "friends" then cliFriends()
  elseif sub == "addfriend" or sub == "accept" or sub == "reject" or sub == "cancel" or sub == "unfriend" then
    local uid = firstToken(rest):upper()
    if uid == "" then W("usage: chat " .. sub .. " <uid>\n") return end
    local map = { addfriend = "request", accept = "accept", reject = "reject", cancel = "cancel", unfriend = "remove" }
    local d, err = api("POST", "/friends/" .. map[sub], { uid = uid })
    if not d then W(sub .. " err: " .. tostring(err) .. "\n")
    else W("ok" .. (d.status and (" " .. d.status) or "") .. "\n") end
  elseif sub == "blocks" then cliBlocks()
  elseif sub == "block" or sub == "unblock" then
    local uid = firstToken(rest):upper()
    if uid == "" then W("usage: chat " .. sub .. " <uid>\n") return end
    local d, err = api("POST", "/blocks/" .. (sub == "block" and "add" or "remove"), { uid = uid })
    if not d then W(sub .. " err: " .. tostring(err) .. "\n") else W("ok\n") end
  elseif sub == "groups" or sub == "gnew" or sub == "ginfo" or sub == "gadd" or sub == "gremove" or sub == "gleave" or sub == "gmsgs" or sub == "gsend" then
    cliGroups(a)
  elseif sub == "chats" or sub == "pm" or sub == "msgs" then
    cliChats(a)
  else
    W("unknown command. try: chat help\n")
  end
end
