-- 3d 1.4 - rotating 3D model viewer with realtime FPS counter in the top-right corner (adds: 3d, cube; deps: ui)
-- Models: cube, cone, pyramid, sphere, cylinder, torus
-- Keys: 1-6/m model, +/- size, arrows rotate, space pause, r reset, q quit
local realG = fd("gpu")
if not realG then return end
local W0, H0 = realG.getResolution()
local g
local PI = math.pi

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

local function clr()
  if UI and UI.clear then UI.clear() else L() end
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local KEYALT = {
  [0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
  [0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
  [0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
  [0x15]=121,[0x2C]=122,
  [0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,[0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,
  [0x39]=32,
}

local function addPoint(t, x, y, z, nx, ny, nz)
  t[#t + 1] = { x = x, y = y, z = z, nx = nx, ny = ny, nz = nz }
end

local function norm3(x, y, z)
  local l = math.sqrt(x * x + y * y + z * z)
  if l < 1e-9 then return 0, 1, 0 end
  return x / l, y / l, z / l
end

local function genCube()
  local t, n = {}, 8
  local function face(axis, sign)
    for i = 0, n do
      local a = -1 + 2 * i / n
      for j = 0, n do
        local b = -1 + 2 * j / n
        if axis == 1 then addPoint(t, sign, a, b, sign, 0, 0)
        elseif axis == 2 then addPoint(t, a, sign, b, 0, sign, 0)
        else addPoint(t, a, b, sign, 0, 0, sign) end
      end
    end
  end
  for _, s in ipairs({ -1, 1 }) do
    face(1, s) face(2, s) face(3, s)
  end
  return t
end

local function genCone()
  local t = {}
  local rings, segs = 10, 24
  local nl = math.sqrt(1.25)
  for r = 0, rings - 1 do
    local k = r / rings
    local rad = 1 - k
    local y = -1 + 2 * k
    for s = 0, segs - 1 do
      local a = s / segs * PI * 2
      local c, si = math.cos(a), math.sin(a)
      addPoint(t, rad * c, y, rad * si, c / nl, 0.5 / nl, si / nl)
    end
  end
  for rr = 1, 4 do
    local rad = rr / 4
    for s = 0, segs - 1 do
      local a = s / segs * PI * 2
      addPoint(t, rad * math.cos(a), -1, rad * math.sin(a), 0, -1, 0)
    end
  end
  return t
end

local function genPyramid()
  local t = {}
  local base = { { -1, -1, 1 }, { 1, -1, 1 }, { 1, -1, -1 }, { -1, -1, -1 } }
  local apex = { 0, 1, 0 }
  local n = 8
  for fi = 1, 4 do
    local A = base[fi]
    local B = base[fi % 4 + 1]
    local v1x, v1y, v1z = B[1] - A[1], B[2] - A[2], B[3] - A[3]
    local v2x, v2y, v2z = apex[1] - A[1], apex[2] - A[2], apex[3] - A[3]
    local nx = v1y * v2z - v1z * v2y
    local ny = v1z * v2x - v1x * v2z
    local nz = v1x * v2y - v1y * v2x
    nx, ny, nz = norm3(nx, ny, nz)
    local mx = (A[1] + B[1] + apex[1]) / 3
    local my = (A[2] + B[2] + apex[2]) / 3
    local mz = (A[3] + B[3] + apex[3]) / 3
    if mx * nx + my * ny + mz * nz < 0 then nx, ny, nz = -nx, -ny, -nz end
    for i = 0, n do
      for j = 0, n - i do
        local a, b = i / n, j / n
        local c = 1 - a - b
        addPoint(t,
          A[1] * a + B[1] * b + apex[1] * c,
          A[2] * a + B[2] * b + apex[2] * c,
          A[3] * a + B[3] * b + apex[3] * c,
          nx, ny, nz)
      end
    end
  end
  for i = 0, n do
    local x = -1 + 2 * i / n
    for j = 0, n do
      local z = -1 + 2 * j / n
      addPoint(t, x, -1, z, 0, -1, 0)
    end
  end
  return t
end

local function genSphere()
  local t = {}
  local lat, lon = 12, 24
  for i = 1, lat - 1 do
    local phi = -PI / 2 + PI * i / lat
    local cp, sp = math.cos(phi), math.sin(phi)
    for j = 0, lon - 1 do
      local th = PI * 2 * j / lon
      local x, z = cp * math.cos(th), cp * math.sin(th)
      addPoint(t, x, sp, z, x, sp, z)
    end
  end
  addPoint(t, 0, 1, 0, 0, 1, 0)
  addPoint(t, 0, -1, 0, 0, -1, 0)
  return t
end

local function genCylinder()
  local t = {}
  local rings, segs = 10, 24
  for r = 0, rings do
    local y = -1 + 2 * r / rings
    for s = 0, segs - 1 do
      local a = s / segs * PI * 2
      local c, si = math.cos(a), math.sin(a)
      addPoint(t, c, y, si, c, 0, si)
    end
  end
  for rr = 1, 4 do
    local rad = rr / 4
    for _, sy in ipairs({ -1, 1 }) do
      for s = 0, segs - 1 do
        local a = s / segs * PI * 2
        addPoint(t, rad * math.cos(a), sy, rad * math.sin(a), 0, sy, 0)
      end
    end
  end
  return t
end

local function genTorus()
  local t = {}
  local R, r, U, V = 0.7, 0.3, 24, 12
  for ui = 0, U - 1 do
    local u = PI * 2 * ui / U
    local cu, su = math.cos(u), math.sin(u)
    for vi = 0, V - 1 do
      local v = PI * 2 * vi / V
      local cv, sv = math.cos(v), math.sin(v)
      local x = (R + r * cv) * cu
      local y = r * sv
      local z = (R + r * cv) * su
      addPoint(t, x, y, z, cv * cu, sv, cv * su)
    end
  end
  return t
end

local MODELS = {
  { name = "cube", gen = genCube },
  { name = "cone", gen = genCone },
  { name = "pyramid", gen = genPyramid },
  { name = "sphere", gen = genSphere },
  { name = "cylinder", gen = genCylinder },
  { name = "torus", gen = genTorus },
}

local RAMP = " .:-=+*#%@"

local function draw(modelName, points, size, yaw, pitch, auto, msg, fps)
  local cols = W0
  local rows = H0 - 3
  local grid, zbuf = {}, {}
  for y = 1, rows do
    grid[y] = {}
    zbuf[y] = {}
    for x = 1, cols do
      grid[y][x] = " "
      zbuf[y][x] = 1e9
    end
  end
  local cyaw, syaw = math.cos(yaw), math.sin(yaw)
  local cp, sp = math.cos(pitch), math.sin(pitch)
  local S = 0.55 + size * 0.11
  local D = 4
  local fx = W0 * 0.85
  local fy = rows * 1.35
  local cx, cy = cols / 2 + 0.5, rows / 2 + 0.5
  local Lx, Ly, Lz = 0.5, 0.6, 0.62
  local rlen = #RAMP
  for _, p in ipairs(points) do
    local x, y, z = p.x, p.y, p.z
    local x1 = x * cyaw + z * syaw
    local z1 = -x * syaw + z * cyaw
    local y2 = y * cp - z1 * sp
    local z2 = y * sp + z1 * cp
    local denom = D - z2 * S
    if denom > 0.2 then
      local sx = math.floor(cx + (x1 * S * fx) / denom + 0.5)
      local sy = math.floor(cy - (y2 * S * fy) / denom + 0.5)
      if sx >= 1 and sx <= cols and sy >= 1 and sy <= rows then
        if denom < zbuf[sy][sx] then
          zbuf[sy][sx] = denom
          local nx, ny, nz = p.nx, p.ny, p.nz
          local nx1 = nx * cyaw + nz * syaw
          local nz1 = -nx * syaw + nz * cyaw
          local ny2 = ny * cp - nz1 * sp
          local nz2 = ny * sp + nz1 * cp
          local d = nx1 * Lx + ny2 * Ly + nz2 * Lz
          local b = 0.25 + (d > 0 and d * 0.75 or 0)
          if b > 1 then b = 1 end
          local idx = math.floor(b * (rlen - 1) + 0.5) + 1
          grid[sy][sx] = RAMP:sub(idx, idx)
        end
      end
    end
  end
  if g.setBackground then g.setBackground(0) end
  if g.setForeground then g.setForeground(0xFFFFFF) end
  local title = TR("3D model: ", "3D 模型: ") .. modelName .. TR("  size ", "  尺寸 ") .. tostring(size) ..
    "  " .. (auto and TR("rotating", "旋转中") or TR("paused", "已暂停"))
  -- Real-time FPS in the top-right corner; the title is truncated to make room.
  local fpsText = (fps and string.format("FPS %.1f", fps)) or "FPS --"
  local fpsW = strw(fpsText)
  local maxTitle = math.max(0, cols - fpsW - 1)
  local head = cut(title, maxTitle)
  local pad = cols - strw(head) - fpsW
  if pad < 1 then pad = 1 end
  g.set(1, 1, cut(head .. string.rep(" ", pad) .. fpsText, cols))
  for y = 1, rows do
    g.set(1, y + 1, table.concat(grid[y]))
  end
  local help = TR("1-6/m model  +/- size  arrows rotate  space pause  r reset  q quit",
    "1-6/m 模型  +/- 尺寸  方向键 旋转  空格 暂停  r 重置  q 退出")
  g.set(1, H0 - 1, cut(help, cols))
  g.set(1, H0, cut(tostring(msg or ""), cols))
  g.flush()
end

local function run3d()
  g = UI.canvas()
  local mi = 1
  local size = 4
  local yaw, pitch = 0.6, 0.35
  local auto = true
  local msg = ""
  local points = MODELS[mi].gen()
  local last = computer.uptime()
  local nextFrame = 0
  -- Rolling 1-second window of frame timestamps for the realtime FPS readout.
  local frameTimes = {}
  local function measureFps(t)
    frameTimes[#frameTimes + 1] = t
    local cutoff = t - 1
    while #frameTimes > 2 and frameTimes[1] < cutoff do table.remove(frameTimes, 1) end
    local span = frameTimes[#frameTimes] - frameTimes[1]
    if span > 0 then return (#frameTimes - 1) / span end
    return nil
  end
  while true do
    local now = computer.uptime()
    local dt = now - last
    last = now
    if auto then yaw = yaw + dt * 1.1 end
    if now >= nextFrame then
      draw(MODELS[mi].name, points, size, yaw, pitch, auto, msg, measureFps(now))
      nextFrame = now + 0.1
      msg = ""
    end
    local wt = nextFrame - now
    if wt < 0 then wt = 0 end
    local ev, _, c, k = computer.pullSignal(wt)
    while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(wt) end
    if ev == "key_down" then
      if (not c or c == 0) and k then c = KEYALT[k] or c end
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 203 or c == 203 or ch == "a" then
        yaw = yaw + 0.15
        msg = TR("yaw", "偏航")
      elseif k == 205 or c == 205 or ch == "d" then
        yaw = yaw - 0.15
        msg = TR("yaw", "偏航")
      elseif k == 200 or c == 200 or ch == "w" then
        pitch = pitch - 0.1
        if pitch < -1.4 then pitch = -1.4 end
        msg = TR("pitch", "俯仰")
      elseif k == 208 or c == 208 or ch == "s" then
        pitch = pitch + 0.1
        if pitch > 1.4 then pitch = 1.4 end
        msg = TR("pitch", "俯仰")
      elseif ch == " " or c == 32 or k == 57 then
        auto = not auto
        msg = auto and TR("resumed", "已继续") or TR("paused", "已暂停")
      elseif ch == "+" or ch == "=" then
        if size < 6 then size = size + 1 end
        msg = TR("size ", "尺寸 ") .. size
      elseif ch == "-" then
        if size > 1 then size = size - 1 end
        msg = TR("size ", "尺寸 ") .. size
      elseif ch == "r" then
        yaw, pitch, size, auto = 0.6, 0.35, 4, true
        msg = TR("reset", "已重置")
      elseif ch == "m" or ch == "n" or k == 15 then
        mi = mi % #MODELS + 1
        points = MODELS[mi].gen()
        msg = TR("model ", "模型 ") .. MODELS[mi].name
      elseif ch >= "1" and ch <= "6" then
        mi = tonumber(ch)
        points = MODELS[mi].gen()
        msg = TR("model ", "模型 ") .. MODELS[mi].name
      end
      nextFrame = 0
    end
  end
  if g.setBackground then g.setBackground(0) end
  if g.setForeground then g.setForeground(0xFFFFFF) end
  clr()
  W(TR("3d: closed\n", "3d: 已关闭\n"))
end

D["3d"] = run3d
D.cube = run3d
