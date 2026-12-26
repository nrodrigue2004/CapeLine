-- greybox.luau: every big box of a world as plain data, for art/map/greybox.py (the 3x map beside the old one).
--   lune10 run tests/lune10.luau art/map/greybox.luau <out.json>
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local Config = require("../../src/config")
local WorldMap = require("../../src/shared/WorldMap")
local world = WorldMap.build(Config, 202652)
local out = {}
local KINDS = { building = 1, tier = 1, road = 2, sidewalk = 3, plaza = 3, grass = 4, sand = 5, water = 6, ground = 4, prop = 7, field = 8, crop = 8, roof = 1, park = 4, rock = 7 }
local function add(b, zone)
	local k = KINDS[b.kind]
	if not k or b.ghost and k ~= 8 then
		return
	end
	if k == 7 and b.sx * b.sy * b.sz < 900 then
		return
	end
	if b.color == "leaf" then
		k = 9
	elseif b.color == "water" or b.color == "sea" then
		k = 6
	end
	local r = function(v)
		return math.floor(v * 10 + 0.5) / 10
	end
	table.insert(out, { k, r(b.cx), r(b.cy), r(b.cz), r(b.sx), r(b.sy), r(b.sz), if b.shape == "cylinder" then 1 elseif b.shape == "ball" then 2 else 0, b.ry or 0 })
end
for _, l in { world.baseBoxes, world.hubBoxes } do
	for _, b in l do
		add(b)
	end
end
for _, p in world.tilePlans do
	for _, b in p.boxes do
		add(b)
	end
end
for _, lm in world.landmarks do
	for _, b in lm.boxes do
		add(b)
	end
end
local districts = {}
for id, d in Config.City.districts do
	districts[id] = { d.minX, d.minZ, d.maxX, d.maxZ }
end
fs.writeFile(process.args[1], serde.encode("json", { half = Config.City.mapSize / 2, boxes = out, districts = districts, basin = Config.City.docks.basin, bay = Config.City.bay and Config.City.bay.rects or {}, park = Config.City.park }))
print(#out)
