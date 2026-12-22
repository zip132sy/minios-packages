-- calculator 1.4 - UI calculator with keypad, direct typing and history (adds: calculator; deps: ui)
-- Supports + - * / % ^, parentheses, ans, pi, e and common math functions.
-- CLI: calculator <expr> evaluates once and prints the result.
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

local realG = fd("gpu")
local g

local function cut(s, n)
  if CUTW then return CUTW(s, n) end
  return tostring(s or ""):sub(1, n)
end
local function strw(s)
  if STRW then return STRW(s) end
  return #tostring(s or "")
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
local function bg(c) if g and g.setBackground then g.setBackground(c) end end
local function fg(c) if g and g.setForeground then g.setForeground(c) end end

local ROWS = {
  { { "7" }, { "8" }, { "9" }, { "/" }, { "(" }, { ")" }, { "C", act = "clear" } },
  { { "4" }, { "5" }, { "6" }, { "*" }, { "%" }, { "^" }, { "DEL", act = "del" } },
  { { "1" }, { "2" }, { "3" }, { "-" }, { "sqrt", fn = true }, { "sin", fn = true }, { "cos", fn = true } },
  { { "0" }, { "." }, { "=", act = "eval" }, { "+" }, { "tan", fn = true }, { "log", fn = true }, { "pi" } },
  { { "ans" }, { "e" }, { "abs", fn = true }, { "asin", fn = true }, { "acos", fn = true }, { "atan", fn = true }, { "exp", fn = true } },
}

local function buttonBg(b)
  local a = b.act
  if a == "eval" then return 0x1E6E3A, 0xFFFFFF end
  if a == "clear" or a == "del" then return 0x7A2A2A, 0xFFFFFF end
  if b.fn then return 0x2C3446, 0xE6EDF3 end
  local l = b[1]
  if l == "/" or l == "*" or l == "%" or l == "^" or l == "-" or l == "+" or l == "(" or l == ")" then
    return 0x263244, 0xFFFFFF
  end
  return 0x1F2937, 0xE6EDF3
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
  if not realG then
    W(TR("calculator: no screen\n", "计算器: 无屏幕\n"))
    return
  end
  g = UI.canvas()
  local mono = (UI and UI.mono and UI.mono()) or false
  local W0, H0 = realG.getResolution()
  local nrows, ncols = #ROWS, #ROWS[1]
  local cw = math.floor((W0 - 2 - (ncols - 1)) / ncols)
  if cw > 10 then cw = 10 end
  if W0 < 36 or H0 < 11 or cw < 4 then
    W(TR("screen too small\n", "屏幕太小\n"))
    return
  end
  local padX = math.max(1, math.floor((W0 - (ncols * cw + ncols - 1)) / 2) + 1)
  local expr, result, err, lastVal = "", nil, nil, nil
  local justEval = false
  local history = {}
  local selR, selC = 1, 1
  local mode = "keypad"

  local function insert(s)
    if justEval then
      local first = s:sub(1, 1)
      if first:match("[%+%-%*/%%%^]") then
        expr = (lastVal or "") .. s
      else
        expr = s
      end
      justEval = false
    else
      expr = expr .. s
    end
    err = nil
  end

  local function doEval()
    local s = (expr:match("^%s*(.-)%s*$"))
    local v, e = evaluate(s, vars)
    if not v then
      err = e
      result = nil
      justEval = false
    else
      vars.ans = v
      local txt = fmt(v)
      result = txt
      err = nil
      lastVal = txt
      justEval = true
      history[#history + 1] = { e = s, r = txt }
      if #history > 30 then table.remove(history, 1) end
    end
  end

  local function clearAll()
    expr, result, err, lastVal = "", nil, nil, nil
    justEval = false
  end

  local function backspace()
    if #expr > 0 then expr = expr:sub(1, -2) end
    result, err = nil, nil
    justEval = false
  end

  local function press(b)
    local act = b.act
    if act == "eval" then doEval()
    elseif act == "clear" then clearAll()
    elseif act == "del" then backspace()
    else insert(b.fn and (b[1] .. "(") or b[1]) end
  end

  local function draw()
    if mono then
      bg(0) fg(0xFFFFFF)
    else
      bg(0x0B1220) fg(0xFFFFFF)
    end
    g.fill(1, 1, W0, H0, " ")
    local ansTxt = vars.ans ~= nil and fmt(vars.ans) or "-"
    if mono then
      bg(0) fg(0xFFFFFF)
    else
      bg(0x0B1220) fg(0x9CDCFE)
    end
    g.set(1, 1, cut(TR("Calculator   ans = %s", "计算器   ans = %s", ansTxt), W0))
    if mono then
      bg(0xFFFFFF) fg(0)
    else
      bg(0x1B2433) fg(0xFFFFFF)
    end
    g.fill(1, 2, W0, 1, " ")
    local maxE = math.max(1, W0 - 4)
    local ex = expr
    if #ex > maxE then ex = "..." .. ex:sub(-(maxE - 3)) end
    g.set(1, 2, cut(" > " .. ex, W0))
    bg(0) fg(0xFFFFFF)
    if err and err ~= "" then
      if not mono then fg(0xFF6B6B) end
      g.set(1, 3, cut(" ! " .. tostring(err), W0))
    elseif result and result ~= "" then
      if not mono then fg(0x7EE787) end
      g.set(1, 3, cut(" = " .. result, W0))
    end
    local top = 5
    for r = 1, nrows do
      local y = top + r - 1
      for ci = 1, ncols do
        local x = padX + (ci - 1) * (cw + 1)
        local b = ROWS[r][ci]
        if mode == "keypad" and r == selR and ci == selC then
          if mono then bg(0xFFFFFF) fg(0) else bg(0x3B82F6) fg(0xFFFFFF) end
        elseif mono then
          bg(0) fg(0xFFFFFF)
        else
          local bc, fc = buttonBg(b)
          bg(bc) fg(fc)
        end
        g.fill(x, y, cw, 1, " ")
        local label = cut(b[1], cw)
        local pad = math.max(0, math.floor((cw - strw(label)) / 2))
        g.set(x + pad, y, label)
      end
    end
    local hTop, hEnd = 11, H0 - 1
    if hTop <= hEnd and hEnd - hTop >= 1 then
      if mono then bg(0) fg(0xFFFFFF) else bg(0x0B1220) fg(0x64748B) end
      g.set(1, hTop, cut(TR("History", "历史记录"), W0))
      local n = 0
      for i = #history, 1, -1 do
        local y = hEnd - n
        if y <= hTop then break end
        if mono then bg(0) fg(0xFFFFFF) else bg(0x0B1220) fg(0x9CA3AF) end
        g.set(1, y, cut(" " .. history[i].e .. " = " .. history[i].r, W0))
        n = n + 1
      end
    end
    if mono then
      bg(0xFFFFFF) fg(0)
    else
      bg(0x1B2433) fg(0xE6EDF3)
    end
    g.fill(1, H0, W0, 1, " ")
    local hint
    if mode == "keypad" then
      hint = TR("arrows: move   enter/space: press   type: direct input   q: quit",
        "方向键: 选择  回车/空格: 按键  直接输入: 计算   q: 退出")
    else
      hint = TR("type expression   enter/=: calculate   backspace: delete   arrows: keypad   q: quit",
        "输入表达式  回车/=: 计算  退格: 删除  方向键: 键盘区   q: 退出")
    end
    g.set(1, H0, cut(hint, W0))
    bg(0) fg(0xFFFFFF)
    g.flush()
  end

  draw()
  while true do
    local c, k = pk()
    local ch = (c and c >= 32 and c < 127) and string.char(c) or ""
    local lch = ch:lower()
    local dirty = false
    if k == 1 or c == 1 or c == 27 or lch == "q" then
      break
    elseif k == 200 or c == 200 then
      mode = "keypad"
      selR = selR > 1 and selR - 1 or nrows
      dirty = true
    elseif k == 208 or c == 208 then
      mode = "keypad"
      selR = selR < nrows and selR + 1 or 1
      dirty = true
    elseif k == 203 or c == 203 then
      mode = "keypad"
      selC = selC > 1 and selC - 1 or ncols
      dirty = true
    elseif k == 205 or c == 205 then
      mode = "keypad"
      selC = selC < ncols and selC + 1 or 1
      dirty = true
    elseif k == 28 or k == 156 or c == 13 or c == 28 then
      if mode == "keypad" then press(ROWS[selR][selC]) else doEval() end
      dirty = true
    elseif c == 32 or k == 57 then
      if mode == "keypad" then
        press(ROWS[selR][selC])
        dirty = true
      end
    elseif k == 14 or c == 14 or c == 8 or c == 127 then
      backspace()
      mode = "type"
      dirty = true
    elseif k == 211 or c == 211 then
      clearAll()
      dirty = true
    elseif ch ~= "" then
      if lch == "=" then
        doEval()
        mode = "type"
        dirty = true
      elseif ch:match("[%d%+%-%*/%%%^%(%),%.]") or lch:match("[%a_]") then
        insert(lch)
        mode = "type"
        dirty = true
      end
    end
    if dirty then draw() end
  end
  bg(0) fg(0xFFFFFF)
  clr()
  W(TR("calculator: closed\n", "计算器: 已关闭\n"))
end
