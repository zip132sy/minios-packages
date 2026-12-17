-- timer 1.2 - countdown timer (adds: timer)
-- Usage: timer <seconds|mm:ss|hh:mm:ss>
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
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
    W(TR("timer <seconds|mm:ss|hh:mm:ss>\n", "timer <秒|mm:ss|hh:mm:ss>\n"))
    return
  end
  local remain = total
  local running, done = true, false
  local last = computer.uptime()
  local shown = math.ceil(remain)

  local screen = UI.screen()
  local function draw()
    local out = {}
    out[#out + 1] = ""
    out[#out + 1] = ""
    out[#out + 1] = "   " .. fmt(remain)
    out[#out + 1] = ""
    if done then out[#out + 1] = TR("   time's up!", "   时间到!")
    elseif running then out[#out + 1] = TR("   running", "   运行中")
    else out[#out + 1] = TR("   paused", "   已暂停") end
    out[#out + 1] = ""
    out[#out + 1] = TR("   s/space pause-resume   r reset   q quit", "   s/空格 暂停-继续   r 重置   q 退出")
    screen(out)
  end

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
  W(TR("timer: closed\n", "计时器: 已关闭\n"))
end
