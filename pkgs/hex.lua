-- hex 1.0 - hex file viewer with scrolling and goto (adds: hex; deps: ui)
-- Usage: hex <file> [offset]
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

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  return c, k
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local function parseOff(s)
  s = tostring(s or ""):match("^%s*(.-)%s*$")
  if s == "" then return nil end
  if s:match("^0[xX]%x+$") then return tonumber(s:sub(3), 16) end
  if s:match("^%d+$") then return tonumber(s) end
  if s:match("^%x+$") then return tonumber(s, 16) end
  return nil
end

D.hex = function(a)
  local path, offArg = (a or ""):match("^%s*(%S+)%s*(%S*)")
  if not path then
    W(TR("usage: hex <file> [offset]\n", "用法: hex <文件> [偏移]\n"))
    return
  end
  local data = R(path)
  if type(data) ~= "string" then
    W(TR("file not found: ", "文件不存在: ") .. path .. "\n")
    return
  end
  local size = #data
  local bpr = W0 >= 80 and 16 or 8
  local rows = math.max(1, H0 - 2)
  local totalRows = math.max(1, math.ceil(size / bpr))
  local maxTop = math.max(0, totalRows - rows)
  local top = 0
  local startOff = parseOff(offArg)
  if startOff then top = math.max(0, math.min(maxTop, math.floor(startOff / bpr))) end

  local function rowLine(base)
    local hx, as = {}, {}
    for i = 0, bpr - 1 do
      local b = data:byte(base + i + 1)
      if b then
        hx[#hx + 1] = string.format("%02X", b)
        as[#as + 1] = (b >= 32 and b < 127) and string.char(b) or "."
      else
        hx[#hx + 1] = "  "
        as[#as + 1] = " "
      end
    end
    return string.format("%08X  %s  |%s|", base, table.concat(hx, " "), table.concat(as))
  end

  clr()
  while true do
    local out = {}
    out[#out + 1] = TR("Hex ", "十六进制 ") .. path .. TR("  size ", "  大小 ") .. size .. string.format("  0x%X", top * bpr)
    if size == 0 then
      out[#out + 1] = TR("(empty file)", "(空文件)")
    else
      for r = 0, rows - 1 do
        local base = (top + r) * bpr
        if base >= size then break end
        out[#out + 1] = rowLine(base)
      end
    end
    out[#out + 1] = TR("up/down scroll  PgUp/PgDn page  g goto  q quit",
      "上下键滚动  PgUp/PgDn 翻页  g 跳转  q 退出")
    clr()
    local n = math.min(#out, H0)
    for i = 1, n do
      W(cut(out[i], W0))
      if i < n then W("\n") end
    end
    local c, k = pk()
    local ch = chof(c)
    if k == 1 or c == 1 or c == 27 or ch == "q" then break end
    if k == 200 or c == 200 or ch == "w" then
      if top > 0 then top = top - 1 end
    elseif k == 208 or c == 208 or ch == "s" then
      if top < maxTop then top = top + 1 end
    elseif k == 201 or ch == "k" then
      top = math.max(0, top - rows)
    elseif k == 209 or ch == "j" then
      top = math.min(maxTop, top + rows)
    elseif ch == "g" then
      W(cut(TR("offset (hex or decimal): ", "偏移 (十六进制或十进制): "), W0))
      local v = parseOff(I())
      if v then
        local last = size > 0 and (size - 1) or 0
        v = math.max(0, math.min(last, math.floor(v)))
        top = math.max(0, math.min(maxTop, math.floor(v / bpr)))
      end
    end
  end
  clr()
  W(TR("hex: closed\n", "hex: 已关闭\n"))
end
