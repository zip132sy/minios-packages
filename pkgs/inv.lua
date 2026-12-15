-- inv 1.0 - inventory controller: browse and transfer modded/chest inventories (adds: inv; deps: ui)
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()
local ic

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
  if not ic then return nil end
  local m = ic[name]
  if not m then return nil end
  local r = { pcall(m, ...) }
  if not r[1] then return nil, tostring(r[2]) end
  return r[2], r[3]
end

local function itemLine(info)
  local label = info.label or info.name or "?"
  local size = tonumber(info.size) or 0
  local maxs = tonumber(info.maxSize) or 0
  return string.format("%s x%d/%d", tostring(label), size, maxs)
end

local side, sel, msg = 3, 1, ""

local function scan()
  local n, err = call("getInventorySize", side)
  n = tonumber(n)
  if not n or n < 0 then return nil, err or "no inventory" end
  return math.floor(n)
end

D.inv = function()
  ic = fd("inventory_controller")
  if not ic then W("no inventory_controller component\n") return end
  clr()
  while true do
    local n, err = scan()
    local slots = {}
    local used = 0
    if n then
      for i = 1, n do
        local st = call("getStackInSlot", side, i)
        if type(st) == "table" then
          used = used + 1
          slots[i] = st
        end
      end
      sel = math.max(1, math.min(sel, math.max(1, n)))
    end
    local name = call("getInventoryName", side)
    clr()
    W(("Inventory side %d (%s)%s"):format(side, SIDES[side], name and ("  " .. tostring(name)) or ""):sub(1, W0) .. "\n")
    if not n then
      W(("  " .. tostring(err or "no inventory")):sub(1, W0) .. "\n")
    else
      W(("  slots: %d  used: %d"):format(n, used):sub(1, W0) .. "\n")
      local rows = math.max(1, H0 - 5)
      local first = math.floor((sel - 1) / rows) * rows + 1
      for i = first, math.min(n, first + rows - 1) do
        local st = slots[i]
        local pre = i == sel and "> " or "  "
        local txt = st and itemLine(st) or "(empty)"
        W((pre .. string.format("%2d. ", i) .. txt):sub(1, W0) .. "\n")
      end
    end
    W("<\"> side  up/down slot  g pull stack  p put 1  r refresh  q quit\n")
    W((msg ~= "" and msg or ""):sub(1, W0) .. "\n")
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 203 or c == 203 or ch == "," then side = (side + 5) % 6 sel = 1 msg = "side " .. side
      elseif k == 205 or c == 205 or ch == "." then side = (side + 1) % 6 sel = 1 msg = "side " .. side
      elseif k == 200 or c == 200 or ch == "k" then if n and n > 0 then sel = math.max(1, sel - 1) end
      elseif k == 208 or c == 208 or ch == "j" then if n and n > 0 then sel = math.min(n, sel + 1) end
      elseif ch == "r" then msg = "refreshed"
      elseif ch == "g" then
        local st = slots[sel]
        if not n then msg = "no inventory"
        elseif not st then msg = "empty slot"
        else
          local desc = itemLine(st)
          local ok, v, e = call("suckFromSlot", side, sel, tonumber(st.size) or 64)
          if v == false or (v == nil and e) then msg = "pull failed: " .. tostring(e or v) else msg = "pulled " .. desc end
        end
      elseif ch == "p" then
        if not n then msg = "no inventory"
        else
          local ok, v, e = call("dropIntoSlot", side, sel, 1)
          if v == false or (v == nil and e) then msg = "put failed: " .. tostring(e or v) else msg = "put 1 into slot " .. sel end
        end
      end
    end
  end
  clr()
  W("inv: closed\n")
end
