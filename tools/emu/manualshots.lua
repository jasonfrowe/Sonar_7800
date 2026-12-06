-- Screenshots for the manual (tools/make_manual.py --shots), headless: the
-- cave SEED (WORLD: tools/seedworld.py's drawing of it). The title; the
-- first ping at the surface; in a screen with a prize, a ping finding it
-- (then the sub takes it); a ping finding an air pocket; the engine's glow;
-- the hunter shown by a ping; its bearing from the next screen; a decoy
-- pinging; the ending, caught. The hunter's held far off (and quiet) but
-- where it's put; the air's kept at 7 blocks. Snapshots are named
-- (title.png, ping.png ...) in -snapshot_directory; prints "done".
-- RAM: as the tests (tools/emu/huntertest.lua): s_scr $27D8, the warp
-- $27E2, the sub $27C4 / $27C6 (velocity $27C7-$27CA), s_air $707E; the
-- hunter h_wx $27E3 (high $70C1), h_wy $27E4, h_dir $27E5, h_prog $27E6,
-- h_state $27ED, h_ptimer $7071 [2], h_pings $7073; n_room $4310 ...;
-- d_flash $7069 [3]; gover $F0.
local SEED = os.getenv("SEED") or "0427"
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local function shot(name) manager:machine().screens[":screen"]:snapshot(name .. ".png"); print("shot " .. name) end

local SW, SH = 40, 23
local rows = {}
for line in io.lines(os.getenv("WORLD")) do
  if line:sub(1, 1) ~= ";" and #line > 0 then rows[#rows + 1] = line end
end
local W, H = #rows[1], #rows
local COLS = W // SW
local function at(x, y) local r = rows[y + 1]; return r and r:sub(x + 1, x + 1) or "#" end
local function open(x, y) return x >= 0 and y >= 0 and x < W and y < H and at(x, y):match("[%.~PSA]") ~= nil end
local function water(x, y) return x >= 0 and y >= 0 and x < W and y < H and at(x, y) == "." end
local function scr(x, y) return (y // SH) * COLS + x // SW end
local function los(hx, hy, tx, ty)
  local x, y, x1, y1 = hx, hy, tx, ty
  local dx, dy = math.abs(x1 - x), math.abs(y1 - y)
  local stx, sty = x1 >= x and 1 or -1, y1 >= y and 1 or -1
  local err = dx - dy
  while not (x == x1 and y == y1) do
    local e2 = 2 * err
    if e2 > -dy then err = err - dy; x = x + stx end
    if e2 < dx then err = err + dx; y = y + sty end
    if not (x == x1 and y == y1) and not open(x, y) then return false end
  end
  return true
end
-- open water round (x, y) (3 x 3), for the sub
local function roomy(x, y)
  for j = -1, 1 do for i = -1, 1 do if not water(x + i, y + j) then return false end end end
  return true
end
-- a spot for the sub d0-d1 cells from (tx, ty), in its screen, in line
local function near(tx, ty, d0, d1)
  local ox, oy = (tx // SW) * SW, (ty // SH) * SH
  local best
  for y = oy + 2, oy + SH - 3 do
    for x = ox + 2, ox + SW - 3 do
      local d = math.sqrt((x - tx) ^ 2 + (y - ty) ^ 2)
      if d >= d0 and d <= d1 and roomy(x, y) and los(x, y, tx, ty) then
        local s = math.abs(d - (d0 + d1) / 2)
        if not best or s < best[3] then best = {x, y, s} end
      end
    end
  end
  if best then return best[1], best[2] end
end
-- the open cells in a screen, counted (a lively screen has walls)
local function wet(s)
  local ox, oy, n = (s % COLS) * SW, (s // COLS) * SH, 0
  for y = oy, oy + SH - 1 do for x = ox, ox + SW - 1 do if water(x, y) then n = n + 1 end end end
  return n
end

local sx, sy
for y = 0, H - 1 do for x = 0, W - 1 do if at(x, y) == "S" then sx, sy = x, y end end end
-- a prize two screens down or more, a spot 7-12 cells off it, and a spot
-- for the hunter 8-14 cells from the sub's
local px, py, ax, ay, hx, hy
for y = 2 * SH, H - 1 do
  for x = 0, W - 1 do
    if not px and at(x, y) == "P" and wet(scr(x, y)) > 300 and wet(scr(x, y)) < 600 then
      local a, b = near(x, y, 7, 12)
      if a then
        local c, d = near(a, b, 9, 14)
        if c and math.abs(c - x) + math.abs(d - y) > 4 then px, py, ax, ay, hx, hy = x, y, a, b, c, d end
      end
    end
  end
end
-- an air pocket, and a spot 5-9 cells below it
local kx, ky, bx, by
for y = SH, H - 1 do
  for x = 0, W - 1 do
    if not kx and at(x, y) == "A" and scr(x, y) ~= scr(px, py) then
      local a, b = near(x, y, 5, 9)
      if a and b > y then kx, ky, bx, by = x, y, a, b end
    end
  end
end
-- the engine's glow: open water (a screen down or more) with the most rock
-- round it (5 x 5), rock three cells to the right
local gx, gy
do
  local best = 0
  for y = SH + 3, H - 4 do
    for x = 3, W - 6 do
      if y % SH >= 3 and y % SH <= SH - 4 and x % SW >= 3 and x % SW <= SW - 6
        and roomy(x, y) and water(x + 2, y) and not open(x + 3, y) then
        local n = 0
        for j = -2, 2 do for i = -2, 3 do if not open(x + i, y + j) then n = n + 1 end end end
        if n > best then best, gx, gy = n, x, y end
      end
    end
  end
end
-- the next screen (for the bearing): open water in it
local nx, ny
do
  local s = scr(ax, ay)
  local t = (s % COLS == COLS - 1) and s - 1 or s + 1
  local ox, oy = (t % COLS) * SW, (t // COLS) * SH
  for y = oy + 2, oy + SH - 3 do for x = ox + 2, ox + SW - 3 do if not nx and roomy(x, y) then nx, ny = x, y end end end
end
-- far off: open water in the far corner's screen
local fx, fy
do
  local ox, oy = (COLS - 1) * SW, H - SH
  for y = oy + 2, oy + SH - 3 do for x = ox + 2, ox + SW - 3 do if not fx and roomy(x, y) then fx, fy = x, y end end end
end
print(string.format("prize (%d, %d) sub (%d, %d) hunter (%d, %d); pocket (%d, %d) sub (%d, %d); glow (%d, %d); next (%d, %d)",
  px, py, ax, ay, hx, hy, kx, ky, bx, by, gx, gy, nx, ny))

local function warp(mm, x, y)
  mm:write_u8(0x27E2, scr(x, y))
  mm:write_u8(0x27C4, (x % SW) * 4 + 2); mm:write_u8(0x27C6, (y % SH) * 8 + 4)
  for a = 0x27C7, 0x27CA do mm:write_u8(a, 0) end
end
-- the hunter at (x, y), still
local hold = {fx, fy}
local function put(mm, x, y)
  hold = {x, y}
  mm:write_u8(0x27E3, x % 256); mm:write_u8(0x70C1, x // 256); mm:write_u8(0x27E4, y)
  mm:write_u8(0x27E5, 0xFF); mm:write_u8(0x27E6, 0)
  mm:write_u8(0x4310, scr(x, y) * 2 + ((x % SW) >= 20 and 1 or 0)); mm:write_u8(0x4311, 4); mm:write_u8(0x4313, 0)
  mm:write_u8(0x4316, 0); mm:write_u8(0x4317, 0); mm:write_u8(0x27ED, 0); mm:write_u8(0x4315, 0xFF)
end

local f, t0, si, quiet = 0, 0, 1, true
local st = {}
-- the steps: each is called each frame with the frames since it began, and
-- the buttons to hold; true moves on
local steps = {
  function(dt, held) -- the title, its ring
    if f == 150 then
      for i = 0, 3 do m():write_u8(0x6CCB + i, tonumber(SEED:sub(i + 1, i + 1))) end
      m():write_u8(0x6CE4, 0)
    end
    if f == 180 then shot("title") end
    if f >= 200 and f < 204 then held["P1 Button 1"] = true end
    return f == 250
  end,
  function(dt, held) -- the first ping, at the surface
    if dt == 1 then put(m(), fx, fy) end
    if dt >= 20 and dt < 24 then held["P1 Button 1"] = true end
    if dt == 50 then shot("surface") end
    return dt == 60
  end,
  function(dt, held) -- a ping finds a prize; then the sub takes it
    if dt == 1 then warp(m(), ax, ay) end
    if dt >= 30 and dt < 34 then held["P1 Button 1"] = true end
    if dt == 62 then shot("prize") end
    if dt == 70 then warp(m(), px, py) end
    return dt == 120
  end,
  function(dt, held) -- an air pocket
    if dt == 1 then warp(m(), bx, by) end
    if dt >= 30 and dt < 34 then held["P1 Button 1"] = true end
    if dt == 60 then shot("pocket") end
    return dt == 200
  end,
  function(dt, held) -- the engine's glow
    if dt == 1 then warp(m(), gx, gy) end
    if dt >= 20 and dt < 60 then held["P1 Right"] = true end
    if dt == 58 then shot("glow") end
    return dt == 200
  end,
  function(dt, held) -- a ping shows the hunter
    if dt == 1 then warp(m(), ax, ay) end
    if dt == 4 then put(m(), hx, hy) end
    if dt >= 30 and dt < 34 then held["P1 Button 1"] = true end
    if dt == 62 then shot("hunter") end
    return dt == 200
  end,
  function(dt, held) -- from the next screen, the hunter's ping: its bearing
    if dt == 1 then put(m(), nx, ny); st.np = m():read_u8(0x7073) end
    if dt > 4 and not st.bf then quiet = false end
    if not st.bf and m():read_u8(0x7073) ~= st.np then st.bf = dt; quiet = true end
    if st.bf and dt == st.bf + 20 then shot("bearing") end
    return st.bf and dt == st.bf + 40
  end,
  function(dt, held) -- a decoy dropped, the sub moved off: it pings
    if dt == 1 then put(m(), fx, fy); warp(m(), hx, hy) end
    if dt >= 20 and dt < 24 then held["P1 Button 2"] = true end
    if dt == 30 then warp(m(), ax, ay) end
    if not st.df and dt > 30 and (m():read_u8(0x7069) + m():read_u8(0x706A) + m():read_u8(0x706B)) > 0 then st.df = dt end
    if st.df and dt == st.df + 16 then shot("decoy") end
    return st.df and dt == st.df + 40
  end,
  function(dt, held) -- caught: the ending
    if dt == 1 then warp(m(), ax, ay) end
    if dt == 10 then put(m(), ax, ay) end
    if m():read_u8(0xF0) ~= 0 and not st.end_f then st.end_f = dt end
    if st.end_f and dt == st.end_f + 240 then shot("ending") end
    return st.end_f and dt == st.end_f + 250
  end,
}

emu.register_frame_done(function()
  f = f + 1
  local mm, held = m(), {}
  if f > 240 then
    mm:write_u8(0x707E, 220)
    -- the hunter held where it's put; quiet but when it's wanted
    if hold then
      mm:write_u8(0x27E3, hold[1] % 256); mm:write_u8(0x70C1, hold[1] // 256); mm:write_u8(0x27E4, hold[2])
      mm:write_u8(0x27E6, 0); mm:write_u8(0x27E5, 0xFF)
    end
    if quiet then mm:write_u8(0x7071, 200); mm:write_u8(0x7072, 0) end
  end
  if steps[si](f - t0, held) then
    si = si + 1; t0 = f
    if not steps[si] then print("done"); manager:machine():exit() end
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
