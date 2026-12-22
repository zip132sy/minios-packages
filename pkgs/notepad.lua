-- notepad 1.7 - full-screen notepad with open/save, built-in example and UTF-8/Chinese input (adds: notepad; deps: ui)
-- Usage: notepad [file|example]   Menu (F9): s save a save as o open n new e example q quit c cancel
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

local NOTEPAD_EXAMPLE = [=[
MiniOS 办公套件 · 快速备忘
========================================
版本：1.0
适用：word / sheet / ppt / mindmap / notepad

【一、常用快捷键】
F9        打开当前应用菜单
e         在 F9 菜单中加载内置完整示例
F5        预览（word / ppt / mindmap）
方向键    移动光标或选择菜单项目
回车      换行、确认输入或编辑单元格
退格      删除光标前一个字符
PgUp/PgDn 向上/向下翻页
Home/End  行首/行尾

【二、办公应用及默认文件】
word      /document.doc   文档编写与排版预览
sheet     /sheet.csv      表格与公式计算
ppt       /slides.ppt     幻灯片编辑与演示
mindmap   /mindmap.map    思维导图大纲与预览
notepad   /notes.txt      纯文本便签与备忘

【三、保存与打开】
1. 按 F9 打开菜单
2. 按 s 保存当前文件；未命名时会询问文件名
3. 按 a 另存为其他文件名
4. 按 o 打开已有文件
5. 按 n 新建空白文件
6. 按 e 加载内置示例（可直接修改并另存）
7. 按 q 退出；如有未保存修改会询问是否保存

【四、内置示例内容】
1. word 示例：说明文档格式、标题、列表、引用、行内样式、预览与保存
2. sheet 示例：项目预算表，包含预算、实际、差额、合计、平均、最高和公式示例
3. ppt 示例：完整演讲幻灯片，包含主题、标题页、要点页、代码块、备注与结束页
4. mindmap 示例：MiniOS 项目规划思维导图，包含目标、用户、应用、架构、计划与验收
5. notepad 示例：本文件，包含快捷键、应用说明与操作步骤

【五、常用表格函数】
SUM    求和           =SUM(E3:E7)
AVG    平均值         =AVG(E3:E7)
MIN    最小值         =MIN(G3:G7)
MAX    最大值         =MAX(E3:E7)
COUNT  计数           =COUNT(G3:G7)
ROUND  四舍五入       =ROUND(AVG(E3:E7),2)
PRODUCT 乘积          =PRODUCT(B2:B4)
ABS    绝对值         =ABS(G3)
SQRT   平方根         =SQRT(E3)

【六、文件管理】
在终端输入 fm 打开文件管理器：
- 方向键选择文件
- 回车查看文本内容
- x 运行 .lua 文件（1 作为 Lua 脚本，2 作为 MiniOS 应用）
- 文件列表右侧显示文件大小，空文件显示 0B

【七、中文输入】
所有办公应用都支持中文、繁体中文和常见 Unicode 字符输入。
在编辑器中直接输入即可，退格键会按完整字符删除。

【八、小提示】
- 示例文件不会自动覆盖默认文件，可放心编辑
- 磁盘空间不足时，pkg 会检测其他磁盘和 RAM 空间
- 低色深或单色屏幕会自动切换为黑白字符显示

现在，试着在下面写一条自己的备忘，然后按 F9 再按 a 另存为新文件！
]=]

local function loadExample()
  T = split(NOTEPAD_EXAMPLE)
  fn = "" dirty = false
  cy, cx, top, hoff = 1, 1, 1, 0
  msg = TR("example loaded - edit and save as your own file", "已加载内置示例（可编辑后另存为）")
end

local function manage()
  bar(TR(" F9 menu: s save  a save as  o open  n new  e example  q quit  c cancel",
    " F9 菜单: s 保存  a 另存为  o 打开  n 新建  e 示例  q 退出  c 取消"))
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
  if arg:lower() == "example" then
    loadExample()
  else
    loadFile(arg ~= "" and arg or "/notes.txt")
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
