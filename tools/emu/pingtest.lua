-- The ping, headless (tools/test_ping.sh): from the title into the cave,
-- ping, screenshots as the ring spreads and fades; drive right and down,
-- ping again. Prints the lit cells (levels 1-3) at each screenshot, and
-- "result <cells ever lit> <frames>".
-- RAM: the map $2200 (40 x 24), the sub $27C4 (x) $27C6 (y), s_ping $27C0.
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

local fields = {}
for tag, port in pairs(manager:machine():ioport().ports) do
  for name, field in pairs(port.fields) do fields[name] = field end
end
local function m() return manager:machine().devices[":maincpu"].spaces["program"] end
local function snap() manager:machine().screens[":screen"]:snapshot() end
local lit = {}
local function count(tag)
  local mm, n = m(), {0, 0, 0}
  for i = 0, 959 do
    local v = mm:read_u8(0x2200 + i)
    local lv = v & 3
    if v > 0 and lv > 0 then n[lv] = n[lv] + 1; lit[i] = true end
  end
  print(string.format("%s: sub (%d, %d), lit L3 %d L2 %d L1 %d, ping %d", tag,
    mm:read_u8(0x27C4), mm:read_u8(0x27C6), n[3], n[2], n[1], mm:read_u8(0x27C0)))
end
-- the plan: {frame, what}
local START, P1, P2 = 200, 260, 620
local SNAPS = {[P1 + 5] = 1, [P1 + 15] = 1, [P1 + 30] = 1, [P1 + 60] = 1, [P1 + 150] = 1, [P2 + 25] = 1, [P2 + 90] = 1, [P2 + 300] = 1}
local f = 0
emu.register_frame_done(function()
  f = f + 1
  local held = {}
  if f >= START and f < START + 4 then held["P1 Button 1"] = true end
  if f >= P1 and f < P1 + 4 then held["P1 Button 1"] = true end
  if f >= P1 + 160 and f < P1 + 300 then held["P1 Right"] = true end
  if f >= P1 + 220 and f < P1 + 330 then held["P1 Down"] = true end
  if f >= P2 and f < P2 + 4 then held["P1 Button 1"] = true end
  if SNAPS[f] then snap(); count(string.format("frame %d", f)) end
  if f == START or f == P2 + 300 then print(string.format("frame %d: frames lost %d", f, m():read_u8(0x213E))) end
  if f == P2 + 310 then
    local n = 0; for _ in pairs(lit) do n = n + 1 end
    print(string.format("result %d %d", n, f)); manager:machine():exit()
  end
  for name, field in pairs(fields) do
    if name:match("^P1 ") then field:set_value(held[name] and 1 or 0) end
  end
end)
