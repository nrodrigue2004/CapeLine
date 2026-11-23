-- LookKit: builds a creator look on a character (spec: Hero creator "Pieces are accessories on a standard
-- Roblox rig"). The server builds it on every hero so everyone sees it (LookService); the creator screen
-- builds the same look on its preview dummy. Not pure (makes Instances), so Lune only checks it exists.
-- * strip(char): the avatar's own accessories and clothes come off (a standard rig), the face stays; on a hero
--   wearing the player's own avatar (marked Avatar by AvatarService) nothing comes off: build() hides and
--   brings back the avatar's items as the look's pieces cover them (Shared.AvatarRules).
-- * build(char, folder, look): body colours from the suit, then every piece as small welded parts,
--   the emblem as a glyph on the chest, the aura as one emitter, the flight trail as one Trail.
-- Parts are massless and never collide, touch or block raycasts. Works on R15 and R6 bodies.
-- Drawn art (2026-11-18) stands in once nate uploads or imports it: the suits' Shirt and Pants (suitClothes), the
-- emblem set (emblem), the flat masks' head decals (maskDecals) and the cape meshes (capeMeshes); each keeps its
-- parts below until then; round 2 (2026-11-18) added the head pieces', gloves', boots', coats' and scarves' meshes
-- (pieceMeshes) and the auras' and flight trails' effects-library textures (aura, trail); round 3 (2026-11-18) the
-- belts', shoulders', back bling's, headwear's, hair styles' and eye shapes' meshes (pieceMeshes too). PLACEHOLDER
-- ART: the other pieces are blocks, wedges, balls and cylinders until accessory meshes and cape sway (M11) replace
-- them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CreatorRules = require(Shared:WaitForChild("CreatorRules"))
local BodyShape = require(Shared:WaitForChild("BodyShape"))
local AvatarRules = require(Shared:WaitForChild("AvatarRules"))
local NpcRig = require(Shared:WaitForChild("NpcRig"))
local PieceKits = require(Shared:WaitForChild("PieceKits"))
local WeaponKit = require(Shared:WaitForChild("WeaponKit"))
local BodyFit = require(Shared:WaitForChild("BodyFit"))
local MeshFix = require(Shared:WaitForChild("MeshFix"))
local FlatFace = require(Shared:WaitForChild("FlatFace"))

local LookKit = {}

local C = Config.Creator

-- body part by role, R15 first, R6 second, with an offset for R6 (one part per limb)
local ATTACH = {
	head = { "Head", "Head", CFrame.new() },
	torso = { "UpperTorso", "Torso", CFrame.new(0, 0.3, 0) },
	waist = { "LowerTorso", "Torso", CFrame.new(0, -0.8, 0) },
	luarm = { "LeftUpperArm", "Left Arm", CFrame.new(0, 0.4, 0) },
	ruarm = { "RightUpperArm", "Right Arm", CFrame.new(0, 0.4, 0) },
	llarm = { "LeftLowerArm", "Left Arm", CFrame.new(0, -0.3, 0) },
	rlarm = { "RightLowerArm", "Right Arm", CFrame.new(0, -0.3, 0) },
	lhand = { "LeftHand", "Left Arm", CFrame.new(0, -0.8, 0) },
	rhand = { "RightHand", "Right Arm", CFrame.new(0, -0.8, 0) },
	lthigh = { "LeftUpperLeg", "Left Leg", CFrame.new(0, 0.4, 0) },
	rthigh = { "RightUpperLeg", "Right Leg", CFrame.new(0, 0.4, 0) },
	lshin = { "LeftLowerLeg", "Left Leg", CFrame.new(0, -0.3, 0) },
	rshin = { "RightLowerLeg", "Right Leg", CFrame.new(0, -0.3, 0) },
	lfoot = { "LeftFoot", "Left Leg", CFrame.new(0, -0.8, 0) },
	rfoot = { "RightFoot", "Right Leg", CFrame.new(0, -0.8, 0) },
}

type Spec = {
	at: string,
	shape: string?, -- "Block" (default), "Ball", "Cylinder", "Wedge"
	size: Vector3,
	cf: CFrame,
	color: string?, -- p, s, a, skin, hair, dark, white (default p)
	neon: boolean?,
	alpha: number?,
	mat: Enum.Material?,
	eye: boolean?, -- a face's plain eyes (PieceKits), skipped under a glowing Eyes piece
}

-- Specs and mesh fits are written on the classic blocks of Config.HeroRig; Shared.BodyFit maps them onto the
-- body they are worn on (Roblox's own blocky R15 body: its taller, overlapping limb boxes; the Blender body: the
-- boxes as written; a bigger build scales with its parts). pt-fit, 2026-11-19: scaling by the box alone stretched
-- every arm and leg piece (x1.375 on an upper arm, x1.40 on a shin) and slid it down the limb.
local function fitFrame(part: BasePart): (Vector3, Vector3)
	local s = part.Size
	-- a body the Body step shaped keeps its first size (BaseSize): BodyFit tells the rig from that
	local b = part:GetAttribute("BaseSize")
	local base = if typeof(b) == "Vector3" then { b.X, b.Y, b.Z } else nil
	local shift, f = BodyFit.frame(Config, part.Name, { s.X, s.Y, s.Z }, base)
	return Vector3.new(shift[1], shift[2], shift[3]), Vector3.new(f[1], f[2], f[3])
end
LookKit.fitFrame = fitFrame

local V, CF = Vector3.new, CFrame.new
local ROT_Z = CFrame.Angles(0, 0, math.rad(90))
local ROT_Y = CFrame.Angles(0, math.rad(90), 0)
local function rz(d: number): CFrame
	return CFrame.Angles(0, 0, math.rad(d))
end
local function rx(d: number): CFrame
	return CFrame.Angles(math.rad(d), 0, 0)
end

local function pair(spec: Spec, left: string, right: string, mirror: boolean?): { Spec }
	local l = table.clone(spec)
	l.at = left
	local r = table.clone(spec)
	r.at = right
	if mirror then
		local p = spec.cf.Position
		r.cf = CF(-p.X, p.Y, p.Z) * (spec.cf - p).Rotation:Inverse()
	end
	return { l, r }
end

local function cat(...: { Spec }): { Spec }
	local out = {}
	for i = 1, select("#", ...) do
		for _, s in (select(i, ...)) do
			table.insert(out, s)
		end
	end
	return out
end

local function one(spec: Spec): { Spec }
	return { spec }
end

-- Suits: how the body is coloured (torso, arms, legs) plus overlay parts
local SUIT_COLORS: { [string]: { string } } = {
	-- torso, arms, legs
	plain = { "p", "p", "s" },
	stripe = { "p", "p", "s" },
	split = { "p", "s", "s" },
	chevron = { "p", "p", "p" },
	jacket = { "s", "p", "dark" },
	armor = { "p", "s", "s" },
	core = { "p", "p", "s" },
	circuit = { "dark", "dark", "dark" },
	sash = { "p", "p", "s" },
	ribs = { "dark", "p", "dark" },
	panel = { "p", "s", "p" },
	bolt = { "p", "s", "p" },
	bulwark = { "s", "p", "s" },
	neon = { "dark", "dark", "dark" },
	chrome = { "p", "p", "p" },
}

local KITS: { [string]: { [string]: { Spec } } } = {
	suit = {
		plain = {},
		stripe = one({ at = "torso", size = V(0.35, 1.62, 1.06), cf = CF(0, 0, 0), color = "a" }),
		split = one({ at = "waist", size = V(2.06, 0.25, 1.06), cf = CF(0, 0.3, 0), color = "a" }),
		chevron = cat(
			one({
				at = "torso",
				shape = "Wedge",
				size = V(0.1, 0.6, 1.0),
				cf = CF(-0.45, 0.25, -0.55) * rz(-35) * ROT_Y,
				color = "a",
			}),
			one({
				at = "torso",
				shape = "Wedge",
				size = V(0.1, 0.6, 1.0),
				cf = CF(0.45, 0.25, -0.55) * rz(35) * ROT_Y,
				color = "a",
			})
		),
		jacket = cat(
			one({ at = "torso", size = V(0.6, 1.6, 0.12), cf = CF(-0.7, 0, -0.55), color = "p" }),
			one({ at = "torso", size = V(0.6, 1.6, 0.12), cf = CF(0.7, 0, -0.55), color = "p" }),
			one({ at = "torso", size = V(2.1, 0.3, 1.15), cf = CF(0, 0.75, 0), color = "p" })
		),
		armor = cat(
			one({ at = "torso", size = V(1.6, 1.0, 0.25), cf = CF(0, 0.15, -0.55), color = "s" }),
			pair(
				{ at = "", shape = "Ball", size = V(1.0, 0.7, 1.0), cf = CF(0, 0.45, 0), color = "s" },
				"luarm",
				"ruarm"
			)
		),
		core = one({
			at = "torso",
			shape = "Cylinder",
			size = V(0.15, 0.7, 0.7),
			cf = CF(0, 0.2, -0.55) * ROT_Y,
			color = "a",
			neon = true,
		}),
		circuit = cat(
			one({ at = "torso", size = V(0.08, 1.4, 0.05), cf = CF(-0.5, 0, -0.54), color = "a", neon = true }),
			one({ at = "torso", size = V(0.08, 1.4, 0.05), cf = CF(0.5, 0, -0.54), color = "a", neon = true }),
			one({
				at = "torso",
				size = V(1.08, 0.08, 0.05),
				cf = CF(0, -0.3, -0.54),
				color = "a",
				neon = true,
			}),
			pair(
				{ at = "", size = V(0.08, 1.0, 0.05), cf = CF(0, 0, -0.52), color = "a", neon = true },
				"lshin",
				"rshin"
			)
		),
		sash = one({ at = "torso", size = V(0.35, 2.3, 1.15), cf = CF(0, 0, 0) * rz(35), color = "a" }),
		ribs = cat(
			one({ at = "torso", size = V(1.5, 0.12, 0.05), cf = CF(0, 0.4, -0.54), color = "white" }),
			one({ at = "torso", size = V(1.3, 0.12, 0.05), cf = CF(0, 0.1, -0.54), color = "white" }),
			one({ at = "torso", size = V(1.1, 0.12, 0.05), cf = CF(0, -0.2, -0.54), color = "white" })
		),
		panel = cat(
			one({ at = "torso", size = V(0.4, 1.6, 1.12), cf = CF(-0.83, 0, 0), color = "s" }),
			one({ at = "torso", size = V(0.4, 1.6, 1.12), cf = CF(0.83, 0, 0), color = "s" })
		),
		bolt = cat(
			one({ at = "torso", size = V(0.18, 0.7, 0.05), cf = CF(0.15, 0.35, -0.54) * rz(25), color = "a" }),
			one({ at = "torso", size = V(0.6, 0.15, 0.05), cf = CF(0, 0.02, -0.54) * rz(-15), color = "a" }),
			one({ at = "torso", size = V(0.18, 0.7, 0.05), cf = CF(-0.15, -0.3, -0.54) * rz(25), color = "a" })
		),
		bulwark = cat(
			pair(
				{ at = "", size = V(1.2, 0.4, 1.3), cf = CF(0, 0.6, 0) * rz(12), color = "a" },
				"luarm",
				"ruarm",
				true
			),
			one({ at = "torso", size = V(1.8, 1.2, 0.3), cf = CF(0, 0.15, -0.55), color = "a" })
		),
		neon = cat(
			pair(
				{ at = "", size = V(0.06, 1.1, 1.06), cf = CF(0.5, 0, 0), color = "a", neon = true },
				"luarm",
				"ruarm"
			),
			pair(
				{ at = "", size = V(0.06, 1.1, 1.06), cf = CF(0.5, 0, 0), color = "a", neon = true },
				"lshin",
				"rshin"
			)
		),
		chrome = {},
	},
	back = {
		["cape:short"] = one({ at = "torso", size = V(1.8, 1.8, 0.08), cf = CF(0, -0.4, 0.6) }),
		["cape:classic"] = one({ at = "torso", size = V(1.9, 2.8, 0.08), cf = CF(0, -0.9, 0.62) }),
		["cape:collar"] = cat(
			one({ at = "torso", size = V(1.9, 2.8, 0.08), cf = CF(0, -0.9, 0.62) }),
			one({ at = "torso", size = V(2.0, 0.7, 0.08), cf = CF(0, 1.0, 0.45) * rx(-20), color = "s" })
		),
		["cape:long"] = one({ at = "torso", size = V(2.0, 4.0, 0.08), cf = CF(0, -1.5, 0.64) }),
		["cape:tattered"] = cat(
			one({ at = "torso", size = V(1.9, 2.4, 0.08), cf = CF(0, -0.7, 0.62) }),
			one({
				at = "torso",
				shape = "Wedge",
				size = V(0.08, 0.8, 0.6),
				cf = CF(-0.6, -2.3, 0.62) * ROT_Y * rx(180),
			}),
			one({
				at = "torso",
				shape = "Wedge",
				size = V(0.08, 0.8, 0.6),
				cf = CF(0.3, -2.3, 0.62) * ROT_Y * rx(180),
			})
		),
		["cape:split"] = cat(
			one({ at = "torso", size = V(0.9, 3.0, 0.08), cf = CF(-0.5, -1.0, 0.64) * rz(4) }),
			one({ at = "torso", size = V(0.9, 3.0, 0.08), cf = CF(0.5, -1.0, 0.64) * rz(-4), color = "s" })
		),
		["cape:comet"] = cat(
			one({ at = "torso", size = V(1.9, 3.0, 0.08), cf = CF(0, -1.0, 0.62) }),
			one({ at = "torso", size = V(1.7, 0.12, 0.1), cf = CF(0, -2.4, 0.63), color = "a", neon = true })
		),
		["cape:mantle"] = cat(
			one({ at = "torso", size = V(2.2, 3.4, 0.1), cf = CF(0, -1.2, 0.64) }),
			one({ at = "torso", size = V(2.5, 0.35, 1.4), cf = CF(0, 0.85, 0), color = "a" })
		),
		-- anime: long coats and trailing scarves
		["coat:short"] = cat(
			one({ at = "torso", size = V(2.15, 1.7, 1.2), cf = CF(0, 0, 0.02) }),
			one({ at = "waist", size = V(2.15, 0.9, 1.2), cf = CF(0, -0.4, 0.02) })
		),
		["coat:long"] = cat(
			one({ at = "torso", size = V(2.15, 1.7, 1.2), cf = CF(0, 0, 0.02) }),
			one({ at = "waist", size = V(2.15, 2.6, 0.1), cf = CF(0, -1.3, 0.58) }),
			one({ at = "waist", size = V(0.1, 2.6, 1.0), cf = CF(-1.05, -1.3, 0.1), color = "s" }),
			one({ at = "waist", size = V(0.1, 2.6, 1.0), cf = CF(1.05, -1.3, 0.1), color = "s" })
		),
		["coat:shoulder"] = cat(
			one({ at = "torso", size = V(2.6, 1.6, 1.4), cf = CF(0, 0.15, 0.1), alpha = 0 }),
			one({ at = "waist", size = V(2.4, 2.2, 0.1), cf = CF(0, -1.0, 0.7) }),
			one({ at = "torso", size = V(2.6, 0.15, 1.45), cf = CF(0, 0.9, 0.1), color = "a" })
		),
		["coat:shadow"] = cat(
			one({ at = "torso", size = V(2.15, 1.7, 1.2), cf = CF(0, 0, 0.02), color = "dark" }),
			one({ at = "waist", size = V(2.15, 3.0, 0.1), cf = CF(0, -1.5, 0.58), color = "dark" }),
			one({ at = "torso", size = V(2.2, 0.5, 1.25), cf = CF(0, 0.85, 0), color = "a" })
		),
		["scarf:one"] = cat(
			one({
				at = "torso",
				shape = "Cylinder",
				size = V(0.45, 1.5, 1.5),
				cf = CF(0, 0.95, 0) * ROT_Z,
				color = "a",
			}),
			one({ at = "torso", size = V(0.4, 1.8, 0.08), cf = CF(0.45, -0.1, 0.75) * rx(-15), color = "a" })
		),
		["scarf:two"] = cat(
			one({
				at = "torso",
				shape = "Cylinder",
				size = V(0.45, 1.5, 1.5),
				cf = CF(0, 0.95, 0) * ROT_Z,
				color = "a",
			}),
			one({
				at = "torso",
				size = V(0.35, 2.0, 0.08),
				cf = CF(0.35, -0.2, 0.75) * rx(-18) * rz(-8),
				color = "a",
			}),
			one({
				at = "torso",
				size = V(0.35, 1.7, 0.08),
				cf = CF(-0.35, -0.05, 0.75) * rx(-18) * rz(8),
				color = "a",
			})
		),
		["scarf:long"] = cat(
			one({
				at = "torso",
				shape = "Cylinder",
				size = V(0.5, 1.55, 1.55),
				cf = CF(0, 0.95, 0) * ROT_Z,
				color = "a",
			}),
			one({ at = "torso", size = V(0.45, 3.4, 0.08), cf = CF(0.3, -0.6, 1.1) * rx(-35), color = "a" })
		),
		["scarf:spirit"] = cat(
			one({
				at = "torso",
				shape = "Cylinder",
				size = V(0.45, 1.5, 1.5),
				cf = CF(0, 0.95, 0) * ROT_Z,
				color = "a",
				neon = true,
				alpha = 0.2,
			}),
			one({
				at = "torso",
				size = V(0.45, 3.0, 0.08),
				cf = CF(0.3, -0.5, 1.0) * rx(-30),
				color = "a",
				neon = true,
				alpha = 0.35,
			})
		),
	},
	head = {
		domino = one({ at = "head", size = V(1.25, 0.3, 0.12), cf = CF(0, 0.15, -0.6), color = "dark" }),
		cowl = cat(
			one({ at = "head", size = V(1.3, 1.0, 1.3), cf = CF(0, 0.3, 0.02) }),
			one({ at = "head", shape = "Wedge", size = V(0.15, 0.45, 0.3), cf = CF(-0.45, 0.95, 0) }),
			one({ at = "head", shape = "Wedge", size = V(0.15, 0.45, 0.3), cf = CF(0.45, 0.95, 0) })
		),
		visor = one({
			at = "head",
			size = V(1.3, 0.32, 0.18),
			cf = CF(0, 0.15, -0.6),
			color = "a",
			neon = true,
		}),
		half = one({ at = "head", size = V(1.28, 0.55, 0.15), cf = CF(0, -0.28, -0.58) }),
		bandana = one({ at = "head", size = V(1.28, 0.5, 1.28), cf = CF(0, -0.28, 0), color = "s" }),
		helm = cat(
			one({ at = "head", shape = "Ball", size = V(1.5, 1.5, 1.5), cf = CF(0, 0.08, 0.04) }),
			one({ at = "head", size = V(1.1, 0.22, 0.2), cf = CF(0, 0.12, -0.7), color = "dark" })
		),
		crest = cat(
			one({ at = "head", shape = "Ball", size = V(1.5, 1.5, 1.5), cf = CF(0, 0.08, 0.04) }),
			one({ at = "head", size = V(1.1, 0.22, 0.2), cf = CF(0, 0.12, -0.7), color = "a", neon = true }),
			one({ at = "head", shape = "Wedge", size = V(0.15, 0.7, 1.3), cf = CF(0, 0.95, 0.1), color = "a" })
		),
		horns = cat(
			one({ at = "head", shape = "Ball", size = V(1.5, 1.5, 1.5), cf = CF(0, 0.08, 0.04) }),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.2, 0.8, 0.4),
				cf = CF(-0.55, 0.95, 0) * rz(15),
				color = "a",
			}),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.2, 0.8, 0.4),
				cf = CF(0.55, 0.95, 0) * rz(-15),
				color = "a",
			})
		),
		antenna = cat(
			one({ at = "head", shape = "Ball", size = V(1.5, 1.5, 1.5), cf = CF(0, 0.08, 0.04) }),
			one({
				at = "head",
				shape = "Cylinder",
				size = V(0.9, 0.08, 0.08),
				cf = CF(-0.4, 1.0, 0) * rz(70),
				color = "a",
			}),
			one({
				at = "head",
				shape = "Cylinder",
				size = V(0.9, 0.08, 0.08),
				cf = CF(0.4, 1.0, 0) * rz(110),
				color = "a",
			})
		),
		hood = one({ at = "head", size = V(1.5, 1.4, 1.5), cf = CF(0, 0.2, 0.12), color = "s" }),
		frame = cat(
			one({ at = "head", size = V(1.45, 1.45, 1.45), cf = CF(0, 0.08, 0.02), color = "s" }),
			one({ at = "head", size = V(1.2, 0.15, 0.1), cf = CF(0, 0.15, -0.74), color = "a", neon = true })
		),
		crown = cat(
			one({
				at = "head",
				shape = "Cylinder",
				size = V(0.3, 1.35, 1.35),
				cf = CF(0, 0.72, 0) * ROT_Z,
				color = "a",
			}),
			one({ at = "head", shape = "Wedge", size = V(0.12, 0.5, 0.3), cf = CF(0, 1.1, -0.6), color = "a" }),
			one({ at = "head", size = V(1.25, 0.3, 0.12), cf = CF(0, 0.15, -0.6), color = "dark" })
		),
	},
	hands = {
		glove = pair(
			{ at = "", size = V(0.55, 0.5, 0.55), cf = CF(0, 0.05, 0), color = "s" },
			"lhand",
			"rhand"
		),
		cuff = cat(
			pair({ at = "", size = V(0.55, 0.5, 0.55), cf = CF(0, 0.05, 0), color = "s" }, "lhand", "rhand"),
			pair({ at = "", size = V(0.62, 0.5, 0.62), cf = CF(0, -0.3, 0), color = "s" }, "llarm", "rlarm")
		),
		fingerless = pair(
			{ at = "", size = V(0.55, 0.28, 0.55), cf = CF(0, 0.18, 0), color = "s" },
			"lhand",
			"rhand"
		),
		spiked = cat(
			pair(
				{ at = "", size = V(0.55, 0.5, 0.55), cf = CF(0, 0.05, 0), color = "dark" },
				"lhand",
				"rhand"
			),
			pair(
				{ at = "", shape = "Wedge", size = V(0.12, 0.3, 0.3), cf = CF(0, 0.1, -0.4), color = "a" },
				"lhand",
				"rhand"
			)
		),
		gauntlet = cat(
			pair({ at = "", size = V(0.62, 0.6, 0.62), cf = CF(0, 0.05, 0), color = "s" }, "lhand", "rhand"),
			pair({ at = "", size = V(0.66, 0.8, 0.66), cf = CF(0, -0.15, 0), color = "s" }, "llarm", "rlarm")
		),
		spark = pair(
			{ at = "", size = V(0.56, 0.5, 0.56), cf = CF(0, 0.05, 0), color = "a", neon = true },
			"lhand",
			"rhand"
		),
		claws = cat(
			pair(
				{ at = "", size = V(0.55, 0.5, 0.55), cf = CF(0, 0.05, 0), color = "dark" },
				"lhand",
				"rhand"
			),
			pair({
				at = "",
				shape = "Wedge",
				size = V(0.08, 0.7, 0.2),
				cf = CF(0, -0.45, -0.2) * rx(180),
				color = "a",
				neon = true,
			}, "lhand", "rhand")
		),
		wraps = pair(
			{ at = "", size = V(0.52, 0.22, 0.52), cf = CF(0, 0.12, 0), color = "white" },
			"lhand",
			"rhand"
		),
		["wraps:long"] = cat(
			pair(
				{ at = "", size = V(0.52, 0.22, 0.52), cf = CF(0, 0.12, 0), color = "white" },
				"lhand",
				"rhand"
			),
			pair(
				{ at = "", size = V(0.58, 0.18, 0.58), cf = CF(0, 0.1, 0), color = "white" },
				"llarm",
				"rlarm"
			),
			pair(
				{ at = "", size = V(0.58, 0.18, 0.58), cf = CF(0, -0.25, 0), color = "white" },
				"llarm",
				"rlarm"
			)
		),
		["wraps:glow"] = cat(
			pair(
				{ at = "", size = V(0.52, 0.22, 0.52), cf = CF(0, 0.12, 0), color = "a", neon = true },
				"lhand",
				"rhand"
			),
			pair(
				{ at = "", size = V(0.58, 0.18, 0.58), cf = CF(0, 0, 0), color = "a", neon = true },
				"llarm",
				"rlarm"
			)
		),
		["wraps:dark"] = cat(
			pair(
				{ at = "", size = V(0.52, 0.22, 0.52), cf = CF(0, 0.12, 0), color = "dark" },
				"lhand",
				"rhand"
			),
			pair({ at = "", size = V(0.58, 0.18, 0.58), cf = CF(0, 0, 0), color = "dark" }, "llarm", "rlarm")
		),
	},
	feet = {
		boot = pair(
			{ at = "", size = V(0.66, 0.45, 1.0), cf = CF(0, -0.05, -0.1), color = "s" },
			"lfoot",
			"rfoot"
		),
		tall = cat(
			pair(
				{ at = "", size = V(0.66, 0.45, 1.0), cf = CF(0, -0.05, -0.1), color = "s" },
				"lfoot",
				"rfoot"
			),
			pair({ at = "", size = V(0.64, 1.0, 0.64), cf = CF(0, 0, 0), color = "s" }, "lshin", "rshin")
		),
		sneaker = cat(
			pair(
				{ at = "", size = V(0.62, 0.38, 0.95), cf = CF(0, 0, -0.1), color = "white" },
				"lfoot",
				"rfoot"
			),
			pair(
				{ at = "", size = V(0.64, 0.12, 0.97), cf = CF(0, -0.18, -0.1), color = "a" },
				"lfoot",
				"rfoot"
			)
		),
		winged = cat(
			pair(
				{ at = "", size = V(0.66, 0.45, 1.0), cf = CF(0, -0.05, -0.1), color = "s" },
				"lfoot",
				"rfoot"
			),
			pair(
				{ at = "", shape = "Wedge", size = V(0.1, 0.5, 0.6), cf = CF(0.4, 0.2, 0.1), color = "a" },
				"lfoot",
				"rfoot",
				true
			)
		),
		jet = cat(
			pair(
				{ at = "", size = V(0.66, 0.45, 1.0), cf = CF(0, -0.05, -0.1), color = "s" },
				"lfoot",
				"rfoot"
			),
			pair({
				at = "",
				shape = "Cylinder",
				size = V(0.3, 0.35, 0.35),
				cf = CF(0, -0.1, 0.5) * ROT_Y,
				color = "a",
				neon = true,
			}, "lfoot", "rfoot")
		),
		armored = cat(
			pair(
				{ at = "", size = V(0.7, 0.5, 1.05), cf = CF(0, -0.05, -0.1), color = "s" },
				"lfoot",
				"rfoot"
			),
			pair({ at = "", size = V(0.55, 0.9, 0.2), cf = CF(0, 0, -0.35), color = "a" }, "lshin", "rshin")
		),
	},
	hair = {
		spiky = cat(
			one({ at = "head", size = V(1.3, 0.35, 1.3), cf = CF(0, 0.6, 0.05), color = "hair" }),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.3, 0.6, 0.5),
				cf = CF(-0.35, 0.95, 0.1) * rz(20),
				color = "hair",
			}),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.3, 0.7, 0.5),
				cf = CF(0, 1.0, 0.1),
				color = "hair",
			}),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.3, 0.6, 0.5),
				cf = CF(0.35, 0.95, 0.1) * rz(-20),
				color = "hair",
			})
		),
		swept = cat(
			one({ at = "head", size = V(1.32, 0.4, 1.32), cf = CF(0, 0.6, 0.05), color = "hair" }),
			one({
				at = "head",
				shape = "Wedge",
				size = V(1.2, 0.35, 0.8),
				cf = CF(0.1, 0.55, -0.55) * rz(-12),
				color = "hair",
			})
		),
		crop = one({ at = "head", size = V(1.3, 0.3, 1.3), cf = CF(0, 0.58, 0.03), color = "hair" }),
		tail = cat(
			one({ at = "head", size = V(1.32, 0.4, 1.32), cf = CF(0, 0.6, 0.05), color = "hair" }),
			one({
				at = "head",
				shape = "Cylinder",
				size = V(1.4, 0.35, 0.35),
				cf = CF(0, -0.1, 0.75) * rz(80),
				color = "hair",
			})
		),
		twin = cat(
			one({ at = "head", size = V(1.32, 0.4, 1.32), cf = CF(0, 0.6, 0.05), color = "hair" }),
			one({
				at = "head",
				shape = "Cylinder",
				size = V(1.4, 0.3, 0.3),
				cf = CF(-0.7, -0.1, 0.3) * rz(75),
				color = "hair",
			}),
			one({
				at = "head",
				shape = "Cylinder",
				size = V(1.4, 0.3, 0.3),
				cf = CF(0.7, -0.1, 0.3) * rz(105),
				color = "hair",
			})
		),
		mane = cat(
			one({ at = "head", size = V(1.45, 0.5, 1.45), cf = CF(0, 0.55, 0.08), color = "hair" }),
			one({ at = "head", size = V(1.5, 1.4, 0.4), cf = CF(0, -0.1, 0.62), color = "hair" })
		),
		topknot = cat(
			one({ at = "head", size = V(1.3, 0.3, 1.3), cf = CF(0, 0.58, 0.03), color = "hair" }),
			one({
				at = "head",
				shape = "Ball",
				size = V(0.5, 0.5, 0.5),
				cf = CF(0, 0.95, 0.15),
				color = "hair",
			})
		),
		flare = cat(
			one({ at = "head", size = V(1.32, 0.4, 1.32), cf = CF(0, 0.6, 0.05), color = "hair" }),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.8, 1.2, 0.9),
				cf = CF(0, 1.2, 0.15) * rx(-25),
				color = "hair",
			})
		),
		sky = cat(
			one({ at = "head", size = V(1.32, 0.4, 1.32), cf = CF(0, 0.6, 0.05), color = "hair" }),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.3, 1.1, 0.5),
				cf = CF(-0.4, 1.2, 0.1) * rz(25),
				color = "hair",
			}),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.35, 1.3, 0.5),
				cf = CF(0, 1.3, 0.1),
				color = "hair",
			}),
			one({
				at = "head",
				shape = "Wedge",
				size = V(0.3, 1.1, 0.5),
				cf = CF(0.4, 1.2, 0.1) * rz(-25),
				color = "hair",
			})
		),
		flow = cat(
			one({ at = "head", size = V(1.4, 0.45, 1.4), cf = CF(0, 0.58, 0.05), color = "hair" }),
			one({ at = "head", size = V(1.4, 2.2, 0.25), cf = CF(0, -0.5, 0.65), color = "hair" })
		),
	},
}

-- 2026-11-17 fix: the first Gloves and Boots kits were sized for slimmer hands, feet and lower limbs than the
-- blocky rig's (Config.HeroRig: hands and feet 1 x 0.3 x 1, forearms and shins 1 wide), so they sat hidden
-- inside the body. Widen each one about its body part's centre so it wraps the outside, design unchanged.
local FIT: { [string]: Vector3 } = {
	lhand = V(1.93, 0.7, 1.93),
	rhand = V(1.93, 0.7, 1.93),
	llarm = V(1.77, 1, 1.77),
	rlarm = V(1.77, 1, 1.77),
	lfoot = V(1.6, 0.8, 1.1),
	rfoot = V(1.6, 0.8, 1.1),
	lshin = V(1.7, 1, 1.7),
	rshin = V(1.7, 1, 1.7),
}
for _, tab in { "hands", "feet" } do
	for kit, specs in KITS[tab] do
		local out = {}
		for i, s in specs do
			local f = FIT[s.at]
			local c = table.clone(s)
			if f then
				c.size = s.size * f
				c.cf = CF(s.cf.Position * f) * s.cf.Rotation
			end
			out[i] = c
		end
		KITS[tab][kit] = out
	end
end
LookKit.KITS = KITS

-- Full helmets and hoods hide the hair (no clipping)
local HIDES_HAIR =
	{ cowl = true, helm = true, crest = true, horns = true, antenna = true, hood = true, frame = true }
local EYE_COLORS = {
	gold = { 255, 210, 70 },
	ice = { 200, 245, 255 },
	ember = { 255, 110, 40 },
	spirit = { 170, 255, 255 },
	white = { 245, 245, 250 },
	violet = { 190, 120, 255 },
	toxic = { 140, 255, 90 },
}
-- eye shapes (kit "shape:colour"; a plain colour kit is the "bar"): size, x, y, z-rotation of the left eye
local EYE_SHAPES = {
	bar = { V(0.2, 0.09, 0.05), 0.22, 0.12, 0 },
	sharp = { V(0.24, 0.07, 0.05), 0.22, 0.12, -12 },
	round = { V(0.15, 0.15, 0.05), 0.22, 0.12, 0, "Ball" },
	big = { V(0.2, 0.24, 0.05), 0.22, 0.1, 0 },
	narrow = { V(0.22, 0.04, 0.05), 0.22, 0.12, 0 },
	slit = { V(0.05, 0.2, 0.05), 0.22, 0.12, 0 },
	visor = { V(0.78, 0.11, 0.05), 0, 0.12, 0, nil, true },
}
local AURAS = {
	ember = { rate = 10, speed = 3, life = 1.0, size = 0.5, light = 1, colors = { "a", "glowRed" } },
	mist = { rate = 6, speed = 0.6, life = 2.2, size = 1.6, light = 0.3, colors = { "ice", "white" } },
	static = { rate = 8, speed = 4, life = 0.4, size = 0.25, light = 1, colors = { "a", "white" } },
	spirit = { rate = 14, speed = 5, life = 0.7, size = 0.9, light = 1, colors = { "a", "white" } },
	shimmer = { rate = 6, speed = 0.4, life = 1.5, size = 0.4, light = 0.8, colors = { "white", "a" } },
	solar = { rate = 10, speed = 2, life = 1.2, size = 0.7, light = 1, colors = { "gold", "a" } },
}
local TRAILS = {
	ribbon = { width = 1.2, life = 0.5, alpha = 0.3, light = 0.4 },
	streak = { width = 0.4, life = 0.35, alpha = 0.1, light = 1 },
	twin = { width = 0.6, life = 0.5, alpha = 0.3, light = 0.6, hands = true },
	sparkle = { width = 0.8, life = 0.6, alpha = 0.2, light = 1 },
	comet = { width = 2.0, life = 0.7, alpha = 0.2, light = 1 },
	smoke = { width = 1.6, life = 0.9, alpha = 0.5, light = 0, grey = true },
	storm = { width = 1.0, life = 0.5, alpha = 0.15, light = 1 },
	neon = { width = 0.8, life = 0.45, alpha = 0.05, light = 1 },
	-- 2026-11-21: their own colours (fixed roles) over a borrowed strip (Config.Creator.trailFx)
	flame = { width = 1.6, life = 0.6, alpha = 0.1, light = 1, colors = { "gold", "glowRed" } },
	frost = { width = 1.0, life = 0.7, alpha = 0.15, light = 0.8, colors = { "white", "ice" } },
	shadow = { width = 1.8, life = 0.9, alpha = 0.3, light = 0, colors = { "dark", "p" } },
	sparktwins = { width = 0.5, life = 0.4, alpha = 0.05, light = 1, hands = true, colors = { "white", "a" } },
}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

export type Colors = { [string]: Color3 }

function LookKit.colors(look: any): Colors
	local pal = C.palette
	local a = rgb(pal[look.colors[3]] or pal[4])
	return {
		p = rgb(pal[look.colors[1]] or pal[10]),
		s = rgb(pal[look.colors[2]] or pal[1]),
		a = a,
		hair = rgb(pal[look.hair] or pal[22]),
		skin = rgb(C.skins[look.skin] or C.skins[3]),
		dark = Color3.fromRGB(34, 38, 52),
		white = Color3.fromRGB(240, 240, 245),
		ice = Color3.fromRGB(200, 245, 255),
		gold = Color3.fromRGB(255, 210, 70),
		glowRed = Color3.fromRGB(255, 80, 40),
		eyeOverride = if (look.eyeColor or 0) ~= 0 and pal[look.eyeColor]
			then rgb(pal[look.eyeColor])
			else nil,
	} :: any
end

local function bodyPart(char: Model, role: string): (BasePart?, CFrame)
	local a = ATTACH[role]
	local p = char:FindFirstChild(a[1])
	if p and p:IsA("BasePart") then
		return p, CFrame.new()
	end
	local r6 = char:FindFirstChild(a[2])
	if r6 and r6:IsA("BasePart") then
		return r6, a[3]
	end
	return nil, CFrame.new()
end
LookKit.bodyPart = bodyPart

local function make(
	char: Model,
	folder: Instance,
	name: string,
	spec: Spec,
	colors: Colors,
	mat: Enum.Material?
)
	local part, offset = bodyPart(char, spec.at)
	if not part then
		return
	end
	-- the spec's frame on this body (Shared.BodyFit); a wider or taller body part scales the piece with it
	local shift, f = fitFrame(part)
	local size = spec.size * f
	local cf = CFrame.new(shift + spec.cf.Position * f) * spec.cf.Rotation
	local p: BasePart
	if spec.shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local pp = Instance.new("Part")
		if spec.shape == "Ball" then
			pp.Shape = Enum.PartType.Ball
		elseif spec.shape == "Cylinder" then
			pp.Shape = Enum.PartType.Cylinder
		end
		p = pp
	end
	p.Name = name
	p.Size = size
	p.Color = colors[spec.color or "p"] or colors.p
	p.Material = if spec.neon then Enum.Material.Neon else (mat or spec.mat or Enum.Material.SmoothPlastic)
	p.Transparency = spec.alpha or 0
	p.Massless = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.CFrame = part.CFrame * offset * cf
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part
	weld.Part1 = p
	weld.Parent = p
	p.Parent = folder
end
LookKit.make = make -- (tests/weaponsim.luau builds the weapons' part fallback with it)

-- A slot's own colours (main, trim, glow over p, s, a) and material, from the look's per-slot picks
local function slotColors(base: Colors, look: any, slot: string): (Colors, Enum.Material?)
	local t = look.tints and look.tints[slot]
	local out = base
	if t then
		out = table.clone(base)
		local pal = C.palette
		for i, key in { "p", "s", "a" } do
			local c = pal[t[i] or 0]
			if c then
				out[key] = rgb(c)
			end
		end
	end
	local m = look.mats and look.mats[slot]
	local mat = if m and C.materials[m] then (Enum.Material :: any)[C.materials[m]] else nil
	return out, mat
end

local function addSpecs(
	char: Model,
	folder: Instance,
	name: string,
	specs: { Spec }?,
	colors: Colors,
	mat: Enum.Material?,
	skipEyes: boolean?
)
	for _, s in specs or {} do
		if not (skipEyes and s.eye) then
			make(char, folder, name, s, colors, mat)
		end
	end
end

-- Wear the look's body set (BodyShape.setKey; art/blender/bodies.py): each body MeshPart takes the set's mesh
-- with MeshPart:ApplyMesh, in place, so its joints, attachments and everything welded to it stay. Sizes are
-- kept (shapeBody sizes every part right after). Skipped when the set is already worn, while the meshes are
-- not imported (a plain block body), or for a part that is not a MeshPart. Marks the model "BodySet".
-- On Roblox's own blocky body (every hero, robot and citizen since 2026-11-19) only the torsos change: the
-- sets' UpperTorso and LowerTorso fill exactly Roblox's torso boxes (2 x 1.6 x 1 and 2 x 0.4 x 1) and carry the
-- gender and build (the female chest and hips, the V on Large and Titan) with the classic clothing UVs, while
-- the sets' limbs are drawn for the Blender body's shorter blocks, so Roblox's own limbs stay and shapeBody
-- scales them (fix-flow, 2026-11-19: nate wants gender, build and height back). MaleMedium is Roblox's torso.
-- The torsos come from Art.BodyTorsos (fix-bodies, 2026-11-19), not Art.Bodies: Roblox's upload stored every
-- Bodies mesh turned 180 degrees about y in its box (Shared.MeshFix), and ApplyMesh cannot turn a mesh, so the
-- female chest and the big builds' V sat on the back. BodyTorsos is the same torsos drawn pre-turned
-- (art/blender/bodies.py --torsos), so Roblox's copy faces forward (measured as drawn: art/models/meshturns.json).
-- Not imported: Roblox's own torso (never a Bodies torso, which would face backwards).
local SET_TORSO = { "UpperTorso", "LowerTorso" }
local function setMesh(key: string, name: string): MeshPart?
	if key == "MaleMedium" then
		return nil
	end
	local art = ReplicatedStorage:FindFirstChild("Art")
	local bodies = art and art:FindFirstChild("BodyTorsos")
	local m = bodies and bodies:FindFirstChild(key .. "_" .. name, true)
	return if m and m:IsA("MeshPart") then m else nil
end
LookKit.setMesh = setMesh

-- Is this character on Roblox's own blocky body (by its upper arm's first-seen proportions; BodyFit.kind)?
function LookKit.onRobloxBody(char: Model): boolean
	local arm = char:FindFirstChild("LeftUpperArm")
	if not (arm and arm:IsA("BasePart")) then
		return false
	end
	local b = arm:GetAttribute("BaseSize")
	local s = if typeof(b) == "Vector3" then b else arm.Size
	return BodyFit.kind(Config, "LeftUpperArm", { s.X, s.Y, s.Z }) == "roblox"
end

function LookKit.wearBodySet(char: Model, look: any)
	local key = BodyShape.setKey(Config, look)
	if char:GetAttribute("BodySet") == key then
		return
	end
	local meshes: { [string]: MeshPart }? = nil
	local parts = BodyShape.PARTS
	local roblox = NpcRig.robloxMeshes()
	if roblox and LookKit.onRobloxBody(char) then
		local out = {}
		for _, name in SET_TORSO do
			out[name] = setMesh(key, name) or roblox[name]
		end
		meshes, parts = out, SET_TORSO
	else
		meshes = NpcRig.meshes(key)
	end
	if not meshes then
		return
	end
	for _, name in parts do
		local p = char:FindFirstChild(name)
		local src = meshes[name]
		if p and p:IsA("MeshPart") and src and p.MeshId ~= src.MeshId then
			local size = p.Size
			local ok, err = pcall(function()
				p:ApplyMesh(src)
			end)
			if not ok then
				warn("[LookKit] body set", key, name, err)
				return -- leave the mark off so the next build tries again
			end
			p.Size = size
		end
	end
	char:SetAttribute("BodySet", key)
end

-- Shape the body for the look's gender, build and height (BodyShape): every body part and its attachments
-- scale from their first-seen size, the joints follow the moved attachments, and the hip height follows the
-- legs. The HumanoidRootPart (the collider and hit capsule) never changes. Safe to call again on a new look.
-- The model's own scale (Model.ScaleTo: Grow, Titan Form, Shrink), 1 when it has none
local function modelScale(char: Model): number
	local ok, s = pcall(function()
		return char:GetScale()
	end)
	return if ok and type(s) == "number" and s > 0 then s else 1
end
LookKit.modelScale = modelScale

-- Titan fix (nate 2026-11-23, "Titan still isn't making his character larger"): the shape works at the model's
-- scale. Base sizes and positions are kept at scale 1, the shape is drawn at today's scale, and ShapedSize is
-- stored at scale 1, so a form's ScaleTo is no longer "something else resized the body" (LookKit.shapeLost) and
-- the guard no longer builds the look back at normal size; a look built while giant stays giant.
function LookKit.shapeBody(char: Model, look: any)
	local factors, tall = BodyShape.factors(Config, look)
	local sc = modelScale(char)
	for name, f in factors do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			local base = p:GetAttribute("BaseSize")
			if typeof(base) ~= "Vector3" then
				base = p.Size / sc
				p:SetAttribute("BaseSize", base)
			end
			local k = Vector3.new(f[1], f[2], f[3])
			local shaped = (base :: Vector3) * k
			p.Size = shaped * sc
			p:SetAttribute("ShapedSize", shaped) -- what the shape set, at scale 1 (LookKit.shapeLost)
			for _, a in p:GetChildren() do
				if a:IsA("Attachment") then
					local bp = a:GetAttribute("BasePos")
					if typeof(bp) ~= "Vector3" then
						bp = a.Position / sc
						a:SetAttribute("BasePos", bp)
					end
					a.Position = (bp :: Vector3) * k * sc
				end
			end
		end
	end
	-- each joint (Motor6D "Neck" etc.) meets at its two "<name>RigAttachment"s
	for _, p in char:GetChildren() do
		if p:IsA("BasePart") then
			for _, m in p:GetChildren() do
				if m:IsA("Motor6D") and m.Part0 and m.Part1 then
					local a0 = m.Part0:FindFirstChild(m.Name .. "RigAttachment")
					local a1 = m.Part1:FindFirstChild(m.Name .. "RigAttachment")
					if a0 and a1 and a0:IsA("Attachment") and a1:IsA("Attachment") then
						m.C0 = a0.CFrame
						m.C1 = a1.CFrame
					end
				end
			end
		end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum then
		local baseHip = hum:GetAttribute("BaseHip")
		if type(baseHip) ~= "number" then
			baseHip = hum.HipHeight / sc
			hum:SetAttribute("BaseHip", baseHip)
		end
		hum.HipHeight = (baseHip :: number) * tall * sc
	end
end

-- Has something else resized a shaped body since shapeBody ran (fix-respawn, nate 2026-11-19: "i died and respawn
-- ... my size reset")? Roblox's own spawn steps (the Humanoid's automatic scaling from its OriginalSize values)
-- can put a new character's parts back to their first size after the look was built; the server then shapes it
-- again (LookService.guardShape). False for a body never shaped.
function LookKit.shapeLost(char: Model): boolean
	for _, name in BodyShape.PARTS do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			local want = p:GetAttribute("ShapedSize")
			if typeof(want) == "Vector3" and BodyShape.lost(p.Size, want, modelScale(char)) then
				return true
			end
		end
	end
	return false
end

-- The avatar's own accessories and clothes come off (the face stays); a hero wearing the player's own avatar
-- keeps them (build hides what the look covers)
function LookKit.strip(char: Model)
	if char:GetAttribute("Avatar") == true then
		return
	end
	for _, d in char:GetChildren() do
		if
			d:IsA("Accessory")
			or d:IsA("Shirt")
			or d:IsA("Pants")
			or d:IsA("ShirtGraphic")
			or d:IsA("CharacterMesh")
		then
			d:Destroy()
		end
	end
end

local function paintBody(
	char: Model,
	pattern: string,
	colors: Colors,
	skinMat: Enum.Material?,
	legPaint: { Color3 }?
)
	local roles = SUIT_COLORS[pattern] or PieceKits.suitPaint[pattern] or SUIT_COLORS.plain
	local torso, arms, legs = colors[roles[1]], colors[roles[2]], colors[roles[3]]
	if legPaint then
		legs = legPaint[1]
	end
	local bc = char:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	bc.HeadColor3 = colors.skin
	bc.TorsoColor3 = torso
	bc.LeftArmColor3 = arms
	bc.RightArmColor3 = arms
	bc.LeftLegColor3 = legs
	bc.RightLegColor3 = legs
	bc.Parent = char
	-- the parts themselves too, so a preview dummy (no Humanoid appearance pass) shows it at once
	local finish = if pattern == "chrome" then Enum.Material.Foil else Enum.Material.SmoothPlastic
	for _, p in char:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			local n = p.Name
			if n == "Head" then
				p.Color = colors.skin
				p.Material = skinMat or Enum.Material.SmoothPlastic
			elseif legPaint and string.find(n, "LowerLeg") then
				p.Color = legPaint[2]
				p.Material = if legPaint[2] == colors.skin then (skinMat or finish) else finish
			elseif string.find(n, "Torso") then
				p.Color = torso
				p.Material = finish
			elseif string.find(n, "Arm") or string.find(n, "Hand") then
				p.Color = arms
				p.Material = finish
			elseif string.find(n, "Leg") or string.find(n, "Foot") then
				p.Color = legs
				p.Material = finish
			end
		end
	end
end

-- The emblem's picture on a SurfaceGui: the drawn set (Config.Creator.emblemArt) once its images are uploaded, else
-- the glyph on its backing
local function emblemGui(gui: SurfaceGui, kit: string, colors: Colors)
	local bits = string.split(kit, ":")
	local glyph = C.shapes[bits[1]] or "★"
	local backing = bits[2] or "none"
	local EA = C.emblemArt
	local markId = if EA and EA.on == true then EA.shapes[bits[1]] or 0 else 0
	local backArt = if EA and backing ~= "none" then EA.backings[backing] else nil
	local drawn = markId ~= 0
		and (backing == "none" or (backArt ~= nil and backArt.face ~= 0 and backArt.rim ~= 0))
	if drawn then
		local function img(id: number, color: Color3, scale: number, z: number, dy: number?)
			local l = Instance.new("ImageLabel")
			l.BackgroundTransparency = 1
			l.AnchorPoint = Vector2.new(0.5, 0.5)
			l.Position = UDim2.fromScale(0.5, 0.5 + (dy or 0))
			l.Size = UDim2.fromScale(scale, scale)
			l.Image = "rbxassetid://" .. id
			l.ImageColor3 = color
			l.ZIndex = z
			l.Parent = gui
		end
		if backArt and backing ~= "none" then
			img(backArt.face, colors.s, 1, 1)
			img(backArt.rim, colors.a, 1, 2)
			img(markId, colors.a, 0.6, 3, if backing == "crest" then -0.03 else 0)
		else
			img(markId, colors.a, 1, 1)
		end
		return
	end
	if backing ~= "none" then
		local back = Instance.new("Frame")
		back.AnchorPoint = Vector2.new(0.5, 0.5)
		back.Position = UDim2.fromScale(0.5, 0.5)
		back.Size =
			UDim2.fromScale(if backing == "gem" then 0.72 else 0.95, if backing == "gem" then 0.72 else 0.95)
		back.Rotation = if backing == "gem" then 45 else 0
		back.BackgroundColor3 = colors.s
		back.BorderSizePixel = 0
		back.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = if backing == "badge" then UDim.new(0.5, 0) else UDim.new(0.25, 0)
		corner.Parent = back
		local stroke = Instance.new("UIStroke")
		stroke.Color = colors.a
		stroke.Thickness = 4
		stroke.Parent = back
	end
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = glyph
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = colors.a
	label.TextStrokeTransparency = 0.4
	label.Parent = gui
end

-- The drawn emblem as Decals (2026-11-21, nate: "can't see the symbol"): a SurfaceGui never draws inside a
-- ViewportFrame, so the creator's and the shop's turning hero (Ui.Preview) showed no emblem at all. Decals draw there
-- and in the world alike, even on a see-through part. Returns false when the kit has no uploaded art (the glyph
-- then stays on a SurfaceGui, in the world only).
local function emblemDecals(plate: BasePart, kit: string, colors: Colors, faces: { Enum.NormalId }): boolean
	local bits = string.split(kit, ":")
	local backing = bits[2] or "none"
	local EA = C.emblemArt
	local markId = if EA and EA.on == true then EA.shapes[bits[1]] or 0 else 0
	local backArt = if EA and backing ~= "none" then EA.backings[backing] else nil
	if markId == 0 or (backing ~= "none" and not (backArt and backArt.face ~= 0 and backArt.rim ~= 0)) then
		return false
	end
	local function decal(on: BasePart, id: number, color: Color3, z: number, face: Enum.NormalId)
		local d = Instance.new("Decal")
		d.Name = "EmblemArt"
		d.Texture = "rbxassetid://" .. id
		d.Color3 = color
		d.Face = face
		d.ZIndex = z
		d.Parent = on
	end
	for _, face in faces do
		if backArt and backing ~= "none" then
			decal(plate, backArt.face, colors.s, 1, face)
			decal(plate, backArt.rim, colors.a, 2, face)
			-- the mark is smaller than its backing: its own plate, just in front, 0.6 of the size
			local mark = plate:Clone()
			for _, d in mark:GetChildren() do
				d:Destroy()
			end
			mark.Name = plate.Name .. "Mark"
			mark.Size = Vector3.new(plate.Size.X * 0.6, plate.Size.Y * 0.6, plate.Size.Z)
			local out = if face == Enum.NormalId.Back then 1 else -1
			mark.CFrame = plate.CFrame
				* CFrame.new(0, if backing == "crest" then -plate.Size.Y * 0.03 else 0, out * 0.012)
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = plate
			weld.Part1 = mark
			weld.Parent = mark
			decal(mark, markId, colors.a, 3, face)
			mark.Parent = plate
		else
			decal(plate, markId, colors.a, 1, face)
		end
	end
	return true
end

-- How far in front of the torso's front the chest pieces already reach (suits' plates, coats, belts' straps, worn
-- in the front half), so the emblem sits on top of them instead of inside (studs past the torso's front)
local function chestFront(torso: BasePart, offset: CFrame, folder: Instance, at: Vector3): number
	local frame = torso.CFrame * offset
	local front = torso.Size.Z / 2
	local reach = 0
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 0.9 and p.Name ~= "Emblem" then
			if p:FindFirstAncestor("Weapon") then
				continue
			end
			local c = frame:PointToObjectSpace(p.CFrame.Position)
			if c.Z >= 0 then
				continue -- behind the chest's middle: a cape, back bling
			end
			local cf = frame:ToObjectSpace(p.CFrame)
			local half = p.Size / 2
			-- the part's box in the torso's frame (axis-aligned bound of its turned box)
			local ext = Vector3.new(
				math.abs(cf.XVector.X) * half.X
					+ math.abs(cf.YVector.X) * half.Y
					+ math.abs(cf.ZVector.X) * half.Z,
				math.abs(cf.XVector.Y) * half.X
					+ math.abs(cf.YVector.Y) * half.Y
					+ math.abs(cf.ZVector.Y) * half.Z,
				math.abs(cf.XVector.Z) * half.X
					+ math.abs(cf.YVector.Z) * half.Y
					+ math.abs(cf.ZVector.Z) * half.Z
			)
			if math.abs(c.X - at.X) < ext.X and math.abs(c.Y - at.Y) < ext.Y then
				reach = math.max(reach, -(c.Z - ext.Z) - front)
			end
		end
	end
	return math.min(reach, 0.6)
end
LookKit.chestFront = chestFront

local function emblem(char: Model, folder: Instance, kit: string, colors: Colors)
	local torso, offset = bodyPart(char, "torso")
	if not torso then
		return
	end
	local plate = Instance.new("Part")
	plate.Name = "Emblem"
	plate.Size = Vector3.new(0.9, 0.9, 0.05)
	plate.Transparency = 1
	plate.Massless = true
	plate.CanCollide = false
	plate.CanTouch = false
	plate.CanQuery = false
	plate.CastShadow = false
	local at = Vector3.new(0, 0.25, 0)
	local lift = chestFront(torso, offset, folder, at)
	plate.CFrame = torso.CFrame * offset * CFrame.new(0, 0.25, -torso.Size.Z / 2 - 0.06 - lift)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = torso
	weld.Part1 = plate
	weld.Parent = plate
	if not emblemDecals(plate, kit, colors, { Enum.NormalId.Front }) then
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(100, 100)
		gui.LightInfluence = 0.6
		gui.Parent = plate
		emblemGui(gui, kit, colors)
	end
	plate.Parent = folder
end

-- The hero's emblem on the weapon (list-combat 2026-11-20; creator plan "your emblem on the blade, shield or grip"):
-- on WeaponKit.emblemPiece's piece, a see-through plate through the piece's thinnest side with the emblem on both
-- faces, sized to the piece's face, welded to it (LookKit.showWeapon hides it with the weapon)
local function weaponEmblem(wf: Instance, kit: string, colors: Colors)
	local piece, cf, size = WeaponKit.emblemPiece(wf)
	if not (piece and cf and size) then
		return
	end
	local plate = Instance.new("Part")
	plate.Name = "WeaponEmblem"
	plate.Size = size
	plate.Transparency = 1
	plate.Massless = true
	plate.CanCollide = false
	plate.CanTouch = false
	plate.CanQuery = false
	plate.CastShadow = false
	plate.CFrame = cf
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = piece
	weld.Part1 = plate
	weld.Parent = plate
	if not emblemDecals(plate, kit, colors, { Enum.NormalId.Front, Enum.NormalId.Back }) then
		for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local gui = Instance.new("SurfaceGui")
			gui.Face = face
			gui.CanvasSize = Vector2.new(100, 100)
			gui.LightInfluence = 0.6
			gui.Parent = plate
			emblemGui(gui, kit, colors)
		end
	end
	plate:SetAttribute("Alpha", 1)
	plate.Parent = wf
end

-- (defined with the worn meshes below; the eyes wear their glow meshes through it too)
local pieceMeshes: (Model, Instance, string, string, Colors, Enum.Material?, string?) -> (boolean, any)
local function eyes(char: Model, folder: Instance, kit: string, colors: Colors)
	local head = bodyPart(char, "head")
	if not head then
		return
	end
	local bits = string.split(kit, ":")
	local shape = if #bits > 1 then EYE_SHAPES[bits[1]] or EYE_SHAPES.bar else EYE_SHAPES.bar
	local tone = if #bits > 1 then bits[2] else bits[1]
	local left = if tone == "accent" or tone == "prism"
		then colors.a
		else rgb(EYE_COLORS[tone] or { 255, 255, 255 })
	local right = if tone == "prism" then colors.p else left
	if colors.eyeOverride then
		left, right = colors.eyeOverride, colors.eyeOverride
	end
	-- the eye shape's glow meshes (round 3, Config.EyeArt, art/blender/eyes.py) once imported, else neon parts
	local shapeName = if #bits > 1 and EYE_SHAPES[bits[1]] then bits[1] else "bar"
	local glow = { eye1 = left, eye2 = right, p = left } :: any
	if pieceMeshes(char, folder, "eyes", shapeName, glow, nil, "Eye") then
		return
	end
	local size, x, y, tilt, form, single = shape[1], shape[2], shape[3], shape[4], shape[5], shape[6]
	for i, sx in (if single then { 0 } else { -1, 1 }) do
		make(char, folder, "Eye", {
			at = "head",
			size = size,
			cf = CFrame.new(sx * x, y, -head.Size.Z / 2 - 0.01) * CFrame.Angles(0, 0, math.rad(-sx * tilt)),
			color = "eye" .. i,
			shape = form,
			neon = true,
		}, { ["eye1"] = left, ["eye2"] = right, p = left } :: any)
	end
end

-- An aura's effects-library layers (Config.Creator.auraFx, creator art round 2): one emitter a layer, each on its
-- own see-through box welded to the root (at the feet for a low layer) so it emits through that volume, each with
-- its library texture and flipbook. The boxes live in the look's folder, so clear() takes them away.
-- A layer with head = true burns off the head top instead (2026-11-21: the elemental hair, over the catalog hair).
local function auraLayers(root: BasePart, folder: Instance, layers: { any }, colors: Colors, head: BasePart?)
	local tex = (Config :: any).Fx.lib.textures
	for i, l in layers do
		local box = Instance.new("Part")
		box.Name = "AuraBox"
		box.Size = Vector3.new(l.box[1], l.box[2], l.box[3])
		box.Transparency = 1
		box.Massless = true
		box.CanCollide = false
		box.CanTouch = false
		box.CanQuery = false
		box.CastShadow = false
		local at: BasePart = if l.head and head then head else root
		box.CFrame = if at == head
			then at.CFrame * CFrame.new(0, at.Size.Y * 0.45, 0.05)
			else root.CFrame * CFrame.new(0, if l.low then -2.6 else 0, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = at
		weld.Part1 = box
		weld.Parent = box
		box.Parent = folder
		local e = Instance.new("ParticleEmitter")
		e.Name = "CreatorAura" .. i
		local t = tex[l.tex]
		local uploaded = t and t.id and t.id > 0
		e.Texture = if uploaded then "rbxassetid://" .. tostring(t.id) else (t and t.builtin or "")
		if uploaded and t.flip == 4 then
			e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
			e.FlipbookMode = Enum.ParticleFlipbookMode.Loop
		end
		e.Rate = l.rate
		e.Lifetime = NumberRange.new(l.life[1], l.life[2])
		e.Speed = NumberRange.new(l.speed[1], l.speed[2])
		e.SpreadAngle = Vector2.new(l.spread, l.spread)
		e.Acceleration = Vector3.new(0, l.rise, 0)
		e.EmissionDirection = Enum.NormalId.Top
		e.LightEmission = l.light
		e.Size = NumberSequence.new(l.size[1], l.size[2])
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, l.alpha),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.RotSpeed = NumberRange.new(-l.spin, l.spin)
		e.Rotation = NumberRange.new(0, 360)
		e.Color = ColorSequence.new(colors[l.colors[1]] or colors.a, colors[l.colors[2]] or colors.white)
		if l.streak then
			e.Orientation = Enum.ParticleOrientation.VelocityParallel
		end
		e.Shape = Enum.ParticleEmitterShape.Box
		e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Parent = box
	end
end

LookKit.auraLayers = auraLayers -- (AuraFx.form: the power-up forms' layers)

local function aura(char: Model, folder: Instance, kit: string, colors: Colors)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local a = AURAS[kit]
	local fx = C.auraFx
	local layers = fx and fx.on == true and fx.kits[kit]
	if root and layers then
		local head = char:FindFirstChild("Head")
		auraLayers(root, folder, layers, colors, if head and head:IsA("BasePart") then head else nil)
		return
	end
	if not root or not a then
		return
	end
	local att = Instance.new("Attachment")
	att.Name = "AuraPoint"
	att.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Name = "CreatorAura"
	e.Rate = a.rate
	e.Lifetime = NumberRange.new(a.life * 0.7, a.life)
	e.Speed = NumberRange.new(a.speed * 0.5, a.speed)
	e.SpreadAngle = Vector2.new(25, 25)
	e.Acceleration = Vector3.new(0, a.speed, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.LightEmission = a.light
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, a.size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(colors[a.colors[1]] or colors.a, colors[a.colors[2]] or colors.white)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = att
	-- the attachment lives on the root, so the folder tracks it for cleanup
	local tag = Instance.new("ObjectValue")
	tag.Name = "AuraRef"
	tag.Value = att
	tag.Parent = folder
end

local function trail(char: Model, folder: Instance, kit: string, colors: Colors)
	local t = TRAILS[kit]
	if not t then
		return
	end
	local function one(partRole: string, top: Vector3, bottom: Vector3)
		local part = bodyPart(char, partRole)
		if not part then
			return
		end
		local a0 = Instance.new("Attachment")
		a0.Name = "TrailTop"
		a0.Position = top
		a0.Parent = part
		local a1 = Instance.new("Attachment")
		a1.Name = "TrailBottom"
		a1.Position = bottom
		a1.Parent = part
		local tr = Instance.new("Trail")
		tr.Name = "CreatorTrail"
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Lifetime = t.life
		tr.MinLength = 0.2
		tr.LightEmission = t.light
		tr.FaceCamera = true
		tr.WidthScale = NumberSequence.new(1, 0.1)
		tr.Transparency = NumberSequence.new(t.alpha, 1)
		local own = (t :: any).colors
		local c0 = if own
			then colors[own[1]] or colors.a
			elseif t.grey then Color3.fromRGB(150, 150, 160)
			else colors.a
		local c1 = if own
			then colors[own[2]] or colors.p
			elseif t.grey then Color3.fromRGB(90, 90, 100)
			else colors.p
		tr.Color = ColorSequence.new(c0, c1)
		-- the trail's own strip from the effects textures (Config.Creator.trailFx), once uploaded
		local tf = C.trailFx
		local tex = tf and tf.on == true and tf.kits[kit]
		if tex and tex.id ~= 0 then
			tr.Texture = "rbxassetid://" .. tostring(tex.id)
			tr.TextureMode = if tex.mode == "Wrap" then Enum.TextureMode.Wrap else Enum.TextureMode.Stretch
			tr.TextureLength = tex.length or 1
			tr.Transparency = NumberSequence.new(0, 1)
		end
		tr.Parent = part
		for _, inst in { a0, a1 } do
			local tag = Instance.new("ObjectValue")
			tag.Name = "TrailRef"
			tag.Value = inst
			tag.Parent = folder
		end
	end
	if t.hands then
		one("lhand", Vector3.new(0, 0.2, 0), Vector3.new(0, -0.2, 0))
		one("rhand", Vector3.new(0, 0.2, 0), Vector3.new(0, -0.2, 0))
	else
		one("torso", Vector3.new(0, t.width / 2, 0.5), Vector3.new(0, -t.width / 2, 0.5))
	end
end

-- A flat mask's head decals (Config.Creator.maskArt, art/clothes/masks.py), once every image its kit lists is
-- uploaded: the front over the face decal, the side on the left and right, the back (or the side), the top,
-- each tinted by its colour role. Returns true when the decals stand in for the kit's parts.
local MASK_SIDES = { "front", "side", "back", "top" }
local function maskDecals(char: Model, kit: string, colors: Colors): boolean
	local MA = C.maskArt
	local art = MA and MA.on == true and MA.kits[kit]
	local head = char:FindFirstChild("Head")
	if not (art and head and head:IsA("BasePart")) then
		return false
	end
	for _, key in MASK_SIDES do
		if art[key] == 0 then
			return false
		end
	end
	local tint = colors[art.tint or "p"] or colors.p
	local function put(id: number, face: Enum.NormalId)
		local d = Instance.new("Decal")
		d.Name = "HeroMask"
		d.Texture = "rbxassetid://" .. id
		d.Face = face
		d.Color3 = tint
		d.ZIndex = 2 -- over the face decal
		d.Parent = head
	end
	put(art.front, Enum.NormalId.Front)
	if art.side then
		put(art.side, Enum.NormalId.Left)
		put(art.side, Enum.NormalId.Right)
	end
	local back = art.back or art.side
	if back then
		put(back, Enum.NormalId.Back)
	end
	if art.top then
		put(art.top, Enum.NormalId.Top)
	end
	return true
end

-- A cape's meshes (Config.CapeArt, art/blender/capes.py), once nate has imported art/export/Capes.fbx as
-- ReplicatedStorage.Art.Capes: every piece of the style ("cape:<style>") cloned, sized with the torso, welded to
-- the UpperTorso at its fitted box and coloured by its role (glow pieces Neon). Nothing is made unless every
-- piece's mesh is there (then the box cape stays). Returns true when the meshes stand in for the kit's parts.
local markSway: (Model, Instance, number) -> ()
local function capeMeshes(
	char: Model,
	folder: Instance,
	kit: string,
	colors: Colors,
	mat: Enum.Material?
): boolean
	local style = string.match(kit, "^cape:(.+)$")
	local fit = style and (Config :: any).CapeArt and (Config :: any).CapeArt[style]
	local art = ReplicatedStorage:FindFirstChild("Art")
	local lib = art and art:FindFirstChild("Capes")
	local torso = char:FindFirstChild("UpperTorso")
	if not (fit and lib and torso and torso:IsA("BasePart")) then
		return false
	end
	local srcs = {}
	for i, row in fit.pieces do
		local found = lib:FindFirstChild(row.mesh, true)
		if not (found and found:IsA("MeshPart")) then
			return false
		end
		srcs[i] = found
	end
	local shift, f = fitFrame(torso)
	for i, row in fit.pieces do
		local p = MeshFix.clone(srcs[i])
		for _, c in p:GetChildren() do
			c:Destroy()
		end
		p.Name = "back"
		p.Size = Vector3.new(row.size[1], row.size[2], row.size[3]) * f
		p.Color = colors[row.role] or colors.p
		p.Material = if row.glow then Enum.Material.Neon else (mat or Enum.Material.SmoothPlastic)
		p.Transparency = 0
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		-- the fitted box's centre, then the import's own turn (Shared.MeshFix: Open Cloud turned every cape mesh 180
		-- degrees about y in its box, so the drape and its collar swung to the wrong side of the torso)
		p.CFrame = torso.CFrame
			* CFrame.new(shift + Vector3.new(row.offset[1], row.offset[2], row.offset[3]) * f)
			* MeshFix.of(p)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = torso
		weld.Part1 = p
		weld.Parent = p
		p.Parent = folder
	end
	return true
end

-- The worn meshes of creator art round 2 (2026-11-18): the head pieces (Config.HeadArt, art/blender/heads.py),
-- gloves (GloveArt, hands.py), boots (BootArt, feet.py), and coats and scarves (CoatArt, coats.py), once nate has
-- imported their FBX as ReplicatedStorage.Art.Heads, .Gloves, .Boots and .Coats; round 3 (2026-11-18) the belts
-- (BeltArt, belts.py), shoulders (ShoulderArt, shoulders.py), back bling (BackArt, backs.py) and headwear (HatArt,
-- hats.py) as .Belts, .Shoulders, .Backs and .Hats, the hair styles (HairArt, hair.py) as .Hair and the glowing eye
-- shapes (EyeArt, eyes.py) as .Eyes. Each piece is cloned, welded to its own body part (a role in ATTACH) at its
-- fitted box, sized with that part and coloured by its role (glow pieces Neon, a lens stays Glass, the slot's
-- material over the rest). The same fall-back rule as the capes: nothing is made unless every piece's mesh and body
-- part is there (then the part-built kit stays). Returns true and the kit's fit when the meshes stand in for the
-- kit's parts.
local MESH_LIBS: { [string]: { string } } = {
	head = { "Heads", "HeadArt" },
	hands = { "Gloves", "GloveArt" },
	feet = { "Boots", "BootArt" },
	back = { "Coats", "CoatArt" },
	belt = { "Belts", "BeltArt" },
	shoulders = { "Shoulders", "ShoulderArt" },
	backpack = { "Backs", "BackArt" },
	hat = { "Hats", "HatArt" },
	hair = { "Hair", "HairArt" },
	eyes = { "Eyes", "EyeArt" },
	ears = { "Ears", "EarArt" },
	neck = { "Necks", "NeckArt" },
	wrist = { "Wrists", "WristArt" },
	arms = { "Arms", "ArmArt" },
}
-- the cross-tab packs, each keyed by a kit prefix and good on any tab: the 2026-11-21 look-alike pieces
-- (art/blender/cosplay.py, every kit cp_) and the 2026-11-22 anime pack (art/blender/anime.py, every kit an_).
-- The fit for a kit the tab's own fit has no row for, and the Art folder and Config fit it comes from.
local PACKS: { [string]: { string } } = {
	cp_ = { "Cosplay", "CosplayArt" },
	an_ = { "Anime", "AnimeArt" },
}
local function packOf(kit: string): ({ string }?, any)
	local lib = PACKS[string.sub(kit, 1, 3)]
	local fits = lib and (Config :: any)[lib[2]]
	if not (lib and fits and fits[kit]) then
		return nil, nil
	end
	return lib, fits[kit]
end
local function cosplayFit(kit: string): any
	local _, fit = packOf(kit)
	return fit
end
-- PLACEHOLDER ART: a pack kit's (cp_, an_) part-built stand-in while its Art folder is not there (a block per mesh, in the mesh's
-- fitted box, colour role, glow and material)
local function cosplaySpecs(kit: string?): { Spec }?
	local fit = kit and cosplayFit(kit)
	if not fit then
		return nil
	end
	local out: { Spec } = {}
	for _, row in fit.pieces do
		table.insert(out, {
			at = row.at,
			size = Vector3.new(row.size[1], row.size[2], row.size[3]),
			cf = CFrame.new(row.offset[1], row.offset[2], row.offset[3]),
			color = row.role,
			neon = row.glow or nil,
			alpha = row.alpha,
			mat = if row.mat then (Enum.Material :: any)[row.mat] else nil,
		})
	end
	return out
end
LookKit._cosplaySpecs = cosplaySpecs
function pieceMeshes(
	char: Model,
	folder: Instance,
	tab: string,
	kit: string,
	colors: Colors,
	mat: Enum.Material?,
	name: string?
): (boolean, any)
	local lib = MESH_LIBS[tab]
	local fits = lib and (Config :: any)[lib[2]]
	local fit = fits and fits[kit]
	if not fit then
		local packLib, packFit = packOf(kit)
		fit = packFit
		lib = packLib or lib
	end
	local art = ReplicatedStorage:FindFirstChild("Art")
	local src = art and lib and art:FindFirstChild(lib[1])
	if not (fit and src) then
		return false, nil
	end
	local srcs: { MeshPart } = {}
	local parts: { BasePart } = {}
	for i, row in fit.pieces do
		local found = src:FindFirstChild(row.mesh, true)
		local a = ATTACH[row.at]
		local part = a and char:FindFirstChild(a[1])
		if not (found and found:IsA("MeshPart") and part and part:IsA("BasePart")) then
			return false, nil
		end
		srcs[i] = found
		parts[i] = part
	end
	for i, row in fit.pieces do
		local part = parts[i]
		local shift, f = fitFrame(part)
		local p = MeshFix.clone(srcs[i])
		for _, c in p:GetChildren() do
			c:Destroy()
		end
		p.Name = name or tab
		p.Size = Vector3.new(row.size[1], row.size[2], row.size[3]) * f
		p.Color = colors[row.role] or colors.p
		local own = if row.mat then (Enum.Material :: any)[row.mat] else nil
		p.Material = if row.glow
			then Enum.Material.Neon
			elseif row.mat == "Glass" then Enum.Material.Glass
			else (mat or own or Enum.Material.SmoothPlastic)
		p.Transparency = row.alpha or 0
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		-- the fitted box's centre, then the import's own turn (Shared.MeshFix: a visor, a hood or a toe cap faced
		-- backwards in its box until this)
		p.CFrame = part.CFrame
			* CFrame.new(shift + Vector3.new(row.offset[1], row.offset[2], row.offset[3]) * f)
			* MeshFix.of(p)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Part1 = p
		weld.Parent = p
		p.Parent = folder
	end
	return true, fit
end

-- (tests/model_fit_test.luau places every mesh kit through these, the game's own code)
LookKit._pieceMeshes = pieceMeshes
LookKit._capeMeshes = capeMeshes

-- Cape sway (item 219, spec M11 "a sway tween"): the cape pieces just made that hang down past the torso's middle
-- (the drape, its lining, tatters and trim; not the yoke, clasps, collar or a mantle's shoulders) are marked Sway,
-- and Fx.CapeSway swings them about the collar on every device from the body's movement
markSway = function(char: Model, folder: Instance, from: number)
	local torso = char:FindFirstChild("UpperTorso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	local list = folder:GetChildren()
	for i = from + 1, #list do
		local p = list[i]
		if p:IsA("BasePart") and torso.CFrame:PointToObjectSpace(p.CFrame.Position).Y - p.Size.Y / 2 < 0 then
			p:SetAttribute("Sway", true)
		end
	end
end

-- Remove a look built by build() (the folder and the emitters and trails it made on body parts, and a mask's
-- decals on the head)
function LookKit.clear(char: Model)
	local head = char:FindFirstChild("Head")
	if head then
		for _, d in head:GetChildren() do
			if d.Name == "HeroMask" and d:IsA("Decal") then
				d:Destroy()
			end
		end
	end
	local old = char:FindFirstChild("HeroLook")
	if old then
		for _, ref in old:GetDescendants() do -- (the weapon's fist trails keep theirs in its folder)
			if ref:IsA("ObjectValue") and ref.Value then
				local v = ref.Value
				-- a trail on the body part goes with its attachments
				local parent = v.Parent
				if parent then
					for _, tr in parent:GetChildren() do
						if tr:IsA("Trail") and (tr.Attachment0 == v or tr.Attachment1 == v) then
							tr:Destroy()
						end
					end
				end
				v:Destroy()
			end
		end
		old:Destroy()
	end
end

-- Hide or bring back the player's own avatar items (AvatarService puts the avatar on; Shared.AvatarRules says
-- what the look covers): classic clothes move into AvatarStash and back (a Shirt only shows as a child of the
-- character), accessories turn see-through and back (their first transparency is kept on each part).
local function dressAvatar(char: Model, hides: AvatarRules.Hides)
	local stash = char:FindFirstChild("AvatarStash")
	if not stash then
		stash = Instance.new("Folder")
		stash.Name = "AvatarStash"
		stash.Parent = char
	end
	local function place(item: Instance, hidden: boolean)
		item.Parent = if hidden then stash else char
	end
	for _, holder in { char, stash :: Instance } do
		for _, d in holder:GetChildren() do
			if d:IsA("Shirt") or d:IsA("ShirtGraphic") then
				place(d, hides.shirt)
			elseif d:IsA("Pants") then
				place(d, hides.pants)
			end
		end
	end
	for _, acc in char:GetChildren() do
		if acc:IsA("Accessory") then
			local handle = acc:FindFirstChild("Handle")
			local att = handle and handle:FindFirstChildOfClass("Attachment")
			local kind = AvatarRules.kind(acc.AccessoryType.Name, att and att.Name)
			local hidden = hides.types[kind] == true
			for _, p in acc:GetDescendants() do
				if p:IsA("BasePart") or p:IsA("Decal") then
					local base = p:GetAttribute("AvatarAlpha")
					if type(base) ~= "number" then
						base = p.Transparency
						p:SetAttribute("AvatarAlpha", base)
					end
					p.Transparency = if hidden then 1 else base :: number
				end
			end
		end
	end
	local head = char:FindFirstChild("Head")
	local decal = head and head:FindFirstChild("face")
	if decal and decal:IsA("Decal") then
		decal.Transparency = if hides.face then 1 else 0
	end
end

-- The avatar's own colours back on the body (kept by AvatarService), with the look's skin (if it picks one) in
-- place of the avatar's skin; returns the skin colour the look's skin-coloured pieces use
local function avatarColors(char: Model, look: any): Color3?
	local stash = char:FindFirstChild("AvatarStash")
	local own = stash and stash:FindFirstChild("AvatarColors")
	if not own or not own:IsA("BodyColors") then
		return nil
	end
	local skin = own.HeadColor3
	local pick = C.skins[look.skin or 0]
	local swap = if (look.skin or 0) ~= 0 and pick then rgb(pick) else nil
	local bc = char:FindFirstChildOfClass("BodyColors") or Instance.new("BodyColors")
	for _, field in
		{ "HeadColor3", "TorsoColor3", "LeftArmColor3", "RightArmColor3", "LeftLegColor3", "RightLegColor3" }
	do
		local c: Color3 = (own :: any)[field];
		(bc :: any)[field] = if swap and c == skin then swap else c
	end
	bc.Parent = char
	-- the parts too (the same as BodyColors does), so nothing waits on the Humanoid's appearance pass
	local byPart = {
		Head = bc.HeadColor3,
		UpperTorso = bc.TorsoColor3,
		LowerTorso = bc.TorsoColor3,
		LeftUpperArm = bc.LeftArmColor3,
		LeftLowerArm = bc.LeftArmColor3,
		LeftHand = bc.LeftArmColor3,
		RightUpperArm = bc.RightArmColor3,
		RightLowerArm = bc.RightArmColor3,
		RightHand = bc.RightArmColor3,
		LeftUpperLeg = bc.LeftLegColor3,
		LeftLowerLeg = bc.LeftLegColor3,
		LeftFoot = bc.LeftLegColor3,
		RightUpperLeg = bc.RightLegColor3,
		RightLowerLeg = bc.RightLegColor3,
		RightFoot = bc.RightLegColor3,
	}
	for name, c in byPart do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Color = c
			p.Material = Enum.Material.Plastic
		end
	end
	return swap or skin
end

-- The classic clothes (no suit): our own Shirt and Pants (Config.Creator.clothes, tinted by the slot's main
-- colour, the shirt's default the whole-hero primary, the pants' the secondary) on a Humanoid body, with the
-- skin under them; a body with no Humanoid (an HQ mannequin) or a kit not uploaded yet is painted in the
-- clothes' colours instead. A legs piece paints the legs and the pants stay off.
local function classicClothes(
	char: Model,
	look: any,
	colors: Colors,
	shirtKit: string?,
	pantsKit: string?,
	legPaint: { Color3 }?,
	skinMat: Enum.Material?
)
	local CC = C.clothes
	local hum = char:FindFirstChildOfClass("Humanoid")
	local shirtTint = (slotColors(colors, look, "shirt")).p
	local pantsTint = if look.tints and look.tints.pants
		then (slotColors(colors, look, "pants")).p
		else colors.s
	local shirtId = if shirtKit and hum then CC.shirts[shirtKit] or 0 else 0
	local pantsId = if pantsKit and hum and not legPaint then CC.pants[pantsKit] or 0 else 0
	local top = if shirtId ~= 0 or not shirtKit then colors.skin else shirtTint
	local legs = if pantsId ~= 0 or not pantsKit then colors.skin else pantsTint
	for _, p in char:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			local n = p.Name
			local c: Color3? = nil
			if n == "Head" then
				c = colors.skin
			elseif string.find(n, "LowerTorso") then
				c = if legPaint then legPaint[1] elseif pantsId ~= 0 or not pantsKit then top else pantsTint
			elseif string.find(n, "Torso") or string.find(n, "Arm") or string.find(n, "Hand") then
				c = top
			elseif string.find(n, "Leg") or string.find(n, "Foot") then
				c = if legPaint
					then (if string.find(n, "LowerLeg") then legPaint[2] else legPaint[1])
					else legs
			end
			if c then
				p.Color = c
				p.Material = if c == colors.skin and skinMat then skinMat else Enum.Material.SmoothPlastic
			end
		end
	end
	local bc = char:FindFirstChildOfClass("BodyColors")
	if bc then
		bc:Destroy() -- the parts carry the colours (a BodyColors would repaint them)
	end
	if shirtId ~= 0 then
		local sh = Instance.new("Shirt")
		sh.Name = "HeroShirt"
		sh.ShirtTemplate = "rbxassetid://" .. shirtId
		sh.Color3 = shirtTint
		sh.Parent = char
	end
	if pantsId ~= 0 then
		local pa = Instance.new("Pants")
		pa.Name = "HeroPants"
		pa.PantsTemplate = "rbxassetid://" .. pantsId
		pa.Color3 = pantsTint
		pa.Parent = char
	end
end

-- A suit's own classic Shirt and Pants overlay (Config.Creator.suitArt, art/clothes/suits.py) over its body paint:
-- each template is tinted by its colour role from the suit slot's colours, on a Humanoid body only (classic
-- clothing needs one), and only once uploaded (id 0: nothing, the part-built look as before). The pants step aside
-- for a Legs piece. Returns true when the uploaded shirt draws what the kit's flat parts drew (parts = false).
local function suitClothes(char: Model, kit: string, colors: Colors, legsPiece: boolean): boolean
	local SA = C.suitArt
	local art = SA and SA.on == true and SA.kits[kit]
	if not art or not char:FindFirstChildOfClass("Humanoid") then
		return false
	end
	local tints = art.tint or {}
	local function tint(i: number): Color3
		return colors[tints[i] or "a"] or colors.a
	end
	if art.shirt ~= 0 then
		local sh = Instance.new("Shirt")
		sh.Name = "HeroShirt"
		sh.ShirtTemplate = "rbxassetid://" .. art.shirt
		sh.Color3 = tint(1)
		sh.Parent = char
	end
	if art.pants ~= 0 and not legsPiece then
		local pa = Instance.new("Pants")
		pa.Name = "HeroPants"
		pa.PantsTemplate = "rbxassetid://" .. art.pants
		pa.Color3 = tint(2)
		pa.Parent = char
	end
	return art.shirt ~= 0 and art.parts == false
end

-- A Legs piece's own classic Pants overlay (Config.Creator.legsArt, art/clothes/legs.py) over its leg paint, tinted
-- by its colour role from the legs slot's colours, on a Humanoid body only and once uploaded (id 0: nothing, the
-- part-built look). Returns true when the overlay draws what the kit's flat parts drew (parts = false).
local function legsClothes(char: Model, kit: string, colors: Colors): boolean
	local LA = C.legsArt
	local art = LA and LA.on == true and LA.kits[kit]
	if not art or art.pants == 0 or not char:FindFirstChildOfClass("Humanoid") then
		return false
	end
	for _, c in char:GetChildren() do
		if c:IsA("Pants") then
			c:Destroy() -- one Pants on a body (a suit's pants already step aside for a Legs piece)
		end
	end
	local pa = Instance.new("Pants")
	pa.Name = "HeroPants"
	pa.PantsTemplate = "rbxassetid://" .. art.pants
	pa.Color3 = colors[art.tint or "s"] or colors.s
	pa.Parent = char
	return art.parts == false
end
LookKit.legsClothes = legsClothes

-- Roblox catalog items (nate, 2026-11-18: catalog faces, hair and facial hair, never our own). Faces are classic
-- Face assets whose image id sits in Config.CatalogLooks; hair and beards are catalog accessories that
-- CatalogLookService loads on the server into ReplicatedStorage.CatalogLooks (one Accessory per asset id), so
-- every device clones the same item. Welded by its own attachment to the matching one on the body, the way
-- Humanoid:AddAccessory fits it, so it sits exactly as on a Roblox avatar.
-- nate's playtests 4 and 5 (2026-11-20/21: "Faces dont change btw no matter what i pick"): the pick reaches
-- the head's face decal in every test outside Roblox, so this keeps it there in the real engine and says so in
-- Studio's Output: the head remembers the face it should show; anything that writes another texture onto the
-- face decal afterwards (the engine re-dressing a body, a copy) is put back, and other front decals on the head
-- (a second face from a body or a description) are hidden. In Studio a line names the face and anything odd on
-- the head (a dynamic head's FaceControls, a mesh texture with a baked face), for Studio item 805.
local IS_STUDIO = (function()
	local ok, yes = pcall(function()
		return game:GetService("RunService"):IsStudio()
	end)
	return ok and yes == true
end)()
local faceGuards: { [Instance]: RBXScriptConnection } = setmetatable({}, { __mode = "k" }) :: any
local function guardFace(head: BasePart, decal: Decal, tex: string)
	head:SetAttribute("HeroFace", tex)
	for _, d in head:GetChildren() do
		if d ~= decal and d:IsA("Decal") and d.Face == Enum.NormalId.Front and d.Name ~= "EmblemArt" then
			d.Transparency = 1 -- a second face under or over ours
		end
	end
	if not faceGuards[decal] then
		local ok, conn = pcall(function()
			return decal:GetPropertyChangedSignal("Texture"):Connect(function()
				local want = head:GetAttribute("HeroFace")
				if type(want) == "string" and decal.Texture ~= want then
					if IS_STUDIO then
						warn("[Face] something set the face to", decal.Texture, "- putting back", want)
					end
					decal.Texture = want
				end
			end)
		end)
		if ok then
			faceGuards[decal] = conn
		end
	end
	if IS_STUDIO then
		local odd = {}
		if head:FindFirstChildOfClass("FaceControls") then
			table.insert(odd, "FaceControls (a dynamic head: its face is in the mesh)")
		end
		if head:IsA("MeshPart") and head.TextureID ~= "" then
			table.insert(odd, "a mesh texture " .. head.TextureID)
		end
		print(
			"[Face]",
			head.Parent and head.Parent.Name,
			tex,
			if #odd > 0 then table.concat(odd, ", ") else ""
		)
	end
end

local CATALOG_FACE: { [number]: number } = {}
for _, row in Config.CatalogLooks.faces do
	CATALOG_FACE[row[2]] = row[3]
end
local function catalogId(kit: string?): number?
	if type(kit) ~= "string" or string.sub(kit, 1, 4) ~= "cat:" then
		return nil
	end
	return tonumber(string.sub(kit, 5))
end
LookKit.catalogId = catalogId

local function findAttachment(char: Model, name: string): Attachment?
	for _, p in char:GetChildren() do
		if p:IsA("BasePart") then
			local a = p:FindFirstChild(name)
			if a and a:IsA("Attachment") then
				return a
			end
		end
	end
	return nil
end

local function catalogAccessory(char: Model, folder: Instance, id: number): boolean
	local lib = ReplicatedStorage:FindFirstChild("CatalogLooks")
	local src = lib and lib:FindFirstChild(tostring(id))
	if not src or not src:IsA("Accessory") then
		return false -- not loaded yet (CatalogLookService rebuilds every look once it is)
	end
	local acc = src:Clone()
	local handle = acc:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		acc:Destroy()
		return false
	end
	local own: Attachment? = nil
	for _, c in handle:GetChildren() do
		if c:IsA("Attachment") then
			own = c
			break
		end
	end
	local at = own and findAttachment(char, own.Name)
	local head = char:FindFirstChild("Head")
	local part = if at then at.Parent :: BasePart else head :: BasePart?
	if not part then
		acc:Destroy()
		return false
	end
	for _, d in acc:GetDescendants() do
		if d:IsA("Weld") or d:IsA("WeldConstraint") or d:IsA("LuaSourceContainer") then
			d:Destroy()
		end
	end
	handle.Anchored = false
	handle.Massless = true
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	if at and own then
		handle.CFrame = at.WorldCFrame * own.CFrame:Inverse()
	else
		handle.CFrame = part.CFrame * CFrame.new(0, part.Size.Y / 2, 0)
	end
	local w = Instance.new("Weld")
	w.Name = "AccessoryWeld"
	w.Part0 = part
	w.Part1 = handle
	w.C0 = part.CFrame:ToObjectSpace(handle.CFrame)
	w.Parent = handle
	acc.Parent = folder
	return true
end

-- NPC looks (nate's playtest, 2026-11-19: NPCs should look like Roblox avatars; 2026-11-18: never our own
-- faces, hair, facial hair or eyes): a look still naming one of the old drawn hairs or faces (the configs' NPCs,
-- fakes and givers) wears a Roblox catalog one instead, picked by the old piece's name so it is the same every
-- time; the retired face tabs (eyes, beard, face details, makeup) are not drawn at all.
local function nameHash(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 1000003
	end
	return h
end
local function catalogHairFor(kit: string): number?
	local list = Config.CatalogLooks.hair
	if #list == 0 then
		return nil
	end
	return list[nameHash(kit) % #list + 1][2]
end
local function catalogFaceFor(kit: string): number?
	local list = Config.CatalogLooks.faces
	if #list == 0 then
		return nil
	end
	return list[nameHash(kit) % #list + 1][3]
end
local RETIRED: { [string]: boolean } = {}
for _, t in C.tabs do
	-- a hidden tab, or a catalog tab whose drawn styles are never worn (facial hair: only catalog beards show)
	if t.hidden or t.drawnRetired then
		RETIRED[t.id] = true
	end
end
LookKit.retired = RETIRED
-- A catalog accessory that has not loaded yet goes on once it arrives (if the look is still worn)
local function catalogSoon(char: Model, folder: Instance, id: number)
	if catalogAccessory(char, folder, id) then
		return
	end
	local lib = ReplicatedStorage:FindFirstChild("CatalogLooks")
	if not lib then
		return
	end
	local conn: RBXScriptConnection? = nil
	conn = lib.ChildAdded:Connect(function(c)
		if not folder.Parent then
			(conn :: RBXScriptConnection):Disconnect()
		elseif c.Name == tostring(id) then
			(conn :: RBXScriptConnection):Disconnect()
			catalogAccessory(char, folder, id)
		end
	end)
end

-- Build a whole look (LookService adds the gear styles the look does not cover). Returns the folder.
-- The body wears its body set and is shaped first (build, height, gender), so every piece is sized for it.
local NEW_SLOTS = {
	"beard",
	"face",
	"makeup",
	"hat",
	"ears",
	"shoulders",
	"neck",
	"arms",
	"wrist",
	"belt",
	"backpack",
	"tail",
}
-- weapon (optional): a WeaponRules weapon look, built in a "Weapon" folder inside the look
function LookKit.build(char: Model, look: any, weapon: any?): Folder
	LookKit.clear(char)
	-- a hero wearing the player's own avatar keeps the classic blocky body (no body set, build or height)
	-- (an NpcRig is laid out for its body already: NpcRig.build marks it LaidOut, its set meshes picked there)
	local avatar = char:GetAttribute("Avatar") == true
	if not avatar and C.bodyStep then
		if char:GetAttribute("LaidOut") ~= true then
			LookKit.wearBodySet(char, look)
			LookKit.shapeBody(char, look)
		end
	end
	for _, name in { "HeroShirt", "HeroPants" } do
		local old = char:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local folder = Instance.new("Folder")
	folder.Name = "HeroLook"
	local colors = LookKit.colors(look)
	local function kitOf(tab: string): string?
		local i = look.pieces[tab] or 0
		local p = if i > 0 then CreatorRules.piece(Config, tab, i) else nil
		return p and p.kit
	end
	-- the body: suit colours, skin (a fantasy skin has its own material), and the legs piece's paint
	local fantasy = C.fantasySkins[look.skin]
	local skinMat: Enum.Material? = if fantasy then (Enum.Material :: any)[fantasy.mat] else nil
	local legsKit = kitOf("legs")
	local legDef = legsKit and PieceKits.legs[legsKit]
	local legColors, legMat = slotColors(colors, look, "legs")
	local legPaint = if legDef
		then { legColors[legDef.paint[1]] or legColors.s, legColors[legDef.paint[2]] or legColors.s }
		else nil
	local suitColors, suitMat = slotColors(colors, look, "suit")
	if avatar then
		-- the avatar's own colours (and skin, unless the look picks one); a suit or legs piece paints over them
		local skin = avatarColors(char, look)
		if skin and (look.skin or 0) == 0 then
			colors.skin = skin
			suitColors.skin = skin
		end
	end
	local suitKit = kitOf("suit")
	local classic = not suitKit and not avatar and C.clothes.on == true
	if classic then
		classicClothes(char, look, colors, kitOf("shirt"), kitOf("pants"), legPaint, skinMat)
	elseif suitKit or not avatar then
		local suit = suitKit or "plain"
		paintBody(char, suit, suitColors, skinMat, legPaint)
		-- the suit's own Shirt and Pants overlay, once uploaded, may stand in for its flat parts
		local drawn = suitKit ~= nil and suitClothes(char, suit, suitColors, legPaint ~= nil)
		if not drawn then
			addSpecs(char, folder, "Suit", KITS.suit[suit] or PieceKits.suit[suit], suitColors, suitMat)
		end
	elseif legPaint then
		-- no suit (the avatar's own top shows): the legs piece paints only the legs
		for _, p in char:GetChildren() do
			if p:IsA("BasePart") and (string.find(p.Name, "Leg") or string.find(p.Name, "Foot")) then
				p.Color = if string.find(p.Name, "LowerLeg") then legPaint[2] else legPaint[1]
			end
		end
	end
	local headFit: any = nil
	for _, tab in { "back", "head", "hands", "feet" } do
		local kit = kitOf(tab)
		local before = if tab == "back" then #folder:GetChildren() else 0
		local c, m = slotColors(colors, look, tab)
		-- the slot's own kits, then the 2026-11-17 extras in PieceKits
		local extra = PieceKits[tab]
		-- a flat mask's uploaded decals, a cape's imported meshes and the worn meshes stand in for their boxes
		local drawn = kit ~= nil
			and (
				(tab == "head" and maskDecals(char, kit, c))
				or (tab == "back" and capeMeshes(char, folder, kit, c, m))
			)
		if not drawn and kit then
			local fit
			drawn, fit = pieceMeshes(char, folder, tab, kit, c, m)
			if drawn and tab == "head" then
				headFit = fit
			end
		end
		if not drawn then
			addSpecs(
				char,
				folder,
				tab,
				kit and (KITS[tab][kit] or (extra and extra[kit]) or cosplaySpecs(kit)),
				c,
				m
			)
		end
		if tab == "back" and kit and string.sub(kit, 1, 5) == "cape:" then
			markSway(char, folder, before)
		end
	end
	-- the legs piece's own Pants overlay (not over the player's own avatar clothes), which may stand in for its parts
	local legsDrawn = legDef ~= nil and not avatar and legsClothes(char, legsKit :: string, legColors)
	if legDef and not legsDrawn then
		addSpecs(char, folder, "legs", legDef.parts, legColors, legMat)
	end
	-- headwear and masks may hide the hair (and a closed helm the face)
	local headKit = kitOf("head")
	local hatKit = kitOf("hat")
	-- a head mesh says itself whether it covers the hair (HeadArt hair = false)
	local headRow = headFit or (headKit and cosplayFit(headKit))
	local headHides = if headRow
		then headRow.hair == false
		else (headKit and (HIDES_HAIR[headKit] or PieceKits.maskHidesHair[headKit]))
	local hidesHair = headHides or (hatKit and PieceKits.hatHidesHair[hatKit])
	local hidesFace = hatKit ~= nil and PieceKits.hatHidesFace[hatKit] == true
	local hairKit = kitOf("hair")
	local hairCat = catalogId(hairKit)
	local hairSub = if hairKit and not hairCat then catalogHairFor(hairKit) else nil
	if hairCat then
		if not hidesHair then
			-- an NPC look built before CatalogLookService has loaded it gets it on arrival (heroes rebuild anyway)
			catalogSoon(char, folder, hairCat)
		end
	elseif hairSub then
		if not hidesHair then
			catalogSoon(char, folder, hairSub)
		end
	elseif hairKit and not hidesHair then
		-- the hair meshes (round 3, Config.HairArt, art/blender/hair.py) stand in for its parts once imported
		if not pieceMeshes(char, folder, "hair", hairKit, colors, nil, "Hair") then
			addSpecs(char, folder, "Hair", KITS.hair[hairKit] or PieceKits.hair[hairKit], colors)
		end
	end
	local eyeKit = if RETIRED.eyes then nil else kitOf("eyes")
	for _, slot in NEW_SLOTS do
		local kit = if RETIRED[slot] and not catalogId(kitOf(slot)) then nil else kitOf(slot)
		local covered = hidesFace and (slot == "face" or slot == "makeup" or slot == "beard")
		local cat = catalogId(kit)
		if cat then
			if not covered then
				-- (an NPC look built before CatalogLookService has loaded it gets it on arrival, like the hair)
				catalogSoon(char, folder, cat)
			end
		elseif kit and not covered then
			local c, m = slotColors(colors, look, slot)
			-- the round 3 meshes (belts, shoulders, back bling, headwear) stand in for their parts once imported
			if not pieceMeshes(char, folder, slot, kit, c, m) then
				addSpecs(
					char,
					folder,
					slot,
					((PieceKits :: any)[slot] or {})[kit] or cosplaySpecs(kit),
					c,
					m,
					slot == "face" and eyeKit ~= nil
				)
			end
		end
	end
	-- the default face decal steps aside for a Face piece or a closed helm; on the player's own avatar, every
	-- avatar item a piece covers hides (Shared.AvatarRules)
	if avatar then
		dressAvatar(char, AvatarRules.hides(look.pieces, hidesHair ~= nil and hidesHair ~= false, hidesFace))
	else
		local head = char:FindFirstChild("Head")
		local decal = head and head:FindFirstChild("face")
		if head and head:IsA("BasePart") and not (decal and decal:IsA("Decal")) then
			-- 2026-11-21 (nate: "changing faces doesn't work"): a head with no face decal (a body loaded without
			-- Roblox's default face, a copy that lost it) gets one, or the Face pick has nothing to draw on
			local d = Instance.new("Decal")
			d.Name = "face"
			d.Face = Enum.NormalId.Front
			d.Parent = head
			decal = d
		end
		if decal and decal:IsA("Decal") then
			-- a Roblox catalog face (Config.CatalogLooks), else an older save's shared face, else Roblox's own
			local visage = kitOf("visage")
			local img = CATALOG_FACE[catalogId(visage) or 0]
				or (if visage and not catalogId(visage) then catalogFaceFor(visage) else nil)
			local f = Config.NpcLooks.faces[visage or ""]
			local tex = if img
				then "rbxassetid://" .. img
				elseif f and f.human ~= 0 then "rbxassetid://" .. f.human
				else "rbxasset://textures/face.png"
			decal.Texture = tex
			local faceKit = kitOf("face")
			local drawnFace = faceKit ~= nil and not (RETIRED.face and not catalogId(faceKit))
			decal.Transparency = if drawnFace or hidesFace then 1 else 0
			guardFace(head :: BasePart, decal :: Decal, tex)
			-- 2026-11-21 (nate: "the faces show up on like the top corner of each head model but the middle one is
			-- just the regular roblox smile"): drawn flat on the head's front (Shared.FlatFace), every character
			FlatFace.apply(head)
		end
	end
	local e = kitOf("emblem")
	if e then
		emblem(char, folder, e, (slotColors(colors, look, "emblem")))
	end
	if eyeKit and not hidesFace then
		eyes(char, folder, eyeKit, colors)
	end
	local auraKit = kitOf("aura")
	if auraKit then
		aura(char, folder, auraKit, colors)
	end
	local trailKit = kitOf("trail")
	if trailKit then
		trail(char, folder, trailKit, colors)
	end
	if weapon and weapon.id and weapon.id > 0 then
		local wf = Instance.new("Folder")
		wf.Name = "Weapon"
		wf.Parent = folder
		WeaponKit.build(char, wf, weapon, colors, make, bodyPart)
		if weapon.emblem and e then
			weaponEmblem(wf, e, (slotColors(colors, look, "emblem")))
		end
	end
	folder.Parent = char
	return folder
end

-- Show or hide the carried weapon (held with key 2; put away while the power is held)
function LookKit.showWeapon(char: Model, on: boolean)
	local folder = char:FindFirstChild("HeroLook")
	local wf = folder and folder:FindFirstChild("Weapon")
	if not wf then
		return
	end
	for _, p in wf:GetChildren() do
		if p:IsA("BasePart") then
			local base = p:GetAttribute("Alpha")
			if type(base) ~= "number" then
				base = p.Transparency
				p:SetAttribute("Alpha", base)
			end
			p.Transparency = if on then base :: number else 1
			for _, g in p:GetChildren() do
				if g:IsA("SurfaceGui") then
					g.Enabled = on -- the weapon's emblem goes with it
				end
			end
		end
	end
	-- the emblem's decals show on a see-through plate, so they hide by themselves
	for _, d in wf:GetDescendants() do
		if d:IsA("Decal") and d.Name == "EmblemArt" then
			d.Transparency = if on then 0 else 1
		end
	end
end

return LookKit
