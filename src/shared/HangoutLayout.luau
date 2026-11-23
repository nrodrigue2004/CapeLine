--!strict
-- HangoutLayout: the city's hangouts (Config.Hangouts, Everything Left 737) as plain data. Pure (no Roblox types),
-- so Lune checks it.
-- * building(Config, world, id): the city building a hangout's door is on (nil for a `fixed` door): of the
--   district's buildings that fit as a side quest site would (SideQuestSites.fits / districtFits, the same
--   `away` distances), clear of every side quest site and every earlier hangout by `away.site`, the one nearest
--   `near`.
-- * door(Config, world, id): the street door { x, z, fx, fz } (fx, fz: the way out of the building; x, z a point
--   6 studs out from its face, on the pavement), or nil.
-- * centre(Config, id): room id's floor centre in the sealed row.
-- * room(Config, id): the room's boxes and spots, in world studs: { boxes, seats, spots, props, lights }.
--   boxes: { kind, cx, cy, cz, sx, sy, sz, color = {r,g,b}, mat, seat?, neon?, sign? }; spots: entry (where you
--   arrive), exit (the door's prompt), host, jukebox and each terminal by name; props: the city kit's props to
--   draw on the device { name, x, y, z, ry }; lights: { x, y, z, range, color }.
-- * at(Config, x, y, z): the hangout id a point is in, or nil.
-- Axes: x east, y up; a room's door is on its -z wall, the host's counter or desk at the back (+z).

local SideQuestSites = if script
	then require(script.Parent.SideQuestSites)
	else (require :: any)("./SideQuestSites")

local HangoutLayout = {}

export type Door = { x: number, z: number, fx: number, fz: number }
export type Room = {
	id: string,
	cx: number,
	cy: number,
	cz: number,
	boxes: { { [string]: any } },
	spots: { [string]: { number } },
	props: { { [string]: any } },
	lights: { { [string]: any } },
}

local function flat(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- Where every side quest site in the city is (buildings and squares), worked out once per world and Config
local sitesMemo: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local function questSites(Config: any, world: any): { { number } }
	local byWorld = sitesMemo[world]
	if not byWorld then
		byWorld = setmetatable({}, { __mode = "k" })
		sitesMemo[world] = byWorld
	end
	if byWorld[Config] then
		return byWorld[Config]
	end
	local out = {}
	for id, st in Config.SideQuests.sites do
		if SideQuestSites.isBuilding(st) or st.square then
			local b = SideQuestSites.place(Config, world, id)
			if b then
				table.insert(out, { b.x, b.z })
			end
		end
	end
	byWorld[Config] = out
	return out
end

local pickMemo: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

-- The building a hangout's door is on, or nil (a fixed door, or nothing fits)
function HangoutLayout.building(Config: any, world: any, id: string): any?
	local st = Config.Hangouts.rooms[id]
	if not st or st.fixed or not world then
		return nil
	end
	local byWorld = pickMemo[world]
	if not byWorld then
		byWorld = setmetatable({}, { __mode = "k" })
		pickMemo[world] = byWorld
	end
	local byConfig = byWorld[Config]
	if not byConfig then
		byConfig = {}
		byWorld[Config] = byConfig
	end
	if byConfig[id] ~= nil then
		return byConfig[id] or nil
	end
	-- clear of every side quest site and every hangout before this one in the row
	local others = table.clone(questSites(Config, world))
	for _, o in Config.Hangouts.order do
		if o == id then
			break
		end
		local ob = HangoutLayout.building(Config, world, o)
		if ob then
			table.insert(others, { ob.x, ob.z })
		end
	end
	local gap = st.away and st.away.site or 0
	local function clear(b: any): boolean
		for _, o in others do
			if flat(b.x, b.z, o[1], o[2]) < gap then
				return false
			end
		end
		return true
	end
	local list, tx, tz, fits
	if st.district == "Docks" or st.district == "OldTown" then
		local mx, mz = SideQuestSites.districtMid(Config, st.district)
		tx, tz = mx + st.near[1], mz + st.near[2]
		list = {}
		for _, b in world.buildings or {} do
			if b.district == st.district then
				table.insert(list, b)
			end
		end
		fits = function(b: any): boolean
			return SideQuestSites.districtFits(Config, world, st, b, nil)
		end
	else
		local L = if st.district == "Uptown" then world.uptown else world.downtown
		local origin = L and (if st.district == "Uptown" then L.landmark else L.beacon)
		if not origin then
			byConfig[id] = false
			return nil
		end
		tx, tz = origin.x + st.near[1], origin.z + st.near[2]
		list = L.buildings
		fits = function(b: any): boolean
			return SideQuestSites.fits(Config, world, st, b, nil)
		end
	end
	local best, bestD = nil, math.huge
	for _, b in list do
		local d = flat(b.x, b.z, tx, tz)
		if d < bestD and fits(b) and clear(b) then
			best, bestD = b, d
		end
	end
	byConfig[id] = best or false
	return best
end

-- The street door: a point 6 studs out from the building's face, and the way out (fx, fz)
function HangoutLayout.door(Config: any, world: any, id: string): Door?
	local st = Config.Hangouts.rooms[id]
	if not st then
		return nil
	end
	if st.fixed then
		return { x = st.fixed.x, z = st.fixed.z, fx = st.fixed.fx, fz = st.fixed.fz }
	end
	local b = HangoutLayout.building(Config, world, id)
	if not b then
		return nil
	end
	if st.district == "Docks" or st.district == "OldTown" then
		local d = SideQuestSites.districtDoor(Config, world, b, st.district)
		return d and { x = d.x, z = d.z, fx = d.fx, fz = d.fz }
	end
	local L = if st.district == "Uptown" then world.uptown else world.downtown
	local origin = if st.district == "Uptown" then L.landmark else L.beacon
	local d = SideQuestSites.door(world, b, origin.x, origin.z)
	return { x = d.x, z = d.z, fx = d.fx, fz = d.fz }
end

-- Room id's floor centre (the floor's top) in the sealed row
function HangoutLayout.centre(Config: any, id: string): (number, number, number)
	local R = Config.Hangouts.row
	local i = table.find(Config.Hangouts.order, id) or 1
	return R.firstX + (i - 1) * R.gap, R.y, R.z
end

-- The hangout a point is in (inside its walls, floor to ceiling, with a little margin), or nil
function HangoutLayout.at(Config: any, x: number, y: number, z: number): string?
	local H = Config.Hangouts
	if not H.on or math.abs(y - H.row.y) > 60 then
		return nil
	end
	for _, id in H.order do
		local cx, cy, cz = HangoutLayout.centre(Config, id)
		local s = H.rooms[id].size
		if
			math.abs(x - cx) <= s[1] / 2 + 4
			and math.abs(z - cz) <= s[3] / 2 + 4
			and y >= cy - 6
			and y <= cy + s[2] + 6
		then
			return id
		end
	end
	return nil
end

-----------------------------------------------------------------------------------------------------------
-- The rooms
-----------------------------------------------------------------------------------------------------------

type B = { room: Room, P: any, x0: number, y0: number, z0: number }

-- A box at room-local (x, y, z) (y from the floor's top), its colour a palette key or an { r, g, b }
local function put(
	b: B,
	kind: string,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: any,
	extra: { [string]: any }?
): { [string]: any }
	local c = if type(color) == "string" then b.P[color] else color
	local box: { [string]: any } = {
		kind = kind,
		cx = b.x0 + x,
		cy = b.y0 + y,
		cz = b.z0 + z,
		sx = sx,
		sy = sy,
		sz = sz,
		color = c,
		mat = "SmoothPlastic",
	}
	if extra then
		for k, v in extra do
			box[k] = v
		end
	end
	table.insert(b.room.boxes, box)
	return box
end

local function spot(b: B, name: string, x: number, y: number, z: number)
	b.room.spots[name] = { b.x0 + x, b.y0 + y, b.z0 + z }
end

local function prop(b: B, name: string, x: number, z: number, ry: number, y: number?)
	table.insert(b.room.props, { name = name, x = b.x0 + x, y = b.y0 + (y or 0), z = b.z0 + z, ry = ry })
end

local function light(b: B, x: number, y: number, z: number, range: number, color: { number }?)
	table.insert(
		b.room.lights,
		{ x = b.x0 + x, y = b.y0 + y, z = b.z0 + z, range = range, color = color or b.P.light }
	)
end

-- A seat: a cushion the hero sits on (seat = true: a Roblox Seat), facing ry (0 faces -z)
local function seat(
	b: B,
	x: number,
	y: number,
	z: number,
	w: number,
	d: number,
	color: any,
	ry: number,
	art: string?
)
	put(b, "seat", x, y, z, w, 0.8, d, color, { seat = true, ry = ry, mat = "Fabric", art = art })
end

-- (dx, dz) turned by ry degrees (0 faces -z, as CFrame.Angles(0, ry, 0))
local function rot(dx: number, dz: number, ry: number): (number, number)
	local a = math.rad(ry)
	return dx * math.cos(a) + dz * math.sin(a), -dx * math.sin(a) + dz * math.cos(a)
end

local INK = { 26, 26, 32 }
local CHROME = { 200, 205, 212 }
local WOOD = { 120, 80, 50 }
local DARKWOOD = { 70, 46, 30 }

-- The shell every room shares: floor (a checker of floor and floor2), walls, ceiling, the trim band, the door on
-- -z with its sign over it, and the ceiling lights
local function shell(b: B, st: any, W: number)
	local sx, sy, sz = st.size[1], st.size[2], st.size[3]
	-- the floor: a slab, then a checker of tiles over it
	put(b, "floor", 0, -W / 2, 0, sx + W * 2, W, sz + W * 2, "floor", { mat = "SmoothPlastic" })
	local tile = 6
	local nx, nz = math.floor(sx / tile), math.floor(sz / tile)
	for i = 0, nx - 1 do
		for k = 0, nz - 1 do
			if (i + k) % 2 == 1 then
				put(
					b,
					"tile",
					-nx * tile / 2 + (i + 0.5) * tile,
					0.02,
					-nz * tile / 2 + (k + 0.5) * tile,
					tile,
					0.04,
					tile,
					"floor2",
					{ deco = true }
				)
			end
		end
	end
	put(b, "ceiling", 0, sy + W / 2, 0, sx + W * 2, W, sz + W * 2, "ceiling")
	put(b, "wall", -sx / 2 - W / 2, sy / 2, 0, W, sy, sz, "wall")
	put(b, "wall", sx / 2 + W / 2, sy / 2, 0, W, sy, sz, "wall")
	put(b, "wall", 0, sy / 2, sz / 2 + W / 2, sx, sy, W, "wall")
	-- the front wall with the door in the middle (8 wide, 10 high)
	local dw, dh = 8, 10
	put(b, "wall", -(sx / 2 + dw / 2) / 2, sy / 2, -sz / 2 - W / 2, sx / 2 - dw / 2, sy, W, "wall")
	put(b, "wall", (sx / 2 + dw / 2) / 2, sy / 2, -sz / 2 - W / 2, sx / 2 - dw / 2, sy, W, "wall")
	put(b, "wall", 0, dh + (sy - dh) / 2, -sz / 2 - W / 2, dw, sy - dh, W, "wall")
	put(b, "door", 0, dh / 2, -sz / 2 - W * 0.6, dw, dh, W * 0.4, INK, { mat = "Glass", deco = true })
	put(b, "frame", 0, dh + 0.4, -sz / 2 + 0.2, dw + 1.6, 0.8, 0.6, "trim", { deco = true })
	put(
		b,
		"sign",
		0,
		dh + 2.4,
		-sz / 2 + 0.3,
		14,
		2.4,
		0.4,
		"sign",
		{ neon = true, sign = "EXIT", deco = true }
	)
	spot(b, "exit", 0, 3, -sz / 2 + 2)
	spot(b, "entry", 0, 3, -sz / 2 + 7)
	-- the trim band round the walls at chair height, the skirting
	for _, w in { { -1, 0 }, { 1, 0 }, { 0, 1 } } do
		local along = if w[1] ~= 0 then sz else sx
		local px = w[1] * (sx / 2 - 0.15)
		local pz = w[2] * (sz / 2 - 0.15)
		put(
			b,
			"trim",
			px,
			3.6,
			pz,
			if w[1] ~= 0 then 0.3 else along,
			0.6,
			if w[1] ~= 0 then along else 0.3,
			"trim",
			{ deco = true }
		)
	end
	-- ceiling lights: a grid of panels, a light under every other one
	local lx, lz = math.max(2, math.floor(sx / 18)), math.max(2, math.floor(sz / 16))
	for i = 0, lx - 1 do
		for k = 0, lz - 1 do
			local x = -sx / 2 + (i + 0.5) * sx / lx
			local z = -sz / 2 + (k + 0.5) * sz / lz
			put(b, "lamp", x, sy - 0.15, z, 5, 0.3, 5, "light", { neon = true, deco = true })
			if (i + k) % 2 == 0 then
				light(b, x, sy - 1.5, z, 30)
			end
		end
	end
end

-- The host's counter or desk along the back, the host behind it; returns the counter's front z
local function counter(b: B, st: any, width: number, top: any, front: any): number
	local sz = st.size[3]
	local z = sz / 2 - 9
	put(b, "counter", 0, 1.9, z, width, 3.8, 3, front)
	put(b, "counterTop", 0, 3.95, z, width + 0.6, 0.3, 3.6, top)
	spot(b, "host", 0, 3, z + 4.5)
	return z - 1.8
end

-- A stool in front of the counter
-- (art: the city kit's Blender piece drawn over these boxes on the device; the server hides the boxes once that
-- mesh is imported and keeps the seat and the collision)
local function stool(b: B, x: number, z: number, cushion: any, ry: number?)
	put(b, "stoolLeg", x, 1.2, z, 0.5, 2.4, 0.5, CHROME, { mat = "Metal", deco = true, art = "Stool" })
	seat(b, x, 2.8, z, 1.8, 1.8, cushion, ry or 180, "Stool")
	prop(b, "Stool", x, z, ry or 180)
end

-- A booth along a side wall: a table between two benches (`side` -1 the west wall, 1 the east)
local function booth(b: B, st: any, side: number, z: number)
	local x = side * (st.size[1] / 2 - 4)
	local A = { art = "DinerBooth" }
	put(b, "table", x, 2.9, z, 6, 0.3, 3.4, CHROME, { mat = "Metal", art = "DinerBooth" })
	put(b, "tableLeg", x, 1.4, z, 0.6, 2.8, 0.6, CHROME, { mat = "Metal", deco = true, art = "DinerBooth" })
	for _, dz in { -3.4, 3.4 } do
		put(b, "boothBase", x, 0.95, z + dz, 6, 1.9, 2.2, "trim", A)
		put(b, "boothBack", x, 2.45, z + dz + (if dz > 0 then 1 else -1) * 1.4, 6, 4.9, 0.6, "trim", A)
		seat(b, x, 2.2, z + dz, 6, 2.2, "trim", if dz > 0 then 0 else 180, "DinerBooth") -- facing the table
	end
	prop(b, "DinerBooth", x, z, 0)
end

-- A jukebox against a wall at (x, z), facing ry
local function jukebox(b: B, x: number, z: number, ry: number)
	put(b, "jukebox", x, 2.9, z, 3.4, 5.8, 2.2, { 150, 40, 60 }, { ry = ry, art = "Jukebox" })
	local gx, gz = rot(0, -1.15, ry)
	put(b, "jukeboxGlow", x + gx, 3.6, z + gz, 2.6, 2.4, 0.2, { 255, 180, 80 }, {
		neon = true,
		deco = true,
		ry = ry,
		art = "Jukebox",
	})
	local sx, sz = rot(0, -2.6, ry)
	spot(b, "jukebox", x + sx, 3, z + sz)
	light(b, x + gx, 4, z + gz, 10, { 255, 170, 90 })
	prop(b, "Jukebox", x, z, ry)
end

-- A wall screen for a terminal on a side wall (side -1 west, 1 east) at z
local function screen(b: B, st: any, name: string, side: number, z: number, label: string)
	local x = side * (st.size[1] / 2 - 0.3)
	put(b, "screen", x, 7, z, 0.4, 5, 8, INK, { neon = false, sign = label, face = side })
	put(b, "screenGlow", x - side * 0.25, 7, z, 0.1, 4.4, 7.4, { 70, 150, 255 }, { neon = true, deco = true })
	spot(b, name, x - side * 3, 3, z)
end

local BUILD: { [string]: (b: B, st: any) -> () } = {}

function BUILD.diner(b: B, st: any)
	local front = counter(b, st, 30, CHROME, "trim")
	for i = 0, 6 do
		stool(b, -12 + i * 4, front - 1.6, "trim")
	end
	-- the pie case and the milkshake machines on the counter, the menu boards over it
	put(b, "pieCase", -9, 5.1, front + 1.8, 4, 2, 2.4, { 220, 240, 245 }, { mat = "Glass", deco = true })
	put(b, "shake", 8, 4.9, front + 2, 1.2, 1.6, 1.2, CHROME, { mat = "Metal", deco = true })
	put(b, "shake", 10, 4.9, front + 2, 1.2, 1.6, 1.2, CHROME, { mat = "Metal", deco = true })
	put(
		b,
		"menu",
		0,
		10.5,
		st.size[3] / 2 - 0.3,
		16,
		3,
		0.3,
		"sign",
		{ neon = true, sign = "SHAKES  PIE  BURGERS", deco = true }
	)
	for _, z in { -13, -2.5, 8 } do
		booth(b, st, -1, z)
		booth(b, st, 1, z)
	end
	jukebox(b, -st.size[1] / 2 + 3, st.size[3] / 2 - 3, 0)
	screen(b, st, "boards", 1, st.size[3] / 2 - 6, "WEEKLY BOARDS")
	prop(b, "FlowerTub", st.size[1] / 2 - 3, -st.size[3] / 2 + 3, 0)
	prop(b, "WallClock", -st.size[1] / 2 + 0.5, -st.size[3] / 2 + 10, -90, 9)
end

function BUILD.bar(b: B, st: any)
	local front = counter(b, st, 26, DARKWOOD, WOOD)
	for i = 0, 5 do
		stool(b, -10 + i * 4, front - 1.6, { 150, 40, 40 })
	end
	-- the shelf of bottles behind the bar (glow), the pool table, round tables with stools
	put(b, "shelf", 0, 7.5, st.size[3] / 2 - 0.8, 22, 5, 1.2, DARKWOOD)
	put(
		b,
		"bottles",
		0,
		7.5,
		st.size[3] / 2 - 1.5,
		20,
		3.6,
		0.4,
		{ 120, 200, 140 },
		{ neon = true, deco = true }
	)
	local P = { art = "PoolTable" }
	put(b, "poolTable", -10, 2.25, -6, 6, 0.3, 11, { 30, 110, 60 }, { mat = "Fabric", art = "PoolTable" })
	put(b, "poolRim", -10, 1.75, -6, 7, 0.7, 12, DARKWOOD, P)
	put(b, "poolLeg", -10, 0.7, -6, 5, 1.4, 10, DARKWOOD, { deco = true, art = "PoolTable" })
	prop(b, "PoolTable", -10, -6, 0)
	light(b, -10, 8, -6, 14, { 255, 210, 140 })
	-- high pub tables with bar stools
	for _, t in { { 10, -8 }, { 15, 2 }, { 6, 4 } } do
		put(b, "table", t[1], 3.7, t[2], 3.6, 0.3, 3.6, WOOD)
		put(b, "tableLeg", t[1], 1.85, t[2], 0.6, 3.7, 0.6, DARKWOOD, { deco = true })
		for _, o in { 2.7, -2.7 } do
			stool(b, t[1] + o, t[2], { 150, 40, 40 }, if o > 0 then 90 else -90)
		end
	end
	jukebox(b, st.size[1] / 2 - 3, -st.size[3] / 2 + 3, 180)
	screen(b, st, "contracts", -1, st.size[3] / 2 - 8, "SYNDICATE JOBS")
	screen(b, st, "squads", -1, -st.size[3] / 2 + 10, "CREWS")
	screen(b, st, "boards", 1, st.size[3] / 2 - 8, "WEEKLY BOARDS")
	prop(b, "Barrel", -st.size[1] / 2 + 2.5, 2, 0)
	prop(b, "Barrel", -st.size[1] / 2 + 2.5, 5, 0)
	prop(b, "Crate", st.size[1] / 2 - 3, -8, 0)
	prop(b, "PaperLantern", 10, -8, 0, st.size[2] - 5)
	prop(b, "PaperLantern", 15, 2, 0, st.size[2] - 5)
end

function BUILD.rec(b: B, st: any)
	local front = counter(b, st, 18, { 240, 244, 250 }, "trim")
	-- the couches round the big screen on the west wall
	screen(b, st, "boards", -1, 0, "WEEKLY BOARDS")
	for _, z in { -6, 6 } do
		put(b, "couch", -10, 0.75, z, 3.2, 1.5, 8, "trim", { mat = "Fabric", art = "Couch" })
		put(
			b,
			"couchBack",
			-8.85,
			2.0,
			z,
			0.9,
			2.6,
			8,
			"trim",
			{ mat = "Fabric", deco = true, art = "Couch" }
		)
		seat(b, -10.25, 1.5, z, 7, 2.4, { 70, 140, 240 }, 90, "Couch")
		prop(b, "Couch", -10, z, 90)
	end
	put(b, "rug", -17, 0.05, 0, 10, 0.1, 22, { 230, 210, 120 }, { deco = true, mat = "Fabric" })
	-- the ping-pong table, the boards
	put(b, "pingPong", 10, 2.5, -4, 5, 0.2, 9, { 40, 120, 70 }, { art = "PingPong" })
	put(b, "pingPongNet", 10, 2.9, -4, 5.4, 0.6, 0.1, { 245, 245, 245 }, { deco = true, art = "PingPong" })
	put(b, "pingPongLeg", 10, 1.2, -4, 3.6, 2.4, 6, INK, { deco = true, art = "PingPong" })
	prop(b, "PingPong", 10, -4, 0)
	screen(b, st, "contracts", 1, st.size[3] / 2 - 10, "VIGIL CALLS")
	screen(b, st, "squads", 1, -st.size[3] / 2 + 10, "TEAM UP")
	jukebox(b, -st.size[1] / 2 + 3, st.size[3] / 2 - 3, 0)
	prop(b, "VendingMachine", st.size[1] / 2 - 2.5, 4, -90)
	prop(b, "Planter", -st.size[1] / 2 + 3, -st.size[3] / 2 + 3, 0)
	prop(b, "WallClock", 0, st.size[3] / 2 - 0.5, 0, 9)
	-- stools at the snack counter
	for i = 0, 3 do
		stool(b, -6 + i * 4, front - 1.6, "trim")
	end
end

function BUILD.lobby(b: B, st: any)
	local sx, sz = st.size[1], st.size[3]
	counter(b, st, 16, { 245, 242, 236 }, "trim")
	-- the company's name over the desk, the gold columns, the exhibits on plinths, benches and planters
	put(
		b,
		"logo",
		0,
		15,
		sz / 2 - 0.4,
		30,
		4,
		0.4,
		"sign",
		{ neon = true, sign = "CRANE INDUSTRIES", deco = true }
	)
	for _, x in { -sx / 2 + 8, sx / 2 - 8 } do
		for _, z in { -sz / 2 + 10, sz / 2 - 12 } do
			put(b, "column", x, st.size[2] / 2, z, 2.6, st.size[2], 2.6, "trim", { mat = "Metal" })
		end
	end
	for i, label in st.exhibits or {} do
		local x = -16 + (i - 1) * 16
		put(b, "plinth", x, 1.6, 2, 4, 3.2, 4, { 60, 62, 72 }, { mat = "Marble" })
		put(b, "exhibit", x, 4.6, 2, 2.4, 2.8, 2.4, "sign", { neon = true, deco = true })
		put(b, "plaque", x, 2, -0.1, 3.6, 1, 0.2, INK, { sign = label, deco = true })
		light(b, x, 9, 2, 10, { 255, 230, 170 })
	end
	prop(b, "Bench", -sx / 2 + 6, -4, 90)
	prop(b, "Bench", sx / 2 - 6, -4, -90)
	prop(b, "Planter", -sx / 2 + 3, -sz / 2 + 3, 0)
	prop(b, "Planter", sx / 2 - 3, -sz / 2 + 3, 0)
	prop(b, "Planter", -sx / 2 + 3, sz / 2 - 3, 0)
	prop(b, "Planter", sx / 2 - 3, sz / 2 - 3, 0)
	screen(b, st, "boards", 1, 6, "WEEKLY BOARDS")
	jukebox(b, -sx / 2 + 3, 10, -90)
	-- waiting chairs along the front windows
	for _, x0 in { -22, 10 } do
		for i = 0, 3 do
			seat(b, x0 + i * 4, 1.6, -sz / 2 + 3, 3, 3, "trim", 180)
			put(b, "chair", x0 + i * 4, 0.8, -sz / 2 + 3, 3, 1.6, 3, { 60, 62, 72 }, { deco = true })
		end
	end
end

-- Room id's boxes and spots in world studs
function HangoutLayout.room(Config: any, id: string): Room
	local H = Config.Hangouts
	local st = H.rooms[id]
	local cx, cy, cz = HangoutLayout.centre(Config, id)
	local room: Room = { id = id, cx = cx, cy = cy, cz = cz, boxes = {}, spots = {}, props = {}, lights = {} }
	local b: B = { room = room, P = st.palette, x0 = cx, y0 = cy, z0 = cz }
	shell(b, st, H.wall)
	local build = BUILD[id]
	if build then
		build(b, st)
	end
	return room
end

-- Is there a builder for every room in the row?
function HangoutLayout.known(id: string): boolean
	return BUILD[id] ~= nil
end

return HangoutLayout
