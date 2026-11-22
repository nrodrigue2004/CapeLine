-- The Mimic path's numbers (Shapeshifter, 2026-11-21; nate picked Mix for the paths plan: Size, Morph, Mimic). Pure
-- data: Shared.MimicRules does the sums on the server (CombatService, StealthService) and the devices (Fx.MimicFx)
-- alike. Every number is a starting value to tune.
-- * skins (Material Skin): what the slap touched sets the skin: water under or round the feet, a car beside the
--   hero, a wall in front, else the hero's own quicksilver. Each skin is one buff (`buff`, `value`) and its extras
--   for the move's duration, and the fields its basic jab takes while it lasts (`basic`, over the Quicksilver Jab
--   row). Devices recolour the hero's own parts (`material`, `color`, `transparency`: a cheap Material and Color swap,
--   restored after; no extra parts) for the nearest `draw[preset]` heroes and their own always.
-- * guise (Robot Guise): the copied robot is the nearest within the row's guiseRange (else `default`); devices
--   recolour the hero to that robot's own body colours (Config.Enemies[kind].body) and add one visor part.
-- * echo (Echo Shot): the last hit the hero took, or a skill an ally cast within allyRange, inside `memory` s, sets
--   the family; each family is a fixed change to the Echo Shot row (never a copy of the hit itself).
-- * arms (Blade Arms): what the hammers add at a full charge.
-- * giant (Grand Mimicry): how big devices draw the copy.
return {
	draw = { low = 4, medium = 8, high = 14 }, -- skins and guises drawn on other heroes at once, nearest first
	skins = {
		-- nothing to touch: the hero's own liquid metal, light armour and a quicker step
		quicksilver = {
			id = 1,
			buff = "mitigation",
			value = 0.12,
			extra = { { "speed", 0.12 } },
			material = "Foil",
			color = { 200, 210, 228 },
			basic = {},
		},
		-- a wall: brick skin, tough; its jabs knock bricks out of walls (a little structure damage each)
		brick = {
			id = 2,
			buff = "mitigation",
			value = 0.3,
			extra = {},
			material = "Brick",
			color = { 178, 84, 62 },
			basic = { structDmg = 240, radius = 3.2 },
		},
		-- a car: steel skin, tough and strong, crowd control slides off it; its jabs knock robots back
		steel = {
			id = 3,
			buff = "mitigation",
			value = 0.22,
			extra = { { "power", 0.15 }, { "resist", 0.3 } },
			material = "DiamondPlate",
			color = { 150, 162, 176 },
			basic = { status = "knockback", knock = 8 },
		},
		-- water: a liquid body, attacks splash through it (evade) and it slips along; its jabs splash round the hit
		water = {
			id = 4,
			buff = "evade",
			value = 0.3,
			extra = { { "speed", 0.2 } },
			material = "Glass",
			color = { 70, 165, 255 },
			transparency = 0.3,
			basic = { radius = 6, status = "slow", slow = 0.7, statusDur = 1 },
		},
	},
	order = { "quicksilver", "brick", "steel", "water" }, -- the skins' ids on the wire (Skin attribute is the name)
	touch = {
		wall = 9, -- studs: a building this close in front or beside the hero is a wall to touch
		car = 12, -- a car (any vehicle throwable) this close
		wetBelow = 3.5, -- the hero's feet this far into the water (or deeper) is water
	},
	guise = {
		default = "SparkDrone", -- no robot in range: the most common street robot's look
		visor = { 1.3, 0.35, 0.2 }, -- the copied eyes' visor on the head (studs)
		scan = 0.45, -- seconds the copy's scan line takes on devices
	},
	echo = {
		memory = 8, -- seconds a hit (or an ally's skill) is remembered
		allyRange = 40, -- an ally's skill cast this close to the hero is remembered
		-- the families (ids on the wire, r.ef): what Echo Shot becomes. coeff multiplies the row's; the rest replace
		families = {
			self = { id = 1, coeff = 1 }, -- nothing to copy: the row as it is (a quicksilver bolt that slows)
			shot = { id = 2, coeff = 1.1, status = "stun", statusDur = 0.6 }, -- a robot's (or player's) shot
			blast = { id = 3, coeff = 1.0, radius = 9, status = "knockback", knock = 14 }, -- a bomb, a boss blast
			slam = { id = 4, coeff = 1.25, status = "knockup", statusDur = 0.8 }, -- a punch, a slam, a melee blow
		},
		ally = 1.1, -- an ally's skill echoed (its family as above, in that ally's path colours): this much more
	},
	arms = {
		hammerStun = 1.0, -- seconds the hammers stun
		hammerStruct = 1.6, -- the hammers' structure damage multiplier
		hammerCone = 0.7, -- the hammers' cone is this much narrower (a smash in front, not a sweep)
	},
	giant = {
		scale = 4.2, -- the copy's size over the robot's own
		every = 0.75, -- one copied attack a tick (the row's tick)
	},
	-- Mirror Double as a true copy of the hero (nate 2026-11-22: "mimic ability should have some sort of ability that
	-- creates a copy of player"; Shared.MirrorCopy, MinionService, Fx.MirrorCopyFx). The double is the hero's own
	-- body and look (its live character cloned on each device, a mirror shimmer over it), and it fights with the
	-- hero's own loadout moves at `share` of their power. Low health and glass: robots and enemy players can pop it
	-- into shards. Fair in PvP: past `reveal` s every device shows its mirror marker and outline.
	copy = {
		share = 0.35, -- each copied move lands at this share of its own coeff (the hero's stats: nothing sold changes it)
		swirlShare = 0.3, -- Mirror Swirl's copies (the capstone's three) each land at this share instead
		minCoeff = 0.12, -- never weaker than this
		moves = 2, -- the basic plus up to this many of the hero's slotted attacking skills, in turn
		fallback = "QuicksilverJab", -- nothing usable slotted: the Mimic basic
		shapes = {
			bolt = true,
			line = true,
			chain = true,
			cone = true,
			arc = true,
			area = true,
			place = true,
			nova = true,
		},
		areaMax = 8, -- a copied area move hits round its target this wide at most
		areaCap = 4, -- and on this many robots at most
		structMax = 500, -- a copied move's structure damage (at its share) never past this
		reveal = 1.5, -- seconds: then every device shows the copy's marker and outline (its hero's at once)
		pvpTaken = 1.5, -- an enemy player's hit on a copy counts this much (glass: a blow or two pops it)
		swirl = { time = 1.4, radius = 6, spin = 3.2, taunt = 22 }, -- Mirror Swirl: s, studs, radians a second, studs
		draw = { low = 2, medium = 4, high = 6 }, -- true copies drawn at once per preset (past it the chrome stand-in)
		parts = { low = 45, medium = 90, high = 150 }, -- a cloned body's part cap per preset (small extras go first)
		shards = { low = 6, medium = 10, high = 14 }, -- glass shards it pops into
		shimmer = { 60, 240, 255 }, -- the mirror shimmer and marker (the path's copy-scan cyan)
	},
}
