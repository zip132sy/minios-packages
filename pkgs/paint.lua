-- paint 1.5 - simple drawing app with BMP image save/load (adds: paint; deps: ui)
-- Usage: paint [file]   (default /paint.bmp; legacy text drawings still load)
local realG = fd("gpu")
if not realG then return end
local W0, H0 = realG.getResolution()
local g
local bw = math.max(8, math.min(W0, 60))
local bh = math.max(4, math.min(H0 - 3, 20))
local ox = math.max(1, math.floor((W0 - bw) / 2) + 1)
local oy = 2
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

local function bg(c) if g.setBackground then g.setBackground(c) end end
local function fg(c) if g.setForeground then g.setForeground(c) end end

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

local COLORS = { 0xFF5555, 0x55FF55, 0x5588FF, 0xFFFF55, 0xFF66FF, 0x55FFFF, 0xFFFFFF, 0xFF9944 }

local canvas = {}
local fn, sel, cx, cy, msg = "/paint.bmp", 1, 1, 1, ""
local mono = false
local BMP_SCALE = 4

local function clearAll()
  for y = 1, bh do
    canvas[y] = {}
    for x = 1, bw do canvas[y][x] = 0 end
  end
end

local function drawCell(x, y, cur)
  local v = canvas[y][x]
  if mono then
    -- Low depth / monochrome screens: colors cannot be told apart, so each
    -- painted cell shows its color number; the cursor is inverse video.
    local ch = v > 0 and tostring(v) or " "
    if cur then
      bg(0xFFFFFF) fg(0)
      g.set(ox + x - 1, oy + y - 1, v > 0 and ch or "+")
    else
      bg(0) fg(0xFFFFFF)
      g.set(ox + x - 1, oy + y - 1, ch)
    end
    bg(0) fg(0xFFFFFF)
    return
  end
  local col = v > 0 and COLORS[v] or 0
  bg(col) fg(0xFFFFFF)
  g.set(ox + x - 1, oy + y - 1, cur and "+" or " ")
  bg(0) fg(0xFFFFFF)
end

local function title()
  bg(0) fg(0xFFFFFF)
  local cl = sel == 0 and TR("eraser", "橡皮") or tostring(sel)
  local line = TR("paint ", "画板 ") .. fn .. TR("  color ", "  颜色 ") .. cl .. (msg ~= "" and ("  " .. msg) or "")
  g.set(1, 1, cut(line, W0))
  local tip = TR("arrows move  space paint  1-8 color  0/e erase  c clear  s save  l load  q quit", "方向键 移动  空格 绘制  1-8 颜色  0/e 橡皮  c 清空  s 保存  l 读取  q 退出")
  g.set(1, H0, cut(tip, W0))
end

local function drawAll()
  bg(0) fg(0xFFFFFF)
  g.fill(1, 2, W0, H0 - 1, " ")
  for y = 1, bh do
    for x = 1, bw do
      if canvas[y][x] > 0 then drawCell(x, y, false) end
    end
  end
  drawCell(cx, cy, true)
  title()
  g.flush()
end

-- ---------- BMP image (8-bit palette, 256-colour small image) ----------
local function u16(n)
  return string.char(n % 256, math.floor(n / 256) % 256)
end

local function u32(n)
  return string.char(n % 256, math.floor(n / 256) % 256,
    math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256)
end

local function packBMP()
  local w, h = bw * BMP_SCALE, bh * BMP_SCALE
  local rowPad = (4 - (w % 4)) % 4
  local rowSize = w + rowPad
  local pixelSize = rowSize * h
  local paletteOff = 14 + 40
  local dataOff = paletteOff + 256 * 4
  local out = {
    "BM", u32(dataOff + pixelSize), u16(0), u16(0), u32(dataOff),
    u32(40), u32(w), u32(h), u16(1), u16(8), u32(0), u32(pixelSize),
    u32(2835), u32(2835), u32(256), u32(256),
  }
  local pal = { "\0\0\0\0" }
  for i = 1, 8 do
    local c = COLORS[i] or 0
    pal[#pal + 1] = string.char(c % 256, math.floor(c / 256) % 256, math.floor(c / 65536) % 256, 0)
  end
  for _ = 9, 255 do pal[#pal + 1] = "\0\0\0\0" end
  out[#out + 1] = table.concat(pal)
  local pad = string.rep("\0", rowPad)
  local rows = {}
  for y = bh, 1, -1 do
    local row = {}
    for x = 1, bw do
      local v = canvas[y][x] or 0
      if v < 0 or v > 8 then v = 0 end
      row[#row + 1] = string.rep(string.char(v), BMP_SCALE)
    end
    local lineTxt = table.concat(row) .. pad
    for _ = 1, BMP_SCALE do rows[#rows + 1] = lineTxt end
  end
  out[#out + 1] = table.concat(rows)
  return table.concat(out), w, h
end

local function rgbToIndex(rgb)
  if rgb == 0 then return 0 end
  for i = 1, 8 do
    if COLORS[i] == rgb then return i end
  end
  -- nearest palette colour for externally edited BMPs
  local br, bgc, bb = math.floor(rgb / 65536) % 256, math.floor(rgb / 256) % 256, rgb % 256
  local best, bestD = 0, 1e9
  for i = 1, 8 do
    local c = COLORS[i]
    local cr, cg, cb = math.floor(c / 65536) % 256, math.floor(c / 256) % 256, c % 256
    local d = (br - cr) ^ 2 + (bgc - cg) ^ 2 + (bb - cb) ^ 2
    if d < bestD then bestD, best = d, i end
  end
  return best
end

local function unpackBMP(d)
  if type(d) ~= "string" or #d < 54 or d:sub(1, 2) ~= "BM" then return nil end
  local function le16(off)
    local a, b = d:byte(off + 1, off + 2)
    if not a or not b then return 0 end
    return a + b * 256
  end
  local function le32(off)
    local a, b, c, e = d:byte(off + 1, off + 4)
    if not a or not b or not c or not e then return 0 end
    return a + b * 256 + c * 65536 + e * 16777216
  end
  local dataOff = le32(10)
  local hdrSize = le32(14)
  if hdrSize < 40 then return nil end
  local w = le32(18)
  local h = le32(22)
  local flip = false
  if h < 0 then flip, h = true, -h end
  if w <= 0 or h <= 0 or le16(26) ~= 1 or le16(28) ~= 8 or le32(30) ~= 0 then return nil end
  if dataOff <= 0 or dataOff >= #d then return nil end
  local palOff = 14 + hdrSize
  local pal = {}
  for i = 0, 255 do
    local off = palOff + i * 4
    if off + 3 > #d then break end
    local b, g, r = d:byte(off + 1, off + 3)
    pal[i] = (r or 0) * 65536 + (g or 0) * 256 + (b or 0)
  end
  local rowSize = math.floor((w + 3) / 4) * 4
  for cyi = 1, bh do
    for cxi = 1, bw do
      local sx = math.floor((cxi - 1) * BMP_SCALE + BMP_SCALE / 2)
      local syTop = math.floor((cyi - 1) * BMP_SCALE + BMP_SCALE / 2)
      local sy = flip and syTop or (h - 1 - syTop)
      if sx < 0 then sx = 0 end
      if sx >= w then sx = w - 1 end
      local idx = d:byte(dataOff + sy * rowSize + sx + 1)
      if idx == nil then return nil end
      canvas[cyi][cxi] = rgbToIndex(pal[idx] or 0)
    end
  end
  return true
end

local function save()
  local p = A(fn)
  local data, w, h = packBMP()
  if V(p, data) then
    msg = TR("saved ", "已保存 ") .. p .. string.format(" (BMP %dx%d)", w, h)
  else
    msg = TR("save failed", "保存失败")
  end
end

local function loadLegacy(d)
  for y = 1, bh do
    for x = 1, bw do canvas[y][x] = 0 end
  end
  local y = 0
  for line in (d .. "\n"):gmatch("(.-)\r?\n") do
    y = y + 1
    if y > bh then break end
    for x = 1, math.min(#line, bw) do
      local v = tonumber(line:sub(x, x))
      if v and v >= 0 and v <= 8 then canvas[y][x] = v end
    end
  end
end

local function load()
  local p = A(fn)
  local d = R(p)
  if not d then msg = TR("not found", "未找到") return end
  if d:sub(1, 2) == "BM" then
    for y = 1, bh do
      for x = 1, bw do canvas[y][x] = 0 end
    end
    if not unpackBMP(d) then
      msg = TR("bad BMP image", "无效的 BMP 图片")
      return
    end
  else
    loadLegacy(d)
  end
  msg = TR("loaded ", "已加载 ") .. p
end

local function move(dx, dy)
  local nx, ny = cx + dx, cy + dy
  if nx < 1 or nx > bw or ny < 1 or ny > bh then return end
  drawCell(cx, cy, false)
  cx, cy = nx, ny
  drawCell(cx, cy, true)
end

local function paintAt()
  canvas[cy][cx] = sel
  drawCell(cx, cy, true)
end

D.paint = function(a)
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  local arg = (a or ""):match("^%s*(.-)%s*$")
  if arg ~= "" then fn = arg end
  clearAll()
  bg(0) fg(0xFFFFFF)
  drawAll()
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      msg = ""
      if k == 200 or c == 200 then move(0, -1)
      elseif k == 208 or c == 208 then move(0, 1)
      elseif k == 203 or c == 203 then move(-1, 0)
      elseif k == 205 or c == 205 then move(1, 0)
      elseif c == 32 or k == 57 or c == 57 then paintAt()
      elseif ch == "e" or ch == "0" then sel = 0
      elseif ch >= "1" and ch <= "8" then sel = tonumber(ch)
      elseif ch == "c" then clearAll() drawAll()
      elseif ch == "s" then save()
      elseif ch == "l" then load() drawAll()
      end
      title()
      g.flush()
    end
  end
  bg(0) fg(0xFFFFFF)
  clr()
  W(TR("paint: closed ", "画板: 已关闭 ") .. fn .. "\n")
end
