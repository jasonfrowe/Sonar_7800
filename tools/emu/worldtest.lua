-- The world, headless (tools/test_world.sh): into the start screen, a
-- ping; through the start screen's east edge on the stick (a passage
-- found in caves/world.txt); a warp to a prize (tests may write s_warp)
-- and the sub onto it; a warp back and up to the surface to return it; and
-- the prize stays gone. Prints each check and "result <passed> <of>".
-- RAM: the map $2200 (40 x 23), sub $27C4/$27C6, s_scr $27D8, s_held $27DB,
-- s_back $27DC, s_warp $27E2.
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local function snap() manager:machine().screens[":screen"]:snapshot() end
local SW, SH = 40, 23
-- the world
local rows = {}
for line in io.lines(os.getenv("WORLD")) do
  if line:sub(1, 1) ~= ";" and #line > 0 then rows[#rows + 1] = line end
end
local W = #rows[1]
local COLS = W // SW
local function at(x, y) return rows[y + 1]:sub(x + 1, x + 1) end
local function wet(x, y) return x >= 0 and y >= 0 and x < W and y < #rows and at(x, y):match("[%.~PS]") ~= nil end
-- the start screen, and a row where water runs across its east edge
local sx, sy
for y = 0, #rows - 1 do for x = 0, W - 1 do if at(x, y) == "S" then sx, sy = x, y end end end
local scr0 = (sy // SH) * COLS + sx // SW
local ex = (scr0 % COLS + 1) * SW
local erow
for y = (sy // SH) * SH + 1, (sy // SH) * SH + SH - 2 do
  local ok = true
  for x = ex - 6, ex + 3 do if not wet(x, y) then ok = false end end
  if ok then erow = y % SH; break end
end
-- the first prize
local px, py
for y = 0, #rows - 1 do for x = 0, W - 1 do if at(x, y) == "P" and not px then px, py = x, y end end end
local pscr = (py // SH) * COLS + px // SW
-- the surface, in the start screen
local fx, fy
for x = 0, W - 1 do if at(x, 1) == "~" and not fx then fx, fy = x + 4, 1 end end
print(string.format("frame 0: start screen %d, east passage row %s, prize at screen %d (%d, %d)", scr0, tostring(erow), pscr, px % SW, py % SH))
local pass, total = 0, 0
local function check(name, ok)
  total = total + 1; if ok then pass = pass + 1 end
  print(string.format("check %s: %s", name, ok and "ok" or "FAILED"))
end
local f, step, t0 = 0, "title", 0
emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  local dt = f - t0
  local function go(s) step = s; t0 = f end
  if step == "title" then
    if f >= 200 and f < 204 then held["P1 Button 1"] = true end
    if f == 260 then
      check("the start screen", mm:read_u8(0x27D8) == scr0)
      held["P1 Button 1"] = true; go("ping")
    end
  elseif step == "ping" then
    if dt == 20 then snap() end
    if dt == 60 and erow then
      mm:write_u8(0x27C4, 150); mm:write_u8(0x27C6, erow * 8 + 4); go("east")
    elseif dt == 60 then check("an east passage in the world", false); go("prize") end
  elseif step == "east" then
    held["P1 Right"] = true
    if mm:read_u8(0x27D8) ~= scr0 or dt > 300 then
      check("through the east edge", mm:read_u8(0x27D8) == scr0 + 1)
      snap(); go("prize")
    end
  elseif step == "prize" then
    if dt == 2 then mm:write_u8(0x27E2, pscr) end
    if dt == 6 then mm:write_u8(0x27C4, (px % SW) * 4 + 2); mm:write_u8(0x27C6, (py % SH) * 8 + 4) end
    if dt == 12 then
      check("a prize picked up", mm:read_u8(0x27DB) == 1)
      mm:write_u8(0x27E2, scr0)
    end
    if dt == 16 then mm:write_u8(0x27C4, (fx % SW) * 4 + 2); mm:write_u8(0x27C6, fy * 8 + 4) end
    if dt == 22 then
      check("returned at the surface", mm:read_u8(0x27DC) == 1 and mm:read_u8(0x27DB) == 0)
      snap(); mm:write_u8(0x27E2, pscr)
    end
    if dt == 28 then
      check("the prize stays gone", mm:read_u8(0x2200 + (py % SH) * 40 + px % SW) == 0)
      print(string.format("result %d %d", pass, total)); manager:machine():exit()
    end
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
