--!strict
-- The Boardwalk: the beach, its hotels and the pier out over the sea.
-- GREYBOX (2026-12-25): sizes, streets and heights only, to judge the 3x map against how heroes move.

local Rng = if script then require(script.Parent.Parent.Rng) else (require :: any)("../Rng")
local BoxKit = if script then require(script.Parent.Parent.BoxKit) else (require :: any)("../BoxKit")
local box = BoxKit.box

local Boardwalk = {}

function Boardwalk.build(Config: any, clear: { BoxKit.Circle }): any
	local d = Config.City.districts.Boardwalk
	local gy = Config.City.ground.y
	local boxes: { BoxKit.Box } = {}
	local spots = {}
	local rng = Rng.new(20261231)
	local function ground(kind: string, x0: number, z0: number, x1: number, z1: number, color: string)
		box(boxes, kind, (x0 + x1) / 2, gy + 0.15, (z0 + z1) / 2, x1 - x0, 0.3, z1 - z0, color)
	end
	local n = 0
	local function body(x: number, z: number, sx: number, h: number, sz: number, color: string, base: number?)
		if BoxKit.hitsAny(clear, x, z, sx, sz) then
			return
		end
		n += 1
		local y = base or gy
		box(boxes, "building", x, y + h / 2, z, sx, h, sz, color).grp = "Bo" .. n
	end
	ground("sand", d.minX, d.minZ + 420, d.maxX, d.maxZ, "sand")
	ground("road", d.minX, d.minZ, d.maxX, d.minZ + 420, "road")
	for x = d.minX + 70, d.maxX - 70, 130 do
		body(x, d.minZ + 90, 96, math.floor(rng:range(60, 170)), 80, "white")
		body(x, d.minZ + 260, 96, math.floor(rng:range(100, 320)), 90, "sand")
	end
	box(boxes, "prop", 0, gy + 12, d.maxZ + 130, 120, 4, 760, "wood")
	box(boxes, "prop", 0, gy + 110, d.maxZ + 260, 14, 180, 180, "steel", { shape = "ball" })
	return { boxes = boxes, props = {}, spots = spots }
end

return Boardwalk
