-- guess 1.0 - guess a number from 1 to 100 (adds: guess)
D.guess = function(a)
  local target = math.random(1, 100)
  local tries = 0
  W("guess a number 1-100 (q quits)\n")
  while true do
    W("[" .. tries .. "] guess: ")
    local s = I() or ""
    s = s:match("^%s*(.-)%s*$")
    if s == "q" or s == "quit" then
      W("quit, the number was " .. target .. "\n")
      break
    end
    local n = tonumber(s)
    if not n then
      W("not a number\n")
    else
      tries = tries + 1
      if n < target then
        W(n .. " is low\n")
      elseif n > target then
        W(n .. " is high\n")
      else
        W("right! " .. target .. " in " .. tries .. " tries\n")
        break
      end
    end
  end
end
