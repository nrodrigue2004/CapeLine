-- titan_rows: the giant robot's look, rig and poses as JSON for art/blender/titan_preview.py
--   lune run art/blender/titan_rows.luau > /tmp/titan_rows.json
local serde = require("@lune/serde")
local Config = require("../../src/config")
local BossPose = require("../../src/shared/BossPose")
local def = Config.Boss.bosses.RustjawPrime
local set = BossPose.SETS.RustjawPrime
local function last(name: string)
	local c = set.clips[name]
	return BossPose.sample(c, c.dur)
end
local beam = BossPose.add(last("hunch"), BossPose.attack("RustjawPrime", "CutterBeam", 1.6, 1.6) :: any, 1)
print(serde.encode("json", {
	rig = Config.BossArt.RustjawPrime.rig,
	look = Config.TitanLook.RustjawPrime,
	objectives = def.objectives.list,
	grow = def.grow,
	poses = { hunch = last("hunch"), crawl = last("crawl"), beam = beam },
}))
