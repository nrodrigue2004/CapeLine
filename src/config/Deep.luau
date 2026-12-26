-- Underwater (nate 2026-11-16: "no underwater comes now"): the bay and the sea become play space at launch.
-- The water is Roblox Terrain water (real swimming and buoyancy); everything else is built in code like the
-- rest of the city (Shared.DeepLayout). Heroes are supers: no air meter, no drowning. (tune)
-- Areas:
--   The Sunken Line  a flooded subway under the Docks, reached from the harbour basin's floor
--   Coral Shelf      the shallow sea off the south beach: reef, shipwrecks, sunken cargo caches
--   The Trench       the deep sea past the shelf: a sunken factory (the Act 2 mission pocket) and the
--                    Leviathan Engine's arena
-- Coordinates: the map runs -4,200 to 4,200 (the south sea moved out by 1,800 with the 3x map, 2026-12-25) (City.mapSize); the water surface is World.coast.waterY.
return {
	-- the swimmable ring of sea all around the coast, sloping from `shore` deep at the beach to `outer`
	fillChunk = 512, -- the largest Terrain FillBlock side; bigger fills are split (DeepLayout.chunks)
	ring = { width = 600, bands = 4, shore = 10, outer = 42, wall = 8 },
	basin = { floor = -36, wall = 4 }, -- the harbour basin (City.docks.basin) dug down to this floor
	-- the Sunken Line: a tunnel west from the basin's west wall to a flooded station
	sunkenLine = {
		fromX = 440, -- the basin's west wall
		toX = 120,
		z = 676,
		width = 24,
		floor = -36,
		height = 18,
		wall = 3,
		cars = { 230, 300, 370 }, -- train car centres along x
		car = { width = 11, height = 11, length = 54 },
		station = { minX = 120, maxX = 205, width = 64, platform = 6 },
	},
	shelf = {
		minX = -1400,
		maxX = 1400, -- the south ring (z from the map edge to the ring's outer edge)
		seed = 20261118,
		reefs = 42,
		wrecks = 3,
	},
	trench = {
		minX = -450,
		maxX = 450,
		minZ = 4800,
		maxZ = 5400,
		floor = -240,
		deepBelow = -160, -- below this y the Trench's depths run at zoneFloor.trenchDeep
		wall = 12,
		factory = { x = 0, z = 5230, sx = 180, sy = 70, sz = 110, chimneys = 4 },
		arena = { x = 0, z = 5060, radius = 240 }, -- where the Leviathan Engine surfaces
	},
	-- sunken cargo caches on the shelf and in the trench: swim close to open one (once per hero per cooldown)
	caches = {
		count = 10,
		reach = 9,
		cooldown = 900,
		seed = 77, -- pay: Economy.earn.deepCache; gear: Loot.sources.deepCache
		markRange = 250, -- the client shows cache markers this close
		-- (polish pass 44) a cache pays at most this many levels over the hero (DeepLayout.cacheLevel): a cache is no
		-- fight, and a level 1 hero who swam to the Trench took level 35 pay (280 Credits a cache, a level 1 incident
		-- 22). Its gear roll already follows the hero's level (GearMath.dropLevel). NATE TO TUNE
		over = 6,
	},
	-- commuters trapped in air pockets in the Sunken Line: swim one out to the quay
	rescues = {
		reach = 8,
		respawn = 240,
		crowd = 4, -- (polish pass 21) the wait splits between up to this many heroes in the Line (DeepLayout.rescueBack)
		-- swim the commuter here (pay: Economy.earn.deepRescue). (polish pass 19) `surface`: a hero this many studs under
		-- the waterline counts as at the surface (a swimmer's root bobs 2 to 3.5 under it; it was 2, so treading water
		-- at the quay's edge paid only on a bob)
		quay = { x = 470, z = 545, reach = 18, surface = 4 },
	},
	-- (polish pass 19) a hero `below` studs under their area's floor (deeper than any crater digs: 16 at most) is stuck
	-- in the seabed's Terrain and is set back on the floor, `up` studs over it (SafehouseService's fall pass)
	stuck = { below = 30, up = 6 },
	-- zone level floors underwater (ZoneLevel: rewards follow the area, not the hero)
	-- (trenchDeep: the Trench below trench.deepBelow, added with the level cap at 50 on 2026-11-17)
	zoneFloor = { basin = 3, bay = 6, line = 6, shelf = 12, sea = 10, trench = 25, trenchDeep = 35 },
	-- underwater robots spawn only around heroes who are underwater (EnemySim.populate); weights
	mix = { Diver = 5, Anchor = 2, TorpedoSentry = 1.5 },
	-- (polish pass 44) the open Deep's sea robots: M6 turned the ambient spawner (EnemyService.populate) off when
	-- incidents took over the streets, and nothing else ever spawned in the open water, so outside the side quests'
	-- chains the Deep had no robots at all (caches and commuters never contested). EnemyService keeps `count` sea robots
	-- from `mix` within `radius` of every hero under the water (not in a story scene, a private run, a pocket or a live
	-- world boss's arena), each `minDistance` or more off, one every `respawn` / count s, at the area's zone level
	-- (DeepLayout.zoneLevel). on = false turns it off. NATE TO TUNE
	ambient = { on = true, count = 3, radius = 150, minDistance = 70, respawn = 12, bossPad = 60 },
	-- element reactions in water (a hero casting while underwater)
	reactions = {
		stormJump = 1.5, -- Storm chains jump 50% farther
		fireBlind = 1.5, -- Fire turns to steam bursts that blind (seconds) and push
		fireKnock = 8,
		frostPlatform = { size = 16, life = 8 }, -- Frost freezes a floating ice platform at the surface
		earthHide = 2, -- Earth stirs a silt cloud: robots lose the hero this long
		-- (polish pass 44) at most one silt cloud every this many seconds (DeepLayout.siltReady): every skill stirred one,
		-- so robots lost an Earth hero under the water 61-70% of a fight at levels 15-40 (25% now). NATE TO TUNE
		earthEvery = 8,
		tideDamage = 1.25, -- Tide: every ability is stronger and faster
		tideCooldown = 0.8,
	},
	-- the underwater look (DeepClient): tint, fog and bubbles when the camera is below the surface
	look = {
		tint = { 70, 150, 200 },
		deepTint = { 20, 60, 110 }, -- at the trench floor
		-- Atmosphere density just under the surface and at the trench floor (the sky has one). (polish pass 19) was 0.62
		-- to 0.85: at the trench floor the caches and sea robots were lost in the murk on a phone's small screen
		haze = { 0.55, 0.72 },
		-- (polish pass 19) the ColorCorrection's darkening just under the surface and at the trench floor (was 0.05 to
		-- 0.30, on top of the haze: the Trench read near black)
		dim = { 0.04, 0.18 },
		surfaceGive = 0.6, -- (polish pass 19) the camera leaves the underwater look only this far over the surface
		renameAfter = 30, -- (polish pass 19) seconds out of the water before the same area's name shows again
		fogStart = 10, -- Lighting fog, only for a place with no Atmosphere
		fogEnd = 160,
		bubbles = 0.08, -- seconds between bubbles from a moving hero (high)
		-- (polish pass 19) by preset (a part and a tween each: 12 a second on every phone before), and at most `bubbleCap`
		-- rising at once
		bubbleEvery = { low = 0.3, medium = 0.14, high = 0.08 },
		bubbleCap = 14,
		-- (polish pass 32, perf) a waiting commuter bobs in its air pocket only this close to the camera (every device
		-- moved every R15 commuter every frame, from anywhere on the map); far off it stands still where it is
		bobRange = 400,
	},
	-- the deep art pass (2026-11-19; art/blender/deep.py, Config.DeepArt, Shared.DeepArtKit): the looks are drawn
	-- by CityBuilder once imported (Art.Deep); these are the device's own touches (DeepClient), by preset
	art = {
		-- kelp sways about its foot near the camera: at most `max` strands within `near` studs (low: none)
		kelp = {
			angle = 6, -- degrees of lean
			speed = 0.9, -- radians a second
			refresh = 0.5, -- seconds between picks of the nearest strands
			low = { near = 0, max = 0 },
			medium = { near = 140, max = 30 },
			high = { near = 240, max = 82 },
		},
		-- caustic light shimmering on the floor round the camera in the lit water (not the Sunken Line), fading out
		-- by maxDepth under the surface: a plane of `size` studs (0: off) with two scrolling caustic Textures
		caustics = {
			image = 95631515057833, -- art/fx/deep.py's caustics.png (uploaded as an Image, 2026-11-19)
			low = 0,
			medium = 100,
			high = 160,
			tile = 22, -- studs a caustic tile covers
			speed = 1.1, -- studs a second the two layers drift
			maxDepth = 90,
			alpha = 0.45, -- the layers' transparency just under the surface (fading to 1 at maxDepth)
		},
		marker = 125894691049575, -- the drawn comic cache marker (art/fx/deep.py's cache_marker.png, uploaded as an Image)
		bubble = 7, -- the commuters' air bubble (studs across; Art.Deep's AirBubble)
	},
}
