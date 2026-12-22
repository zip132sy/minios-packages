-- word 1.6 - word processor with markup rendering, wrap preview, built-in example, UTF-8/Chinese input and save/load (adds: word; deps: ui)
-- Usage: word [file|example]
-- Markup: # heading, ## subheading, - bullet, > quote, **bold**, *italic*, `code`
-- Menu (F9): s save a save as o open n new e example f find p preview q quit c cancel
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

local function countWords()
  local text = table.concat(T, "\n")
  local words, inWord = 0, false
  for ch in text:gmatch(".[\128-\191]*") do
    local b = ch:byte(1) or 0
    if b >= 128 then
      words = words + 1
      inWord = false
    elseif ch:match("%w") then
      if not inWord then words = words + 1 inWord = true end
    else
      inWord = false
    end
  end
  return words
end

local function lineColor(l)
  if mono then return WHITE end
  if l:match("^###%s") or l:match("^##%s") or l:match("^#%s") then return 0xFFD166 end
  if l:match("^%-%s") or l:match("^%*%s") then return 0xDDDDDD end
  if l:match("^>") then return 0x9CA3AF end
  if l == "---" then return 0x5C9CFF end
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
      g.set(1, i + 1, cut(u.sub(l, hoff + 1), W0))
    end
  end
  g.setBackground(BLACK) g.setForeground(WHITE)
  local name = fn == "" and TR("[No Name]", "[未命名]") or fn
  local left = " " .. name .. (dirty and TR(" [Modified]", " [已修改]") or "")
  local right = string.format(TR("%d,%d  Words: %d ", "%d,%d  字数: %d "), cy, cx, countWords())
  local pad = W0 - strw(left) - strw(right)
  if pad < 0 then pad = 0 end
  g.setBackground(WHITE) g.setForeground(BLACK)
  g.set(1, H0 - 1, cut(left .. string.rep(" ", pad) .. right, W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
  local hint = TR(" F9: menu   F5: preview   arrows/enter/backspace edit",
    " F9: 菜单   F5: 预览   方向键/回车/退格 编辑")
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

-- ---------- preview rendering ----------

local BASE_FG, BOLD_FG, ITAL_FG, CODE_FG = 0xCCCCCC, 0xFFFFFF, 0x9CDCFE, 0x4CD964

local function parseInline(s, baseFg)
  local cs = {}
  for ch in tostring(s or ""):gmatch(".[\128-\191]*") do cs[#cs + 1] = ch end
  local out = {}
  local bold, ital, code = false, false, false
  local i = 1
  while i <= #cs do
    local c = cs[i]
    if c == "`" then
      code = not code
      i = i + 1
    elseif c == "*" and cs[i + 1] == "*" then
      bold = not bold
      i = i + 2
    elseif c == "*" then
      ital = not ital
      i = i + 1
    else
      local col = baseFg
      if code then col = CODE_FG
      elseif bold then col = BOLD_FG
      elseif ital then col = ITAL_FG end
      -- Low depth / monochrome screens: keep everything white on black;
      -- markup prefixes/symbols still show the structure.
      if mono then col = WHITE end
      out[#out + 1] = { ch = c, fg = col }
      i = i + 1
    end
  end
  return out
end

local function mergeSegs(arr)
  local segs = {}
  for _, it in ipairs(arr) do
    local last = segs[#segs]
    if last and last.fg == it.fg then
      last.text = last.text .. it.ch
    else
      segs[#segs + 1] = { text = it.ch, fg = it.fg }
    end
  end
  return segs
end

local function wrapStyled(chars, maxW)
  local lines, cur, curW = {}, {}, 0
  local function pushCur()
    lines[#lines + 1] = cur
    cur = {}
    curW = 0
  end
  for _, it in ipairs(chars) do
    local w = strw(it.ch)
    if curW + w > maxW and #cur > 0 then
      local sp
      for k = #cur, 1, -1 do
        if cur[k].ch == " " then sp = k break end
      end
      if sp and sp > 1 then
        local first = {}
        for k = 1, sp - 1 do first[#first + 1] = cur[k] end
        lines[#lines + 1] = first
        local rest = {}
        for k = sp + 1, #cur do rest[#rest + 1] = cur[k] end
        cur = rest
        curW = 0
        for _, r in ipairs(cur) do curW = curW + strw(r.ch) end
      else
        pushCur()
      end
      if curW + w > maxW and #cur > 0 then pushCur() end
    end
    if not (#cur == 0 and it.ch == " ") then
      cur[#cur + 1] = it
      curW = curW + w
    end
  end
  if #cur > 0 or #lines == 0 then lines[#lines + 1] = cur end
  return lines
end

local function renderDoc()
  local R = {}
  local margin = 2
  local width = math.max(8, W0 - margin * 2)
  local function push(segs) R[#R + 1] = segs end
  local function pushStyled(chars, baseFg, prefix, indent)
    local avail = math.max(4, width - indent)
    local wrapped = wrapStyled(chars, avail)
    for li, wl in ipairs(wrapped) do
      local segs = {}
      if li == 1 then
        if prefix then
          for _, p in ipairs(prefix) do segs[#segs + 1] = p end
        end
      else
        segs[#segs + 1] = { text = string.rep(" ", indent), fg = baseFg }
      end
      for _, s in ipairs(mergeSegs(wl)) do segs[#segs + 1] = s end
      push(segs)
    end
  end
  for _, raw in ipairs(T) do
    local l = raw or ""
    if l:match("^###%s") or l:match("^##%s") or l:match("^#%s") then
      local lvl = l:match("^###%s") and 3 or (l:match("^##%s") and 2 or 1)
      local txt = l:gsub("^#+%s*", "")
      local fg = lvl == 1 and 0xFFD166 or (lvl == 2 and 0x5C9CFF or CODE_FG)
      if mono then fg = WHITE end
      local chars = parseInline(txt, fg)
      local wrapped = wrapStyled(chars, width)
      for _, wl in ipairs(wrapped) do
        local segs = mergeSegs(wl)
        local total = 0
        for _, s in ipairs(segs) do total = total + strw(s.text) end
        local pad = math.max(0, math.floor((width - total) / 2))
        if pad > 0 then table.insert(segs, 1, { text = string.rep(" ", pad), fg = fg }) end
        push(segs)
      end
      if lvl == 1 then
        local tw = 0
        for _, ch in ipairs(chars) do tw = tw + strw(ch.ch) end
        tw = math.min(width, tw)
        local pad = math.max(0, math.floor((width - tw) / 2))
        push({ { text = string.rep(" ", pad) .. string.rep("=", tw), fg = fg } })
      end
      push({})
    elseif l:match("^%-%s") or l:match("^%*%s") then
      local txt = l:gsub("^[-*]%s", "")
      local bulletFg = mono and WHITE or 0xDDDDDD
      local accentFg = mono and WHITE or 0x5C9CFF
      pushStyled(parseInline(txt, bulletFg), bulletFg, { { text = "- ", fg = accentFg } }, 2)
    elseif l:match("^>") then
      local txt = l:gsub("^>%s?", "")
      local quoteFg = mono and WHITE or 0x9CA3AF
      pushStyled(parseInline(txt, quoteFg), quoteFg, { { text = "| ", fg = quoteFg } }, 2)
    elseif l == "---" then
      local sepFg = mono and WHITE or 0x5C9CFF
      push({ { text = string.rep("-", math.min(width, W0 - margin * 2)), fg = sepFg } })
    else
      pushStyled(parseInline(l, BASE_FG), BASE_FG, nil, 0)
    end
  end
  if #R == 0 then R[1] = {} end
  return R
end

local function preview()
  local R = renderDoc()
  local rowsP = math.max(1, H0 - 1)
  local pages = math.max(1, math.ceil(#R / rowsP))
  local topP = 1
  local function drawPreview()
    g.setBackground(BLACK) g.setForeground(WHITE)
    g.fill(1, 1, W0, H0, " ")
    for r = 1, rowsP do
      local idx = topP + r - 1
      local segs = R[idx]
      if segs then
        local x = 3
        for _, s in ipairs(segs) do
          if s.text and s.text ~= "" then
            g.setForeground(s.fg or BASE_FG)
            local avail = W0 - x + 1
            if avail <= 0 then break end
            g.set(x, r, cut(s.text, avail))
            x = x + strw(s.text)
          end
        end
      end
    end
    local page = math.floor((topP - 1) / rowsP) + 1
    g.setBackground(WHITE) g.setForeground(BLACK)
    local foot = string.format(TR(" Preview  Page %d/%d   up/down scroll   PgUp/PgDn   F9/q back",
      " 预览  第 %d/%d 页   上下键滚动   PgUp/PgDn 翻页   F9/q 返回"), page, pages)
    g.set(1, H0, cut(foot .. string.rep(" ", W0), W0))
    g.setBackground(BLACK) g.setForeground(WHITE)
    g.flush()
  end
  drawPreview()
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 67 or k == 1 or c == 1 or c == 27 or ch == "q" or k == 63 then break end
      local moved = false
      local maxTop = math.max(1, #R - rowsP + 1)
      if k == 200 or c == 200 or ch == "w" then
        if topP > 1 then topP = topP - 1 moved = true end
      elseif k == 208 or c == 208 or ch == "s" then
        if topP < maxTop then topP = topP + 1 moved = true end
      elseif k == 201 then
        local nt = math.max(1, topP - rowsP)
        if nt ~= topP then topP = nt moved = true end
      elseif k == 209 or c == 32 or k == 57 then
        local nt = math.min(maxTop, topP + rowsP)
        if nt ~= topP then topP = nt moved = true end
      end
      if moved then drawPreview() end
    end
  end
  g.setBackground(BLACK) g.setForeground(WHITE)
end

-- ---------- menu / file helpers ----------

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

local WORD_EXAMPLE = [=[
# MiniOS 办公套件使用指南
## 版本 1.0 | 适用于 MiniOS 终端环境

---

## 一、简介
MiniOS 办公套件是一组**轻量、离线可用**的终端办公应用，包含文档、表格、演示和思维导图工具。所有文件都保存在本机磁盘中，也可以通过 fm 文件管理器查看和运行。

> 设计目标：用键盘完成从记录想法到正式汇报的全过程。

---

## 二、应用一览

### 1. word 文档编辑
- 支持 # 一级标题、## 二级标题、### 三级标题
- 支持 - 无序列表与 > 引用
- 支持 **加粗**、*斜体* 和 `等宽代码`
- 按 F5 进入预览排版，按 F9 打开菜单

### 2. sheet 表格计算
- 单元格支持中文与数字，可保存为 CSV
- 公式以 = 开头，例如：`=SUM(B2:B5)`
- 支持 SUM、AVG、MIN、MAX、COUNT、PRODUCT、ABS、ROUND、SQRT 等函数

### 3. ppt 幻灯片演示
- 使用 --- 分隔每一页幻灯片
- 支持标题页、要点、引用、代码块和演讲者备注
- 按 F5 从当前页开始演示，按 F1 查看帮助

### 4. mindmap 思维导图
- 使用两个空格表示下一级缩进
- 按 F5 可预览树形结构
- 适合整理计划、知识体系和会议提纲

---

## 三、快速开始

1. 在 MiniOS 终端输入 `word` 打开默认文档
2. 输入 `word example` 可加载内置完整示例
3. 在任意办公应用中按 F9 打开菜单，选择 e 加载示例
4. 编辑完成后按 F9，再按 s 保存；未命名时会提示输入文件名
5. 按 F5 预览排版，按 F9 再按 q 退出

## 四、编辑技巧
- 方向键移动光标，Home 到行首，End 到行尾
- PgUp / PgDn 翻页，回车换行，退格删除前一个字符
- Tab 插入缩进，方便编写提纲
- 输入支持中文、繁体中文和常见 Unicode 字符

> 提示：示例文件只是一个开始，你可以另存为自己的文档后自由修改。

---

## 五、常用文件约定
- word 默认文件：/document.doc
- sheet 默认文件：/sheet.csv
- ppt 默认文件：/slides.ppt
- mindmap 默认文件：/mindmap.map
- notepad 默认文件：/notes.txt

## 六、常见问题
**问：文件保存在哪里？**
答：保存在 MiniOS 当前磁盘的文件系统中，可以使用 fm 查看和管理。

**问：保存失败怎么办？**
答：检查磁盘剩余空间，或使用 pkg 的空间检测功能查看可用位置。

**问：如何分享文档？**
答：可以把文件保存到共享路径，或通过 chat 应用发送内容。

---

## 七、结语
希望 MiniOS 办公套件能帮助你更专注地整理思路、记录内容和展示成果。现在，试着修改这份示例并保存一个新文件吧！
]=]

local function loadExample()
  T = split(WORD_EXAMPLE)
  fn = "" dirty = false
  cy, cx, top, hoff = 1, 1, 1, 0
  msg = TR("example loaded - edit and save as your own file", "已加载内置示例（可编辑后另存为）")
end

local function find()
  local needle = ask(TR("Find: ", "查找: "), "")
  if not needle or needle == "" then return end
  local lowNeedle = needle:lower()
  for i = 0, #T - 1 do
    local idx = ((cy - 1 + i) % #T) + 1
    local l = T[idx] or ""
    local startPos = (i == 0) and cx or 1
    local sub = u.sub(l, startPos)
    local b = sub:lower():find(lowNeedle, 1, true)
    if b then
      local col = startPos + u.len(sub:sub(1, b - 1))
      cy, cx = idx, col
      msg = TR("found line ", "找到 第 ") .. idx .. TR(" line", " 行")
      return
    end
  end
  msg = TR("not found: ", "未找到: ") .. needle
end

local function manage()
  bar(TR(" F9 menu: s save  a save as  o open  n new  e example  f find  p preview  q quit  c cancel",
    " F9 菜单: s 保存  a 另存为  o 打开  n 新建  e 示例  f 查找  p 预览  q 退出  c 取消"))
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
    elseif ch == "e" then
      local r = "n"
      if dirty then r = confirm() end
      if r == "y" then
        if not saveAs(fn) then return "stay" end
      elseif r == "c" then return "stay" end
      loadExample()
      return "stay"
    elseif ch == "f" then
      find()
      return "stay"
    elseif ch == "p" then
      preview()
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

D.word = function(a)
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  local arg = (a or ""):match("^%s*(.-)%s*$")
  if arg:lower() == "example" then
    loadExample()
  else
    loadFile(arg ~= "" and arg or "/document.doc")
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
      local quit = false
      if k == 67 or k == 1 or c == 1 or c == 27 then
        if manage() == "quit" then quit = true end
      elseif k == 63 then
        preview()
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
  W(TR("word: closed ", "word: 已关闭 ") .. (fn == "" and TR("buffer", "缓冲区") or fn) .. "\n")
end
