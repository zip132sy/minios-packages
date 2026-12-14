-- clock 1.0 - live clock until a key is pressed (adds: clock)
D.clock = function()
  while true do
    local d
    if os.date then
      local ok, s = pcall(os.date, "%Y-%m-%d %H:%M:%S")
      if ok then d = s end
    end
    if not d then
      d = "uptime " .. math.floor(computer.uptime()) .. "s"
    end
    L()
    W(d .. "\n")
    local ev = computer.pullSignal(1)
    if ev == "key_down" then break end
  end
end
