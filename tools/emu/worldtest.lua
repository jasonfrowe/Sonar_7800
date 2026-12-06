-- The world, headless (tools/test_world.sh): into the start screen of the
-- seed's cave, a ping; through a screen's east edge on the stick (a
-- passage found in WORLD: tools/seedworld.py's); a warp to a prize (tests may write s_warp)
-- and the sub onto it; a warp back and up to the surface to return it; and
-- the prize stays gone; then every passage between screens, both ways:
-- the sub crosses, keeps going (not stuck in the rock), and comes back.
-- Last, the air: it drains under water, the surface fills it, and running
-- out ends the dive (s_air $707E, s_airc $707F; gover, BASIC's k, $F0).
-- The prize test pings first: the ring reaching it shows it (its gem). The
-- hunter is kept out of it all (in the rock at the world's corner: the
-- stick held is the engine, and it would hear).
-- Prints each check and "result <passed> <of>".
-- RAM: the map $2200 (40 x 23), sub $27C4/$27C6, s_scr $27D8, s_held $27DB,
-- s_back $27DC, s_warp $27E2.
-- the cave: seed SEED (default 0427; tools/seedworld.py draws it for WORLD),
-- set on the title before fire (g_seed $6CCB, t_rand $6CE4 0)
local SEED = os.getenv("SEED") or "0427"
do
  local sf = 0
  emu.register_frame_done(function()
    sf = sf + 1
    if sf == 150 then
      local mm = manager:machine().devices[":maincpu"].spaces["program"]
      for i = 0, 3 do mm:write_u8(0x6CCB + i, tonumber(SEED:sub(i + 1, i + 1))) end
      mm:write_u8(0x6CE4, 0)
    end
  end)
end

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
local function wet(x, y) return x >= 0 and y >= 0 and x < W and y < #rows and at(x, y):match("[%.~PSA]") ~= nil end
-- the start screen, and a row where water runs across its east edge
local sx, sy
for y = 0, #rows - 1 do for x = 0, W - 1 do if at(x, y) == "S" then sx, sy = x, y end end end
local scr0 = (sy // SH) * COLS + sx // SW
-- (the start screen's, or the first screen's after it that has one)
local escr, erow
for s = scr0, #rows // SH * COLS - 1 do
  if s % COLS ~= COLS - 1 and not erow then
    local ex = (s % COLS + 1) * SW
    for y = (s // COLS) * SH + 1, (s // COLS) * SH + SH - 2 do
      local ok = true
      for x = ex - 6, ex + 3 do if not wet(x, y) then ok = false end end
      if ok then erow = y % SH; escr = s; break end
    end
  end
end
-- the first prize
local px, py
for y = 0, #rows - 1 do for x = 0, W - 1 do if at(x, y) == "P" and not px then px, py = x, y end end end
local pscr = (py // SH) * COLS + px // SW
-- open water near the prize (5-10 cells), in its screen, to ping from
local nx, ny
for d = 5, 10 do
  for y = (py // SH) * SH + 1, (py // SH) * SH + SH - 2 do
    for x = (px // SW) * SW + 3, (px // SW) * SW + SW - 4 do
      if not nx and math.abs(x - px) + math.abs(y - py) == d and at(x, y) == "." and at(x - 1, y) == "." and at(x + 1, y) == "." then nx, ny = x, y end
    end
  end
end
local gem = false
-- the surface, in the start screen
local fx, fy
for x = 0, W - 1 do if at(x, 1) == "~" and not fx then fx, fy = x + 4, 1 end end
-- a passage across each edge between screens: a row of water across a
-- screen's east edge, or a column across its south edge (room for the sub)
local ROWS = #rows // SH
local crossings = {}
for sy0 = 0, ROWS - 1 do
  for sx0 = 0, COLS - 1 do
    local a = sy0 * COLS + sx0
    if sx0 < COLS - 1 then
      local ex2 = (sx0 + 1) * SW
      for y = sy0 * SH + 1, sy0 * SH + SH - 2 do
        local ok = true
        for x = ex2 - 6, ex2 + 5 do if not wet(x, y) then ok = false end end
        if ok then crossings[#crossings + 1] = {a = a, b = a + 1, x = 34, y = y % SH, dir = "P1 Right", back = "P1 Left"}; break end
      end
    end
    if sy0 < ROWS - 1 then
      local ey = (sy0 + 1) * SH
      for x = sx0 * SW + 2, sx0 * SW + SW - 3 do
        local ok = true
        for y = ey - 4, ey + 3 do for dx = -2, 2 do if not wet(x + dx, y) then ok = false end end end
        if ok then crossings[#crossings + 1] = {a = a, b = a + COLS, x = x % SW, y = SH - 4, dir = "P1 Down", back = "P1 Up"}; break end
      end
    end
  end
end
print(string.format("frame 0: start screen %d, east passage row %s, prize at screen %d (%d, %d)", scr0, tostring(erow), pscr, px % SW, py % SH))
local pass, total = 0, 0
local function check(name, ok)
  total = total + 1; if ok then pass = pass + 1 end
  print(string.format("check %s: %s", name, ok and "ok" or "FAILED"))
end
local f, step, t0 = 0, "title", 0
local ci, cr, phase, pt, px0 = 0, nil, nil, 0, 0
local deepkey = false
local nprizes = 0
for _, r in ipairs(rows) do for _ in r:gmatch("P") do nprizes = nprizes + 1 end end
-- a screen in the world's deepest row, and open water in it
local deep, dpx, dpy
for y = (#rows // SH - 1) * SH + 2, #rows - 3 do
  for x = 3, #rows[1] - 4 do
    if not deep and at(x, y) == "." and at(x - 1, y) == "." and at(x + 1, y) == "." then
      deep = (y // SH) * COLS + x // SW; dpx, dpy = x, y
    end
  end
end
local a0 = 0
-- an air pocket (its middle cell), if the world has one
local ax, ay
for y = 0, #rows - 1 do for x = 0, W - 1 do
  if not ax and at(x, y) == "A" then ax, ay = x + 1, y end
end end
-- water in the pocket's screen, well away from it (the ring to reach it)
local qx, qy
if ax then
  local bx, by = (ax // SW) * SW, (ay // SH) * SH
  for y = by + 1, by + SH - 2 do for x = bx + 1, bx + SW - 2 do
    if not qx and at(x, y) == "." and math.abs(x - ax) + math.abs(y - ay) >= 8 then qx, qy = x, y end
  end end
end
emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  local dt = f - t0
  local function go(s) step = s; t0 = f end
  local function song() return mm:read_u8(0x7100) ~= 0 and mm:read_u8(0x7183) or -1 end
  -- (the hunter, out of the way)
  if f > 240 then mm:write_u8(0x27E3, 0); mm:write_u8(0x70C1, 0); mm:write_u8(0x27E4, 0); mm:write_u8(0x27E5, 0xFF); mm:write_u8(0x27ED, 0) end
  if step == "title" then
    if f >= 200 and f < 204 then held["P1 Button 1"] = true end
    if f == 260 then
      check("the start screen", mm:read_u8(0x27D8) == scr0)
      held["P1 Button 1"] = true; go("ping")
    end
  elseif step == "ping" then
    if dt == 20 then snap() end
    if dt == 60 and erow then
      if escr ~= scr0 then mm:write_u8(0x27E2, escr) end
      mm:write_u8(0x27C4, 150); mm:write_u8(0x27C6, erow * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
      go("east")
    elseif dt == 60 then check("an east passage in the world", false); go("prize") end
  elseif step == "east" then
    if dt > 3 then held["P1 Right"] = true end
    if (dt > 3 and mm:read_u8(0x27D8) ~= escr) or dt > 300 then
      check(string.format("through screen %d's east edge", escr), mm:read_u8(0x27D8) == escr + 1)
      snap(); go("prize")
    end
  elseif step == "prize" then
    if dt == 2 then
      mm:write_u8(0x27E2, pscr)
      mm:write_u8(0x27C4, (nx % SW) * 4 + 2); mm:write_u8(0x27C6, (ny % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt >= 6 and dt < 10 then held["P1 Button 1"] = true end
    if dt > 10 and dt < 100 and not gem then
      for k = 0, 3 do if mm:read_u8(0x7038 + k) > 0 then gem = true end end
      if gem then check("the ping's ring shows the prize (its gem)", true); snap() end
    end
    if dt == 100 and not gem then check("the ping's ring shows the prize (its gem)", false) end
    -- the engine's glow: the sub 3 cells from the prize (its gem dark again),
    -- the stick held away from it
    if dt == 220 then
      mm:write_u8(0x27C4, (px % SW - 3) * 4 + 2); mm:write_u8(0x27C6, (py % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt > 220 and dt < 236 then held["P1 Left"] = true end
    if dt == 240 then
      local lit = false
      for k = 0, 3 do if mm:read_u8(0x7038 + k) > 0 then lit = true end end
      check("the engine's glow shows a prize close by", lit)
    end
    if dt == 241 then mm:write_u8(0x27C4, (px % SW) * 4 + 2); mm:write_u8(0x27C6, (py % SH) * 8 + 4) end
    if dt == 247 then
      check("a prize picked up", mm:read_u8(0x27DB) == 1)
      mm:write_u8(0x27E2, scr0)
    end
    if dt == 251 then mm:write_u8(0x27C4, (fx % SW) * 4 + 2); mm:write_u8(0x27C6, fy * 8 + 4) end
    if dt == 257 then
      check("returned at the surface", mm:read_u8(0x27DC) == 1 and mm:read_u8(0x27DB) == 0)
      snap(); mm:write_u8(0x27E2, pscr)
    end
    if dt == 263 then
      check("the prize stays gone", mm:read_u8(0x2200 + (py % SH) * 40 + px % SW) == 0)
      print(string.format("frame %d: %d passages between screens", f, #crossings))
      ci = 0; go("cross")
    end
  elseif step == "cross" then
    -- each passage: warp to its screen, the sub 6 cells from the edge (the
    -- air kept full: a big world's passages take longer than it lasts)
    mm:write_u8(0x707E, 250)
    if dt == 1 then
      ci = ci + 1
      if ci > #crossings then go("air"); return end
      -- (the screen, the sub's place and a standstill, all at once)
      cr = crossings[ci]; mm:write_u8(0x27E2, cr.a)
      mm:write_u8(0x27C4, cr.x * 4 + 2); mm:write_u8(0x27C6, cr.y * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt == 4 then phase, pt = "over", f end
    if dt > 4 then
      if phase == "over" then
        held[cr.dir] = true
        if mm:read_u8(0x27D8) == cr.b then
          phase, pt = "beyond", f
          px0 = cr.dir == "P1 Right" and mm:read_u8(0x27C4) or mm:read_u8(0x27C6)
        elseif f - pt > 150 then
          check(string.format("screen %d to %d", cr.a, cr.b), false)
          print(string.format("check  (row %d: the sub stopped at (%d, %d) in screen %d)", cr.y, mm:read_u8(0x27C4), mm:read_u8(0x27C6), mm:read_u8(0x27D8)))
          go("cross")
        end
      elseif phase == "beyond" then
        held[cr.dir] = true
        if f - pt == 20 then
          local p1 = cr.dir == "P1 Right" and mm:read_u8(0x27C4) or mm:read_u8(0x27C6)
          check(string.format("screen %d to %d, and on", cr.a, cr.b), p1 > px0 + 2)
          phase, pt = "back", f
        end
      elseif phase == "back" then
        held[cr.back] = true
        if mm:read_u8(0x27D8) == cr.a then
          check(string.format("screen %d back to %d", cr.b, cr.a), true); go("cross")
        elseif f - pt > 150 then
          check(string.format("screen %d back to %d", cr.b, cr.a), false); go("cross")
        end
      end
    end
  elseif step == "air" then
    -- first, the deep: the hunter's blip (left over) gone with the screen;
    -- the music's key down a fourth and every voice, at a bar line
    if dt == 1 then
      mm:write_u8(0x27F1, 50)
      mm:write_u8(0x27E2, deep)
      mm:write_u8(0x27C4, (dpx % SW) * 4 + 2); mm:write_u8(0x27C6, (dpy % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt == 4 then check("a new screen clears the hunter's blip", mm:read_u8(0x27F1) == 0) end
    if dt > 4 and not deepkey and mm:read_u8(0x7184) == 251 then
      deepkey = true
      check(string.format("the deep: the music down a fourth, every voice (%.1f s on, at a bar line)", dt / 60), mm:read_u8(0x7102) == 0x3F)
    end
    if dt == 400 then
      if not deepkey then check("the deep: the music down a fourth, every voice (at a bar line)", false) end
      go(ax and (qx and "pockping" or "pocket") or "air2")
    end
  elseif step == "pockping" then
    -- in the pocket's screen, away from it: dark; a ping, and the ring
    -- reaching it shows it (through rock or not)
    if dt == 1 then
      mm:write_u8(0x27E2, (qy // SH) * COLS + qx // SW)
      mm:write_u8(0x27C4, (qx % SW) * 4 + 2); mm:write_u8(0x27C6, (qy % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    local c = mm:read_u8(0x2200 + (ay % SH) * 40 + ax % SW)
    if dt == 30 then check(string.format("an air pocket is dark before a ping (tile %d)", c), c == 92) end
    if dt >= 32 and dt < 36 then held["P1 Button 1"] = true end
    if dt > 36 and not pk_seen and c >= 93 then
      pk_seen = true
      check(string.format("the ping's ring shows the air pocket (%.1f s after)", (dt - 32) / 60), true); snap()
    end
    if dt == 200 then
      if not pk_seen then check("the ping's ring shows the air pocket", false) end
      go("pocket")
    end
  elseif step == "pocket" then
    -- in an air pocket, short of air: it fills (a unit a frame), bubbling,
    -- and the pocket shows
    if dt == 1 then
      mm:write_u8(0x27E2, (ay // SH) * COLS + ax // SW)
      mm:write_u8(0x27C4, (ax % SW) * 4 + 2); mm:write_u8(0x27C6, (ay % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt == 6 then mm:write_u8(0x707E, 40); mm:write_u8(0x27DD, 4) end
    if dt == 9 then g0 = mm:read_u8(0x2598 + 37) end
    if dt == 12 then
      local c = mm:read_u8(0x2200 + (ay % SH) * 40 + ax % SW)
      check(string.format("an air pocket shows while the sub's in it (tile %d)", c), c >= 94)
      check("its bubbles", mm:read_u8(0x70CB) == 1)
    end
    if dt == 100 then
      local a1 = mm:read_u8(0x707E)
      check(string.format("an air pocket fills the air (40 to %d in 1.5 s)", a1), a1 >= 120)
      snap()
    end
    if dt == 400 then
      check("full, the bubbles stop", mm:read_u8(0x707E) == 250 and mm:read_u8(0x70CB) == 0)
      local g1, gf = mm:read_u8(0x2598 + 37), mm:read_u8(0x2598 + 30)
      check(string.format("the air gauge shows it (last block %d to %d, first %d)", g0, g1, gf),
        g0 ~= gf and g1 == gf)
      go("air2")
    end
  elseif step == "air2" then
    -- at the start (under the surface), still
    if dt == 1 then
      mm:write_u8(0x27E2, (sy // SH) * COLS + sx // SW)
      mm:write_u8(0x27C4, (sx % SW) * 4 + 2); mm:write_u8(0x27C6, (sy % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt == 10 then a0 = mm:read_u8(0x707E) end
    if dt == 370 then
      local a1 = mm:read_u8(0x707E)
      check(string.format("air drains under water (%d to %d in 6 s)", a0, a1), a1 < a0 and a1 >= a0 - 11)
      mm:write_u8(0x27C6, fy * 8 + 4)
    end
    if dt == 376 then check("the surface fills it", mm:read_u8(0x707E) == 250) end
    if dt == 380 then
      mm:write_u8(0x27C6, (sy % SH) * 8 + 4)
      mm:write_u8(0x707E, 1); mm:write_u8(0x707F, 3)
    end
    if dt == 400 then
      check("out of air, the dive ends", mm:read_u8(0xF0) ~= 0 and mm:read_u8(0x707E) == 0)
    end
    -- the ending: its line (PRIZES HOME, in the status line's buffer), the
    -- music off; fire, the title (its theme)
    if dt == 580 then
      local h0, h1 = mm:read_u8(0x2598), mm:read_u8(0x2599)
      check("the ending (lost): the dive is over, the prizes home", h1 - h0 == 2 and mm:read_u8(0x7100) == 0); snap()
    end
    if dt >= 600 and dt < 604 then held["P1 Button 1"] = true end
    if dt == 640 then check("fire: the title", song() == 0) end
    -- a new dive, every prize home but one (nprizes, from the world), that
    -- one aboard, up to the
    -- surface: the ending (won), and the theme
    if dt >= 700 and dt < 704 then held["P1 Button 1"] = true end
    if dt == 760 then
      mm:write_u8(0x27DC, nprizes - 1); mm:write_u8(0x27DB, 1)
      mm:write_u8(0x27C6, fy * 8 + 4)
    end
    if dt == 960 then
      local h0, h1 = mm:read_u8(0x2598), mm:read_u8(0x2599)
      check("the ending (won): all the prizes home, the theme", h1 - h0 == 2 and song() == 0); snap()
      print(string.format("result %d %d", pass, total)); manager:machine():exit()
    end
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
