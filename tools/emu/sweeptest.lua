-- The hunter's search, headless (tools/test_sweep.sh): a dive with no input
-- at all (the sub silent). The hunter starts pinging after the silence,
-- roams screen by screen (the one it saw longest ago next), pinging as
-- it comes into each, and finds the sub (its ping in the sub's screen: it
-- tracks the sub) within 5 minutes (how long it takes, against the air, is
-- the balance). Only the air is poked (kept full, so the dive doesn't end
-- first: the time to find the sub, against the air's 10 minutes, is
-- printed). Prints each ping
-- and "result <pings> <screens searched> <found: 1/0> <seconds>".
-- RAM: h_pings $7073, h_scr $27F3, h_state $27ED, gover (BASIC's k) $F0.
-- the cave: seed SEED (default 0427; tools/seedworld.py draws it for WORLD),
-- set on the title before fire (g_seed $6D52, t_rand $6D68 0)
local SEED = os.getenv("SEED") or "0427"
do
  local sf = 0
  emu.register_frame_done(function()
    sf = sf + 1
    if sf == 150 then
      local mm = manager:machine().devices[":maincpu"].spaces["program"]
      for i = 0, 3 do mm:write_u8(0x6D52 + i, tonumber(SEED:sub(i + 1, i + 1))) end
      mm:write_u8(0x6D68, 0)
    end
  end)
end

local b1
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do if name == "P1 Button 1" then b1 = field end end
end
local f, last, screens, nscr = 0, 0, {}, 0
local heardat, audible = nil, 0
emu.register_frame_done(function()
  f = f + 1
  local mm = manager:machine().devices[":maincpu"].spaces["program"]
  b1:set_value((f >= 200 and f < 204) and 1 or 0)
  if f < 204 then return end
  mm:write_u8(0x707E, 250)
  -- (its ping heard: the sound's volume, BASIC's r, $F7)
  if heardat and f == heardat + 3 then
    if mm:read_u8(0xF7) > 0 then audible = audible + 1 end
    heardat = nil
  end
  local n = mm:read_u8(0x7073)
  if n ~= last then
    last = n; heardat = f
    local sc = mm:read_u8(0x27F3)
    if not screens[sc] then screens[sc] = true; nscr = nscr + 1 end
    print(string.format("ping %d: %.1f s into the dive, in screen %d", n, (f - 204) / 60, sc))
  end
  local st = mm:read_u8(0x27ED)
  local found = st == 1 or st == 3
  if found or mm:read_u8(0xF0) ~= 0 or f > 204 + 600 * 60 then
    print(string.format("audible %d of %d", audible, last))
    print(string.format("result %d %d %d %.0f", last, nscr, found and 1 or 0, (f - 204) / 60))
    manager:machine():exit()
  end
end)
