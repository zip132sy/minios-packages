-- ttt 1.2 - tic-tac-toe against the computer (adds: ttt; deps: ui)
local g = fd("gpu")
if not g then return end

local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local function clr()
  if UI and UI.clear then UI.clear() else L() end
end

local KEYALT = {
  [0x1E]=97,[0x30]=98,[0x2E]=99,[0x20]=100,[0x12]=101,[0x21]=102,[0x22]=103,[0x23]=104,
  [0x17]=105,[0x24]=106,[0x25]=107,[0x26]=108,[0x32]=109,[0x31]=110,[0x18]=111,[0x19]=112,
  [0x10]=113,[0x13]=114,[0x1F]=115,[0x14]=116,[0x16]=117,[0x2F]=118,[0x11]=119,[0x2D]=120,
  [0x15]=121,[0x2C]=122,
  [0x02]=49,[0x03]=50,[0x04]=51,[0x05]=52,[0x06]=53,[0x07]=54,[0x08]=55,[0x09]=56,[0x0A]=57,[0x0B]=48,
  [0x39]=32,
}

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  if (not c or c == 0) and k then c = KEYALT[k] or c end
  return c, k
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local WINS = {
  { 1, 2, 3 }, { 4, 5, 6 }, { 7, 8, 9 },
  { 1, 4, 7 }, { 2, 5, 8 }, { 3, 6, 9 },
  { 1, 5, 9 }, { 3, 5, 7 },
}

local function winner(b)
  for _, l in ipairs(WINS) do
    local a, b2, c = b[l[1]], b[l[2]], b[l[3]]
    if a ~= " " and a == b2 and b2 == c then return a end
  end
  return nil
end

local function full(b)
  for i = 1, 9 do
    if b[i] == " " then return false end
  end
  return true
end

local function minimax(b, turn, depth)
  local w = winner(b)
  if w == "O" then return 10 - depth end
  if w == "X" then return depth - 10 end
  if full(b) then return 0 end
  local best = turn == "O" and -100 or 100
  for i = 1, 9 do
    if b[i] == " " then
      b[i] = turn
      local s = minimax(b, turn == "O" and "X" or "O", depth + 1)
      b[i] = " "
      if turn == "O" then
        if s > best then best = s end
      else
        if s < best then best = s end
      end
    end
  end
  return best
end

local function aiMove(b)
  local order = { 1, 2, 3, 4, 5, 6, 7, 8, 9 }
  for i = 9, 2, -1 do
    local j = math.random(i)
    order[i], order[j] = order[j], order[i]
  end
  local best, bestS = nil, -100
  for _, i in ipairs(order) do
    if b[i] == " " then
      b[i] = "O"
      local s = minimax(b, "X", 0)
      b[i] = " "
      if s > bestS then
        bestS = s
        best = i
      end
    end
  end
  return best
end

local function show(b, msg, screen)
  local out = {}
  local function add(s) out[#out + 1] = s end
  add(TR("Tic-Tac-Toe   you: X   computer: O", "井字棋   你: X   电脑: O"))
  add("")
  for r = 0, 2 do
    local row = {}
    for c = 0, 2 do
      local i = r * 3 + c + 1
      row[#row + 1] = " " .. b[i] .. " "
    end
    add(" " .. table.concat(row, "|"))
    if r < 2 then add("---+---+---") end
  end
  add("")
  if msg and msg ~= "" then add(msg) end
  screen(out)
end

D.ttt = function(a)
  local screen = UI.screen()
  local b, active = nil, true
  local function new()
    b = {}
    for i = 1, 9 do b[i] = " " end
    active = true
    show(b, TR("Your move (1-9), r restart, q quit:", "你的回合 (1-9), r 重新开始, q 退出:"), screen)
  end
  new()
  while true do
    local c, k = pk()
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then
        break
      elseif ch == "r" then
        new()
      elseif active and ch >= "1" and ch <= "9" then
        local i = tonumber(ch)
        if b[i] ~= " " then
          show(b, TR("Taken! Pick another (1-9):", "已被占用! 请另选 (1-9):"), screen)
        else
          b[i] = "X"
          local w = winner(b)
          if w then
            active = false
            show(b, TR("You win! r restart, q quit", "你赢了! r 重新开始, q 退出"), screen)
          elseif full(b) then
            active = false
            show(b, TR("Draw! r restart, q quit", "平局! r 重新开始, q 退出"), screen)
          else
            local m = aiMove(b)
            b[m] = "O"
            w = winner(b)
            if w then
              active = false
              show(b, TR("Computer wins! r restart, q quit", "电脑获胜! r 重新开始, q 退出"), screen)
            elseif full(b) then
              active = false
              show(b, TR("Draw! r restart, q quit", "平局! r 重新开始, q 退出"), screen)
            else
              show(b, TR("Your move (1-9), r restart, q quit:", "你的回合 (1-9), r 重新开始, q 退出:"), screen)
            end
          end
        end
      end
    end
  end
  clr()
  W(TR("ttt: closed\n", "ttt: 已关闭\n"))
end
