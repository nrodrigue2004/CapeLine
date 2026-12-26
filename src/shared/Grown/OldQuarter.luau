--!strict
-- The Old Quarter: cramped lanes, courtyards and roofs a leap apart.
-- GREYBOX (2026-12-25): sizes, streets and heights only, to judge the 3x map against how heroes move.

local Rng = if script then require(script.Parent.Parent.Rng) else (require :: any)("../Rng")
local BoxKit = if script then require(script.Parent.Parent.BoxKit) else (require :: any)("../BoxKit")
local box = BoxKit.box

local OldQuarter = {}

function OldQuarter.build(Config: any, clear: { BoxKit.Circle }): any
	local d = Config.City.districts.OldQuarter
	local gy = Config.City.ground.y
	local boxes: { BoxKit.Box } = {}
	local spots = {}
	local rng = Rng.new(20261227)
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
		box(boxes, "building", x, y + h / 2, z, sx, h, sz, color).grp = "Ol" .. n
	end
	ground("road", d.minX, d.minZ, d.maxX, d.maxZ, "slate")
	local x = d.minX + 6
	while x < d.maxX - 40 do
		local w = rng:range(44, 78)
		local z = d.minZ + 6
		while z < d.maxZ - 40 do
			local h = rng:range(40, 76)
			body(
				x + w / 2,
				z + h / 2,
				w,
				math.floor(rng:range(28, 74)),
				h,
				if rng:chance(0.6) then "brick" else "sand"
			)
			z += h + rng:range(9, 16)
		end
		x += w + rng:range(10, 18)
	end
	return { boxes = boxes, props = {}, spots = spots }
end

return OldQuarter
