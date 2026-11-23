--!strict
-- Hangouts: enterable places round the city (Everything Left 737, nate 2026-11-20 22:06Z: "the area around the
-- enterable building should be a hub too. Maybe we add more enterable areas around the map"; his Mix pick: a
-- diner, a Syndicate bar in the Docks, a Vigil rec room in Uptown, Crane Tower's lobby. The hub round the Hero
-- Hall is Config.Hall.plaza.)
-- A hangout is a door on a real city building and a room behind it. The rooms stand in a sealed row high over
-- the map (like the HQ cells), so a door works whatever happens to the building: walk to the door, press B (tap
-- on a phone) and you are inside; the room's own door takes you back out onto the street. Inside: seats, a host
-- who waves and talks (Shared.NpcAnim's people clips), a jukebox everyone in the room shares, and the room's
-- terminals (the weekly boards, squads, the Contract Board). No PvP, no weather, no robots indoors.
-- side: who may come in ("hero", "villain" or nil for everyone): the rec room is the Vigil's, the bar the
-- Syndicate's (nate: heroes and villains get different places), the diner and the lobby are for everyone.
-- Doors: `district` + `near` + `height` + `away` pick a building like a side quest site does (Shared.HangoutLayout,
-- the same distances as Config.SideQuests.sites, and `away.site` from every side quest site and earlier
-- hangout); `fixed` stands the door on a fixed spot instead (Crane Tower: Config.MapSites tower, its -z face).
-- Every length is in studs. PLACEHOLDER ART: the rooms and their furniture are plain parts in each room's
-- palette until a Blender pass (Tasks.md); the city kit's props (benches, planters, barrels, crates, the vending
-- machine, lanterns, the wall clock) draw as their Blender meshes on each device (Controllers.CityProps).
return {
	on = true,
	-- the row of rooms: room i's floor centre at (firstX + (i - 1) * gap, y, z); above every pocket (y 3,000) and
	-- under the HQ cells (4,500), away from both in x and z
	row = { firstX = -1800, gap = 220, y = 3700, z = -2600 },
	wall = 1.2, -- wall, floor and ceiling thickness
	range = 7, -- how near a prompt shows
	doorRange = 9, -- how near the street door's prompt shows (it stands on the pavement)
	exitStep = 7, -- studs in front of a door you arrive at
	cooldown = 1.5, -- seconds between two uses of any door by one hero
	-- the jukebox: one shared pick per room, from these loops (Config.Audio.music), `gap` seconds between changes
	jukebox = {
		gap = 8,
		tracks = {
			{ "hq", "Easy Evening" },
			{ "patrolDay", "City Morning" },
			{ "patrolNight", "Night Shift" },
			{ "ceremony", "Big Night" },
		},
	},
	-- the order the rooms stand in the row (never reorder: a room's place in the row is its index)
	order = { "diner", "bar", "rec", "lobby" },
	rooms = {
		diner = {
			name = "STARLITE DINER",
			blurb = "Booths, shakes and the jukebox",
			district = "Downtown",
			near = { -230, 260 }, -- studs from the Beacon Tower, south of the plaza
			height = { 30, 160 },
			away = { plaza = 200, row = 120, door = 150, open = 60, site = 140 },
			size = { 60, 15, 42 }, -- x, height, z
			palette = {
				floor = { 238, 238, 232 },
				floor2 = { 30, 30, 36 }, -- the checker
				wall = { 120, 205, 200 },
				trim = { 230, 60, 70 },
				ceiling = { 250, 248, 240 },
				light = { 255, 236, 200 },
				sign = { 255, 90, 110 },
			},
			host = {
				name = "Dot",
				role = "Owner",
				cast = "dot",
				shirt = { 235, 70, 80 },
				pants = { 40, 50, 80 },
			},
			terminals = { "boards" },
		},
		bar = {
			name = "THE RUSTY HOOK",
			blurb = "The Syndicate's back room",
			side = "villain",
			district = "Docks",
			near = { 0, 0 }, -- studs from the district's middle
			height = { 12, 120 },
			away = { pad = 70, door = 120, site = 110 }, -- 110: the Docks warehouses stand 112 apart (2026-11-23)
			size = { 54, 17, 42 },
			palette = {
				floor = { 92, 62, 44 },
				floor2 = { 78, 52, 38 },
				wall = { 64, 46, 40 },
				trim = { 170, 40, 40 },
				ceiling = { 40, 32, 30 },
				light = { 255, 150, 90 },
				sign = { 230, 60, 50 },
			},
			host = {
				name = "Rook",
				role = "Bartender",
				cast = "rook",
				shirt = { 40, 40, 44 },
				pants = { 30, 30, 34 },
			},
			terminals = { "contracts", "squads", "boards" },
		},
		rec = {
			name = "VIGIL REC ROOM",
			blurb = "The Vigil's off-duty lounge",
			side = "hero",
			district = "Uptown",
			near = { 140, 120 }, -- studs from Uptown's landmark tower
			height = { 30, 200 },
			away = { landmark = 120, site = 140 },
			size = { 56, 15, 44 },
			palette = {
				floor = { 70, 90, 130 },
				floor2 = { 60, 78, 116 },
				wall = { 225, 232, 240 },
				trim = { 50, 120, 230 },
				ceiling = { 240, 244, 250 },
				light = { 220, 235, 255 },
				sign = { 80, 170, 255 },
			},
			host = {
				name = "Coach Bea",
				role = "Vigil coach",
				cast = "bea",
				shirt = { 50, 110, 220 },
				pants = { 40, 40, 50 },
			},
			terminals = { "contracts", "squads", "boards" },
		},
		lobby = {
			name = "CRANE TOWER",
			blurb = "Crane Industries' lobby",
			fixed = { x = 450, z = 74, fx = 0, fz = -1 }, -- the tower's -z face (Config.MapSites.sites.tower, 40 x 40)
			size = { 66, 24, 46 },
			palette = {
				floor = { 228, 226, 222 },
				floor2 = { 205, 200, 194 },
				wall = { 238, 236, 232 },
				trim = { 210, 170, 70 },
				ceiling = { 250, 250, 250 },
				light = { 255, 246, 225 },
				sign = { 220, 180, 80 },
			},
			host = {
				name = "Ms. Vale",
				role = "Reception",
				cast = "vale",
				shirt = { 46, 50, 70 },
				pants = { 46, 50, 70 },
			},
			terminals = { "boards" },
			-- the lobby's three exhibits (fixed words, no free text)
			exhibits = { "THE SPARK EVENT", "CRANE INDUSTRIES", "THE FIRST HEROES" },
		},
	},
	-- the terminals' prompt words and the device panel each opens (Terminal: HallService's names, so the
	-- device's panels open as they do in the Hero Hall; the Contract Board opens on the server)
	terminals = {
		boards = { action = "Weekly Boards", terminal = "hallBoards" },
		squads = { action = "Squads", terminal = "hallSquads" },
		contracts = { action = "Contract Board" },
	},
}
