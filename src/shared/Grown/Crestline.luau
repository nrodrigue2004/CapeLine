--!strict
-- Crestline: the rich hillside, terraces and mansions over the city.
-- GREYBOX (2026-12-25): sizes, streets and heights only, to judge the 3x map against how heroes move.

local Rng = if script then require(script.Parent.Parent.Rng) else (require :: any)("../Rng")
local BoxKit = if script then require(script.Parent.Parent.BoxKit) else (require :: any)("../BoxKit")
local box = BoxKit.box

local Crestline = {}

function Crestline.build(Config: any, clear: { BoxKit.Circle }): any
	local d = Config.City.districts.Crestline
	local gy = Config.City.ground.y
	local boxes: { BoxKit.Box } = {}
	local spots = {}
	local rng = Rng.new(20261230)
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
		box(boxes, "building", x, y + h / 2, z, sx, h, sz, color).grp = "Cr" .. n
	end
	local steps, rise = 7, 34
	for k = 1, steps do
		local inset = (k - 1) * 90
		local x0, x1 = d.minX + inset, d.maxX - inset * 0.4
		local z0, z1 = d.minZ + inset * 0.3, d.maxZ - inset
		box(
			boxes,
			"grass",
			(x0 + x1) / 2,
			gy + (k - 0.5) * rise,
			(z0 + z1) / 2,
			x1 - x0,
			rise,
			z1 - z0,
			"grass"
		)
	end
	for k = 1, steps do
		local inset = (k - 1) * 90
		for x = d.minX + inset + 130, d.maxX - inset * 0.4 - 90, 170 do
			body(
				x,
				d.maxZ - inset - 46,
				rng:range(60, 90),
				math.floor(rng:range(22, 40)),
				46,
				"white",
				gy + k * rise
			)
		end
	end
	return { boxes = boxes, props = {}, spots = spots }
end

return Crestline
