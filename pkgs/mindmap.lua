-- mindmap 1.6 - outline/mindmap editor with tree preview, built-in example and UTF-8/Chinese input (adds: mindmap; deps: ui)
-- Usage: mindmap [file|example]
-- Outline: "- root", "  - child" (2 spaces per level); F5 or F9 menu p shows the tree
-- Menu (F9): s save a save as o open n new e example p preview q quit c cancel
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

local function parseOutline()
  local roots = {}
  local stack = {}
  for _, raw in ipairs(T) do
    local l = tostring(raw or ""):gsub("%s+$", "")
    if l:match("%S") then
      local indent = 0
      local i = 1
      while i <= #l do
        local ch = l:sub(i, i)
        if ch == " " then indent = indent + 1
        elseif ch == "\t" then indent = indent + 2
        else break end
        i = i + 1
      end
      local depth = math.floor(indent / 2)
      local text = l:sub(i):gsub("^[%-%*]%s*", "")
      if text == "" then text = l:sub(i) end
      local node = { text = text, children = {} }
      if depth <= 0 then
        roots[#roots + 1] = node
        stack = { [0] = node }
      else
        local parent = stack[depth - 1]
        if parent then parent.children[#parent.children + 1] = node
        else roots[#roots + 1] = node end
        for d = depth, 64 do stack[d] = nil end
        stack[depth] = node
      end
    end
  end
  return roots
end

local function countNodes(roots)
  local n = 0
  local function walk(node)
    n = n + 1
    for _, ch in ipairs(node.children) do walk(ch) end
  end
  for _, r in ipairs(roots) do walk(r) end
  return n
end

local function renderTree(roots)
  local R = {}
  -- On low depth / monochrome screens use plain ASCII tree connectors so the
  -- preview stays readable without relying on box-drawing glyphs/colors.
  local function emit(node, prefix, isLast, isRoot)
    local connector, childPrefix
    if mono then
      connector = isRoot and "" or (isLast and "`- " or "|- ")
      childPrefix = isRoot and "" or (prefix .. (isLast and "   " or "|  "))
    else
      connector = isRoot and "" or (isLast and "\226\148\148\226\148\128 " or "\226\148\156\226\148\128 ")
      childPrefix = isRoot and "" or (prefix .. (isLast and "   " or "\226\148\130  "))
    end
    R[#R + 1] = { prefix = prefix .. connector, text = node.text, root = isRoot }
    for i, ch in ipairs(node.children) do
      emit(ch, childPrefix, i == #node.children, false)
    end
  end
  for i, root in ipairs(roots) do
    emit(root, "", true, true)
    if i < #roots then R[#R + 1] = { prefix = "", text = "" } end
  end
  if #R == 0 then R[1] = { prefix = "", text = "" } end
  return R
end

local function preview()
  local R = renderTree(parseOutline())
  local rowsP = math.max(1, H0 - 2)
  local pages = math.max(1, math.ceil(#R / rowsP))
  local topP = 1
  local function drawPreview()
    if mono then
      g.setBackground(BLACK) g.setForeground(WHITE)
    else
      g.setBackground(0x0B1220) g.setForeground(0xE6EDF3)
    end
    g.fill(1, 1, W0, H0, " ")
    g.setForeground(mono and WHITE or 0xFFD166)
    g.set(1, 1, cut(TR("Mindmap  ", "思维导图  ") .. (fn ~= "" and fn or TR("[No Name]", "[未命名]")), W0))
    for r = 1, rowsP do
      local idx = topP + r - 1
      local item = R[idx]
      if item then
        local y = 1 + r
        local x = 2
        if item.prefix and item.prefix ~= "" then
          g.setForeground(mono and WHITE or 0x5C9CFF)
          g.set(x, y, cut(item.prefix, W0 - x + 1))
          x = x + strw(item.prefix)
        end
        if item.text and item.text ~= "" and x <= W0 then
          if mono then
            g.setForeground(WHITE)
          else
            g.setForeground(item.root and 0xFFD166 or 0xE6EDF3)
          end
          g.set(x, y, cut(item.text, W0 - x + 1))
        end
      end
    end
    local page = math.floor((topP - 1) / rowsP) + 1
    g.setBackground(WHITE) g.setForeground(BLACK)
    local foot = string.format(TR(" Mindmap  Page %d/%d   up/down scroll   PgUp/PgDn   F9/q back",
      " 思维导图  第 %d/%d 页   上下键滚动   PgUp/PgDn 翻页   F9/q 返回"), page, pages)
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

local function lineColor(l)
  if mono then return WHITE end
  if not l:match("%S") then return WHITE end
  local indent = 0
  local i = 1
  while i <= #l do
    local ch = l:sub(i, i)
    if ch == " " then indent = indent + 1
    elseif ch == "\t" then indent = indent + 2
    else break end
    i = i + 1
  end
  local depth = math.floor(indent / 2)
  if depth == 0 then return 0xFFD166 end
  if depth == 1 then return 0x5C9CFF end
  if depth == 2 then return 0x9CDCFE end
  return 0xDDDDDD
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
  local right = string.format(TR("%d,%d  Nodes: %d ", "%d,%d  节点: %d "), cy, cx, countNodes(parseOutline()))
  local pad = W0 - strw(left) - strw(right)
  if pad < 0 then pad = 0 end
  g.setBackground(WHITE) g.setForeground(BLACK)
  g.set(1, H0 - 1, cut(left .. string.rep(" ", pad) .. right, W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
  local hint = TR(" F9: menu   F5: preview   Tab: indent   arrows/enter/backspace edit",
    " F9: 菜单   F5: 预览   Tab: 缩进   方向键/回车/退格 编辑")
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

local MINDMAP_EXAMPLE = [=[
- MiniOS 项目规划
  - 目标与范围
    - 打造离线可用的终端办公套件
    - 覆盖文档、表格、演示与思维导图
    - 低配置设备也能流畅运行
  - 用户与场景
    - 学生
      - 课堂笔记
      - 复习提纲
      - 小组展示
    - 开发者
      - 技术方案
      - 接口文档
      - 项目复盘
    - 办公人员
      - 会议纪要
      - 周报月报
      - 数据汇总
  - 核心应用
    - word
      - 标题与列表
      - 行内样式
      - 分页预览
      - 查找与另存
    - sheet
      - 中文单元格
      - 公式与函数
      - CSV 读写
    - ppt
      - 幻灯片编辑
      - 主题与布局
      - 演讲者备注
      - 演示计时
    - mindmap
      - 大纲编辑
      - 树形预览
      - 缩进层级
  - 技术架构
    - MiniOS 终端环境
      - 键盘操作
      - 中英文输入
      - 低色深与单色适配
    - 文件系统
      - 本地磁盘
      - RAM 临时空间
      - 多磁盘支持
    - 应用管理
      - pkg 安装与更新
      - 依赖解析
      - 空间检测
  - 开发计划
    - 第一阶段：基础框架
      - 编辑器内核
      - 主题与配色
      - 文件保存
    - 第二阶段：功能完善
      - 公式计算
      - 演示模式
      - 思维导图预览
    - 第三阶段：体验优化
      - 中文排版
      - 键盘快捷键
      - 内置示例
  - 风险与应对
    - 屏幕空间有限
      - 分页与滚动
      - 自动紧凑排版
    - 设备性能差异
      - 低色深降级
      - 增量刷新
    - 磁盘空间不足
      - 安装前检查
      - 备选位置与 RAM
  - 验收标准
    - 四个办公应用均可独立运行
    - 中文与英文内容正常显示
    - 文件可保存与重新打开
    - 提供完整内置示例
    - 关键操作有快捷键与提示
]=]

local function loadExample()
  T = split(MINDMAP_EXAMPLE)
  fn = "" dirty = false
  cy, cx, top, hoff = 1, 1, 1, 0
  msg = TR("example loaded - press F5 to preview", "已加载内置示例（按 F5 预览）")
end

local function manage()
  bar(TR(" F9 menu: s save  a save as  o open  n new  e example  p preview  q quit  c cancel",
    " F9 菜单: s 保存  a 另存为  o 打开  n 新建  e 示例  p 预览  q 退出  c 取消"))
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

D.mindmap = function(a)
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  local arg = (a or ""):match("^%s*(.-)%s*$")
  if arg:lower() == "example" then
    loadExample()
  else
    loadFile(arg ~= "" and arg or "/mindmap.map")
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
        local before = u.sub(l, 1, cx - 1)
        local after = u.sub(l, cx)
        local lead = before:match("^%s*[%-%*]%s") or before:match("^%s*") or ""
        T[cy] = before
        if after == "" then
          table.insert(T, cy + 1, lead)
          cy = cy + 1
          cx = u.len(lead) + 1
        else
          if not after:match("^%s") then after = lead .. after end
          table.insert(T, cy + 1, after)
          cy = cy + 1
          cx = 1
        end
        dirty = true
      elseif k == 14 or c == 14 or k == 8 or c == 8 or c == 127 then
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
  W(TR("mindmap: closed ", "mindmap: 已关闭 ") .. (fn == "" and TR("buffer", "缓冲区") or fn) .. "\n")
end
