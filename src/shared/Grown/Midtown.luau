--!strict
-- Midtown: the glass canyon west of the park and Uptown. 180-stud blocks, wide avenues, supertalls.
-- GREYBOX (2026-12-25): sizes, streets and heights only, to judge the 3x map against how heroes move.

local Rng = if script then require(script.Parent.Parent.Rng) else (require :: any)("../Rng")
local BoxKit = if script then require(script.Parent.Parent.BoxKit) else (require :: any)("../BoxKit")
local box = BoxKit.box

local Midtown = {}

function Midtown.build(Config: any, clear: { BoxKit.Circle }): any
	local d = Config.City.districts.Midtown
	local gy = Config.City.ground.y
	local boxes: { BoxKit.Box } = {}
	local spots = {}
	local rng = Rng.new(20261226)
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
		box(boxes, "building", x, y + h / 2, z, sx, h, sz, color).grp = "Mi" .. n
	end
	ground("road", d.minX, d.minZ, d.maxX, d.maxZ, "road")
	local block, street = 160, 56
	for x0 = d.minX + street / 2, d.maxX - block, block + street do
		for z0 = d.minZ + street / 2, d.maxZ - block, block + street do
			box(boxes, "sidewalk", x0 + block / 2, gy + 0.4, z0 + block / 2, block, 0.8, block, "sidewalk")
			if rng:chance(0.45) then
				local s = rng:range(84, 110)
				body(x0 + block / 2, z0 + block / 2, s, math.floor(rng:range(420, 700)), s, "glass")
			else
				for _, o in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
					local s = rng:range(52, 66)
					body(
						x0 + block / 2 + o[1] * 38,
						z0 + block / 2 + o[2] * 38,
						s,
						math.floor(rng:range(120, 380)),
						s,
						"steel"
					)
				end
			end
		end
	end
	return { boxes = boxes, props = {}, spots = spots }
end

return Midtown
