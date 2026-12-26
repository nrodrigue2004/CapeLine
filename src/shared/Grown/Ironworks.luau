--!strict
-- The Ironworks: furnaces, stacks, conveyors and tank farms.
-- GREYBOX (2026-12-25): sizes, streets and heights only, to judge the 3x map against how heroes move.

local Rng = if script then require(script.Parent.Parent.Rng) else (require :: any)("../Rng")
local BoxKit = if script then require(script.Parent.Parent.BoxKit) else (require :: any)("../BoxKit")
local box = BoxKit.box

local Ironworks = {}

function Ironworks.build(Config: any, clear: { BoxKit.Circle }): any
	local d = Config.City.districts.Ironworks
	local gy = Config.City.ground.y
	local boxes: { BoxKit.Box } = {}
	local spots = {}
	local rng = Rng.new(20261229)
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
		box(boxes, "building", x, y + h / 2, z, sx, h, sz, color).grp = "Ir" .. n
	end
	ground("plaza", d.minX, d.minZ, d.maxX, d.maxZ, "concrete")
	for x = d.minX + 130, d.maxX - 130, 240 do
		for z = d.minZ + 110, d.maxZ - 110, 200 do
			local k = rng:next()
			if k < 0.4 then
				body(x, z, 190, math.floor(rng:range(50, 90)), 120, "steel")
			elseif k < 0.7 then
				for i = -1, 1 do
					box(boxes, "prop", x + i * 60, gy + 26, z, 50, 52, 50, "white", { shape = "cylinder" })
				end
			else
				body(x, z, 90, 120, 90, "foundry")
				for i = -1, 1, 2 do
					box(boxes, "prop", x + i * 66, gy + 120, z, 22, 240, 22, "brick", { shape = "cylinder" })
				end
			end
		end
	end
	return { boxes = boxes, props = {}, spots = spots }
end

return Ironworks
