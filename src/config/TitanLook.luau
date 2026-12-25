-- TitanLook: what Fx.TitanFx puts on the giants over their meshes (nate 2026-12-25: "The design and attacks are poop"; the
-- approved look: "dark, rusted, hunched junk titan, molten core"). Pure data. Rustjaw Prime's uploaded meshes are bright
-- car paint, and new meshes cannot be uploaded from the cloud, so until nate imports the redesigned set
-- (art/export/Bosses4.fbx, Config.BossArt4; then `parts` here are not drawn) the shipped look is those meshes darkened
-- (`tint`), hunched (Shared.BossPose's `hunch`), and dressed with these parts: a boiler hump with smoke stacks, torn
-- plates, cables, a furnace grate, the chest plate and the arm cannon that can be torn off.
-- parts: { seg, shape, size, at, rot, color, mat, role?, part? }: offsets in the look's own studs from the feet (x right,
-- y up, z back; a boss faces -z), rot in degrees; role "glow" is Neon in the phase colour; part: the Config.Boss
-- objective it goes with (it flies off with it). art/blender/titan_preview.py renders them.
local IRON = { 44, 40, 42 }
local RUST = { 96, 54, 34 }
local BURNT = { 62, 40, 32 }
local SOOT = { 26, 25, 28 }
local STEEL = { 86, 84, 88 }

local function row(
	seg: string,
	shape: string,
	size: { number },
	at: { number },
	rot: { number }?,
	color: { number }?,
	mat: string?,
	extra: { [string]: any }?
): { [string]: any }
	local r: { [string]: any } = {
		seg = seg,
		shape = shape,
		size = size,
		at = at,
		rot = rot or { 0, 0, 0 },
		color = color or IRON,
		mat = mat or "CorrodedMetal",
	}
	for k, v in extra or {} do
		r[k] = v
	end
	return r
end
local GLOW = { role = "glow" }
local PLATE = { part = "chestPlate" }
local PLATE_GLOW = { part = "chestPlate", role = "glow" }
local GUN = { part = "armCannon" }
local GUN_GLOW = { part = "armCannon", role = "glow" }

local parts = {
	-- the hump: a riveted boiler across its back, hoops round it, a glowing seam, soot-black end caps
	row("Body", "Cylinder", { 40, 30, 30 }, { 0, 88, 17 }, nil, BURNT),
	row("Body", "Cylinder", { 3, 32.4, 32.4 }, { -11, 88, 17 }, nil, IRON),
	row("Body", "Cylinder", { 3, 32.4, 32.4 }, { 11, 88, 17 }, nil, IRON),
	row("Body", "Cylinder", { 1.2, 31, 31 }, { 0, 88, 17 }, nil, nil, nil, GLOW),
	row("Body", "Cylinder", { 44, 20, 20 }, { 0, 88, 17 }, nil, SOOT),
	-- three smoke stacks leaning back out of it, their mouths alight
	row("Body", "Cylinder", { 40, 9, 9 }, { -13, 113, 25 }, { 16, 0, 82 }, IRON),
	row("Body", "Cylinder", { 52, 11, 11 }, { 3, 117, 28 }, { 18, 0, 92 }, RUST),
	row("Body", "Cylinder", { 32, 8, 8 }, { 16, 107, 24 }, { 14, 0, 100 }, IRON),
	row("Body", "Cylinder", { 1.4, 9.6, 9.6 }, { -10.4, 132, 30.6 }, { 16, 0, 82 }, nil, nil, GLOW),
	row("Body", "Cylinder", { 1.4, 11.6, 11.6 }, { 2, 141.4, 36 }, { 18, 0, 92 }, nil, nil, GLOW),
	row("Body", "Cylinder", { 1.4, 8.6, 8.6 }, { 13.4, 122.4, 27.8 }, { 14, 0, 100 }, nil, nil, GLOW),
	-- torn plates hung over the shoulders like a collar
	row("Body", "Block", { 26, 3, 24 }, { -29, 97, 2 }, { 6, 8, 24 }, RUST),
	row("Body", "Block", { 26, 3, 24 }, { 29, 97, 2 }, { 6, -8, -24 }, BURNT),
	row("Body", "Wedge", { 3, 14, 13 }, { -42, 90, -2 }, { 0, 0, 34 }, IRON),
	row("Body", "Wedge", { 3, 16, 12 }, { 43, 89, 6 }, { 0, 180, -30 }, IRON),
	row("Body", "Block", { 15, 2.6, 16 }, { -20, 101, 12 }, { -14, 20, 10 }, IRON),
	row("Body", "Block", { 13, 2.6, 18 }, { 21, 101, 11 }, { -12, -24, -14 }, RUST),
	-- the belly: a furnace grate, fire behind the bars
	row("Body", "Block", { 26, 8, 1 }, { 0, 57, -15.4 }, nil, nil, nil, GLOW),
	row("Body", "Block", { 2.4, 11, 2.4 }, { -10, 57, -16.4 }, { 0, 0, 4 }, SOOT, "Metal"),
	row("Body", "Block", { 2.4, 11, 2.4 }, { -3.4, 57, -16.4 }, { 0, 0, -3 }, SOOT, "Metal"),
	row("Body", "Block", { 2.4, 11, 2.4 }, { 3.4, 57, -16.4 }, { 0, 0, 2 }, SOOT, "Metal"),
	row("Body", "Block", { 2.4, 11, 2.4 }, { 10, 57, -16.4 }, { 0, 0, -5 }, SOOT, "Metal"),
	row("Body", "Block", { 34, 4, 4 }, { 0, 51, -14.6 }, { 0, 0, -2 }, IRON),
	-- cables slung from the hump to the arms and the jaw
	row("Body", "Cylinder", { 30, 2.4, 2.4 }, { -22, 78, 20 }, { 0, 26, 40 }, SOOT, "SmoothPlastic"),
	row("Body", "Cylinder", { 32, 2.4, 2.4 }, { 23, 77, 20 }, { 0, -26, -42 }, SOOT, "SmoothPlastic"),
	row("Body", "Cylinder", { 24, 2, 2 }, { -10, 96, 2 }, { 0, 60, 20 }, SOOT, "SmoothPlastic"),
	-- the chest: ribs of scrap round the core's hole
	row("Body", "Block", { 5, 26, 5 }, { -14, 72, -17.4 }, { 0, 0, 10 }, IRON),
	row("Body", "Block", { 5, 26, 5 }, { 14, 72, -17.4 }, { 0, 0, -10 }, IRON),
	row("Body", "Block", { 24, 4, 5 }, { 0, 85.4, -17.6 }, { 0, 0, 3 }, RUST),
	-- the chest plate (torn off: the core lies open)
	row("Body", "Block", { 25, 21, 2.6 }, { 0, 72, -22 }, { 0, 0, -3 }, RUST, nil, PLATE),
	row("Body", "Block", { 28, 3.4, 3.6 }, { 0, 79.4, -22.4 }, { 0, 0, -6 }, IRON, nil, PLATE),
	row("Body", "Block", { 28, 3.4, 3.6 }, { 0, 65, -22.4 }, { 0, 0, 5 }, IRON, nil, PLATE),
	row("Body", "Block", { 3.4, 23, 3.6 }, { -9, 72, -22.6 }, { 0, 0, -4 }, IRON, nil, PLATE),
	row("Body", "Block", { 3.4, 23, 3.6 }, { 9, 72, -22.6 }, { 0, 0, 3 }, IRON, nil, PLATE),
	row("Body", "Block", { 13, 1.4, 0.8 }, { 0, 74, -23.5 }, { 0, 0, -3 }, nil, nil, PLATE_GLOW),
	row("Body", "Block", { 13, 1.4, 0.8 }, { 0, 69.6, -23.5 }, { 0, 0, -3 }, nil, nil, PLATE_GLOW),
	-- the head: a heavy brow over the eyes, a dented crest, a broken horn
	row("Head", "Block", { 29, 6, 9 }, { 0, 105.4, -13 }, { -14, 0, 0 }, SOOT),
	row("Head", "Wedge", { 5, 9, 26 }, { 0, 111, 0 }, { 0, 0, 0 }, IRON),
	row("Head", "Wedge", { 4, 18, 7 }, { -14, 111, -2 }, { 0, 0, 24 }, STEEL, "Metal"),
	row("Head", "Block", { 4, 7, 6 }, { 14.4, 107, -2 }, { 0, 0, -18 }, STEEL, "Metal"),
	row("Jaw", "Block", { 33, 4, 6 }, { 0, 85.6, -18.6 }, { 8, 0, 0 }, IRON),
	-- the arm cannon over the crane arm: a boiler-pipe barrel, a fat breech, a flared mouth with fire in it
	row("ForeR", "Cylinder", { 30, 14, 14 }, { 34, 38, -2 }, { 0, 0, 90 }, IRON, nil, GUN),
	row("ForeR", "Cylinder", { 14, 19, 19 }, { 34, 52, -1 }, { 0, 0, 90 }, RUST, nil, GUN),
	row("ForeR", "Cylinder", { 7, 18, 18 }, { 34, 22.6, -2 }, { 0, 0, 90 }, STEEL, "Metal", GUN),
	row("ForeR", "Cylinder", { 1.4, 13, 13 }, { 34, 18.8, -2 }, { 0, 0, 90 }, nil, nil, GUN_GLOW),
	row("ForeR", "Cylinder", { 2, 15.4, 15.4 }, { 34, 34, -2 }, { 0, 0, 90 }, nil, nil, GUN_GLOW),
	row("ForeR", "Cylinder", { 10, 13, 13 }, { 45, 50, -1 }, { 0, 90, 0 }, SOOT, nil, GUN),
	-- the other arm: scrap spikes on the wrecking fist, a torn sleeve
	row("ForeL", "Wedge", { 5, 12, 7 }, { -44, 36, -4 }, { 0, 90, 60 }, STEEL, "Metal"),
	row("ForeL", "Wedge", { 5, 12, 7 }, { -44, 28, 4 }, { 0, 90, 70 }, STEEL, "Metal"),
	row("ForeL", "Block", { 3, 20, 18 }, { -40.6, 51, 0 }, { 0, 0, -8 }, RUST),
	row("ArmL", "Block", { 14, 16, 3 }, { -31, 72, -8 }, { 6, 0, -8 }, BURNT),
	row("ArmR", "Block", { 13, 14, 3 }, { 32, 74, -8 }, { 6, 0, 6 }, BURNT),
	-- the legs: slabs strapped over the car doors, one hanging loose
	row("ShinL", "Block", { 16, 17, 3 }, { -14, 18, -10.6 }, { 5, 0, 4 }, IRON),
	row("ShinR", "Block", { 16, 17, 3 }, { 14, 18, -10.6 }, { 5, 0, -7 }, RUST),
	row("ThighL", "Block", { 4, 17, 15 }, { -23, 41, 0 }, { 0, 0, -8 }, BURNT),
	row("ThighR", "Block", { 4, 17, 15 }, { 23, 41, 0 }, { 0, 0, 10 }, IRON),
}

return {
	RustjawPrime = {
		tint = { 112, 88, 76 }, -- the car paint goes dark, burnt and dirty (its colour maps times this)
		hunch = true, -- it stands bent under its boiler (BossPose hunch)
		glow = { { 255, 128, 40 }, { 255, 88, 26 }, { 255, 52, 22 } }, -- molten: phases 1, 2, 3
		theme = { 255, 110, 40 },
		smoke = { { -10, 136, 32 }, { 2, 145, 38 }, { 13, 126, 29 } }, -- the stacks' mouths
		parts = parts,
		-- pieces of the old meshes that go with a torn part (the crane claw goes with the cannon arm)
		gone = { armCannon = { "ForeR_Hull" } },
	},
	-- the other giants keep their meshes; a torn part only drops its own objective model
}
