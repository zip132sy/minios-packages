-- ppt 1.9 - practical terminal slide deck editor and presenter with command menu, help guide,
-- built-in example, speaker notes, presenter timer/black-screen, slide management and 5 themes,
-- plus Tab completion for markup directives, themes/layouts and deck vocabulary (adds: ppt; deps: ui)
-- Usage: ppt [file|example]   (default /slides.ppt; slides are separated by ---)
-- Markup: # title, ## subtitle, - bullet (indent for sub-bullets), 1. numbered item,
--         > quote, ``` code block, // speaker note, @layout: title|content|section,
--         @theme: midnight|ocean|amber|forest|paper
-- Editor: Esc/F9/F10 command menu, F1 help, F5 play current, F6 new slide, F7 duplicate,
--         F8 overview, [ ] prev/next slide, Tab complete/cycle candidates, arrows/enter/backspace edit
-- Presenter: left/right page, up/down scroll, Tab overview, T theme, N notes, B blank,
--         H help, E edit, Q back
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

local fakeT = 0
local function now()
  if computer and computer.uptime then return computer.uptime() end
  fakeT = fakeT + 0.25
  return fakeT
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
local THEME_ORDER = { "midnight", "ocean", "amber", "forest", "paper" }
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
  forest = { bg = 0x0A1A12, border = 0x3FA66A, title = 0xB8F2C8, accent = 0x6FD08C,
    text = 0xECF8EF, sub = 0xA8DDB5, muted = 0x7FA68C, code = 0xFFD166,
    barBg = 0x6FD08C, barFg = 0x0A1A12 },
  paper = { bg = 0xF5F0E6, border = 0xA08F74, title = 0x7A3E1D, accent = 0xB35C1E,
    text = 0x2B2118, sub = 0x5A4632, muted = 0x8A7A66, code = 0x2E6B3A,
    barBg = 0x7A3E1D, barFg = 0xFFF8EC },
}
local themeName, theme = "midnight", THEMES.midnight
local showHelp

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
  g.flush()
end

-- ---------- deck parsing ----------
local function parseSlides()
  local slides = {}
  local cur, pendingLayout, inCode = nil, nil, false
  local function newSlide(lineNo)
    cur = { title = "", subtitle = "", items = {}, notes = {}, layout = pendingLayout or "auto", line = lineNo }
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
    elseif t:match("^//") then
      if cur then cur.notes[#cur.notes + 1] = t:gsub("^//%s?", "") end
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
    slides[1] = { title = "", subtitle = "", items = {}, notes = {}, layout = "auto", line = 1 }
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

local function drawSlide(slide, idx, total, scroll, lines, layout, maxScroll, elapsed, notesText)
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
  local barW = 6
  local filled = math.floor(idx * barW / total + 0.5)
  if filled < 0 then filled = 0 elseif filled > barW then filled = barW end
  local bar = string.rep("#", filled) .. string.rep("-", barW - filled)
  local e = math.max(0, math.floor(elapsed or 0))
  local timer = string.format("%02d:%02d", math.floor(e / 60), e % 60)
  local right = bar .. " " .. idx .. "/" .. total .. " " .. timer
  if maxScroll > 0 then
    if scroll > 0 then right = right .. " ^" end
    if scroll < maxScroll then right = right .. " v" end
  end
  local hint = TR("H help  L/R U/D  Tab  T theme  N notes  B blank  Q back",
    "H帮助 左右上下 Tab总览 T主题 N备注 B黑屏 Q返回")
  if notesText then hint = notesText end
  local avail = math.max(0, innerW - strw(right) - 2)
  fg(notesText and tc("sub") or tc("muted"))
  g.set(3, footerY, cut(hint, avail))
  fg(tc("accent"))
  local rx = math.max(3, W0 - strw(right))
  g.set(rx, footerY, cut(right, innerW))
  bg(bgc) fg(WHITE)
  g.flush()
end

local function drawBlank()
  bg(0) fg(WHITE)
  g.fill(1, 1, W0, H0, " ")
  local txt = TR(" BLANK SCREEN - press B to resume ", " 黑屏 - 按 B 继续 ")
  g.set(math.max(1, math.floor((W0 - strw(txt)) / 2) + 1), math.floor(H0 / 2), cut(txt, W0))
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

local function helpLines()
  return {
    TR("== QUICK START ==", "== 快速开始 =="),
    TR("Type slides in the editor, separate slides with a line containing ---", "在编辑器中输入内容，用单独一行 --- 分隔幻灯片"),
    TR("Press F5 to present from the current slide; in presentation press Q to return", "按 F5 从当前页开始演示；演示中按 Q 返回编辑"),
    TR("Press Esc (or F9 / F10) for the command menu, F1 for this help", "按 Esc (或 F9 / F10) 打开命令菜单，按 F1 打开本帮助"),
    "",
    TR("== EDITOR KEYS ==", "== 编辑器快捷键 =="),
    TR("Arrows / Home / End / PgUp / PgDn : move cursor and scroll", "方向键 / Home / End / PgUp / PgDn : 移动光标与滚动"),
    TR("Enter : new line      Backspace / Delete : delete", "回车 : 换行      退格 / Delete : 删除字符"),
    TR("Tab : complete directive/theme/layout/word (repeat to cycle); no match inserts two spaces", "Tab : 补齐指令/主题/布局/文档词汇（重复按切换候选）；无候选时插入两个空格缩进"),
    TR("[ / ] : previous / next slide jump", "[ / ] : 跳到上一页 / 下一页"),
    TR("F5 : play from current slide    F6 : insert slide break (---)", "F5 : 从当前页演示    F6 : 插入新页分隔 (---)"),
    TR("F7 : duplicate current slide     F8 : slide overview", "F7 : 复制当前页     F8 : 幻灯片总览"),
    TR("Esc / F9 / F10 : command menu    F1 : this help", "Esc / F9 / F10 : 命令菜单    F1 : 本帮助"),
    "",
    TR("== COMMAND MENU ==", "== 命令菜单 =="),
    TR("Play from current (P) / from first slide (B)", "从当前页演示 (P) / 从第一页演示 (B)"),
    TR("Save (S), Save as (A), Open (O), New deck (N)", "保存 (S)、另存为 (A)、打开 (O)、新建 (N)"),
    TR("Load built-in example (E): a complete demo deck with notes and code", "加载内置示例 (E)：包含备注与代码块的完整演示"),
    TR("Theme next (T), Insert slide (I), Duplicate slide (D)", "切换主题 (T)、插入新页 (I)、复制当前页 (D)"),
    TR("Move slide up (U), Move slide down (J), Delete slide (X)", "上移当前页 (U)、下移当前页 (J)、删除当前页 (X)"),
    TR("Slide overview (V), Help (H), Quit (Q), Close (Esc)", "幻灯片总览 (V)、帮助 (H)、退出 (Q)、关闭 (Esc)"),
    TR("Menu: Up/Down select, Enter run, shortcut letters; Esc/F9/Backspace closes", "菜单: 上下键选择，回车执行，也可按快捷键字母；Esc/F9/退格 关闭"),
    "",
    TR("== PRESENTER KEYS ==", "== 演示快捷键 =="),
    TR("Left / Right / PgUp / PgDn : previous / next slide", "左 / 右 / PgUp / PgDn : 上一页 / 下一页"),
    TR("Up / Down : scroll overflowed slide content", "上 / 下 : 滚动超出页面的内容"),
    TR("Tab : slide overview      T : cycle themes", "Tab : 幻灯片总览      T : 切换主题"),
    TR("N : show / hide speaker notes in footer", "N : 在底栏显示 / 隐藏演讲者备注"),
    TR("B : black screen toggle (press B to resume)", "B : 黑屏开关（按 B 恢复）"),
    TR("H / F1 : help      E : back to editor      Q / Esc / F9 : back", "H / F1 : 帮助      E : 返回编辑      Q / Esc / F9 : 返回"),
    TR("Footer shows progress bar, slide number and elapsed timer", "底栏显示进度条、页码和已用时间"),
    "",
    TR("== MARKUP SYNTAX ==", "== 标记语法 =="),
    TR("# Title        ## Subtitle        > Quote", "# 标题        ## 副标题        > 引用"),
    TR("- bullet       indent two spaces for a sub-bullet", "- 要点       每缩进两个空格为下一级子要点"),
    TR("1. numbered item        plain text line", "1. 编号列表        直接输入普通文本行"),
    TR("``` starts / ends a code block", "``` 开始 / 结束代码块"),
    TR("--- on its own line starts a new slide", "单独一行 --- 开始下一页"),
    TR("// text is a speaker note (hidden on slides)", "// 文本是演讲者备注（幻灯片上不显示）"),
    TR("@layout: title | content | section", "@layout: title | content | section 指定页面布局"),
    TR("@theme: midnight | ocean | amber | forest | paper", "@theme: midnight | ocean | amber | forest | paper 指定主题"),
    TR("Blank lines are ignored; long slides auto-compact and can scroll", "空行会被忽略；过长页面自动紧凑排版并可滚动"),
    "",
    TR("== EXAMPLE ==", "== 示例 =="),
    TR("@theme: ocean", "@theme: ocean"),
    TR("# My Presentation", "# 我的演示文稿"),
    TR("## Subtitle here", "## 副标题"),
    TR("- First point", "- 第一个要点"),
    TR("  - Detail point", "  - 细节要点"),
    TR("> A memorable quote", "> 一句引用"),
    TR("// Remember to explain the diagram slowly", "// 记得慢慢讲解图表"),
    TR("---", "---"),
    TR("@layout: title", "@layout: title"),
    TR("# Thank You!", "# 谢谢观看!"),
  }
end

function showHelp()
  local lines = helpLines()
  local topIdx = 1
  local listRows = math.max(1, (H0 - 2) - 4 + 1)
  while true do
    if topIdx < 1 then topIdx = 1 end
    local maxTop = math.max(1, #lines - listRows + 1)
    if topIdx > maxTop then topIdx = maxTop end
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
    g.set(3, 2, cut(TR("PPT Help & Usage", "PPT 帮助与用法"), innerW))
    fg(tc("accent"))
    g.set(3, 3, cut(string.rep("-", math.min(innerW, 30)), innerW))
    for r = 0, listRows - 1 do
      local l = lines[topIdx + r]
      if not l then break end
      local isHead = l:match("^== ")
      fg(isHead and tc("accent") or tc("text"))
      g.set(3, 4 + r, cut(l, innerW))
    end
    bg(bgc) fg(tc("muted"))
    local foot = TR("Up/Down scroll  PgUp/PgDn  H/Q/Esc close", "上下滚动 PgUp/PgDn  H/Q/Esc 关闭")
    local info = string.format("%d-%d/%d", topIdx, math.min(#lines, topIdx + listRows - 1), #lines)
    g.set(3, H0 - 1, cut(foot, math.max(1, innerW - strw(info) - 1)))
    fg(tc("accent"))
    g.set(math.max(3, W0 - strw(info)), H0 - 1, info)
    bg(bgc) fg(WHITE)
    g.flush()
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" or ch == "h" or k == 59 or k == 67 then return end
      if k == 200 or c == 200 or ch == "w" or ch == "k" then topIdx = topIdx - 1
      elseif k == 208 or c == 208 or ch == "s" or ch == "j" then topIdx = topIdx + 1
      elseif k == 201 or c == 201 then topIdx = topIdx - listRows
      elseif k == 209 or c == 209 then topIdx = topIdx + listRows
      elseif k == 199 then topIdx = 1
      elseif k == 207 then topIdx = maxTop
      end
    end
  end
end

local function present(slides, startIdx)
  if #slides == 0 then return end
  local idx = math.max(1, math.min(#slides, startIdx or 1))
  local scroll = 0
  local lines, layout, maxScroll
  local blank, showNotes = false, false
  local startT = now()
  local lastSec = -1
  local needDraw = true
  local function refresh()
    lines, layout, maxScroll = prepareSlide(slides[idx])
    if scroll > maxScroll then scroll = maxScroll end
  end
  local function elapsedNow()
    return now() - startT
  end
  local function drawCurrent()
    if blank then
      drawBlank()
      return
    end
    local notesText
    if showNotes then
      local s = slides[idx]
      if s.notes and #s.notes > 0 then
        notesText = TR("NOTE: ", "备注: ") .. table.concat(s.notes, " | ")
      else
        notesText = TR("NOTE: (none)", "备注: (无)")
      end
    end
    drawSlide(slides[idx], idx, #slides, scroll, lines, layout, maxScroll, elapsedNow(), notesText)
  end
  refresh()
  while true do
    local sec = math.floor(elapsedNow())
    if needDraw or sec ~= lastSec then
      drawCurrent()
      lastSec = sec
      needDraw = false
    end
    local c, k = pk(0.25)
    if c or k then
      local ch = chof(c)
      if blank then
        if ch == "b" then
          blank = false
          needDraw = true
        elseif k == 67 or k == 1 or c == 1 or c == 27 or ch == "q" or ch == "e" then
          break
        end
      else
        if k == 67 or k == 1 or c == 1 or c == 27 or ch == "q" or ch == "e" then break end
        if ch == "h" or k == 59 then
          showHelp()
          needDraw = true
        elseif ch == "b" then
          blank = true
          needDraw = true
        elseif ch == "n" then
          showNotes = not showNotes
          needDraw = true
        elseif ch == "t" then
          cycleTheme()
          refresh()
          needDraw = true
        elseif k == 15 or c == 15 then
          local chosen = runOverview(slides, idx, TR("Slide overview  (Tab/Q back)", "幻灯片总览  (Tab/Q 返回)"))
          if chosen then idx = chosen; scroll = 0; refresh() end
          needDraw = true
        elseif k == 203 or c == 203 or k == 201 or ch == "a" then
          if idx > 1 then idx = idx - 1; scroll = 0; refresh() end
          needDraw = true
        elseif k == 205 or c == 205 or k == 209 or c == 32 or k == 57 or ch == "d" or ch == " " then
          if idx < #slides then idx = idx + 1; scroll = 0; refresh() end
          needDraw = true
        elseif k == 199 then
          if idx ~= 1 then idx = 1; scroll = 0; refresh() end
          needDraw = true
        elseif k == 207 then
          if idx ~= #slides then idx = #slides; scroll = 0; refresh() end
          needDraw = true
        elseif k == 200 or c == 200 or ch == "w" then
          if scroll > 0 then scroll = scroll - 1; needDraw = true end
        elseif k == 208 or c == 208 or ch == "s" then
          if scroll < maxScroll then scroll = scroll + 1; needDraw = true end
        end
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
  if t:match("^//") then return theme.muted end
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
  local hint = TR(" Esc/F9: menu  F1: help  F5: play  F6: new  F7: dup  F8: list  [ ] slide",
    " Esc/F9 菜单  F1 帮助  F5 演示  F6 新页  F7 复制  F8 总览  [ ] 翻页")
  if msg ~= "" then hint = msg .. "   " .. hint end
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
  if comp and comp.line == cy then
    local n = math.min(#comp.cands, 8)
    local w = 10
    local title = string.format(TR(" Tab complete %d/%d ", " Tab 补齐 %d/%d "), comp.idx, #comp.cands)
    if strw(title) > w then w = strw(title) end
    for i = 1, n do
      local sw = strw(comp.cands[i]) + 3
      if sw > w then w = sw end
    end
    if w > W0 then w = W0 end
    local first = comp.idx - 1
    if first + n > #comp.cands then first = math.max(0, #comp.cands - n) end
    local y0 = H0 - 1 - (n + 1)
    if y0 < 1 then y0 = 1 end
    bg(mono and WHITE or theme.barBg) fg(mono and BLACK or theme.barFg)
    g.set(1, y0, cut(title .. string.rep(" ", w), w))
    for i = 1, n do
      local ci = first + i
      if ci > #comp.cands then break end
      local sel = (ci == comp.idx)
      if sel then
        bg(mono and WHITE or theme.accent) fg(mono and BLACK or theme.barFg)
      else
        bg(mono and BLACK or theme.bg) fg(mono and WHITE or theme.text)
      end
      local s = (sel and "> " or "  ") .. comp.cands[ci]
      g.set(1, y0 + i, cut(s .. string.rep(" ", w), w))
    end
    bg(BLACK) fg(WHITE)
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

local PPT_EXAMPLE = [=[
@theme: ocean
@layout: title
# MiniOS 终端办公套件
## 从文档到演示的一站式工作流
// 开场：介绍 MiniOS 办公套件的组成
// 建议停留约 30 秒，说明本次分享的目标

---
@layout: content
# 目录
- 为什么选择 MiniOS 办公套件
  - 轻量、离线可用、纯键盘操作
  - 支持中文与繁体中文输入
- 核心应用一览
  1. word：文档编写与排版预览
  2. sheet：表格与公式计算
  3. ppt：幻灯片编辑与演示
  4. mindmap：思维导图整理思路
- 实战工作流：完成一份项目周报

---
@layout: content
# 核心应用：word 文档编辑
- 支持多级标题
  - 一级标题 #，二级标题 ##，三级标题 ###
- 支持列表与引用
  - 无序列表、引用块、水平分隔线
- 支持行内样式
  - **加粗**、*斜体*、`等宽代码`
- F5 预览排版效果，F9 菜单保存或另存为
> 提示：示例文件可编辑后另存为自己的文档

---
@layout: content
# 核心应用：sheet 表格计算
- 单元格支持中文与数字，可保存为 CSV
- 公式以 = 开头
  - 四则运算、括号、百分号与乘方
  - 常用函数：SUM、AVG、MIN、MAX、COUNT、PRODUCT
  - 数学函数：ABS、ROUND、SQRT、INT、CEIL
- 示例：项目预算表
```
项目,预算,实际,差额
网站,1200,1150,=B2-C2
服务器,2400,2600,=B3-C3
合计,=SUM(B2:B3),=SUM(C2:C3),=SUM(D2:D3)
```
// 演示时可以切换到 sheet 打开预算表示例

---
@layout: content
# 核心应用：mindmap 思维导图
- 使用两个空格表示下一级缩进
- 示例结构：
  - 项目启动
    - 目标与范围
    - 成员分工
  - 开发阶段
    - 界面设计
    - 功能实现
    - 测试验收
  - 发布上线
    - 部署检查
    - 用户反馈
- F5 预览树形结构，F9 菜单保存
- 适合整理计划、知识体系与会议提纲

---
# 工作流：完成一份项目周报
1. 用 mindmap 梳理本周进展与问题
2. 用 word 编写周报正文
3. 用 sheet 汇总工时与预算
4. 用 ppt 制作汇报幻灯片
5. 保存到本地磁盘或通过 chat 分享
> 提示：每个应用都内置完整示例，可在 F9 菜单中选择示例

---
# 演示与编辑技巧
- 编辑器：方向键移动，回车换行，退格删除
- [ / ] 跳转上一页 / 下一页，F8 查看幻灯片总览
- F5 从当前页演示，B 键黑白屏，N 键显示演讲者备注
- 演示中左右翻页，上下滚动，T 键切换主题，H 键查看帮助
- 保存：F9 菜单选择 S 保存或 A 另存为

---
@layout: quote
# 好的工具应该让思路更清晰，而不是增加负担。
## MiniOS 办公套件设计原则
- 本地优先：文件保存在自己的磁盘
- 键盘优先：常用操作都有快捷键
- 兼容优先：低色深与单色屏幕也能正常显示

---
@layout: title
# 谢谢观看
## 按 Q 返回编辑器，按 F1 查看完整帮助
// 结束页：邀请观众自己打开示例并尝试编辑保存
]=]

local function loadExample()
  T = split(PPT_EXAMPLE)
  fn = "" dirty = false
  cy, cx, top, hoff = 1, 1, 1, 0
  local th = nil
  for _, l in ipairs(T) do
    local nm = trim(l):match("^@theme:%s*(%S+)")
    if nm and THEMES[nm] then th = nm end
  end
  applyThemeRuntime(th or "ocean")
  msg = TR("example loaded - press F5 to present", "已加载内置示例（按 F5 演示）")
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

local function deckBlocks()
  local header, blocks, map = {}, {}, {}
  local cur = {}
  local function flush()
    if #cur > 0 then
      while #cur > 0 and trim(cur[1]) == "" do table.remove(cur, 1) end
      while #cur > 0 and trim(cur[#cur]) == "" do table.remove(cur) end
      if #cur > 0 then blocks[#blocks + 1] = cur end
      cur = {}
    end
  end
  for i = 1, #T do
    local l = T[i]
    local t = trim(l)
    if t:match("^@theme:") and #blocks == 0 and #cur == 0 then
      header[#header + 1] = l
    elseif t == "---" then
      flush()
    else
      cur[#cur + 1] = l
      map[i] = #blocks + 1
    end
  end
  flush()
  if #blocks == 0 then blocks[1] = { "" } end
  return header, blocks, map
end

local function writeBlocks(header, blocks, focusIdx)
  local newT = {}
  for _, l in ipairs(header) do newT[#newT + 1] = l end
  local focusLine = #newT + 1
  for i, b in ipairs(blocks) do
    if i > 1 then newT[#newT + 1] = "---" end
    if i == focusIdx then focusLine = #newT + 1 end
    for _, l in ipairs(b) do newT[#newT + 1] = l end
  end
  if #newT == 0 then newT[1] = "" end
  T = newT
  cy = math.max(1, math.min(#T, focusLine))
  cx = 1
  top = math.max(1, cy - rows + 1)
  hoff = 0
  dirty = true
end

local function blockIndexNow(blocks, map)
  local idx = map[cy]
  if not idx then idx = select(3, currentSlideRange()) end
  if idx < 1 then idx = 1 elseif idx > #blocks then idx = #blocks end
  return idx
end

local function duplicateSlide()
  local header, blocks, map = deckBlocks()
  local idx = blockIndexNow(blocks, map)
  local copy = {}
  for _, l in ipairs(blocks[idx]) do copy[#copy + 1] = l end
  table.insert(blocks, idx + 1, copy)
  writeBlocks(header, blocks, idx + 1)
  msg = TR("slide duplicated", "已复制当前页")
end

local function moveSlide(delta)
  local header, blocks, map = deckBlocks()
  local idx = blockIndexNow(blocks, map)
  local ni = idx + delta
  if ni < 1 or ni > #blocks then
    msg = delta < 0 and TR("already first slide", "已经是第一页") or TR("already last slide", "已经是最后一页")
    return
  end
  blocks[idx], blocks[ni] = blocks[ni], blocks[idx]
  writeBlocks(header, blocks, ni)
  msg = TR("slide moved", "已移动当前页")
end

local function deleteSlide()
  local header, blocks, map = deckBlocks()
  local idx = blockIndexNow(blocks, map)
  if #blocks <= 1 then
    blocks[idx] = { "" }
  else
    table.remove(blocks, idx)
    if idx > #blocks then idx = #blocks end
  end
  writeBlocks(header, blocks, idx)
  msg = TR("slide deleted", "已删除当前页")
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

local function jumpSlide(delta)
  local slides = parseSlides()
  local curIdx = 1
  for i, s in ipairs(slides) do
    if s.line and s.line <= cy then curIdx = i end
  end
  local ni = math.max(1, math.min(#slides, curIdx + delta))
  if slides[ni] and slides[ni].line then
    cy = slides[ni].line
    cx = 1
    top = math.max(1, cy - rows + 1)
    hoff = 0
  end
end

local function askConfirm(promptText)
  bar(" " .. promptText .. " ")
  while true do
    local c, k = pk()
    local ch = chof(c)
    if ch == "y" then return true end
    if ch == "n" or k == 1 or c == 1 or c == 27 then return false end
  end
end

local function menuItems()
  return {
    { key = "p", label = TR("Play from current slide", "从当前页开始演示"), hint = "P / F5" },
    { key = "b", label = TR("Play from first slide", "从第一页开始演示"), hint = "B" },
    { key = "s", label = TR("Save", "保存"), hint = "S" },
    { key = "a", label = TR("Save as...", "另存为..."), hint = "A" },
    { key = "o", label = TR("Open...", "打开..."), hint = "O" },
    { key = "n", label = TR("New deck", "新建演示文稿"), hint = "N" },
    { key = "e", label = TR("Load built-in example", "加载内置示例"), hint = "E" },
    { key = "t", label = TR("Theme: %s (next)", "主题: %s (切换)", themeName), hint = "T" },
    { key = "i", label = TR("Insert slide break", "插入新页分隔"), hint = "I / F6" },
    { key = "d", label = TR("Duplicate slide", "复制当前页"), hint = "D / F7" },
    { key = "u", label = TR("Move slide up", "上移当前页"), hint = "U" },
    { key = "j", label = TR("Move slide down", "下移当前页"), hint = "J" },
    { key = "x", label = TR("Delete slide", "删除当前页"), hint = "X" },
    { key = "v", label = TR("Slide overview", "幻灯片总览"), hint = "V / F8" },
    { key = "h", label = TR("Help & markup guide", "帮助与标记语法"), hint = "H / F1" },
    { key = "q", label = TR("Quit", "退出"), hint = "Q" },
    { key = "c", label = TR("Close menu", "关闭菜单"), hint = "Esc" },
  }
end

local function drawCommandMenu(items, sel, topIdx)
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
  g.set(3, 2, cut(TR("PPT Command Menu  (Esc/F9 close)", "PPT 命令菜单  (Esc/F9 关闭)"), innerW))
  fg(tc("accent"))
  g.set(3, 3, cut(string.rep("-", math.min(innerW, 34)), innerW))
  local listTop, listBottom = 4, H0 - 2
  local listRows = math.max(1, listBottom - listTop + 1)
  if sel < topIdx then topIdx = sel end
  if sel > topIdx + listRows - 1 then topIdx = sel - listRows + 1 end
  if topIdx < 1 then topIdx = 1 end
  for r = 0, listRows - 1 do
    local i = topIdx + r
    local it = items[i]
    if not it then break end
    local y = listTop + r
    local hintW = strw(it.hint)
    local maxLabel = math.max(4, innerW - hintW - 4)
    local label = cut((i == sel and "> " or "  ") .. it.label, maxLabel)
    local pad = math.max(1, innerW - strw(label) - hintW)
    local txt = label .. string.rep(" ", pad) .. it.hint
    if i == sel then
      bg(mono and WHITE or theme.barBg) fg(mono and BLACK or theme.barFg)
      g.set(3, y, cut(txt .. string.rep(" ", innerW), innerW))
    else
      bg(bgc) fg(tc("text"))
      g.set(3, y, cut(txt, innerW))
    end
  end
  bg(bgc) fg(tc("muted"))
  g.set(3, H0 - 1, cut(TR("Up/Down select  Enter run  shortcut letters  Esc/Backspace close",
    "上下选择 回车执行 也可按快捷键字母 Esc/退格 关闭"), innerW))
  bg(bgc) fg(WHITE)
  g.flush()
end

local function runCommandMenu(startSel)
  local items = menuItems()
  local sel = math.max(1, math.min(#items, startSel or 1))
  local topIdx = 1
  local listRows = math.max(1, (H0 - 2) - 4 + 1)
  while true do
    if sel < topIdx then topIdx = sel end
    if sel > topIdx + listRows - 1 then topIdx = sel - listRows + 1 end
    if topIdx < 1 then topIdx = 1 end
    drawCommandMenu(items, sel, topIdx)
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "m" or k == 67 or k == 68
        or k == 14 or c == 14 or k == 8 or c == 8 or c == 127 then return nil end
      if k == 28 or k == 156 or c == 13 or c == 28 then return items[sel].key end
      if k == 200 or c == 200 then sel = sel > 1 and sel - 1 or #items
      elseif k == 208 or c == 208 then sel = sel < #items and sel + 1 or 1
      elseif k == 201 then sel = math.max(1, sel - listRows)
      elseif k == 209 then sel = math.min(#items, sel + listRows)
      elseif k == 199 then sel = 1
      elseif k == 207 then sel = #items
      elseif k == 59 then return "h"
      elseif k == 63 then return "p"
      elseif k == 64 then return "i"
      elseif k == 65 then return "d"
      elseif k == 66 then return "v"
      else
        for _, it in ipairs(items) do
          if ch ~= "" and ch == it.key then return it.key end
        end
      end
    end
  end
end

local function manage()
  local key = runCommandMenu(1)
  if not key then return "stay" end
  if key == "c" then return "stay" end
  if key == "s" then
    if fn == "" then
      local n = ask(TR("Save as: ", "另存为: "), "")
      if n and n ~= "" then saveAs(n) end
    else saveAs(fn) end
    return "stay"
  elseif key == "a" then
    local n = ask(TR("Save as: ", "另存为: "), fn)
    if n and n ~= "" then saveAs(n) end
    return "stay"
  elseif key == "o" then
    local r = "n"
    if dirty then r = confirm() end
    if r == "y" then
      if not saveAs(fn) then return "stay" end
    elseif r == "c" then return "stay" end
    local n = ask(TR("Open: ", "打开: "), fn)
    if n and n ~= "" then loadFile(n) end
    return "stay"
  elseif key == "n" then
    local r = "n"
    if dirty then r = confirm() end
    if r == "y" then
      if not saveAs(fn) then return "stay" end
    elseif r == "c" then return "stay" end
    newBuf()
    return "stay"
  elseif key == "e" then
    local r = "n"
    if dirty then r = confirm() end
    if r == "y" then
      if not saveAs(fn) then return "stay" end
    elseif r == "c" then return "stay" end
    loadExample()
    return "stay"
  elseif key == "p" or key == "b" then
    local slides = parseSlides()
    if #slides > 0 then
      local startIdx = 1
      if key == "p" then
        local _, _, curIdx = currentSlideRange()
        startIdx = curIdx
      end
      present(slides, startIdx)
    else
      msg = TR("no slides", "没有幻灯片")
    end
    return "stay"
  elseif key == "t" then
    cycleTheme()
    return "stay"
  elseif key == "i" then
    insertSlideBreak()
    return "stay"
  elseif key == "d" then
    duplicateSlide()
    return "stay"
  elseif key == "u" then
    moveSlide(-1)
    return "stay"
  elseif key == "j" then
    moveSlide(1)
    return "stay"
  elseif key == "x" then
    if askConfirm(TR("Delete this slide? (y/n): ", "删除当前页? (y/n): ")) then
      deleteSlide()
    else
      msg = TR("cancelled", "已取消")
    end
    return "stay"
  elseif key == "v" then
    editorOverview()
    return "stay"
  elseif key == "h" then
    showHelp()
    return "stay"
  elseif key == "q" then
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
  return "stay"
end

local function insertStr(s)
  local l = line()
  T[cy] = u.sub(l, 1, cx - 1) .. s .. u.sub(l, cx)
  cx = cx + u.len(s) dirty = true
end

-- ---------- Tab completion ----------
local comp = nil

local function isWordChar(ch)
  if ch == "" then return false end
  local b = ch:byte(1) or 0
  if b >= 128 then return true end
  return ch:match("[%w_]") ~= nil
end

local function deckWords()
  local set, out = {}, {}
  for _, raw in ipairs(T) do
    local s = tostring(raw or "")
    local i, n = 1, #s
    while i <= n do
      local b = s:byte(i)
      local len = 1
      if b >= 0xF0 then len = 4 elseif b >= 0xE0 then len = 3 elseif b >= 0xC0 then len = 2 end
      if b >= 128 or s:sub(i, i):match("[%w_]") then
        local j = i
        while j <= n do
          local bj = s:byte(j)
          local lj = 1
          if bj >= 0xF0 then lj = 4 elseif bj >= 0xE0 then lj = 3 elseif bj >= 0xC0 then lj = 2 end
          if bj >= 128 or s:sub(j, j):match("[%w_]") then j = j + lj else break end
        end
        local w = s:sub(i, j - 1)
        if #w >= 2 and not set[w] then set[w] = true out[#out + 1] = w end
        i = j
      else
        i = i + len
      end
    end
  end
  for _, w in ipairs({ "title", "content", "section", "auto", "midnight", "ocean", "amber", "forest", "paper", "layout", "theme" }) do
    if not set[w] then set[w] = true out[#out + 1] = w end
  end
  table.sort(out, function(a, b) return a:lower() < b:lower() end)
  return out
end

local function matchCands(prefix, list)
  local out, lp = {}, tostring(prefix or ""):lower()
  for _, w in ipairs(list) do
    if w ~= prefix and w:lower():sub(1, #lp) == lp then out[#out + 1] = w end
  end
  return out
end

local function tabComplete()
  local l = line()
  if comp and comp.line == cy then
    if #comp.cands > 1 then
      comp.idx = comp.idx + 1
      if comp.idx > #comp.cands then comp.idx = 1 end
      local cand = comp.cands[comp.idx]
      T[cy] = u.sub(l, 1, comp.startCx - 1) .. cand .. u.sub(l, comp.endCx)
      cx = comp.startCx + u.len(cand)
      comp.endCx = cx
      dirty = true
      msg = string.format(TR("complete %d/%d: ", "补齐 %d/%d: "), comp.idx, #comp.cands) .. cand .. TR("  (Tab: next, type: accept)", "  (Tab 切换，输入确认)")
      return
    end
    comp = nil
    insertStr("  ")
    return
  end
  local before = u.sub(l, 1, cx - 1)
  local startCx, cands
  local val
  local _, tv = before:match("^(%s*@theme:%s*)([%w_]*)$")
  if tv then
    val = tv
    startCx = cx - u.len(val)
    cands = matchCands(val, THEME_ORDER)
    if #cands == 0 then cands = nil end
  end
  if not cands then
    local _, lv = before:match("^(%s*@layout:%s*)([%w_]*)$")
    if lv then
      tv = lv
      val = tv
      startCx = cx - u.len(val)
      cands = matchCands(val, { "title", "content", "section", "auto" })
      if #cands == 0 then cands = nil end
    end
  end
  if not cands then
    local _, tok = before:match("^(%s*)(@[%w_]*)$")
    if tok and #tok >= 1 then
      local ds = {}
      for _, d in ipairs({ "@theme: ", "@layout: " }) do
        if d ~= tok and d:sub(1, #tok) == tok then ds[#ds + 1] = d end
      end
      if #ds > 0 then startCx = cx - u.len(tok); cands = ds end
    end
  end
  if not cands then
    local marks = { ["#"] = { "# ", "## " }, ["##"] = { "## " }, ["-"] = { "- " }, [">"] = { "> " }, ["//"] = { "// " }, ["1."] = { "1. " } }
    local _, tok = before:match("^(%s*)([#>/%w%.%-]*)$")
    if tok and marks[tok] then
      local ds = {}
      for _, m in ipairs(marks[tok]) do
        if m ~= tok and m:sub(1, #tok) == tok then ds[#ds + 1] = m end
      end
      if #ds > 0 then startCx = cx - u.len(tok); cands = ds end
    end
  end
  if not cands then
    local blen = u.len(before)
    local tokenStart = blen + 1
    local i = blen
    while i >= 1 do
      local ch = u.sub(before, i, i)
      if not isWordChar(ch) then break end
      tokenStart = i
      i = i - 1
    end
    local tok = u.sub(before, tokenStart, blen)
    if u.len(tok) >= 1 then
      local cs = matchCands(tok, deckWords())
      if #cs > 0 then startCx = tokenStart; cands = cs end
    end
  end
  if not cands or #cands == 0 then
    comp = nil
    insertStr("  ")
    return
  end
  if #cands > 24 then
    local cut2 = {}
    for i = 1, 24 do cut2[i] = cands[i] end
    cands = cut2
  end
  comp = { line = cy, startCx = startCx, endCx = cx, cands = cands, idx = 1 }
  local cand = cands[1]
  T[cy] = u.sub(l, 1, startCx - 1) .. cand .. u.sub(l, cx)
  cx = startCx + u.len(cand)
  comp.endCx = cx
  dirty = true
  if #cands == 1 then
    comp = nil
  else
    msg = string.format(TR("complete %d/%d: ", "补齐 %d/%d: "), 1, #cands) .. cand .. TR("  (Tab: next, type: accept)", "  (Tab 切换，输入确认)")
  end
end

D.ppt = function(a)
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  local arg = (a or ""):match("^%s*(.-)%s*$")
  if arg:lower() == "example" then
    loadExample()
  else
    loadFile(arg ~= "" and arg or "/slides.ppt")
  end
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
      local isTab = (k == 15 or c == 9)
      if not isTab then comp = nil end
      local quit = false
      if k == 67 or k == 68 or k == 1 or c == 1 or c == 27 then
        if manage() == "quit" then quit = true end
      elseif k == 59 then
        showHelp()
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
      elseif ch == "[" then
        jumpSlide(-1)
      elseif ch == "]" then
        jumpSlide(1)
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
      elseif isTab then
        tabComplete()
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
