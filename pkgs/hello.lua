-- hello 1.1 - print a greeting (adds: hello)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
D.hello = function(a)
  if a == "" then
    W(TR("hello from MiniOS\n", "来自 MiniOS 的问候\n"))
  else
    W(TR("hello ", "你好 ") .. a .. "\n")
  end
end
