-- plot 1.1 - function plotter in the terminal (adds: plot; deps: ui)
-- Usage: plot [expr]   e.g. plot sin(x)   plot x^2-2   (variable: x)
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()

local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local function cut(s, n)
  if CUTW then return CUTW(s, n) end
  return tostring(s or ""):sub(1, n)
end

local function clr()
  if UI and UI.clear then UI.clear() else L() end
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
      if not tonumber(num) then return nil, TR("bad number", "无效数字") end
      t[#t + 1] = { t = "num", v = tonumber(num) }
      i = j
    elseif c:match("[%a_]") then
      local j = i
      while j <= n and s:sub(j, j):match("[%w_]") do j = j + 1 end
      t[#t + 1] = { t = "id", v = s:sub(i, j - 1):lower() }
      i = j
    elseif c:match("[%+%-%*/%%%^%(%),]") then
      t[#t + 1] = { t = "op", v = c }
      i = i + 1
    else
      return nil, TR("bad char", "无效字符")
    end
  end
  return t
end

local FUNCS = {
  sqrt = math.sqrt, abs = math.abs, sin = math.sin, cos = math.cos, tan = math.tan,
  asin = math.asin, acos = math.acos, atan = math.atan,
  floor = math.floor, ceil = math.ceil,
  round = function(x) return math.floor(x + 0.5) end,
  log = math.log, log10 = math.log10, exp = math.exp,
  deg = math.deg, rad = math.rad,
}

local function evalAt(expr, xval)
  local tk, err = tokenize(expr)
  if not tk then return nil, err end
  if #tk == 0 then return nil, TR("empty", "空表达式") end
  local i = 1
  local consts = { pi = math.pi, e = math.exp(1), x = xval }
  local expr_, term, power, unary, primary
  local function peek()
    local t = tk[i]
    return t and t.v or nil
  end
  local function take()
    local t = tk[i]
    i = i + 1
    return t
  end
  primary = function()
    local t = take()
    if not t then return nil, TR("syntax", "语法错误") end
    if t.t == "num" then return t.v end
    if t.t == "op" and t.v == "(" then
      local v, e = expr_()
      if not v then return nil, e end
      local cl = take()
      if not (cl and cl.t == "op" and cl.v == ")") then return nil, TR("missing )", "缺少右括号") end
      return v
    end
    if t.t == "id" then
      local name = t.v
      if peek() == "(" then
        take()
        local v, e = expr_()
        if not v then return nil, e end
        local cl = take()
        if not (cl and cl.t == "op" and cl.v == ")") then return nil, TR("missing )", "缺少右括号") end
        local f = FUNCS[name]
        if not f then return nil, TR("bad fn ", "未知函数 ") .. name end
        local ok, r = pcall(f, v)
        if not ok or type(r) ~= "number" or r ~= r then return nil, TR("math", "数学错误") end
        return r
      end
      local c = consts[name]
      if type(c) == "number" then return c end
      return nil, TR("bad name", "未知名称")
    end
    return nil, TR("syntax", "语法错误")
  end
  power = function()
    local a, e = primary()
    if not a then return nil, e end
    if peek() == "^" then
      take()
      local b, e2 = unary()
      if not b then return nil, e2 end
      local ok, r = pcall(function() return a ^ b end)
      if not ok or r ~= r then return nil, TR("math", "数学错误") end
      return r
    end
    return a
  end
  unary = function()
    local v = peek()
    if v == "-" then
      take()
      local a, e = unary()
      if not a then return nil, e end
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
    if not a then return nil, e end
    while true do
      local v = peek()
      if v == "*" or v == "/" or v == "%" then
        take()
        local b, e2 = unary()
        if not b then return nil, e2 end
        if (v == "/" or v == "%") and b == 0 then return nil, TR("div 0", "除以零") end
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
    if not a then return nil, e end
    while true do
      local v = peek()
      if v == "+" or v == "-" then
        take()
        local b, e2 = term()
        if not b then return nil, e2 end
        if v == "+" then a = a + b else a = a - b end
      else
        break
      end
    end
    return a
  end
  local v, e = expr_()
  if not v then return nil, e end
  if i <= #tk then return nil, TR("syntax", "语法错误") end
  if v ~= v then return nil, TR("math", "数学错误") end
  return v
end

local function validate(expr)
  local lastErr = TR("syntax", "语法错误")
  local okCount = 0
  for _, xv in ipairs({ -2.3, -0.7, 0.4, 1.9, 3.1 }) do
    local v, e = evalAt(expr, xv)
    if type(v) == "number" then
      okCount = okCount + 1
    elseif e then
      lastErr = e
    end
  end
  if okCount == 0 then return false, lastErr end
  return true
end

local expr, xmin, xmax, ymin, ymax, notice

local function resetView()
  xmin, xmax, ymin, ymax = -10, 10, -10, 10
end

local function zoom(f)
  local cx = (xmin + xmax) / 2
  local cy = (ymin + ymax) / 2
  local hw = (xmax - xmin) / 2 * f
  local hh = (ymax - ymin) / 2 * f
  xmin, xmax = cx - hw, cx + hw
  ymin, ymax = cy - hh, cy + hh
end

local function pan(dx, dy)
  local sx = (xmax - xmin) * 0.1
  local sy = (ymax - ymin) * 0.1
  xmin, xmax = xmin + dx * sx, xmax + dx * sx
  ymin, ymax = ymin + dy * sy, ymax + dy * sy
end

local function autofit()
  local cols = math.max(2, math.min(W0, 120))
  local lo, hi
  for c = 1, cols do
    local xv = xmin + (c - 1) / (cols - 1) * (xmax - xmin)
    local v = evalAt(expr, xv)
    if type(v) == "number" and v == v and math.abs(v) < 1e12 then
      if not lo or v < lo then lo = v end
      if not hi or v > hi then hi = v end
    end
  end
  if lo and hi then
    if hi - lo < 1e-6 then lo, hi = lo - 1, hi + 1 end
    local pad = (hi - lo) * 0.1
    ymin, ymax = lo - pad, hi + pad
  end
end

local function drawPlot(screen)
  local cols = math.max(2, W0)
  local rows = math.max(1, H0 - 2)
  local grid = {}
  for r = 1, rows do
    grid[r] = {}
    for c = 1, cols do grid[r][c] = " " end
  end
  local function xToCol(x)
    return math.floor((x - xmin) / (xmax - xmin) * (cols - 1) + 0.5) + 1
  end
  local function yToRow(y)
    return math.floor((ymax - y) / (ymax - ymin) * (rows - 1) + 0.5) + 1
  end
  if ymin <= 0 and ymax >= 0 then
    local r0 = yToRow(0)
    if r0 >= 1 and r0 <= rows then
      for c = 1, cols do grid[r0][c] = "-" end
    end
  end
  if xmin <= 0 and xmax >= 0 then
    local c0 = xToCol(0)
    if c0 >= 1 and c0 <= cols then
      for r = 1, rows do
        if grid[r][c0] == "-" then grid[r][c0] = "+" else grid[r][c0] = "|" end
      end
    end
  end
  local prevR
  for c = 1, cols do
    local xv = xmin + (c - 1) / (cols - 1) * (xmax - xmin)
    local v = evalAt(expr, xv)
    local r
    if type(v) == "number" and v == v and math.abs(v) < 1e12 then
      r = yToRow(v)
      if r < 1 or r > rows then r = nil end
    end
    if r then
      grid[r][c] = "*"
      if prevR and math.abs(r - prevR) > 1 and math.abs(r - prevR) <= math.floor(rows * 0.6) then
        for rr = math.min(r, prevR) + 1, math.max(r, prevR) - 1 do
          grid[rr][c] = "*"
        end
      end
      prevR = r
    else
      prevR = nil
    end
  end
  local out = {}
  out[#out + 1] = string.format(TR("Plot y = %s   x[%.1f..%.1f] y[%.1f..%.1f]",
    "绘图 y = %s   x[%.1f..%.1f] y[%.1f..%.1f]"), expr, xmin, xmax, ymin, ymax)
  for r = 1, rows do out[#out + 1] = table.concat(grid[r]) end
  out[#out + 1] = notice ~= "" and notice or TR("+/- zoom  arrows pan  a autofit  i input  r reset  q quit",
    "+/- 缩放  方向键 平移  a 自适应  i 输入  r 重置  q 退出")
  screen(out)
end

D.plot = function(a)
  local arg = (a or ""):match("^%s*(.-)%s*$")
  if arg == "" then
    W("y = ")
    arg = ((I() or ""):match("^%s*(.-)%s*$"))
    if arg == "" then return end
  end
  local ok, err = validate(arg)
  if not ok then
    W(TR("err: ", "错误: ") .. tostring(err) .. "\n")
    return
  end
  expr = arg
  notice = ""
  resetView()
  local screen = UI.screen()
  drawPlot(screen)
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      notice = ""
      local changed = true
      if ch == "+" or ch == "=" then
        zoom(0.8)
      elseif ch == "-" or ch == "_" then
        zoom(1.25)
      elseif k == 200 or c == 200 or ch == "w" then
        pan(0, 1)
      elseif k == 208 or c == 208 or ch == "s" then
        pan(0, -1)
      elseif k == 203 or c == 203 then
        pan(-1, 0)
      elseif k == 205 or c == 205 then
        pan(1, 0)
      elseif ch == "a" then
        autofit()
      elseif ch == "r" then
        resetView()
      elseif ch == "i" then
        clr()
        W(cut(TR("y = ", "y = "), W0))
        local s = ((I() or ""):match("^%s*(.-)%s*$"))
        if s ~= "" then
          local ok2, err2 = validate(s)
          if ok2 then
            expr = s
            resetView()
          else
            notice = TR("err: ", "错误: ") .. tostring(err2)
          end
        end
      else
        changed = false
      end
      if changed then drawPlot(screen) end
    end
  end
  clr()
  W(TR("plot: closed\n", "plot: 已关闭\n"))
end
