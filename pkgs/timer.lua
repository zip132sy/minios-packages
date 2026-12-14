-- timer 1.0 - countdown timer (adds: timer)
-- Usage: timer <seconds|mm:ss|hh:mm:ss>
local function clr()
  if UI and UI.clear then UI.clear() else L() end
end

local function parse(a)
  local s = (a or ""):match("^%s*(%S+)")
  if not s then return nil end
  local h, m, sec = s:match("^(%d+):(%d+):(%d+)$")
  if h then return tonumber(h) * 3600 + tonumber(m) * 60 + tonumber(sec) end
  m, sec = s:match("^(%d+):(%d+)$")
  if m then return tonumber(m) * 60 + tonumber(sec) end
  sec = s:match("^(%d+)$")
  if sec then return tonumber(sec) end
  local n, u = s:match("^(%d+)([smh])$")
  if n then
    u = u:lower()
    return tonumber(n) * (u == "h" and 3600 or u == "m" and 60 or 1)
  end
end

local function fmt(sec)
  sec = math.max(0, math.ceil(sec))
  local h = math.floor(sec / 3600)
  local m = math.floor(sec / 60) % 60
  local s = sec % 60
  if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
  return string.format("%02d:%02d", m, s)
end

D.timer = function(a)
  local total = parse(a)
  if not total or total <= 0 then
    W("timer <seconds|mm:ss|hh:mm:ss>\n")
    return
  end
  local remain = total
  local running, done = true, false
  local last = computer.uptime()
  local shown = math.ceil(remain)

  local function draw()
    clr()
    W("\n\n   " .. fmt(remain) .. "\n\n")
    if done then W("   time's up!\n")
    elseif running then W("   running\n")
    else W("   paused\n") end
    W("\n   s/space pause-resume   r reset   q quit\n")
  end

  clr()
  draw()
  while true do
    local ev, _, c, k = computer.pullSignal(running and 0.2 or nil)
    if ev == "key_down" then
      local ch = c and c >= 32 and c < 127 and string.char(c):lower() or ""
      if k == 1 or c == 1 or c == 27 or ch == "q" then
        break
      elseif ch == "s" or c == 32 then
        if not done then
          local now = computer.uptime()
          if running then
            remain = remain - (now - last)
            last = now
            running = false
          else
            last = now
            running = true
          end
          shown = math.ceil(remain)
          draw()
        end
      elseif ch == "r" then
        remain, done, running = total, false, true
        last = computer.uptime()
        shown = math.ceil(remain)
        draw()
      end
    elseif running and not done then
      local now = computer.uptime()
      remain = remain - (now - last)
      last = now
      if remain <= 0 then
        remain, done, running = 0, true, false
        pcall(computer.beep, 880, .5)
        draw()
      elseif math.ceil(remain) ~= shown then
        shown = math.ceil(remain)
        draw()
      end
    end
  end
  clr()
  W("timer: closed\n")
end
