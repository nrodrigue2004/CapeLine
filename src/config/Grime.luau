-- The world's film grade for part tints (tone pass, nate 2026-12-24: "kiddish ... the NPCs, maybe the city look";
-- approved tone: a serious superhero movie). Most prop, vehicle, robot and boss tints live in tables that the Blender
-- scripts generate, so they are graded here, once, as Config loads (Config.init calls `apply`), instead of by hand in
-- files that the next export would write over. Looks only: no size, place or number a rule reads is touched.
-- modules: Config module -> { sat, value } and `skip` (keys left alone, with everything under them). A colour is a
-- { r, g, b } under one of `keys` (or a list of them, or the first item of a { { r, g, b }, "Material" } row in a module
-- marked `rows`). Kept: anything Neon (lights, screens, telegraphs), pure white (a baked texture shows through it) and
-- near-black. Greens that are clearly foliage go olive (`leaf`).
local Grime = {
	keys = {
		"color",
		"suit",
		"trim",
		"metal",
		"cape",
		"tint",
		"wall",
		"floor",
		"floor2",
		"ceiling",
		"shirt",
		"pants",
	},
	keepMats = { Neon = true, ForceField = true },
	leaf = { 0.6, 0.7, 0.4 },
	-- the art sets drawn by their own baked pictures: a dusty wash over the colour map (Shared.MeshFix.grime). Bosses run
	-- darkest; the hero's own gear, hair, faces and weapons are never touched
	sets = {
		Vehicles = { 176, 170, 160 },
		SetPieces = { 186, 178, 166 },
		Street = { 180, 174, 164 },
		Activity = { 190, 182, 170 },
		Alive = { 190, 184, 172 },
		PocketProps = { 180, 174, 164 },
		PocketProps2 = { 180, 174, 164 },
		PocketProps3 = { 180, 174, 164 },
		Shapes = { 180, 174, 164 },
		Life = { 184, 178, 164 },
		Park = { 180, 174, 160 },
		Hq = { 204, 198, 188 },
		News = { 196, 190, 180 },
		Bosses = { 152, 144, 134 },
		Bosses2 = { 152, 144, 134 },
		Bosses3 = { 158, 150, 140 },
		WindupGiant = { 150, 138, 124 },
		Bramblebeast = { 150, 142, 126 },
		Voidhound = { 178, 172, 168 },
	},
	setSkip = { "Rustjaw" }, -- (redesigned on its own)
	modules = {
		VehicleArt = { sat = 0.62, value = 0.72 },
		SetPieceArt = { sat = 0.62, value = 0.76 },
		ActivityArt = { sat = 0.66, value = 0.78 },
		AliveArt = { sat = 0.66, value = 0.8 },
		PocketPropArt = { sat = 0.62, value = 0.74 },
		PocketPropArt2 = { sat = 0.62, value = 0.74 },
		PocketPropArt3 = { sat = 0.62, value = 0.74 },
		WreckArt = { sat = 0.6, value = 0.8 },
		RailYardArt = { sat = 0.66, value = 0.82 },
		CraterArt = { sat = 0.7, value = 0.8 },
		HqArt = { sat = 0.72, value = 0.82 },
		HideoutArt = { sat = 0.75, value = 0.88 },
		RubbleArt = { sat = 0.6, value = 0.82 },
		Park = { sat = 0.6, value = 0.76, rows = true, keys = { "dogCoats", "duckKinds" } },
		Life = { sat = 0.6, value = 0.76 },
		Throw = { sat = 0.62, value = 0.8 },
		Hangouts = { sat = 0.6, value = 0.72 },
		-- robots: worn, muted, military (the famous fakes and the side quests' villains pose as people: a lighter touch)
		Enemies = {
			sat = 0.5,
			value = 0.74,
			skip = {
				"Radiant",
				"Bulwark",
				"Skylance",
				"HeadmasterHalo",
				"Redline",
				"MasqueARade",
				"EvilTwin",
			},
		},
		Rivals = { sat = 0.72, value = 0.84 },
		-- world bosses and finale giants, except Rustjaw Prime (redesigned on its own)
		BossArt = { sat = 0.62, value = 0.7, skip = { "RustjawPrime" } },
		FinaleArt = { sat = 0.62, value = 0.72 },
	},
}

local function triple(c: any): boolean
	return type(c) == "table"
		and #c == 3
		and type(c[1]) == "number"
		and type(c[2]) == "number"
		and type(c[3]) == "number"
		and c[1] >= 0
		and c[2] >= 0
		and c[3] >= 0
		and math.max(c[1], c[2], c[3]) <= 255
end

-- one colour graded (0 to 255 in and out)
function Grime.grade(c: { number }, sat: number, value: number): { number }
	local r, g, b = c[1], c[2], c[3]
	local hi, lo = math.max(r, g, b), math.min(r, g, b)
	if lo >= 250 or hi <= 34 then
		return { r, g, b }
	end
	if g == hi and g >= r * 1.25 and g >= b * 1.3 and g >= 90 then
		local L = Grime.leaf -- grass and leaves, not a green light or a robot's lime (those are Neon or in `keys` as eye)
		return { math.floor(g * L[1] + 0.5), math.floor(g * L[2] + 0.5), math.floor(g * L[3] + 0.5) }
	end
	local l = 0.299 * r + 0.587 * g + 0.114 * b
	local function one(x: number): number
		return math.clamp(math.floor((l + (x - l) * sat) * value + 0.5), 0, 255)
	end
	return { one(r), one(g), one(b) }
end

-- Grade every named module's tints in place (once, as Config loads)
function Grime.apply(Config: { [string]: any })
	local keyed: { [string]: boolean } = {}
	for _, k in Grime.keys do
		keyed[k] = true
	end
	for name, M in Grime.modules :: any do
		local root = Config[name]
		if type(root) ~= "table" then
			continue
		end
		local skip: { [any]: boolean } = {}
		for _, k in M.skip or {} do
			skip[k] = true
		end
		local extra: { [any]: boolean } = {}
		for _, k in M.keys or {} do
			extra[k] = true
		end
		local seen: { [any]: boolean } = {}
		local function set(t: any, k: any)
			local new = Grime.grade(t[k], M.sat, M.value)
			t[k] = new
			seen[new] = true
		end
		local function walk(t: any)
			if seen[t] or table.isfrozen(t) then
				return
			end
			seen[t] = true
			local mat = t.mat or t.material or (type(t[2]) == "string" and t[2])
			local lit = Grime.keepMats[mat]
			for k, v in t do
				if skip[k] or type(v) ~= "table" then
					continue
				end
				if triple(v) then
					if not lit and (keyed[k] or (M.rows and k == 1 and type(t[2]) == "string")) then
						set(t, k)
					end
				elseif (keyed[k] or extra[k]) and #v > 0 and not lit then
					-- a list of colours (or of colour pairs)
					for i, c in v do
						if triple(c) then
							set(v, i)
						elseif type(c) == "table" then
							for j, d in c do
								if triple(d) then
									set(c, j)
								end
							end
						end
					end
				else
					walk(v)
				end
			end
		end
		walk(root)
	end
end

return Grime
