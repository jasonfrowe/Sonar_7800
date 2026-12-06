-- The hunter in the sub's screen never gets stuck (tools/test_onscreen.sh):
-- the cave SEED, the sub silent at the start, the hunter put at (HX, HY) in
-- the sub's screen (the water there farthest from the sub by the way
-- through) and made to ping: it must reach the sub within 60 seconds,
-- however the rock lies. The air's kept full.
-- RAM: g_seed $6CCB, t_rand $6CE4, h_wx $27E3 (high byte $70C1), h_wy
-- $27E4, h_dir $27E5, h_prog $27E6, h_n $27E7, h_mode $27E8, h_state
-- $27ED, q_t $706F, h_ptimer $7071; gover (BASIC's k) $F0.
local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local SEED, HX, HY = os.getenv("SEED"), tonumber(os.getenv("HX")), tonumber(os.getenv("HY"))
local f = 0
emu.register_frame_done(function()
  f = f + 1
  local mm = m()
  if f == 150 then
    for i = 0, 3 do mm:write_u8(0x6CCB + i, tonumber(SEED:sub(i + 1, i + 1))) end
    mm:write_u8(0x6CE4, 0)
  end
  fields["P1 Button 1"]:set_value((f >= 200 and f < 204) and 1 or 0)
  if f > 260 then mm:write_u8(0x707E, 250) end
  if f == 300 then
    mm:write_u8(0x27E3, HX % 256); mm:write_u8(0x70C1, HX // 256); mm:write_u8(0x27E4, HY); mm:write_u8(0x27E5, 0xFF)
    mm:write_u8(0x27E6, 0); mm:write_u8(0x27E8, 0); mm:write_u8(0x27ED, 0); mm:write_u8(0x27E7, 20)
    mm:write_u8(0x706F, 70); mm:write_u8(0x7071, 20); mm:write_u8(0x7072, 0)
  end
  if f > 300 and mm:read_u8(0xF0) ~= 0 then
    print(string.format("result caught %.1f", (f - 300) / 60)); manager:machine():exit()
  end
  if f > 300 + 60 * 60 then print("result free 60"); manager:machine():exit() end
end)
