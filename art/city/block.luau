-- block.luau: writes a piece of the dressed city (Config.City.kit) as JSON for art/blender/block.py's preview,
-- straight from the game's own layout (WorldMap.build), so the render is what players see once nate has
-- uploaded the textures and imported Art.Street.
-- Run: lune run art/city/block.luau [area]   (area: Downtown (default, the kit's preview block), DowntownWide (the
-- whole grown Downtown), Uptown, Docks, OldTown, Suburbs; writes art/export/city/<area>.json, Downtown as
-- block.json)
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Config = require("../../src/config")
local WorldMap = require("../../src/shared/WorldMap")

local area = process.args[1] or "Downtown"
local world = WorldMap.build(Config, 202647, { props = true })
local C = Config.City
local gy = C.ground.y

-- each area: the window (x0, z0, x1, z1) and the cameras (from, to, lens) in Roblox (x, y, z)
local t = C.downtown
local d = C.districts.Downtown
local pitch = t.block + t.street
-- the preview block counts from the first 700 x 700 (the plaza's block is its middle), so growing Downtown never
-- moves it
local core = t.core or d
local nx = math.floor((core.maxX - core.minX) / pitch)
local nz = math.floor((core.maxZ - core.minZ) / pitch)
local o = C.kit.previewBlock
local bx, bz = math.ceil(nx / 2) + o[1], math.ceil(nz / 2) + o[2]
local minX = core.minX + t.street / 2 + (bx - 1) * pitch
local minZ = core.minZ + t.street / 2 + (bz - 1) * pitch
local b = C.docks.basin
local u = C.districts.Uptown
local AREAS = {
	Downtown = {
		window = { minX - 180, minZ - 180, minX + t.block + 180, minZ + t.block + 180 },
		cams = {
			street = {
				{ minX - t.street * 0.35, gy + 6.5, minZ - t.street * 0.55 },
				{ minX + t.block * 0.55, gy + 22, minZ + 6 },
				24,
			},
			air = {
				{ minX + t.block * 0.5 - 260, gy + 400, minZ - 280 },
				{ minX + t.block * 0.5, gy + 10, minZ + t.block * 0.5 },
				30,
			},
		},
		file = "block",
	},
	Docks = {
		window = { 250, 380, 640, 800 },
		cams = {
			street = { { 437, gy + 6, 592 }, { 330, gy + 14, 546 }, 22 },
			air = { { 520, gy + 80, 660 }, { 380, gy + 12, 545 }, 26 },
		},
	},
	OldTown = {
		window = { 100, -600, 450, -250 },
		cams = {
			street = { { 196, gy + 6, -553 }, { 300, gy + 15, -528 }, 22 },
			air = { { 160, gy + 170, -620 }, { 290, gy + 10, -440 }, 30 },
		},
	},
	-- the whole grown Downtown and its skyline from the north-east, the north open square in front (2026-11-17)
	-- 2026-11-19 (pt-city): 980 x 1,120 now, from the north-east and from the south-west (the new blocks)
	DowntownWide = {
		window = { d.minX - 40, d.minZ - 40, d.maxX + 40, d.maxZ + 40 },
		cams = {
			air = { { 200, gy + 640, -1180 }, { -540, gy + 120, 40 }, 28 },
			south = { { -1500, gy + 520, 1180 }, { -560, gy + 140, 120 }, 28 },
			top = {
				{ (d.minX + d.maxX) / 2, gy + 2600, (d.minZ + d.maxZ) / 2 + 1 },
				{ (d.minX + d.maxX) / 2, gy, (d.minZ + d.maxZ) / 2 },
				24,
			},
		},
	},
	-- street level in the new south-west blocks: awnings, news boxes, perches up the towers (pt-city)
	DowntownSW = {
		window = { d.minX - 40, d.maxZ - 420, d.minX + 420, d.maxZ + 40 },
		cams = {
			-- down the street between the west column and the next (x -890), north from the south edge
			street = { { d.minX + 146, gy + 7, d.maxZ - 6 }, { d.minX + 128, gy + 20, d.maxZ - 150 }, 22 },
			awning = { { d.minX + 128, gy + 8, d.maxZ - 112 }, { d.minX + 161, gy + 11, d.maxZ - 90 }, 26 },
			roofs = { { d.minX - 160, gy + 330, d.maxZ + 160 }, { d.minX + 150, gy + 60, d.maxZ - 170 }, 30 },
		},
	},
	-- Uptown (PLACEHOLDER NAME), the second business district north of the hub
	Uptown = {
		window = { u.minX - 60, u.minZ - 60, u.maxX + 60, u.maxZ + 60 },
		cams = {
			street = { { -403, gy + 6, -905 }, { -360, gy + 16, -1060 }, 22 },
			air = { { -1180, gy + 520, -520 }, { -470, gy + 170, -1170 }, 28 },
			green = { { -380, gy + 30, -1120 }, { -282, gy + 22, -1222 }, 24 },
			top = {
				{ (u.minX + u.maxX) / 2, gy + 2000, (u.minZ + u.maxZ) / 2 + 1 },
				{ (u.minX + u.maxX) / 2, gy, (u.minZ + u.maxZ) / 2 },
				24,
			},
		},
	},
	-- hero-hall (2026-11-21): Crane's Hero Hall and the hub plaza round it, from the front (the canopy door) and
	-- the air; HeroHallCut lifts off the front wall and the tower over the base so both floors show like a doll's
	-- house (Shared.HallLayout)
	HeroHall = {
		window = { -470, -70, -330, 70 },
		cams = {
			front = { { -400 + 30, gy + 9, -78 }, { -400, gy + 12, -20 }, 22 },
			air = { { -400 - 120, gy + 140, -150 }, { -400, gy + 10, 0 }, 28 },
			roof = { { -400 + 60, gy + 660, -110 }, { -400, gy + 636, -30 }, 24 },
		},
	},
	HeroHallCut = {
		window = { -430, -30, -370, 30 },
		cut = true,
		cams = {
			lobby = { { -400 + 6, gy + 14, -62 }, { -400, gy + 8, 0 }, 18 },
			training = { { -400 + 6, gy + 36, -60 }, { -400, gy + 30, 4 }, 18 },
		},
	},
	Suburbs = {
		window = { -1400, -300, -900, 200 },
		cams = {
			street = { { -1142, gy + 6, -150 }, { -1185, gy + 9, -60 }, 22 },
			air = { { -1250, gy + 170, -260 }, { -1150, gy, -40 }, 30 },
		},
	},
}
-- any other window (2026-12-25, the 3x map's districts): <area> <spec.json>, the spec { window = [x0, z0, x1, z1],
-- cams = { name = [[x, y, z], [x, y, z], lens] } } (from, to; Roblox studs)
local spec = process.args[2]
local a = if spec then serde.decode("json", fs.readFile(spec)) else AREAS[area]
assert(a, "unknown area " .. area)
local w = a.window
local function inside(x: number, z: number, pad: number): boolean
	return x > w[1] - pad and x < w[3] + pad and z > w[2] - pad and z < w[4] + pad
end

local out = { area = area, window = w, cams = a.cams, boxes = {}, props = {}, ground = gy }
local function add(list: { any })
	for _, bx2 in list do
		local cut = a.cut
			and (
				((bx2.hall == "wall" or bx2.hall == "glass" or bx2.hall == "lining") and bx2.cz < -20)
				or (bx2.kind == "beacon" and bx2.sy > 100)
				or bx2.kind == "band"
				or (bx2.hall == "canopy")
			)
		if
			not cut
			and inside(bx2.cx, bx2.cz, math.max(bx2.sx, bx2.sz) / 2)
			and not (bx2.plain and bx2.kit == nil)
		then
			if bx2.art then
				-- the server builds its Art.Street meshes in its place (pt-city): render those
				local a = bx2.art
				table.insert(
					out.props,
					{ name = a.name, x = a.x, y = a.y, z = a.z, ry = a.ry, tint = a.tint }
				)
			else
				table.insert(out.boxes, bx2)
			end
		end
	end
end
add(world.hubBoxes)
for _, plan in world.tilePlans do
	add(plan.boxes)
end
for _, lm in world.landmarks do
	add(lm.boxes)
end
for _, bb in world.baseBoxes do
	if (bb.kind == "road" or bb.kind == "sand") and inside(bb.cx, bb.cz, math.max(bb.sx, bb.sz) / 2) then
		table.insert(out.boxes, bb)
	end
end
for _, p in world.props do
	if inside(p.x, p.z, 0) then
		table.insert(out.props, p)
	end
end
if area == "Docks" then
	out.water = { b.minX, b.minZ, b.maxX, b.maxZ }
end
-- the Bay's Terrain water, and the sea past the map's edge
out.waters = {}
for _, r in C.bay.rects do
	if w[1] < r.maxX and w[3] > r.minX and w[2] < r.maxZ and w[4] > r.minZ then
		table.insert(out.waters, { r.minX, r.minZ, r.maxX, r.maxZ })
	end
end
local edge = C.mapSize / 2
if w[4] > edge then
	table.insert(out.waters, { -edge, edge, edge, edge + 2000 })
end
-- what the render needs from Config: palette, prop looks, tinted fronts and tile sizes
out.palette = C.palette
out.looks = {}
for name, def in C.kit.props do
	out.looks[name] = def.pieces
end
out.tinted = {}
for name, v in C.kit.tinted do
	out.tinted[name] = v ~= nil
end
out.studsPerTile = C.kit.studsPerTile
fs.writeFile("art/export/city/" .. (a.file or area) .. ".json", serde.encode("json", out))
print(area, #out.boxes, "boxes", #out.props, "props")
