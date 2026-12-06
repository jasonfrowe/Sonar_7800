-- The hunter, headless (tools/test_hunter.sh), Pac-Man style: on its paths
-- room to room, straight for the sub when it sees it.
--   It starts far off (5 screens or more), at a room's hub, and patrols.
--   The sub's ping pulls it a screen nearer, to a room's hub there, and it
--   hunts the sub's room (far off, the dive's music still); next door, it
--   isn't pulled into the sub's screen.
--   A decoy pings: the hunter goes for it, and is destroyed
--   (back far away).
--   Its own sonar, the sub quiet: from the next screen its bearing (3 or 4
--   dots, on its side), from far off one dot. Seen up close, it shows (no
--   ping, no engine). In the sub's screen its ping finds the sub (it
--   hunts), it sees it and comes straight for it (the chase, the hunt's
--   music), slower than the sub, and the sub's ping ring shows it. Out of
--   sight (the sub sent far off), it makes for where it saw the sub last;
--   there, nothing, it patrols. In the chase, a decoy dropped: its ping
--   turns the hunter, the sub still in sight, and it's destroyed.
--   And pinging every 3 seconds from the start, it comes and catches the
--   sub.
-- All through: it's never in rock, and it never jumps a cell but when it's
-- put (the tests, a pull).
-- Prints each check and "result <passed> <of>".
-- RAM: s_scr $27D8, h_wx $27E3 (high $70C1), h_wy $27E4, h_dir $27E5,
-- h_prog $27E6, h_n $27E7, h_state $27ED (0 patrol 1 chase 2 decoy 3 hunt),
-- h_blipt $27F1, h_scr $27F3, q_t $706F, h_ptimer $7071 [2], h_pings $7073,
-- b_t $7085, b_xs $70E0, b_n $70E8; the paths' n_room $4310, n_from $4311,
-- n_np $4313, n_troom $4315, n_bcn $4316, n_lost $4317, the place n_tx $431B
-- (high $431C), n_ty $431D; d_left $7050,
-- d_on $7051 [3]; gover (BASIC's k) $F0; the music's mus_on $7100,
-- mus_mask $7102, mus_cur $7183. WORLD: the cave (tools/seedworld.py), HUBS:
-- each room's hub and openings.
-- the cave: seed SEED (default 0427), set on the title before fire
-- (g_seed $6CCB, t_rand $6CE4 0)
local SEED = os.getenv("SEED") or "0427"
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local function snap() manager:machine().screens[":screen"]:snapshot() end
local SW, SH = 40, 23
local rows = {}
for line in io.lines(os.getenv("WORLD")) do
  if line:sub(1, 1) ~= ";" and #line > 0 then rows[#rows + 1] = line end
end
local W, H = #rows[1], #rows
local COLS = W // SW
local function at(x, y) local r = rows[y + 1]; return r and r:sub(x + 1, x + 1) or "#" end
local function open(x, y) return x >= 0 and y >= 0 and x < W and y < H and at(x, y):match("[%.~PSA]") ~= nil end
-- the rooms: hub (world cell) and openings
local hub, mask = {}, {}
for line in io.lines(os.getenv("HUBS")) do
  local r, x, y, k = line:match("(%d+) (%d+) (%d+) (%d+)")
  hub[tonumber(r)] = {tonumber(x), tonumber(y)}; mask[tonumber(r)] = tonumber(k)
end
-- rooms apart by the openings (from room a)
local function roomdist(a)
  local d, q = {[a] = 0}, {a}
  while #q > 0 do
    local r = table.remove(q, 1)
    for i, step in ipairs({-20, 1, 20, -1}) do
      if mask[r] & (1 << (i - 1)) ~= 0 and not d[r + step] then d[r + step] = d[r] + 1; q[#q + 1] = r + step end
    end
  end
  return d
end
local sx, sy
for y = 0, H - 1 do for x = 0, W - 1 do if at(x, y) == "S" then sx, sy = x, y end end end
local sscr = (sy // SH) * COLS + sx // SW
local sroom = sscr * 2 + ((sx % SW) >= 20 and 1 or 0)
local function apart(a, b) return math.abs(a % COLS - b % COLS) + math.abs(a // COLS - b // COLS) end
-- the screen next to the start's (east, or west at the world's edge), and
-- the far corner's
local nscr = (sscr % COLS == COLS - 1) and sscr - 1 or sscr + 1
local nroom = nscr * 2 + ((nscr > sscr) and 0 or 1)
local fscr = (H // SH - 1) * COLS
local froom = fscr * 2
-- the sub's screen's other room
local oroom = sroom ~ 1
-- open water in the far corner's screen (to send the sub)
local gx, gy
for y = (H // SH - 1) * SH + 2, H - 3 do
  for x = 3, SW - 4 do
    if not gx and open(x, y) and open(x - 1, y) and open(x + 1, y) then gx, gy = x, y end
  end
end
-- the decoy's: a room 2-4 rooms from the start's room, for the hunter
local droom
do
  local d = roomdist(sroom)
  for r = 0, 199 do if not droom and d[r] and d[r] >= 2 and d[r] <= 4 and r // 2 ~= sscr then droom = r end end
end
-- up close: open water 3 cells off the start
local cx, cy
for _, o in ipairs({{3, 0}, {-3, 0}, {0, 2}, {2, 1}, {-2, 1}}) do
  if not cx and open(sx + o[1], sy + o[2]) then cx, cy = sx + o[1], sy + o[2] end
end
print(string.format("frame 0: sub at (%d, %d), room %d; next screen %d, far %d, decoy's hunter room %s",
  sx, sy, sroom, nscr, fscr, tostring(droom)))

local pass, total = 0, 0
local function check(name, ok)
  total = total + 1
  if ok then pass = pass + 1 end
  print(string.format("check %s: %s", name, ok and "ok" or "FAILED"))
end
local function hunter_x(mm) return mm:read_u8(0x27E3) + 256 * mm:read_u8(0x70C1) end
local put_f = 0
local f = 0
-- the hunter put at room r's hub, on its paths
local function put_room(mm, r)
  local h = hub[r]
  mm:write_u8(0x27E3, h[1] % 256); mm:write_u8(0x70C1, h[1] // 256); mm:write_u8(0x27E4, h[2])
  mm:write_u8(0x27E5, 0xFF); mm:write_u8(0x27E6, 0)
  mm:write_u8(0x4310, r); mm:write_u8(0x4311, 4); mm:write_u8(0x4313, 0)
  mm:write_u8(0x4316, 0); mm:write_u8(0x4317, 0)
  put_f = f
end
local function warp(mm, x, y)
  mm:write_u8(0x27E2, (y // SH) * COLS + x // SW)
  mm:write_u8(0x27C4, (x % SW) * 4 + 2); mm:write_u8(0x27C6, (y % SH) * 8 + 4)
  for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
end
local function quiet(mm) mm:write_u8(0x706F, 70) end
local function ping_soon(mm) mm:write_u8(0x706F, 70); mm:write_u8(0x7071, 20); mm:write_u8(0x7072, 0) end
local function song(mm) return mm:read_u8(0x7100) ~= 0 and mm:read_u8(0x7183) or -1 end

local step, t0 = "title", 0
local rock, jumps, pjx, pjy, ping_f = 0, 0, nil, nil, -100
local st = {}
emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  local dt = f - t0
  local function go(s) step = s; t0 = f end
  local function press() held["P1 Button 1"] = true; ping_f = f end
  if f == 150 then
    for i = 0, 3 do mm:write_u8(0x6CCB + i, tonumber(SEED:sub(i + 1, i + 1))) end
    mm:write_u8(0x6CE4, 0)
  end
  if f > 240 then
    mm:write_u8(0x707E, 250)
    -- never in rock; never a jump but when it's put or pulled
    local hx, hy = hunter_x(mm), mm:read_u8(0x27E4)
    if not open(hx, hy) then rock = rock + 1; if rock < 4 then print(string.format("frame %d: the hunter in rock at (%d, %d)", f, hx, hy)) end end
    if pjx and math.abs(hx - pjx) + math.abs(hy - pjy) > 1 and f - put_f > 2 and f - ping_f > 6 and step ~= "decoy" then
      jumps = jumps + 1; if jumps < 4 then print(string.format("frame %d: a jump (%d, %d) to (%d, %d) in %s at %d (put %d, ping %d)", f, pjx, pjy, hx, hy, step, dt, f - put_f, f - ping_f)) end
    end
    pjx, pjy = hx, hy
  end

  if step == "title" then
    if f == 150 then check("the theme on the title", song(mm) == 0) end
    if f >= 200 and f < 204 then held["P1 Button 1"] = true end
    if f == 240 then
      local hs, r = mm:read_u8(0x27F3), mm:read_u8(0x4310)
      check(string.format("it starts far off (%d screens)", apart(hs, sscr)), apart(hs, sscr) >= 5)
      check("at a room's hub", hub[r][1] == hunter_x(mm) and hub[r][2] == mm:read_u8(0x27E4))
      check("the dive's music, the shallows' voices", song(mm) == 1 and mm:read_u8(0x7102) == 0x22)
      st.x, st.y = hunter_x(mm), mm:read_u8(0x27E4)
      go("patrol")
    end
  elseif step == "patrol" then
    if dt == 300 then
      check("it patrols", mm:read_u8(0x27ED) == 0 and (hunter_x(mm) ~= st.x or mm:read_u8(0x27E4) ~= st.y))
      go("ping1")
    end
  elseif step == "ping1" then
    -- the sub's ping: pulled a screen nearer, it hunts the sub's room
    if dt == 1 then st.s0 = mm:read_u8(0x27F3) end
    if dt >= 2 and dt < 6 then press() end
    if dt == 12 then
      local s1, r = mm:read_u8(0x27F3), mm:read_u8(0x4310)
      check(string.format("the ping pulls it a screen nearer (%d to %d)", apart(st.s0, sscr), apart(s1, sscr)), apart(s1, sscr) == apart(st.s0, sscr) - 1)
      check("to a room's hub there", r // 2 == s1 and hub[r][1] == hunter_x(mm) and hub[r][2] == mm:read_u8(0x27E4))
      check("it hunts the sub's room", mm:read_u8(0x27ED) == 3 and mm:read_u8(0x4315) == sroom)
    end
    if dt == 300 then
      check(string.format("still far off (%d cells), the dive's music, not the hunt's", mm:read_u8(0x7019)), mm:read_u8(0x27ED) == 3 and mm:read_u8(0x7019) >= 60 and song(mm) == 1)
      go("pingnext")
    end
  elseif step == "pingnext" then
    -- next door, a ping doesn't pull it into the sub's screen
    if dt == 1 then put_room(mm, nroom) end
    if dt >= 4 and dt < 8 then press() end
    if dt == 14 then
      check("next door, the ping doesn't pull it into the sub's screen", mm:read_u8(0x27F3) == nscr)
      go("decoy")
    end
  elseif step == "decoy" then
    -- a decoy at the start, the sub sent far off; the hunter a few rooms
    -- from the decoy goes for it, and is destroyed
    if dt == 1 then put_room(mm, froom); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, 0xFF) end
    if dt >= 2 and dt < 6 then held["P1 Button 2"] = true end
    if dt == 8 then
      check("a decoy dropped", mm:read_u8(0x7050) == 2)
      warp(mm, gx, gy)
    end
    if dt == 12 then put_room(mm, droom); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, 0xFF) end
    if dt > 12 and not st.dheard and mm:read_u8(0x27ED) == 2 then
      st.dheard = true; check(string.format("it hears the decoy (%.1f s) and goes for it", (dt - 12) / 60), mm:read_u8(0x4315) == sroom)
    end
    if dt > 12 and (mm:read_u8(0x7051) + mm:read_u8(0x7052) + mm:read_u8(0x7053)) == 0 then
      if not st.dheard then check("it hears the decoy and goes for it", false) end
      put_f = f
      check(string.format("it reaches the decoy and is destroyed (%.1f s), back far off (%d screens from the sub)", (dt - 12) / 60, apart(mm:read_u8(0x27F3), mm:read_u8(0x27D8))),
        mm:read_u8(0x7050) == 2 and apart(mm:read_u8(0x27F3), mm:read_u8(0x27D8)) >= 5)
      go("sonar")
    end
    if dt > 12 + 60 * 60 then check("it reaches the decoy and is destroyed", false); go("sonar") end
  elseif step == "sonar" then
    -- its own sonar, the sub quiet at the start: from the next screen its
    -- bearing (3-4 dots, on its side); from far off, one
    if dt == 1 then warp(mm, sx, sy) end
    if dt == 4 then put_room(mm, nroom); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, nroom); ping_soon(mm); st.np = mm:read_u8(0x7073) end
    if dt > 4 then quiet(mm); mm:write_u8(0x27E6, 0) end
    if dt == 40 then
      local bt, bn, bx, sbx = mm:read_u8(0x7085), mm:read_u8(0x70E8), mm:read_u8(0x70E0), mm:read_u8(0x27C4)
      local side = (nscr > sscr) and bx > sbx + 4 or (nscr < sscr) and bx < sbx - 4
      check(string.format("from the next screen, its ping shows its bearing (%d dots, on its side)", bn), mm:read_u8(0x7073) == st.np + 1 and bt > 0 and bn >= 3 and side)
      put_room(mm, froom); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, froom); ping_soon(mm); mm:write_u8(0x7085, 0)
    end
    if dt == 80 then
      check(string.format("from far off, one dot (%d)", mm:read_u8(0x70E8)), mm:read_u8(0x7085) > 0 and mm:read_u8(0x70E8) == 1)
      go("close")
    end
  elseif step == "close" then
    -- up close (held still): seen, no ping, no engine
    if dt == 1 then
      mm:write_u8(0x27F1, 0)
      mm:write_u8(0x27E3, cx % 256); mm:write_u8(0x70C1, cx // 256); mm:write_u8(0x27E4, cy)
      mm:write_u8(0x27E5, 0xFF); put_f = f
    end
    if dt > 1 and dt < 40 then mm:write_u8(0x27E6, 0) end
    if dt == 30 then check("seen up close (no ping, no engine)", mm:read_u8(0x27F1) > 0) end
    if dt == 40 then go("chase") end
  elseif step == "chase" then
    -- in the sub's screen, its ping finds the sub: it hunts, sees it, and
    -- comes straight for it (the chase, the hunt's music); the sub's ping
    -- ring shows it; then the sub sent far off: out of sight, back to its
    -- path
    if dt == 1 then put_room(mm, oroom); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, oroom); ping_soon(mm); mm:write_u8(0x27F1, 0) end
    if dt > 1 and not st.ringp then quiet(mm) end
    if dt > 1 and not st.found and mm:read_u8(0x27ED) == 3 then st.found = true; check("in the sub's screen its ping finds the sub: it hunts", true) end
    if dt > 1 and not st.chase and mm:read_u8(0x27ED) == 1 then
      st.chase = true; st.ringp = f; mm:write_u8(0x27F1, 0)
      check(string.format("it sees the sub and comes straight for it (%.1f s)", (dt - 1) / 60), true)
    end
    if st.chase and not st.music and song(mm) == 2 then st.music = true; check("the hunt's music", true) end
    if st.chase and not st.slow then st.slow = true; check(string.format("the chase slower than the sub flat out (%d frames a cell, the sub's 6.4)", mm:read_u8(0x27E7)), mm:read_u8(0x27E7) >= 8) end
    if st.ringp and f - st.ringp >= 2 and f - st.ringp < 6 then press() end
    if st.ringp and f - st.ringp == 90 then check("the sub's ping ring shows it", mm:read_u8(0x27F1) > 0) end
    if st.ringp and f - st.ringp == 92 then
      st.lx, st.ly = mm:read_u8(0x431B) + 256 * mm:read_u8(0x431C), mm:read_u8(0x431D)
      warp(mm, gx, gy)
    end
    if st.ringp and f - st.ringp > 92 and not st.lost and mm:read_u8(0x27ED) ~= 1 then
      st.lost = true
      local tx, ty = mm:read_u8(0x431B) + 256 * mm:read_u8(0x431C), mm:read_u8(0x431D)
      check(string.format("out of sight, it makes for where it saw the sub last (%d, %d)", tx, ty),
        mm:read_u8(0x27ED) == 3 and tx == st.lx and ty == st.ly and math.abs(tx - sx) + math.abs(ty - sy) <= 2)
    end
    if st.lost and not st.back and mm:read_u8(0x27ED) == 0 then
      st.back = true
      if not st.music then check("the hunt's music", false) end
      local hx, hy = hunter_x(mm), mm:read_u8(0x27E4)
      check(string.format("there, nothing: it patrols (%.1f s)", (f - st.ringp - 92) / 60), math.abs(hx - st.lx) + math.abs(hy - st.ly) <= 1)
      go("dchase")
    end
    if dt > 60 * 60 then
      if not st.found then check("in the sub's screen its ping finds the sub: it hunts", false) end
      if not st.chase then check("it sees the sub and comes straight for it", false) end
      if not st.back then check("there, nothing: it patrols", false) end
      go("dchase")
    end
    if mm:read_u8(0xF0) ~= 0 then check("(caught too soon, in the chase)", false); go("catch") end
  elseif step == "dchase" then
    -- in the chase, a decoy dropped (the sub a few cells off it, still in
    -- sight): at its ping the hunter goes for it, and is destroyed
    if dt == 1 then put_room(mm, froom); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, 0xFF); warp(mm, sx, sy) end
    if dt == 4 then put_room(mm, oroom); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, oroom); ping_soon(mm) end
    if dt > 4 then quiet(mm) end
    if dt > 4 and not st.dc and mm:read_u8(0x27ED) == 1 then st.dc = f end
    if st.dc and f - st.dc >= 1 and f - st.dc < 5 then held["P1 Button 2"] = true end
    -- (held where it is until the decoy pings, the sub a few cells off,
    -- then the sub sent far off)
    if st.dc and f - st.dc == 8 then warp(mm, cx, cy) end
    if st.dc and not st.dgo then mm:write_u8(0x27E6, 0) end
    if st.dc and not st.dgo and mm:read_u8(0x27ED) == 2 then
      st.dgo = true; check(string.format("in the chase, the decoy's ping turns it (%.1f s)", (f - st.dc) / 60), true)
      warp(mm, gx, gy)
    end
    if st.dc and (mm:read_u8(0x7051) + mm:read_u8(0x7052) + mm:read_u8(0x7053)) == 0 and mm:read_u8(0x7050) == 1 then
      if not st.dgo then check("in the chase, the decoy's ping turns it", false) end
      put_f = f
      check(string.format("and it's destroyed at the decoy (%.1f s), the sub not caught", (f - st.dc) / 60), mm:read_u8(0xF0) == 0)
      go("catch")
    end
    if mm:read_u8(0xF0) ~= 0 then check("in the chase, the decoy's ping turns it (caught)", false); go("catch") end
    if dt > 40 * 60 then check("in the chase, the decoy's ping turns it", false); go("catch") end
  elseif step == "catch" then
    -- pinging every 3 seconds from the start: it comes and catches the sub
    if dt == 1 then warp(mm, sx, sy) end
    if dt == 4 then put_room(mm, froom); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, 0xFF) end
    if dt > 4 and (dt - 5) % 180 < 4 then press() end
    if dt > 4 and mm:read_u8(0xF0) ~= 0 then
      check(string.format("pinging every 3 seconds, it comes and catches the sub (%.1f s)", (dt - 5) / 60), true)
      snap()
      check(string.format("never in rock (%d frames)", rock), rock == 0)
      check(string.format("never a jump but when it's put or pulled (%d)", jumps), jumps == 0)
      print(string.format("result %d %d", pass, total)); manager:machine():exit()
    end
    if dt > 90 * 60 then
      check("pinging every 3 seconds, it comes and catches the sub", false)
      check(string.format("never in rock (%d frames)", rock), rock == 0)
      check(string.format("never a jump but when it's put or pulled (%d)", jumps), jumps == 0)
      print(string.format("result %d %d", pass, total)); manager:machine():exit()
    end
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
