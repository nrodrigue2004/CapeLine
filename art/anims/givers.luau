-- art/anims/givers.luau: the quest givers' living stand for the street-level preview (gaps128, nate: "npcs in
-- capeline kinda just floating ... at least give them believable idle poses"). Samples Shared.NpcAnim.stand for
-- five givers (their stance seeds from their names, as Controllers.NpcGestures picks them) at a few moments and
-- a gesture layered over it, and writes art/anims/givers.json for art/blender/givers.py.
-- Run: lune run art/anims/givers.luau && $HOME/tools/bpyenv/bin/python art/blender/givers.py
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local NpcAnim = require("../../src/shared/NpcAnim")

-- as NpcGestures.standSeed
local function standSeed(name: string): number
	local h = 7
	for i = 1, #name do
		h = (h * 131 + string.byte(name, i)) % 100003
	end
	return (h % 1000) / 1000
end

local function mix(
	base: { [string]: { number } },
	clip: string,
	f: number,
	w: number
): { [string]: { number } }
	local c = NpcAnim.CLIPS[clip]
	local g = NpcAnim.sample(clip, c.dur * f)
	local out = {}
	for j, a in base do
		out[j] = table.clone(a)
	end
	for j, a in g do
		local b = out[j] or { 0, 0, 0 }
		out[j] = {
			(b[1] or 0) + ((a[1] or 0) - (b[1] or 0)) * w,
			(b[2] or 0) + ((a[2] or 0) - (b[2] or 0)) * w,
			(b[3] or 0) + ((a[3] or 0) - (b[3] or 0)) * w,
			b[4],
		}
	end
	return out
end

local people = { "Gus", "Benny", "Tess", "Nell", "Moth" }
local street = {}
for i, name in people do
	local seed = standSeed("Giver" .. name)
	local t = 3 + i * 2.3
	local pose = NpcAnim.stand(seed, t)
	if i == 2 then
		pose = mix(pose, "mocapWave", 0.4, 1) -- one greets a hero walking up
	end
	table.insert(street, { name = name, stance = NpcAnim.stance(seed), joints = pose })
end

-- the four stances over time (a weight shift included), one row each
local sheet = {}
for k, kind in NpcAnim.STANCES do
	local seed = (k - 1) / 4 + 0.05
	assert(NpcAnim.stance(seed) == kind, kind)
	for _, t in { 0, 2.5, 5.5, 9 } do
		table.insert(sheet, { label = string.format("%s %.1fs", kind, t), joints = NpcAnim.stand(seed, t) })
	end
end

fs.writeFile("art/anims/givers.json", serde.encode("json", { street = street, sheet = sheet }, false))
print("givers", #street, "sheet", #sheet)
