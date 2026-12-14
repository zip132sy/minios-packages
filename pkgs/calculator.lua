-- calculator 1.0 - interactive calculator (adds: calculator)
-- Supports + - * / % ^, parentheses, ans, pi, e and common math functions.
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
      if not tonumber(num) then return nil, "bad number" end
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
      return nil, "bad char"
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
  if #tk == 0 then return nil, "empty" end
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
    if not t then return nil, "syntax" end
    if t.t == "num" then return t.v end
    if t.t == "op" and t.v == "(" then
      local v, e = expr_()
      if not v then return nil, e end
      local cl = take()
      if not (cl and cl.t == "op" and cl.v == ")") then return nil, "missing )" end
      return v
    end
    if t.t == "id" then
      local name = t.v
      if peek() == "(" then
        take()
        local v, e = expr_()
        if not v then return nil, e end
        local cl = take()
        if not (cl and cl.t == "op" and cl.v == ")") then return nil, "missing )" end
        local f = FUNCS[name]
        if not f then return nil, "bad fn " .. name end
        local ok, r = pcall(f, v)
        if not ok or type(r) ~= "number" then return nil, "math" end
        return r
      end
      local c = consts[name]
      if type(c) == "number" then return c end
      if name == "ans" then return nil, "no ans" end
      return nil, "bad name"
    end
    return nil, "syntax"
  end
  power = function()
    local a, e = primary()
    if not a then return nil, e end
    if peek() == "^" then
      take()
      local b, e2 = unary()
      if not b then return nil, e2 end
      local ok, r = pcall(function() return a ^ b end)
      if not ok or r ~= r then return nil, "math" end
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
        if (v == "/" or v == "%") and b == 0 then return nil, "div 0" end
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
  if i <= #tk then return nil, "syntax" end
  if v ~= v then return nil, "math" end
  return v
end

local function fmt(v)
  if v == math.huge then return "inf" end
  if v == -math.huge then return "-inf" end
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
    if r then W(r .. "\n") else W("err: " .. e .. "\n") end
    return
  end
  W("calculator: ans, pi, e, sqrt/sin/cos/...; empty or q quits\n")
  while true do
    W("> ")
    local line = I() or ""
    line = line:match("^%s*(.-)%s*$")
    if line == "" or line == "q" or line == "quit" then break end
    local r, e = calc(line)
    if r then
      W("= " .. r .. "\n")
    else
      W("err: " .. e .. "\n")
    end
  end
end
