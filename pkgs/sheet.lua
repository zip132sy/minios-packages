-- sheet 1.6 - spreadsheet with formulas, UTF-8/Chinese cell text, built-in example and CSV save/load (adds: sheet; deps: ui)
-- Usage: sheet [file|example]
-- Formulas start with =, support A1 refs, ranges A1:B3 and SUM/AVG/MIN/MAX/COUNT/PRODUCT/ABS/ROUND/SQRT
-- Menu (F9): s save a save as o open n new e example q quit c cancel
local realG = fd("gpu")
if not realG then return end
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

local function center(s, n)
  s = tostring(s or "")
  if #s >= n then return s:sub(1, n) end
  local left = math.floor((n - #s) / 2)
  local right = n - #s - left
  return string.rep(" ", left) .. s .. string.rep(" ", right)
end

local WHITE, BLACK = 0xFFFFFF, 0
local MAXR, MAXC = 200, 26
local COLW, GUT = 10, 4

local cells = {}
local cr, cc = 1, 1
local topR, leftC = 1, 1
local fn = ""
local dirty = false
local msg = ""
local valCache = {}
local mono = false

local function colName(c)
  local s = ""
  while c > 0 do
    local r = (c - 1) % 26
    s = string.char(65 + r) .. s
    c = math.floor((c - 1) / 26)
  end
  return s
end

local function parseRef(s)
  local letters, digits = tostring(s or ""):match("^([A-Za-z]+)(%d+)$")
  if not letters or #letters > 2 then return nil end
  local c = 0
  letters = letters:upper()
  for i = 1, #letters do c = c * 26 + (letters:byte(i) - 64) end
  local r = tonumber(digits)
  if not r or c < 1 or c > MAXC or r < 1 or r > MAXR then return nil end
  return r, c
end

local function rawCell(r, c)
  local row = cells[r]
  if not row then return "" end
  return row[c] or ""
end

local function setRaw(r, c, s)
  if s == nil or s == "" then
    if cells[r] then cells[r][c] = nil end
  else
    cells[r] = cells[r] or {}
    cells[r][c] = s
  end
end

local function fmtNum(v)
  if type(v) ~= "number" or v ~= v then return "#ERR" end
  if v == math.huge or v == -math.huge then return "#DIV/0" end
  if v == math.floor(v) and math.abs(v) < 1e15 then return tostring(math.floor(v)) end
  return string.format("%.10g", v)
end

local function tokenize(s)
  local t, i, n = {}, 1, #s
  while i <= n do
    local c = s:sub(i, i)
    if c:match("%s") then
      i = i + 1
    elseif c:match("[%d%.]") then
      local j = i
      while j <= n and s:sub(j, j):match("[%d%.]") do j = j + 1 end
      local num = s:sub(i, j - 1)
      local v = tonumber(num)
      if not v then return nil, "#ERR" end
      t[#t + 1] = { t = "num", v = v }
      i = j
    elseif c:match("[%a_]") then
      local j = i
      while j <= n and s:sub(j, j):match("[%w_]") do j = j + 1 end
      t[#t + 1] = { t = "id", v = s:sub(i, j - 1) }
      i = j
    elseif c:match("[%+%-%*/%%%^%(%),:]") then
      t[#t + 1] = { t = "op", v = c }
      i = i + 1
    else
      return nil, "#ERR"
    end
  end
  return t
end

local function applyFunc(name, nums)
  local up = tostring(name or ""):upper()
  if up == "SUM" then
    local s = 0
    for _, v in ipairs(nums) do s = s + v end
    return s
  elseif up == "AVG" or up == "AVERAGE" then
    if #nums == 0 then return nil, "#DIV/0" end
    local s = 0
    for _, v in ipairs(nums) do s = s + v end
    return s / #nums
  elseif up == "COUNT" then
    return #nums
  elseif up == "MIN" then
    local m
    for _, v in ipairs(nums) do if not m or v < m then m = v end end
    return m or 0
  elseif up == "MAX" then
    local m
    for _, v in ipairs(nums) do if not m or v > m then m = v end end
    return m or 0
  elseif up == "PRODUCT" then
    local p = 1
    for _, v in ipairs(nums) do p = p * v end
    return p
  elseif up == "ABS" then
    if nums[1] == nil then return nil, "#ERR" end
    return math.abs(nums[1])
  elseif up == "SQRT" then
    if nums[1] == nil or nums[1] < 0 then return nil, "#ERR" end
    return math.sqrt(nums[1])
  elseif up == "ROUND" then
    if nums[1] == nil then return nil, "#ERR" end
    local mult = 10 ^ (nums[2] or 0)
    return math.floor(nums[1] * mult + 0.5) / mult
  elseif up == "INT" or up == "FLOOR" then
    if nums[1] == nil then return nil, "#ERR" end
    return math.floor(nums[1])
  elseif up == "CEIL" then
    if nums[1] == nil then return nil, "#ERR" end
    return math.ceil(nums[1])
  end
  return nil, "#NAME"
end

local evalCellValue

local function evalFormula(expr, visiting)
  local tk, err = tokenize(expr)
  if not tk then return nil, err or "#ERR" end
  if #tk == 0 then return nil, "#ERR" end
  local i = 1
  local function peek()
    local t = tk[i]
    return t and t.v or nil
  end
  local function take()
    local t = tk[i]
    i = i + 1
    return t
  end
  local function numOf(v)
    if type(v) == "number" then return v end
    if type(v) == "string" then return tonumber(v) end
    return nil
  end
  local function cellNum(rr, ccc)
    local v, e = evalCellValue(rr, ccc, visiting)
    if e then return nil, e end
    if v == nil then return 0 end
    local n = numOf(v)
    if n == nil then return nil, "#ERR" end
    return n
  end
  local expr_, term, power, unary, primary
  primary = function()
    local t = take()
    if not t then return nil, "#ERR" end
    if t.t == "num" then return t.v end
    if t.t == "op" and t.v == "(" then
      local v, e = expr_()
      if v == nil then return nil, e or "#ERR" end
      local cl = take()
      if not (cl and cl.t == "op" and cl.v == ")") then return nil, "#ERR" end
      return v
    end
    if t.t == "id" then
      local name = t.v
      if peek() == "(" then
        take()
        local nums = {}
        if peek() ~= ")" then
          while true do
            local t0, t1, t2 = tk[i], tk[i + 1], tk[i + 2]
            local rng = nil
            if t0 and t0.t == "id" and t1 and t1.t == "op" and t1.v == ":" and t2 and t2.t == "id" then
              local r1, c1 = parseRef(t0.v)
              local r2, c2 = parseRef(t2.v)
              if r1 and r2 then
                i = i + 3
                rng = { r1 = r1, c1 = c1, r2 = r2, c2 = c2 }
              end
            end
            if rng then
              local ra, rb = rng.r1, rng.r2
              local ca, cb = rng.c1, rng.c2
              if ra > rb then ra, rb = rb, ra end
              if ca > cb then ca, cb = cb, ca end
              for rr = ra, rb do
                for ccc = ca, cb do
                  local v, e = evalCellValue(rr, ccc, visiting)
                  if e then return nil, e end
                  local n = numOf(v)
                  if n then nums[#nums + 1] = n end
                end
              end
            else
              local v, e = expr_()
              if v == nil then return nil, e or "#ERR" end
              nums[#nums + 1] = v
            end
            if peek() == "," then take() else break end
          end
        end
        local cl = take()
        if not (cl and cl.t == "op" and cl.v == ")") then return nil, "#ERR" end
        return applyFunc(name, nums)
      end
      local rr, ccc = parseRef(name)
      if rr then return cellNum(rr, ccc) end
      local low = name:lower()
      if low == "pi" then return math.pi end
      if low == "e" then return math.exp(1) end
      return nil, "#NAME"
    end
    return nil, "#ERR"
  end
  power = function()
    local a, e = primary()
    if a == nil then return nil, e or "#ERR" end
    if peek() == "^" then
      take()
      local b, e2 = unary()
      if b == nil then return nil, e2 or "#ERR" end
      local ok, r = pcall(function() return a ^ b end)
      if not ok or r ~= r then return nil, "#ERR" end
      return r
    end
    return a
  end
  unary = function()
    local v = peek()
    if v == "-" then
      take()
      local a, e = unary()
      if a == nil then return nil, e or "#ERR" end
      return -a
    end
    if v == "+" then
      take()
      return unary()
    end
    return power()
  end
  term = function()
    local a, e = unary()
    if a == nil then return nil, e or "#ERR" end
    while true do
      local v = peek()
      if v == "*" or v == "/" or v == "%" then
        take()
        local b, e2 = unary()
        if b == nil then return nil, e2 or "#ERR" end
        if (v == "/" or v == "%") and b == 0 then return nil, "#DIV/0" end
        if v == "*" then a = a * b
        elseif v == "/" then a = a / b
        else a = a % b end
      else
        break
      end
    end
    return a
  end
  expr_ = function()
    local a, e = term()
    if a == nil then return nil, e or "#ERR" end
    while true do
      local v = peek()
      if v == "+" or v == "-" then
        take()
        local b, e2 = term()
        if b == nil then return nil, e2 or "#ERR" end
        if v == "+" then a = a + b else a = a - b end
      else
        break
      end
    end
    return a
  end
  local v, e = expr_()
  if v == nil then return nil, e or "#ERR" end
  if i <= #tk then return nil, "#ERR" end
  if type(v) ~= "number" or v ~= v then return nil, "#ERR" end
  return v
end

evalCellValue = function(r, c, vis)
  local key = r .. "," .. c
  local cached = valCache[key]
  if cached then
    if cached.err then return nil, cached.err end
    return cached.v
  end
  local raw = rawCell(r, c)
  if raw == "" then
    valCache[key] = { v = nil }
    return nil
  end
  if raw:sub(1, 1) ~= "=" then
    valCache[key] = { v = raw }
    return raw
  end
  if vis[key] then return nil, "#CYCLE" end
  vis[key] = true
  local v, err = evalFormula(raw:sub(2), vis)
  vis[key] = nil
  if err then
    valCache[key] = { err = err }
    return nil, err
  end
  valCache[key] = { v = v }
  return v
end

local function displayCell(r, c)
  local raw = rawCell(r, c)
  if raw == "" then return "" end
  if raw:sub(1, 1) == "=" then
    local v, err = evalCellValue(r, c, {})
    if err then return err end
    if v == nil then return "" end
    if type(v) == "number" then return fmtNum(v) end
    return tostring(v)
  end
  return raw
end

-- ---------- CSV ----------

local function parseCSV(data)
  local rows = {}
  local row, field = {}, {}
  local i, n = 1, #(data or "")
  local inq = false
  local function endField()
    row[#row + 1] = table.concat(field)
    field = {}
  end
  local function endRow()
    endField()
    rows[#rows + 1] = row
    row = {}
  end
  while i <= n do
    local ch = data:sub(i, i)
    if inq then
      if ch == '"' then
        if data:sub(i + 1, i + 1) == '"' then
          field[#field + 1] = '"'
          i = i + 2
        else
          inq = false
          i = i + 1
        end
      else
        field[#field + 1] = ch
        i = i + 1
      end
    else
      if ch == '"' then
        inq = true
        i = i + 1
      elseif ch == "," then
        endField()
        i = i + 1
      elseif ch == "\r" then
        if data:sub(i + 1, i + 1) == "\n" then i = i + 1 end
        endRow()
        i = i + 1
      elseif ch == "\n" then
        endRow()
        i = i + 1
      else
        field[#field + 1] = ch
        i = i + 1
      end
    end
  end
  if #field > 0 or #row > 0 then endRow() end
  return rows
end

local function csvField(v)
  v = tostring(v or "")
  if v:find(",", 1, true) or v:find('"', 1, true) or v:find("\n", 1, true) or v:find("\r", 1, true) then
    return '"' .. v:gsub('"', '""') .. '"'
  end
  return v
end

local function serializeCSV()
  local maxR, maxC = 0, 0
  for r = 1, MAXR do
    local row = cells[r]
    if row then
      for c = 1, MAXC do
        if row[c] and row[c] ~= "" then
          if r > maxR then maxR = r end
          if c > maxC then maxC = c end
        end
      end
    end
  end
  local out = {}
  for r = 1, maxR do
    local row = cells[r] or {}
    local fields = {}
    for c = 1, maxC do fields[#fields + 1] = csvField(row[c]) end
    out[#out + 1] = table.concat(fields, ",")
  end
  return table.concat(out, "\n")
end

-- ---------- UI ----------

local function bar(s)
  g.setBackground(WHITE) g.setForeground(BLACK)
  g.set(1, H0, cut(s .. string.rep(" ", W0), W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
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
  local d = serializeCSV()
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
  fn = p dirty = false
  cells = {}
  cr, cc, topR, leftC = 1, 1, 1, 1
  msg = ""
  if d then
    local rows = parseCSV(d)
    for r, row in ipairs(rows) do
      if r <= MAXR then
        for c, v in ipairs(row) do
          if c <= MAXC and v ~= "" then setRaw(r, c, v) end
        end
      end
    end
    msg = TR("opened ", "已打开 ") .. p .. " (" .. #d .. TR("B", "字节") .. ")"
  else
    msg = TR("new file: ", "新文件: ") .. p
  end
end

local function newSheet()
  cells = {}
  cr, cc, topR, leftC = 1, 1, 1, 1
  fn = "" dirty = false
  msg = TR("new sheet", "新工作表")
end

local SHEET_EXAMPLE = [=[
MiniOS 项目预算表,,,,,,,,
序号,项目,类别,负责人,预算,实际,差额,状态,备注
1,网站改版,设计,张三,1200,1150,=E3-F3,正常,已完成
2,服务器托管,运维,李四,2400,2600,=E4-F4,超支,需复核
3,软件许可,采购,王五,800,760,=E5-F5,正常,已付款
4,差旅费用,行政,赵六,500,620,=E6-F6,超支,需审批
5,设备折旧,财务,钱七,350,350,=E7-F7,正常,按计划
6,合计,,,=SUM(E3:E7),=SUM(F3:F7),=SUM(G3:G7),=COUNT(G3:G7),项目数量
7,平均值,,,=AVG(E3:E7),=AVG(F3:F7),=AVG(G3:G7),=MIN(G3:G7),最小差额
8,最高值,,,=MAX(E3:E7),=MAX(F3:F7),=MAX(G3:G7),=ROUND(AVG(E3:E7),2),平均预算
说明,修改 E3:F7 的预算或实际金额后 合计与公式会自动重算,,,,,,
公式示例,=SUM(E3:E7),=AVG(E3:E7),=MIN(G3:G7),=MAX(E3:E7),=COUNT(G3:G7),=ROUND(AVG(E3:E7),2)
其他函数,PRODUCT,ABS,SQRT,INT,FLOOR,CEIL,,,, 
]=]

local function loadExample()
  cells = {}
  cr, cc, topR, leftC = 1, 1, 1, 1
  fn = "" dirty = false
  local rows = parseCSV(SHEET_EXAMPLE)
  for r, row in ipairs(rows) do
    if r <= MAXR then
      for c, v in ipairs(row) do
        if c <= MAXC and v ~= "" then setRaw(r, c, v) end
      end
    end
  end
  msg = TR("example loaded - edit and save as your own file", "已加载内置示例（可编辑后另存为）")
end

local function editCell()
  local raw = rawCell(cr, cc)
  local s = ask(colName(cc) .. cr .. ": ", raw)
  if s == nil then return end
  setRaw(cr, cc, s)
  dirty = true
end

local function draw()
  valCache = {}
  local visCols = math.max(1, math.floor((W0 - GUT) / COLW))
  local visRows = math.max(1, H0 - 3)
  if cr < topR then topR = cr end
  if cr > topR + visRows - 1 then topR = cr - visRows + 1 end
  if cc < leftC then leftC = cc end
  if cc > leftC + visCols - 1 then leftC = cc - visCols + 1 end
  if topR < 1 then topR = 1 end
  if leftC < 1 then leftC = 1 end
  g.setBackground(BLACK) g.setForeground(WHITE)
  g.fill(1, 1, W0, H0, " ")
  if mono then
    -- Low depth / monochrome screens: inverse video marks the header row and
    -- the selected cell; everything else is white on black.
    g.setBackground(WHITE) g.setForeground(BLACK)
  else
    g.setBackground(0x1F2937) g.setForeground(0x9CDCFE)
  end
  local hdr = string.rep(" ", GUT)
  for j = 0, visCols - 1 do hdr = hdr .. center(colName(leftC + j), COLW) end
  g.set(1, 1, cut(hdr, W0))
  for i = 0, visRows - 1 do
    local r = topR + i
    if r > MAXR then break end
    local y = 2 + i
    g.setBackground(BLACK) g.setForeground(mono and WHITE or 0x9CA3AF)
    g.set(1, y, string.format("%3d ", r))
    for j = 0, visCols - 1 do
      local cs = leftC + j
      local x = GUT + j * COLW + 1
      local disp = displayCell(r, cs)
      local txt = " " .. disp
      if strw(txt) > COLW then txt = cut(txt, COLW) end
      local padn = COLW - strw(txt)
      if padn > 0 then txt = txt .. string.rep(" ", padn) end
      if r == cr and cs == cc then
        if mono then
          g.setBackground(WHITE) g.setForeground(BLACK)
        else
          g.setBackground(0x5C9CFF) g.setForeground(0xFFFFFF)
        end
      else
        g.setBackground(BLACK)
        if mono then
          g.setForeground(WHITE)
        else
          g.setForeground(disp:sub(1, 1) == "#" and 0xFF5555 or 0xE6EDF3)
        end
      end
      g.set(x, y, cut(txt, COLW))
    end
  end
  local raw = rawCell(cr, cc)
  local info = colName(cc) .. cr .. ": " .. raw
  if raw:sub(1, 1) == "=" then
    local v, err = evalCellValue(cr, cc, {})
    if err then info = info .. " -> " .. err
    elseif v ~= nil then info = info .. " -> " .. (type(v) == "number" and fmtNum(v) or tostring(v)) end
  end
  if mono then
    g.setBackground(BLACK) g.setForeground(WHITE)
  else
    g.setBackground(0x111827) g.setForeground(0xE6EDF3)
  end
  g.set(1, H0 - 1, cut(info .. string.rep(" ", W0), W0))
  g.setBackground(BLACK) g.setForeground(mono and WHITE or 0x9CA3AF)
  local hint = TR("arrows move  enter edit  del clear  F9 menu",
    "方向键移动  回车编辑  Del 清除  F9 菜单")
  if msg ~= "" then
    hint = hint .. "   " .. msg
  else
    hint = hint .. "   " .. (fn ~= "" and fn or TR("[No Name]", "[未命名]")) .. (dirty and " *" or "")
  end
  g.set(1, H0, cut(hint, W0))
  g.setBackground(BLACK) g.setForeground(WHITE)
  g.flush()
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
      newSheet()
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

D.sheet = function(a)
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  local arg = (a or ""):match("^%s*(.-)%s*$")
  if arg:lower() == "example" then
    loadExample()
  else
    loadFile(arg ~= "" and arg or "/sheet.csv")
  end
  local need = true
  local visRows = math.max(1, H0 - 3)
  while true do
    if need then
      draw()
      need = false
    end
    local c, k = pk(0.1)
    if c or k then
      msg = ""
      local quit = false
      if k == 67 or k == 1 or c == 1 or c == 27 then
        if manage() == "quit" then quit = true end
      elseif k == 200 or c == 200 then
        if cr > 1 then cr = cr - 1 end
      elseif k == 208 or c == 208 then
        if cr < MAXR then cr = cr + 1 end
      elseif k == 203 or c == 203 then
        if cc > 1 then cc = cc - 1 end
      elseif k == 205 or c == 205 then
        if cc < MAXC then cc = cc + 1 end
      elseif k == 201 or c == 201 then
        cr = math.max(1, cr - visRows)
      elseif k == 209 or c == 209 then
        cr = math.min(MAXR, cr + visRows)
      elseif k == 28 or k == 156 or c == 13 or c == 28 then
        editCell()
      elseif k == 211 or c == 211 or k == 14 or c == 14 or c == 8 or c == 127 then
        setRaw(cr, cc, nil)
        dirty = true
      end
      if not quit then need = true else break end
    end
  end
  g.setBackground(BLACK) g.setForeground(WHITE)
  if UI and UI.clear then UI.clear() else L() end
  W(TR("sheet: closed ", "sheet: 已关闭 ") .. (fn == "" and TR("buffer", "缓冲区") or fn) .. "\n")
end
