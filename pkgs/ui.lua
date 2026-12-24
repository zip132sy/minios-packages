-- ui 1.4 - small screen helpers for MiniOS apps (global UI)
UI = {}

local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
UI.tr = TR

function UI.width()
  local ok, g = pcall(fd, "gpu")
  if ok and g then
    local ok2, w = pcall(g.getResolution)
    if ok2 and w then return w end
  end
  return 80
end

-- ---------- display color capability ----------
-- Full color output needs 8-bit depth (256 colors). Screens that report a
-- lower current or maximum depth (4-bit / 16 colors, or 1-bit monochrome)
-- cannot be trusted to show custom RGB colors: shades collapse, light text on
-- a light tile can vanish, and different colors look identical. Apps query
-- UI.mono() and switch to a monochrome-safe layout using only black/white,
-- inverse video for highlights and characters/markers to tell items apart.
function UI.colorDepth()
  local ok, g = pcall(fd, "gpu")
  if ok and g and g.getDepth then
    local okd, d = pcall(g.getDepth)
    if okd and type(d) == "number" then return d end
  end
  return 8
end

function UI.maxColorDepth()
  local ok, g = pcall(fd, "gpu")
  if ok and g and g.maxDepth then
    local okd, d = pcall(g.maxDepth)
    if okd and type(d) == "number" then return d end
  end
  return 8
end

-- True when the display cannot reliably show full 8-bit color output.
function UI.mono()
  return UI.colorDepth() < 8 or UI.maxColorDepth() < 8
end

-- True when the display supports full 8-bit color output.
function UI.highColor()
  return not UI.mono()
end

function UI.line(c)
  W(string.rep(c or "-", UI.width()) .. "\n")
end

function UI.ask(prompt)
  W(prompt or "> ")
  return I()
end

local screenEpoch = 0

-- Tell incremental renderers that the screen was changed behind their back
-- (for example a text prompt written with W()).
function UI.invalidate()
  screenEpoch = screenEpoch + 1
end

function UI.clear()
  screenEpoch = screenEpoch + 1
  local ok, g = pcall(fd, "gpu")
  if ok and g then
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
  end
  L()
end

-- Seamless full-screen renderer: build a list of lines (one per row) and call
-- the returned function. Only rows whose text changed are written via gpu.set,
-- so periodic refreshes and key presses never blank the whole screen.
-- Calling UI.clear()/UI.invalidate() or creating another UI.screen() forces a
-- full repaint the next time this renderer is used.
function UI.screen()
  screenEpoch = screenEpoch + 1
  local mine = screenEpoch
  local prev = {}
  local ok, g = pcall(fd, "gpu")
  local w, h = 80, 25
  if ok and g then
    local ok2, ww, hh = pcall(g.getResolution)
    if ok2 and ww and hh then w, h = ww, hh end
  end
  local function fit(s)
    s = tostring(s or "")
    if CUTW then s = CUTW(s, w) elseif #s > w then s = s:sub(1, w) end
    if STRW then
      local d = w - STRW(s)
      if d > 0 then s = s .. string.rep(" ", d) end
    elseif #s < w then
      s = s .. string.rep(" ", w - #s)
    end
    return s
  end
  if not (ok and g) then
    return function(lines)
      L()
      lines = lines or {}
      for i = 1, math.min(#lines, h) do
        W(tostring(lines[i] or "") .. "\n")
      end
    end
  end
  return function(lines, forceRows)
    lines = lines or {}
    if mine ~= screenEpoch then
      mine = screenEpoch
      prev = {}
    end
    if forceRows == true then
      prev = {}
    elseif type(forceRows) == "table" then
      for y in pairs(forceRows) do prev[y] = nil end
    end
    if g.setBackground then g.setBackground(0) end
    if g.setForeground then g.setForeground(0xFFFFFF) end
    for y = 1, h do
      local line = fit(lines[y] or "")
      if prev[y] ~= line then
        prev[y] = line
        g.set(1, y, line)
      end
    end
  end
end

-- Default 16-colour palette (Minecraft / OpenComputers standard) plus the 240
-- fixed 3-3-2 colours for 8-bit palette indices 16..255.
local UI_PALETTE = {
  [0] = 0x000000, [1] = 0x0000AA, [2] = 0x00AA00, [3] = 0x00AAAA,
  [4] = 0xAA0000, [5] = 0xAA00AA, [6] = 0xFFAA00, [7] = 0xAAAAAA,
  [8] = 0x555555, [9] = 0x5555FF, [10] = 0x55FF55, [11] = 0x55FFFF,
  [12] = 0xFF5555, [13] = 0xFF55FF, [14] = 0xFFFF55, [15] = 0xFFFFFF,
}
for i = 16, 255 do
  local r, gg, b = math.floor(i / 32) % 8, math.floor(i / 4) % 8, i % 4
  UI_PALETTE[i] = math.floor(r * 255 / 7) * 65536 + math.floor(gg * 255 / 7) * 256 + math.floor(b * 255 / 3)
end
local function uiPaletteColor(idx)
  idx = math.floor(tonumber(idx) or -1)
  if idx < 0 or idx > 255 then return nil end
  return UI_PALETTE[idx] or 0
end
-- Accept 24-bit RGB (0xRRGGBB), palette indices 0..15 (compat with apps using
-- gpu palette numbers) or explicit palette indices when isPalette is true.
local function uiResolveColor(c, isPalette, def)
  local n = tonumber(c)
  if not n then return def end
  n = math.floor(n)
  if isPalette then
    local col = uiPaletteColor(n)
    if col then return col end
    return 0
  end
  if n >= 0 and n <= 15 then return UI_PALETTE[n] or n end
  if n < 0 then return 0 end
  if n > 0xFFFFFF then return 0xFFFFFF end
  return n
end

-- Seamless buffered canvas for graphics apps: same setBackground/setForeground/
-- set/fill calls as gpu, buffered into a virtual screen; flush() writes only
-- changed cell runs through gpu.set, so full-screen redraw code never blanks
-- the display. Call flush() after each frame/redraw.
function UI.canvas()
  screenEpoch = screenEpoch + 1
  local seenEpoch = screenEpoch
  local ok, real = pcall(fd, "gpu")
  local w, h = 80, 25
  if ok and real then
    local ok2, ww, hh = pcall(real.getResolution)
    if ok2 and ww and hh then w, h = ww, hh end
  end
  if not (ok and real) then
    return {
      setBackground = function() end, setForeground = function() end,
      set = function() end, fill = function() end, flush = function() end,
    }
  end
  local cCh, cBg, cFg = {}, {}, {}
  local sCh, sBg, sFg = {}, {}, {}
  for y = 1, h do
    cCh[y], cBg[y], cFg[y] = {}, {}, {}
    sCh[y], sBg[y], sFg[y] = {}, {}, {}
    for x = 1, w do
      cCh[y][x] = " "
      cBg[y][x] = 0
      cFg[y][x] = 0xFFFFFF
    end
  end
  local bg, fg = 0, 0xFFFFFF
  local api = {}
  function api.setBackground(c, isPalette) bg = uiResolveColor(c, isPalette, 0) end
  function api.setForeground(c, isPalette) fg = uiResolveColor(c, isPalette, 0xFFFFFF) end
  function api.fill(x, y, fw, fh, ch)
    local fillCh = tostring(ch or " ")
    if fillCh == "" then fillCh = " " end
    fillCh = fillCh:match(".[\128-\191]*") or " "
    local x1 = math.max(1, math.floor(tonumber(x) or 1))
    local y1 = math.max(1, math.floor(tonumber(y) or 1))
    local x2 = math.min(w, x1 + math.floor(tonumber(fw) or 0) - 1)
    local y2 = math.min(h, y1 + math.floor(tonumber(fh) or 0) - 1)
    for yy = y1, y2 do
      local rowCh, rowBg, rowFg = cCh[yy], cBg[yy], cFg[yy]
      for xx = x1, x2 do
        rowCh[xx] = fillCh
        rowBg[xx] = bg
        rowFg[xx] = fg
      end
    end
  end
  function api.set(x, y, s)
    y = math.floor(tonumber(y) or 0)
    if y < 1 or y > h then return end
    local xx = math.floor(tonumber(x) or 0)
    local rowCh, rowBg, rowFg = cCh[y], cBg[y], cFg[y]
    for ch in tostring(s or ""):gmatch(".[\128-\191]*") do
      local cw = 1
      if CHW then
        local okc, n = pcall(CHW, ch)
        if okc and type(n) == "number" and n > 0 then cw = n end
      end
      if xx > w then break end
      if cw <= 1 then
        if xx >= 1 then
          rowCh[xx] = ch
          rowBg[xx] = bg
          rowFg[xx] = fg
        end
        xx = xx + 1
      else
        if xx >= 1 then
          rowCh[xx] = ch
          rowBg[xx] = bg
          rowFg[xx] = fg
          for k = 1, cw - 1 do
            if xx + k <= w then
              rowCh[xx + k] = ""
              rowBg[xx + k] = bg
              rowFg[xx + k] = fg
            end
          end
        end
        xx = xx + cw
      end
    end
  end
  function api.flush()
    if seenEpoch ~= screenEpoch then
      seenEpoch = screenEpoch
      for y = 1, h do
        for x = 1, w do
          sCh[y][x], sBg[y][x], sFg[y][x] = nil, nil, nil
        end
      end
    end
    local lastBg, lastFg
    for y = 1, h do
      local x = 1
      local rowCh, rowBg, rowFg = cCh[y], cBg[y], cFg[y]
      local prCh, prBg, prFg = sCh[y], sBg[y], sFg[y]
      while x <= w do
        local rb, rf = rowBg[x], rowFg[x]
        local start = x
        local dirty = false
        local parts = {}
        while x <= w and rowBg[x] == rb and rowFg[x] == rf do
          if prCh[x] ~= rowCh[x] or prBg[x] ~= rb or prFg[x] ~= rf then dirty = true end
          if rowCh[x] ~= "" then parts[#parts + 1] = rowCh[x] end
          x = x + 1
        end
        local last = x - 1
        if dirty then
          local text = table.concat(parts)
          if text ~= "" then
            if lastBg ~= rb then
              if real.setBackground then real.setBackground(rb) end
              lastBg = rb
            end
            if lastFg ~= rf then
              if real.setForeground then real.setForeground(rf) end
              lastFg = rf
            end
            real.set(start, y, text)
          end
          for k = start, last do
            prCh[k], prBg[k], prFg[k] = rowCh[k], rowBg[k], rowFg[k]
          end
        end
      end
    end
    if real.setBackground then real.setBackground(0) end
    if real.setForeground then real.setForeground(0xFFFFFF) end
  end
  return api
end

function UI.pause(msg)
  W(msg or TR("press a key", "按任意键"))
  while true do
    local ev = computer.pullSignal()
    if ev == "key_down" then break end
  end
end
