-- todo 1.0 - simple todo list stored in /todo.txt (adds: todo; deps: ui)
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
      W("(empty)\n")
      return
    end
    for i, l in ipairs(t) do W(i .. ". " .. l .. "\n") end
  elseif sub == "add" then
    if rest == "" then W("todo add <text>\n")return end
    t[#t + 1] = rest
    save(t)
    W"ok\n"
  elseif sub == "done" or sub == "rm" then
    local n = tonumber(rest:match("^(%d+)"))
    if not n or not t[n] then W"nf\n"return end
    table.remove(t, n)
    save(t)
    W"ok\n"
  elseif sub == "clear" then
    save({})
    W"ok\n"
  else
    W("todo [list|add <text>|done <n>|clear]\n")
  end
end
