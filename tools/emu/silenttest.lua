-- A silent sub can hide a while, not for ever (tools/test_silent.sh): the cave SEED,
-- the sub still and silent at the start (the air kept full), the hunter
-- from its own start: it must catch the sub within LIMIT seconds. All
-- through, it's never in rock and never jumps a cell (nobody pings, so
-- nothing tells it where the sub is). Prints "result caught <s> <rock> <jumps>" or "result
-- free <s> <rock> <jumps>".
-- RAM: g_seed $6CCB, t_rand $6CE4; h_wx $27E3 (high $70C1), h_wy $27E4;
-- s_air $707E; gover (BASIC's k) $F0.
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local SEED, LIMIT = os.getenv("SEED"), tonumber(os.getenv("LIMIT") or "180")
local rows = {}
for line in io.lines(os.getenv("WORLD")) do if line:sub(1, 1) ~= ";" and #line > 0 then rows[#rows + 1] = line end end
local function open(x, y)
  local r = rows[y + 1]
  return r ~= nil and r:sub(x + 1, x + 1):match("[%.~PSA]") ~= nil
end
local f, rock, jumps, px, py = 0, 0, 0, nil, nil
emu.register_frame_done(function()
  f = f + 1
  local mm = m()
  if f == 150 then
    for i = 0, 3 do mm:write_u8(0x6CCB + i, tonumber(SEED:sub(i + 1, i + 1))) end
    mm:write_u8(0x6CE4, 0)
  end
  fields["P1 Button 1"]:set_value((f >= 200 and f < 204) and 1 or 0)
  if f > 260 then
    mm:write_u8(0x707E, 250)
    local hx, hy = mm:read_u8(0x27E3) + 256 * mm:read_u8(0x70C1), mm:read_u8(0x27E4)
    if not open(hx, hy) then rock = rock + 1 end
    if px and math.abs(hx - px) + math.abs(hy - py) > 1 then jumps = jumps + 1 end
    px, py = hx, hy
    if mm:read_u8(0xF0) ~= 0 then
      print(string.format("result caught %.1f %d %d", (f - 260) / 60, rock, jumps)); manager:machine():exit()
    end
    if f > 260 + LIMIT * 60 then
      print(string.format("result free %d %d %d", LIMIT, rock, jumps)); manager:machine():exit()
    end
  end
end)
