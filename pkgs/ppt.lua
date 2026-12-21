-- ppt 1.4 - slide deck editor and presenter (adds: ppt; deps: ui)
-- Usage: ppt [file]   (# title, - bullet, > subtitle, --- separates slides, F5 presents)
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

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  return c, k
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local WHITE, BLACK = 0xFFFFFF, 0
local rows = math.max(1, H0 - 2)
local T = { "" }
local cy, cx, top, hoff = 1, 1, 1, 0
local fn = ""
local dirty = false
local msg = ""
local mono = false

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
  if cx - hoff > W0 then hoff = cx - W0 end
  if cx <= hoff then hoff = cx - 1 end
  if hoff < 0 then hoff = 0 end
end

local function bar(s)
  g.setBackground(WHITE) g.setForeground(BLACK)
  g.set(1, H0, cut(s .. string.rep(" ", W0), W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
end

local function parseSlides()
  local slides = {}
  local cur = nil
  local function newSlide()
    cur = { title = "", subtitle = "", bullets = {} }
    slides[#slides + 1] = cur
  end
  for _, raw in ipairs(T) do
    local l = tostring(raw or ""):match("^%s*(.-)%s*$")
    if l == "---" then
      cur = nil
    elseif l ~= "" then
      if not cur then newSlide() end
      if l:match("^#%s") then
        local txt = l:gsub("^#%s*", "")
        if cur.title == "" then cur.title = txt
        else cur.bullets[#cur.bullets + 1] = txt end
      elseif l:match("^##%s") then
        local txt = l:gsub("^##%s*", "")
        if cur.subtitle == "" then cur.subtitle = txt
        else cur.bullets[#cur.bullets + 1] = txt end
      elseif l:match("^%-%s") or l:match("^%*%s") then
        cur.bullets[#cur.bullets + 1] = l:gsub("^[-*]%s", "")
      elseif l:match("^>%s?") then
        cur.subtitle = l:gsub("^>%s?", "")
      else
        cur.bullets[#cur.bullets + 1] = l
      end
    end
  end
  return slides
end

local function wrapPlain(text, maxW)
  local cs = {}
  for ch in tostring(text or ""):gmatch(".[\128-\191]*") do cs[#cs + 1] = ch end
  local lines, cur, curW = {}, {}, 0
  local function pushCur()
    lines[#lines + 1] = table.concat(cur)
    cur = {}
    curW = 0
  end
  for _, ch in ipairs(cs) do
    local w = strw(ch)
    if curW + w > maxW and #cur > 0 then
      local sp
      for k = #cur, 1, -1 do
        if cur[k] == " " then sp = k break end
      end
      if sp and sp > 1 then
        local first = {}
        for k = 1, sp - 1 do first[#first + 1] = cur[k] end
        lines[#lines + 1] = table.concat(first)
        local rest = {}
        for k = sp + 1, #cur do rest[#rest + 1] = cur[k] end
        cur = rest
        curW = 0
        for _, r in ipairs(cur) do curW = curW + strw(r) end
      else
        pushCur()
      end
      if curW + w > maxW and #cur > 0 then pushCur() end
    end
    if not (#cur == 0 and ch == " ") then
      cur[#cur + 1] = ch
      curW = curW + w
    end
  end
  if #cur > 0 or #lines == 0 then lines[#lines + 1] = table.concat(cur) end
  return lines
end

-- ---------- presentation ----------

local BG, FG_TITLE, FG_ACCENT, FG_TEXT, FG_SUB, FG_MUTED = 0x0B1220, 0xFFD166, 0x5C9CFF, 0xE6EDF3, 0x9CDCFE, 0x9CA3AF

local function drawSlide(slide, idx, total)
  -- Low depth / monochrome screens: black background, white text, inverse
  -- only where needed; layout (centering, underline, bullets) keeps structure.
  local function fc(c)
    if mono then return WHITE end
    return c
  end
  if mono then
    g.setBackground(BLACK) g.setForeground(WHITE)
  else
    g.setBackground(BG) g.setForeground(FG_TEXT)
  end
  g.fill(1, 1, W0, H0, " ")
  local title = slide.title ~= "" and slide.title or TR("(untitled)", "(无标题)")
  local subtitle = slide.subtitle
  local bullets = slide.bullets
  local titleRows = wrapPlain(title, math.max(8, W0 - 4))
  local function underline(row)
    local maxw = 0
    for _, l in ipairs(titleRows) do
      if strw(l) > maxw then maxw = strw(l) end
    end
    local linew = math.min(math.max(4, maxw), W0 - 4)
    g.setForeground(fc(FG_ACCENT))
    g.set(math.max(1, math.floor((W0 - linew) / 2) + 1), row, string.rep("-", linew))
  end
  if #bullets == 0 then
    local subRows = subtitle ~= "" and wrapPlain(subtitle, math.max(8, W0 - 6)) or {}
    local totalRows = #titleRows + 1 + (subtitle ~= "" and (#subRows + 1) or 0)
    local row = math.max(2, math.floor((H0 - totalRows) / 2) + 1)
    g.setForeground(fc(FG_TITLE))
    for _, l in ipairs(titleRows) do
      local x = math.max(1, math.floor((W0 - strw(l)) / 2) + 1)
      g.set(x, row, cut(l, W0))
      row = row + 1
    end
    underline(row)
    row = row + 2
    if subtitle ~= "" then
      g.setForeground(fc(FG_SUB))
      for _, l in ipairs(subRows) do
        local x = math.max(1, math.floor((W0 - strw(l)) / 2) + 1)
        g.set(x, row, cut(l, W0))
        row = row + 1
      end
    end
  else
    local row = 2
    g.setForeground(fc(FG_TITLE))
    for _, l in ipairs(titleRows) do
      local x = math.max(1, math.floor((W0 - strw(l)) / 2) + 1)
      g.set(x, row, cut(l, W0))
      row = row + 1
    end
    underline(row)
    row = row + 2
    local maxRow = H0 - 1
    local leftX = 4
    local textX = 7
    local width = math.max(8, W0 - textX - 2)
    local overflow = false
    for _, b in ipairs(bullets) do
      local wrapped = wrapPlain(b, width)
      for li, l in ipairs(wrapped) do
        if row > maxRow then overflow = true break end
        if li == 1 then
          g.setForeground(fc(FG_ACCENT))
          g.set(leftX, row, "-")
        end
        g.setForeground(fc(FG_TEXT))
        g.set(textX, row, cut(l, width))
        row = row + 1
      end
      if overflow then break end
      row = row + 1
    end
    if overflow and maxRow >= 1 then
      g.setForeground(fc(FG_MUTED))
      g.set(textX, maxRow, "...")
    end
  end
  g.setForeground(fc(FG_MUTED))
  g.set(1, H0, cut(TR("left/right switch   e edit   q/F9 back", "左右键切换   e 编辑   q/F9 返回"), W0))
  local counter = string.format("%d / %d", idx, total)
  g.setForeground(fc(FG_ACCENT))
  g.set(math.max(1, W0 - #counter), H0, counter)
  g.setBackground(BLACK) g.setForeground(WHITE)
  g.flush()
end

local function present(slides)
  if #slides == 0 then return end
  local idx = 1
  drawSlide(slides[idx], idx, #slides)
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 67 or k == 1 or c == 1 or c == 27 or ch == "q" or ch == "e" then break end
      local moved = false
      local nextKey = k == 205 or c == 205 or k == 208 or c == 208 or k == 209 or c == 32 or k == 57 or ch == "d" or ch == "s"
      local prevKey = k == 203 or c == 203 or k == 200 or c == 200 or k == 201 or ch == "a" or ch == "w"
      if nextKey then
        if idx < #slides then idx = idx + 1 moved = true end
      elseif prevKey then
        if idx > 1 then idx = idx - 1 moved = true end
      elseif k == 199 then
        if idx ~= 1 then idx = 1 moved = true end
      elseif k == 207 then
        if idx ~= #slides then idx = #slides moved = true end
      end
      if moved then drawSlide(slides[idx], idx, #slides) end
    end
  end
  g.setBackground(BLACK) g.setForeground(WHITE)
end

-- ---------- editor ----------

local function lineColor(l)
  if mono then return WHITE end
  if l:match("^#%s") then return 0xFFD166 end
  if l == "---" then return 0x5C9CFF end
  if l:match("^%-%s") or l:match("^%*%s") then return 0xDDDDDD end
  if l:match("^>%s") then return 0x9CA3AF end
  return WHITE
end

local function redraw()
  g.setBackground(BLACK) g.setForeground(WHITE)
  g.fill(1, 1, W0, H0, " ")
  for i = 0, rows - 1 do
    local n = top + i
    if n > #T then break end
    local l = T[n] or ""
    if #l > 0 then
      g.setForeground(lineColor(l))
      g.set(1, i + 1, u.sub(l, hoff + 1, hoff + W0))
    end
  end
  g.setBackground(BLACK) g.setForeground(WHITE)
  local name = fn == "" and TR("[No Name]", "[未命名]") or fn
  local left = " " .. name .. (dirty and TR(" [Modified]", " [已修改]") or "")
  local right = string.format(TR("%d,%d  Slides: %d ", "%d,%d  页数: %d "), cy, cx, #parseSlides())
  local pad = W0 - strw(left) - strw(right)
  if pad < 0 then pad = 0 end
  g.setBackground(WHITE) g.setForeground(BLACK)
  g.set(1, H0 - 1, cut(left .. string.rep(" ", pad) .. right, W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
  local hint = TR(" F9: menu   F5: present   arrows/enter/backspace edit",
    " F9: 菜单   F5: 演示   方向键/回车/退格 编辑")
  if msg ~= "" then hint = hint .. "   " .. msg end
  g.set(1, H0, cut(hint, W0))
  local sy = cy - top + 1
  if sy >= 1 and sy <= rows then
    local sx = cx - hoff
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
  local function d() bar(" " .. label .. s) end
  d()
  while true do
    local c, k = pk()
    if k == 28 or k == 156 or c == 28 or c == 13 then return s end
    if k == 67 or k == 1 or c == 1 or c == 27 then return nil end
    if k == 14 or c == 14 or c == 8 or c == 127 then
      if #s > 0 then s = s:sub(1, -2) d() end
    elseif c and c >= 32 and c < 127 then
      s = s .. string.char(c) d()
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
  bar(TR(" F9 menu: s save  a save as  o open  n new  p present  q quit  c cancel",
    " F9 菜单: s 保存  a 另存为  o 打开  n 新建  p 演示  q 退出  c 取消"))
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
    elseif ch == "p" then
      local slides = parseSlides()
      if #slides > 0 then present(slides)
      else msg = TR("no slides: use '# title' and '- bullet', separate with ---",
        "没有幻灯片：使用 '# 标题' 和 '- 要点'，用 --- 分页") end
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

D.ppt = function(a)
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  local arg = (a or ""):match("^%s*(.-)%s*$")
  loadFile(arg ~= "" and arg or "/slides.ppt")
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
      elseif k == 63 then
        local slides = parseSlides()
        if #slides > 0 then present(slides)
        else msg = TR("no slides: use '# title' and '- bullet', separate with ---",
          "没有幻灯片：使用 '# 标题' 和 '- 要点'，用 --- 分页") end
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
      elseif c and c >= 32 and c < 127 then
        insertStr(string.char(c))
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
  W(TR("ppt: closed ", "ppt: 已关闭 ") .. (fn == "" and TR("buffer", "缓冲区") or fn) .. "\n")
end
