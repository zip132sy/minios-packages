-- guess 1.1 - guess a number from 1 to 100 (adds: guess)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
D.guess = function(a)
  local target = math.random(1, 100)
  local tries = 0
  W(TR("guess a number 1-100 (q quits)\n", "猜一个 1-100 的数字 (q 退出)\n"))
  while true do
    W("[" .. tries .. TR("] guess: ", "] 猜: "))
    local s = I() or ""
    s = s:match("^%s*(.-)%s*$")
    if s == "q" or s == "quit" then
      W(TR("quit, the number was ", "退出，答案是 ") .. target .. "\n")
      break
    end
    local n = tonumber(s)
    if not n then
      W(TR("not a number\n", "不是数字\n"))
    else
      tries = tries + 1
      if n < target then
        W(n .. TR(" is low\n", " 太小了\n"))
      elseif n > target then
        W(n .. TR(" is high\n", " 太大了\n"))
      else
        W(TR("right! ", "猜对了！") .. target .. TR(" in ", "，共 ") .. tries .. TR(" tries\n", " 次\n"))
        break
      end
    end
  end
end
