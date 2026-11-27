--!strict
-- SideQuestSets: the set pieces side quest chains stand in Downtown's open squares (nate's lore, build plan
-- step 11, chain 2: The Gala Heist with Rooftop Racers). Pure, so Lune checks every set's size, its parts
-- budget and that it keeps clear of the square's own benches, planters and lamps; SideQuestService builds the
-- parts on the server (so every device sees the same thing) and makes each breakable piece a combat target
-- that breaks like the incidents' objects (it bursts into falling chunks) and is put back up a while later.
-- * build(id): { boxes, pieces, points }. A box: x, y, z (its centre, studs from the square's middle and up
--   from its paving), sx, sy, sz, color { r, g, b }, mat (a Roblox material name), shape ("cylinder" along x,
--   "ball"; upright: a cylinder standing on end, sx its height), alpha (transparency), ghost (no collision),
--   tilt (degrees about x), sign (fixed text the server writes on both faces), piece (the breakable piece it
--   belongs to). -z is the square's back.
-- * pieces: id -> { x, y, z, r } (the hit sphere round the piece's boxes); points: named spots (the stage,
--   the seats, the start line, the podium) and lists (exhibits, cars).
-- * check(Config, id, size): the boxes stay inside the square's paved middle (inner) so the square's
--   own dressing (CityLayout openBlock: benches and planters at block / 2 - 16, lamps at the kerb) is untouched.
-- * art: the Blender looks over the boxes (Shared.SetPieceKit placements; a box's `art` is its placement's
--   index): drawn as meshes once nate imports ReplicatedStorage.Art.SetPieces, the boxes then hidden but kept
--   (they still collide and make up the breakable pieces); until then the boxes are drawn as below.
-- PLACEHOLDER ART: plain parts in the city palette until nate imports Art.SetPieces (art/blender/setpieces.py).

local SetPieceKit = if script then require(script.Parent.SetPieceKit) else (require :: any)("./SetPieceKit")

local SideQuestSets = {}

export type Box = {
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: { number },
	mat: string?,
	shape: string?,
	alpha: number?,
	ghost: boolean?,
	tilt: number?,
	upright: boolean?,
	sign: string?,
	piece: string?,
	art: number?,
}

export type Set = {
	boxes: { Box },
	pieces: { [string]: { x: number, y: number, z: number, r: number } },
	points: { [string]: { number } },
	lists: { [string]: { { number } } },
	art: { SetPieceKit.Place },
}

-- the palette (the city's own colours)
local C = {
	crimson = { 160, 30, 45 },
	cream = { 245, 236, 214 },
	gold = { 230, 190, 60 },
	navy = { 30, 40, 90 },
	wood = { 110, 70, 45 },
	marble = { 235, 232, 226 },
	glass = { 200, 235, 255 },
	gem = { 120, 230, 255 },
	ruby = { 255, 70, 110 },
	white = { 245, 245, 245 },
	black = { 28, 28, 32 },
	charcoal = { 55, 58, 66 },
	red = { 220, 40, 40 },
	amber = { 255, 170, 40 },
	green = { 60, 220, 90 },
	blue = { 40, 110, 220 },
	yellow = { 250, 210, 40 },
	pink = { 255, 60, 140 },
	steel = { 120, 125, 135 },
	tyre = { 36, 36, 40 },
	fuel = { 200, 60, 40 },
}

local function add(s: Set, x, y, z, sx, sy, sz, color, opts: { [string]: any }?)
	local b: Box = { x = x, y = y, z = z, sx = sx, sy = sy, sz = sz, color = color }
	for k, v in opts or {} do
		(b :: any)[k] = v
	end
	table.insert(s.boxes, b)
end

-- A Blender look standing over the boxes that take its index as `art` (Shared.SetPieceKit)
local function look(
	s: Set,
	name: string,
	x: number,
	y: number,
	z: number,
	ry: number?,
	piece: string?,
	tint: { [string]: { number } }?
): number
	return SetPieceKit.place(s.art, name, x, y, z, ry, piece, tint)
end

local BUILD: { [string]: (s: Set) -> () } = {}

-- The Museum Gala (OpenNorth): the City Museum's treasures under a striped marquee and, at the back, the
-- opera's open-air stage with its curtains and spotlights; a red carpet in from the street side.
function BUILD.gala(s: Set)
	-- the red carpet and the entrance sign
	add(s, 0, 0.1, 16, 6, 0.2, 30, C.crimson, { mat = "Fabric", ghost = true })
	local arch = look(s, "GalaArch", 0, 0, 31)
	add(s, -8, 6, 31, 1, 12, 1, C.gold, { art = arch })
	add(s, 8, 6, 31, 1, 12, 1, C.gold, { art = arch })
	add(s, 0, 11, 31, 16, 3.4, 0.6, C.cream, { sign = "THE MUSEUM GALA" })
	-- the opera stage: a deck, its gold trim and steps, the proscenium, the curtains and the backdrop
	local stage = look(s, "GalaStage", 0, 0, -26)
	add(s, 0, 2, -26, 40, 4, 12, C.wood, { mat = "Wood", art = stage })
	add(s, 0, 3.9, -19.9, 40, 0.4, 0.4, C.gold, { mat = "Neon", art = stage })
	add(s, 0, 1, -18.5, 10, 2, 3, C.wood, { mat = "Wood", art = stage })
	add(s, -20, 10, -31, 3, 16, 3, C.cream, { art = stage })
	add(s, 20, 10, -31, 3, 16, 3, C.cream, { art = stage })
	add(s, 0, 19.5, -31, 43, 3, 3, C.gold, { art = stage })
	local cl = look(s, "GalaCurtain", -13, 6, -30, 0, "curtainL")
	local cr = look(s, "GalaCurtain", 13, 6, -30, 180, "curtainR")
	add(s, -13, 12, -30, 10, 12, 1, C.crimson, { mat = "Fabric", piece = "curtainL", art = cl })
	add(s, 13, 12, -30, 10, 12, 1, C.crimson, { mat = "Fabric", piece = "curtainR", art = cr })
	add(s, 0, 12, -32.6, 37, 16, 0.6, C.navy, { mat = "Fabric", art = stage })
	-- the marquee: four poles, a striped canopy, a gold ridge and a valance over the way in
	for _, p in { { -24, -14 }, { 24, -14 }, { -24, 24 }, { 24, 24 } } do
		add(s, p[1], 8, p[2], 1, 16, 1, C.white, { art = look(s, "MarqueePole", p[1], 0, p[2]) })
	end
	local canopy = look(s, "GalaCanopy", 0, 15, 5, 0, "canopy")
	for i, x in { -18, -6, 6, 18 } do
		add(
			s,
			x,
			16.3,
			5,
			12,
			0.6,
			40,
			if i % 2 == 1 then C.crimson else C.cream,
			{ mat = "Fabric", piece = "canopy", art = canopy }
		)
	end
	add(s, 0, 16.8, 5, 49, 0.6, 1, C.gold, { piece = "canopy", art = canopy })
	add(s, 0, 15, 25, 48, 2, 0.4, C.gold, { mat = "Fabric", piece = "canopy", art = canopy })
	-- the chandelier under the canopy
	local ch = look(s, "GalaChandelier", 0, 10.8, 5, 0, "chandelier")
	add(s, 0, 15, 5, 0.3, 2, 0.3, C.gold, { piece = "chandelier", art = ch })
	add(
		s,
		0,
		13.6,
		5,
		0.6,
		8,
		8,
		C.gold,
		{ shape = "cylinder", upright = true, piece = "chandelier", art = ch }
	)
	add(s, 0, 12.6, 5, 2.4, 2.4, 2.4, C.gem, { shape = "ball", mat = "Neon", piece = "chandelier", art = ch })
	add(s, 0, 11.4, 5, 1.2, 1.2, 1.2, C.gem, { shape = "ball", mat = "Neon", piece = "chandelier", art = ch })
	-- the museum's treasures: four plinths with glass cases and a jewel in each
	s.lists.exhibits = {}
	for i, p in { { -16, -2 }, { 16, -2 }, { -16, 14 }, { 16, 14 } } do
		local id = "case" .. i
		local jewel = if i % 2 == 0 then C.ruby else C.gem
		local case = look(s, "ExhibitCase", p[1], 0, p[2], 0, id, { CaseJewel = jewel })
		add(s, p[1], 1.5, p[2], 4, 3, 4, C.marble, { mat = "Marble", piece = id, art = case })
		add(
			s,
			p[1],
			4.6,
			p[2],
			3.6,
			3.2,
			3.6,
			C.glass,
			{ mat = "Glass", alpha = 0.55, piece = id, art = case }
		)
		add(
			s,
			p[1],
			4.3,
			p[2],
			1.4,
			1.4,
			1.4,
			jewel,
			{ shape = "ball", mat = "Neon", piece = id, art = case }
		)
		table.insert(s.lists.exhibits, { p[1], 0, p[2] })
	end
	-- the opera's seats (velvet benches) facing the stage
	for _, z in { -12, -6, 0 } do
		add(s, 0, 1, z, 18, 2, 2, C.crimson, { mat = "Fabric", art = look(s, "VelvetBench", 0, 0, z) })
	end
	-- the spotlights at the stage's corners
	for k, x in { -24, 24 } do
		local id = if k == 1 then "spotL" else "spotR"
		local spot = look(s, "GalaSpot", x, 0, -21, if k == 1 then 0 else 180, id)
		add(s, x, 5, -21, 1, 10, 1, C.charcoal, { piece = id, art = spot })
		add(s, x, 10.5, -21, 2.5, 2, 3, C.cream, { mat = "Neon", piece = id, art = spot })
	end
	s.points.stage = { 0, 4, -26 }
	s.points.seats = { 0, 0, -6 }
	s.points.door = { 0, 0, 30 }
end

-- The Racers' Meet (OpenWest): Redline's crew's start line under a gantry with its start lights, three
-- parked racers, tyre stacks, fuel drums, a DJ booth, two floodlights and a kicker ramp.
function BUILD.meet(s: Set)
	-- the chequered start line
	for i = 0, 7 do
		add(s, -14 + i * 4, 0.1, 0, 4, 0.2, 4, if i % 2 == 0 then C.black else C.white, { ghost = true })
	end
	-- the gantry over it: two pylons, the beam, the banner and the start lights
	local gantry = look(s, "StartGantry", 0, 0, 0)
	add(s, -18, 9, 0, 3, 18, 3, C.charcoal, { art = gantry })
	add(s, 18, 9, 0, 3, 18, 3, C.charcoal, { art = gantry })
	add(s, 0, 19.5, 0, 39, 3, 3, C.red, { art = gantry })
	add(s, 0, 19.5, 1.8, 24, 2.6, 0.4, C.white, { sign = "THE RACERS' MEET" })
	local lights = look(s, "StartLights", 0, 17, 0, 0, "lights")
	for i, col in { C.red, C.amber, C.green } do
		add(
			s,
			-6 + (i - 1) * 6,
			17,
			0,
			2,
			2,
			2,
			col,
			{ shape = "ball", mat = "Neon", piece = "lights", art = lights }
		)
	end
	-- three parked racers: a body, a cockpit and a spoiler
	s.lists.cars = {}
	for i, p in { { -20, 18, C.red }, { 0, 21, C.blue }, { 20, 18, C.yellow } } do
		local id = "car" .. i
		local car = look(s, "Racer", p[1], 0, p[2], 0, id, { RacerBody = p[3] })
		add(s, p[1], 1.5, p[2], 6, 2, 11, p[3], { piece = id, art = car })
		add(
			s,
			p[1],
			3.2,
			p[2] - 0.5,
			4,
			1.6,
			4,
			C.black,
			{ mat = "Glass", alpha = 0.2, piece = id, art = car }
		)
		add(s, p[1], 4.3, p[2] + 5, 6, 0.4, 1.6, C.black, { piece = id, art = car })
		table.insert(s.lists.cars, { p[1], 0, p[2] })
	end
	-- tyre stacks
	for i, p in { { -28, -18 }, { 28, -18 }, { -28, 30 } } do
		local id = "tyres" .. i
		local stack = look(s, "TyreStack", p[1], 0, p[2], 0, id)
		for k = 0, 1 do
			add(
				s,
				p[1],
				0.8 + k * 1.6,
				p[2],
				1.6,
				4.5,
				4.5,
				C.tyre,
				{ shape = "cylinder", upright = true, piece = id, art = stack }
			)
		end
	end
	-- fuel drums
	for _, p in { { 24, -27 }, { 27.5, -25 }, { 24, -23 }, { 27.5, -29 } } do
		local drum = look(s, "FuelDrum", p[1], 0, p[2], 0, "drums")
		add(
			s,
			p[1],
			1.5,
			p[2],
			3,
			3.2,
			3.2,
			C.fuel,
			{ shape = "cylinder", upright = true, piece = "drums", art = drum }
		)
	end
	-- the DJ booth: a desk, two speakers and a neon strip
	local booth = look(s, "DJBooth", 0, 0, -24, 0, "booth")
	add(s, 0, 2, -24, 10, 4, 4, C.charcoal, { piece = "booth", art = booth })
	add(s, -8, 3, -24, 3, 6, 3, C.black, { piece = "booth", art = booth })
	add(s, 8, 3, -24, 3, 6, 3, C.black, { piece = "booth", art = booth })
	add(s, 0, 2.2, -21.9, 10, 0.4, 0.2, C.pink, { mat = "Neon", piece = "booth", art = booth })
	-- floodlights at the street corners of the square's middle
	for k, x in { -30, 30 } do
		local id = if k == 1 then "floodL" else "floodR"
		local flood = look(s, "Floodlight", x, 0, 30, 0, id)
		add(s, x, 10, 30, 1, 20, 1, C.steel, { piece = id, art = flood })
		add(s, x, 20.5, 29, 4, 2, 2, C.white, { mat = "Neon", piece = id, art = flood })
	end
	-- the kicker ramp the racers launch off (solid: it is for jumping, not breaking)
	local ramp = look(s, "KickerRamp", 22, 0, 0)
	add(s, 22, 1, 2, 10, 2, 6, C.steel, { mat = "DiamondPlate", art = ramp })
	add(s, 22, 2.6, -6, 10, 1, 12, C.yellow, { mat = "DiamondPlate", tilt = 18, art = ramp })
	s.points.start = { 0, 0, 0 }
	s.points.podium = { 0, 0, 10 }
	s.points.booth = { 0, 0, -24 }
end

-- The farm field sets (2026-11-27, Lane B, Studio 2136): the Farmland chains' open-air sites stand on a crop field (a
-- tilled lot 29 to 44 studs a side, SideQuestSites farm "field"), so each gets its own set on the soil, with a
-- clear middle for the giver (FIELD_CLEAR studs round 0, 0) and room at the front (+z) for the site's own sign
-- (SideQuestService siteSign, at FIELD_SIGN_Z). The crop rows under a set are left out of the world
-- (SideQuestSites.setFields, CityBuilder).
-- Their Blender looks (art/blender/setpieces.py, Tasks 2138) stand over the boxes once nate imports Art.SetPieces.
-- PLACEHOLDER ART: plain parts in the city palette until that import.
local F = {
	fence = { 196, 170, 130 }, -- weathered pine
	post = { 120, 86, 58 },
	hay = { 226, 196, 100 },
	straw = { 236, 214, 140 },
	water = { 110, 170, 220 },
	ice = { 205, 235, 250 },
	board = { 235, 240, 245 },
	stripe = { 210, 50, 60 },
	turf = { 100, 160, 70 },
	canvas = { 245, 238, 220 },
}

-- A rail fence round a square of half-width h with a gate gap (gap studs wide) in the front (+z) side: corner
-- and middle posts and two rails a side
local function railFence(s: Set, h: number, gap: number, rail: { number }, height: number, art: number)
	local o = { art = art }
	local posts = { { -h, -h }, { h, -h }, { -h, h }, { h, h }, { 0, -h }, { -h, 0 }, { h, 0 } }
	for _, p in posts do
		add(s, p[1], height / 2, p[2], 0.8, height, 0.8, F.post, o)
	end
	for _, y in { height * 0.45, height * 0.85 } do
		add(s, 0, y, -h, h * 2, 0.4, 0.3, rail, o) -- back
		add(s, -h, y, 0, 0.3, 0.4, h * 2, rail, o) -- sides
		add(s, h, y, 0, 0.3, 0.4, h * 2, rail, o)
		local run = h - gap / 2 -- the front, either side of the gate
		add(s, -h + run / 2, y, h, run, 0.4, 0.3, rail, o)
		add(s, h - run / 2, y, h, run, 0.4, 0.3, rail, o)
	end
	add(s, -gap / 2, height / 2, h, 0.8, height, 0.8, F.post, o) -- the gate posts
	add(s, gap / 2, height / 2, h, 0.8, height, 0.8, F.post, o)
end

-- Daisy's Pony Paddock (The Pony Rescue): a rail fence with a gate, a lean-to pony shelter at the back with
-- straw, a water trough, round hay bales and a saddle rack. (The paddock stands empty: the ponies were taken.)
function BUILD.paddock(s: Set)
	railFence(s, 12.5, 6, F.fence, 4, look(s, "PaddockFence", 0, 0, 0))
	-- the lean-to shelter: three posts at the front, a sloped roof and a straw floor
	local shelter = look(s, "PonyShelter", 0, 0, -9.5)
	for _, x in { -8, 0, 8 } do
		add(s, x, 3, -7.5, 0.8, 6, 0.8, F.post, { art = shelter })
		add(s, x, 2.6, -11.5, 0.8, 5.2, 0.8, F.post, { art = shelter }) -- the back posts, under the roof's low edge
	end
	add(s, 0, 6.3, -9.5, 18, 0.4, 6, F.post, { tilt = -12, art = shelter })
	add(s, 0, 0.1, -9.5, 17, 0.2, 5, F.straw, { mat = "Fabric", ghost = true, art = shelter })
	-- the water trough
	local trough = look(s, "PonyTrough", 8.5, 0, 3, 0, "trough")
	add(s, 8.5, 0.8, 3, 2.4, 1.6, 6, F.post, { piece = "trough", art = trough })
	add(
		s,
		8.5,
		1.45,
		3,
		1.8,
		0.3,
		5.4,
		F.water,
		{ mat = "Glass", alpha = 0.3, piece = "trough", art = trough }
	)
	-- round hay bales (on their sides)
	for i, p in { { -9, 4 }, { -9, 8 }, { -5.5, 9.5 } } do
		add(s, p[1], 1.4, p[2], 2.6, 2.8, 2.8, F.hay, {
			shape = "cylinder",
			mat = "Fabric",
			piece = "hay" .. i,
			art = look(s, "RoundBale", p[1], 0, p[2], 0, "hay" .. i),
		})
	end
	-- the saddle rack
	local rack = { piece = "rack", art = look(s, "SaddleRack", 9, 0, -4.5, 0, "rack") }
	add(s, 9, 1.6, -4.5, 3, 0.3, 0.3, F.post, rack)
	add(s, 8, 0.8, -4.5, 0.3, 1.6, 0.3, F.post, rack)
	add(s, 10, 0.8, -4.5, 0.3, 1.6, 0.3, F.post, rack)
	add(s, 9, 1.95, -4.5, 1.6, 0.5, 1.2, { 140, 60, 40 }, { mat = "Leather", piece = "rack", art = rack.art })
	s.points.gate = { 0, 0, 12.5 }
	s.points.shelter = { 0, 0, -9.5 }
end

-- The Frozen Pond Rink (The Ice Rink): the flooded pond frozen into a rink with low white boards (a gate at the
-- front), a red centre line and circle, a bench either side and a skate rack.
function BUILD.rink(s: Set)
	local rink = look(s, "IceRinkBoards", 0, 0, 0)
	local o = { art = rink }
	add(s, 0, 0.1, 0, 24, 0.2, 22, F.ice, { mat = "Ice", ghost = true, art = rink })
	add(s, 0, 0.22, 0, 24, 0.04, 0.6, F.stripe, { ghost = true, art = rink }) -- the centre line
	add(
		s,
		0,
		0.22,
		0,
		0.04,
		6,
		6,
		F.stripe,
		{ shape = "cylinder", upright = true, ghost = true, alpha = 0.6, art = rink }
	)
	-- the boards
	add(s, 0, 0.7, -11.2, 24.8, 1.4, 0.4, F.board, o)
	add(s, -12.2, 0.7, 0, 0.4, 1.4, 22.8, F.board, o)
	add(s, 12.2, 0.7, 0, 0.4, 1.4, 22.8, F.board, o)
	add(s, -7.5, 0.7, 11.2, 9.8, 1.4, 0.4, F.board, o)
	add(s, 7.5, 0.7, 11.2, 9.8, 1.4, 0.4, F.board, o)
	for _, x in { -12.2, 12.2 } do -- the boards' red cap
		add(s, x, 1.45, 0, 0.5, 0.1, 22.8, F.stripe, o)
	end
	add(s, 0, 1.45, -11.2, 24.8, 0.1, 0.5, F.stripe, o)
	-- the benches outside the boards (their backs to the field's edge)
	for i, x in { -13.8, 13.8 } do
		local bench = {
			piece = "bench" .. i,
			art = look(s, "RinkBench", x, 0, -3, if x > 0 then 180 else 0, "bench" .. i),
		}
		add(s, x, 0.9, -3, 1.2, 0.3, 6, F.post, bench)
		add(s, x, 0.45, -5.5, 1, 0.9, 0.4, F.post, bench)
		add(s, x, 0.45, -0.5, 1, 0.9, 0.4, F.post, bench)
	end
	-- the skate rack
	local skates = { piece = "skates", art = look(s, "SkateRack", -10, 0, 13.4, 0, "skates") }
	add(s, -10, 1.6, 13.4, 4, 0.3, 0.3, F.post, skates)
	add(s, -11.8, 0.8, 13.4, 0.3, 1.6, 0.3, F.post, skates)
	add(s, -8.2, 0.8, 13.4, 0.3, 1.6, 0.3, F.post, skates)
	for k = 0, 2 do
		add(s, -11 + k * 1.1, 1.1, 13.4, 0.5, 0.8, 0.9, F.board, skates)
	end
	s.points.centre = { 0, 0, 0 }
end

-- Hazel's Sheep Fold (The Sheep Show): a low hurdle pen, a three-step winners' podium at the back, the judges'
-- table with its rosette board, and straw bales.
function BUILD.fold(s: Set)
	railFence(s, 12, 5, F.straw, 2.6, look(s, "FoldHurdles", 0, 0, 0))
	-- the winners' podium: 2nd, 1st, 3rd
	local podium = look(s, "WinnersPodium", 0, 0, -9, 0, "podium")
	for i, p in { { -3, 1.2 }, { 0, 1.8 }, { 3, 0.8 } } do
		add(
			s,
			p[1],
			p[2] / 2,
			-9,
			3,
			p[2],
			3,
			if i == 2 then { 230, 190, 60 } else F.board,
			{ piece = "podium", art = podium }
		)
	end
	-- the judges' table and rosette board
	local judges = { piece = "judges", art = look(s, "JudgesTable", 8, 0, -6, 0, "judges") }
	add(s, 8, 1.4, -6, 4, 0.3, 2, F.post, judges)
	add(s, 6.4, 0.7, -6, 0.3, 1.4, 1.6, F.post, judges)
	add(s, 9.6, 0.7, -6, 0.3, 1.4, 1.6, F.post, judges)
	add(s, 8, 3.2, -7.6, 4, 2.6, 0.3, F.canvas, judges)
	for k, col in { { 60, 110, 200 }, { 200, 50, 60 }, { 250, 210, 40 } } do
		add(
			s,
			6.8 + (k - 1) * 1.2,
			3.5,
			-7.4,
			0.9,
			0.9,
			0.9,
			col,
			{ shape = "ball", piece = "judges", art = judges.art }
		)
	end
	-- straw bales (square)
	for i, p in { { -9, 2 }, { -9, 5 }, { -6.5, 9 } } do
		local bale = look(s, "StrawBale", p[1], 0, p[2], 0, "bale" .. i)
		add(s, p[1], 0.75, p[2], 3, 1.5, 2, F.straw, { mat = "Fabric", piece = "bale" .. i, art = bale })
	end
	s.points.ring = { 0, 0, 0 }
	s.points.podium = { 0, 0, -9 }
end

-- The County Fair (The County Fair): a striped prize booth at the back, a ring-toss stand of bottles, a
-- bunting line on two poles over the middle and a prize table of pies.
function BUILD.fair(s: Set)
	-- the prize booth: a counter, two posts and a striped awning
	local booth = { piece = "booth", art = look(s, "PrizeBooth", 0, 0, -11, 0, "booth") }
	add(s, 0, 1.2, -11, 10, 2.4, 2, F.canvas, booth)
	add(s, -4.8, 3, -12, 0.5, 6, 0.5, F.post, booth)
	add(s, 4.8, 3, -12, 0.5, 6, 0.5, F.post, booth)
	for k = 0, 4 do
		add(s, -4 + k * 2, 6.2, -11.2, 2, 0.4, 3.4, if k % 2 == 0 then F.stripe else F.canvas, {
			piece = "booth",
			tilt = 10,
			art = booth.art,
		})
	end
	-- the ring toss: a table and a grid of bottles
	local toss = look(s, "RingToss", -9, 0, 0, 0, "toss")
	add(s, -9, 1, 0, 4, 2, 4, F.stripe, { piece = "toss", art = toss })
	for i = 0, 2 do
		for j = 0, 2 do
			add(s, -10.2 + i * 1.2, 2.5, -1.2 + j * 1.2, 0.5, 1, 0.5, { 90, 170, 110 }, {
				mat = "Glass",
				alpha = 0.2,
				piece = "toss",
				art = toss,
			})
		end
	end
	-- the pie table
	local pies = { piece = "pies", art = look(s, "PieTable", 9, 0, 0, 0, "pies") }
	add(s, 9, 1, 0, 4, 0.3, 6, F.board, pies)
	add(s, 7.6, 0.5, -2.6, 0.3, 1, 0.3, F.post, pies)
	add(s, 10.4, 0.5, 2.6, 0.3, 1, 0.3, F.post, pies)
	for k = 0, 2 do
		add(
			s,
			9,
			1.35,
			-2 + k * 2,
			0.4,
			1.4,
			1.4,
			{ 210, 150, 80 },
			{ shape = "cylinder", upright = true, piece = "pies", art = pies.art }
		)
	end
	-- the bunting poles and line
	local bunting = look(s, "FairBunting", 0, 0, 6)
	add(s, -13, 4.5, 6, 0.5, 9, 0.5, F.post, { art = bunting })
	add(s, 13, 4.5, 6, 0.5, 9, 0.5, F.post, { art = bunting })
	add(s, 0, 8.6, 6, 26, 0.15, 0.15, F.post, { ghost = true, art = bunting })
	for k = 0, 8 do
		add(
			s,
			-11 + k * 2.75,
			8,
			6,
			1.2,
			1,
			0.1,
			if k % 3 == 0 then F.stripe elseif k % 3 == 1 then { 250, 210, 40 } else { 60, 110, 200 },
			{
				ghost = true,
				art = bunting,
			}
		)
	end
	s.points.booth = { 0, 0, -11 }
end

-- Is this a set name?
function SideQuestSets.known(id: any): boolean
	return type(id) == "string" and BUILD[id] ~= nil
end

local cache: { [string]: Set } = {}

-- A set's boxes, breakable pieces and spots (the same every call; callers must not change it)
function SideQuestSets.build(id: string): Set
	local hit = cache[id]
	if hit then
		return hit
	end
	local s: Set = { boxes = {}, pieces = {}, points = {}, lists = {}, art = {} }

	BUILD[id](s)
	-- each piece's hit sphere: round the middle of its boxes, out to their far corners
	local sums: { [string]: { number } } = {}
	for _, b in s.boxes do
		if b.piece then
			local t = sums[b.piece]
				or { 0, 0, 0, 0, math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge }
			t[1] += b.x
			t[2] += b.y
			t[3] += b.z
			t[4] += 1
			local h = math.max(b.sx, b.sy, b.sz) / 2
			t[5], t[6] = math.min(t[5], b.x - h), math.max(t[6], b.x + h)
			t[7], t[8] = math.min(t[7], b.y - h), math.max(t[8], b.y + h)
			t[9], t[10] = math.min(t[9], b.z - h), math.max(t[10], b.z + h)
			sums[b.piece] = t
		end
	end
	for pid, t in sums do
		local cx, cy, cz = (t[5] + t[6]) / 2, (t[7] + t[8]) / 2, (t[9] + t[10]) / 2
		local r = math.max(t[6] - t[5], t[8] - t[7], t[10] - t[9]) / 2
		s.pieces[pid] = { x = cx, y = cy, z = cz, r = math.max(3, math.min(r, 14)) }
	end
	cache[id] = s
	return s
end

-- The footprint half-width a box covers (a tilted or round box by its largest side)
local function reach(b: Box): (number, number)
	if b.tilt or b.shape then
		local m = math.max(b.sx, b.sy, b.sz) / 2
		return m, m
	end
	return b.sx / 2, b.sz / 2
end

-- Problems with a set in an open square of `size` studs (empty when it is fine): every box inside the
-- square's middle, clear of its own benches and planters (CityLayout openBlock: at size / 2 - 16), under the
-- part budget, and each breakable piece with at least one box
function SideQuestSets.check(Config: any, id: string, size: number): { string }
	local bad = {}
	if not SideQuestSets.known(id) then
		return { "unknown set " .. tostring(id) }
	end
	local s = SideQuestSets.build(id)
	local S = Config.SideQuests.sets
	if #s.boxes > S.parts then
		table.insert(bad, string.format("%s: %d parts (budget %d)", id, #s.boxes, S.parts))
	end
	local inner = size / 2 - 16 - S.clear -- the bench and planter ring, less a walkway
	for i, b in s.boxes do
		local hx, hz = reach(b)
		if math.abs(b.x) + hx > inner or math.abs(b.z) + hz > inner then
			table.insert(bad, string.format("%s box %d reaches the square's benches", id, i))
		end
		local hy = if b.upright then b.sx / 2 else b.sy / 2
		if b.y - hy < -0.01 and not b.tilt then
			table.insert(bad, string.format("%s box %d is under the paving", id, i))
		end
		if b.sign and (#b.sign > 24 or string.find(b.sign, "%", 1, true)) then
			table.insert(bad, string.format("%s box %d sign", id, i))
		end
	end
	return bad
end

-- The middle a field set keeps clear for its giver (studs round 0, 0)
SideQuestSets.FIELD_CLEAR = 5
SideQuestSets.FIELD_SIGN_Z = 14 -- the site sign's spot at the front (+z) edge, posts 7 studs either side
SideQuestSets.FIELDS = { paddock = true, rink = true, fold = true, fair = true }

-- Problems with a field set on a crop field `w` by `d` studs (the smallest the site's lots come): every box
-- on the field, above the soil, a clear middle for the giver (flat ghost floors may cross it), under the part
-- budget, signs short
function SideQuestSets.checkField(Config: any, id: string, w: number, d: number): { string }
	local bad = {}
	if not SideQuestSets.FIELDS[id] then
		return { "not a field set " .. tostring(id) }
	end
	local s = SideQuestSets.build(id)
	local S = Config.SideQuests.sets
	if #s.boxes > S.parts then
		table.insert(bad, string.format("%s: %d parts (budget %d)", id, #s.boxes, S.parts))
	end
	local c = SideQuestSets.FIELD_CLEAR
	for i, b in s.boxes do
		local hx, hz = reach(b)
		if b.tilt and not b.shape then -- tilted about x: its width stays, its depth swings within its larger side
			hx, hz = b.sx / 2, math.max(b.sy, b.sz) / 2
		end
		if math.abs(b.x) + hx > w / 2 or math.abs(b.z) + hz > d / 2 then
			table.insert(bad, string.format("%s box %d leaves the field", id, i))
		end
		local hy = if b.upright then b.sx / 2 else b.sy / 2
		if b.y - hy < -0.01 and not b.tilt then
			table.insert(bad, string.format("%s box %d is under the soil", id, i))
		end
		local flat = b.ghost and (if b.upright then b.sx else b.sy) <= 0.25
		if not flat and math.abs(b.x) - hx < c and math.abs(b.z) - hz < c then
			table.insert(bad, string.format("%s box %d stands in the giver's middle", id, i))
		end
		if b.sign and (#b.sign > 24 or string.find(b.sign, "%", 1, true)) then
			table.insert(bad, string.format("%s box %d sign", id, i))
		end
	end
	return bad
end

return SideQuestSets
