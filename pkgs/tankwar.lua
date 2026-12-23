-- tankwar 1.4 - pixel tank battle game: 5 game modes (each with own difficulty), 4 AI tank types,
-- power-ups, water terrain, explosions, high score, bricks/steel/HQ and 3 levels
-- Settings: friendly fire on own HQ is OFF by default, toggle in menu (O), saved to /tankwar.cfg
-- (adds: tankwar; deps: ui)
-- Controls: arrows/WASD move, space/j fire, p pause, r restart, m menu (paused/over), q quit
-- Low color depth / monochrome screens fall back to white symbols on black.
local realG = fd("gpu")
if not realG then return end
local W0, H0 = realG.getResolution()
local g
local mono = false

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

local function bg(c) if g and g.setBackground then g.setBackground(c) end end
local function fg(c) if g and g.setForeground then g.setForeground(c) end end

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

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  if (not c or c == 0) and k then c = KEYALT[k] or c end
  return c, k
end

local TICK = 0.05
local PLAYER_MOVE_CD = 0.10
local PLAYER_SHOOT_CD = 0.28

local DIR_X = { 0, 0, -1, 1 }
local DIR_Y = { -1, 1, 0, 0 }
local DIR_CH = { "^", "v", "<", ">" }
local REV = { 2, 1, 4, 3 }

local ENEMY_TYPES = {
  scout = { tag = "s", move = 0.17, shoot = 1.25, hp = 1, score = 100, target = "random",
    col = { 0xE67E22, 0x1A0E03 } },
  hunter = { tag = "h", move = 0.22, shoot = 1.05, hp = 1, score = 200, target = "player",
    col = { 0xE74C3C, 0xFFFFFF } },
  sniper = { tag = "n", move = 0.24, shoot = 0.75, hp = 1, score = 250, target = "player",
    col = { 0x3498DB, 0xFFFFFF } },
  heavy = { tag = "H", move = 0.30, shoot = 1.45, hp = 2, score = 300, target = "base",
    col = { 0x9B59B6, 0xFFFFFF } },
}
local LEVELS = {
  { total = 6, maxActive = 3, spawnEvery = 2.2 },
  { total = 8, maxActive = 3, spawnEvery = 1.9 },
  { total = 10, maxActive = 3, spawnEvery = 1.6 },
}
local MODE_ORDER = { "rookie", "classic", "veteran", "blitz", "survival" }
local MODES = {
  rookie = { en = "Rookie", zh = "新手", descEn = "5 lives, slow AI, few enemies - relaxed start",
    descZh = "5 条命 · 敌人慢且少 · 轻松上手",
    lives = 5, totals = { 4, 6, 8 }, speed = 0.86, shoot = 1.30, maxActive = 2, wallHp = 4, spawn = 1.08 },
  classic = { en = "Classic", zh = "经典", descEn = "3 lives, balanced AI - the original tank war",
    descZh = "3 条命 · AI 均衡 · 原汁原味",
    lives = 3, totals = { 6, 8, 10 }, speed = 1.00, shoot = 1.00, maxActive = 3, wallHp = 3, spawn = 1.00 },
  veteran = { en = "Veteran", zh = "老兵", descEn = "2 lives, faster and more aggressive AI, thinner walls",
    descZh = "2 条命 · 敌人更快更凶 · 砖墙更薄",
    lives = 2, totals = { 8, 10, 12 }, speed = 1.10, shoot = 0.78, maxActive = 4, wallHp = 2, spawn = 0.92 },
  blitz = { en = "Blitz", zh = "闪电战", descEn = "2 lives, rapid enemy fire and fast reinforcements",
    descZh = "2 条命 · 敌人火力极快 · 增援迅速",
    lives = 2, totals = { 5, 7, 9 }, speed = 1.22, shoot = 0.62, maxActive = 4, wallHp = 2, spawn = 0.68 },
  survival = { en = "Survival", zh = "生存", descEn = "1 life, endless waves, paper-thin HQ walls",
    descZh = "1 条命 · 高压人海 · 脆皮围墙",
    lives = 1, totals = { 8, 10, 12 }, speed = 1.12, shoot = 0.60, maxActive = 5, wallHp = 1, spawn = 0.82 },
}
local BONUS_KINDS = { "shield", "life", "bomb", "freeze", "repair", "power" }
local BONUS_GLYPH = { shield = "()", life = "++", bomb = "!!", freeze = "ZZ", repair = "WW", power = "^^" }
local BONUS_LABEL = {
  shield = { "shield", "护盾" }, life = { "life", "生命" }, bomb = { "bomb", "炸弹" },
  freeze = { "freeze", "冰冻" }, repair = { "repair", "修墙" }, power = { "power", "火力" },
}
local HQ_WALLS = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { -1, -1 }, { 1, -1 } }

-- layout
local COLS, ROWS, ox, oy, boardW, boardTop, msgY, hintY1, hintY2, panelX, panelW, hudY

-- game state
local map, bhp, hqX, hqY, spawnX, spawnY, spawnPoints
local player, enemies, bullets, bonuses, explosions
local level, score, best, lives, toSpawn, spawnTimer, msg, msgT
local paused, running, toMenu
local mode = "classic"
local friendlyFire = false
local freezeT = 0
local game = { over = false, win = false, reason = "" }
local disp
local fakeT = 0
local addExplosion

local function now()
  if computer and computer.uptime then return computer.uptime() end
  fakeT = fakeT + TICK
  return fakeT
end

local function setMsg(s, t)
  msg = s or ""
  msgT = t or 2.0
end

local function inBounds(x, y)
  return x >= 1 and x <= COLS and y >= 1 and y <= ROWS
end

local function putBrick(x, y, hp)
  if inBounds(x, y) then
    map[y][x] = 1
    bhp[y][x] = hp or 2
  end
end

local function modeCfg()
  return MODES[mode] or MODES.classic
end

local function modeLabel()
  local d = modeCfg()
  return LANG == "zh" and d.zh or d.en
end

local function loadCfg()
  local ok, d = pcall(R, "/tankwar.cfg")
  if not ok or type(d) ~= "string" then return end
  local ff = d:match("friendly_fire%s*=%s*(%d)")
  if ff then friendlyFire = (ff == "1") end
  local m = d:match("mode%s*=%s*([%w_]+)")
  if m and MODES[m] then mode = m end
end

local function saveCfg()
  pcall(V, "/tankwar.cfg", "friendly_fire=" .. (friendlyFire and "1" or "0") ..
    "\nmode=" .. tostring(mode) .. "\n")
end

local function addScore(n)
  score = score + n
  if score > best then best = score end
end

local function loadBest()
  best = best or 0
  local ok, d = pcall(R, "/tankwar.hs")
  if ok and type(d) == "string" then
    local n = tonumber((d:match("^%s*(%-?%d+)") or ""))
    if n and n > 0 then best = math.floor(n) end
  end
end

local function saveBest()
  pcall(V, "/tankwar.hs", tostring(best or 0) .. "\n")
end

local function layout()
  panelW = (W0 >= 76) and 15 or 0
  local maxInner = W0 - 2 - (panelW > 0 and (panelW + 1) or 0)
  COLS = math.min(31, math.max(11, math.floor(maxInner / 2)))
  ROWS = math.min(19, math.max(8, H0 - 5))
  if W0 < 40 or H0 < 14 then return false end
  boardW = COLS * 2 + 2
  local groupW = boardW + (panelW > 0 and (panelW + 1) or 0)
  ox = math.max(1, math.floor((W0 - groupW) / 2) + 1)
  local twoHints = (ROWS + 6 <= H0)
  local totalH = ROWS + (twoHints and 6 or 5)
  local topY = math.max(1, math.floor((H0 - totalH) / 2) + 1)
  hudY = topY
  boardTop = topY + 1
  oy = topY + 2
  msgY = oy + ROWS + 1
  hintY1 = msgY + 1
  hintY2 = twoHints and (msgY + 2) or nil
  if panelW > 0 then
    panelX = ox + boardW + 1
    if panelX + panelW - 1 > W0 then panelW = 0 end
  end
  disp = {}
  for y = 1, ROWS do
    disp[y] = {}
    for x = 1, COLS do disp[y][x] = { "  ", 0, 0xFFFFFF } end
  end
  return true
end

local function genMap(lv)
  map, bhp = {}, {}
  for y = 1, ROWS do
    map[y], bhp[y] = {}, {}
    for x = 1, COLS do map[y][x], bhp[y][x] = 0, 0 end
  end
  hqX = math.floor((COLS + 1) / 2)
  hqY = ROWS
  spawnX = math.max(2, hqX - 4)
  spawnY = ROWS
  spawnPoints = {
    { x = 3, y = 1 },
    { x = hqX, y = 1 },
    { x = math.max(4, COLS - 2), y = 1 },
  }
  local reserved = {}
  local function reserve(cx, cy, r)
    for yy = cy - r, cy + r do
      if yy >= 1 and yy <= ROWS then
        reserved[yy] = reserved[yy] or {}
        for xx = cx - r, cx + r do
          if xx >= 1 and xx <= COLS then reserved[yy][xx] = true end
        end
      end
    end
  end
  reserve(hqX, hqY, 2)
  reserve(spawnX, spawnY, 1)
  for _, sp in ipairs(spawnPoints) do reserve(sp.x, 1, 1) end

  -- 2x2-ish brick clusters with open corridors (row 1, row ROWS, col 1, col COLS stay open)
  for by = 2, ROWS - 1, 3 do
    for bx = 2, COLS - 1, 3 do
      if math.random() < 0.78 then
        local w = math.random(1, 2)
        local h = math.random(1, 2)
        local water = (lv >= 2) and math.random() < (0.12 + (lv - 2) * 0.04)
        for yy = by, math.min(ROWS - 1, by + h - 1) do
          for xx = bx, math.min(COLS - 1, bx + w - 1) do
            if not (reserved[yy] and reserved[yy][xx]) then
              if water then
                map[yy][xx] = 4
                bhp[yy][xx] = 0
              else
                putBrick(xx, yy, 2)
              end
            end
          end
        end
        if not water and math.random() < 0.14 + (lv - 1) * 0.04 then
          local sx, sy = bx, by
          if not (reserved[sy] and reserved[sy][sx]) then map[sy][sx] = 2 end
        end
      end
    end
  end

  -- clear spawn zones
  for dx = -1, 1 do
    if inBounds(spawnX + dx, ROWS) then map[ROWS][spawnX + dx] = 0 end
    for _, sp in ipairs(spawnPoints) do
      if inBounds(sp.x + dx, 1) then map[1][sp.x + dx] = 0 end
    end
  end
  if inBounds(spawnX, ROWS - 1) then map[ROWS - 1][spawnX] = 0 end
  for _, sp in ipairs(spawnPoints) do
    if inBounds(sp.x, 2) then map[2][sp.x] = 0 end
  end

  -- HQ base and reinforced brick wall around it
  map[hqY][hqX] = 3
  local wallHp = modeCfg().wallHp or 3
  for _, d in ipairs(HQ_WALLS) do
    putBrick(hqX + d[1], hqY + d[2], wallHp)
  end
end

local function tankAt(x, y, ignore)
  if player and player.alive and player ~= ignore and player.x == x and player.y == y then
    return player
  end
  for _, e in ipairs(enemies or {}) do
    if e ~= ignore and e.x == x and e.y == y then return e end
  end
  return nil
end

local function canTankEnter(x, y, tank)
  if not inBounds(x, y) then return false end
  if map[y][x] ~= 0 then return false end
  if tankAt(x, y, tank) then return false end
  return true
end

local function countBullets(owner)
  local n = 0
  for _, b in ipairs(bullets or {}) do
    if b.owner == owner then n = n + 1 end
  end
  return n
end

local function fireBullet(tank, owner)
  if not bullets then bullets = {} end
  local power = (owner == "p") and (player.power or 0) or 0
  bullets[#bullets + 1] = {
    x = tank.x, y = tank.y, dir = tank.dir, owner = owner,
    power = power, speed = (owner == "p" and power >= 1) and 2 or 1,
  }
end

local function gameOver(reason)
  if game.over or game.win then return end
  game.over = true
  game.reason = reason
  paused = false
  saveBest()
end

local function startLevel(lv)
  level = lv
  genMap(lv)
  enemies = {}
  bullets = {}
  bonuses = {}
  explosions = {}
  freezeT = 0
  local dc = modeCfg()
  toSpawn = dc.totals[lv] or LEVELS[lv].total
  spawnTimer = 0.35
  player = {
    x = spawnX, y = spawnY, dir = 1, alive = true, power = 0, shield = 0,
    invuln = 1.4, moveCd = 0, shootCd = 0, queued = false, respawnT = 0,
  }
  setMsg(TR("Level %d - clear all enemy tanks!", "第 %d 关 - 消灭所有敌人!", lv))
end

local function startGame()
  score = 0
  lives = modeCfg().lives
  game.over, game.win, game.reason = false, false, ""
  paused = false
  startLevel(1)
end

local function tryRespawnPlayer()
  if map[spawnY][spawnX] ~= 0 or tankAt(spawnX, spawnY, player) then
    player.respawnT = 0.2
    return
  end
  player.x, player.y = spawnX, spawnY
  player.dir = 1
  player.alive = true
  player.invuln = 1.6
  player.moveCd, player.shootCd, player.queued = 0, 0, false
  setMsg(TR("Respawned!", "已重生!"))
end

local function hitPlayer()
  if not player.alive or player.invuln > 0 or (player.shield or 0) > 0 then return end
  addExplosion(player.x, player.y, true)
  lives = lives - 1
  player.alive = false
  if lives <= 0 then
    gameOver(TR("Your tank was destroyed!", "你的坦克被摧毁了!"))
  else
    player.respawnT = 1.2
    setMsg(TR("Tank destroyed! Respawning...", "坦克被击毁! 正在重生..."))
  end
end

local function removeEnemy(e)
  for i = 1, #enemies do
    if enemies[i] == e then
      table.remove(enemies, i)
      return
    end
  end
end

local function enemyAt(x, y)
  for _, e in ipairs(enemies) do
    if e.x == x and e.y == y then return e end
  end
  return nil
end

function addExplosion(x, y, big)
  if not explosions then explosions = {} end
  explosions[#explosions + 1] = { x = x, y = y, t = big and 0.30 or 0.20 }
  if #explosions > 16 then table.remove(explosions, 1) end
end

local function spawnBonus()
  if bonuses and #bonuses > 0 then return false end
  local kind = BONUS_KINDS[math.random(#BONUS_KINDS)]
  for _ = 1, 80 do
    local x, y = math.random(1, COLS), math.random(1, ROWS)
    if map[y][x] == 0 and not tankAt(x, y, nil) then
      bonuses = bonuses or {}
      bonuses[#bonuses + 1] = { x = x, y = y, kind = kind, ttl = 14 }
      return true
    end
  end
  return false
end

local function applyBonus(kind)
  if kind == "shield" then
    player.shield = 8
    setMsg(TR("Shield +8s!", "护盾 +8秒!"))
  elseif kind == "life" then
    lives = math.min(9, lives + 1)
    setMsg(TR("Extra life +1!", "生命 +1!"))
  elseif kind == "bomb" then
    if #enemies > 0 then
      for _, e in ipairs(enemies) do
        addExplosion(e.x, e.y, true)
        addScore(e.type.score)
      end
      enemies = {}
      setMsg(TR("Bomb! All enemies destroyed", "炸弹! 全部敌人已消灭"))
    else
      setMsg(TR("Bomb! No enemies", "炸弹! 场上没有敌人"))
    end
  elseif kind == "freeze" then
    freezeT = 4
    setMsg(TR("Enemies frozen 4s!", "敌人冰冻 4秒!"))
  elseif kind == "repair" then
    local wallHp = modeCfg().wallHp or 3
    map[hqY][hqX] = 3
    for _, d in ipairs(HQ_WALLS) do
      local x, y = hqX + d[1], hqY + d[2]
      if not tankAt(x, y, nil) then putBrick(x, y, wallHp) end
    end
    setMsg(TR("HQ walls repaired!", "基地围墙已修复!"))
  elseif kind == "power" then
    player.power = math.min(2, (player.power or 0) + 1)
    setMsg(TR("Firepower Lv%d!", "火力升级到 Lv%d!", player.power))
  end
  addExplosion(player.x, player.y, false)
end

local function damageEnemy(e)
  e.hp = e.hp - 1
  if e.hp <= 0 then
    removeEnemy(e)
    addExplosion(e.x, e.y, true)
    addScore(e.type.score)
    local gotBonus = spawnBonus()
    if gotBonus then
      setMsg(TR("Enemy destroyed! +%d  Bonus!", "击毁敌方坦克! +%d  出现奖励!", e.type.score))
    else
      setMsg(TR("Enemy destroyed! +%d", "击毁敌方坦克! +%d", e.type.score))
    end
  else
    setMsg(TR("Heavy tank armor hit!", "重装坦克装甲受损!"))
  end
end

local function hitCellForBullet(b)
  local nx, ny = b.x + DIR_X[b.dir], b.y + DIR_Y[b.dir]
  if not inBounds(nx, ny) then return true end
  b.x, b.y = nx, ny
  local cell = map[ny][nx]
  if cell == 1 then
    bhp[ny][nx] = (bhp[ny][nx] or 1) - 1
    if bhp[ny][nx] <= 0 then
      map[ny][nx] = 0
      bhp[ny][nx] = 0
    end
    return true
  elseif cell == 2 then
    if b.owner == "p" and (b.power or 0) >= 2 then
      map[ny][nx] = 0
      bhp[ny][nx] = 0
    end
    return true
  elseif cell == 3 then
    if b.owner == "p" and not friendlyFire then
      setMsg(TR("Friendly fire is off: HQ is safe!", "友伤已关闭: 基地安全!"), 0.9)
      return true
    end
    if b.owner == "p" then
      gameOver(TR("HQ destroyed by friendly fire!", "基地被自己的炮火摧毁了!"))
    else
      gameOver(TR("HQ destroyed!", "基地被摧毁!"))
    end
    return true
  end
  if b.owner == "p" then
    local e = enemyAt(nx, ny)
    if e then
      if (e.invuln or 0) <= 0 then
        damageEnemy(e)
      end
      return true
    end
  elseif player.alive and player.x == nx and player.y == ny then
    if player.invuln <= 0 and (player.shield or 0) <= 0 then hitPlayer() end
    return true
  end
  return false
end

local function updateBullets()
  local dead = {}
  for i = 1, #bullets do
    local b = bullets[i]
    local steps = math.max(1, b.speed or 1)
    local gone = false
    for _ = 1, steps do
      if hitCellForBullet(b) then
        gone = true
        break
      end
      if game.over then
        gone = true
        break
      end
    end
    if gone then dead[i] = true end
  end
  -- cancel opposing bullets that land on the same tile
  for i = 1, #bullets do
    if not dead[i] then
      for j = i + 1, #bullets do
        if not dead[j] then
          local a, b = bullets[i], bullets[j]
          if a.owner ~= b.owner and a.x == b.x and a.y == b.y then
            dead[i], dead[j] = true, true
          end
        end
      end
    end
  end
  local keep = {}
  for i = 1, #bullets do
    if not dead[i] then keep[#keep + 1] = bullets[i] end
  end
  bullets = keep
end

local function pickEnemyKind(lv)
  local r = math.random()
  if lv == 1 then
    if r < 0.42 then return "scout" elseif r < 0.75 then return "hunter" elseif r < 0.88 then return "sniper" else return "heavy" end
  elseif lv == 2 then
    if r < 0.30 then return "scout" elseif r < 0.62 then return "hunter" elseif r < 0.80 then return "sniper" else return "heavy" end
  end
  if r < 0.20 then return "scout" elseif r < 0.50 then return "hunter" elseif r < 0.72 then return "sniper" else return "heavy" end
end

local function trySpawnEnemy()
  local order = { 1, 2, 3 }
  for i = #order, 2, -1 do
    local j = math.random(i)
    order[i], order[j] = order[j], order[i]
  end
  for _, idx in ipairs(order) do
    local sp = spawnPoints[idx]
    if sp and canTankEnter(sp.x, sp.y, nil) then
      local kind = pickEnemyKind(level)
      local info = ENEMY_TYPES[kind]
      enemies[#enemies + 1] = {
        kind = kind, type = info, x = sp.x, y = sp.y, dir = 2,
        hp = info.hp, maxhp = info.hp, invuln = 0.6,
        moveT = math.random() * 0.15, shootCd = 0.7 + math.random() * 1.2,
      }
      return true
    end
  end
  return false
end

local function updateSpawn()
  if toSpawn <= 0 then return end
  local cfg = LEVELS[level]
  local mc = modeCfg()
  local maxActive = math.min(mc.maxActive or cfg.maxActive, 5)
  if COLS < 24 then maxActive = math.min(maxActive, 2) end
  if #enemies >= maxActive then return end
  spawnTimer = spawnTimer - TICK
  if spawnTimer > 0 then return end
  if trySpawnEnemy() then
    toSpawn = toSpawn - 1
    spawnTimer = cfg.spawnEvery * (mc.spawn or 1)
  else
    spawnTimer = 0.3
  end
end

local function tryEnemyShoot(e, force)
  if e.shootCd > 0 then return false end
  local info = e.type
  local want = force and true or false
  if not want then
    local tx, ty
    if info.target == "player" and player.alive then
      tx, ty = player.x, player.y
    elseif info.target == "base" or info.target == "player" then
      tx, ty = hqX, hqY
    end
    if tx then
      if tx == e.x and ((ty > e.y and e.dir == 2) or (ty < e.y and e.dir == 1)) then
        want = true
      elseif ty == e.y and ((tx > e.x and e.dir == 4) or (tx < e.x and e.dir == 3)) then
        want = true
      end
    end
    if not want then
      local nx, ny = e.x + DIR_X[e.dir], e.y + DIR_Y[e.dir]
      local ahead = inBounds(nx, ny) and map[ny][nx] or 0
      if ahead == 3 then want = true
      elseif ahead == 1 then want = math.random() < 0.055
      else want = math.random() < 0.015 end
    end
  end
  if want and countBullets("e") < 6 then
    fireBullet(e, "e")
    e.shootCd = info.shoot * modeCfg().shoot * (0.8 + math.random() * 0.4)
    return true
  end
  return false
end

local function updateEnemy(e)
  local info = e.type
  if e.invuln and e.invuln > 0 then e.invuln = e.invuln - TICK end
  if e.shootCd > 0 then e.shootCd = e.shootCd - TICK end
  if e.moveT > 0 then e.moveT = e.moveT - TICK end
  if e.moveT <= 0 then
    local levelSpeed = 1 - (level - 1) * 0.07
    e.moveT = math.max(0.07, info.move * levelSpeed * (0.85 + math.random() * 0.3) / modeCfg().speed)
    local function passable(d)
      return canTankEnter(e.x + DIR_X[d], e.y + DIR_Y[d], e)
    end
    if passable(e.dir) and math.random() > (info.target == "random" and 0.38 or 0.18) then
      e.x, e.y = e.x + DIR_X[e.dir], e.y + DIR_Y[e.dir]
    else
      local pref
      local tx, ty
      if info.target == "player" and player.alive then
        tx, ty = player.x, player.y
      elseif info.target == "base" or info.target == "player" then
        tx, ty = hqX, hqY
      end
      if tx then
        local dx, dy = tx - e.x, ty - e.y
        local opts = {}
        if math.abs(dx) >= math.abs(dy) then
          if dx > 0 then opts[#opts + 1] = 4 elseif dx < 0 then opts[#opts + 1] = 3 end
          if dy > 0 then opts[#opts + 1] = 2 elseif dy < 0 then opts[#opts + 1] = 1 end
        else
          if dy > 0 then opts[#opts + 1] = 2 elseif dy < 0 then opts[#opts + 1] = 1 end
          if dx > 0 then opts[#opts + 1] = 4 elseif dx < 0 then opts[#opts + 1] = 3 end
        end
        -- avoid picking the opposite direction unless it is the only way
        for _, d in ipairs(opts) do
          if d ~= REV[e.dir] and passable(d) then pref = d break end
        end
      end
      local dirs = { 1, 2, 3, 4 }
      for i = #dirs, 2, -1 do
        local j = math.random(i)
        dirs[i], dirs[j] = dirs[j], dirs[i]
      end
      local chosen = pref
      if not chosen then
        for _, d in ipairs(dirs) do
          if passable(d) then chosen = d break end
        end
      end
      if chosen then
        e.dir = chosen
        e.x, e.y = e.x + DIR_X[chosen], e.y + DIR_Y[chosen]
      else
        -- boxed in: turn and shoot at a brick in front to break out
        local aheadX, aheadY = e.x + DIR_X[e.dir], e.y + DIR_Y[e.dir]
        if inBounds(aheadX, aheadY) and map[aheadY][aheadX] == 1 then
          tryEnemyShoot(e, true)
        end
        e.dir = dirs[1]
        e.moveT = 0.12
      end
    end
  end
  tryEnemyShoot(e)
end

local function levelClear()
  if game.over or game.win then return end
  if level >= #LEVELS then
    game.win = true
    paused = false
    saveBest()
  else
    startLevel(level + 1)
  end
end

local function updateBonuses()
  if not bonuses then return end
  for i = #bonuses, 1, -1 do
    local bo = bonuses[i]
    bo.ttl = bo.ttl - TICK
    if bo.ttl <= 0 then
      table.remove(bonuses, i)
    elseif player.alive and player.x == bo.x and player.y == bo.y then
      applyBonus(bo.kind)
      table.remove(bonuses, i)
    end
  end
end

local function updateExplosions()
  if not explosions then return end
  for i = #explosions, 1, -1 do
    local ex = explosions[i]
    ex.t = ex.t - TICK
    if ex.t <= 0 then table.remove(explosions, i) end
  end
end

local function tick()
  updateExplosions()
  if freezeT > 0 then freezeT = freezeT - TICK end
  if player.alive then
    if player.invuln > 0 then player.invuln = player.invuln - TICK end
    if (player.shield or 0) > 0 then player.shield = player.shield - TICK end
    if player.shootCd > 0 then player.shootCd = player.shootCd - TICK end
    if player.moveCd > 0 then player.moveCd = player.moveCd - TICK end
    if player.queued and player.moveCd <= 0 then
      player.queued = false
      local nx, ny = player.x + DIR_X[player.dir], player.y + DIR_Y[player.dir]
      if canTankEnter(nx, ny, player) then
        player.x, player.y = nx, ny
        player.moveCd = PLAYER_MOVE_CD
      end
    end
  else
    if player.respawnT > 0 then
      player.respawnT = player.respawnT - TICK
      if player.respawnT <= 0 then tryRespawnPlayer() end
    end
  end
  updateBonuses()
  if game.over then return end
  updateBullets()
  if game.over then return end
  updateSpawn()
  if freezeT <= 0 then
    for i = #enemies, 1, -1 do
      local e = enemies[i]
      if e then updateEnemy(e) end
    end
  end
  if game.over then return end
  if msgT > 0 then msgT = msgT - TICK end
  if toSpawn == 0 and #enemies == 0 then levelClear() end
end

local function style(b, f)
  if mono then return 0, 0xFFFFFF end
  return b, f
end

local function setCell(x, y, txt, b, f)
  local c = disp[y][x]
  c[1], c[2], c[3] = txt, b, f
end

local function drawOverlay(lines)
  local bw = COLS * 2
  local cy = oy + math.floor(ROWS / 2) - math.floor((#lines - 1) / 2)
  for i, line in ipairs(lines) do
    local txt = cut(line, math.max(1, bw - 4))
    local pad = bw - strw(txt) - 4
    if pad < 0 then pad = 0 end
    local left = math.floor(pad / 2)
    local body = string.rep(" ", 2 + left) .. txt .. string.rep(" ", pad - left + 2)
    bg(0xFFFFFF) fg(0)
    g.set(ox + 1, cy + i - 1, cut(body, bw))
  end
  bg(0) fg(0xFFFFFF)
end

local function draw(nowT)
  bg(0) fg(0xFFFFFF)
  g.fill(1, 1, W0, H0, " ")

  -- HUD
  local enemyLeft = toSpawn + #enemies
  local dl = modeLabel()
  local hud
  if W0 >= 76 then
    hud = TR(" TANK WAR [%s]  LV %d/%d  LIVES %d  ENEMIES %d  SCORE %d  BEST %d",
      " 坦克大战 [%s]  关%d/%d  命%d  敌%d  分%d  最高%d",
      dl, level, #LEVELS, math.max(0, lives), enemyLeft, score, best)
  else
    hud = TR(" TANK LV%d/%d %s L%d E%d S%d B%d",
      " 坦克 关%d/%d %s 命%d 敌%d 分%d 高%d",
      level, #LEVELS, dl, math.max(0, lives), enemyLeft, score, best)
  end
  bg(0)
  fg(mono and 0xFFFFFF or 0xFFD166)
  g.set(ox, hudY, cut(hud, math.max(1, W0 - ox + 1)))

  -- side panel
  if panelW > 0 then
    local lines = {
      TR("== STATUS ==", "== 状态 =="),
      TR("Lv %d/%d %s", "关%d/%d %s", level, #LEVELS, dl),
      TR("Lives %d", "命 %d", math.max(0, lives)),
      TR("Enemy %d", "敌 %d", enemyLeft),
      TR("Score %d", "分 %d", score),
      TR("== LEGEND ==", "== 图例 =="),
      "@^   " .. TR("you", "玩家"),
      "s^   " .. TR("scout", "侦察"),
      "h^   " .. TR("hunter", "猎手"),
      "n^   " .. TR("sniper", "狙击"),
      "H^   " .. TR("heavy", "重装"),
      "*    " .. TR("shot", "子弹"),
      "##   " .. TR("brick", "砖墙"),
      "[]   " .. TR("steel", "钢墙"),
      "~~   " .. TR("water", "水"),
      "HQ   " .. TR("base", "基地"),
      "()   " .. TR(BONUS_LABEL.shield[1], BONUS_LABEL.shield[2]),
      "++   " .. TR(BONUS_LABEL.life[1], BONUS_LABEL.life[2]),
      "!!   " .. TR(BONUS_LABEL.bomb[1], BONUS_LABEL.bomb[2]),
      "ZZ   " .. TR(BONUS_LABEL.freeze[1], BONUS_LABEL.freeze[2]),
      "WW   " .. TR(BONUS_LABEL.repair[1], BONUS_LABEL.repair[2]),
      "^^   " .. TR(BONUS_LABEL.power[1], BONUS_LABEL.power[2]),
    }
    bg(0) fg(mono and 0xFFFFFF or 0x9CDCFE)
    for i = 1, #lines do
      local y = boardTop + i - 1
      if y <= msgY then g.set(panelX, y, cut(lines[i], panelW)) end
    end
  end

  -- borders
  local lineColor = mono and 0xFFFFFF or 0x5C9CFF
  bg(0) fg(lineColor)
  local hline = "+" .. string.rep("-", COLS * 2) .. "+"
  g.set(ox, boardTop, hline)
  g.set(ox, oy + ROWS, hline)
  for y = oy, oy + ROWS - 1 do
    g.set(ox, y, "|")
    g.set(ox + COLS * 2 + 1, y, "|")
  end

  -- terrain
  for y = 1, ROWS do
    for x = 1, COLS do
      local c = map[y][x]
      local txt, b, f
      if c == 1 then
        txt = ((bhp[y][x] or 1) <= 1) and "#." or "##"
        b, f = style(0x7A3B1E, 0xF2C18B)
      elseif c == 2 then
        txt = "[]"
        b, f = style(0x6E7781, 0xF0F4F8)
      elseif c == 3 then
        txt = "HQ"
        b, f = style(0xC9A227, 0x1B1400)
      elseif c == 4 then
        txt = "~~"
        b, f = style(0x1B4F72, 0x85C1E9)
      else
        txt = "  "
        b, f = style(0x0E1620, 0x0E1620)
      end
      setCell(x, y, txt, b, f)
    end
  end

  -- player (shows S prefix while shielded; blinks while respawn-invulnerable)
  if player.alive and not (player.invuln > 0 and math.floor(nowT * 12) % 2 == 0) then
    local b, f = style(0x2ECC71, 0x06130B)
    local tag = ((player.shield or 0) > 0) and "S" or "@"
    setCell(player.x, player.y, tag .. DIR_CH[player.dir], b, f)
  end

  -- enemies (blink briefly right after spawning)
  for _, e in ipairs(enemies) do
    if not ((e.invuln or 0) > 0 and math.floor(nowT * 14) % 2 == 0) then
      local b, f = style(e.type.col[1], e.type.col[2])
      setCell(e.x, e.y, e.type.tag .. DIR_CH[e.dir], b, f)
    end
  end

  -- bonus pickups (inverse/gold tiles so they stand out)
  for _, bo in ipairs(bonuses or {}) do
    if bo.ttl > 0 and inBounds(bo.x, bo.y) then
      local bb, bf
      if mono then bb, bf = 0xFFFFFF, 0 else bb, bf = 0xFFD166, 0x1A1406 end
      setCell(bo.x, bo.y, BONUS_GLYPH[bo.kind] or "??", bb, bf)
    end
  end

  -- bullets
  for _, b in ipairs(bullets) do
    if inBounds(b.x, b.y) then
      local bb, bf
      if b.owner == "p" then
        bb, bf = style(0x0E1620, 0x7FE7C4)
      else
        bb, bf = style(0x0E1620, 0xFF6B6B)
      end
      setCell(b.x, b.y, " *", bb, bf)
    end
  end

  -- explosions
  for _, ex in ipairs(explosions or {}) do
    if inBounds(ex.x, ex.y) then
      local bb, bf
      if mono then bb, bf = 0xFFFFFF, 0 else bb, bf = 0xFF8C42, 0x1A0E03 end
      local glyph = ex.t > 0.13 and "**" or "()"
      setCell(ex.x, ex.y, glyph, bb, bf)
    end
  end

  -- render board cells
  for y = 1, ROWS do
    local sy = oy + y - 1
    for x = 1, COLS do
      local c = disp[y][x]
      bg(c[2]) fg(c[3])
      g.set(ox + 1 + (x - 1) * 2, sy, c[1])
    end
  end
  bg(0) fg(0xFFFFFF)

  -- message line
  local function statusText()
    local parts = {}
    if player and player.alive then
      if (player.shield or 0) > 0 then
        parts[#parts + 1] = TR("Shield %ds", "护盾 %ds", math.ceil(player.shield))
      end
      if (player.power or 0) > 0 then
        parts[#parts + 1] = TR("Power Lv%d", "火力 Lv%d", player.power)
      end
    end
    if freezeT > 0 then
      parts[#parts + 1] = TR("Freeze %ds", "冰冻 %ds", math.ceil(freezeT))
    end
    if #parts > 0 then return table.concat(parts, "  ") end
    return nil
  end
  local msgText = (msgT > 0 and msg ~= "") and msg or statusText()
    or TR("Destroy all enemy tanks and protect HQ!", "消灭所有敌方坦克并保护基地!")
  bg(0) fg(mono and 0xFFFFFF or 0xE6EDF3)
  g.set(ox, msgY, cut(msgText, math.max(1, W0 - ox + 1)))

  -- hints
  local hintFg = mono and 0xFFFFFF or 0x9CA3AF
  bg(0) fg(hintFg)
  if hintY2 then
    g.set(ox, hintY1, cut(TR("Arrows/WASD move   Space/J fire   P pause   R restart   Q quit",
      "方向键/WASD 移动   空格/J 开火   P 暂停   R 重开   Q 退出"), math.max(1, W0 - ox + 1)))
    g.set(ox, hintY2, cut(TR("Destroy all enemy tanks; protect HQ (HQ).",
      "消灭所有敌方坦克; 保护基地 (HQ)。"), math.max(1, W0 - ox + 1)))
  else
    g.set(ox, hintY1, cut(TR("Arrows/WASD move  Space/J fire  P pause  R restart  Q quit",
      "方向/WASD 移动 空格/J 开火 P 暂停 R 重开 Q 退出"), math.max(1, W0 - ox + 1)))
  end

  -- overlays
  if game.over then
    drawOverlay({
      TR(" GAME OVER ", "  游戏结束 "),
      game.reason,
      TR("R restart  M menu  Q quit", "R 重开  M 菜单  Q 退出"),
    })
  elseif game.win then
    drawOverlay({
      TR(" VICTORY! ", "  胜利! "),
      TR("All 3 levels cleared!", "已通关全部 3 关!"),
      TR("R restart  M menu  Q quit", "R 重开  M 菜单  Q 退出"),
    })
  elseif paused then
    drawOverlay({
      TR("  PAUSED  ", "  已暂停  "),
      TR("P resume  R restart  M menu  Q quit", "P 继续  R 重开  M 菜单  Q 退出"),
    })
  end
  bg(0) fg(0xFFFFFF)
  g.flush()
end

local function tryPlayerMove()
  if not player.alive then return false end
  local nx, ny = player.x + DIR_X[player.dir], player.y + DIR_Y[player.dir]
  if canTankEnter(nx, ny, player) then
    player.x, player.y = nx, ny
    return true
  end
  return false
end

local function tryPlayerShoot()
  if not player.alive or player.shootCd > 0 then return end
  if countBullets("p") >= 2 then return end
  fireBullet(player, "p")
  player.shootCd = math.max(0.16, PLAYER_SHOOT_CD - (player.power or 0) * 0.04)
end

local function handleKey(c, k)
  local ch = chof(c)
  if k == 1 or c == 1 or c == 27 or ch == "q" then
    running = false
    return
  end
  if ch == "r" then
    startGame()
    draw(now())
    return
  end
  if ch == "m" and (paused or game.over or game.win) then
    running = false
    toMenu = true
    return
  end
  if ch == "p" then
    if not game.over and not game.win then
      paused = not paused
      draw(now())
    end
    return
  end
  if paused or game.over or game.win then return end

  local dir
  if k == 200 or c == 200 or ch == "w" then dir = 1
  elseif k == 208 or c == 208 or ch == "s" then dir = 2
  elseif k == 203 or c == 203 or ch == "a" then dir = 3
  elseif k == 205 or c == 205 or ch == "d" then dir = 4
  end
  if dir then
    if player.alive then
      player.dir = dir
      if player.moveCd <= 0 then
        if tryPlayerMove() then player.moveCd = PLAYER_MOVE_CD end
      else
        player.queued = true
      end
    end
  elseif ch == " " or c == 32 or k == 57 or ch == "j" then
    tryPlayerShoot()
  end
end

local function drawMenu(sel)
  local bgc = mono and 0 or 0x0B1220
  local function mc(c) if mono then return 0xFFFFFF end return c end
  bg(bgc) fg(mc(0xFFFFFF))
  g.fill(1, 1, W0, H0, " ")
  local top = math.max(1, math.floor((H0 - 16) / 2) + 1)
  local title = TR(" TANK WAR ", " 像素坦克大战 ")
  local tb = mono and 0xFFFFFF or 0xFFD166
  local tf = mono and 0 or 0x0B1220
  local tx = math.max(1, math.floor((W0 - strw(title)) / 2) + 1)
  bg(tb) fg(tf)
  g.set(tx, top, title)
  bg(bgc)
  fg(mc(0x9CDCFE))
  local sub = TR("Choose a game mode - each mode has its own difficulty",
    "选择游戏模式 - 每个模式都有不同的难度")
  g.set(math.max(1, math.floor((W0 - strw(sub)) / 2) + 1), top + 1, cut(sub, W0))
  for i, key in ipairs(MODE_ORDER) do
    local m = MODES[key]
    local name = LANG == "zh" and m.zh or m.en
    local line = TR("%d. %-8s %d lives  AI %d/%d/%d  Speed x%.2f  Active %d",
      "%d. %-4s  %d 条命  敌人 %d/%d/%d  速度 x%.2f  同屏 %d",
      i, name, m.lives, m.totals[1], m.totals[2], m.totals[3], m.speed, m.maxActive)
    local y = top + 3 + (i - 1)
    local txt = cut("  " .. (i == sel and "> " or "  ") .. line, W0 - 1)
    if i == sel then
      local hb = mono and 0xFFFFFF or 0xFFD166
      local hf = mono and 0 or 0x0B1220
      bg(hb) fg(hf)
      g.set(1, y, cut(txt .. string.rep(" ", W0), W0))
      bg(bgc)
    else
      fg(mc(0xE6EDF3))
      g.set(1, y, txt)
    end
  end
  local sm = MODES[MODE_ORDER[sel]]
  fg(mc(0x9CDCFE))
  g.set(2, top + 8, cut("  " .. TR(sm.descEn, sm.descZh), W0 - 1))
  fg(mc(0xFFD166))
  g.set(2, top + 9, cut(TR("BEST SCORE: %d", "最高分: %d", best or 0), W0 - 2))
  fg(mc(0x9CA3AF))
  local ffText = friendlyFire and TR("ON", "开启") or TR("OFF", "关闭")
  local info = {
    TR("Settings (O): friendly fire on own HQ is %s", "设置 (O): 自家基地友伤 %s", ffText),
    TR("Controls: arrows/WASD move, space/J fire, P pause, R restart, Q quit",
      "操作: 方向键/WASD 移动, 空格/J 开火, P 暂停, R 重开, Q 退出"),
    TR("Tanks: @ you (S shield), s scout, h hunter, n sniper, H heavy",
      "坦克: @ 玩家(S 护盾), s 侦察, h 猎手, n 狙击, H 重装"),
    TR("Terrain: ## brick, [] steel, ~~ water, HQ base",
      "地形: ## 砖墙, [] 钢墙, ~~ 水域, HQ 基地"),
    TR("Pickups: () shield, ++ life, !! bomb, ZZ freeze, WW repair, ^^ power",
      "道具: () 护盾, ++ 生命, !! 炸弹, ZZ 冰冻, WW 修墙, ^^ 火力"),
  }
  local infoStart = math.max(top + 11, H0 - 8)
  for i, l in ipairs(info) do
    local y = infoStart + i - 1
    if y <= H0 - 2 then g.set(2, y, cut(l, W0 - 2)) end
  end
  fg(mc(0xFFFFFF))
  local hint = TR("Up/Down select   Enter/Space/1-5 start   O settings   Q quit",
    "上下选择   回车/空格/1-5 开始   O 设置   Q 退出")
  if not mono then bg(0x1F2937) else bg(0) end
  local hx = math.max(1, math.floor((W0 - strw(hint)) / 2) + 1)
  g.set(1, H0, cut(string.rep(" ", hx - 1) .. hint, W0))
  bg(bgc) fg(0xFFFFFF)
  g.flush()
end

local function drawSettings()
  local bgc = mono and 0 or 0x0B1220
  local function mc(c) if mono then return 0xFFFFFF end return c end
  bg(bgc) fg(mc(0xFFFFFF))
  g.fill(1, 1, W0, H0, " ")
  local top = math.max(1, math.floor((H0 - 12) / 2) + 1)
  local title = TR(" SETTINGS ", " 设置 ")
  local tb = mono and 0xFFFFFF or 0xFFD166
  local tf = mono and 0 or 0x0B1220
  local tx = math.max(1, math.floor((W0 - strw(title)) / 2) + 1)
  bg(tb) fg(tf)
  g.set(tx, top, title)
  bg(bgc) fg(mc(0x9CDCFE))
  local sub = TR("Tank War options (saved to /tankwar.cfg)", "坦克大战选项 (保存到 /tankwar.cfg)")
  g.set(math.max(1, math.floor((W0 - strw(sub)) / 2) + 1), top + 1, cut(sub, W0))
  local label = TR("Friendly fire on own HQ", "自家基地友伤")
  local state = friendlyFire and TR("ON", "开启") or TR("OFF", "关闭")
  local row = TR("%s:  < %s >", "%s:  < %s >", label, state)
  local ry = top + 4
  local hb = mono and 0xFFFFFF or 0xFFD166
  local hf = mono and 0 or 0x0B1220
  local pad = math.max(0, math.floor((W0 - strw(row)) / 2))
  bg(hb) fg(hf)
  g.set(1, ry, cut(string.rep(" ", pad) .. row .. string.rep(" ", W0), W0))
  bg(bgc) fg(mc(0xE6EDF3))
  local lines = {
    TR("OFF (default): your bullets cannot destroy your own HQ.",
      "关闭 (默认): 你的子弹不会摧毁自家基地。"),
    TR("ON: your own bullets can destroy your HQ by mistake.",
      "开启: 你的子弹可能误伤并摧毁自家基地。"),
  }
  for i, l in ipairs(lines) do
    local y = ry + 2 + (i - 1)
    if y < H0 then
      local px = math.max(1, math.floor((W0 - strw(l)) / 2) + 1)
      g.set(px, y, cut(l, W0))
    end
  end
  fg(mc(0xFFFFFF))
  local hint = TR("Left/Right/Enter/Space toggle   O/Esc back", "左右/回车/空格 切换   O/Esc 返回")
  if not mono then bg(0x1F2937) else bg(0) end
  local hx = math.max(1, math.floor((W0 - strw(hint)) / 2) + 1)
  g.set(1, H0, cut(string.rep(" ", hx - 1) .. hint, W0))
  bg(bgc) fg(0xFFFFFF)
  g.flush()
end

local function showSettings()
  while true do
    drawSettings()
    local c, k = pk(0.1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "o" or ch == "q" then return end
      if ch == "a" or k == 203 or c == 203 or ch == "d" or k == 205 or c == 205
        or ch == " " or c == 32 or k == 57 or k == 28 or k == 156 or c == 13 or c == 28 then
        friendlyFire = not friendlyFire
        saveCfg()
      end
    end
  end
end

local function showMenu()
  local sel = 1
  for i, key in ipairs(MODE_ORDER) do
    if key == mode then sel = i end
  end
  while true do
    drawMenu(sel)
    local c, k = pk(0.1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then return nil end
      if ch == "o" then
        showSettings()
      elseif k == 200 or c == 200 or ch == "w" then
        sel = sel > 1 and sel - 1 or #MODE_ORDER
      elseif k == 208 or c == 208 or ch == "s" then
        sel = sel < #MODE_ORDER and sel + 1 or 1
      elseif k == 203 or c == 203 or ch == "a" then
        sel = sel > 1 and sel - 1 or #MODE_ORDER
      elseif k == 205 or c == 205 or ch == "d" then
        sel = sel < #MODE_ORDER and sel + 1 or 1
      elseif ch == "1" then return MODE_ORDER[1]
      elseif ch == "2" then return MODE_ORDER[2]
      elseif ch == "3" then return MODE_ORDER[3]
      elseif ch == "4" then return MODE_ORDER[4]
      elseif ch == "5" then return MODE_ORDER[5]
      elseif k == 28 or k == 156 or c == 13 or c == 28 or c == 32 or k == 57 or ch == " " then
        return MODE_ORDER[sel]
      end
    end
  end
end

D.tankwar = function()
  if not layout() then
    W(TR("screen too small (need 40x14)\n", "屏幕太小 (需要 40x14)\n"))
    return
  end
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  loadBest()
  loadCfg()
  while true do
    local chosen = showMenu()
    if not chosen then break end
    mode = chosen
    saveCfg()
    startGame()
    draw(now())
    running = true
    toMenu = false
    local nextTick = now()
    while running do
      if paused or game.over or game.win then
        local c, k = pk(0.1)
        if c or k then handleKey(c, k) end
      else
        local t = now()
        if t >= nextTick then
          tick()
          draw(t)
          nextTick = t + TICK
        end
        local wt = nextTick - now()
        if wt < 0 then wt = 0 end
        local c, k = pk(wt)
        if c or k then handleKey(c, k) end
      end
    end
    saveBest()
    if not toMenu then break end
  end
  bg(0) fg(0xFFFFFF)
  clr()
  W(TR("tankwar: closed", "tankwar: 已关闭") .. TR("  level ", "  关卡 ") .. tostring(level or 1) ..
    TR("  score ", "  分数 ") .. tostring(score or 0) .. TR("  best ", "  最高 ") .. tostring(best or 0) .. "\n")
end
