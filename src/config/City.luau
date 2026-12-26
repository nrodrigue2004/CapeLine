-- World layout (spec: World, city generator and destruction budgets > Map layout). World origin is the map
-- centre, so the 4,800 stud map runs -2,400 to 2,400 and the Brightharbor hub -800 to 800 on both axes.
-- M1 builds only the Downtown greybox; M4 adds the other districts and the seeded outskirts. (tune)

-- Downtown's size (nate 2026-11-17: "make downtown bigger"; nate picked about 1.5x, ~860 x 860). The core is
-- the first 700 x 700 Downtown, built from the same draws as always; `grow` adds whole blocks (110 + a 30
-- street = 140 studs) on each side. 2026-11-17: 1 north and 1 west made 840 x 840 (GROW1, kept as the first
-- ring: its blocks keep their draws and their order). 2026-11-19 (nate's playtest: "Downtown and Uptown should
-- be larger", skyscraper fights are the fun): about 1.5x again, 2 more blocks: 1 more column west and 2 rows
-- south, so 980 x 1,120 (1.56x of 840 x 840; 2.24x the first 700 x 700). East runs into the Docks, north into
-- North Park and Uptown, and a third column west would cut the column 12 highway, so south it is (South Park's
-- safehouse moved 100 studs south, out of the way). The new blocks are tower country (`towers` below).
local DOWNTOWN_BLOCK, DOWNTOWN_STREET = 110, 30
local PITCH = DOWNTOWN_BLOCK + DOWNTOWN_STREET
local CORE = { minX = -750, maxX = -50, minZ = -350, maxZ = 350 }
local GROW1 = { north = 1, south = 0, west = 1, east = 0 } -- the 2026-11-17 ring (840 x 840)
local GROW = { north = 1, south = 2, west = 2, east = 0 }
-- Uptown (PLACEHOLDER NAME; the lore thread decides what it is): the second Downtown-style district, out of
-- the hub just north of it, between North Park and Northgate. 2026-11-17: a square of 600 studs centred on
-- (-400, -1,100); 2026-11-19: grown by a block column west and a block row north (the east edge stays clear of
-- the Northgate safehouse and the south edge on the hub's), so 750 x 750 (1.56x). `grow` counts those blocks.
local UPTOWN = { minX = -850, maxX = -100, minZ = -1850, maxZ = -1100, grow = { west = 1, north = 1 } }

return {
	-- (2026-12-25, nate: "Let's do 3x our map") 4,800 x 4,800 studs = 23.0 million until now; 8,400 x 8,400 = 70.6
	-- million, 3.06 times the area. The first hub keeps its coordinates in the middle; the new districts stand round it
	-- (`grown` below) and the coast moved out to 4,200.
	mapSize = 8400,
	tile = 100,
	hub = { min = -800, max = 800 },
	ground = { y = 0, thickness = 4 },
	districts = {
		Downtown = { -- the core grown by whole blocks: 980 x 1,120 with GROW above, towers and rooftops
			minX = CORE.minX - GROW.west * PITCH,
			maxX = CORE.maxX + GROW.east * PITCH,
			minZ = CORE.minZ - GROW.north * PITCH,
			maxZ = CORE.maxZ + GROW.south * PITCH,
		},
		Docks = { minX = 0, maxX = 800, minZ = 300, maxZ = 800 }, -- 800 x 500 (M4)
		OldTown = { minX = 100, maxX = 700, minZ = -700, maxZ = -100 }, -- 600 x 600 (M4)
		-- (the park, 2026-11-20: Config.Park.bounds, between Downtown and Uptown, is not a district: its tiles are kept
		-- clear through `park` below, and it stays out of every district rule: zones, events, swing, sounds)
		Uptown = { -- 750 x 750 (600 x 600 until 2026-11-19), the second business district, in the first suburb rings
			minX = UPTOWN.minX,
			maxX = UPTOWN.maxX,
			minZ = UPTOWN.minZ,
			maxZ = UPTOWN.maxZ,
		},
		-- (2026-12-25) the 3x map's districts, each laid out by its own module (Shared.GrownDistricts, `grown` below) and
		-- built with the outskirts, tile by tile. `grown`: which one. Bounds sit on the 100-stud tile grid.
		-- Midtown: the glass canyon west of the park and Uptown, supertalls to fly and swing through
		Midtown = { minX = -2400, maxX = -1100, minZ = -1900, maxZ = -600, grown = true },
		-- the Old Quarter: Old Town's cramped lanes, courtyards and roofs, grown north and east of Clock Square's blocks
		OldQuarter = { minX = 100, maxX = 1300, minZ = -1300, maxZ = -700, grown = true },
		-- the Harbor: the Docks grown into a working port on a bay that opens to the sea in the east
		Harbor = { minX = 800, maxX = 2600, minZ = 300, maxZ = 1500, grown = true },
		-- the Ironworks: furnaces, stacks, conveyors and tank farms
		Ironworks = { minX = -2200, maxX = -600, minZ = 1000, maxZ = 2200, grown = true },
		-- Crestline: the rich hillside, terraces and mansions over the city
		Crestline = { minX = 1900, maxX = 3500, minZ = -2800, maxZ = -1300, grown = true },
		-- the Boardwalk: the beach, its hotels and the pier out over the sea
		Boardwalk = { minX = -1300, maxX = 1300, minZ = 3300, maxZ = 4200, grown = true },
	},
	-- the order the grown districts are laid out in (building ids follow it, so only ever add at the end)
	grown = { "Midtown", "OldQuarter", "Harbor", "Ironworks", "Crestline", "Boardwalk" },
	-- the Bay: the Harbor's water and its channel to the eastern sea, dug and filled like the Docks' basin
	-- (Shared.DeepLayout). x, z rectangles; floor under the water's surface
	bay = {
		floor = -44,
		rects = {
			{ minX = 1000, maxX = 2600, minZ = 800, maxZ = 1400 },
			{ minX = 2600, maxX = 4200, minZ = 900, maxZ = 1300 },
		},
	},
	-- the city park between Downtown and Uptown (2026-11-20; Config.Park, Shared.ParkLayout): its whole rectangle, so
	-- WorldGen leaves its tiles empty like a district's. Must equal Config.Park.bounds (tests "Park").
	park = { minX = -1030, maxX = -50, minZ = -1100, maxZ = -490 },
	-- Downtown greybox grid: blocks of buildings split by streets
	downtown = {
		block = DOWNTOWN_BLOCK,
		street = DOWNTOWN_STREET, -- road width between blocks
		sidewalk = 5,
		lotsPerSide = 2, -- each block holds 2 x 2 lots
		lotGap = 6,
		-- towers are real skyscrapers (nate 2026-11-17: "We need taller buildings, skyscrapers"); each gets a
		-- silhouette from Config.City.skyline (setbacks, a spire, a lit crown, a mast or a flat roof)
		height = { min = 40, max = 190, towerChance = 0.18, towerMin = 400, towerMax = 600 },
		rooftop = { ledgeChance = 0.5, waterTowerChance = 0.25, antennaChance = 0.3 },
		plaza = { size = 140 }, -- the open square around the Beacon Tower, where new heroes land
		beacon = { height = 640, width = 46 }, -- the Beacon Tower: Crane's Hero Hall (lore Q1), the Downtown landmark, the tallest there
		seed = 20261116, -- fixed: the hub is handcrafted in the spec, so it never changes with the weekly seed
		core = CORE, -- the first 700 x 700: its blocks keep their draws, so its buildings never move
		grow = GROW,
		grow1 = GROW1, -- the first ring's blocks are built (and numbered) before the 2026-11-19 ones
		-- the 2026-11-19 blocks (outside grow1) are where the skyline is: more of their lots draw a tower (the same
		-- draw, a higher chance, so nothing in the older blocks changes)
		towers = { chance = 0.4 },
		-- open squares in the new blocks, kept for the lore thread's side quest chains (a fake hero academy and
		-- one more): paved, lamps and benches round the edge, nothing built. Block (x, z) counts like the
		-- safehouse lots: the core is 1..5 on both axes, the north row and the west column 0.
		open = {
			{ id = "OpenNorth", block = { 2, 0 } },
			{ id = "OpenWest", block = { 0, 4 } },
		},
		-- the rooftop row (nate 2026-11-17: a longer prologue chase): purpose-built roofs one short Leap apart
		-- on the first lot strip (lots lz = strip) of the two core blocks east of the plaza, for the Ceremony
		-- prologue's chase (Shared.OpeningPlan) and anyone running roofs. The strip's lots still take their
		-- draws, so nothing else moves; the other strip keeps its seeded buildings. `at`: each block's roofs
		-- along x from its middle (38 apart in a block, 64 across the street); `roofs` in running order: body
		-- height, width along the row, depth, colour and the rooftop dressing (solid where you land, walk-through
		-- where it is decoration). Rises stay inside a Leap's climb (Config.Story.opening.roofs.climb).
		row = {
			blocks = { { 4, 3 }, { 5, 3 } },
			strip = 1,
			at = { -38, 0, 38 },
			roofs = {
				{ h = 24, w = 20, d = 36, color = "brick", dress = { "ac", "hatch" } },
				{ h = 32, w = 22, d = 38, color = "sand", dress = { "tank" } },
				{ h = 40, w = 20, d = 40, color = "slate", dress = { "billboard" } },
				{ h = 36, w = 22, d = 36, color = "concrete", dress = { "skylights", "ac" } },
				{ h = 44, w = 18, d = 38, color = "brick", dress = { "laundry" } },
				{ h = 40, w = 24, d = 40, color = "steel", dress = { "tank", "hatch" } },
			},
		},
	},
	-- Uptown (PLACEHOLDER NAME): the second Downtown-style district, its own grid, heights and palette (muted
	-- terracotta, slate teal, champagne stone and steel fronts since shapes-2, over warm terrazzo, flower tubs and bushes instead of trees), so it
	-- does not read as a copy of Downtown. Built like Downtown's grown blocks (CityLayout.uptown).
	uptown = {
		seed = 20261121,
		block = 120,
		street = 30,
		sidewalk = 5,
		lotsPerSide = 2,
		lotGap = 6,
		height = { min = 48, max = 170, towerChance = 0.24, towerMin = 380, towerMax = 560 },
		rooftop = { ledgeChance = 0.4, gardenChance = 0.35, antennaChance = 0.25 },
		colors = { "upCoral", "upTeal", "upAmber", "upViolet", "upCream", "upSky" },
		-- blocks count from the 2026-11-17 square's north-west block (1, 1) to (4, 4); the 2026-11-19 column west
		-- and row north are 0 (each block keeps its own seeded stream, so no older building moves)
		grow = UPTOWN.grow,
		towers = { chance = 0.42 }, -- the new blocks' tower chance (tower country, like Downtown's new blocks)
		park = { 3, 2 }, -- one block is a green with a fountain (block x, z as above)
		-- the landmark skyscraper (PLACEHOLDER NAME), the city's tallest: a square shaft, two setbacks, a lit
		-- lantern and a spire to `height`, alone on its block with a plaza round it
		landmark = { block = { 2, 3 }, size = 64, height = 820 },
		fountain = { radius = 14, height = 2.4, jet = 10 },
	},
	-- The city kit (overhaul plan step 3: the first Downtown block; step 5: the whole city). Building fronts,
	-- paving, roads and roofs are tiling MaterialVariants in MaterialService named "Kit" .. name
	-- (art/city/materials.py, uploaded by nate); until one is in, the parts that use it keep their plain look
	-- (and their window bands). Street props are ReplicatedStorage.Art.Street meshes (art/blender/street.py),
	-- built by each device near its camera (CityProps, Config.Presets props budget); none until imported.
	-- Dressing never changes a layout's random draws: picks use Rng.hash(seed, position) and the props and
	-- kerbs are added after (tests "City kit").
	kit = {
		seed = 20261120, -- the hash seed for the dressing's picks (fronts, tints, which props a side gets)
		previewBlock = { 1, 0 }, -- art/city/block.luau's block (east of the plaza, in view where new heroes land)
		-- a building's palette colour -> its front choices (one picked per building by hash, so streets don't
		-- repeat); every front is a 12-stud storey a tile
		fronts = {
			Downtown = {
				brick = { "Brick", "Brick", "Deco" },
				concrete = { "Office", "Panel" },
				slate = { "Office", "Deco" },
				sand = { "Stone", "Deco" },
				steel = { "Curtain", "Panel" },
				glass = { "Curtain" },
				tower = { "Curtain", "Curtain", "Deco", "Panel" }, -- buildings over 200 studs
			},
			Docks = { steel = { "Warehouse" }, brick = { "DockBrick" }, foundry = { "Warehouse" } },
			-- Uptown: ribbon windows and prism glass tinted in the district's sunset colours, white panels
			-- shapes-2 (2026-11-19, nate: "uptown buildings look weird with crazy colors and textures"): an upscale
			-- business district, not a candy box: mostly neutral glass curtain walls and stone, ribbon windows in
			-- muted tints; the diamond Prism glass read as a chain-link fence over a whole tower, so Uptown no longer uses it
			Uptown = {
				upCoral = { "Ribbon", "Deco", "Panel" },
				upTeal = { "Curtain", "Ribbon" },
				upAmber = { "Deco", "Ribbon" },
				upViolet = { "Curtain", "Ribbon" },
				upCream = { "Panel", "Deco" },
				upSky = { "Curtain", "Panel" },
				tower = { "Curtain", "Curtain", "Ribbon" },
			},
			OldTown = {
				brick = { "OldBrick" },
				sand = { "Stone", "Timber" },
				white = { "Plaster", "Timber", "Plaster" },
				concrete = { "Plaster" },
			},
			-- the outskirts and the hub filler, by lot kind and body colour
			house = {
				white = { "Siding" },
				sand = { "Siding" },
				brick = { "Brick" },
				concrete = { "Siding", "Plaster" },
			},
			shop = {
				white = { "Plaster" },
				sand = { "Plaster", "Stone" },
				brick = { "Brick" },
				concrete = { "Office" },
			},
			apt = {
				white = { "Plaster", "Panel" },
				sand = { "Stone" },
				brick = { "Brick" },
				concrete = { "Office" },
			},
			barn = { roofRed = { "Siding" } },
		},
		-- tinted fronts: the texture is drawn light and the part keeps a colour (palette keys, picked by hash);
		-- false keeps the part's own colour (containers, roofs, the Foundry)
		tinted = {
			Warehouse = { "whTeal", "whRust", "whBlue", "whGreen" },
			Plaster = { "plYellow", "plPeach", "plMint", "plSky", "plRose", "plCream" },
			Timber = { "plCream", "plYellow", "plRose" },
			Siding = { "sdBlue", "sdYellow", "sdMint", "sdCream", "sdRose", "sdWhite" },
			Ribbon = { "upCoral", "upTeal", "upAmber", "upViolet", "upMint" }, -- (muted since shapes-2)
			Prism = { "upTeal", "upSky" },
			Container = false,
			RoofTile = false,
			-- the pockets' kit (2026-11-19, art/city/pocket_materials.py; Config.PocketKit): drawn light, the part's colour shows
			Planks = false,
			Tile = false,
			CaveRock = false,
			Concrete = false,
			SteelPlate = false,
			Block = false,
			Sand = false,
			Ashlar = false,
			Brickwork = false,
		},
		-- pt-ui (2026-11-19): the kit texture for a building body or tower tier the layouts leave plain
		-- (Shared.CityKit.fill): by palette colour, round shapes (cylinders, balls) in plain concrete
		fill = {
			kinds = { building = true, tier = true },
			byColor = {
				slate = "Office", -- the safehouse shelters
				steel = "SteelPlate", -- tower masts and spires
				white = "Siding", -- pier huts (tinted clapboard)
				containerA = "Container",
				containerB = "Container",
				containerC = "Container", -- coast shacks
				containerD = "Container",
				brick = "Brick",
				concrete = "Office",
				sand = "Stone",
				glass = "Curtain",
			},
			round = "Concrete", -- lighthouses, the windmill
			default = "Concrete",
		},
		wreck = "Concrete", -- a broken kit building's pillars, slabs and rubble (Fx.BuildingFx)
		beaconFront = "Panel", -- the plaza's Beacon Tower (the Vigil's HQ)
		barnTint = "sdBarn", -- barns are red clapboard
		roofTints = { roofRed = "tileRed", roofBlue = "tileBlue", roof = "tileSlate" }, -- RoofTile on pitched roofs
		studsPerTile = {
			Brick = 12,
			Office = 12,
			Curtain = 12,
			Stone = 12,
			Paving = 8,
			Asphalt = 16,
			Deco = 12,
			Panel = 12,
			Warehouse = 12,
			DockBrick = 12,
			Quay = 12,
			Container = 8,
			OldBrick = 12,
			Plaster = 12,
			Timber = 12,
			Cobble = 8,
			Flagstone = 8,
			Siding = 12,
			RoofTile = 6,
			Ribbon = 12,
			Prism = 12,
			Terrazzo = 8,
			Planks = 8,
			Tile = 8,
			CaveRock = 16,
			Concrete = 12,
			SteelPlate = 8,
			Block = 8,
			Sand = 16,
			Ashlar = 12,
			Brickwork = 8,
			CraterFloor = 32,
			CraterRim = 24,
			Tilled = 8, -- the farm fields (Config.Life.tilled, 2026-11-19)
		},
		baseMaterial = {
			Brick = "Brick",
			Office = "Concrete",
			Curtain = "Concrete", -- pt-ui 2026-11-19: was Glass, which never shows a MaterialVariant
			Stone = "Sandstone",
			Paving = "Pavement",
			Asphalt = "Asphalt",
			Deco = "Limestone",
			Panel = "Marble",
			Warehouse = "CorrodedMetal",
			DockBrick = "Brick",
			Quay = "Concrete",
			Container = "DiamondPlate",
			OldBrick = "Brick",
			Plaster = "Plaster",
			Timber = "WoodPlanks",
			Cobble = "Cobblestone",
			Flagstone = "Slate",
			Siding = "Wood",
			RoofTile = "ClayRoofTiles",
			Ribbon = "SmoothPlastic",
			Prism = "Concrete", -- (was Glass, like Curtain)
			Terrazzo = "Pavement",
			Planks = "WoodPlanks",
			Tile = "CeramicTiles",
			CaveRock = "Rock",
			Concrete = "Concrete",
			SteelPlate = "Metal",
			Block = "Concrete",
			Sand = "Sand",
			Ashlar = "Sandstone",
			Brickwork = "Brick",
			CraterFloor = "Ground",
			CraterRim = "Rock",
			Tilled = "Ground",
		},
		-- textures that dress one landmark in their own colours (the part shows white), set by a box's `ground`
		-- over its kit (gap-fx3, 2026-11-19: the Crater's floor and rim, Config.World.crater.ground)
		landmark = { CraterFloor = true, CraterRim = true },
		-- the ground each district's kit puts down
		ground = {
			Downtown = { sidewalk = "Paving", road = "Asphalt" },
			OldTown = { sidewalk = "Flagstone", road = "Cobble", square = "Flagstone" },
			Docks = { quay = "Quay" },
			Uptown = { sidewalk = "Terrazzo", road = "Asphalt", park = "Terrazzo" },
			Hub = { sidewalk = "Paving" },
			Outskirts = { road = "Asphalt" },
		},
		kerb = 0.6, -- kerb width on the sidewalk's edge
		cornice = 1.2, -- the roof cornice: a cap this deep over the roof (0.05 above it, 0.5 proud all round), so the
		-- front texture never shows on top
		lampEvery = 26, -- street lamps along each side (studs apart), planted trees between them
		dash = { length = 6, gap = 6, width = 0.5 }, -- the lane dashes down the middle of Downtown's streets
		-- shapes-2 (2026-11-19): zebra crossings (this deep, this far in from the block's corner) and storm drains
		-- (x, z) on every dashed street (Config.Life.shapes.decals)
		crossing = { depth = 5, inset = 4, drain = { 3, 1.4 } },
		-- pt-city (2026-11-19): the street-level and rooftop pieces heroes use or break in Downtown and Uptown
		-- (CityLayout; Shared.CityPlay). Picks are hashes of each spot (salts below), never a layout draw, so no
		-- building moves. Chances are per building face or roof; heights in studs over the sidewalk.
		play = {
			awning = { chance = 0.55, y = 11, maxHeight = 1000, minFace = 16, salt = 31 }, -- over a shop front
			tints = { "awRed", "awGreen", "awBlue", "awYellow", "awTeal", "awPink", "awOrange" },
			ac = { chance = 0.6, salt = 32 }, -- on a flat roof's free quarter
			vent = { chance = 0.45, salt = 33 },
			-- ads: the printed ads on the board's art panel (art/city/ads.py, list-combat 2026-11-20, Everything Left
			-- 269: Zap! Cola, Crane News Network, Brightharbor Bank, Mega Donuts, Harbor Ferry, Radio Hill 99.1,
			-- Turbo Kicks, Cosmo Pizza); one picked per board by hash, 0 = the bare starburst panel
			billboard = {
				chance = 0.32,
				minHeight = 36,
				maxHeight = 200,
				minWidth = 26,
				salt = 34,
				ads = {
					77732676299037,
					101091718139106,
					102458465671478,
					117877114313356,
					130157060288217,
					126086166932183,
					76930349157355,
					70760347213711,
				},
			},
			-- perches on a tower's faces (h 200 and up): every `every` studs from `from`, one face a level in turn
			perch = { minHeight = 200, from = 90, every = 110, top = 40, salt = 35 },
			newsBox = { chance = 0.35, salt = 36 }, -- by a corner hydrant's other end
			foodCart = { salt = 37 }, -- one in each open square and on Uptown's green and landmark plaza
			-- shop fronts (Shared.CityPlay: one under every awning, and a bare one now and then): sign words by hash
			shop = {
				bareChance = 0.3, -- a wide enough street face with no awning still gets a shop front this often
				salt = 41,
				frame = { { 40, 46, 58 }, { 92, 42, 40 }, { 30, 72, 62 }, { 54, 44, 80 }, { 230, 226, 214 } },
				signs = {
					"DELI",
					"BAKERY",
					"BOOKS",
					"COMICS",
					"PIZZA",
					"NOODLES",
					"FLOWERS",
					"TOYS",
					"GAMES",
					"TAILOR",
					"SHOES",
					"MUSIC",
					"CAFE",
					"GYM",
					"HARDWARE",
					"LAUNDRY",
					"ARCADE",
					"BIKES",
					"DONUTS",
					"TACOS",
					"BARBER",
					"BAGELS",
					"KARATE",
					"PET SHOP",
					"DINER",
					"FIX-IT",
					"HOBBY",
					"CAPES & CO",
					"GADGETS",
					"ICE CREAM",
				},
				ink = { 255, 248, 226 },
			},
			-- a vending machine toward a side's middle, in a tint by hash (Downtown and Uptown sidewalks)
			vending = { chance = 0.4, salt = 42, tints = { "awRed", "awBlue", "awYellow", "awTeal" } },
			-- an awning springs a hero who lands on it falling faster than minFall up at `up` studs/s (keep of a
			-- harder fall's speed, at most `max`); the server takes it (MoveGuard grant) once the hero is within
			-- `reach` studs of an awning's top, at most once a `cooldown`
			bounce = { up = 70, keep = 0.6, max = 105, minFall = 14, reach = 6, cooldown = 0.6 },
		},
		-- props: what each is made of (Art.Street mesh name -> colour, material, collides, transparency), its
		-- tier (1 every device, 2 medium and high, 3 high only: Config.Presets props) and its footprint on the
		-- ground (width across, depth, and how far the footprint's centre sits behind the foot point), which the
		-- layout keeps clear of buildings, roads and other props
		props = {
			StreetLamp = {
				tier = 1,
				foot = { 1, 1, 0 },
				pieces = {
					Pole = { { 45, 51, 49 }, "Metal", true },
					LampHead = { { 45, 51, 49 }, "Metal", false },
					Bulb = { { 255, 236, 190 }, "Neon", false },
				},
			},
			Bench = {
				tier = 2,
				foot = { 5.2, 1.9, 0.5 },
				pieces = {
					BenchSeat = { { 119, 93, 72 }, "WoodPlanks", true },
					BenchFrame = { { 36, 38, 41 }, "Metal", true },
				},
			},
			Hydrant = {
				tier = 2,
				foot = { 1.4, 1.4, 0 },
				pieces = { Hydrant = { { 134, 42, 36 }, "SmoothPlastic", true } },
			},
			Bin = { tier = 2, foot = { 2.2, 2.2, 0 }, pieces = { Bin = { { 58, 71, 65 }, "Metal", true } } },
			Planter = {
				tier = 2,
				foot = { 3.4, 3.4, 0 },
				pieces = {
					PlanterBox = { { 127, 125, 121 }, "Concrete", true },
					Trunk = { { 78, 63, 53 }, "Wood", true },
					Crown = { { 66, 84, 50 }, "Grass", false },
				},
			},
			TrafficLight = {
				tier = 1,
				foot = { 1, 1, 0 },
				pieces = {
					SignalPole = { { 49, 51, 54 }, "Metal", true },
					SignalBox = { { 36, 37, 39 }, "Metal", false },
					SignalLights = { { 120, 255, 140 }, "Neon", false },
				},
			},
			-- Downtown extras
			BusStop = {
				tier = 2,
				foot = { 7.4, 2.4, 0.05 },
				pieces = {
					ShelterFrame = { { 48, 52, 58 }, "Metal", true },
					ShelterRoof = { { 65, 130, 152 }, "SmoothPlastic", true },
					ShelterGlass = { { 152, 168, 176 }, "Glass", true, 0.6 },
					ShelterSeat = { { 175, 176, 178 }, "Metal", true },
				},
			},
			BikeRack = {
				tier = 3,
				foot = { 5.2, 2.4, 0 },
				pieces = { BikeRack = { { 81, 119, 157 }, "Metal", true } },
			},
			Bollard = {
				tier = 3,
				foot = { 0.8, 0.8, 0 },
				pieces = { Bollard = { { 52, 54, 59 }, "Metal", true } },
			},
			-- the Docks
			Crate = {
				tier = 2,
				foot = { 3.2, 3.2, 0 },
				pieces = { Crate = { { 130, 109, 84 }, "WoodPlanks", true } },
			},
			Barrel = {
				tier = 3,
				foot = { 2, 2, 0 },
				pieces = { Barrel = { { 55, 93, 136 }, "Metal", true } },
			},
			Pallet = {
				tier = 3,
				foot = { 4, 4, 0 },
				pieces = { Pallet = { { 124, 105, 85 }, "Wood", true } },
			},
			-- the side quest pockets' details that were boxes (EL 320, Lane B 2026-11-22; Shared.PocketDress places them, never a sidewalk)
			WallClock = {
				tier = 3,
				foot = { 2.8, 0.5, 0 },
				pieces = {
					ClockRim = { { 35, 35, 39 }, "Metal", false },
					ClockFace = { { 189, 187, 179 }, "SmoothPlastic", false },
					ClockHands = { { 18, 18, 21 }, "SmoothPlastic", false },
				},
			},
			PaperLantern = {
				tier = 2,
				foot = { 3, 3, 0 },
				pieces = {
					LanternPaper = { { 190, 60, 46 }, "Neon", false, 0.15 },
					LanternCap = { { 36, 29, 27 }, "Wood", false },
				},
			},
			LanternPost = {
				tier = 1,
				foot = { 1.2, 1.2, 0 },
				pieces = {
					PostWood = { { 125, 111, 95 }, "Wood", false },
					LanternFrame = { { 35, 35, 36 }, "Metal", false },
					LanternGlass = { { 255, 214, 130 }, "Neon", false, 0.1 },
				},
			},
			Stalactite = {
				tier = 2,
				foot = { 3, 3, 0 },
				pieces = { StalactiteRock = { { 89, 85, 83 }, "Rock", false } },
			},
			StalactiteLong = {
				tier = 2,
				foot = { 3, 3, 0 },
				pieces = { StalactiteLongRock = { { 89, 85, 83 }, "Rock", false } },
			},
			-- the hangouts' furniture (EL 737, Lane B 2026-11-22; Shared.HangoutLayout places them, the server keeps
			-- their seats and collision as plain parts under them)
			Jukebox = {
				tier = 2,
				foot = { 4, 3, 0 },
				pieces = {
					JukeBody = { { 100, 43, 54 }, "SmoothPlastic", false },
					JukeTrim = { { 161, 163, 166 }, "Metal", false },
					JukeGlow = { { 255, 190, 90 }, "Neon", false, 0.1 },
				},
			},
			DinerBooth = {
				tier = 2,
				foot = { 6, 11, 0 },
				pieces = {
					BoothSeat = { { 155, 63, 70 }, "SmoothPlastic", false },
					BoothBase = { { 178, 176, 173 }, "SmoothPlastic", false },
					BoothTable = { { 185, 182, 177 }, "SmoothPlastic", false },
					BoothChrome = { { 157, 159, 163 }, "Metal", false },
				},
			},
			Stool = {
				tier = 2,
				foot = { 2, 2, 0 },
				pieces = {
					StoolSeat = { { 144, 58, 64 }, "SmoothPlastic", false },
					StoolPost = { { 157, 159, 163 }, "Metal", false },
				},
			},
			PoolTable = {
				tier = 2,
				foot = { 7, 12, 0 },
				pieces = {
					PoolFelt = { { 46, 89, 64 }, "Fabric", false },
					PoolWood = { { 72, 52, 40 }, "Wood", false },
					PoolTrim = { { 21, 20, 20 }, "SmoothPlastic", false },
				},
			},
			PingPong = {
				tier = 2,
				foot = { 5, 9, 0 },
				pieces = {
					PingTop = { { 42, 83, 64 }, "SmoothPlastic", false },
					PingLines = { { 187, 187, 187 }, "SmoothPlastic", false },
					PingFrame = { { 30, 30, 33 }, "Metal", false },
				},
			},
			Couch = {
				tier = 2,
				foot = { 8, 4, 0 },
				pieces = {
					CouchBody = { { 55, 80, 128 }, "Fabric", false },
					CouchCushion = { { 82, 112, 165 }, "Fabric", false },
				},
			},
			WeaponRack = {
				tier = 2,
				foot = { 1, 16, 0 },
				pieces = {
					RackFrame = { { 95, 73, 58 }, "Wood", false },
					RackStaffs = { { 149, 135, 110 }, "Wood", false },
				},
			},
			MooringBollard = {
				tier = 2,
				foot = { 2, 2, 0 },
				pieces = { MooringBollard = { { 39, 41, 44 }, "Metal", true } },
			},
			DockLight = {
				tier = 1,
				foot = { 1.8, 1.8, 0 },
				pieces = {
					DockMast = { { 165, 144, 78 }, "Metal", true },
					DockLamps = { { 255, 244, 214 }, "Neon", false },
				},
			},
			JibCrane = {
				tier = 1,
				foot = { 6.8, 6.8, 0 },
				pieces = {
					CranePedestal = { { 67, 94, 127 }, "Metal", true },
					CraneCab = { { 179, 179, 176 }, "SmoothPlastic", true },
					CraneJib = { { 170, 144, 73 }, "Metal", false },
					CraneHook = { { 35, 35, 38 }, "Metal", false },
				},
			},
			-- Old Town
			OldLamp = {
				tier = 1,
				foot = { 1.3, 1.3, 0 },
				pieces = {
					OldPost = { { 42, 58, 52 }, "Metal", true },
					OldLantern = { { 42, 58, 52 }, "Metal", false },
					OldGlow = { { 255, 214, 140 }, "Neon", false },
				},
			},
			FlowerTub = {
				tier = 2,
				foot = { 2.6, 2.6, 0 },
				pieces = {
					Tub = { { 151, 104, 83 }, "Concrete", true },
					TubLeaves = { { 62, 80, 50 }, "Grass", false },
					TubBlooms = { { 132, 78, 74 }, "SmoothPlastic", false },
				},
			},
			CafeSet = {
				tier = 3,
				foot = { 5.6, 2.6, 0 },
				pieces = {
					CafeTable = { { 45, 47, 51 }, "Metal", true },
					CafeChairs = { { 45, 47, 51 }, "Metal", true },
					Umbrella = { { 112, 54, 48 }, "Fabric", false },
				},
			},
			-- the outskirts
			Mailbox = {
				tier = 2,
				foot = { 1.1, 1.7, 0 },
				pieces = {
					MailPost = { { 108, 90, 74 }, "Wood", true },
					MailBox = { { 68, 95, 144 }, "SmoothPlastic", true },
				},
			},
			Bush = {
				tier = 3,
				foot = { 4.6, 4.4, 0 },
				pieces = { Bush = { { 58, 78, 48 }, "Grass", true } },
			},
			PowerPole = {
				tier = 2,
				foot = { 1.2, 1.2, 0 },
				pieces = { PowerPole = { { 98, 83, 69 }, "Wood", true } },
			},
			-- pt-city (2026-11-19, nate's playtest: "a more interactive map, more detailed ... fewer simple shapes").
			-- Street props like the rest (each device builds them near its camera; they knock loose):
			NewsBox = {
				tier = 2,
				foot = { 3.6, 1.6, 0 },
				pieces = {
					NewsBoxBody = { { 152, 68, 66 }, "SmoothPlastic", true, 0, true }, -- 5th: tinted per placement
					NewsBoxGlass = { { 158, 170, 175 }, "Glass", true, 0.4 },
				},
			},
			FoodCart = {
				tier = 2,
				foot = { 5.8, 3.2, 0 },
				pieces = {
					CartBody = { { 172, 89, 82 }, "SmoothPlastic", true, 0, true },
					CartTrim = { { 58, 60, 64 }, "Metal", true },
					CartUmbrella = { { 188, 185, 178 }, "Fabric", false },
				},
			},
			-- the roof and wall pieces: `server` ones are built by the server inside the building they stand on (in
			-- place of their box, CityLayout's `art`), so they break and come back with it; `falls` pieces are flung
			-- off as debris when it breaks (Fx.BuildingFx), `burst` adds a splash, `bounce` springs a hero up
			Awning = {
				tier = 1,
				server = true,
				bounce = true,
				foot = { 12, 4.5, 2.25 },
				pieces = {
					AwningCanvas = { { 152, 68, 66 }, "Fabric", true, 0, true },
					AwningStripe = { { 188, 185, 178 }, "Fabric", true },
					AwningFrame = { { 47, 49, 52 }, "Metal", false },
				},
			},
			-- the living world (2026-11-19, Art.Life from art/blender/life.py; Config.Life.shop): a shop front under each
			-- awning (and some bare ones), built by the server in the building's model like the awning, its sign
			-- lettered by CityBuilder. Piece row: colour, material, collides, transparency, tinted, frame paint
			ShopFront = {
				tier = 1,
				server = true,
				foot = { 12.7, 1.2, 0.6 },
				pieces = {
					ShopFrame = { { 37, 40, 47 }, "SmoothPlastic", true, 0, nil, true },
					ShopGlass = { { 137, 153, 163 }, "Glass", false, 0.45 },
					ShopBack = { { 123, 106, 87 }, "SmoothPlastic", false },
					ShopSign = { { 152, 68, 66 }, "SmoothPlastic", false, 0, true },
				},
			},
			-- a vending machine on Downtown's and Uptown's sidewalks (it spills its cans when knocked loose: Fx.CityLife)
			VendingMachine = {
				tier = 2,
				foot = { 3.8, 2.7, 0 },
				pieces = {
					VendBody = { { 147, 60, 60 }, "SmoothPlastic", true, 0, true },
					VendTrim = { { 36, 37, 40 }, "Metal", true },
					VendGlass = { { 159, 173, 180 }, "Glass", false, 0.5 },
					VendCans = { { 175, 175, 177 }, "Metal", false },
					VendLight = { { 255, 250, 220 }, "Neon", false },
				},
			},
			WaterTower = {
				tier = 1,
				server = true,
				falls = true,
				burst = true,
				foot = { 10, 10, 0 },
				pieces = {
					TowerLegs = { { 79, 67, 58 }, "Wood", true },
					TowerTank = { { 121, 98, 78 }, "WoodPlanks", true },
					TowerHoops = { { 43, 44, 47 }, "Metal", false },
					TowerRoof = { { 76, 80, 85 }, "Metal", true },
				},
			},
			RoofAntenna = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 3.6, 3.6, 0 },
				pieces = {
					AntennaMast = { { 108, 111, 113 }, "Metal", true },
					AntennaDish = { { 179, 179, 176 }, "SmoothPlastic", false },
					AntennaLight = { { 255, 60, 60 }, "Neon", false },
				},
			},
			RoofAC = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 5.2, 2.8, 0 },
				pieces = {
					ACBox = { { 157, 158, 156 }, "Metal", true },
					ACFan = { { 63, 65, 68 }, "Metal", false },
				},
			},
			-- the rooftop row's dressing (Everything Left 268, 2026-11-20: art/blender/rooftop.py, Art.Roof,
			-- Config.RoofArt), named by Shared.CityLayout's ROW_DRESS, never picked for streets
			RoofTankStand = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 8, 8, 0 },
				pieces = { TankStand = { { 115, 118, 121 }, "Metal", true } },
			},
			RoofTank = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 7, 7, 0 },
				pieces = {
					TankStaves = { { 120, 95, 72 }, "Wood", true },
					TankHoops = { { 54, 56, 61 }, "Metal", false },
					TankRoof = { { 77, 71, 67 }, "Slate", true },
				},
			},
			RoofHatch = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 4, 4, 0 },
				pieces = {
					HatchHousing = { { 132, 128, 122 }, "Concrete", true },
					HatchDoor = { { 70, 92, 81 }, "Metal", false },
				},
			},
			RoofSkylight = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 6, 8, 0 },
				pieces = {
					SkylightFrame = { { 54, 56, 61 }, "Metal", true },
					SkylightGlass = { { 139, 160, 170 }, "Glass", false, 0.35 },
				},
			},
			LaundryPole = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 0.6, 0.6, 0 },
				pieces = { LaundryPole = { { 115, 118, 121 }, "Metal", true } },
			},
			LaundryShirt = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 2.4, 0.2, 0 },
				pieces = {
					LaundryShirt = { { 145, 74, 69 }, "Fabric", false },
					LaundryShirtPegs = { { 169, 159, 131 }, "Wood", false },
				},
			},
			LaundrySheet = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 2.4, 0.2, 0 },
				pieces = {
					LaundrySheet = { { 182, 182, 180 }, "Fabric", false },
					LaundrySheetPegs = { { 169, 159, 131 }, "Wood", false },
				},
			},
			LaundryTowel = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 2.4, 0.2, 0 },
				pieces = {
					LaundryTowel = { { 76, 104, 147 }, "Fabric", false },
					LaundryTowelBands = { { 186, 186, 186 }, "Fabric", false },
				},
			},
			RoofVent = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 2.6, 3.4, 0 },
				pieces = { RoofVent = { { 115, 118, 120 }, "Metal", true } },
			},
			RoofBillboard = {
				tier = 1,
				server = true,
				falls = true,
				foot = { 23, 5, 1.6 },
				pieces = {
					BoardFrame = { { 51, 53, 57 }, "Metal", true },
					BoardFace = { { 177, 150, 85 }, "SmoothPlastic", true, 0, true },
					BoardArt = { { 192, 188, 180 }, "SmoothPlastic", false },
					BoardLamps = { { 255, 236, 190 }, "Neon", false },
				},
			},
			Perch = {
				tier = 1,
				server = true,
				foot = { 10, 4, 2 },
				pieces = { Perch = { { 115, 119, 125 }, "Metal", true } },
			},
		},
		-- the most each district may add, all tiers (props, their mesh parts, and the server-built kerbs, dashes
		-- and cornices, which also count in partBudget). A device builds only the props near its camera, under its
		-- preset's cap (Config.Presets props).
		budget = {
			-- 2026-11-19: Downtown 1.56x and Uptown 1.56x bigger, with the roof and wall pieces (pt-city)
			-- shapes-2 (2026-11-19): + the zebra crossings and drains (a part and a Decal each)
			Downtown = { props = 3400, parts = 8600, boxes = 2800 },
			Uptown = { props = 1800, parts = 4600, boxes = 1260 },
			Docks = { props = 260, parts = 420, boxes = 20 },
			OldTown = { props = 520, parts = 1200, boxes = 300 },
			Hub = { props = 1150, parts = 2400, boxes = 0 },
			Outskirts = { props = 9000, parts = 13000, boxes = 0 },
		},
	},
	-- The Docks (spec: cranes, warehouses, the Foundry villain HQ). Fixed seed like Downtown.
	docks = {
		seed = 20261117,
		basin = { minX = 440, maxX = 790, minZ = 560, maxZ = 792 }, -- the harbour water
		warehouses = { minX = 110, maxX = 430, minZ = 320, maxZ = 545, cols = 3, rows = 2, gap = 16 },
		warehouseHeight = { min = 26, max = 40 },
		containers = { minX = 450, maxX = 790, minZ = 410, maxZ = 545, cols = 7, rows = 4, maxStack = 3 },
		container = { sx = 8, sy = 8.5, sz = 20 },
		cranes = { count = 3, minX = 470, maxX = 760, z = 552, height = 96, span = 34, boom = 70 },
		lane = { minX = 0, maxX = 440, minZ = 552, maxZ = 580 }, -- the truck lane (Vehicles): no street props
		foundry = {
			minX = 40,
			maxX = 330,
			minZ = 585,
			maxZ = 785,
			height = 110,
			chimneys = 3,
			chimneyHeight = 170,
		},
	},
	-- Old Town (spec: narrow streets, clock tower). Small blocks, pitched roofs, a square in the middle.
	oldTown = {
		seed = 20261118,
		block = 60,
		street = 14,
		lotsPerSide = 2,
		lotGap = 4,
		height = { min = 18, max = 46 },
		pitchedChance = 0.7,
		square = { 4, 5 }, -- blocks 4 and 5 on both axes are Clock Square
		clock = { base = 26, height = 140, spire = 30 },
	},
	-- Hub filler tiles between the districts (parks, low-rise blocks), fixed seed
	hubFill = { seed = 20261119, street = 8, height = { min = 14, max = 40 } },
	ceilingCloudY = 880, -- the cloud layer, above the tallest spire (Config.Move ceiling)
	-- skyscraper silhouettes (2026-11-17): a tower's shape is picked by a hash of its spot (never a draw, so no
	-- building moves). The shaft is the wreckable box (Shared.Structure); the parts above it are its crown,
	-- shown while the shaft's top storey stands. Window bands every 12 studs low down, every 36 higher up
	-- (PLACEHOLDER ART, gone once the kit fronts are in), so a 600-stud tower stays cheap on a phone.
	skyline = {
		styles = { "flat", "setback", "spire", "crown", "mast", "setback", "spire", "crown" },
		bandsLow = 144, -- bands every 12 studs up to here
		bandStep = 36, -- then every 36
	},
	-- the far skyline (2026-11-21, nate: "i can see the boss and i can see the park from really far but not the
	-- buildings or skyscrapers"): each device draws a stand-in for every hub building whose real model is not streamed
	-- in (Shared.SkylinePlan, Fx.FarSkyline): its bodies and crown in their kit texture and colour plus window bands
	-- (budget per preset: Config.Presets far). A band is `thick` of its spacing tall (minThick..maxThick studs), `out`
	-- studs proud of the wall, bands at least minStep apart; glass by day (dayColor), lit Neon after dusk (nightColor,
	-- Config.Life.lit's hours). build: parts made a frame at most; every: seconds between visibility passes.
	far = {
		on = true,
		thick = 0.42,
		minThick = 3,
		maxThick = 14,
		minStep = 10,
		out = 0.3,
		dayColor = { 78, 104, 132 },
		nightColor = { 255, 206, 128 },
		nightTransparency = 0.1,
		build = 160,
		every = 0.5,
		grownFrom = 180, -- a building of the 3x map's districts gets a far stand-in from this height (2026-12-25)
	},
	-- Muted building colours so saturated hero colours pop (spec: Style guide)
	-- (tone pass, nate 2026-12-24: "maybe the city look" feels kiddish) every colour is grimy now: soot-stained concrete,
	-- old brick, tired plaster, dark wet asphalt, worn paint. No pastel plaster and no candy awnings; the lights (windows,
	-- lamps, terminals, beacons) kept their colour, so they stand out more. Keys unchanged: no layout draw moves.
	palette = {
		concrete = { 126, 123, 117 },
		-- The Deep (underwater): reef, wrecks, the Sunken Line and the sunken factory
		coralA = { 163, 102, 102 },
		coralB = { 172, 139, 98 },
		coralC = { 132, 100, 150 },
		coralD = { 92, 146, 137 },
		kelp = { 48, 86, 56 },
		wreck = { 76, 60, 49 },
		rust = { 107, 71, 52 },
		seabed = { 140, 134, 116 },
		tunnel = { 75, 77, 81 },
		workLamp = { 255, 206, 130 }, -- the Vigil hideout's work lamps (Config.Hq.hideout)
		trainCar = { 144, 147, 153 },
		trainStripe = { 160, 69, 63 },
		cargo = { 182, 151, 79 },
		nullMetal = { 50, 52, 64 },
		nullGlow = { 120, 90, 255 },
		brick = { 112, 78, 66 },
		slate = { 74, 80, 90 },
		sand = { 150, 138, 118 },
		steel = { 98, 106, 114 },
		glass = { 50, 66, 82 },
		road = { 34, 35, 39 },
		kerb = { 132, 130, 124 },
		cornice = { 100, 101, 104 }, -- the kit's roof caps (mid grey, so roofs read under the light fronts)
		mark = { 178, 174, 162 },
		zebra = { 178, 174, 162 }, -- a crossing's strip (shapes-2: hidden under its zebra picture)
		drain = { 40, 41, 44 }, -- a storm drain's strip (hidden under its grate picture)
		sidewalk = { 94, 93, 91 },
		grass = { 74, 88, 56 },
		roof = { 58, 59, 63 },
		window = { 255, 214, 140 },
		beacon = { 236, 240, 245 },
		-- Crane's Hero Hall inside (Config.Hall, PLACEHOLDER ART): terrazzo, the red runner, slabs and steps, gold
		-- trim, Crane navy desks, the screens' dark glass, the training mats, the lift and pad glows, light panels
		hallFloor = { 193, 186, 174 },
		hallWall = { 203, 198, 187 },
		hallCarpet = { 129, 41, 47 },
		hallSlab = { 172, 174, 178 },
		hallStep = { 152, 153, 159 },
		hallGold = { 187, 157, 80 },
		hallNavy = { 34, 48, 96 },
		hallGlass = { 135, 167, 190 },
		hallScreen = { 18, 24, 46 },
		hallMat = { 64, 79, 112 },
		hallLift = { 110, 220, 255 },
		hallBurst = { 205, 133, 71 },
		hallLight = { 255, 246, 226 },
		beaconGlow = { 120, 200, 255 },
		water = { 44, 74, 92 },
		sea = { 36, 62, 82 },
		wood = { 104, 80, 58 },
		roofRed = { 112, 60, 50 },
		roofBlue = { 58, 72, 92 },
		white = { 176, 172, 162 },
		crop = { 134, 124, 66 },
		cropGreen = { 88, 106, 58 },
		soil = { 87, 72, 57 },
		hay = { 158, 138, 86 },
		leaf = { 60, 80, 48 },
		rock = { 99, 94, 90 },
		crater = { 60, 54, 60 },
		-- the Crater, a blasted Crane lab (lore step 9): scorch, the lab's white walls, Crane navy, the faint Spark
		-- glow in the cracked tanks, robot husks and the old heroes' relics
		scorch = { 38, 34, 36 },
		labWall = { 214, 212, 206 },
		craneNavy = { 30, 44, 92 },
		sparkGlow = { 110, 200, 225 },
		husk = { 66, 69, 75 },
		relicRed = { 141, 54, 59 },
		relicBlue = { 53, 77, 128 },
		relicGold = { 176, 150, 84 },
		foundry = { 62, 58, 60 },
		foundryGlow = { 255, 90, 60 },
		containerA = { 140, 66, 48 },
		containerB = { 52, 84, 112 },
		containerC = { 150, 122, 58 },
		containerD = { 72, 98, 74 },
		safe = { 236, 240, 245 },
		bank = { 255, 205, 70 },
		loadout = { 110, 190, 255 },
		respawn = { 120, 230, 150 },
		contracts = { 255, 140, 60 },
		weapons = { 169, 172, 178 }, -- the Weapon Rack (hero creator plan)
		beaconLight = { 255, 240, 170 },
		line = { 196, 164, 74 },
		-- city kit tints (Config.City.kit.tinted): worn paint on corrugated steel
		whTeal = { 72, 106, 110 },
		whRust = { 134, 80, 60 },
		whBlue = { 74, 92, 120 },
		whGreen = { 84, 106, 80 },
		plYellow = { 178, 158, 116 },
		plPeach = { 172, 138, 114 },
		plMint = { 134, 146, 130 },
		plSky = { 130, 142, 156 },
		plRose = { 136, 119, 105 },
		plCream = { 182, 172, 152 },
		-- Uptown (2026-11-17): sunset fronts, plain bodies until the kit is in, and their kit tints
		-- Uptown's palette, muted to warm stone, slate and steel (shapes-2, 2026-11-19; was candy coral, teal,
		-- amber, violet, sky and mint): the same keys, so no layout draw changes
		upCoral = { 142, 108, 94 },
		upTeal = { 74, 98, 102 },
		upAmber = { 158, 140, 112 },
		upViolet = { 88, 88, 104 },
		upCream = { 176, 170, 158 },
		upSky = { 112, 128, 144 },
		upMint = { 112, 130, 118 },
		upRoof = { 136, 132, 124 },
		-- awnings, billboard faces, news boxes and food carts (pt-city, 2026-11-19), sun-bleached and dirty
		awRed = { 142, 52, 46 },
		awGreen = { 56, 96, 68 },
		awBlue = { 52, 76, 116 },
		awYellow = { 176, 140, 64 },
		awTeal = { 48, 102, 104 },
		awPink = { 110, 76, 78 },
		awOrange = { 160, 98, 52 },
		terrazzo = { 160, 150, 136 },
		sdBlue = { 116, 134, 150 },
		sdYellow = { 176, 160, 120 },
		sdMint = { 124, 140, 126 },
		sdCream = { 178, 168, 148 },
		sdRose = { 134, 119, 107 },
		sdWhite = { 182, 180, 174 },
		sdBarn = { 130, 58, 48 },
		tileRed = { 142, 72, 56 },
		tileBlue = { 70, 92, 124 },
		tileSlate = { 88, 92, 102 },
		-- the pockets' kit (2026-11-19, Config.PocketKit): each pocket's own palette on the light pocket textures
		pkRoofGrey = { 108, 108, 110 },
		pkSteel = { 111, 115, 121 },
		pkSteelDark = { 80, 84, 91 },
		pkDeck = { 103, 106, 112 },
		pkRoofWarm = { 134, 112, 103 },
		pkRoofCool = { 107, 117, 130 },
		pkTunnelFloor = { 100, 99, 97 },
		pkTunnelWall = { 120, 118, 115 },
		pkPillar = { 167, 163, 155 },
		pkStage = { 57, 53, 65 },
		pkStageTrim = { 118, 76, 86 },
		pkBridgeRed = { 142, 79, 70 },
		pkSubwayTile = { 174, 170, 159 },
		pkSubwayBand = { 59, 105, 96 },
		pkSubwayCeil = { 126, 126, 124 },
		pkTrackBed = { 76, 74, 72 },
		-- the prologue's rail yard (2026-12-18): retaining walls, their brick upper courses, the ballast
		pkYardWall = { 129, 127, 123 },
		pkYardBrick = { 112, 81, 73 },
		pkBallast = { 102, 99, 95 },
		pkAcademyStone = { 151, 147, 139 },
		pkOak = { 139, 117, 94 },
		pkAcademyWall = { 179, 173, 157 },
		pkAcademyTrim = { 62, 77, 113 },
		pkChalk = { 54, 75, 66 },
		pkMatBlue = { 76, 99, 141 },
		pkWorkshopWall = { 93, 94, 99 },
		pkWorkshopCeil = { 82, 84, 90 },
		pkToyBrick = { 146, 101, 93 },
		pkToyFloor = { 156, 135, 110 },
		pkToyWall = { 144, 162, 155 },
		pkToyTrim = { 156, 79, 89 },
		pkJoist = { 128, 105, 86 },
		pkRug = { 144, 72, 74 },
		pkBrass = { 141, 123, 88 },
		pkCaveRock = { 111, 105, 99 },
		pkWetSand = { 142, 134, 119 },
		pkDriftwood = { 138, 120, 104 },
		pkVelStone = { 110, 130, 129 },
		pkVelDark = { 85, 103, 105 },
		pkMarble = { 170, 171, 168 },
		pkBronze = { 131, 105, 79 },
		pkSeaSand = { 150, 145, 132 },
		pkQuarry = { 135, 123, 112 },
		pkPitSand = { 151, 138, 117 },
		pkRingBlue = { 56, 71, 109 },
		pkCanvas = { 172, 170, 166 },
		pkLabFloor = { 168, 172, 174 },
		pkLabWall = { 160, 170, 167 },
		pkLabCeil = { 130, 136, 142 },
		pkLabTrim = { 81, 132, 151 },
		pkIronBrick = { 116, 74, 67 },
		pkDojoWood = { 126, 104, 84 },
		pkDojoDark = { 84, 68, 58 },
		pkIronStone = { 123, 118, 115 },
		pkMatRed = { 128, 59, 59 },
		pkPoundFloor = { 112, 112, 110 },
		pkPoundRoof = { 95, 100, 105 },
		pkHazard = { 163, 143, 80 },
		pkSignNavy = { 34, 39, 63 },
		pkSignInk = { 24, 22, 30 },
		pkSignCream = { 181, 177, 167 },
		pkSignRed = { 143, 66, 68 },
		pkSignTeal = { 57, 112, 112 },
		pkSignGold = { 166, 144, 84 },
		pkBulb = { 255, 236, 170 },
	},
	-- 2026-11-19 (pt-city): downtown 6,000 -> 9,000 and uptown 2,000 -> 4,000 for the 1.56x districts and their new
	-- roof and wall pieces
	partBudget = { downtown = 9000, docks = 1500, oldTown = 2500, uptown = 4000, hub = 14000 }, -- greybox part count ceiling (hub budget 55,000 in the spec)
}
