--!strict
-- The Harbor: container terminals, gantry cranes and ships on the Bay.
-- GREYBOX (2026-12-25): sizes, streets and heights only, to judge the 3x map against how heroes move.

local Rng = if script then require(script.Parent.Parent.Rng) else (require :: any)("../Rng")
local BoxKit = if script then require(script.Parent.Parent.BoxKit) else (require :: any)("../BoxKit")
local box = BoxKit.box

local Harbor = {}

function Harbor.build(Config: any, clear: { BoxKit.Circle }): any
	local d = Config.City.districts.Harbor
	local gy = Config.City.ground.y
	local boxes: { BoxKit.Box } = {}
	local spots = {}
	local rng = Rng.new(20261228)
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
		box(boxes, "building", x, y + h / 2, z, sx, h, sz, color).grp = "Ha" .. n
	end
	local w = Config.City.bay.rects[1]
	for _, r in
		BoxKit.around(d.minX, d.minZ, d.maxX, d.maxZ, { x0 = w.minX, z0 = w.minZ, x1 = w.maxX, z1 = w.maxZ })
	do
		ground("plaza", r.x0, r.z0, r.x1, r.z1, "concrete")
	end
	for x = d.minX + 60, d.maxX - 60, 44 do
		for z = d.minZ + 60, w.minZ - 90, 40 do
			if rng:chance(0.7) then
				local n2 = rng:int(1, 5)
				box(boxes, "prop", x, gy + n2 * 4.5, z, 20, n2 * 9, 32, "containerA")
			end
		end
	end
	for k = 0, 5 do
		local x = w.minX + 120 + k * 260
		for _, s in { -30, 30 } do
			box(boxes, "prop", x + s, gy + 90, w.minZ - 12, 6, 180, 6, "containerC")
		end
		box(boxes, "prop", x, gy + 182, w.minZ + 40, 70, 8, 190, "containerC")
	end
	for k = 0, 2 do
		local x = w.minX + 260 + k * 500
		box(boxes, "prop", x, gy + 14, w.minZ + 60, 380, 34, 64, "steel")
		box(boxes, "prop", x - 140, gy + 62, w.minZ + 60, 46, 62, 56, "white")
	end
	return { boxes = boxes, props = {}, spots = spots }
end

return Harbor
