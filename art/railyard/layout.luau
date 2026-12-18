-- layout.luau: writes the prologue's rail yard (lane 1 of the subway pocket) as JSON for art/blender/railyard.py's
-- preview, straight from the game's own data (Shared.PocketLayout's yard, Shared.PocketDress's kit looks and
-- dressing, Shared.SetPieceKit's placements), so the render shows the yard as the game builds it: the boxes it
-- keeps in their kit textures and tints, the looks over the boxes they hide, the dressing, lamps and street props.
-- Run: lune run art/railyard/layout.luau   (writes art/export/railyard/layout.json)
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Config = require("../../src/config")
local PocketLayout = require("../../src/shared/PocketLayout")
local PocketDress = require("../../src/shared/PocketDress")

local P = Config.City.palette
local KIND_MAT = { glow = "Neon", plaza = "Pavement", rock = "Slate", sand = "Sand" }

local l = PocketLayout.build(Config, PocketLayout.subwayIndex(Config), "subway")
local dress = PocketDress.apply(Config, l, "subway")
local S = Config.Story.opening.subway
local lane = PocketLayout.lane(Config, 1)
local depth = PocketLayout.yardDepth(Config)
-- the yard's origin: the lane's centre line at the tunnel's end, on the floor (the whole tunnel comes too, so a
-- shot back toward it sees the tunnel and not the sky)
local ox, oy, oz = lane.x, lane.floorY, lane.z1
local function inside(x: number, z: number): boolean
	return math.abs(x - ox) <= S.chamber / 2 + 6 and z <= oz + S.length + 20 and z >= oz - depth - 6
end

local out = {
	boxes = {},
	art = {},
	lights = {},
	props = {},
	yard = {
		width = S.chamber,
		depth = depth,
		wall = S.yard.wall,
		bridge = S.yard.bridge,
		tunnel = { S.width, S.height },
	},
	tiles = Config.City.kit.studsPerTile,
	tinted = Config.City.kit.tinted,
}
local function row(b: any): { [string]: any }
	return {
		at = { b.cx - ox, b.cy - oy, b.cz - oz },
		size = { b.sx, b.sy, b.sz },
		color = P[b.tint or b.color] or P[b.color] or { 200, 0, 200 },
		kit = b.kit,
		mat = b.mat or KIND_MAT[b.kind] or "SmoothPlastic",
		shape = b.shape,
		ry = b.ry,
		tag = b.tag,
		art = b.art,
		glow = b.kind == "glow" or nil,
		sign = b.sign and b.sign.text or nil,
		ink = b.sign and P[b.sign.ink] or nil,
	}
end
for _, b in l.boxes do
	if inside(b.cx, b.cz) then
		table.insert(out.boxes, row(b))
	end
end
for _, b in dress.extras do
	if inside(b.cx, b.cz) then
		local r = row(b)
		r.dress = true
		r.tier = (b :: any).tier
		table.insert(out.boxes, r)
	end
end
for _, li in dress.lights do
	if inside(li.x, li.z) then
		table.insert(
			out.lights,
			{ at = { li.x - ox, li.y - oy, li.z - oz }, color = P[li.color], range = li.range }
		)
	end
end
for _, p in dress.props do
	if inside(p.x, p.z) then
		local def = Config.City.kit.props[p.name]
		local pieces = {}
		for name, v in (def and def.pieces or {}) :: any do
			pieces[name] = { color = v[1], mat = v[2] }
		end
		table.insert(
			out.props,
			{ name = p.name, at = { p.x - ox, p.y - oy, p.z - oz }, ry = p.ry, pieces = pieces }
		)
	end
end
-- the looks, by their index in the layout (a box's `art`)
for i, pl in l.art do
	if not inside(pl.x, pl.z) then
		continue
	end
	table.insert(out.art, {
		i = i,
		look = pl.look,
		at = { pl.x - ox, pl.y - oy, pl.z - oz },
		ry = pl.ry or 0,
		tint = pl.tint,
	})
end
fs.writeDir("art/export/railyard")
fs.writeFile("art/export/railyard/layout.json", serde.encode("json", out, true))
print(
	string.format(
		"rail yard: %d boxes, %d looks, %d lights, %d props",
		#out.boxes,
		#out.art,
		#out.lights,
		#out.props
	)
)
