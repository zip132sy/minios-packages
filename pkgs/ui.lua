-- ui 1.1 - small screen helpers for MiniOS apps (global UI)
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

function UI.line(c)
  W(string.rep(c or "-", UI.width()) .. "\n")
end

function UI.ask(prompt)
  W(prompt or "> ")
  return I()
end

function UI.clear()
  L()
end

function UI.pause(msg)
  W(msg or TR("press a key", "按任意键"))
  while true do
    local ev = computer.pullSignal()
    if ev == "key_down" then break end
  end
end
