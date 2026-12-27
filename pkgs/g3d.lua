-- g3d 1.2 - MiniOS software 3D engine library: DOOM-style raycasting world (textured walls, floor/ceiling, billboard sprites, depth buffer, collision, camera, look up/down, ray queries, dynamic tiles), cached lighting, fast pixel-block quality mode, responsive held-key demo loop, true-3D projection/mesh drawing with near-plane clipping/culling, built-in textures and demos (adds: g3d; deps: ui)
-- Usage: g3d [play|model|help]   Library: global G3D (see docs/API.md)

G3D = G3D or {}
local floor, abs, min, max, sqrt = math.floor, math.abs, math.min, math.max, math.sqrt
local sin, cos, tan = math.sin, math.cos, math.tan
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

local REP_CHAR = {}
local function repeatCell(ch, n)
  if n == 1 then return ch end
  local e = REP_CHAR[ch]
  if not e then
    e = { [2] = ch .. ch, [3] = ch .. ch .. ch, [4] = ch .. ch .. ch .. ch }
    REP_CHAR[ch] = e
  end
  return e[n] or string.rep(ch, n)
end

-- Raw OpenComputers scancodes -> ASCII (used when the char code is absent)
local KEYALT = {
  [0x1E] = 97, [0x30] = 98, [0x2E] = 99, [0x20] = 100, [0x12] = 101, [0x21] = 102, [0x22] = 103, [0x23] = 104,
  [0x17] = 105, [0x24] = 106, [0x25] = 107, [0x26] = 108, [0x32] = 109, [0x31] = 110, [0x18] = 111, [0x19] = 112,
  [0x10] = 113, [0x13] = 114, [0x1F] = 115, [0x14] = 116, [0x16] = 117, [0x2F] = 118, [0x11] = 119, [0x2D] = 120,
  [0x15] = 121, [0x2C] = 122,
  [0x02] = 49, [0x03] = 50, [0x04] = 51, [0x05] = 52, [0x06] = 53, [0x07] = 54, [0x08] = 55, [0x09] = 56,
  [0x0A] = 57, [0x0B] = 48, [0x39] = 32,
}

local TONE = {
  [" "] = 0.30, ["."] = 0.45, [":"] = 0.60, ["-"] = 0.72, ["="] = 0.82,
  ["+"] = 0.92, ["*"] = 1.00, ["#"] = 1.10, ["%"] = 1.20, ["@"] = 1.25,
  ["|"] = 0.78, ["/"] = 0.85, ["~"] = 0.70,
}
local MONO_RAMP = " .:-=+*#%@"

-- ---------------------------------------------------------------------------
-- Color + math helpers
-- ---------------------------------------------------------------------------
function G3D.rgb(r, g, b)
  r = floor(min(255, max(0, r + 0.5)))
  g = floor(min(255, max(0, g + 0.5)))
  b = floor(min(255, max(0, b + 0.5)))
  return r * 65536 + g * 256 + b
end

function G3D.shade(color, f)
  local r = floor(((color / 65536) % 256) * f)
  local g = floor(((color / 256) % 256) * f)
  local b = floor((color % 256) * f)
  if r < 0 then r = 0 elseif r > 255 then r = 255 end
  if g < 0 then g = 0 elseif g > 255 then g = 255 end
  if b < 0 then b = 0 elseif b > 255 then b = 255 end
  return r * 65536 + g * 256 + b
end

function G3D.mix(c1, c2, t)
  if t < 0 then t = 0 elseif t > 1 then t = 1 end
  local r1 = (c1 / 65536) % 256
  local g1 = (c1 / 256) % 256
  local b1 = c1 % 256
  local r2 = (c2 / 65536) % 256
  local g2 = (c2 / 256) % 256
  local b2 = c2 % 256
  return G3D.rgb(r1 + (r2 - r1) * t, g1 + (g2 - g1) * t, b1 + (b2 - b1) * t)
end

-- Cached pre-shaded copies of a texture for quantized light levels 1..8.
-- Returns (fgRows, bgRows), both [y][x] tables of 0xRRGGBB numbers. Rendering
-- thousands of wall/sprite cells can then use table lookups instead of
-- recomputing G3D.shade() for every cell on every frame.
function G3D.shadedLevel(tex, level, bgFactor)
  level = floor(level + 0.5)
  if level < 1 then level = 1 elseif level > 8 then level = 8 end
  bgFactor = bgFactor or 0.28
  local key = level * 100 + floor(bgFactor * 100 + 0.5)
  local cache = tex._shaded
  if not cache then cache = {}; tex._shaded = cache end
  local entry = cache[key]
  if entry then return entry[1], entry[2] end
  local f = level / 8
  local bf = f * bgFactor
  local fgRows, bgRows = {}, {}
  for y = 1, tex.h do
    local colors = tex.colors[y]
    local fg, bg = {}, {}
    for x = 1, tex.w do
      local c = colors[x]
      local r = (c / 65536) % 256
      local gg = (c / 256) % 256
      local b = c % 256
      local fr = floor(r * f); if fr > 255 then fr = 255 end
      local fg2 = floor(gg * f); if fg2 > 255 then fg2 = 255 end
      local fb = floor(b * f); if fb > 255 then fb = 255 end
      fg[x] = fr * 65536 + fg2 * 256 + fb
      local br = floor(r * bf); local bgg = floor(gg * bf); local bb = floor(b * bf)
      bg[x] = br * 65536 + bgg * 256 + bb
    end
    fgRows[y] = fg
    bgRows[y] = bg
  end
  cache[key] = { fgRows, bgRows }
  return fgRows, bgRows
end

-- ---------------------------------------------------------------------------
-- Textures: rows of characters + base/palette colors -> cell charset + colors
-- G3D.texture(rows, { base = 0xRRGGBB, colors = { [char] = 0xRRGGBB }, w = n })
-- ---------------------------------------------------------------------------
function G3D.texture(rows, opts)
  opts = opts or {}
  rows = rows or { " " }
  local h = #rows
  local w = opts.w or #(rows[1] or "")
  if w < 1 then w = 1 end
  local base = opts.base or 0xAAAAAA
  local cmap = opts.colors or {}
  local tex = { w = w, h = h, chars = {}, colors = {}, alpha = {}, mono = {} }
  for y = 1, h do
    local line = rows[y] or ""
    local tc, tcol, ta, tm = {}, {}, {}, {}
    for x = 1, w do
      local ch = line:sub(x, x)
      if ch == "" then ch = " " end
      local alpha = ch ~= " "
      local col = cmap[ch]
      if col == nil then
        if alpha then col = G3D.shade(base, TONE[ch] or 0.85) else col = 0 end
      end
      tc[x] = ch
      tcol[x] = col
      ta[x] = alpha
      if alpha then
        local r = floor((col / 65536) % 256)
        local g = floor((col / 256) % 256)
        local b = floor(col % 256)
        local lum = (r * 0.30 + g * 0.59 + b * 0.11) / 255
        local idx = floor(lum * (#MONO_RAMP - 1) + 0.5) + 1
        if idx < 1 then idx = 1 elseif idx > #MONO_RAMP then idx = #MONO_RAMP end
        tm[x] = MONO_RAMP:sub(idx, idx)
      else
        tm[x] = " "
      end
    end
    tex.chars[y] = tc
    tex.colors[y] = tcol
    tex.alpha[y] = ta
    tex.mono[y] = tm
  end
  return tex
end

G3D.textures = {}
G3D.textures.brick = G3D.texture({
  "###:####",
  "###:####",
  "::::::::",
  "#:####:#",
  "#:####:#",
  "::::::::",
  "###:####",
  "###:####",
}, { base = 0xB45338 })

G3D.textures.stone = G3D.texture({
  ".::--::.",
  "::----::",
  ":-====-:",
  "-==##==-",
  "-==##==-",
  ":-====-:",
  "::----::",
  ".::--::.",
}, { base = 0x8E929C })

G3D.textures.metal = G3D.texture({
  "########",
  "#......#",
  "#.####.#",
  "#.#..#.#",
  "#.#..#.#",
  "#.####.#",
  "#......#",
  "########",
}, { base = 0x6C8CAA })

G3D.textures.tech = G3D.texture({
  "==+==+==",
  "=......=",
  "=.=##=.=",
  "=.#..#.=",
  "=.#..#.=",
  "=.=##=.=",
  "=......=",
  "==+==+==",
}, { base = 0x4E8A6E, colors = { ["+"] = 0xFFD060 } })

G3D.textures.wood = G3D.texture({
  "::::::::",
  "|#|#|#|#",
  "|#|#|#|#",
  "::::::::",
  "|#|#|#|#",
  "|#|#|#|#",
  "::::::::",
  "|#|#|#|#",
}, { base = 0x9A6A3A })

-- Billboards / sprite textures (trailing spaces are transparent)
G3D.sprites = {}
G3D.sprites.torch = G3D.texture({
  " YY ",
  "YRRY",
  "YRRY",
  " RR ",
  " || ",
  " || ",
}, { colors = { Y = 0xFFEE66, R = 0xFF8822, ["|"] = 0x8A6A44 } })

G3D.sprites.barrel = G3D.texture({
  " === ",
  "#===#",
  "#-#-#",
  "#===#",
  "#-#-#",
  "#===#",
  " === ",
}, { colors = { ["#"] = 0xAA7A3A, ["="] = 0x8A5A2A, ["-"] = 0x4A2A12 } })

G3D.sprites.pillar = G3D.texture({
  " ## ",
  "#==#",
  "#==#",
  "#==#",
  "#==#",
  "#==#",
  "#==#",
  " ## ",
}, { base = 0xA0A0A8 })

G3D.sprites.goblin = G3D.texture({
  " ^^^^ ",
  "#oooo#",
  "#o^^o#",
  "#oooo#",
  " #oo# ",
  " #  # ",
}, { colors = { o = 0x66AA44, ["^"] = 0xDD5533, ["#"] = 0x334422 } })

-- ---------------------------------------------------------------------------
-- Raycaster engine (DOOM / Wolfenstein style 2.5D renderer)
-- ---------------------------------------------------------------------------
G3D.Raycaster = {}

function G3D.newRaycaster(opts)
  opts = opts or {}
  local map = opts.map or {}
  local self = {
    map = map,
    tileRows = map,
    mapW = opts.mapW or #(map[1] or ""),
    mapH = opts.mapH or #map,
    textures = opts.textures or {},
    fallbackTex = opts.fallbackTexture or G3D.textures.stone,
    solid = opts.solid,
    walkable = opts.walkable,
    sprites = opts.sprites or {},
    posX = opts.x or 1.5,
    posY = opts.y or 1.5,
    dir = opts.dir or 0,
    fov = opts.fov or 66,
    radius = opts.radius or 0.22,
    speed = opts.speed or 3.0,
    maxDist = opts.maxDist or 96,
    ceilDark = opts.ceilDark or 0x0A1020,
    ceilLight = opts.ceilLight or 0x34466E,
    floorLight = opts.floorLight or 0x493A2B,
    floorDark = opts.floorDark or 0x16110D,
    cellAspect = opts.cellAspect or 2.2,
    columnStep = opts.columnStep or 1,
    mono = opts.mono,
    spritesVisible = opts.spritesVisible ~= false,
    look = opts.look or 0,
    lightBoost = opts.lightBoost or 1.28,
    lightFalloff = opts.lightFalloff or 0.11,
    minLight = opts.minLight or 0.30,
    sideShade = opts.sideShade or 0.72,
    spriteBrightness = opts.spriteBrightness or 1.12,
    spriteFalloff = opts.spriteFalloff or 0.09,
    minSpriteLight = opts.minSpriteLight or 0.42,
    _zbuf = {},
    _order = {},
  }
  setmetatable(self, { __index = G3D.Raycaster })
  self:updateCamera()
  return self
end

function G3D.Raycaster.updateCamera(self)
  local d = self.dir
  self.dirX = cos(d)
  self.dirY = sin(d)
  local planeLen = tan((self.fov or 66) * PI / 360)
  self.planeX = -self.dirY * planeLen
  self.planeY = self.dirX * planeLen
end

function G3D.Raycaster.setPose(self, x, y, dir)
  self.posX = x
  self.posY = y
  if dir ~= nil then self.dir = dir end
  self:updateCamera()
end

function G3D.Raycaster.turn(self, delta)
  self.dir = (self.dir or 0) + delta
  self:updateCamera()
end

-- Horizontal pixel-block size for the raycaster: 1 = full columns, 2 = fast,
-- 4 = extra fast. Larger blocks trace fewer rays and write fewer canvas cells
-- (with repeated chars), which helps on slow LuaJ/real-OC machines.
function G3D.Raycaster.setQuality(self, step)
  if step == "high" then step = 1 elseif step == "fast" then step = 2 elseif step == "low" then step = 4 end
  step = floor(tonumber(step) or 1)
  if step < 1 then step = 1 elseif step > 4 then step = 4 end
  self.columnStep = step
  return self
end

-- Vertical look offset, in fractions of screen height (-0.45..0.45).
-- Positive values look up (horizon moves down); negative values look down.
function G3D.Raycaster.setLook(self, look)
  look = tonumber(look) or 0
  if look < -0.45 then look = -0.45 elseif look > 0.45 then look = 0.45 end
  self.look = look
  return self
end

-- Change a map cell at runtime (doors, destructible walls, pickups, ...).
function G3D.Raycaster.setTile(self, tx, ty, ch)
  tx, ty = floor(tx), floor(ty)
  if tx < 0 or ty < 0 or tx >= self.mapW or ty >= self.mapH then return false end
  local row = self.map[ty + 1] or ""
  if #row < self.mapW then row = row .. string.rep(" ", self.mapW - #row) end
  ch = tostring(ch or "."):sub(1, 1)
  self.map[ty + 1] = row:sub(1, tx) .. ch .. row:sub(tx + 2)
  return true
end

-- Cast one ray in world space (rayDir is normalized automatically).
-- Returns distance, side (0/1), tile char, hit mapX/mapY (0-based), hit boolean.
function G3D.Raycaster.castRay(self, px, py, rayDirX, rayDirY, maxDist)
  local len = sqrt(rayDirX * rayDirX + rayDirY * rayDirY)
  if len < 1e-9 then return 0, 0, nil, floor(px), floor(py), false end
  rayDirX, rayDirY = rayDirX / len, rayDirY / len
  local maxD = maxDist or self.maxDist or 96
  local mapX, mapY = floor(px), floor(py)
  local deltaX = rayDirX == 0 and 1e30 or abs(1 / rayDirX)
  local deltaY = rayDirY == 0 and 1e30 or abs(1 / rayDirY)
  local stepX, stepY, sideX, sideY
  if rayDirX < 0 then
    stepX = -1
    sideX = (px - mapX) * deltaX
  else
    stepX = 1
    sideX = (mapX + 1 - px) * deltaX
  end
  if rayDirY < 0 then
    stepY = -1
    sideY = (py - mapY) * deltaY
  else
    stepY = 1
    sideY = (mapY + 1 - py) * deltaY
  end
  local side = 0
  local limit = floor(maxD * 4 + 8)
  for _ = 1, limit do
    if sideX < sideY then
      sideX = sideX + deltaX
      mapX = mapX + stepX
      side = 0
    else
      sideY = sideY + deltaY
      mapY = mapY + stepY
      side = 1
    end
    local dist
    if side == 0 then dist = sideX - deltaX else dist = sideY - deltaY end
    if dist > maxD then break end
    if self:isSolid(mapX, mapY) then
      local row = self.map[mapY + 1] or ""
      return dist, side, row:sub(mapX + 1, mapX + 1), mapX, mapY, true
    end
  end
  return maxD, side, nil, mapX, mapY, false
end

-- True when nothing solid blocks the segment between two world points.
function G3D.Raycaster.lineOfSight(self, x1, y1, x2, y2)
  local dx, dy = x2 - x1, y2 - y1
  local len = sqrt(dx * dx + dy * dy)
  if len < 1e-6 then return true end
  local dist, _, _, _, _, hit = self:castRay(x1, y1, dx, dy, len)
  return (not hit) or dist >= len - 0.02
end

function G3D.Raycaster.isSolid(self, tx, ty)
  if tx < 0 or ty < 0 or tx >= self.mapW or ty >= self.mapH then return true end
  local row = self.map[ty + 1] or ""
  local ch = row:sub(tx + 1, tx + 1)
  if ch == "" then return true end
  if self.solid then return self.solid[ch] == true end
  if self.walkable then return not self.walkable[ch] end
  return ch ~= "."
end

function G3D.Raycaster.blocked(self, x, y)
  local r = self.radius or 0.22
  if self:isSolid(floor(x - r), floor(y - r)) then return true end
  if self:isSolid(floor(x + r), floor(y - r)) then return true end
  if self:isSolid(floor(x - r), floor(y + r)) then return true end
  if self:isSolid(floor(x + r), floor(y + r)) then return true end
  return false
end

-- Move relative to the current view (forward/strafe in -1..1), sliding on walls.
function G3D.Raycaster.move(self, forward, strafe, dt)
  forward = forward or 0
  strafe = strafe or 0
  dt = dt or 0.16
  local len = sqrt(forward * forward + strafe * strafe)
  if len > 1 then forward = forward / len; strafe = strafe / len end
  local rightX, rightY = -self.dirY, self.dirX
  local sp = (self.speed or 3) * dt
  local dx = (self.dirX * forward + rightX * strafe) * sp
  local dy = (self.dirY * forward + rightY * strafe) * sp
  if dx ~= 0 and not self:blocked(self.posX + dx, self.posY) then self.posX = self.posX + dx end
  if dy ~= 0 and not self:blocked(self.posX, self.posY + dy) then self.posY = self.posY + dy end
end

function G3D.Raycaster.render(self, g, W, H, opts)
  opts = opts or {}
  W = floor(W or 80)
  H = floor(H or 25)
  if W < 4 or H < 4 then return end
  local mono = opts.mono
  if mono == nil then
    mono = self.mono
    if mono == nil and UI and UI.mono then mono = UI.mono() end
  end
  local dirX, dirY, planeX, planeY = self.dirX, self.dirY, self.planeX, self.planeY
  local posX, posY = self.posX, self.posY
  local zbuf = self._zbuf
  local map, mapW, mapH = self.map, self.mapW, self.mapH
  local solid, walkable = self.solid, self.walkable
  local textures, fallbackTex = self.textures, self.fallbackTex
  local setCell, setBg, setFg = g.set, g.setBackground, g.setForeground
  local fill = g.fill
  local maxSteps = self.maxDist or 96
  local look = opts.look or self.look or 0
  if look < -0.45 then look = -0.45 elseif look > 0.45 then look = 0.45 end
  local shift = floor(look * H + 0.5)
  local center = H / 2 + 0.5 + shift
  local lightBoost = self.lightBoost or 1.28
  local lightFalloff = self.lightFalloff or 0.11
  local minLight = self.minLight or 0.30
  local sideShade = self.sideShade or 0.72
  local step = self.columnStep or 1
  if step < 1 then step = 1 elseif step > 4 then step = 4 end

  -- Ceiling / floor gradient bands (cached colors, fast row fills)
  if not opts.noBackground then
    local horizon = floor(H / 2 + shift)
    if horizon < 0 then horizon = 0 elseif horizon > H then horizon = H end
    local cache = self._bgCache
    if (not cache) or cache.W ~= W or cache.H ~= H or cache.mono ~= mono or cache.horizon ~= horizon
      or cache.c0 ~= self.ceilDark or cache.c1 ~= self.ceilLight
      or cache.f0 ~= self.floorLight or cache.f1 ~= self.floorDark then
      local cols = {}
      for y = 1, horizon do
        local t = (y - 1) / max(1, horizon - 1)
        cols[y] = mono and 0 or G3D.mix(self.ceilDark, self.ceilLight, t * t)
      end
      for y = horizon + 1, H do
        local t = (y - horizon - 1) / max(1, H - horizon - 1)
        cols[y] = mono and 0 or G3D.mix(self.floorLight, self.floorDark, t ^ 0.85)
      end
      cache = {
        W = W, H = H, mono = mono, horizon = horizon,
        c0 = self.ceilDark, c1 = self.ceilLight, f0 = self.floorLight, f1 = self.floorDark,
        cols = cols,
      }
      self._bgCache = cache
    end
    local cols = cache.cols
    for y = 1, H do
      local col = cols[y]
      setBg(col)
      setFg(col)
      if fill then fill(1, y, W, 1, " ") else for x = 1, W do setCell(x, y, " ") end end
    end
  end

  -- DDA raycast every screen column (or pixel block when columnStep > 1)
  for x = 0, W - 1, step do
    local gw = step
    if x + gw > W then gw = W - x end
    local cameraX = 2 * (x + gw * 0.5) / W - 1
    local rayDirX = dirX + planeX * cameraX
    local rayDirY = dirY + planeY * cameraX
    local mapX, mapY = floor(posX), floor(posY)
    local deltaX = rayDirX == 0 and 1e30 or abs(1 / rayDirX)
    local deltaY = rayDirY == 0 and 1e30 or abs(1 / rayDirY)
    local stepX, stepY, sideX, sideY
    if rayDirX < 0 then
      stepX = -1
      sideX = (posX - mapX) * deltaX
    else
      stepX = 1
      sideX = (mapX + 1 - posX) * deltaX
    end
    if rayDirY < 0 then
      stepY = -1
      sideY = (posY - mapY) * deltaY
    else
      stepY = 1
      sideY = (mapY + 1 - posY) * deltaY
    end
    local hit, side, steps, hitCh = false, 0, 0, nil
    while not hit and steps < maxSteps do
      if sideX < sideY then
        sideX = sideX + deltaX
        mapX = mapX + stepX
        side = 0
      else
        sideY = sideY + deltaY
        mapY = mapY + stepY
        side = 1
      end
      if mapX < 0 or mapY < 0 or mapX >= mapW or mapY >= mapH then
        hit = true
      else
        local row = map[mapY + 1] or ""
        local ch = row:sub(mapX + 1, mapX + 1)
        if ch == "" then
          hit = true
        elseif solid then
          if solid[ch] then hit = true; hitCh = ch end
        elseif walkable then
          if not walkable[ch] then hit = true; hitCh = ch end
        elseif ch ~= "." then
          hit = true; hitCh = ch
        end
      end
      steps = steps + 1
    end
    if not hit then
      for zx = x + 1, x + gw do zbuf[zx] = 1e9 end
    else
      local perp
      if side == 0 then perp = sideX - deltaX else perp = sideY - deltaY end
      if perp < 0.05 then perp = 0.05 end
      for zx = x + 1, x + gw do zbuf[zx] = perp end
      local lineH = floor(H / perp)
      if lineH < 1 then lineH = 1 end
      local top = center - lineH / 2
      local first = floor(top + 0.5)
      local drawStart = max(1, first)
      local drawEnd = min(H, first + lineH - 1)
      if drawEnd >= drawStart then
        local tex = textures[hitCh or ""] or fallbackTex
        local tw, th = tex.w, tex.h
        local wallX
        if side == 0 then wallX = posY + perp * rayDirY else wallX = posX + perp * rayDirX end
        wallX = wallX - floor(wallX)
        local texX = floor(wallX * tw) + 1
        if texX < 1 then texX = 1 elseif texX > tw then texX = tw end
        if (side == 0 and rayDirX > 0) or (side == 1 and rayDirY < 0) then texX = tw - texX + 1 end
        local fgRows, bgRows
        if not mono then
          local bright = lightBoost - perp * lightFalloff
          if side == 1 then bright = bright * sideShade end
          if bright < minLight then bright = minLight elseif bright > 1 then bright = 1 end
          local level = floor(bright * 8 + 0.5)
          if level < 1 then level = 1 elseif level > 8 then level = 8 end
          fgRows, bgRows = G3D.shadedLevel(tex, level, 0.28)
        else
          setBg(0)
          setFg(side == 1 and 0x9A9A9A or 0xFFFFFF)
        end
        local chars, monoChars = tex.chars, tex.mono
        local sx = x + 1
        for y = drawStart, drawEnd do
          local ty = floor(((y - top) / lineH) * th) + 1
          if ty < 1 then ty = 1 elseif ty > th then ty = th end
          if mono then
            setCell(sx, y, repeatCell(monoChars[ty][texX] or chars[ty][texX], gw))
          else
            setBg(bgRows[ty][texX])
            setFg(fgRows[ty][texX])
            setCell(sx, y, repeatCell(chars[ty][texX], gw))
          end
        end
      end
    end
  end

  -- Billboard sprites (far to near, occluded by the wall z-buffer)
  if opts.sprites ~= false and self.spritesVisible and #self.sprites > 0 then
    local sprites = self.sprites
    local n = #sprites
    local order = self._order
    if not order then order = {}; self._order = order end
    for i = 1, n do order[i] = sprites[i] end
    for i = n + 1, #order do order[i] = nil end
    table.sort(order, function(a, b)
      local adx, ady = a.x - posX, a.y - posY
      local bdx, bdy = b.x - posX, b.y - posY
      return adx * adx + ady * ady > bdx * bdx + bdy * bdy
    end)
    local det = planeX * dirY - dirX * planeY
    if abs(det) > 1e-6 then
      local invDet = 1 / det
      local aspect = self.cellAspect or 2.2
      local sprBright = self.spriteBrightness or 1.12
      local sprFall = self.spriteFalloff or 0.09
      local minSpr = self.minSpriteLight or 0.42
      for oi = 1, n do
        local sp = order[oi]
        local rx, ry = sp.x - posX, sp.y - posY
        local transformX = invDet * (dirY * rx - dirX * ry)
        local transformY = invDet * (-planeY * rx + planeX * ry)
        if transformY > 0.15 and transformY < maxSteps then
          local tex = sp.texture
          if not tex then
            local key = sp.tex or sp.sprite or "torch"
            tex = G3D.sprites[key] or textures[key]
          end
          if tex then
            local full = H / transformY
            local scale = sp.scale or 1
            local sh = floor(full * scale)
            if sh < 1 then sh = 1 end
            local sw = floor(full * scale * (sp.aspect or 1) * aspect)
            if sw < 1 then sw = 1 end
            local floorLine = center + full / 2
            local spriteBottom = floorLine - (sp.vOffset or 0) * full
            local top = spriteBottom - sh
            local screenX = (W / 2) * (1 + transformX / transformY)
            local left = floor(screenX - sw / 2)
            local texW, texH = tex.w, tex.h
            local chars, alphaRows, monoChars = tex.chars, tex.alpha, tex.mono
            local fgRows, bgRows
            if mono then
              setBg(0)
              setFg(sp.glow and 0xFFFFFF or 0xCFCFCF)
            else
              local bright = sprBright - transformY * sprFall
              if sp.glow then bright = 1.05 end
              if bright < minSpr then bright = minSpr elseif bright > 1 then bright = 1 end
              local level = floor(bright * 8 + 0.5)
              if level < 1 then level = 1 elseif level > 8 then level = 8 end
              fgRows, bgRows = G3D.shadedLevel(tex, level, 0.24)
            end
            for sx = 0, sw - 1 do
              local cx = left + sx
              if cx >= 0 and cx < W and zbuf[cx + 1] > transformY + 0.04 then
                local tx = floor((sx + 0.5) / sw * texW) + 1
                if tx < 1 then tx = 1 elseif tx > texW then tx = texW end
                local cellX = cx + 1
                for sy = 0, sh - 1 do
                  local cy = floor(top + sy + 0.5)
                  if cy >= 1 and cy <= H then
                    local ty = floor((sy + 0.5) / sh * texH) + 1
                    if ty < 1 then ty = 1 elseif ty > texH then ty = texH end
                    if alphaRows[ty][tx] then
                      if mono then
                        setCell(cellX, cy, monoChars[ty][tx] or chars[ty][tx])
                      else
                        setBg(bgRows[ty][tx])
                        setFg(fgRows[ty][tx])
                        setCell(cellX, cy, chars[ty][tx])
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end
end

-- Draw an opaque minimap at the top-right (or opts.x / opts.y). cell default 1.
function G3D.Raycaster.drawMinimap(self, g, W, H, opts)
  opts = opts or {}
  local cell = opts.cell or 1
  local mw, mh = self.mapW, self.mapH
  local bw, bh = mw * cell + 2, mh * cell + 2
  local ox = opts.x or (W - bw + 1)
  local oy = opts.y or 1
  if ox < 2 then ox = 2 end
  if oy < 2 then oy = 2 end
  -- opaque frame
  g.setBackground(0x05080D)
  g.setForeground(0x44506A)
  if g.fill then g.fill(ox - 1, oy - 1, min(W - ox + 2, bw), min(H - oy + 2, bh), " ") end
  for my = 0, mh - 1 do
    local row = self.map[my + 1] or ""
    for mx = 0, mw - 1 do
      local solid = self:isSolid(mx, my)
      local bg = solid and 0x33435C or 0x18222C
      local fg = solid and 0xC0D2EC or 0x506274
      local ch = solid and "#" or "."
      local px = ox + mx * cell
      local py = oy + my * cell
      if px >= 1 and py >= 1 and px <= W and py <= H then
        g.setBackground(bg)
        g.setForeground(fg)
        if cell == 1 then
          g.set(px, py, ch)
        elseif g.fill then
          g.fill(px, py, min(cell, W - px + 1), min(cell, H - py + 1), solid and "#" or " ")
        end
      end
    end
  end
  local px, py = floor(self.posX), floor(self.posY)
  if opts.sprites ~= false and self.sprites and #self.sprites > 0 then
    for i = 1, #self.sprites do
      local sp = self.sprites[i]
      local tx, ty = floor(sp.x), floor(sp.y)
      if not (tx == px and ty == py) then
        local gx = ox + tx * cell + floor((cell - 1) / 2)
        local gy = oy + ty * cell + floor((cell - 1) / 2)
        if gx >= 1 and gy >= 1 and gx <= W and gy <= H then
          g.setBackground(0x18222C)
          g.setForeground(0xFFB347)
          g.set(gx, gy, "*")
        end
      end
    end
  end
  local ax, ay = self.dirX or cos(self.dir), self.dirY or sin(self.dir)
  local arrow
  if abs(ax) > abs(ay) then arrow = ax > 0 and ">" or "<" else arrow = ay > 0 and "v" or "^" end
  local sx, sy = ox + px * cell + floor((cell - 1) / 2), oy + py * cell + floor((cell - 1) / 2)
  if sx >= 1 and sy >= 1 and sx <= W and sy <= H then
    g.setBackground(0x18222C)
    g.setForeground(0xFFFF55)
    g.set(sx, sy, arrow)
  end
end

-- ---------------------------------------------------------------------------
-- True 3D helpers: camera projection, line/polygon rasterizer, mesh drawing
-- ---------------------------------------------------------------------------
function G3D.camera3d(opts)
  opts = opts or {}
  return {
    x = opts.x or 0, y = opts.y or 0, z = opts.z or 0,
    yaw = opts.yaw or 0, pitch = opts.pitch or 0,
    fov = opts.fov or 70, cellAspect = opts.cellAspect or 2.2,
  }
end

-- Transform a world point into camera/view space (x right, y up, z forward).
function G3D.toView(cam, x, y, z)
  local dx, dy, dz = x - cam.x, y - cam.y, z - cam.z
  local cy, sy = cos(cam.yaw or 0), sin(cam.yaw or 0)
  local x1 = dx * cy + dz * sy
  local z1 = -dx * sy + dz * cy
  local cp, sp = cos(cam.pitch or 0), sin(cam.pitch or 0)
  local y2 = dy * cp - z1 * sp
  local z2 = dy * sp + z1 * cp
  return x1, y2, z2
end

-- Project a view-space point to 1-based screen coordinates.
function G3D.projectView(cam, x1, y2, z2, W, H)
  if z2 <= 0.08 then return nil end
  local focal = (W / 2) / tan((cam.fov or 70) * PI / 360)
  local aspect = cam.cellAspect or 2.2
  local sx = floor(W / 2 + 0.5 + x1 * focal / z2)
  local sy = floor(H / 2 + 0.5 - y2 * focal / aspect / z2)
  return sx, sy, z2
end

function G3D.project(cam, x, y, z, W, H)
  local x1, y2, z2 = G3D.toView(cam, x, y, z)
  return G3D.projectView(cam, x1, y2, z2, W, H)
end

function G3D.drawLine(g, x1, y1, x2, y2, ch, fg, bg, W, H)
  x1, y1, x2, y2 = floor(x1 + 0.5), floor(y1 + 0.5), floor(x2 + 0.5), floor(y2 + 0.5)
  local dx, dy = abs(x2 - x1), abs(y2 - y1)
  if dx > 4000 or dy > 4000 then return end
  ch = ch or "#"
  g.setBackground(bg or 0)
  g.setForeground(fg or 0xFFFFFF)
  local sx = x1 < x2 and 1 or -1
  local sy = y1 < y2 and 1 or -1
  local err = dx - dy
  while true do
    if (not W or (x1 >= 1 and x1 <= W)) and (not H or (y1 >= 1 and y1 <= H)) then
      g.set(x1, y1, ch)
    end
    if x1 == x2 and y1 == y2 then break end
    local e2 = err * 2
    if e2 > -dy then err = err - dy; x1 = x1 + sx end
    if e2 < dx then err = err + dx; y1 = y1 + sy end
  end
end

function G3D.fillPoly(g, pts, ch, fg, bg, W, H)
  local n = #pts
  if n < 3 then return end
  local ymin, ymax = pts[1].y, pts[1].y
  for i = 2, n do
    local y = pts[i].y
    if y < ymin then ymin = y end
    if y > ymax then ymax = y end
  end
  local y1 = max(1, floor(ymin + 0.5))
  local y2 = min(H, floor(ymax + 0.5))
  if y2 < y1 then return end
  g.setBackground(bg or 0)
  g.setForeground(fg or bg or 0xFFFFFF)
  ch = ch or " "
  for y = y1, y2 do
    local xs = {}
    local py = y
    for i = 1, n do
      local a, b = pts[i], pts[i % n + 1]
      local ay, by = a.y, b.y
      if (ay <= py and by > py) or (by <= py and ay > py) then
        xs[#xs + 1] = a.x + (py - ay) / (by - ay) * (b.x - a.x)
      end
    end
    table.sort(xs)
    for k = 1, #xs - 1, 2 do
      local xa = max(1, floor(xs[k] + 0.5))
      local xb = min(W, floor(xs[k + 1] + 0.5))
      if xb >= xa then
        if g.fill then
          g.fill(xa, y, xb - xa + 1, 1, ch)
        else
          for x = xa, xb do g.set(x, y, ch) end
        end
      end
    end
  end
end

-- Cube with outward-facing (counter-clockwise) faces, suitable for opts.cull.
function G3D.meshCube(size)
  local s = (size or 1) / 2
  return {
    verts = {
      { -s, -s, -s }, { s, -s, -s }, { s, s, -s }, { -s, s, -s },
      { -s, -s, s }, { s, -s, s }, { s, s, s }, { -s, s, s },
    },
    faces = {
      { 1, 4, 3, 2 }, { 5, 6, 7, 8 },
      { 1, 2, 6, 5 }, { 4, 8, 7, 3 },
      { 1, 5, 8, 4 }, { 2, 3, 7, 6 },
    },
    edges = {
      { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 1 },
      { 5, 6 }, { 6, 7 }, { 7, 8 }, { 8, 5 },
      { 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 },
    },
  }
end

-- Pyramid with a square base (y = -s) and apex (y = +s).
function G3D.meshPyramid(size)
  local s = (size or 1) / 2
  return {
    verts = {
      { -s, -s, -s }, { s, -s, -s }, { s, -s, s }, { -s, -s, s },
      { 0, s, 0 },
    },
    faces = {
      { 2, 1, 5 }, { 3, 2, 5 }, { 4, 3, 5 }, { 1, 4, 5 },
      { 1, 2, 3, 4 },
    },
    edges = {
      { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 1 },
      { 1, 5 }, { 2, 5 }, { 3, 5 }, { 4, 5 },
    },
  }
end

-- Flat square plane on y (default 0), facing up.
function G3D.meshPlane(size, y)
  local s = (size or 1) / 2
  local yy = y or 0
  return {
    verts = {
      { -s, yy, -s }, { s, yy, -s }, { s, yy, s }, { -s, yy, s },
    },
    faces = { { 1, 4, 3, 2 } },
    edges = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 1 } },
  }
end

function G3D.drawMesh(g, mesh, cam, W, H, opts)
  opts = opts or {}
  W = floor(W or 80)
  H = floor(H or 25)
  local near = opts.near or 0.12
  local focal = (W / 2) / tan((cam.fov or 70) * PI / 360)
  local focalY = focal / (cam.cellAspect or 2.2)
  local verts = mesh.verts or {}
  local view = {}
  for i = 1, #verts do
    local v = verts[i]
    local x1, y2, z2 = G3D.toView(cam, v[1], v[2], v[3])
    view[i] = { x = x1, y = y2, z = z2 }
  end
  local function toScreen(p)
    local sx = floor(W / 2 + 0.5 + p.x * focal / p.z)
    local sy = floor(H / 2 + 0.5 - p.y * focalY / p.z)
    return sx, sy, p.z
  end
  local function clipNear(poly)
    local out = {}
    local n = #poly
    for i = 1, n do
      local a = poly[i]
      local b = poly[i % n + 1]
      local ain = a.z >= near
      local bin = b.z >= near
      if ain then out[#out + 1] = a end
      if ain ~= bin then
        local t = (near - a.z) / (b.z - a.z)
        out[#out + 1] = { x = a.x + (b.x - a.x) * t, y = a.y + (b.y - a.y) * t, z = near }
      end
    end
    return out
  end
  local light = opts.light or { x = 0.35, y = 0.75, z = 0.55 }
  local ll = sqrt(light.x * light.x + light.y * light.y + light.z * light.z)
  if ll > 1e-6 then light = { x = light.x / ll, y = light.y / ll, z = light.z / ll } end
  local baseColor = opts.color or 0x9FB4D0
  local fill = opts.fill ~= false
  local cull = opts.cull == true

  if fill and mesh.faces and #mesh.faces > 0 then
    local list = {}
    for fi = 1, #mesh.faces do
      local face = mesh.faces[fi]
      local v1, v2, v3 = verts[face[1]], verts[face[2]], verts[face[3]]
      if v1 and v2 and v3 then
        local ax, ay, az = v2[1] - v1[1], v2[2] - v1[2], v2[3] - v1[3]
        local bx, by, bz = v3[1] - v1[1], v3[2] - v1[2], v3[3] - v1[3]
        local nx, ny, nz = ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx
        local nl = sqrt(nx * nx + ny * ny + nz * nz)
        if nl > 1e-6 then nx, ny, nz = nx / nl, ny / nl, nz / nl else nx, ny, nz = 0, 1, 0 end
        local skip = false
        if cull then
          local cx, cy, cz = 0, 0, 0
          for i = 1, #face do
            local w = verts[face[i]]
            cx = cx + w[1]; cy = cy + w[2]; cz = cz + w[3]
          end
          cx, cy, cz = cx / #face, cy / #face, cz / #face
          if nx * (cam.x - cx) + ny * (cam.y - cy) + nz * (cam.z - cz) <= 0 then skip = true end
        end
        if not skip then
          local poly, allFront = {}, true
          for i = 1, #face do
            local q = view[face[i]]
            if not q then poly = nil break end
            if q.z < near then allFront = false end
            poly[#poly + 1] = q
          end
          if poly then
            if not allFront then poly = clipNear(poly) end
            if #poly >= 3 then
              local pts, zsum = {}, 0
              for i = 1, #poly do
                local sx, sy, z = toScreen(poly[i])
                pts[#pts + 1] = { x = sx, y = sy }
                zsum = zsum + z
              end
              local d = nx * light.x + ny * light.y + nz * light.z
              if d < 0 then d = -d end
              local b = 0.34 + 0.66 * d
              list[#list + 1] = { pts = pts, z = zsum / #poly, color = G3D.shade(baseColor, b), b = b }
            end
          end
        end
      end
    end
    table.sort(list, function(a, b) return a.z > b.z end)
    for _, f in ipairs(list) do
      local ch = opts.fillChar or " "
      local fg = opts.fillFg or f.color
      local bg = opts.fillBg or f.color
      G3D.fillPoly(g, f.pts, ch, fg, bg, W, H)
      if opts.outline ~= false then
        local ec = opts.edgeChar or "#"
        local efg = G3D.shade(opts.edgeColor or 0xFFFFFF, 0.55 + 0.45 * f.b)
        for i = 1, #f.pts do
          local a, b = f.pts[i], f.pts[i % #f.pts + 1]
          G3D.drawLine(g, a.x, a.y, b.x, b.y, ec, efg, f.color, W, H)
        end
      end
    end
  elseif mesh.edges then
    local list = {}
    for _, e in ipairs(mesh.edges) do
      local a, b = view[e[1]], view[e[2]]
      if a and b then
        local ax, ay, az, bx, by, bz
        local ain, bin = a.z >= near, b.z >= near
        if ain and bin then
          ax, ay, az = toScreen(a)
          bx, by, bz = toScreen(b)
        elseif ain or bin then
          local p, q = a, b
          if not ain then p, q = b, a end
          local t = (near - p.z) / (q.z - p.z)
          local clipped = { x = p.x + (q.x - p.x) * t, y = p.y + (q.y - p.y) * t, z = near }
          ax, ay, az = toScreen(p)
          bx, by, bz = toScreen(clipped)
        end
        if ax then
          list[#list + 1] = { ax = ax, ay = ay, bx = bx, by = by, z = (az + bz) / 2 }
        end
      end
    end
    table.sort(list, function(a, b) return a.z > b.z end)
    local ch = opts.edgeChar or "#"
    for _, e in ipairs(list) do
      local f = 1.15 - e.z * 0.08
      if f < 0.4 then f = 0.4 elseif f > 1 then f = 1 end
      G3D.drawLine(g, e.ax, e.ay, e.bx, e.by, ch, G3D.shade(opts.color or 0xCFE0FF, f), opts.bg or 0, W, H)
    end
  end
end

-- ---------------------------------------------------------------------------
-- Demo: DOOM-style walkthrough map + playable raycasting demo
-- ---------------------------------------------------------------------------
G3D.demoMap = {
  "########################",
  "#1111111112222222223333#",
  "#1......112.......23..3#",
  "#1......112..222..23..3#",
  "#1..11..112..222..23..3#",
  "#1..11..112...4...23..3#",
  "#1......112...4...23..3#",
  "#111.111112222.22223..3#",
  "#......................#",
  "#111.111112222.22223..3#",
  "#1......112.......23..3#",
  "#1......112..222..23..3#",
  "#1......112..222..23..3#",
  "#1......112.......23..3#",
  "#1111111112222222223..3#",
  "########################",
}

G3D.demoSprites = {
  { x = 5.5, y = 3.5, tex = "barrel", scale = 0.55 },
  { x = 7.4, y = 2.35, tex = "torch", scale = 0.45, vOffset = 0.34, glow = true },
  { x = 14.5, y = 2.5, tex = "pillar", scale = 0.85 },
  { x = 16.8, y = 5.5, tex = "torch", scale = 0.5, vOffset = 0.34, glow = true },
  { x = 14.5, y = 13.5, tex = "barrel", scale = 0.55 },
  { x = 20.5, y = 4.5, tex = "goblin", scale = 0.55 },
  { x = 20.5, y = 12.5, tex = "torch", scale = 0.5, vOffset = 0.34, glow = true },
  { x = 14.5, y = 8.5, tex = "barrel", scale = 0.5 },
}

function G3D.demoPlay()
  local realG = fd("gpu")
  if not realG or not UI then
    W(TR("g3d: requires the ui package and a GPU.\n", "g3d: 需要 ui 包和 GPU 组件。\n"))
    return
  end
  local cols, rows = realG.getResolution()
  local viewH = rows - 2
  if viewH < 8 then viewH = rows end
  local g = nil
  if UI.canvas then g = UI.canvas() else g = realG end
  local mono = (UI.mono and UI.mono()) or false
  local textures = {
    ["1"] = G3D.textures.brick,
    ["2"] = G3D.textures.stone,
    ["3"] = G3D.textures.metal,
    ["4"] = G3D.textures.wood,
    ["#"] = G3D.textures.stone,
  }
  local sprites = {}
  for i = 1, #G3D.demoSprites do
    local s = G3D.demoSprites[i]
    sprites[#sprites + 1] = { x = s.x, y = s.y, tex = s.tex, scale = s.scale, vOffset = s.vOffset, glow = s.glow }
  end
  local engine = G3D.newRaycaster({
    map = G3D.demoMap, textures = textures, sprites = sprites,
    x = 2.5, y = 2.5, dir = 0, fov = 66, radius = 0.24, speed = 3.0,
    mono = mono,
    columnStep = (_VERSION == "Lua 5.1") and 2 or 1,
  })
  local running, help, showMap = true, false, false
  local nextFrame = 0
  local frameTimes = {}
  local function measure(now)
    frameTimes[#frameTimes + 1] = now
    local cutoff = now - 1
    while #frameTimes > 2 and frameTimes[1] < cutoff do table.remove(frameTimes, 1) end
    local span = frameTimes[#frameTimes] - frameTimes[1]
    if span > 0 then return (#frameTimes - 1) / span end
    return nil
  end
  local function text(x, y, s, fg, bg)
    g.setBackground(bg or 0)
    g.setForeground(fg or 0xFFFFFF)
    g.set(x, y, cut(s, cols - x + 1))
  end
  local function drawHelp()
    local bw = min(cols - 2, 64)
    local bh = min(viewH, 17)
    local x0 = floor((cols - bw) / 2) + 1
    local y0 = floor((viewH - bh) / 2) + 1
    g.setBackground(0x0B1220)
    g.setForeground(0x6F8FB8)
    if g.fill then g.fill(x0, y0, bw, bh, " ") end
    g.setBackground(0x0B1220)
    g.setForeground(0x6F8FB8)
    g.set(x0, y0, "+" .. string.rep("-", max(0, bw - 2)) .. "+")
    g.set(x0, y0 + bh - 1, "+" .. string.rep("-", max(0, bw - 2)) .. "+")
    for y = y0 + 1, y0 + bh - 2 do
      g.set(x0, y, "|")
      g.set(x0 + bw - 1, y, "|")
    end
    local lines = {
      { TR("G3D - MiniOS software 3D library", "G3D - MiniOS 软件 3D 库"), 0xFFD866 },
      { TR("DOOM-style raycasting: textured walls, sprites, collision", "DOOM 风格光线投射：纹理墙、精灵、碰撞"), 0xCFE0FF },
      { "", 0xFFFFFF },
      { TR("Controls:", "操作:"), 0x8FD0A0 },
      { TR("  Up / W : move forward       Down / S : move back", "  ↑ / W : 前进             ↓ / S : 后退"), 0xFFFFFF },
      { TR("  Left / Right : turn        A / D : strafe left / right", "  ← / → : 转向             A / D : 左右平移"), 0xFFFFFF },
      { TR("  M : minimap    R : reset position", "  M : 小地图    R : 重置位置"), 0xFFFFFF },
      { TR("  Z / X : look down / up", "  Z / X : 低头 / 抬头"), 0xFFFFFF },
      { TR("  Q / F9 : quit    F1 / H : toggle this help", "  Q / F9 : 退出    F1 / H : 打开/关闭帮助"), 0xFFFFFF },
      { TR("Library: global G3D (raycaster, textures, mesh projection)", "库接口: 全局 G3D（光线投射、纹理、网格投影）"), 0x9FB4D0 },
      { TR("Try: g3d model (true 3D mesh demo)   g3d help", "试试: g3d model（真 3D 网格演示）  g3d help"), 0x9FB4D0 },
    }
    for i = 1, #lines do
      local yy = y0 + 1 + i
      if yy < y0 + bh - 1 then
        local ln = lines[i]
        g.setBackground(0x0B1220)
        g.setForeground(ln[2])
        g.set(x0 + 2, yy, cut(ln[1], bw - 4))
      end
    end
  end
  local function drawHud(fps)
    if rows >= 2 and viewH < rows then
      local y1, y2 = rows - 1, rows
      g.setBackground(0x101824)
      g.setForeground(0xFFFFFF)
      if g.fill then g.fill(1, y1, cols, 1, " ") end
      local title = TR(" G3D DOOM-style demo", " G3D DOOM 风格演示")
      local fpsText = fps and string.format("FPS %.1f", fps) or "FPS --"
      local mapText = showMap and TR("MAP ON", "地图开") or TR("MAP OFF", "地图关")
      local head = title .. " | " .. fpsText .. " | " .. mapText
      g.setBackground(0x101824)
      g.setForeground(0xFFD866)
      g.set(1, y1, cut(head, cols))
      g.setBackground(0x0A0E14)
      g.setForeground(0xCFE0FF)
      if g.fill then g.fill(1, y2, cols, 1, " ") end
      local hint = TR(" W/S move  ←/→ turn  A/D strafe  Z/X look  M map  F1 help  Q/F9 quit",
        " W/S 移动  ←/→ 转向  A/D 平移  Z/X 俯仰  M 地图  F1 帮助  Q/F9 退出")
      g.setBackground(0x0A0E14)
      g.setForeground(0xCFE0FF)
      g.set(1, y2, cut(hint, cols))
    end
  end

  local held = {}
  local lastTime = computer.uptime()
  local lastHeld = false
  local dirty = true

  local function actionFor(ch, k, c)
    if k == 200 or c == 200 or ch == "w" then return "forward"
    elseif k == 208 or c == 208 or ch == "s" then return "back"
    elseif k == 203 or c == 203 then return "left"
    elseif k == 205 or c == 205 then return "right"
    elseif ch == "a" then return "strafeL"
    elseif ch == "d" then return "strafeR"
    elseif ch == "z" then return "lookDn"
    elseif ch == "x" then return "lookUp" end
    return nil
  end
  local function clearHeld()
    for kk in pairs(held) do held[kk] = false end
  end
  local function anyHeld()
    return held.forward or held.back or held.left or held.right
      or held.strafeL or held.strafeR or held.lookDn or held.lookUp
  end
  local function applyHeld(dt)
    local fwd, strafe, turn = 0, 0, 0
    if held.forward then fwd = fwd + 1 end
    if held.back then fwd = fwd - 1 end
    if held.left then turn = turn - 1 end
    if held.right then turn = turn + 1 end
    if held.strafeL then strafe = strafe - 1 end
    if held.strafeR then strafe = strafe + 1 end
    if fwd ~= 0 or strafe ~= 0 then engine:move(fwd, strafe, dt) end
    if turn ~= 0 then engine:turn(turn * 2.2 * dt) end
    if held.lookDn then engine:setLook((engine.look or 0) - 0.7 * dt) end
    if held.lookUp then engine:setLook((engine.look or 0) + 0.7 * dt) end
    return fwd ~= 0 or strafe ~= 0 or turn ~= 0 or held.lookDn or held.lookUp
  end
  local function processKey(ev, c, k)
    if (not c or c == 0) and k then c = KEYALT[k] or c end
    local ch = chof(c)
    if ev == "key_up" then
      local act = actionFor(ch, k, c)
      if act then held[act] = false end
      return
    end
    if k == 1 or c == 1 or k == 67 or k == 68 or ch == "q" then
      running = false
      return
    elseif c == 27 then
      if help then help = false; clearHeld() else running = false end
      dirty = true
      nextFrame = 0
      return
    elseif k == 59 or ch == "h" or ch == "?" then
      help = not help
      clearHeld()
      dirty = true
      nextFrame = 0
      return
    end
    if help then return end
    local act = actionFor(ch, k, c)
    if act then
      held[act] = true
      -- immediate step for a quick tap; holding continues smoothly in applyHeld
      if act == "forward" or act == "back" then
        engine:move(act == "forward" and 1 or -1, 0, 0.16)
      elseif act == "left" or act == "right" then
        engine:turn(act == "left" and -0.14 or 0.14)
      elseif act == "strafeL" or act == "strafeR" then
        engine:move(0, act == "strafeL" and -1 or 1, 0.14)
      elseif act == "lookDn" then
        engine:setLook((engine.look or 0) - 0.05)
      elseif act == "lookUp" then
        engine:setLook((engine.look or 0) + 0.05)
      end
      dirty = true
      nextFrame = 0
    elseif ch == "m" then
      showMap = not showMap
      dirty = true
      nextFrame = 0
    elseif ch == "r" then
      engine:setPose(2.5, 2.5, 0)
      engine:setLook(0)
      clearHeld()
      dirty = true
      nextFrame = 0
    end
  end

  while running do
    local now = computer.uptime()
    local dt = now - lastTime
    if dt < 0 then dt = 0 elseif dt > 0.08 then dt = 0.08 end
    lastTime = now
    local moving = anyHeld()
    if moving and not help then
      if lastHeld then
        if applyHeld(dt) then dirty = true end
      end
      lastHeld = true
    else
      lastHeld = false
    end
    if dirty and now >= nextFrame then
      engine:render(g, cols, viewH, { mono = mono })
      if showMap then engine:drawMinimap(g, cols, viewH) end
      if help then drawHelp() end
      drawHud(measure(now))
      if g.flush then g.flush() end
      dirty = false
      nextFrame = now + 0.03
    end
    local wait = 0.02
    if not moving and not dirty then
      wait = 0.15
    elseif dirty and now < nextFrame then
      wait = nextFrame - now
      if wait < 0.005 then wait = 0.005 end
    end
    local ev, _, c, k = computer.pullSignal(wait)
    if ev == "key_down" or ev == "key_up" then processKey(ev, c, k) end
  end
  if UI and UI.clear then UI.clear() else clr() end
  W(TR("g3d: closed\n", "g3d: 已关闭\n"))
end

-- Demo: rotating true-3D mesh (projection + polygon fill + edges)
function G3D.demoModel()
  local realG = fd("gpu")
  if not realG or not UI then
    W(TR("g3d: requires the ui package and a GPU.\n", "g3d: 需要 ui 包和 GPU 组件。\n"))
    return
  end
  local cols, rows = realG.getResolution()
  local viewH = rows - 2
  if viewH < 8 then viewH = rows end
  local g = UI.canvas and UI.canvas() or realG
  local cam = G3D.camera3d({ x = 0, y = 0.9, z = 3.8, yaw = 0, pitch = -0.22, fov = 68 })
  local models = { G3D.meshCube(1.4), G3D.meshPyramid(1.4) }
  local modelNames = { "cube", "pyramid" }
  local mi = 1
  local mesh = models[mi]
  local ang = 0.5
  local auto = true
  local pitch = -0.22
  local running = true
  local last = computer.uptime()
  local nextFrame = 0
  local frameTimes = {}
  local function measure(now)
    frameTimes[#frameTimes + 1] = now
    local cutoff = now - 1
    while #frameTimes > 2 and frameTimes[1] < cutoff do table.remove(frameTimes, 1) end
    local span = frameTimes[#frameTimes] - frameTimes[1]
    if span > 0 then return (#frameTimes - 1) / span end
    return nil
  end
  while running do
    local now = computer.uptime()
    local dt = now - last
    last = now
    if dt > 0.2 then dt = 0.2 end
    if auto then ang = ang + dt * 0.75 end
    if now >= nextFrame then
      local horizon = floor((viewH) / 2)
      for y = 1, horizon do
        local t = (y - 1) / max(1, horizon - 1)
        local col = G3D.mix(0x070B18, 0x2C3F6E, t)
        g.setBackground(col)
        g.setForeground(col)
        if g.fill then g.fill(1, y, cols, 1, " ") else for x = 1, cols do g.set(x, y, " ") end end
      end
      for y = horizon + 1, viewH do
        local t = (y - horizon - 1) / max(1, viewH - horizon - 1)
        local col = G3D.mix(0x27313F, 0x10141C, t)
        g.setBackground(col)
        g.setForeground(col)
        if g.fill then g.fill(1, y, cols, 1, " ") else for x = 1, cols do g.set(x, y, " ") end end
      end
      local R = 3.8
      cam.x = sin(ang) * R
      cam.z = cos(ang) * R
      cam.y = 0.9
      cam.yaw = PI - ang
      cam.pitch = pitch
      G3D.drawMesh(g, mesh, cam, cols, viewH, {
        color = 0x8FA8D8, edgeColor = 0xFFFFFF, outline = true, edgeChar = "#",
        light = { x = 0.35, y = 0.78, z = 0.52 }, cull = true,
      })
      if rows >= 2 and viewH < rows then
        local y1, y2 = rows - 1, rows
        g.setBackground(0x101824)
        g.setForeground(0xFFD866)
        if g.fill then g.fill(1, y1, cols, 1, " ") end
        local fpsText = string.format("FPS %.1f", measure(now) or 0)
        local head = TR(" G3D 3D model demo (mesh projection)", " G3D 3D 网格演示（投影 + 多边形填充）")
          .. " [" .. modelNames[mi] .. "] | " .. fpsText .. " | " .. (auto and TR("rotating", "旋转中") or TR("paused", "已暂停"))
        g.set(1, y1, cut(head, cols))
        g.setBackground(0x0A0E14)
        g.setForeground(0xCFE0FF)
        if g.fill then g.fill(1, y2, cols, 1, " ") end
        local hint = TR(" ←/→: orbit  ↑/↓: pitch  M: model  Space: pause  R: reset  Q/F9: quit",
          " ←/→: 旋转  ↑/↓: 俯仰  M: 模型  空格: 暂停  R: 重置  Q/F9: 退出")
        g.set(1, y2, cut(hint, cols))
      end
      if g.flush then g.flush() end
      nextFrame = now + 0.04
    end
    local wait = nextFrame - computer.uptime()
    if wait < 0.01 then wait = 0.01 end
    local ev, _, c, k = computer.pullSignal(wait)
    while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(0) end
    if ev == "key_down" then
      if (not c or c == 0) and k then c = KEYALT[k] or c end
      local ch = chof(c)
      if k == 1 or c == 1 or k == 67 or k == 68 or ch == "q" then
        running = false
      elseif k == 203 or c == 203 or ch == "a" then
        ang = ang - 0.15
      elseif k == 205 or c == 205 or ch == "d" then
        ang = ang + 0.15
      elseif k == 200 or c == 200 or ch == "w" then
        pitch = pitch + 0.08
        if pitch > 0.5 then pitch = 0.5 end
      elseif k == 208 or c == 208 or ch == "s" then
        pitch = pitch - 0.08
        if pitch < -1.0 then pitch = -1.0 end
      elseif ch == " " or c == 32 or k == 57 then
        auto = not auto
      elseif ch == "m" then
        mi = mi % #models + 1
        mesh = models[mi]
      elseif ch == "r" then
        ang, pitch, auto, mi = 0.5, -0.22, true, 1
        mesh = models[mi]
      end
      nextFrame = 0
    end
  end
  if UI and UI.clear then UI.clear() else clr() end
  W(TR("g3d: closed\n", "g3d: 已关闭\n"))
end

-- ---------------------------------------------------------------------------
-- Command / entry point
-- ---------------------------------------------------------------------------
function G3D.help()
  W(TR("G3D 1.2 - MiniOS software 3D library (global G3D)\n", "G3D 1.2 - MiniOS 软件 3D 库（全局 G3D）\n"))
  W(TR("Usage: g3d [play|model|help]\n", "用法: g3d [play|model|help]\n"))
  W(TR("  g3d        playable DOOM-style raycasting demo\n", "  g3d        可玩的 DOOM 风格光线投射演示\n"))
  W(TR("  g3d model  rotating 3D mesh demo (projection + fill)\n", "  g3d model  旋转 3D 网格演示（投影 + 填充）\n"))
  W(TR("  g3d help   this help\n", "  g3d help   显示本帮助\n"))
  W(TR("Library API (see docs/API.md):\n", "库 API（详见 docs/API.md）：\n"))
  W("  G3D.newRaycaster(opts)  engine:render(g,W,H,opts)  engine:move/turn/setPose\n")
  W("  engine:setLook(v)  engine:setQuality(step)  engine:setTile(x,y,ch)\n")
  W("  engine:castRay(...)  engine:lineOfSight(...)  (columnStep 1=full, 2=fast)\n")
  W("  G3D.Raycaster.drawMinimap(engine,g,W,H,opts)  opts.sprites/textures/map\n")
  W("  G3D.texture(rows,opts)  G3D.textures.*  G3D.sprites.*  G3D.shadedLevel(tex,level)\n")
  W("  G3D.camera3d(opts)  G3D.toView/project/projectView  G3D.drawLine/fillPoly\n")
  W("  G3D.meshCube/meshPyramid/meshPlane  G3D.drawMesh(g,mesh,cam,W,H,opts)\n")
  W("  G3D.shade(color,f)  G3D.mix(c1,c2,t)  G3D.rgb(r,g,b)\n")
end

D.g3d = function(arg)
  local a = tostring(arg or ""):lower()
  if a == "help" or a == "-h" or a == "--help" then
    G3D.help()
  elseif a == "model" or a == "mesh" or a == "3d" then
    G3D.demoModel()
  else
    G3D.demoPlay()
  end
end
