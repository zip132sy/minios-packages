-- fortune 1.1 - print a random saying (adds: fortune)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
local Q = {
  { "Simplicity is prerequisite for reliability.", "简单是可靠的前提。" },
  { "Premature optimization is the root of all evil.", "过早优化是万恶之源。" },
  { "Programs must be written for people to read.", "程序首先是写给人读的。" },
  { "First, solve the problem. Then, write the code.", "先解决问题，再写代码。" },
  { "Talk is cheap. Show me the code.", "废话少说，放码过来。" },
  { "Make it work, make it right, make it fast.", "先能跑，再正确，后高效。" },
  { "Simplicity is the soul of efficiency.", "简单是效率的灵魂。" },
  { "Deleted code is debugged code.", "删掉的代码才是调试好的代码。" },
}

D.fortune = function()
  local q = Q[math.random(#Q)]
  W(TR(q[1], q[2]) .. "\n")
end
