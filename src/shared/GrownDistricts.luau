--!strict
-- GrownDistricts: the districts the 3x map added (nate 2026-12-25: "Let's do 3x our map", "I want all the districts"):
-- Midtown, the Old Quarter, the Harbor, the Ironworks, Crestline and the Boardwalk. Each is its own pure module in
-- Shared/Grown, `build(Config, clear) -> { boxes, props, spots }`, inside its Config.City.districts rectangle and from a
-- fixed seed (never the week's). This module joins them to the world: every box goes to the 100-stud tile its building
-- (Box.grp) or itself stands on, so CityBuilder makes them in batches, they stream as tile models, and
-- WorldMap.outskirtsBuildings makes every plain body wreckable.

local BoxKit = if script then require(script.Parent.BoxKit) else (require :: any)("./BoxKit")
local CityKit = if script then require(script.Parent.CityKit) else (require :: any)("./CityKit")

local GrownDistricts = {}

type Box = BoxKit.Box
export type Spot = { x: number, y: number, z: number }
export type District = {
	boxes: { Box },
	props: { CityKit.Prop },
	spots: { [string]: Spot }, -- named places (landmark tops, doors, race starts), unique across the whole map
}
export type Plan = { tx: number, tz: number, boxes: { Box }, district: string }

local MODULES: { [string]: any } = {}
local function module(id: string): any
	if not MODULES[id] then
		MODULES[id] = if script
			then require((script.Parent :: any).Grown:FindFirstChild(id))
			else (require :: any)("./Grown/" .. id)
	end
	return MODULES[id]
end

function GrownDistricts.district(Config: any, id: string, clear: { BoxKit.Circle }): District
	return module(id).build(Config, clear)
end

function GrownDistricts.props(Config: any, id: string, clear: { BoxKit.Circle }): { CityKit.Prop }
	local d = GrownDistricts.district(Config, id, clear)
	for _, p in d.props do
		p.d = id
	end
	return d.props
end

-- Split a district's boxes over the tiles: a building's boxes stay together on the tile of its first (its body)
function GrownDistricts.split(Config: any, id: string, boxes: { Box }): { Plan }
	local city = Config.City
	local half, size = city.mapSize / 2, city.tile
	local at: { [string]: Plan } = {}
	local home: { [string]: Plan } = {}
	local out: { Plan } = {}
	-- a flat wider than a part can be (2,048 studs) is laid in pieces
	local list: { Box } = {}
	for _, b in boxes do
		local nx, nz = math.ceil(b.sx / 1600), math.ceil(b.sz / 1600)
		if nx * nz <= 1 then
			table.insert(list, b)
		else
			for i = 1, nx do
				for j = 1, nz do
					local p = table.clone(b)
					p.sx, p.sz = b.sx / nx, b.sz / nz
					p.cx = b.cx - b.sx / 2 + (i - 0.5) * p.sx
					p.cz = b.cz - b.sz / 2 + (j - 0.5) * p.sz
					table.insert(list, p)
				end
			end
		end
	end
	for _, b in list do
		local plan = b.grp and home[b.grp]
		if not plan then
			-- (a pier over the sea belongs to the shore tile it starts from)
			local last = Config.World.tiles - 1
			local tx = math.clamp(math.floor((b.cx + half) / size), 0, last)
			local tz = math.clamp(math.floor((b.cz + half) / size), 0, last)
			local key = tx .. ":" .. tz
			plan = at[key]
			if not plan then
				plan = { tx = tx, tz = tz, boxes = {}, district = id }
				at[key] = plan :: Plan
				table.insert(out, plan :: Plan)
			end
			if b.grp then
				home[b.grp] = plan :: Plan
			end
		end
		table.insert((plan :: Plan).boxes, b)
	end
	return out
end

function GrownDistricts.build(
	Config: any,
	clear: { BoxKit.Circle }
): { plans: { Plan }, props: { CityKit.Prop }, spots: { [string]: Spot } }
	local plans: { Plan }, props: { CityKit.Prop }, spots: { [string]: Spot } = {}, {}, {}
	for _, id in Config.City.grown or {} do
		local d = GrownDistricts.district(Config, id, clear)
		for _, p in GrownDistricts.split(Config, id, d.boxes) do
			table.insert(plans, p)
		end
		for _, p in d.props do
			p.d = id
			table.insert(props, p)
		end
		for k, v in d.spots do
			spots[k] = v
		end
		-- the district's fast-travel beacon, on its tallest plain roof when the module names no spot of its own
		if not spots[id .. "Beacon"] then
			local top: Spot? = nil
			for _, b in d.boxes do
				if (b.kind == "building" or b.kind == "prop") and not b.ghost and b.shape == nil then
					local y = b.cy + b.sy / 2
					if not top or y > top.y then
						top = { x = b.cx, y = y, z = b.cz }
					end
				end
			end
			spots[id .. "Beacon"] = top :: Spot
		end
	end
	return { plans = plans, props = props, spots = spots }
end

return GrownDistricts
