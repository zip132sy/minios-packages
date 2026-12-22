-- inv 1.3 - inventory controller: browse and transfer modded/chest inventories (adds: inv; deps: ui)
local g = fd("gpu")
if not g then return end
local W0, H0 = g.getResolution()
local ic

local function TR(en, zh, ...)
  local s = LANG == "zh" and zh or en
  if select("#", ...) > 0 then return string.format(s, ...) end
  return s
end

local function cut(s, n)
  if CUTW then return CUTW(s, n) end
  return tostring(s or ""):sub(1, n)
end

local SIDES = { [0] = "down", [1] = "up", [2] = "north", [3] = "south", [4] = "west", [5] = "east" }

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
  if not n or n < 0 then return nil, err or TR("no inventory", "无库存") end
  return math.floor(n)
end

D.inv = function()
  ic = fd("inventory_controller")
  if not ic then W(TR("no inventory_controller component\n", "未找到 inventory_controller 组件\n")) return end
  local screen = UI.screen()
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
    local out = {}
    local function add(s) out[#out + 1] = s end
    add(TR("Inventory side %d (%s)%s", "物品栏 侧面 %d (%s)%s", side, SIDES[side], name and ("  " .. tostring(name)) or ""))
    if not n then
      add("  " .. tostring(err or TR("no inventory", "无库存")))
    else
      add(TR("  slots: %d  used: %d", "  槽位: %d  已用: %d", n, used))
      local rows = math.max(1, H0 - 5)
      local first = math.floor((sel - 1) / rows) * rows + 1
      for i = first, math.min(n, first + rows - 1) do
        local st = slots[i]
        local pre = i == sel and "> " or "  "
        local txt = st and itemLine(st) or TR("(empty)", "(空)")
        add(pre .. string.format("%2d. ", i) .. txt)
      end
    end
    add(TR("<\"> side  up/down slot  g pull stack  p put 1  r refresh  q quit", "<\"> 侧面  上/下 槽位  g 取出整组  p 放入 1 个  r 刷新  q 退出"))
    add(msg ~= "" and msg or "")
    screen(out)
    msg = ""
    local c, k = pk(1)
    if c or k then
      local ch = chof(c)
      if k == 1 or c == 1 or c == 27 or ch == "q" then break
      elseif k == 203 or c == 203 or ch == "," then side = (side + 5) % 6 sel = 1 msg = TR("side ", "侧面 ") .. side
      elseif k == 205 or c == 205 or ch == "." then side = (side + 1) % 6 sel = 1 msg = TR("side ", "侧面 ") .. side
      elseif k == 200 or c == 200 or ch == "k" then if n and n > 0 then sel = math.max(1, sel - 1) end
      elseif k == 208 or c == 208 or ch == "j" then if n and n > 0 then sel = math.min(n, sel + 1) end
      elseif ch == "r" then msg = TR("refreshed", "已刷新")
      elseif ch == "g" then
        local st = slots[sel]
        if not n then msg = TR("no inventory", "无库存")
        elseif not st then msg = TR("empty slot", "空槽位")
        else
          local desc = itemLine(st)
          local ok, v, e = call("suckFromSlot", side, sel, tonumber(st.size) or 64)
          if v == false or (v == nil and e) then msg = TR("pull failed: ", "提取失败: ") .. tostring(e or v) else msg = TR("pulled ", "已提取 ") .. desc end
        end
      elseif ch == "p" then
        if not n then msg = TR("no inventory", "无库存")
        else
          local ok, v, e = call("dropIntoSlot", side, sel, 1)
          if v == false or (v == nil and e) then msg = TR("put failed: ", "放入失败: ") .. tostring(e or v) else msg = TR("put 1 into slot ", "已放入 1 个到槽位 ") .. sel end
        end
      end
    end
  end
  clr()
  W(TR("inv: closed\n", "inv: 已关闭\n"))
end
