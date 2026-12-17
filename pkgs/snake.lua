-- snake 1.3 - small snake game, arrow keys move, q quits (adds: snake; deps: ui)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

D.snake = function()
  local realG = fd("gpu")
  if not realG then return end
  local w, h = realG.getResolution()
  local g = UI.canvas()
  local bw = math.min(w - 4, 40)
  local bh = math.min(h - 5, 16)
  if bw < 8 or bh < 6 then W(TR("scr small\n", "屏幕太小\n"))return end
  local ox = math.floor((w - bw) / 2) + 1
  local oy = math.floor((h - bh) / 2) + 1

  local function now()
    if computer.uptime then return computer.uptime() end
    return os.clock and os.clock() or 0
  end

  local function border()
    for x = 0, bw + 1 do
      g.set(ox - 1 + x, oy - 1, "-")
      g.set(ox - 1 + x, oy + bh, "-")
    end
    for y = 0, bh + 1 do
      g.set(ox - 1, oy - 1 + y, "|")
      g.set(ox + bw, oy - 1 + y, "|")
    end
  end

  border()

  local body = { { x = 4, y = 4 } }
  local dx, dy = 1, 0
  local fx, fy = 8, 4
  local score = 0

  local function newfood()
    for _ = 1, 200 do
      local x = math.random(1, bw)
      local y = math.random(1, bh)
      local free = true
      for _, p in ipairs(body) do
        if p.x == x and p.y == y then free = false break end
      end
      if free then fx, fy = x, y return end
    end
  end

  local function draw()
    g.fill(ox, oy, bw, bh, " ")
    g.set(ox + fx - 1, oy + fy - 1, "*")
    for i = 1, #body do
      local p = body[i]
      g.set(ox + p.x - 1, oy + p.y - 1, i == 1 and "@" or "o")
    end
    local sy = math.min(h, oy + bh + 1)
    g.set(1, sy, TR("snake: arrows move, q quits   score ", "贪吃蛇: 方向键移动, q 退出   得分 ") .. score .. "   ")
    g.flush()
  end

  -- Fixed-step loop: key events (key_up, auto-repeat, ...) never shorten the
  -- move interval, only the timer advanced by computer.uptime() moves the snake.
  local TICK = 0.18
  local nextMove = now() + TICK
  draw()
  while true do
    local wait = nextMove - now()
    if wait > 0 then
      local ev, _, c, k = computer.pullSignal(wait)
      if ev == "key_down" then
        if c == 113 or c == 3 or c == 27 or k == 1 then break end
        if k == 200 or c == 200 then
          if dy ~= 1 then dx, dy = 0, -1 end
        elseif k == 208 or c == 208 then
          if dy ~= -1 then dx, dy = 0, 1 end
        elseif k == 203 or c == 203 then
          if dx ~= 1 then dx, dy = -1, 0 end
        elseif k == 205 or c == 205 then
          if dx ~= -1 then dx, dy = 1, 0 end
        end
      end
    end
    local t = now()
    if t >= nextMove then
      nextMove = t + TICK
      local hx, hy = body[1].x + dx, body[1].y + dy
      if hx < 1 or hy < 1 or hx > bw or hy > bh then break end
      local hit = false
      for i = 1, #body - 1 do
        if body[i].x == hx and body[i].y == hy then hit = true break end
      end
      if hit then break end
      table.insert(body, 1, { x = hx, y = hy })
      if hx == fx and hy == fy then
        score = score + 1
        newfood()
      else
        table.remove(body)
      end
      draw()
    end
  end
  if UI and UI.clear then UI.clear() end
  W(TR("score ", "得分 ") .. score .. "\n")
end
