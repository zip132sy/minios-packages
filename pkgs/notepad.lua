-- notepad 1.6 - full-screen notepad with open/save and UTF-8/Chinese input (adds: notepad; deps: ui)
local realG = fd("gpu")
if not realG then return end
local u = unicode or {
  len = function(s) return #s end,
  sub = function(s, i, j) return s:sub(i, j) end,
  char = function(c) return string.char(c) end,
}
local W0, H0 = realG.getResolution()
local g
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

local rows = math.max(1, H0 - 2)
local T = { "" }
local cy, cx, top, hoff = 1, 1, 1, 0
local fn = ""
local dirty = false
local msg = ""
local WHITE, BLACK = 0xFFFFFF, 0

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  return c, k
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local function utf8char(code)
  if code < 0x80 then return string.char(code) end
  if code < 0x800 then return string.char(0xC0 + math.floor(code / 0x40), 0x80 + (code % 0x40)) end
  if code < 0x10000 then return string.char(0xE0 + math.floor(code / 0x1000), 0x80 + (math.floor(code / 0x40) % 0x40), 0x80 + (code % 0x40)) end
  return string.char(0xF0 + math.floor(code / 0x40000), 0x80 + (math.floor(code / 0x1000) % 0x40), 0x80 + (math.floor(code / 0x40) % 0x40), 0x80 + (code % 0x40))
end

local function isInputChar(c)
  return type(c) == "number" and c >= 32 and c ~= 127 and c <= 0x10FFFF and not (c >= 0xD800 and c <= 0xDFFF)
end

local function popchar(s)
  if s == "" then return s end
  local i = #s
  while i > 1 do
    local b = s:byte(i)
    if b and b >= 0x80 and b < 0xC0 then i = i - 1 else break end
  end
  return s:sub(1, i - 1)
end

local function split(d)
  local t = {}
  if d == "" then t[1] = "" return t end
  local p = 1
  while true do
    local i = d:find("\n", p, true)
    if not i then t[#t + 1] = d:sub(p) return t end
    t[#t + 1] = d:sub(p, i - 1)
    p = i + 1
    if p > #d then t[#t + 1] = "" return t end
  end
end

local function line() return T[cy] or "" end

local function norm()
  local n = u.len(line())
  if cx < 1 then cx = 1 elseif cx > n + 1 then cx = n + 1 end
end

local function scroll()
  if cy < top then top = cy end
  if cy > top + rows - 1 then top = cy - rows + 1 end
  if top < 1 then top = 1 end
  local l = line()
  while hoff < cx - 1 and strw(u.sub(l, hoff + 1, cx - 1)) + 1 > W0 do
    hoff = hoff + 1
  end
  if cx <= hoff then hoff = cx - 1 end
  if hoff < 0 then hoff = 0 end
end

local function bar(s)
  g.setBackground(WHITE) g.setForeground(BLACK)
  g.set(1, H0, cut(s .. string.rep(" ", W0), W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
  g.flush()
end

local function redraw()
  g.setBackground(BLACK) g.setForeground(WHITE)
  g.fill(1, 1, W0, H0, " ")
  for i = 0, rows - 1 do
    local n = top + i
    if n > #T then break end
    local l = T[n]
    if l and #l > 0 then g.set(1, i + 1, cut(u.sub(l, hoff + 1), W0)) end
  end
  local name = fn == "" and TR("[No Name]", "[未命名]") or fn
  local left = " " .. name .. (dirty and TR(" [Modified]", " [已修改]") or "")
  local right = cy .. "," .. cx .. " "
  local pad = W0 - strw(left) - strw(right)
  if pad < 0 then pad = 0 end
  g.setBackground(WHITE) g.setForeground(BLACK)
  g.set(1, H0 - 1, cut(left .. string.rep(" ", pad) .. right, W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
  local hint = TR(" F9: menu   arrows/enter/backspace edit", " F9: 菜单   方向键/回车/退格 编辑")
  if msg ~= "" then hint = hint .. "   " .. msg end
  g.set(1, H0, cut(hint, W0))
  local sy = cy - top + 1
  if sy >= 1 and sy <= rows then
    local sx = strw(u.sub(line(), hoff + 1, cx - 1)) + 1
    if sx >= 1 and sx <= W0 then
      local ch = u.sub(line(), cx, cx)
      if ch == "" then ch = " " end
      g.setBackground(WHITE) g.setForeground(BLACK)
      g.set(sx, sy, ch)
      g.setBackground(BLACK) g.setForeground(WHITE)
    end
  end
  g.flush()
end

local function ask(label, init)
  local s = init or ""
  local function d()
    bar(" " .. label .. s)
  end
  d()
  while true do
    local c, k = pk()
    if k == 28 or k == 156 or c == 28 or c == 13 then return s end
    if k == 67 or k == 1 or c == 1 or c == 27 then return nil end
    if k == 14 or c == 14 or c == 8 or c == 127 then
      if s ~= "" then s = popchar(s) d() end
    elseif isInputChar(c) then
      s = s .. utf8char(c) d()
    end
  end
end

local function confirm()
  bar(TR(" Save changes? (y/n/c) ", " 保存更改? (y/n/c) "))
  while true do
    local c, k = pk()
    local ch = chof(c)
    if ch == "y" or ch == "n" or ch == "c" then return ch end
    if k == 67 or k == 1 or c == 1 or c == 27 then return "c" end
  end
end

local function mkdirp(p)
  local d = p:match("^(.*)/[^/]+$")
  if not d or d == "" then return end
  local cur = ""
  for s in d:gmatch("[^/]+") do
    cur = cur .. "/" .. s
    if not fs.isDirectory(cur) then pcall(fs.makeDirectory, cur) end
  end
end

local function saveAs(name)
  if not name or name == "" then return false end
  local p = A(name)
  mkdirp(p)
  local d = table.concat(T, "\n")
  if V(p, d) then
    fn = p dirty = false msg = TR("saved ", "已保存 ") .. p .. " (" .. #d .. TR("B", "字节") .. ")"
    return true
  end
  msg = TR("save failed: ", "保存失败: ") .. p
  return false
end

local function loadFile(name)
  local p = A(name)
  local d = R(p)
  fn = p dirty = false top, hoff = 1, 0 cy, cx = 1, 1
  msg = ""
  if d then
    T = split(d)
    msg = TR("opened ", "已打开 ") .. p .. " (" .. #d .. TR("B", "字节") .. ")"
  else
    T = { "" }
    msg = TR("new file: ", "新文件: ") .. p
  end
end

local function newBuf()
  T = { "" } fn = "" dirty = false
  cy, cx, top, hoff = 1, 1, 1, 0
  msg = TR("new buffer", "新缓冲区")
end

local function manage()
  bar(TR(" F9 menu: s save  a save as  o open  n new  q quit  c cancel", " F9 菜单: s 保存  a 另存为  o 打开  n 新建  q 退出  c 取消"))
  while true do
    local c, k = pk()
    local ch = chof(c)
    if k == 67 or k == 1 or c == 1 or c == 27 or ch == "c" then return "stay" end
    if ch == "s" then
      if fn == "" then
        local n = ask(TR("Save as: ", "另存为: "), "")
        if n and n ~= "" then saveAs(n) end
      else saveAs(fn) end
      return "stay"
    elseif ch == "a" then
      local n = ask(TR("Save as: ", "另存为: "), fn)
      if n and n ~= "" then saveAs(n) end
      return "stay"
    elseif ch == "o" then
      local r = "n"
      if dirty then r = confirm() end
      if r == "y" then
        if not saveAs(fn) then return "stay" end
      elseif r == "c" then return "stay" end
      local n = ask(TR("Open: ", "打开: "), fn)
      if n and n ~= "" then loadFile(n) end
      return "stay"
    elseif ch == "n" then
      local r = "n"
      if dirty then r = confirm() end
      if r == "y" then
        if not saveAs(fn) then return "stay" end
      elseif r == "c" then return "stay" end
      newBuf()
      return "stay"
    elseif ch == "q" then
      if not dirty then return "quit" end
      local r = confirm()
      if r == "y" then
        if fn == "" then
          local n = ask(TR("Save as: ", "另存为: "), "")
          if n and n ~= "" and saveAs(n) then return "quit" end
          return "stay"
        end
        if saveAs(fn) then return "quit" end
        return "stay"
      elseif r == "n" then return "quit" end
      return "stay"
    end
  end
end

local function insertStr(s)
  local l = line()
  T[cy] = u.sub(l, 1, cx - 1) .. s .. u.sub(l, cx)
  cx = cx + u.len(s) dirty = true
end

D.notepad = function(a)
  g = UI.canvas()
  local arg = (a or ""):match("^%s*(.-)%s*$")
  loadFile(arg ~= "" and arg or "/notes.txt")
  local need = true
  while true do
    if need then
      scroll()
      redraw()
      need = false
    end
    local c, k = pk(0.1)
    if c or k then
      msg = ""
      local quit = false
      if k == 67 or k == 1 or c == 1 or c == 27 then
        if manage() == "quit" then quit = true end
      elseif k == 200 or c == 200 then
        if cy > 1 then cy = cy - 1 end
      elseif k == 208 or c == 208 then
        if cy < #T then cy = cy + 1 end
      elseif k == 203 or c == 203 then
        if cx > 1 then cx = cx - 1
        elseif cy > 1 then cy = cy - 1 cx = u.len(line()) + 1 end
      elseif k == 205 or c == 205 then
        if cx <= u.len(line()) then cx = cx + 1
        elseif cy < #T then cy = cy + 1 cx = 1 end
      elseif k == 199 or c == 199 then
        cx = 1
      elseif k == 207 or c == 207 then
        cx = u.len(line()) + 1
      elseif k == 201 or c == 201 then
        cy = math.max(1, cy - rows)
      elseif k == 209 or c == 209 then
        cy = math.min(#T, cy + rows)
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        local l = line()
        T[cy] = u.sub(l, 1, cx - 1)
        table.insert(T, cy + 1, u.sub(l, cx))
        cy = cy + 1 cx = 1 dirty = true
      elseif k == 14 or c == 14 or c == 8 or c == 127 then
        if cx > 1 then
          local l = line()
          T[cy] = u.sub(l, 1, cx - 2) .. u.sub(l, cx)
          cx = cx - 1 dirty = true
        elseif cy > 1 then
          local prev = T[cy - 1]
          cx = u.len(prev) + 1
          T[cy - 1] = prev .. line()
          table.remove(T, cy)
          cy = cy - 1 dirty = true
        end
      elseif k == 211 or c == 211 then
        local l = line()
        if cx <= u.len(l) then
          T[cy] = u.sub(l, 1, cx - 1) .. u.sub(l, cx + 1)
          dirty = true
        elseif cy < #T then
          T[cy] = l .. T[cy + 1]
          table.remove(T, cy + 1)
          dirty = true
        end
      elseif k == 15 or c == 9 then
        insertStr("  ")
      elseif isInputChar(c) then
        insertStr(utf8char(c))
      end
      if not quit then
        norm()
        need = true
      else
        break
      end
    end
  end
  g.setBackground(BLACK) g.setForeground(WHITE)
  if UI and UI.clear then UI.clear() else L() end
  W(TR("notepad: closed ", "记事本: 已关闭 ") .. (fn == "" and TR("buffer", "缓冲区") or fn) .. "\n")
end
