-- The hunter, headless (tools/test_hunter.sh). It starts far from the sub
-- and doesn't hear a ping from the start; it wanders. A decoy dropped at
-- the start (the sub sent to another screen) pings, and the hunter, 20-30
-- cells away by water, hears it and goes to it. Then near the sub, a ping
-- it hears, as an ambush (forced, so it's tested each time): silent (the
-- dive's music plays on), it stops short and waits; the engine (the stick
-- held) wakes it: the chase (the hunt's music), and it reaches the sub. And
-- the music: the theme on the title, the dive in the shallows (bass and
-- hats: mask $22). Prints each check and "result <passed> <of>".
-- Also: it's seen up close (3 cells, no ping, no engine), a ping's ring
-- shows it, and a spent decoy comes back aboard. And its own sonar: the sub
-- silent, it pings; in the next screen it finds nobody and moves on; in the
-- sub's screen its ping finds the sub (it shows, and chases); the sub's own
-- ping breaks the silence. And getting away: tracked, the sub off to a far
-- screen with the engine running, the hunter loses the trail and the dive's
-- music comes back. (h_pings $7073, q_t $706F, h_ptimer $7071 [2],
-- h_tx $27EB.)
-- RAM: s_scr $27D8, h_wx $27E3, h_wy $27E4, h_dir $27E5, h_prog $27E6,
-- h_n $27E7, h_mode $27E8, h_state $27ED (0 wander 1 chase 2 ambush),
-- h_blipt $27F1, h_scr $27F3; d_left $7050, d_on $7051 [3]; gover (BASIC's k)
-- $F0; the music player's mus_on $7100, mus_mask $7102, mus_cur $7183.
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
local rows = {}
for line in io.lines(os.getenv("WORLD")) do
  if line:sub(1, 1) ~= ";" and #line > 0 then rows[#rows + 1] = line end
end
local W, H = #rows[1], #rows
local COLS = W // SW
local function at(x, y) return rows[y + 1]:sub(x + 1, x + 1) end
local function swim(x, y) return x >= 0 and y >= 0 and x < W and y < H and at(x, y):match("[%.PS]") ~= nil end
local function open(x, y) return swim(x, y) and at(x, y) ~= "S" end
local sx, sy
for y = 0, H - 1 do for x = 0, W - 1 do if at(x, y) == "S" then sx, sy = x, y end end end
-- by water from the start: a cell 20-30 away (where the hunter waits for
-- the decoy)
local dist, q = {[sx .. "," .. sy] = 0}, {{sx, sy}}
local far
while #q > 0 do
  local c = table.remove(q, 1)
  local d = dist[c[1] .. "," .. c[2]]
  if not far and d >= 20 and d <= 30 and open(c[1], c[2]) and open(c[1] + 1, c[2]) and open(c[1] - 1, c[2]) then far = c end
  for _, o in ipairs({{1, 0}, {-1, 0}, {0, 1}, {0, -1}}) do
    local nx, ny = c[1] + o[1], c[2] + o[2]
    if swim(nx, ny) and not dist[nx .. "," .. ny] then dist[nx .. "," .. ny] = d + 1; q[#q + 1] = {nx, ny} end
  end
end
-- near the sub: open water 6-12 cells away in the start screen, a clear
-- straight line to the sub
local hx, hy
for d = 6, 12 do
  for y = (sy // SH) * SH + 2, (sy // SH) * SH + SH - 2 do
    for x = (sx // SW) * SW + 2, (sx // SW) * SW + SW - 3 do
      if not hx and math.abs(x - sx) + math.abs(y - sy) == d and open(x, y) and open(x + 1, y) and open(x - 1, y) then
        local clear = true
        local n = math.max(math.abs(x - sx), math.abs(y - sy))
        for i = 1, n - 1 do
          local cx = math.floor(sx + (x - sx) * i / n + 0.5)
          local cy = math.floor(sy + (y - sy) * i / n + 0.5)
          if not swim(cx, cy) then clear = false end
        end
        if clear then hx, hy = x, y end
      end
    end
  end
end
-- another screen for the sub while the decoy works: open water in the
-- screen east of the start (west, at the world's east edge)
local ax, ay
local acol = sx // SW + 1
if acol >= W // SW then acol = sx // SW - 1 end
for y = (sy // SH) * SH + 2, (sy // SH) * SH + SH - 2 do
  for x = acol * SW + 4, acol * SW + SW - 5 do
    if not ax and open(x, y) and open(x - 1, y) and open(x + 1, y) then ax, ay = x, y end
  end
end
-- in the sub's screen, 22-34 cells from it, or nearer if there's no such
-- water (for the hunter's own ping: far enough that, the engine off, the
-- trail's lost before it gets there, quick as it is in the sub's screen)
local fx2, fy2
for _, d in ipairs({22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 21, 20, 19, 18, 17, 16, 15, 14, 13, 12}) do
  for y = (sy // SH) * SH + 2, (sy // SH) * SH + SH - 2 do
    for x = (sx // SW) * SW + 2, (sx // SW) * SW + SW - 3 do
      if not fx2 and math.abs(x - sx) + math.abs(y - sy) == d and open(x, y) and open(x + 1, y) and open(x - 1, y) then fx2, fy2 = x, y end
    end
  end
end
local np = 0
-- a far screen for the getaway: open water in the world's bottom-left screen
local gx, gy
for y = (H // SH - 1) * SH + 2, H - 3 do
  for x = 3, SW - 4 do
    if not gx and open(x, y) and open(x - 1, y) and open(x + 1, y) and open(x - 2, y) and open(x + 2, y) then gx, gy = x, y end
  end
end
print(string.format("frame 0: sub at (%d, %d); the decoy's hunter at (%s, %s); the near hunter at (%s, %s)",
  sx, sy, tostring(far and far[1]), tostring(far and far[2]), tostring(hx), tostring(hy)))
local pass, total = 0, 0
local function check(name, ok)
  total = total + 1; if ok then pass = pass + 1 end
  print(string.format("check %s: %s", name, ok and "ok" or "FAILED"))
end
-- the hunter's world column is 16-bit ($27E3, high byte $70C1)
local function hunter_x(mm) return mm:read_u8(0x27E3) + 256 * mm:read_u8(0x70C1) end
local function put_hunter(mm, x, y)
  mm:write_u8(0x27E3, x % 256); mm:write_u8(0x70C1, x // 256); mm:write_u8(0x27E4, y); mm:write_u8(0x27E5, 0xFF)
  mm:write_u8(0x27E6, 0); mm:write_u8(0x27E8, 0); mm:write_u8(0x27ED, 0); mm:write_u8(0x27E7, 20)
end
local f, step, t0, h0x, h0y = 0, "title", 0, 0, 0
local heard, near, waited, struck, hunted, blip, pinged = false, false, false, false, false, false, false
local lost, again, freed, calm = false, false, false, false
local tfree = 0
local hs0, d80 = 0, 0
emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  local dt = f - t0
  local function go(s) step = s; t0 = f end
  local function song() return mm:read_u8(0x7100) ~= 0 and mm:read_u8(0x7183) or -1 end
  if step == "title" then
    if f == 150 then check("the theme on the title", song() == 0) end
    if f >= 200 and f < 204 then held["P1 Button 1"] = true end
    if f == 240 then
      h0x, h0y = hunter_x(mm), mm:read_u8(0x27E4)
      check("the hunter starts in another screen", mm:read_u8(0x27F3) ~= mm:read_u8(0x27D8))
      check("the dive's music, the shallows' voices", song() == 1 and mm:read_u8(0x7102) == 0x22)
      go("ping1")
    end
  elseif step == "ping1" then
    if dt < 4 then held["P1 Button 1"] = true end
    -- the ping pulls it a screen nearer (columns plus rows)
    local function apart(a, b) return math.abs(a % COLS - b % COLS) + math.abs(a // COLS - b // COLS) end
    if dt == 1 then hs0 = mm:read_u8(0x27F3) end
    if dt == 10 then
      local s0, s1, sub = hs0, mm:read_u8(0x27F3), mm:read_u8(0x27D8)
      check(string.format("the ping pulls it a screen nearer (%d to %d screens off)", apart(s0, sub), apart(s1, sub)), apart(s1, sub) == apart(s0, sub) - 1)
      local hx2, hy2 = hunter_x(mm), mm:read_u8(0x27E4)
      check("into open water", swim(hx2, hy2))
    end
    if dt > 4 and dt < 300 and mm:read_u8(0x27ED) ~= 0 then heard = true end
    if dt == 300 then
      check("a ping from the start isn't heard", not heard)
      check("but it gives the hunter a direction (the sub's screen)", mm:read_u8(0x707A) == (sy // SH) * COLS + sx // SW or mm:read_u8(0x27F3) == (sy // SH) * COLS + sx // SW)
    end
    if dt == 400 then
      check("it wanders", hunter_x(mm) ~= h0x or mm:read_u8(0x27E4) ~= h0y)
      go("pingnext")
    end
  elseif step == "pingnext" then
    -- the hunter in the next screen: a ping doesn't pull it into the sub's
    if dt == 1 then put_hunter(mm, ax, ay) end
    if dt >= 10 and dt < 14 then held["P1 Button 1"] = true end
    if dt == 16 then
      check("next door, the ping doesn't pull it into the sub's screen", mm:read_u8(0x27F3) == (ay // SH) * COLS + ax // SW)
      put_hunter(mm, 0, 0); mm:write_u8(0x27E7, 255)
    end
    if dt == 40 then go("decoy") end
  elseif step == "decoy" then
    -- a decoy at the start; the sub off to the next screen; the hunter
    -- 20-30 cells from the decoy by water
    if dt < 4 then held["P1 Button 2"] = true end
    if dt == 10 then
      check("a decoy dropped", mm:read_u8(0x7050) == 2 and (mm:read_u8(0x7051) + mm:read_u8(0x7052) + mm:read_u8(0x7053)) == 1)
      mm:write_u8(0x27E2, (ay // SH) * COLS + ax // SW)
      mm:write_u8(0x27C4, (ax % SW) * 4 + 2); mm:write_u8(0x27C6, (ay % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
      put_hunter(mm, far[1], far[2]); heard = false
    end
    if dt > 12 and not heard and mm:read_u8(0x27ED) ~= 0 then
      heard = true; check("the hunter hears the decoy", true)
      print(string.format("frame %d: heard the decoy %d frames after the drop (%s)", f, dt, mm:read_u8(0x27ED) == 1 and "the chase" or "an ambush"))
    end
    local hd = math.abs(hunter_x(mm) - sx) + math.abs(mm:read_u8(0x27E4) - sy)
    if heard and not near and hd <= 7 then
      near = true; check("it goes to the decoy", true)
      print(string.format("frame %d: the hunter %d cells from the decoy", f, hd))
    end
    if dt == 900 then
      if not heard then check("the hunter hears the decoy", false) end
      if not near then check("it goes to the decoy", false) end
    end
    if dt > 900 and mm:read_u8(0x7051) + mm:read_u8(0x7052) + mm:read_u8(0x7053) == 0 then
      check("a spent decoy is gone for good (2 left)", mm:read_u8(0x7050) == 2)
      go("boom")
    end
  elseif step == "boom" then
    -- a decoy the hunter reaches: it's destroyed, and comes back far away
    -- (dropped where the sub is, in the next screen; the sub then back to
    -- the start, and the hunter put beside the decoy)
    if dt < 4 then held["P1 Button 2"] = true end
    if dt == 6 then
      mm:write_u8(0x27E2, (sy // SH) * COLS + sx // SW)
      mm:write_u8(0x27C4, (sx % SW) * 4 + 2); mm:write_u8(0x27C6, (sy % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt == 10 then put_hunter(mm, ax + 1, ay); mm:write_u8(0x27E7, 255) end
    if dt == 20 then
      local hs = mm:read_u8(0x27F3)
      local d = math.abs(hunter_x(mm) - sx) + math.abs(mm:read_u8(0x27E4) - sy)
      check("the hunter on a decoy is destroyed, and comes back far away", d > 40 and (mm:read_u8(0x7051) + mm:read_u8(0x7052) + mm:read_u8(0x7053)) == 0)
      check("one decoy left", mm:read_u8(0x7050) == 1)
      print(string.format("frame %d: the hunter back at (%d, %d), screen %d, %d cells away", f, hunter_x(mm), mm:read_u8(0x27E4), hs, d))
      go("close")
    end
  elseif step == "close" then
    -- up close: the sub at the start, the hunter 3 cells off, held still
    if dt == 1 then
      mm:write_u8(0x27E2, (sy // SH) * COLS + sx // SW)
      mm:write_u8(0x27C4, (sx % SW) * 4 + 2); mm:write_u8(0x27C6, (sy % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
      mm:write_u8(0x27F1, 0)
    end
    if dt >= 4 and dt < 60 then put_hunter(mm, sx + 3, sy); mm:write_u8(0x27E7, 255) end
    if dt == 40 then check("it's seen up close (no ping, no engine)", mm:read_u8(0x27F1) > 0); snap() end
    if dt == 60 then put_hunter(mm, 0, 0); mm:write_u8(0x27E7, 255) end
    if dt == 140 then go("farping") end
  elseif step == "farping" then
    -- its ping from the far corner: one dot of bearing
    if dt == 1 then put_hunter(mm, gx, gy); mm:write_u8(0x706F, 70); mm:write_u8(0x7071, 20); mm:write_u8(0x7072, 0) end
    if dt == 40 then
      check(string.format("its ping from far off: one dot of bearing (%d)", mm:read_u8(0x70E8)), mm:read_u8(0x7085) > 0 and mm:read_u8(0x70E8) == 1)
      put_hunter(mm, 0, 0); mm:write_u8(0x27E7, 255); mm:write_u8(0x7085, 0)
    end
    if dt == 60 then go("sonar") end
  elseif step == "sonar" then
    -- the sub silent at the start; the hunter in the next screen, about to
    -- ping (the silence and its timer set, not waited for)
    local function soon() mm:write_u8(0x706F, 70); mm:write_u8(0x7071, 20); mm:write_u8(0x7072, 0) end
    if dt == 1 then put_hunter(mm, ax, ay); soon(); np = mm:read_u8(0x7073) end
    if dt == 40 then
      check("the sub silent, the hunter pings", mm:read_u8(0x7073) == np + 1)
      -- its bearing: two dots by the sub, on its side (east of the sub, or
      -- west)
      local bt, bx, sbx = mm:read_u8(0x7085), mm:read_u8(0x70E0), mm:read_u8(0x27C4)
      local side = (acol > sx // SW) and bx > sbx + 4 or (acol < sx // SW) and bx < sbx - 4
      check("its ping from the next screen shows its bearing (dots on its side)", bt > 0 and side)
      check(string.format("from the next screen, 3 or 4 dots (%d)", mm:read_u8(0x70E8)), mm:read_u8(0x70E8) >= 3)
      snap()
      local tx = mm:read_u8(0x27EB)
      check("its screen empty, it moves on (a target in another screen)", mm:read_u8(0x27ED) == 0 and tx // SW ~= ax // SW)
      print(string.format("frame %d: from screen column %d it heads for column %d", f, ax // SW, tx // SW))
      -- now in the sub's screen, away from it
      mm:write_u8(0x27F1, 0); put_hunter(mm, fx2, fy2); soon(); np = mm:read_u8(0x7073)
    end
    if dt == 80 then
      check("in the sub's screen, its ping finds the sub (it tracks it)", mm:read_u8(0x7073) == np + 1 and mm:read_u8(0x27ED) == 3)
      check("it shows itself", mm:read_u8(0x27F1) > 0); snap()
      np = mm:read_u8(0x7073)
    end
    -- the engine off (no input), in the sub's screen: it keeps the trail
    -- and comes (its fixes don't need the engine there); moved off before
    -- it gets there
    if dt == 80 then d80 = math.abs(hunter_x(mm) - sx) + math.abs(mm:read_u8(0x27E4) - sy) end
    if dt > 80 and not lost then
      local d = math.abs(hunter_x(mm) - sx) + math.abs(mm:read_u8(0x27E4) - sy)
      if mm:read_u8(0x27ED) ~= 3 then
        lost = true; check("the engine off, in the sub's screen it keeps the trail", false)
      elseif d <= 4 then
        lost = true; again = true
        check(string.format("the engine off, in the sub's screen it keeps the trail and comes (%d cells to %d in %.1f s)", d80, d, (dt - 80) / 60), true)
        put_hunter(mm, 0, 0); mm:write_u8(0x27E7, 255)
      end
    end
    if dt == 600 then
      if not lost then check("the engine off, in the sub's screen it keeps the trail and comes", false) end
      put_hunter(mm, 0, 0); mm:write_u8(0x27E7, 255)
      mm:write_u8(0x706F, 70)
    end
    if dt >= 610 and dt < 614 then held["P1 Button 1"] = true end
    if dt == 620 then check("the sub's ping breaks the silence", mm:read_u8(0x706F) < 5) end
    if dt == 720 then go("escape") end
  elseif step == "escape" then
    -- found again (its ping, set close), then the sub far off, the engine on
    local function soon() mm:write_u8(0x706F, 70); mm:write_u8(0x7071, 20); mm:write_u8(0x7072, 0) end
    if dt == 1 then put_hunter(mm, fx2, fy2); soon() end
    if dt == 60 then
      check("tracked again", mm:read_u8(0x27ED) == 3)
      mm:write_u8(0x27E2, (gy // SH) * COLS + gx // SW)
      mm:write_u8(0x27C4, (gx % SW) * 4 + 2); mm:write_u8(0x27C6, (gy % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt > 60 then held[(dt // 8) % 2 == 0 and "P1 Left" or "P1 Right"] = true end
    if dt > 60 and not freed and mm:read_u8(0x27ED) ~= 3 then
      freed = true; tfree = f; check("the sub far off, it loses the trail (engine on)", true)
      print(string.format("frame %d: the trail lost %d frames after the sub got away", f, dt - 60))
      put_hunter(mm, 0, 0); mm:write_u8(0x27E7, 255)
    end
    if freed and not calm and song() == 1 then
      calm = true
      check(string.format("the hunt lingers (%.1f s), then the dive's music comes back", (f - tfree) / 60), f - tfree >= 420 and f - tfree <= 620)
    end
    if dt == 900 then
      if not freed then check("the sub far off, it loses the trail (engine on)", false) end
      if not calm then check("the hunt lingers, then the dive's music comes back", false) end
    end
    if dt == 920 then go("near") end
  elseif step == "near" then
    -- the sub back at the start, the hunter near it; a ping
    if dt == 1 then
      mm:write_u8(0x27E2, (sy // SH) * COLS + sx // SW)
      mm:write_u8(0x27C4, (sx % SW) * 4 + 2); mm:write_u8(0x27C6, (sy % SH) * 8 + 4)
      for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
    end
    if dt == 4 then put_hunter(mm, hx, hy); heard = false; mm:write_u8(0x27F1, 0) end
    if dt >= 30 and dt < 34 then held["P1 Button 1"] = true end
    if dt == 34 then pinged = true end
    if dt > 34 and not heard and mm:read_u8(0x27ED) ~= 0 then
      -- heard: an ambush, forced
      -- (and the hunt's music's linger, BASIC's u at $FA, cleared: the
      -- coin may have chosen the chase for a frame, and the music seen it)
      heard = true; mm:write_u8(0x27ED, 2); mm:write_u8(0x27E7, 11); mm:write_u8(0xFA, 0)
      check("a ping nearby is heard", true)
      go("ambush")
    end
    if dt > 400 then check("a ping nearby is heard", false); print(string.format("result %d %d", pass, total)); manager:machine():exit() end
  elseif step == "ambush" then
    if dt == 60 then check("the ambush is silent (the dive plays on)", song() == 1) end
    if not waited and mm:read_u8(0x27ED) == 2 and mm:read_u8(0x27E5) == 0xFF and dt > 20 then
      waited = true; check("it stops short and waits", true)
      print(string.format("frame %d: the ambush waits, %d cells from the sub", f, math.abs(hunter_x(mm) - sx) + math.abs(mm:read_u8(0x27E4) - sy)))
    end
    if waited and dt > 120 then
      -- the engine: the stick held, back and forth
      held[(dt // 8) % 2 == 0 and "P1 Left" or "P1 Right"] = true
      if not struck and mm:read_u8(0x27ED) == 3 then struck = true; check("the engine wakes it: it strikes, tracking the engine", true) end
    end
    if struck and not hunted and song() == 2 then hunted = true; check("the hunt's music", true) end
    if mm:read_u8(0xF0) ~= 0 then
      if not waited then check("it stops short and waits", false) end
      if not struck then check("the engine wakes it: it strikes, tracking the engine", false) end
      if not hunted then check("the hunt's music", false) end
      if not blip then check("the ping's ring shows it", false) end
      check("it reaches the sub", true)
      print(string.format("frame %d: caught", f)); snap()
      print(string.format("result %d %d", pass, total)); manager:machine():exit()
    elseif dt > 1500 then
      if not waited then check("it stops short and waits", false) end
      if not struck then check("the engine wakes it: it strikes, tracking the engine", false) end
      check("it reaches the sub", false)
      print(string.format("result %d %d", pass, total)); manager:machine():exit()
    end
  end
  -- (after the near ping, whatever the step: the ring shows it)
  if pinged and not blip and mm:read_u8(0x27F1) > 0 then
    blip = true; check("the ping's ring shows it", true); snap()
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
