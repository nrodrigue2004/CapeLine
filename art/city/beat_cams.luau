-- beat_cams.luau (gaps138): a storyboard of one mission camera beat's cuts (Shared.CinemaPlan.beat) over its
-- pocket's preview. Adds the cuts' first frames as cams "beatN" (and stand-ins for the hero and Lodestar) to
-- art/export/city/pocket_<layout>.json, written first by art/city/pocket.luau; then art/blender/pocket.py renders
-- every cam. Run: lune run art/city/pocket.luau <layout> && lune run art/city/beat_cams.luau <layout> <mission>
-- <step> [side]  (step: the index in that side's list)
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Config = require("../../src/config")
local PocketLayout = require("../../src/shared/PocketLayout")
local CinemaPlan = require("../../src/shared/CinemaPlan")
local StoryPlan = require("../../src/shared/StoryPlan")

local layout, num, idx = process.args[1], tonumber(process.args[2]), tonumber(process.args[3])
local side = process.args[4] or "hero"
local path = "art/export/city/pocket_" .. layout .. ".json"
local data = serde.decode("json", fs.readFile(path))
local l = PocketLayout.build(Config, 1, layout)
local m = Config.Story.missions[num :: number]
local st = m[side][idx :: number]
local f = l.points[st.focus or "spawn"] or l.points.spawn
local hero = { f[1], f[2] + 2.5, f[3] + 30 }
local speakers = {}
if st.lodestar and l.points[st.lodestar] then
	local p = l.points[st.lodestar]
	speakers.lodestar = { p[1], p[2] - 0.5, p[3] }
end
local seconds = StoryPlan.sceneSeconds(Config, st)
local shots = CinemaPlan.beat(Config, {
	hero = hero,
	focus = { f[1], f[2] - 0.5, f[3] },
	seconds = seconds,
	cues = StoryPlan.sceneTimed(Config, st, side, {}),
	speakers = speakers,
	seed = num + idx,
})
data.cams = {}
local buf = table.create(6, 0)
for i, s in shots do
	CinemaPlan.sample(s, 0.3, buf)
	data.cams[string.format("beat%02d", i)] = { { buf[1], buf[2], buf[3] }, { buf[4], buf[5], buf[6] }, 14.5 }
end
-- stand-ins: the hero (blue) and Lodestar (gold), feet on the floor
local function figure(p: { number }, color: string)
	for _, q in { { 0, 1.5, 2, 3 }, { 0, 4.3, 1.2, 1.2 }, { 0, 3.6, 2, 2 } } do
		table.insert(data.boxes, {
			kind = "prop",
			color = color,
			cx = p[1],
			cy = p[2] + q[2],
			cz = p[3],
			sx = q[3],
			sy = q[4],
			sz = 1,
		})
	end
end
figure({ hero[1], hero[2] - 3, hero[3] }, "beaconGlow")
if speakers.lodestar then
	figure(speakers.lodestar, "sparkGlow")
end
fs.writeFile(path, serde.encode("json", data))
print(#shots .. " cuts over " .. seconds .. " s")
for i, s in shots do
	print(string.format("  %02d %5.1f-%5.1f %s", i, s.t0, s.t1, s.kind))
end
