-- todo 1.1 - simple todo list stored in /todo.txt (adds: todo; deps: ui)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
local function load()
  local d = R("/todo.txt") or ""
  local t = {}
  for l in d:gmatch("[^\n]+") do t[#t + 1] = l end
  return t
end

local function save(t)
  V("/todo.txt", #t > 0 and table.concat(t, "\n") .. "\n" or "")
end

D.todo = function(a)
  local sub, rest = a:match("^%s*(%S*)%s*(.*)$")
  rest = rest and rest:gsub("%s+$", "") or ""
  local t = load()
  if sub == "" or sub == "list" or sub == "ls" then
    if UI and UI.line then UI.line("-") end
    if #t == 0 then
      W(TR("(empty)\n", "(空)\n"))
      return
    end
    for i, l in ipairs(t) do W(i .. ". " .. l .. "\n") end
  elseif sub == "add" then
    if rest == "" then W(TR("todo add <text>\n", "todo add <内容>\n"))return end
    t[#t + 1] = rest
    save(t)
    W(TR("ok\n", "成功\n"))
  elseif sub == "done" or sub == "rm" then
    local n = tonumber(rest:match("^(%d+)"))
    if not n or not t[n] then W(TR("nf\n", "未找到\n"))return end
    table.remove(t, n)
    save(t)
    W(TR("ok\n", "成功\n"))
  elseif sub == "clear" then
    save({})
    W(TR("ok\n", "成功\n"))
  else
    W(TR("todo [list|add <text>|done <n>|clear]\n", "todo [list|add <内容>|done <序号>|clear]\n"))
  end
end
