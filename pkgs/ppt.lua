-- ppt 1.5 - practical terminal slide deck editor and presenter (adds: ppt; deps: ui)
-- Usage: ppt [file]   (default /slides.ppt; slides are separated by ---)
-- Markup: # title, ## subtitle, - bullet (indent for sub-bullets), 1. numbered item,
--         > quote, ``` code block, @layout: title|content, @theme: midnight|ocean|amber
-- Editor: F9 menu, F5 present from current slide, F6 insert slide break,
--         F7 duplicate slide, F8 slide overview, arrows/enter/backspace edit
-- Presenter: left/right page, up/down scroll, Tab overview, T theme, E edit, Q back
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

local function bg(c) if g and g.setBackground then g.setBackground(c) end end
local function fg(c) if g and g.setForeground then g.setForeground(c) end end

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

local function trim(s)
  return tostring(s or ""):match("^%s*(.-)%s*$")
end

local WHITE, BLACK = 0xFFFFFF, 0
local mono = false

-- ---------- themes ----------
local THEME_ORDER = { "midnight", "ocean", "amber" }
local THEMES = {
  midnight = { bg = 0x0B1220, border = 0x5C9CFF, title = 0xFFD166, accent = 0x5C9CFF,
    text = 0xE6EDF3, sub = 0x9CDCFE, muted = 0x9CA3AF, code = 0x7EE787,
    barBg = 0xFFD166, barFg = 0x0B1220 },
  ocean = { bg = 0x06202E, border = 0x2E8CA6, title = 0x7FE7C4, accent = 0x53C7F0,
    text = 0xE8F7FF, sub = 0xB9E6F2, muted = 0x8DB8C8, code = 0xFFE08A,
    barBg = 0x53C7F0, barFg = 0x06202E },
  amber = { bg = 0x1F1206, border = 0x8A5A2B, title = 0xFFC857, accent = 0xFF8C42,
    text = 0xFFF2E0, sub = 0xFFD9A0, muted = 0xC9A98A, code = 0xA8E6CF,
    barBg = 0xFFC857, barFg = 0x1F1206 },
}
local themeName, theme = "midnight", THEMES.midnight

local function tc(key)
  if mono then return WHITE end
  return theme[key] or WHITE
end

local function applyThemeRuntime(name)
  themeName = (name and THEMES[name]) and name or "midnight"
  theme = THEMES[themeName]
end

-- ---------- editor state ----------
local rows = math.max(1, H0 - 2)
local T = { "" }
local cy, cx, top, hoff = 1, 1, 1, 0
local fn = ""
local dirty = false
local msg = ""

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
end

-- ---------- deck parsing ----------
local function parseSlides()
  local slides = {}
  local cur, pendingLayout, inCode = nil, nil, false
  local function newSlide(lineNo)
    cur = { title = "", subtitle = "", items = {}, layout = pendingLayout or "auto", line = lineNo }
    pendingLayout = nil
    inCode = false
    slides[#slides + 1] = cur
  end
  for idx, raw in ipairs(T) do
    local l = tostring(raw or "")
    local t = trim(l)
    if inCode then
      if t == "```" then
        inCode = false
      elseif cur then
        cur.items[#cur.items + 1] = { kind = "code", text = l:gsub("%s+$", "") }
      end
    elseif t == "" then
      -- blank lines are ignored; the renderer handles spacing
    elseif t:match("^@theme:") then
      local name = t:match("^@theme:%s*(%S+)")
      if name and THEMES[name] then applyThemeRuntime(name) end
    elseif t:match("^@layout:") then
      local lay = (t:match("^@layout:%s*(%S+)") or "auto"):lower()
      if not cur then pendingLayout = lay else cur.layout = lay end
    elseif t == "---" then
      cur = nil
      inCode = false
    else
      if not cur then newSlide(idx) end
      if t:match("^##%s+") then
        local txt = t:gsub("^##%s+", "")
        if cur.subtitle == "" then cur.subtitle = txt
        else cur.items[#cur.items + 1] = { kind = "bullet", level = 1, text = txt } end
      elseif t:match("^#%s+") then
        local txt = t:gsub("^#%s+", "")
        if cur.title == "" then cur.title = txt
        else cur.items[#cur.items + 1] = { kind = "bullet", level = 1, text = txt } end
      elseif t:match("^```") then
        inCode = true
      elseif t:match("^%s*[-*]%s+") then
        local indent = l:match("^(%s*)") or ""
        local level = math.min(3, 1 + math.floor(#indent / 2))
        cur.items[#cur.items + 1] = { kind = "bullet", level = level, text = t:gsub("^[-*]%s+", "") }
      elseif t:match("^%s*%d+[%.%)]%s+") then
        local indent = l:match("^(%s*)") or ""
        local level = math.min(3, 1 + math.floor(#indent / 2))
        local num, txt = t:match("^(%d+)[%.%)]%s+(.*)$")
        cur.items[#cur.items + 1] = { kind = "num", num = num, level = level, text = txt }
      elseif t:match("^>") then
        cur.items[#cur.items + 1] = { kind = "quote", text = t:gsub("^>%s?", "") }
      else
        cur.items[#cur.items + 1] = { kind = "text", text = t }
      end
    end
  end
  if #slides == 0 then
    slides[1] = { title = "", subtitle = "", items = {}, layout = "auto", line = 1 }
  end
  return slides
end

-- ---------- slide rendering ----------
local function charList(s)
  local cs = {}
  for ch in tostring(s or ""):gmatch(".[\128-\191]*") do cs[#cs + 1] = ch end
  return cs
end

local function wrapPlain(text, maxW)
  local cs = charList(text)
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

local function slideLayout(slide)
  local lay = tostring(slide.layout or "auto"):lower()
  if lay == "title" or lay == "section" or lay == "center" then return "title" end
  if lay == "content" or lay == "left" or lay == "bullets" then return "content" end
  if #slide.items == 0 and slide.title ~= "" then return "title" end
  return "content"
end

local function centerLine(s, width)
  local pad = math.max(0, math.floor((width - strw(s)) / 2))
  return string.rep(" ", pad) .. s
end

local function buildSlideLines(slide, width, compact)
  local lines = {}
  local layout = slideLayout(slide)
  local function add(text, color)
    lines[#lines + 1] = { text = text or "", color = color or "text" }
  end
  local title = slide.title ~= "" and slide.title or TR("(untitled)", "(无标题)")
  local titleLines = wrapPlain(title, width)
  local subLines = slide.subtitle ~= "" and wrapPlain(slide.subtitle, math.max(6, width - 4)) or {}
  local function addItems(indentBase)
    for i, it in ipairs(slide.items) do
      local level = it.level or 1
      if it.kind == "code" then
        local cs = charList(it.text)
        if #cs == 0 then
          add(string.rep(" ", indentBase) .. "  ", "code")
        else
          local buf, bufW = {}, 0
          local maxW = math.max(4, width - indentBase - 2)
          for _, ch in ipairs(cs) do
            local w = strw(ch)
            if bufW + w > maxW and #buf > 0 then
              add(string.rep(" ", indentBase) .. "  " .. table.concat(buf), "code")
              buf, bufW = {}, 0
            end
            buf[#buf + 1] = ch
            bufW = bufW + w
          end
          if #buf > 0 then add(string.rep(" ", indentBase) .. "  " .. table.concat(buf), "code") end
        end
      else
        local ind = indentBase + (level - 1) * 2
        local prefix, color
        if it.kind == "bullet" then
          prefix = level == 2 and "* " or (level == 3 and ". " or "- ")
          color = "text"
        elseif it.kind == "num" then
          prefix = tostring(it.num or "1") .. ". "
          color = "text"
        elseif it.kind == "quote" then
          prefix = "| "
          color = "sub"
        else
          prefix = ""
          color = "text"
        end
        local firstPrefix = string.rep(" ", ind) .. prefix
        local contPrefix = string.rep(" ", ind + strw(prefix))
        local avail = math.max(4, width - math.max(strw(firstPrefix), strw(contPrefix)))
        local wrapped = wrapPlain(it.text or "", avail)
        for li, wl in ipairs(wrapped) do
          add((li == 1 and firstPrefix or contPrefix) .. wl, color)
        end
      end
      if not compact and it.kind ~= "code" and level == 1 and i < #slide.items then
        add("", "text")
      end
    end
  end
  if layout == "title" then
    local maxw = 0
    for _, l in ipairs(titleLines) do
      add(centerLine(l, width), "title")
      if strw(l) > maxw then maxw = strw(l) end
    end
    local uw = math.min(width, math.max(4, maxw + 2))
    add(centerLine(string.rep("=", uw), width), "accent")
    if #subLines > 0 then
      add("", "text")
      for _, l in ipairs(subLines) do add(centerLine(l, width), "sub") end
    end
    if #slide.items > 0 then
      add("", "text")
      addItems(2)
    end
  else
    local maxw = 0
    for _, l in ipairs(titleLines) do
      add(l, "title")
      if strw(l) > maxw then maxw = strw(l) end
    end
    if #subLines > 0 then
      for _, l in ipairs(subLines) do
        add(l, "sub")
        if strw(l) > maxw then maxw = strw(l) end
      end
    end
    add(string.rep("-", math.min(width, math.max(4, maxw))), "accent")
    if #slide.items > 0 then
      if not compact then add("", "text") end
      addItems(0)
    end
  end
  if #lines == 0 then lines[1] = { text = "", color = "text" } end
  return lines, layout
end

local function prepareSlide(slide)
  local width = math.max(10, W0 - 3)
  local contentRows = math.max(1, H0 - 3)
  local lines, layout = buildSlideLines(slide, width, false)
  if #lines > contentRows then lines, layout = buildSlideLines(slide, width, true) end
  return lines, layout, math.max(0, #lines - contentRows)
end

local function drawSlide(slide, idx, total, scroll, lines, layout, maxScroll)
  local bgc = mono and 0 or theme.bg
  bg(bgc) fg(tc("border"))
  g.fill(1, 1, W0, H0, " ")
  local topLine = "+" .. string.rep("-", math.max(0, W0 - 2)) .. "+"
  g.set(1, 1, cut(topLine, W0))
  g.set(1, H0, cut(topLine, W0))
  for y = 2, H0 - 1 do
    g.set(1, y, "|")
    g.set(W0, y, "|")
  end
  local contentRows = math.max(1, H0 - 3)
  local innerW = math.max(1, W0 - 3)
  if scroll > maxScroll then scroll = maxScroll end
  local yStart = 2
  if layout == "title" and #lines <= contentRows then
    yStart = 2 + math.floor((contentRows - #lines) / 2)
  end
  for i = 1, contentRows do
    local item = lines[scroll + i]
    if item then
      fg(tc(item.color))
      g.set(3, yStart + i - 1, cut(item.text or "", innerW))
    end
  end
  local footerY = H0 - 1
  bg(bgc)
  local barW = 10
  local filled = math.floor(idx * barW / total + 0.5)
  if filled < 0 then filled = 0 elseif filled > barW then filled = barW end
  local bar = string.rep("#", filled) .. string.rep("-", barW - filled)
  local right = "[" .. bar .. "] " .. idx .. "/" .. total
  if maxScroll > 0 then
    if scroll > 0 then right = right .. " ^" end
    if scroll < maxScroll then right = right .. " v" end
  end
  local hint = TR("Left/Right page  Up/Down scroll  Tab list  T theme  E edit  Q back",
    "左右翻页 上下滚动 Tab总览 T主题 E编辑 Q返回")
  local avail = math.max(0, innerW - strw(right) - 2)
  fg(tc("muted"))
  g.set(3, footerY, cut(hint, avail))
  fg(tc("accent"))
  local rx = math.max(3, W0 - strw(right))
  g.set(rx, footerY, cut(right, innerW))
  bg(bgc) fg(WHITE)
  g.flush()
end

local function drawOverview(slides, sel, title, topIdx)
  local bgc = mono and 0 or theme.bg
  bg(bgc) fg(tc("border"))
  g.fill(1, 1, W0, H0, " ")
  local topLine = "+" .. string.rep("-", math.max(0, W0 - 2)) .. "+"
  g.set(1, 1, cut(topLine, W0))
  g.set(1, H0, cut(topLine, W0))
  for y = 2, H0 - 1 do
    g.set(1, y, "|")
    g.set(W0, y, "|")
  end
  local innerW = math.max(1, W0 - 3)
  fg(tc("title"))
  g.set(3, 2, cut(title, innerW))
  fg(tc("accent"))
  g.set(3, 3, cut(string.rep("-", math.min(innerW, 30)), innerW))
  local listTop, listBottom = 4, H0 - 2
  local listRows = math.max(1, listBottom - listTop + 1)
  if sel < topIdx then topIdx = sel end
  if sel > topIdx + listRows - 1 then topIdx = sel - listRows + 1 end
  if topIdx < 1 then topIdx = 1 end
  for r = 0, listRows - 1 do
    local i = topIdx + r
    local s = slides[i]
    if not s then break end
    local y = listTop + r
    local t = s.title ~= "" and s.title or TR("(untitled)", "(无标题)")
    local mark = slideLayout(s) == "title" and "T" or "C"
    local count = #s.items
    local right = count == 0 and TR("empty", "空") or TR("%d items", "%d 项", count)
    local txt = string.format(" %s %2d. [%s] %s", i == sel and ">" or " ", i, mark, t)
    local maxTxt = math.max(1, innerW - strw(right) - 1)
    txt = cut(txt, maxTxt)
    local pad = math.max(1, innerW - strw(txt) - strw(right))
    txt = txt .. string.rep(" ", pad) .. right
    if i == sel then
      bg(mono and WHITE or theme.barBg) fg(mono and BLACK or theme.barFg)
      g.set(3, y, cut(txt .. string.rep(" ", innerW), innerW))
    else
      bg(bgc) fg(tc("text"))
      g.set(3, y, cut(txt, innerW))
    end
  end
  bg(bgc) fg(tc("muted"))
  g.set(3, H0 - 1, cut(TR("Up/Down select  Enter open  T theme  Q/Esc back",
    "上下选择  回车打开  T主题  Q/Esc 返回"), innerW))
  bg(bgc) fg(WHITE)
  g.flush()
end

local function updateThemeDirective(name)
  local lineTxt = "@theme: " .. name
  for i = 1, #T do
    if trim(T[i]):match("^@theme:") then
      T[i] = lineTxt
      dirty = true
      return
    end
  end
  table.insert(T, 1, lineTxt)
  cy = cy + 1
  dirty = true
end

local function cycleTheme()
  local idx = 1
  for i, n in ipairs(THEME_ORDER) do
    if n == themeName then idx = i end
  end
  idx = ((idx - 1 + 1) % #THEME_ORDER) + 1
  local name = THEME_ORDER[idx]
  updateThemeDirective(name)
  applyThemeRuntime(name)
  msg = TR("theme: ", "主题: ") .. name
end

local function runOverview(slides, startSel, title)
  local sel = math.max(1, math.min(#slides, startSel or 1))
  local topIdx = 1
  local listRows = math.max(1, (H0 - 2) - 4 + 1)
  while true do
    if sel < topIdx then topIdx = sel end
    if sel > topIdx + listRows - 1 then topIdx = sel - listRows + 1 end
    drawOverview(slides, sel, title, topIdx)
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then return nil end
      if k == 15 or c == 15 then return nil end
      if k == 28 or k == 156 or c == 13 or c == 28 then return sel end
      if k == 200 or c == 200 or ch == "w" or ch == "k" then
        sel = sel > 1 and sel - 1 or #slides
      elseif k == 208 or c == 208 or ch == "s" or ch == "j" then
        sel = sel < #slides and sel + 1 or 1
      elseif k == 201 then sel = math.max(1, sel - listRows)
      elseif k == 209 then sel = math.min(#slides, sel + listRows)
      elseif k == 199 then sel = 1
      elseif k == 207 then sel = #slides
      elseif ch == "t" then cycleTheme()
      end
    end
  end
end

local function present(slides, startIdx)
  if #slides == 0 then return end
  local idx = math.max(1, math.min(#slides, startIdx or 1))
  local scroll = 0
  local lines, layout, maxScroll
  local function refresh()
    lines, layout, maxScroll = prepareSlide(slides[idx])
    if scroll > maxScroll then scroll = maxScroll end
  end
  refresh()
  while true do
    drawSlide(slides[idx], idx, #slides, scroll, lines, layout, maxScroll)
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 67 or k == 1 or c == 1 or c == 27 or ch == "q" or ch == "e" then break end
      if ch == "t" then
        cycleTheme()
        refresh()
      elseif k == 15 or c == 15 then
        local chosen = runOverview(slides, idx, TR("Slide overview  (Tab/Q back)", "幻灯片总览  (Tab/Q 返回)"))
        if chosen then idx = chosen; scroll = 0; refresh() end
      elseif k == 203 or c == 203 or k == 201 or ch == "a" then
        if idx > 1 then idx = idx - 1; scroll = 0; refresh() end
      elseif k == 205 or c == 205 or k == 209 or c == 32 or k == 57 or ch == "d" or ch == " " then
        if idx < #slides then idx = idx + 1; scroll = 0; refresh() end
      elseif k == 199 then
        if idx ~= 1 then idx = 1; scroll = 0; refresh() end
      elseif k == 207 then
        if idx ~= #slides then idx = #slides; scroll = 0; refresh() end
      elseif k == 200 or c == 200 or ch == "w" then
        if scroll > 0 then scroll = scroll - 1 end
      elseif k == 208 or c == 208 or ch == "s" then
        if scroll < maxScroll then scroll = scroll + 1 end
      end
    end
  end
  bg(0) fg(WHITE)
end

-- ---------- editor ----------
local function lineColor(l, inCode)
  if mono then return WHITE end
  if inCode then return theme.code end
  local t = trim(l)
  if t:match("^@theme:") or t:match("^@layout:") then return theme.muted end
  if t:match("^##%s") then return theme.sub end
  if t:match("^#%s") then return theme.title end
  if t == "---" then return theme.accent end
  if t:match("^%s*[-*]%s") or t:match("^%s*%d+[%.%)]%s") then return theme.text end
  if t:match("^>") then return theme.sub end
  return theme.text
end

local function redraw()
  local slides = parseSlides()
  g.setBackground(BLACK) g.setForeground(WHITE)
  g.fill(1, 1, W0, H0, " ")
  local inCode = false
  for i = 0, rows - 1 do
    local n = top + i
    if n > #T then break end
    local l = T[n] or ""
    local t = trim(l)
    if t:match("^```") then inCode = not inCode end
    if #l > 0 then
      g.setForeground(lineColor(l, inCode and not t:match("^```")))
      local sub = u.sub(l, hoff + 1)
      if sub ~= "" then g.set(1, i + 1, cut(sub, W0)) end
    end
  end
  g.setBackground(BLACK) g.setForeground(WHITE)
  local curSlide = 1
  for i, s in ipairs(slides) do
    if s.line and s.line <= cy then curSlide = i end
  end
  local name = fn == "" and TR("[No Name]", "[未命名]") or fn
  local left = " " .. name .. (dirty and TR(" [Modified]", " [已修改]") or "")
  local right = string.format(TR("%d,%d  Slide %d/%d ", "%d,%d  第 %d/%d 页 ", cy, cx, curSlide, #slides))
  local pad = W0 - strw(left) - strw(right)
  if pad < 0 then pad = 0 end
  g.setBackground(WHITE) g.setForeground(BLACK)
  g.set(1, H0 - 1, cut(left .. string.rep(" ", pad) .. right, W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
  local hint = TR(" F9: menu  F5: play  F6: +slide  F7: dup  F8: list  arrows/enter/backspace edit",
    " F9: 菜单  F5: 演示  F6: 新页  F7: 复制  F8: 总览  方向键/回车/退格 编辑")
  if msg ~= "" then hint = hint .. "   " .. msg end
  g.setForeground(mono and WHITE or theme.muted)
  g.set(1, H0, cut(hint, W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
  local sy = cy - top + 1
  if sy >= 1 and sy <= rows then
    local l = line()
    local sx = strw(u.sub(l, hoff + 1, cx - 1)) + 1
    if sx >= 1 and sx <= W0 then
      local ch = u.sub(l, cx, cx)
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
    local th = nil
    for _, l in ipairs(T) do
      local nm = trim(l):match("^@theme:%s*(%S+)")
      if nm and THEMES[nm] then th = nm end
    end
    applyThemeRuntime(th or "midnight")
    msg = TR("opened ", "已打开 ") .. p .. " (" .. #d .. TR("B", "字节") .. ")"
  else
    T = { "" }
    applyThemeRuntime("midnight")
    msg = TR("new file: ", "新文件: ") .. p
  end
end

local function newBuf()
  T = { "" } fn = "" dirty = false
  cy, cx, top, hoff = 1, 1, 1, 0
  applyThemeRuntime("midnight")
  msg = TR("new buffer", "新缓冲区")
end

local function currentSlideRange()
  local starts = { 1 }
  for i = 1, #T do
    if trim(T[i]) == "---" then starts[#starts + 1] = i + 1 end
  end
  local idx = 1
  for i = 1, #starts do
    if starts[i] <= cy then idx = i end
  end
  local startLine = starts[idx]
  local endLine = #T
  for l = startLine, #T do
    if trim(T[l]) == "---" then endLine = l - 1 break end
  end
  if endLine < startLine then endLine = startLine end
  return startLine, endLine, idx
end

local function insertSlideBreak()
  table.insert(T, cy, "---")
  cy = cy + 1
  cx = 1
  top = math.max(1, cy - rows + 1)
  dirty = true
  msg = TR("new slide inserted", "已插入新页")
end

local function duplicateSlide()
  local startLine, endLine = currentSlideRange()
  local copy = {}
  for l = startLine, endLine do copy[#copy + 1] = T[l] end
  local at = endLine + 1
  table.insert(T, at, "---")
  for i = 1, #copy do table.insert(T, at + i, copy[i]) end
  cy = at + 1
  cx = 1
  top = math.max(1, cy - rows + 1)
  dirty = true
  msg = TR("slide duplicated", "已复制当前页")
end

local function editorOverview()
  local slides = parseSlides()
  local _, _, curIdx = currentSlideRange()
  local chosen = runOverview(slides, curIdx, TR("Slide overview  (F8/Q back)", "幻灯片总览  (F8/Q 返回)"))
  if chosen and slides[chosen] then
    cy = slides[chosen].line or 1
    cx = 1
    top = math.max(1, cy - rows + 1)
    msg = TR("slide ", "第 ") .. chosen .. "/" .. #slides
  end
end

local function manage()
  bar(TR(" F9: s save a as o open n new p play t theme i slide d dup v list q quit c esc",
    " F9菜单: s保存 a另存 o打开 n新建 p演示 t主题 i新页 d复制 v总览 q退出 c取消"))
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
      if #slides > 0 then
        local _, _, curIdx = currentSlideRange()
        present(slides, curIdx)
      else
        msg = TR("no slides", "没有幻灯片")
      end
      return "stay"
    elseif ch == "t" then
      cycleTheme()
      return "stay"
    elseif ch == "i" then
      insertSlideBreak()
      return "stay"
    elseif ch == "d" then
      duplicateSlide()
      return "stay"
    elseif ch == "v" then
      editorOverview()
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
        local _, _, curIdx = currentSlideRange()
        present(slides, curIdx)
      elseif k == 64 then
        insertSlideBreak()
      elseif k == 65 then
        duplicateSlide()
      elseif k == 66 then
        editorOverview()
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
  W(TR("ppt: closed ", "ppt: 已关闭 ") .. (fn == "" and TR("buffer", "缓冲区") or fn) .. "\n")
end
