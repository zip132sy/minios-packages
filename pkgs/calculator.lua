-- calculator 1.1 - interactive calculator (adds: calculator)
-- Supports + - * / % ^, parentheses, ans, pi, e and common math functions.
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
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
      t[#t + 1] = { t = "id", v = s:sub(i, j - 1) }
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

local function evaluate(expr, vars)
  local tk, err = tokenize(expr)
  if not tk then return nil, err end
  if #tk == 0 then return nil, TR("empty", "空表达式") end
  local i = 1
  local consts = { pi = math.pi, e = math.exp(1), ans = vars and vars.ans }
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
        if not ok or type(r) ~= "number" then return nil, TR("math", "数学错误") end
        return r
      end
      local c = consts[name]
      if type(c) == "number" then return c end
      if name == "ans" then return nil, TR("no ans", "无历史结果") end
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

local function fmt(v)
  if v == math.huge then return TR("inf", "无穷") end
  if v == -math.huge then return TR("-inf", "-无穷") end
  if v == math.floor(v) and math.abs(v) < 1e15 then return tostring(math.floor(v)) end
  return string.format("%.10g", v)
end

D.calculator = function(a)
  local q = (a or ""):match("^%s*(.-)%s*$")
  local vars = {}
  local function calc(expr)
    local v, e = evaluate(expr, vars)
    if not v then return nil, e end
    vars.ans = v
    return fmt(v)
  end
  if q ~= "" then
    local r, e = calc(q)
    if r then W(r .. "\n") else W(TR("err: ", "错误: ") .. e .. "\n") end
    return
  end
  W(TR("calculator: ans, pi, e, sqrt/sin/cos/...; empty or q quits\n", "计算器: ans, pi, e, sqrt/sin/cos/...; 空行或 q 退出\n"))
  while true do
    W("> ")
    local line = I() or ""
    line = line:match("^%s*(.-)%s*$")
    if line == "" or line == "q" or line == "quit" then break end
    local r, e = calc(line)
    if r then
      W("= " .. r .. "\n")
    else
      W(TR("err: ", "错误: ") .. e .. "\n")
    end
  end
end
