-- The hunter, headless (tools/test_hunter.sh): it starts far from the sub
-- and doesn't hear a ping from the start; it wanders; brought near (a water
-- cell in the start screen, in the open, with a clear line to the sub), a
-- ping draws it (the sound's wave reaches it, a ray catches it: the blip),
-- and it reaches the sub. And the music: the theme on the title, the dive
-- in the shallows (bass and hats: mask $22), the hunt once it has heard.
-- Prints each check and "result <passed> <of>".
-- RAM: s_scr $27D8, h_wx $27E3, h_wy $27E4, h_dir $27E5, h_prog $27E6,
-- h_mode $27E8, h_state $27ED, h_blipt $27F1, h_scr $27F3; gover (BASIC's
-- k) $F0; the music player's mus_on $7100, mus_mask $7102, mus_cur $7183.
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
local function at(x, y) return rows[y + 1]:sub(x + 1, x + 1) end
local function open(x, y) return x >= 0 and y >= 0 and x < #rows[1] and y < #rows and at(x, y):match("[%.P]") ~= nil end
local sx, sy
for y = 0, #rows - 1 do for x = 0, #rows[1] - 1 do if at(x, y) == "S" then sx, sy = x, y end end end
-- near the sub: open water 6-12 cells away in the start screen, a clear
-- straight line to the sub, and room round it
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
          if not (open(cx, cy) or at(cx, cy) == "S") then clear = false end
        end
        if clear then hx, hy = x, y end
      end
    end
  end
end
print(string.format("frame 0: sub at (%d, %d); the hunter will be brought to (%s, %s)", sx, sy, tostring(hx), tostring(hy)))
local pass, total = 0, 0
local function check(name, ok)
  total = total + 1; if ok then pass = pass + 1 end
  print(string.format("check %s: %s", name, ok and "ok" or "FAILED"))
end
local f, step, t0, h0x, h0y, blip, heard, hunted = 0, "title", 0, 0, 0, false, false, false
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
      h0x, h0y = mm:read_u8(0x27E3), mm:read_u8(0x27E4)
      check("the hunter starts in another screen", mm:read_u8(0x27F3) ~= mm:read_u8(0x27D8))
      check("the dive's music, the shallows' voices", song() == 1 and mm:read_u8(0x7102) == 0x22)
      print(string.format("frame %d: the hunter at (%d, %d), screen %d", f, h0x, h0y, mm:read_u8(0x27F3)))
      go("ping1")
    end
  elseif step == "ping1" then
    if dt < 4 then held["P1 Button 1"] = true end
    if dt > 4 and dt < 300 and mm:read_u8(0x27ED) ~= 0 then heard = true end
    if dt == 300 then check("a ping from the start isn't heard", not heard) end
    if dt == 400 then
      heard = false
      local x, y = mm:read_u8(0x27E3), mm:read_u8(0x27E4)
      check("it wanders", x ~= h0x or y ~= h0y)
      print(string.format("frame %d: the hunter at (%d, %d)", f, x, y))
      if hx then
        mm:write_u8(0x27E3, hx); mm:write_u8(0x27E4, hy); mm:write_u8(0x27E5, 0xFF)
        mm:write_u8(0x27E6, 0); mm:write_u8(0x27E8, 0)
      end
      go("ping2")
    end
  elseif step == "ping2" then
    if dt >= 30 and dt < 34 then held["P1 Button 1"] = true end
    if dt > 34 and not heard and mm:read_u8(0x27ED) == 1 then
      heard = true; check("a ping nearby is heard", true)
      print(string.format("frame %d: heard, %d frames after the ping", f, dt - 30))
    end
    if dt > 34 and mm:read_u8(0x27F1) > 0 and not blip then blip = true; snap() end
    if heard and not hunted and song() == 2 then
      hunted = true; check("the hunt's music once it's heard", true)
      print(string.format("frame %d: the hunt's music, voices $%02X", f, mm:read_u8(0x7102)))
    end
    if mm:read_u8(0xF0) ~= 0 then
      if not hunted then check("the hunt's music once it's heard", false) end
      check("a ray catches it (the blip)", blip)
      check("it reaches the sub", true)
      print(string.format("frame %d: caught, %d frames after the ping", f, dt - 30)); snap()
      print(string.format("result %d %d", pass, total)); manager:machine():exit()
    elseif dt > 900 then
      if not heard then check("a ping nearby is heard", false) end
      check("a ray catches it (the blip)", blip)
      check("it reaches the sub", false)
      print(string.format("result %d %d", pass, total)); manager:machine():exit()
    end
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
