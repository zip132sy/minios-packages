-- tank 1.0 - tank_controller fluid tank monitor (adds: tank; deps: ui)
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()
local tc

local SIDES = { [0] = "down", [1] = "up", [2] = "north", [3] = "south", [4] = "west", [5] = "east" }

local function clr()
  if UI and UI.clear then UI.clear() else L() end
end

local function pk(t)
  local ev, _, c, k = computer.pullSignal(t)
  while ev and ev ~= "key_down" do ev, _, c, k = computer.pullSignal(t) end
  return c, k
end

local function chof(c)
  if c and c >= 32 and c < 127 then return string.char(c):lower() end
  return ""
end

local function call(name, ...)
  if not tc then return nil end
  local m = tc[name]
  if not m then return nil end
  local r = { pcall(m, ...) }
  if not r[1] then return nil, tostring(r[2]) end
  return r[2], r[3]
end

local function bar(level, cap, width)
  if cap <= 0 then return string.rep(" ", width) end
  local n = math.floor(math.max(0, math.min(1, level / cap)) * width + 0.5)
  return string.rep("#", n) .. string.rep("-", width - n)
end

local side, msg = 3, ""

D.tank = function()
  tc = fd("tank_controller")
  if not tc then W("no tank_controller component\n") return end
  clr()
  while true do
    local cap, err = call("getTankCapacity", side)
    cap = tonumber(cap)
    local level, lerr = nil, nil
    if cap then level, lerr = call("getTankLevel", side) end
    level = tonumber(level)
    clr()
    W(("Fluid tank side %d (%s)"):format(side, SIDES[side]):sub(1, W0) .. "\n")
    if not cap then
      W(("  " .. tostring(err or "no tank")):sub(1, W0) .. "\n")
    else
      local fl = call("getFluidInTank", side)
      local fname = type(fl) == "table" and (fl.label or fl.name) or nil
      if level then
        local pct = cap > 0 and math.floor(level * 100 / cap) or 0
        W(string.format("  %s / %s  (%d%%)\n", tostring(level), tostring(cap), pct):sub(1, W0))
        W("  [" .. bar(level, cap, math.max(8, math.min(40, W0 - 4))) .. "]\n")
      else
        W(("  level n/a " .. tostring(lerr or "")):sub(1, W0) .. "\n")
      end
      W(("  fluid: " .. tostring(fname or "(empty)")):sub(1, W0) .. "\n")
    end
    W("\n<\"> side  r refresh  q quit\n")
    if msg ~= "" then W((" " .. msg):sub(1, W0) .. "\n") end
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 203 or c == 203 or ch == "," then side = (side + 5) % 6 msg = "side " .. side
      elseif k == 205 or c == 205 or ch == "." then side = (side + 1) % 6 msg = "side " .. side
      elseif ch == "r" then msg = "refreshed" end
    end
  end
  clr()
  W("tank: closed\n")
end
