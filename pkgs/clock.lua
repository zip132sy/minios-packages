-- clock 1.1 - live clock until a key is pressed (adds: clock)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
D.clock = function()
  while true do
    local d
    if os.date then
      local ok, s = pcall(os.date, "%Y-%m-%d %H:%M:%S")
      if ok then d = s end
    end
    if not d then
      d = TR("uptime %ds", "已运行 %d 秒", math.floor(computer.uptime()))
    end
    L()
    W(d .. "\n")
    local ev = computer.pullSignal(1)
    if ev == "key_down" then break end
  end
end
