-- ui 1.0 - small screen helpers for MiniOS apps (global UI)
UI = {}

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
  W(msg or "press a key")
  while true do
    local ev = computer.pullSignal()
    if ev == "key_down" then break end
  end
end
