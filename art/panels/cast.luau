-- cast.luau: the comic art pass's cast and pages as JSON for art/blender/panels.py (2026-11-19). Every guide
-- portrait (Config.Story.guides.speakers and the side quest givers, Config.SideQuests.givers) and every mentor
-- (Config.Mentors.list) as a person to stage on Roblox's blocky R15 body: their game outfit (the uploaded classic
-- clothes, Config.NpcLooks.people, else the creator look's colours, else a picked shirt and pants), their creator
-- pieces that show (hats, masks, capes), a Roblox catalog face and catalog hair (nate's hard rule: faces, hair,
-- facial hair and eyes only from the catalog). Every named person has an explicit catalog pick, the same one the
-- game wears (2026-11-19, the hair fit pass; Shared.PeopleLooks.catalogPick): a creator look names its catalog
-- face and hair pieces, everyone else has a row in Config.NpcLooks.cast.
-- Also every comic page panel (Config.Cinema.comic.pages) with its scene, colours, caption and shape.
-- Run from the repo root: lune run art/panels/cast.luau   (writes art/export/panels/cast.json)
local fs = require("@lune/fs")
local serde = require("@lune/serde")

local Config = require("../../src/config")

local function copy(t: any): any
	if type(t) ~= "table" then
		return t
	end
	local o = {}
	for k, v in t do
		o[k] = copy(v)
	end
	return o
end

local PeopleLooks = require("../../src/shared/PeopleLooks")

local faces = Config.CatalogLooks.faces
local hairs = Config.CatalogLooks.hair
local function faceByName(n: string): any
	for _, f in faces do
		if f[1] == n then
			return { name = f[1], asset = f[2], image = f[3] }
		end
	end
	error("no catalog face " .. n)
end
local function beardByName(n: string): any
	for _, b in Config.CatalogLooks.beards do
		if b[1] == n then
			return { name = b[1], asset = b[2] }
		end
	end
	error("no catalog beard " .. n)
end
local function hairByName(n: string): any
	for _, h in hairs do
		if h[1] == n then
			return { name = h[1], asset = h[2] }
		end
	end
	error("no catalog hair " .. n)
end

-- people with no clothes upload and no look: a hero shirt and pants (art/export/clothes/heroes, white
-- templates tinted as the game tints them) in their colours
local OUTFIT = {
	patch = { shirt = "Hoodie", shirtTint = { 40, 150, 170 }, pants = "Cargo", pantsTint = { 70, 70, 80 } },
	crane = { shirt = "Blazer", shirtTint = { 245, 245, 240 }, pants = "Slacks", pantsTint = { 40, 40, 46 } },
	insider = { shirt = "Hoodie", shirtTint = { 60, 40, 80 }, pants = "Joggers", pantsTint = { 30, 30, 36 } },
	toymaker = {
		shirt = "Sweater",
		shirtTint = { 150, 60, 50 },
		pants = "Chinos",
		pantsTint = { 90, 70, 50 },
	},
	lark = { shirt = "Bomber", shirtTint = { 230, 120, 40 }, pants = "Jeans", pantsTint = { 60, 80, 130 } },
	CaptainMeridian = { suit = { { 40, 70, 160 }, { 40, 70, 160 }, { 240, 200, 70 } } },
	OldBeacon = {
		shirt = "LeatherJacket",
		shirtTint = { 90, 110, 80 },
		pants = "Cargo",
		pantsTint = { 70, 60, 50 },
	},
	TheMargrave = {
		shirt = "Blazer",
		shirtTint = { 50, 30, 70 },
		pants = "Slacks",
		pantsTint = { 30, 24, 40 },
	},
	TheVelvetPaw = { suit = { { 120, 30, 60 }, { 40, 30, 40 }, { 40, 30, 40 } } },
	copy = { suit = { { 150, 152, 162 }, { 120, 122, 132 }, { 90, 92, 100 } } },
	-- Gale Warning (the free event, 2026-11-23): Captain Squall's steel weather-crew officer suit, Winnie
	-- Weatherby's presenter blazer
	squall = { suit = { { 60, 80, 95 }, { 150, 220, 210 }, { 40, 50, 60 } } },
	WeatherDesk = {
		shirt = "Blazer",
		shirtTint = { 60, 150, 140 },
		pants = "Slacks",
		pantsTint = { 40, 46, 60 },
	},
	-- missions lane (2026-11-20): Act 1's mission talks
	driver = {
		shirt = "ButtonShirt",
		shirtTint = { 70, 110, 160 },
		pants = "Slacks",
		pantsTint = { 40, 46, 60 },
	},
	lookout = {
		shirt = "LeatherJacket",
		shirtTint = { 40, 36, 44 },
		pants = "Jeans",
		pantsTint = { 50, 60, 90 },
	},
	grocer = { shirt = "Polo", shirtTint = { 200, 170, 90 }, pants = "Chinos", pantsTint = { 110, 90, 60 } },
	fence = { shirt = "Bomber", shirtTint = { 90, 50, 120 }, pants = "Cargo", pantsTint = { 40, 40, 46 } },
	producer = {
		shirt = "Turtleneck",
		shirtTint = { 30, 32, 40 },
		pants = "Slacks",
		pantsTint = { 30, 30, 36 },
	},
	stagehand = { shirt = "Hoodie", shirtTint = { 34, 34, 40 }, pants = "Cargo", pantsTint = { 46, 46, 52 } },
	parent = { shirt = "Sweater", shirtTint = { 150, 120, 90 }, pants = "Chinos", pantsTint = { 80, 70, 60 } }, -- a worn cardigan
	freed = {
		shirt = "Tee",
		shirtTint = { 150, 150, 154 },
		pants = "Sweatpants",
		pantsTint = { 110, 110, 116 },
	}, -- prison grey
}
-- speakers whose clothes, look or face come from another config row (Shared.PeopleLooks.SPEAKERS)
local PEOPLE = PeopleLooks.SPEAKERS
-- the same portrait as another key (one render)
local ALIAS = { PatchRelay = "patch", LodestarGiver = "lodestar", NightOwlRelay = "patch" }
-- speakers who wear a side quest giver's portrait (Act 3, 2026-11-22: the unmasked Chairman is Duchess Vanta)
local SPEAKER_ALIAS = { vanta = "Vanta" }

local P = Config.Creator.palette
local function pal(i: number?): any
	return if i and i > 0 then copy(P[i]) else nil
end

local function lookOf(key: string, sp: any): any
	if sp and sp.look then
		return sp.look
	end
	if key == "lodestar" then
		return Config.Story.opening.lodestar.look
	end
	local pk = PEOPLE[key]
	if pk then
		local d = Config.SideQuests.dress[pk]
		if d and d.look then
			return d.look
		end
		local e = Config.Enemies[pk]
		if e and e.fake and e.fake.look then
			return e.fake.look
		end
	end
	return nil
end

local function person(key: string, sp: any, extra: any?): any
	local look = lookOf(key, sp)
	local pk = PEOPLE[key] or key
	local people = Config.NpcLooks.people[pk]
	local p = (sp and sp.portrait) or {}
	local row: any = {
		key = key,
		name = (sp and sp.name) or (extra and extra.name),
		color = copy((sp and sp.color) or (extra and extra.color)),
		bg = copy(p.bg or (extra and extra.bg)),
		shape = p.shape,
		extras = copy(p.extras or {}),
		style = sp and sp.style,
		people = if people and people.clothes ~= 0 then pk else nil,
		outfit = copy(OUTFIT[key]),
	}
	if look then
		row.look = copy(look)
		row.rgb = { pal(look.colors[1]), pal(look.colors[2]), pal(look.colors[3]) }
		local t = {}
		for slot, v in look.tints or {} do
			t[slot] = { pal(v[1]), pal(v[2]), pal(v[3]) }
		end
		row.tints = t
		row.skin = copy(Config.Creator.skins[look.skin] or p.skin)
	else
		row.skin = copy(p.skin or { 224, 172, 130 })
	end
	-- the explicit catalog pick (the look's catalog face and hair pieces, else Config.NpcLooks.cast)
	local faceName, hairName, err, beardName = PeopleLooks.catalogPick(Config, key)
	assert(faceName, err)
	row.face = faceByName(faceName)
	row.hair = if hairName then hairByName(hairName) else nil
	-- the catalog beard (gap-villains, 2026-11-19: Config.CatalogLooks.beards, a look's piece or the cast row's)
	row.beard = if beardName then beardByName(beardName) else nil
	return row
end

local portraits = {}
local keys = {}
-- speakers added after the first sheets were packed go last, in this order, so every older portrait keeps its
-- sheet cell (post.py cuts a kept portrait from its old cell): act1-choices (2026-11-19) the Chairman; the
-- missions lane (2026-11-20) the people Act 1's missions talk to; the one-side chains (2026-11-22) their villains'
-- voices and givers (LATE_GIVERS)
local LATE = {
	"chairman",
	"driver",
	"lookout",
	"grocer",
	"fence",
	"producer",
	"stagehand",
	"parent",
	"freed",
	"vane",
	"brass",
}
local LATE_GIVERS = { "Rosa", "Tilly" }
-- round 2 of the one-side chains (2026-11-22), after round 1's givers
local LATE2 = { "superfan", "wrecker", "glitter" }
local LATE2_GIVERS = { "Penny", "Juniper", "Roxy" }
-- Act 2 missions 3 to 6 (2026-11-22): June Crane's recordings
local LATE3 = { "june" }
-- the district chains (2026-11-23): The Curfew Bell's Bellman and his lamplighter
local LATE4 = { "bellman" }
local LATE4_GIVERS = { "Ines" }
local LATE5 = { "harbourmaster" }
local LATE5_GIVERS = { "Marisol" }
local LATE6 = { "architect" }
local LATE6_GIVERS = { "Des" }
local LATE7 = { "primrose" }
local LATE7_GIVERS = { "Milo" }
-- the missions lane's free event, Gale Warning (2026-11-23)
local LATE8 = { "squall" }
local LATE8_GIVERS = { "WeatherDesk" }
local LATE9 = { "beachcomber" }
local LATE9_GIVERS = { "Bree" }
local LATE10 = { "thrapp" }
local LATE10_GIVERS = { "Odessa" }
local LATE11 = { "conductor" }
local LATE11_GIVERS = { "Rico" }
local LATE12 = { "surveyor" }
local LATE12_GIVERS = { "Hollis" }
local LATE13 = { "fathom" }
local LATE13_GIVERS = { "Juno" }
local LATE14 = { "crasher" }
local LATE14_GIVERS = { "Priya" }
local LATE15 = { "fogmaker" }
local LATE15_GIVERS = { "Ludo" }
local LATE16 = { "confectioner" }
local LATE16_GIVERS = { "Fenn" }
local LATE17 = { "static" }
local LATE17_GIVERS = { "Kofi" }
local LATE18 = { "kennelking" }
local LATE18_GIVERS = { "Bea" }
local LATE19 = { "gullking" }
local LATE19_GIVERS = { "Mags" }
local LATE20 = { "saucerman" }
local LATE20_GIVERS = { "Clem" }
local LATE21 = { "fossilqueen" }
local LATE21_GIVERS = { "Rory" }
local LATE22 = { "angler" }
local LATE22_GIVERS = { "Coralie" }
local LATE23 = { "forger" }
local LATE23_GIVERS = { "Odile" }
local LATE24 = { "postmaster" }
local LATE24_GIVERS = { "Hattie" }
local LATE25 = { "firebug" }
local LATE25_GIVERS = { "Dex" }
local LATE26 = { "skybaron" }
local LATE26_GIVERS = { "Suki" }
local LATE27 = { "goldtooth" }
local LATE27_GIVERS = { "Tali" }
local LATE28 = { "oriel" }
local LATE28_GIVERS = { "Hank" }
local LATE29 = { "hollowghost" }
local LATE29_GIVERS = { "Wes" }
local LATE30 = { "facet" }
local LATE30_GIVERS = { "Ozzie" }
local LATE31 = { "barnacle" }
local LATE31_GIVERS = { "Ana" }
local LATE32 = { "critic" }
local LATE32_GIVERS = { "Benji" }
local LATE33 = { "gritt" }
local LATE33_GIVERS = { "Kai" }
local LATE34 = { "buzz" }
local LATE34_GIVERS = { "Abe" }
local LATE35 = { "dazzle" }
local LATE35_GIVERS = { "Theo" }
local LATE36 = { "meteor" }
local LATE36_GIVERS = { "Luna" }
local LATE37 = { "volume" }
local LATE37_GIVERS = { "Jojo" }
local LATE38 = { "dredge" }
local LATE38_GIVERS = { "Isla" }
local LATE39 = { "undertow" }
local LATE39_GIVERS = { "Remy" }
local LATE40 = { "husk" }
local LATE40_GIVERS = { "Peggy" }
local LATE41 = { "confetti" }
local LATE41_GIVERS = { "Ramon" }
local LATE42 = { "marionette" }
local LATE42_GIVERS = { "Otto" }
local LATE43 = { "wade" }
local LATE43_GIVERS = { "Lani" }
local LATE44 = { "frank" }
local LATE44_GIVERS = { "Rocco" }
local LATE45 = { "bram" }
local LATE45_GIVERS = { "Delphine" }
local LATE46 = { "mohair" }
local LATE46_GIVERS = { "Hazel" }
local LATE47 = { "lugnut" }
local LATE47_GIVERS = { "Roxie" }
local LATE48 = { "slush" }
local LATE48_GIVERS = { "Ingrid" }
local LATE49 = { "percival" }
local LATE49_GIVERS = { "Kailani" }
local LATE50 = { "bixby" }
local LATE50_GIVERS = { "Daisy" }
local LATE51 = { "gorman" }
local LATE51_GIVERS = { "Petra" }
local LATE52 = { "sterling" }
local LATE52_GIVERS = { "Lottie" }
local LATE53 = { "mint" }
local LATE53_GIVERS = { "Wendell" }
local LATE54 = { "prim" }
local LATE54_GIVERS = { "Olive" }
local LATE55 = { "gambit" }
local LATE55_GIVERS = { "Greta" }
local late = {}
for _, k in LATE do
	late[k] = true
end
for _, k in LATE2 do
	late[k] = true
end
for _, k in LATE3 do
	late[k] = true
end
for _, k in LATE4 do
	late[k] = true
end
for _, k in LATE5 do
	late[k] = true
end
for _, k in LATE6 do
	late[k] = true
end
for _, k in LATE7 do
	late[k] = true
end
for _, k in LATE8 do
	late[k] = true
end
for _, k in LATE9 do
	late[k] = true
end
for _, k in LATE10 do
	late[k] = true
end
for _, k in LATE11 do
	late[k] = true
end
for _, k in LATE12 do
	late[k] = true
end
for _, k in LATE13 do
	late[k] = true
end
for _, k in LATE14 do
	late[k] = true
end
for _, k in LATE15 do
	late[k] = true
end
for _, k in LATE16 do
	late[k] = true
end
for _, k in LATE17 do
	late[k] = true
end
for _, k in LATE18 do
	late[k] = true
end
for _, k in LATE19 do
	late[k] = true
end
for _, k in LATE20 do
	late[k] = true
end
for _, k in LATE21 do
	late[k] = true
end
for _, k in LATE22 do
	late[k] = true
end
for _, k in LATE23 do
	late[k] = true
end
for _, k in LATE24 do
	late[k] = true
end
for _, k in LATE25 do
	late[k] = true
end
for _, k in LATE26 do
	late[k] = true
end
for _, k in LATE27 do
	late[k] = true
end
for _, k in LATE28 do
	late[k] = true
end
for _, k in LATE29 do
	late[k] = true
end
for _, k in LATE30 do
	late[k] = true
end
for _, k in LATE31 do
	late[k] = true
end
for _, k in LATE32 do
	late[k] = true
end
for _, k in LATE33 do
	late[k] = true
end
for _, k in LATE34 do
	late[k] = true
end
for _, k in LATE35 do
	late[k] = true
end
for _, k in LATE36 do
	late[k] = true
end
for _, k in LATE37 do
	late[k] = true
end
for _, k in LATE38 do
	late[k] = true
end
for _, k in LATE39 do
	late[k] = true
end
for _, k in LATE40 do
	late[k] = true
end
for _, k in LATE41 do
	late[k] = true
end
for _, k in LATE42 do
	late[k] = true
end
for _, k in LATE43 do
	late[k] = true
end
for _, k in LATE44 do
	late[k] = true
end
for _, k in LATE45 do
	late[k] = true
end
for _, k in LATE46 do
	late[k] = true
end
for _, k in LATE47 do
	late[k] = true
end
for _, k in LATE48 do
	late[k] = true
end
for _, k in LATE49 do
	late[k] = true
end
for _, k in LATE50 do
	late[k] = true
end
for _, k in LATE51 do
	late[k] = true
end
for _, k in LATE52 do
	late[k] = true
end
for _, k in LATE53 do
	late[k] = true
end
for _, k in LATE54 do
	late[k] = true
end
for _, k in LATE55 do
	late[k] = true
end
for k in Config.Story.guides.speakers do
	if not late[k] and not SPEAKER_ALIAS[k] then
		table.insert(keys, k)
	end
end
table.sort(keys)
for _, k in keys do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
keys = {}
for _, k in LATE_GIVERS do
	late[k] = true
end
for _, k in LATE2_GIVERS do
	late[k] = true
end
for _, k in LATE4_GIVERS do
	late[k] = true
end
for _, k in LATE5_GIVERS do
	late[k] = true
end
for _, k in LATE6_GIVERS do
	late[k] = true
end
for _, k in LATE7_GIVERS do
	late[k] = true
end
for _, k in LATE8_GIVERS do
	late[k] = true
end
for _, k in LATE9_GIVERS do
	late[k] = true
end
for _, k in LATE10_GIVERS do
	late[k] = true
end
for _, k in LATE11_GIVERS do
	late[k] = true
end
for _, k in LATE12_GIVERS do
	late[k] = true
end
for _, k in LATE13_GIVERS do
	late[k] = true
end
for _, k in LATE14_GIVERS do
	late[k] = true
end
for _, k in LATE15_GIVERS do
	late[k] = true
end
for _, k in LATE16_GIVERS do
	late[k] = true
end
for _, k in LATE17_GIVERS do
	late[k] = true
end
for _, k in LATE18_GIVERS do
	late[k] = true
end
for _, k in LATE19_GIVERS do
	late[k] = true
end
for _, k in LATE20_GIVERS do
	late[k] = true
end
for _, k in LATE21_GIVERS do
	late[k] = true
end
for _, k in LATE22_GIVERS do
	late[k] = true
end
for _, k in LATE23_GIVERS do
	late[k] = true
end
for _, k in LATE24_GIVERS do
	late[k] = true
end
for _, k in LATE25_GIVERS do
	late[k] = true
end
for _, k in LATE26_GIVERS do
	late[k] = true
end
for _, k in LATE27_GIVERS do
	late[k] = true
end
for _, k in LATE28_GIVERS do
	late[k] = true
end
for _, k in LATE29_GIVERS do
	late[k] = true
end
for _, k in LATE30_GIVERS do
	late[k] = true
end
for _, k in LATE31_GIVERS do
	late[k] = true
end
for _, k in LATE32_GIVERS do
	late[k] = true
end
for _, k in LATE33_GIVERS do
	late[k] = true
end
for _, k in LATE34_GIVERS do
	late[k] = true
end
for _, k in LATE35_GIVERS do
	late[k] = true
end
for _, k in LATE36_GIVERS do
	late[k] = true
end
for _, k in LATE37_GIVERS do
	late[k] = true
end
for _, k in LATE38_GIVERS do
	late[k] = true
end
for _, k in LATE39_GIVERS do
	late[k] = true
end
for _, k in LATE40_GIVERS do
	late[k] = true
end
for _, k in LATE41_GIVERS do
	late[k] = true
end
for _, k in LATE42_GIVERS do
	late[k] = true
end
for _, k in LATE43_GIVERS do
	late[k] = true
end
for _, k in LATE44_GIVERS do
	late[k] = true
end
for _, k in LATE45_GIVERS do
	late[k] = true
end
for _, k in LATE46_GIVERS do
	late[k] = true
end
for _, k in LATE47_GIVERS do
	late[k] = true
end
for _, k in LATE48_GIVERS do
	late[k] = true
end
for _, k in LATE49_GIVERS do
	late[k] = true
end
for _, k in LATE50_GIVERS do
	late[k] = true
end
for _, k in LATE51_GIVERS do
	late[k] = true
end
for _, k in LATE52_GIVERS do
	late[k] = true
end
for _, k in LATE53_GIVERS do
	late[k] = true
end
for _, k in LATE54_GIVERS do
	late[k] = true
end
for _, k in LATE55_GIVERS do
	late[k] = true
end
for k in Config.SideQuests.givers do
	if not late[k] then
		table.insert(keys, k)
	end
end
table.sort(keys)
local aliases = {}
for k, v in SPEAKER_ALIAS do
	aliases[k] = v
end
for _, k in keys do
	if ALIAS[k] then
		aliases[k] = ALIAS[k]
	elseif k ~= "SampleGiver" then -- the Dev panel's test giver keeps the drawn portrait
		table.insert(portraits, person(k, Config.SideQuests.givers[k]))
	end
end
for _, m in Config.Mentors.list do
	local c1, c2 = m.colors[1], m.colors[2]
	table.insert(
		portraits,
		person(m.id, nil, {
			name = string.upper(m.name),
			color = c2,
			bg = { math.floor(c1[1] * 0.6), math.floor(c1[2] * 0.6), math.floor(c1[3] * 0.6) },
		})
	)
end

for _, k in LATE do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE2 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE2_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE3 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE4 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE4_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE5 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE5_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE6 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE6_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE7 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE7_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE8 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE8_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE9 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE9_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE10 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE10_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE11 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE11_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE12 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE12_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE13 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE13_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE14 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE14_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE15 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE15_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE16 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE16_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE17 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE17_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE18 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE18_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE19 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE19_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE20 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE20_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE21 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE21_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE22 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE22_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE23 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE23_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE24 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE24_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE25 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE25_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE26 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE26_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE27 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE27_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE28 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE28_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE29 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE29_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE30 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE30_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE31 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE31_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE32 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE32_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE33 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE33_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE34 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE34_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE35 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE35_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE36 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE36_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE37 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE37_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE38 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE38_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE39 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE39_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE40 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE40_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE41 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE41_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE42 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE42_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE43 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE43_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE44 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE44_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE45 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE45_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE46 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE46_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE47 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE47_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE48 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE48_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE49 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE49_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE50 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE50_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE51 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE51_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE52 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE52_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE53 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE53_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE54 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE54_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end
for _, k in LATE55 do
	table.insert(portraits, person(k, Config.Story.guides.speakers[k]))
end
for _, k in LATE55_GIVERS do
	table.insert(portraits, person(k, Config.SideQuests.givers[k]))
end

local panels = {}
local ids = {}
for id in Config.Cinema.comic.pages do
	table.insert(ids, id)
end
table.sort(ids)
for _, id in ids do
	for i, p in Config.Cinema.comic.pages[id].panels do
		table.insert(panels, {
			page = id,
			index = i,
			key = id .. "." .. i,
			scene = p.scene,
			sky = copy(p.sky),
			ground = copy(p.ground),
			caption = p.caption,
			word = p.word,
			-- the panel's shape on a 16:9 screen (width / height)
			aspect = (p.rect[3] * 16) / (p.rect[4] * 9),
		})
	end
end

-- The side quest villains' name cards (gap-villains, 2026-11-19, nate): every name a finale's card shows
-- (SideQuestPlan.card: the chain's villain, or an encore finale's first foe) with the person who wears it, a
-- portrait key above, or a finale that is not a person (its own model, Config.FinaleArt). The Dev sample chain
-- keeps the text card.
local VILLAINS: { [string]: string } = {
	["HEADMASTER HALO"] = "halo",
	["REDLINE"] = "redline",
	["MADAME MASQUE-A-RADE"] = "masque",
	["THE TOYMAKER"] = "toymaker",
	["THE BRAMBLEBEAST"] = "finale:Bramblebeast",
	["THE HARVEST KING"] = "harvest",
	["CAPTAIN BRINE"] = "brine",
	["THE PITBOSS"] = "pitboss",
	["THE TIDEWRIGHT"] = "tidewright",
	["VESPER"] = "vesper",
	["CATCHPOLE"] = "catchpole",
	["SAL SCORCH"] = "scorch",
	["THE CENSOR"] = "censor",
	["DOCTOR HOLLOWAY"] = "holloway",
	["THE VOIDHOUND"] = "finale:Voidhound",
	["MORROW THE MIRAGE"] = "morrow",
	["CLAWBACK"] = "clawback",
	["GALE"] = "gale",
	["THE NIGHT DOCTOR"] = "vane",
	["MARSHAL KANE BRASS"] = "brass",
	["THE SUPERFAN"] = "superfan",
	["THE WRECKER"] = "wrecker",
	["GLITTERBOMB"] = "glitter",
	["THE BELLMAN"] = "bellman",
	["THE HARBOURMASTER"] = "harbourmaster",
	["THE ARCHITECT"] = "architect",
	["THE PRESIDENT"] = "primrose",
	["CAPTAIN SQUALL"] = "squall",
	["THE BEACHCOMBER"] = "beachcomber",
	["THE SEED BARON"] = "thrapp",
	["THE CONDUCTOR"] = "conductor",
	["THE SURVEYOR"] = "surveyor",
	["THE SALVAGE KING"] = "fathom",
	["THE CRASHER"] = "crasher",
	["THE FOGMAKER"] = "fogmaker",
	["THE CONFECTIONER"] = "confectioner",
	["THE STATIC"] = "static",
	["THE KENNEL KING"] = "kennelking",
	["THE GULL KING"] = "gullking",
	["THE SAUCERMAN"] = "saucerman",
	["THE FOSSIL QUEEN"] = "fossilqueen",
	["THE ANGLER"] = "angler",
	["THE FORGER"] = "forger",
	["THE POSTMASTER"] = "postmaster",
	["THE FIREBUG"] = "firebug",
	["THE SKY BARON"] = "skybaron",
	["CAPTAIN GOLDTOOTH"] = "goldtooth",
	["MADAME ORIEL"] = "oriel",
	["THE HOLLOW GHOST"] = "hollowghost",
	["LADY FACET"] = "facet",
	["THE BARNACLE BARON"] = "barnacle",
	["THE CRITIC"] = "critic",
	["SIR SANDFORD GRITT"] = "gritt",
	["BARONESS BUZZ"] = "buzz",
	["DOCTOR DAZZLE"] = "dazzle",
	["MISTER METEOR"] = "meteor",
	["MAXX VOLUME"] = "volume",
	["ADMIRAL DREDGE"] = "dredge",
	["DUKE UNDERTOW"] = "undertow",
	["BARON VON HUSK"] = "husk",
	["COUNT CONFETTI"] = "confetti",
	["MADAME MARIONETTE"] = "marionette",
	["WIPEOUT WADE"] = "wade",
	["FRANCHISE FRANK"] = "frank",
	["BILGEWATER BRAM"] = "bram",
	["MADAME MOHAIR"] = "mohair",
	["LUGNUT LOU"] = "lugnut",
	["SLUSH SULLIVAN"] = "slush",
	["PERCIVAL PEARL-EYE"] = "percival",
	["BRONCO BIXBY"] = "bixby",
	["GRANITE GORMAN"] = "gorman",
	["SILAS STERLING"] = "sterling",
	["MORTIMER MINT"] = "mint",
	["PRUDENCE PRIM"] = "prim",
	["LIONEL GAMBIT"] = "gambit",
}
-- a finale's card colour (its look's own glow: the Bramblebeast's leaves, the Voidhound's violet)
local FINALE_COLOR = { Bramblebeast = { 90, 170, 70 }, Voidhound = { 150, 80, 230 } }
local byKey = {}
for _, r in portraits do
	byKey[r.key] = r
end
local villains, seen = {}, {}
local chainIds = {}
for id in Config.SideQuests.chains do
	table.insert(chainIds, id)
end
table.sort(chainIds, function(a, b)
	return tostring(a) < tostring(b)
end)
local function addVillain(name: string, title: string)
	if seen[name] then
		return
	end
	seen[name] = true
	local who = VILLAINS[name]
	assert(who, "no portrait for the villain card " .. name .. " (art/panels/cast.luau VILLAINS)")
	local fin = string.match(who, "^finale:(.+)$")
	if fin then
		local art = Config.FinaleArt[fin]
		assert(art, "no Config.FinaleArt " .. fin)
		table.insert(villains, {
			name = name,
			title = title,
			finale = fin,
			art = copy(art),
			color = copy(FINALE_COLOR[fin] or art.tint),
		})
	else
		local row = byKey[who]
		assert(row, "no portrait row " .. who)
		table.insert(villains, { name = name, title = title, key = who, color = copy(row.color) })
	end
end
for _, id in chainIds do
	local chain = Config.SideQuests.chains[id]
	if type(chain.villain) == "table" and not chain.dev then
		for _, step in chain.steps or {} do
			for _, side in { "hero", "villain" } do
				local g = step[side]
				if type(g) == "table" and g.kind == "finale" and g.encore and type(g.card) == "table" then
					addVillain(g.card.name, g.card.title)
				end
			end
		end
		addVillain(chain.villain.name, chain.villain.title)
	end
end
-- villains added after the first sheets were packed go last, in this order, so every older card keeps its sheet
-- cell (villains.py cuts a kept card from its old cell): the one-side chains (2026-11-22)
local LATE_VILLAINS = {
	"THE NIGHT DOCTOR",
	"MARSHAL KANE BRASS",
	"THE SUPERFAN",
	"THE WRECKER",
	"GLITTERBOMB",
	"THE BELLMAN",
	"THE HARBOURMASTER",
	"THE ARCHITECT",
	"THE PRESIDENT",
	"CAPTAIN SQUALL",
	"THE BEACHCOMBER",
	"THE SEED BARON",
	"THE CONDUCTOR",
	"THE SURVEYOR",
	"THE SALVAGE KING",
	"THE CRASHER",
	"THE FOGMAKER",
	"THE CONFECTIONER",
	"THE STATIC",
	"THE KENNEL KING",
	"THE GULL KING",
	"THE SAUCERMAN",
	"THE FOSSIL QUEEN",
	"THE ANGLER",
	"THE FORGER",
	"THE POSTMASTER",
	"THE FIREBUG",
	"THE SKY BARON",
	"CAPTAIN GOLDTOOTH",
	"MADAME ORIEL",
	"THE HOLLOW GHOST",
	"LADY FACET",
	"THE BARNACLE BARON",
	"THE CRITIC",
	"SIR SANDFORD GRITT",
	"BARONESS BUZZ",
	"DOCTOR DAZZLE",
	"MISTER METEOR",
	"MAXX VOLUME",
	"ADMIRAL DREDGE",
	"DUKE UNDERTOW",
	"BARON VON HUSK",
	"COUNT CONFETTI",
	"MADAME MARIONETTE",
	"WIPEOUT WADE",
	"FRANCHISE FRANK",
	"BILGEWATER BRAM",
	"MADAME MOHAIR",
	"LUGNUT LOU",
	"SLUSH SULLIVAN",
	"PERCIVAL PEARL-EYE",
	"BRONCO BIXBY",
	"GRANITE GORMAN",
	"SILAS STERLING",
	"MORTIMER MINT",
	"PRUDENCE PRIM",
	"LIONEL GAMBIT",
}
local lateRank = {}
for i, n in LATE_VILLAINS do
	lateRank[n] = i
end
table.sort(villains, function(a, b)
	local ra, rb = lateRank[a.name] or 0, lateRank[b.name] or 0
	if ra ~= rb then
		return ra < rb
	end
	return a.name < b.name
end)

fs.writeDir("art/export/panels")
fs.writeFile(
	"art/export/panels/cast.json",
	serde.encode(
		"json",
		{ portraits = portraits, aliases = aliases, panels = panels, villains = villains },
		true
	)
)
print(
	#portraits
		.. " portraits, "
		.. #panels
		.. " panels, "
		.. #villains
		.. " villain cards -> art/export/panels/cast.json"
)
