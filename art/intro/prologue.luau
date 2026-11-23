-- prologue.luau: the Ceremony prologue's set as data for art/blender/prologue_film.py (EL 831, Lane B 2026-11-23:
-- nate picked "Pre-rendered video" for the prologue). Straight from the game: the test seed's world (WorldMap) with
-- the city kit's boxes and street props round the route (as art/city/block.luau writes them for block.py), and the
-- prologue's own route (OpeningPlan.route, as OpeningService picks it): the Hall, the stage, Crane, the three fakes,
-- the scanner, the crowd, the hero's start, the street run, the spark point, the kid, the rooftop row, the subway
-- steps and the billboard.
-- Run: lune run art/intro/prologue.luau [rng seed]   (writes art/export/city/Prologue.json)
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Config = require("../../src/config")
local WorldMap = require("../../src/shared/WorldMap")
local OpeningPlan = require("../../src/shared/OpeningPlan")
local Rng = require("../../src/shared/Rng")

local seed = tonumber(process.args[1] or "831") or 831
local world = WorldMap.build(Config, 202647, { props = true })
local route = OpeningPlan.route(Config, world, Rng.new(seed))
assert(route, "no prologue route for seed " .. seed)
local C = Config.City
local gy = C.ground.y

-- the window: every route point, 200 studs round
local pts = { route.hall, route.stage, route.start, route.spark, route.kid, route.entrance }
for _, r in route.roofs do
	table.insert(pts, r)
end
local w = { math.huge, math.huge, -math.huge, -math.huge }
for _, p in pts do
	w[1], w[2] = math.min(w[1], p[1]), math.min(w[2], p[3])
	w[3], w[4] = math.max(w[3], p[1]), math.max(w[4], p[3])
end
w = { w[1] - 200, w[2] - 200, w[3] + 200, w[4] + 200 }
local function inside(x: number, z: number, pad: number): boolean
	return x > w[1] - pad and x < w[3] + pad and z > w[2] - pad and z < w[4] + pad
end

local out = { area = "Prologue", window = w, cams = {}, boxes = {}, props = {}, ground = gy, route = route }
local function add(list: { any })
	for _, b in list do
		if inside(b.cx, b.cz, math.max(b.sx, b.sz) / 2) and not (b.plain and b.kit == nil) then
			if b.art then
				local a = b.art
				table.insert(out.props, { name = a.name, x = a.x, y = a.y, z = a.z, ry = a.ry, tint = a.tint })
			else
				table.insert(out.boxes, b)
			end
		end
	end
end
add(world.hubBoxes)
for _, plan in world.tilePlans do
	add(plan.boxes)
end
for _, bb in world.baseBoxes do
	if bb.kind == "road" and inside(bb.cx, bb.cz, math.max(bb.sx, bb.sz) / 2) then
		table.insert(out.boxes, bb)
	end
end
for _, p in world.props do
	if inside(p.x, p.z, 0) then
		table.insert(out.props, p)
	end
end
-- the buildings the chase runs over (their roofs and sizes) for the film's hops
out.buildings = {}
for _, b in world.buildings do
	if inside(b.x, b.z, 0) then
		table.insert(out.buildings, { id = b.id, x = b.x, z = b.z, sx = b.sx, sz = b.sz, top = b.top, base = b.base })
	end
end
local O = Config.Story.opening
out.plaza = O.plaza
out.lodestar = O.lodestar.look
out.beacon = C.downtown.beacon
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
fs.writeFile("art/export/city/Prologue.json", serde.encode("json", out))
print("Prologue", seed, #out.boxes, "boxes", #out.props, "props", #route.roofs, "roofs")
for k, v in route do
	if type(v) == "table" and type(v[1]) == "number" then
		print(k, table.concat(v, ", "))
	end
end
