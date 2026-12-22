-- piano 1.2 - on-screen piano that beeps notes (adds: piano; deps: ui)
-- Keys: a s d f g h j k white, w e t y u black, [ ] octave, q quit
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

local function center(s, n)
  s = tostring(s or "")
  if #s >= n then return s:sub(1, n) end
  local left = math.floor((n - #s) / 2)
  local right = n - #s - left
  return string.rep(" ", left) .. s .. string.rep(" ", right)
end

local NOTES = {
  [0] = "C", [1] = "C#", [2] = "D", [3] = "D#", [4] = "E", [5] = "F",
  [6] = "F#", [7] = "G", [8] = "G#", [9] = "A", [10] = "A#", [11] = "B",
}

local WHITE = {
  { "a", 0 }, { "s", 2 }, { "d", 4 }, { "f", 5 },
  { "g", 7 }, { "h", 9 }, { "j", 11 }, { "k", 12 },
}
local BLACK = {
  { "w", 1, 0 }, { "e", 3, 1 }, { "t", 6, 3 }, { "y", 8, 4 }, { "u", 10, 5 },
}
local KEYOFF = {}
for _, w in ipairs(WHITE) do KEYOFF[w[1]] = w[2] end
for _, b in ipairs(BLACK) do KEYOFF[b[1]] = b[2] end

local function midiOf(oct, off)
  return (oct + 1) * 12 + off
end

D.piano = function()
  if H0 < 9 or W0 < 40 then
    W(TR("screen too small\n", "屏幕太小\n"))
    return
  end
  local mono = (UI and UI.mono and UI.mono()) or false
  local oct = 4
  local lastKey = nil
  local lastLabel, lastFreq = "--", nil

  local function play(k)
    local off = KEYOFF[k]
    if not off then return end
    local midi = midiOf(oct, off)
    local freq = 440 * 2 ^ ((midi - 69) / 12)
    lastKey = k
    lastLabel = NOTES[midi % 12] .. tostring(math.floor(midi / 12) - 1)
    lastFreq = freq
    if computer.beep then pcall(computer.beep, freq, 0.35) end
  end

  local prevG = {}
  local function put(x, y, s, bcol, fcol)
    s = tostring(s or "")
    local key = y * 1000 + x
    local val = tostring(bcol) .. ":" .. tostring(fcol) .. ":" .. s
    if prevG[key] ~= val then
      prevG[key] = val
      if bcol then bg(bcol) end
      if fcol then fg(fcol) end
      g.set(x, y, s)
    end
  end
  local function fit(s)
    s = cut(s, W0)
    return s .. string.rep(" ", math.max(0, W0 - #s))
  end

  local function drawPiano()
    local ox = math.max(1, math.floor((W0 - 32) / 2) + 1)
    local top = 3
    local lastTxt = lastFreq and (lastLabel .. " " .. string.format("%.2f Hz", lastFreq)) or "--"
    put(1, 1, fit(TR("Piano   octave %d   last: %s", "钢琴   八度 %d   最近: %s", oct, lastTxt)), 0, 0xFFFFFF)
    for i, w in ipairs(WHITE) do
      local col = ox + (i - 1) * 4
      local pressed = lastKey == w[1]
      local bcol, fcol
      if mono then
        -- Low depth / monochrome screens: white on black, pressed key inverted.
        bcol, fcol = pressed and 0xFFFFFF or 0, pressed and 0 or 0xFFFFFF
      else
        bcol = pressed and 0x5C9CFF or 0xE8E8E8
        fcol = pressed and 0xFFFFFF or 0x000000
      end
      local wmidi = midiOf(oct, w[2])
      put(col, top + 2, center(NOTES[wmidi % 12] .. tostring(math.floor(wmidi / 12) - 1), 4), bcol, fcol)
      put(col, top + 3, center(w[1], 4), bcol, fcol)
    end
    for _, b in ipairs(BLACK) do
      local col = ox + b[3] * 4 + 3
      local pressed = lastKey == b[1]
      local bcol, fcol
      if mono then
        bcol, fcol = pressed and 0xFFFFFF or 0, pressed and 0 or 0xFFFFFF
      else
        bcol, fcol = pressed and 0xFF5555 or 0x222222, 0xFFFFFF
      end
      put(col, top, cut(NOTES[midiOf(oct, b[2]) % 12], 2), bcol, fcol)
      put(col, top + 1, center(b[1], 2), bcol, fcol)
    end
    put(1, top + 6, fit(TR("a s d f g h j k: white keys   w e t y u: black keys   [ ] octave   q quit",
      "a s d f g h j k: 白键   w e t y u: 黑键   [ ] 八度   q 退出")), 0, 0xFFFFFF)
  end

  bg(0) fg(0xFFFFFF)
  g.fill(1, 1, W0, H0, " ")
  prevG = {}
  drawPiano()
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break end
      if ch == "]" or ch == "+" or ch == "=" then
        if oct < 7 then oct = oct + 1 end
        drawPiano()
      elseif ch == "[" or ch == "-" then
        if oct > 1 then oct = oct - 1 end
        drawPiano()
      elseif KEYOFF[ch] then
        play(ch)
        drawPiano()
      end
    end
  end
  bg(0) fg(0xFFFFFF)
  clr()
  W(TR("piano: closed\n", "piano: 已关闭\n"))
end
