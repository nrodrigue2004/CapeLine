--!strict
-- SiteDress (2026-11-23, Lane B, EL 888 "city detail near mission spots"): the city detail round the mission sites'
-- permanent pieces (Shared.MapSites.permanent: Harbour Bridge, Crane Tower, Crane's plant), planned from the pieces'
-- own boxes so it follows them if they move (Config.Life.sites). Pure: Lune checks it. Fx.SiteDress draws it.
-- An item is a box, a ball, a rod (a cylinder from a to b), a sign (a board with fixed text on `faces`) or a flag;
-- `neon` glows (bright after dusk), `light` asks for a PointLight or an upward or downward SpotLight at night,
-- `blink` flashes, `ground` settles its foot on the ground under it (the client's ray). Nothing here collides.

local MapSites = if script then require(script.Parent.MapSites) else (require :: any)("./MapSites")

local SiteDress = {}

export type Item = {
	kind: string, -- "box" | "ball" | "rod" | "sign" | "flag"
	cx: number,
	cy: number,
	cz: number,
	sx: number,
	sy: number,
	sz: number,
	ry: number?,
	a: { number }?, -- a rod's ends
	b: { number }?,
	color: string, -- a Config.Life.sites.colors key (flags: "flag1".."flag3")
	neon: boolean?,
	light: { kind: string, range: number, angle: number? }?,
	blink: boolean?,
	ground: boolean?,
	text: string?,
	faces: { string }?,
}
export type Site = { name: string, x: number, z: number, items: { Item } }

local function box(
	list: { Item },
	kind: string,
	cx,
	cy,
	cz,
	sx,
	sy,
	sz,
	color: string,
	extra: { [string]: any }?
)
	local it: any = { kind = kind, cx = cx, cy = cy, cz = cz, sx = sx, sy = sy, sz = sz, color = color }
	for k, v in extra or {} do
		it[k] = v
	end
	table.insert(list, it)
	return it
end

local function rod(list: { Item }, a: { number }, b: { number }, d: number, color: string)
	table.insert(list, {
		kind = "rod",
		cx = (a[1] + b[1]) / 2,
		cy = (a[2] + b[2]) / 2,
		cz = (a[3] + b[3]) / 2,
		sx = d,
		sy = d,
		sz = d,
		a = a,
		b = b,
		color = color,
	})
end

-- A cable strung through `pts` with a bulb at every inner point (and the end points if `ends`)
local function cable(list: { Item }, pts: { { number } }, _S: any, bulbs: boolean)
	for i = 1, #pts - 1 do
		rod(list, pts[i], pts[i + 1], 0.6, "cable")
	end
	if bulbs then
		for i = 2, #pts - 1 do
			local p = pts[i]
			box(list, "ball", p[1], p[2] - 0.6, p[3], 0.9, 0.9, 0.9, "bulb", { neon = true })
		end
	end
end

-- Points along x from x0 to x1 every `step` studs at z, y from f(t) with t in 0..1
local function span(x0: number, x1: number, z: number, step: number, f: (number) -> number): { { number } }
	local n = math.max(1, math.floor(math.abs(x1 - x0) / step + 0.5))
	local out = {}
	for i = 0, n do
		local t = i / n
		table.insert(out, { x0 + (x1 - x0) * t, f(t), z })
	end
	return out
end

local function bridge(S: any, boxes: { any }, items: { Item })
	local road, towers = nil, {}
	for _, b in boxes do
		if b.kind == "road" then
			road = b
		elseif b.kind == "building" then
			table.insert(towers, b)
		end
	end
	if not road then
		return
	end
	local x0, x1 = road.cx - road.sx / 2, road.cx + road.sx / 2
	local top = road.cy + road.sy / 2
	local edges = { road.cz - road.sz / 2 + 2.5, road.cz + road.sz / 2 - 2.5 }
	-- lamp posts down both edges, their arms over the road
	local x = x0 + 18
	while x <= x1 - 18 do
		for k, ze in edges do
			local inward = if k == 1 then 1 else -1
			box(items, "box", x, top + 6, ze, 0.5, 12, 0.5, "pole")
			box(items, "box", x, top + 11.8, ze + inward * 1.6, 0.4, 0.4, 3.2, "pole")
			box(items, "box", x, top + 11.4, ze + inward * 3, 1.4, 0.4, 1, "lamp", {
				neon = true,
				light = { kind = "down", range = 28, angle = 80 },
			})
		end
		x += S.lampEvery
	end
	-- the suspension cables on each side: deck end -> tower top -> sag -> tower top -> deck end, with bulbs
	for _, side in { -1, 1 } do
		local pair = {}
		for _, t in towers do
			if (t.cz - road.cz) * side > 0 then
				table.insert(pair, t)
			end
		end
		table.sort(pair, function(a, b)
			return a.cx < b.cx
		end)
		if #pair == 2 then
			local a, b = pair[1], pair[2]
			local z = a.cz
			local ta, tb = a.cy + a.sy / 2, b.cy + b.sy / 2
			local dip = S.sag * (b.cx - a.cx)
			cable(
				items,
				span(x0, a.cx, z, S.bulbEvery, function(t)
					return top + 1 + (ta - top - 1) * t - 4 * t * (1 - t)
				end),
				S,
				true
			)
			local main = span(a.cx, b.cx, z, S.bulbEvery, function(t)
				return ta + (tb - ta) * t - dip * 4 * t * (1 - t)
			end)
			cable(items, main, S, true)
			for i = 3, #main - 2, 2 do -- hangers down to the deck
				local p = main[i]
				rod(items, p, { p[1], top + 0.5, p[3] }, 0.3, "cable")
			end
			cable(
				items,
				span(b.cx, x1, z, S.bulbEvery, function(t)
					return tb + (top + 1 - tb) * t - 4 * t * (1 - t)
				end),
				S,
				true
			)
			for _, t in pair do -- red warning lights on the tower tops
				box(
					items,
					"ball",
					t.cx,
					t.cy + t.sy / 2 + 1,
					t.cz,
					1.4,
					1.4,
					1.4,
					"warn",
					{ neon = true, blink = true }
				)
			end
		end
	end
	-- a name gantry over each end
	for _, gx in { x0 + 8, x1 - 8 } do
		for _, ze in edges do
			box(items, "box", gx, top + 8, ze, 1, 16, 1, "pole")
		end
		box(items, "box", gx, top + 15.6, road.cz, 1, 1.2, road.sz - 5, "pole")
		box(items, "sign", gx, top + 20, road.cz, 0.6, 7, 36, "board", {
			text = S.names.bridge,
			faces = { "Left", "Right" },
		})
	end
end

local function tower(S: any, boxes: { any }, items: { Item })
	local body, roof = nil, nil
	for _, b in boxes do
		if b.kind == "building" then
			body = b
		elseif b.kind == "roof" then
			roof = b
		end
	end
	if not body then
		return
	end
	local bx0, bz0 = body.cx - body.sx / 2, body.cz - body.sz / 2
	local bx1, bz1 = body.cx + body.sx / 2, body.cz + body.sz / 2
	local by = body.cy + body.sy / 2
	-- CRANE boards near the top on the two faces towards the hub (-x and -z)
	box(items, "sign", bx0 - 0.4, by - 22, body.cz, 0.6, 10, body.sz * 0.8, "board", {
		text = S.names.tower,
		faces = { "Left" },
	})
	box(items, "sign", body.cx, by - 22, bz0 - 0.4, body.sx * 0.8, 10, 0.6, "board", {
		text = S.names.tower,
		faces = { "Front" },
	})
	-- red warning lights on the top deck's corners
	if roof then
		local rt = roof.cy + roof.sy / 2
		for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			box(
				items,
				"ball",
				roof.cx + q[1] * (roof.sx / 2 - 1),
				rt + 0.8,
				roof.cz + q[2] * (roof.sz / 2 - 1),
				1.2,
				1.2,
				1.2,
				"warn",
				{ neon = true, blink = true }
			)
		end
	end
	-- uplights at its feet
	for _, q in { { bx0 - 4, bz0 - 4 }, { bx1 + 4, bz0 - 4 }, { bx0 - 4, bz1 + 4 }, { bx1 + 4, bz1 + 4 } } do
		box(items, "box", q[1], 0.5, q[2], 2, 1, 2, "flood", {
			neon = true,
			ground = true,
			light = { kind = "up", range = 60, angle = 30 },
		})
	end
	-- a row of flags out front, towards the hub
	for i, dz in { -12, 0, 12 } do
		local fx, fz = bx0 - 32, body.cz + dz
		box(items, "box", fx, 14, fz, 0.5, 28, 0.5, "pole", { ground = true })
		box(items, "flag", fx, 24.5, fz + 4.2, 0.2, 5, 8, "flag" .. i, { ground = true })
	end
end

local function factory(S: any, boxes: { any }, items: { Item })
	local walls = {}
	for _, b in boxes do
		if b.kind == "building" and b.sx > b.sz then
			table.insert(walls, b)
		end
	end
	if #walls < 2 then
		return
	end
	table.sort(walls, function(a, b)
		return a.cz < b.cz
	end)
	local w0, w1 = walls[1], walls[#walls]
	local h = w0.cy + w0.sy / 2
	local front = w0.cx - w0.sx / 2 -- the open front (the truck lane's side)
	local zc = (w0.cz + w1.cz) / 2
	local width = w1.cz - w0.cz
	-- CRANE INDUSTRIES over the open front, on a beam from wall to wall
	box(items, "box", front, h + 0.5, zc, 1, 1, width, "pole")
	box(items, "sign", front, h + 5, zc, 0.6, 8, width * 0.68, "board", {
		text = S.names.factory,
		faces = { "Left", "Right" },
	})
	-- floodlights on the wall tops shining in
	for _, w in { w0, w1 } do
		local inward = if w == w0 then 1 else -1
		for k = 1, 3 do
			local fx = front + w.sx * k / 4
			box(items, "box", fx, h + 0.6, w.cz, 1.4, 1.2, 1.4, "pole")
			box(items, "box", fx, h + 1.6, w.cz + inward * 0.8, 2.4, 1.2, 1, "flood", {
				neon = true,
				light = { kind = "down", range = 60, angle = 70 },
			})
		end
	end
end

local PLAN = { bridge = bridge, tower = tower, factory = factory }

-- Every dressed site: its name, middle and items
function SiteDress.plan(Config: any): { Site }
	local S = Config.Life.sites
	local by: { [string]: { any } } = {}
	for _, b in MapSites.permanent(Config).boxes do
		local site = (b :: any).site
		by[site] = by[site] or {}
		table.insert(by[site], b)
	end
	local out = {}
	for name, boxes in by do
		local f = PLAN[name]
		local def = Config.MapSites.sites[name]
		if f and def then
			local items = {}
			f(S, boxes, items)
			table.insert(out, { name = name, x = def.x, z = def.z, items = items })
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

return SiteDress
