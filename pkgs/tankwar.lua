-- tankwar 1.1 - pixel tank battle game: player vs several AI tanks, brick walls, steel walls and HQ (adds: tankwar; deps: ui)
-- Controls: arrows/WASD move, space or j fire, p pause, r restart, q quit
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

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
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
  heavy = { tag = "H", move = 0.30, shoot = 1.45, hp = 2, score = 300, target = "base",
    col = { 0x9B59B6, 0xFFFFFF } },
}
local LEVELS = {
  { total = 6, maxActive = 3, spawnEvery = 2.2 },
  { total = 8, maxActive = 3, spawnEvery = 1.9 },
  { total = 10, maxActive = 3, spawnEvery = 1.6 },
}

-- layout
local COLS, ROWS, ox, oy, boardW, boardTop, msgY, hintY1, hintY2, panelX, panelW, hudY

-- game state
local map, bhp, hqX, hqY, spawnX, spawnY, spawnPoints
local player, enemies, bullets
local level, score, lives, toSpawn, spawnTimer, msg, msgT
local paused, running
local game = { over = false, win = false, reason = "" }
local disp
local fakeT = 0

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
  local function putBrick(x, y, hp)
    if inBounds(x, y) then
      map[y][x] = 1
      bhp[y][x] = hp or 2
    end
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
        for yy = by, math.min(ROWS - 1, by + h - 1) do
          for xx = bx, math.min(COLS - 1, bx + w - 1) do
            if not (reserved[yy] and reserved[yy][xx]) then putBrick(xx, yy, 2) end
          end
        end
        if math.random() < 0.14 + (lv - 1) * 0.04 then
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

  -- HQ base and brick wall around it (reinforced: 3 hits)
  map[hqY][hqX] = 3
  for _, d in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { -1, -1 }, { 1, -1 } }) do
    putBrick(hqX + d[1], hqY + d[2], 3)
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
  bullets[#bullets + 1] = { x = tank.x, y = tank.y, dir = tank.dir, owner = owner }
end

local function gameOver(reason)
  if game.over or game.win then return end
  game.over = true
  game.reason = reason
  paused = false
end

local function startLevel(lv)
  level = lv
  genMap(lv)
  enemies = {}
  bullets = {}
  toSpawn = LEVELS[lv].total
  spawnTimer = 0.35
  player = {
    x = spawnX, y = spawnY, dir = 1, alive = true,
    invuln = 1.4, moveCd = 0, shootCd = 0, queued = false, respawnT = 0,
  }
  setMsg(TR("Level %d - clear all enemy tanks!", "第 %d 关 - 消灭所有敌人!", lv))
end

local function startGame()
  score, lives = 0, 3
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
  if not player.alive or player.invuln > 0 then return end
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

local function damageEnemy(e)
  e.hp = e.hp - 1
  if e.hp <= 0 then
    removeEnemy(e)
    score = score + e.type.score
    setMsg(TR("Enemy destroyed! +%d", "击毁敌方坦克! +%d", e.type.score))
  else
    setMsg(TR("Heavy tank armor hit!", "重装坦克装甲受损!"))
  end
end

local function updateBullets()
  local dead = {}
  for i = 1, #bullets do
    local b = bullets[i]
    local nx, ny = b.x + DIR_X[b.dir], b.y + DIR_Y[b.dir]
    b.x, b.y = nx, ny
    local gone = false
    if not inBounds(nx, ny) then
      gone = true
    else
      local cell = map[ny][nx]
      if cell == 1 then
        bhp[ny][nx] = (bhp[ny][nx] or 1) - 1
        if bhp[ny][nx] <= 0 then
          map[ny][nx] = 0
          bhp[ny][nx] = 0
        end
        gone = true
      elseif cell == 2 then
        gone = true
      elseif cell == 3 then
        gone = true
        gameOver(TR("HQ destroyed!", "基地被摧毁!"))
      elseif b.owner == "p" then
        local e = enemyAt(nx, ny)
        if e then
          damageEnemy(e)
          gone = true
        end
      else
        if player.alive and player.x == nx and player.y == ny then
          gone = true
          hitPlayer()
        end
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
    if r < 0.50 then return "scout" elseif r < 0.85 then return "hunter" else return "heavy" end
  elseif lv == 2 then
    if r < 0.35 then return "scout" elseif r < 0.75 then return "hunter" else return "heavy" end
  end
  if r < 0.25 then return "scout" elseif r < 0.60 then return "hunter" else return "heavy" end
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
        hp = info.hp, maxhp = info.hp,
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
  if #enemies >= cfg.maxActive then return end
  spawnTimer = spawnTimer - TICK
  if spawnTimer > 0 then return end
  if trySpawnEnemy() then
    toSpawn = toSpawn - 1
    spawnTimer = cfg.spawnEvery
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
    e.shootCd = info.shoot * (0.8 + math.random() * 0.4)
    return true
  end
  return false
end

local function updateEnemy(e)
  local info = e.type
  if e.shootCd > 0 then e.shootCd = e.shootCd - TICK end
  if e.moveT > 0 then e.moveT = e.moveT - TICK end
  if e.moveT <= 0 then
    local levelSpeed = 1 - (level - 1) * 0.07
    e.moveT = math.max(0.08, info.move * levelSpeed * (0.85 + math.random() * 0.3))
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
  else
    startLevel(level + 1)
  end
end

local function tick()
  if player.alive then
    if player.invuln > 0 then player.invuln = player.invuln - TICK end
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
  updateBullets()
  if game.over then return end
  updateSpawn()
  for i = #enemies, 1, -1 do
    local e = enemies[i]
    if e then updateEnemy(e) end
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
  local hud
  if W0 >= 76 then
    hud = TR(" TANK WAR   LV %d/%d   LIVES %d   ENEMIES %d   SCORE %d",
      " 坦克大战   关卡 %d/%d   生命 %d   敌人 %d   分数 %d",
      level, #LEVELS, math.max(0, lives), enemyLeft, score)
  else
    hud = TR(" TANK LV%d/%d LIVES%d ENEMY%d SCORE%d",
      " 坦克 关%d/%d 命%d 敌%d 分%d",
      level, #LEVELS, math.max(0, lives), enemyLeft, score)
  end
  bg(0)
  fg(mono and 0xFFFFFF or 0xFFD166)
  g.set(ox, hudY, cut(hud, math.max(1, W0 - ox + 1)))

  -- side panel
  if panelW > 0 then
    local lines = {
      TR("== STATUS ==", "== 状态 =="),
      TR("Level  %d/%d", "关卡  %d/%d", level, #LEVELS),
      TR("Lives  %d", "生命  %d", math.max(0, lives)),
      TR("Enemy  %d", "敌人  %d", enemyLeft),
      TR("Score  %d", "分数  %d", score),
      "",
      TR("== LEGEND ==", "== 图例 =="),
      "@^   " .. TR("you", "玩家"),
      "s^   " .. TR("scout", "侦察"),
      "h^   " .. TR("hunter", "猎手"),
      "H^   " .. TR("heavy", "重装"),
      "*    " .. TR("shot", "子弹"),
      "##   " .. TR("brick", "砖墙"),
      "[]   " .. TR("steel", "钢墙"),
      "HQ   " .. TR("base", "基地"),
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
      else
        txt = "  "
        b, f = style(0x0E1620, 0x0E1620)
      end
      setCell(x, y, txt, b, f)
    end
  end

  -- player
  if player.alive and not (player.invuln > 0 and math.floor(nowT * 12) % 2 == 0) then
    local b, f = style(0x2ECC71, 0x06130B)
    setCell(player.x, player.y, "@" .. DIR_CH[player.dir], b, f)
  end

  -- enemies
  for _, e in ipairs(enemies) do
    local b, f = style(e.type.col[1], e.type.col[2])
    setCell(e.x, e.y, e.type.tag .. DIR_CH[e.dir], b, f)
  end

  -- bullets
  for _, b in ipairs(bullets) do
    if inBounds(b.x, b.y) then
      local bb, bf = style(0x0E1620, 0xFFD166)
      setCell(b.x, b.y, " *", bb, bf)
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
  local msgText
  if msgT > 0 and msg ~= "" then
    msgText = msg
  else
    msgText = TR("Destroy all enemy tanks and protect HQ!", "消灭所有敌方坦克并保护基地!")
  end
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
      TR("R restart   Q quit", "R 重开   Q 退出"),
    })
  elseif game.win then
    drawOverlay({
      TR(" VICTORY! ", "  胜利! "),
      TR("All 3 levels cleared!", "已通关全部 3 关!"),
      TR("R restart   Q quit", "R 重开   Q 退出"),
    })
  elseif paused then
    drawOverlay({
      TR("  PAUSED  ", "  已暂停  "),
      TR("P resume   R restart   Q quit", "P 继续   R 重开   Q 退出"),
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
  player.shootCd = PLAYER_SHOOT_CD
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

D.tankwar = function()
  if not layout() then
    W(TR("screen too small (need 40x14)\n", "屏幕太小 (需要 40x14)\n"))
    return
  end
  g = UI.canvas()
  mono = (UI and UI.mono and UI.mono()) or false
  startGame()
  draw(now())
  running = true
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
  bg(0) fg(0xFFFFFF)
  clr()
  W(TR("tankwar: closed", "tankwar: 已关闭") .. TR("  level ", "  关卡 ") .. tostring(level or 1) ..
    TR("  score ", "  分数 ") .. tostring(score or 0) .. "\n")
end
