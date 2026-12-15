-- weather 1.1 - current weather via wttr.in (adds: weather)
-- Usage: weather [city]   (uses approximate IP location when city is omitted)
local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end
local it = fd("internet")

local function enc(s)
  s = s:gsub(" ", "+")
  return (s:gsub("[^%w%-%._~%+]", function(c)
    return string.format("%%%02X", c:byte())
  end))
end

local function fetch(url)
  local h, e = it.request(url)
  if not h then return nil, tostring(e or TR("request failed", "请求失败")) end
  local code
  if h.response then
    local ok, c = pcall(h.response)
    if ok then code = c end
  end
  local t, k = {}, 0
  while k < 200 do
    local c = h.read(4096)
    if c == nil then break end
    if c ~= "" then
      t[#t + 1] = c
      k = 0
    else
      k = k + 1
      computer.pullSignal(.1)
    end
  end
  h.close()
  if type(code) == "number" and code ~= 200 then
    return nil, TR("HTTP ", "HTTP 状态 ") .. tostring(code)
  end
  local d = table.concat(t)
  if d == "" then return nil, TR("empty", "空响应") end
  return d
end

D.weather = function(a)
  if not it then W(TR("nw\n", "无网络\n")) return end
  local city = (a or ""):match("^%s*(.-)%s*$")
  local base = city == "" and "https://wttr.in/" or ("https://wttr.in/" .. enc(city))
  local url = base .. TR("?format=%25l:+%25C+%25t+feels+%25f+humidity+%25h+wind+%25w&m", "?format=%25l:+%25C+%25t+" .. enc("体感") .. "+%25f+" .. enc("湿度") .. "+%25h+" .. enc("风速") .. "+%25w&m&lang=zh")
  local d, err = fetch(url)
  if not d then
    W(TR("wth ", "天气错误: ") .. tostring(err) .. "\n")
    return
  end
  d = d:gsub("%s+", " "):match("^%s*(.-)%s*$")
  W(d .. "\n")
end
