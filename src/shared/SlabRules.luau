--!strict
-- SlabRules: real holes in the city's part ground (2026-11-21, nate: "I want ACTUAL terrain damage not just decals").
-- Pure, so Lune checks it; SlabService builds what it plans (S: Config.Destruction.ground.slab, G: ground).
-- * The city's ground is parts (Shared.WorldGen.base's grass and sand, the road strips, every block's sidewalk and
--   plaza, the outskirts' fields), so a crater there cuts them: each ground part under the hole is lifted out whole
--   and stands in as the pieces of it round a square hole (minus: up to 4 rectangles in the part's own frame, so a
--   turned part cuts true). A second hole on the same part cuts only the pieces it touches; when a hole heals its
--   square is patched back (patch), and when the part's last hole heals every piece goes and the part itself comes
--   back exactly as it was (the server keeps it).
-- * pit: what stands in the hole: four dirt wedges sloping from the rim to a rock floor (a bowl you can stand and
--   walk in), rubble on the floor and broken slabs of the ground's own look tilted up round the rim, seeded by the
--   crater's id. depth follows the radius and the craters' deepen levels; a heal raises the floor in S.fills steps.
-- * Caps (on top of CraterRules'): S.maxLive holes, S.perCell in an S.cell square, S.perPart holes in one part, holes
--   S.gap studs apart (never overlapping, so a patch is exactly its own square). Pins: never within a spawn's,
--   beacon's or mission site point's circle, or a safehouse's pad and keepClear (pins, pinned).

local BoxKit = if script then require(script.Parent.BoxKit) else (require :: any)("./BoxKit")

local SlabRules = {}

export type Rect = { x0: number, z0: number, x1: number, z1: number } -- (BoxKit.Rect)
-- a ground part as plain numbers: its middle, size and turn (degrees about +y)
export type Slab = { cx: number, cy: number, cz: number, sx: number, sy: number, sz: number, ry: number? }
export type Piece = {
	kind: string, -- "floor", "wall" (a wedge), "rubble", "slab"
	cx: number,
	cy: number,
	cz: number,
	sx: number,
	sy: number,
	sz: number,
	yaw: number, -- radians about +y (local -z looks along it)
	tilt: number, -- radians about the piece's own x (its front edge up)
	roll: number,
}
export type Pin = { x: number, z: number, r: number }

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * math.clamp(t, 0, 1)
end

-- The hole's half-side for a crater of radius r
function SlabRules.half(S: any, r: number): number
	return r * S.square
end

-- The pit's depth now: the radius's (S.depth, within minDepth..maxDepth), deeper by the craters' deepen levels,
-- times scale (1 whole .. 0 filled back)
function SlabRules.depth(S: any, G: any, c: any, scale: number?): number
	local dp = G.deepen
	local level = if dp then math.clamp(c.deep or 1, 1, dp.max) else 1
	local d = math.max(S.minDepth, c.r * S.depth) * (1 + (level - 1) * (if dp then dp.add else 0))
	return math.min(d, S.maxDepth) * (scale or 1)
end

-- (polish pass 27) The floor a walking robot reads inside real hole c (the robots' heights, EnemyService): from the
-- rim (c.y, the ground's top) it falls S.robotSlope studs a stud in from the square's edge, down to the pit's depth
-- now (scale: its fill), so a robot walks down into a hole after a hero in it and back out (it floated over the hole at
-- street height, where nothing on foot could reach a hero standing in the pit). nil outside the square.
function SlabRules.robotFloor(S: any, G: any, c: any, x: number, z: number, scale: number?): number?
	local h = SlabRules.half(S, c.r)
	local ex, ez = h - math.abs(x - c.x), h - math.abs(z - c.z)
	if ex < 0 or ez < 0 then
		return nil
	end
	local depth = SlabRules.depth(S, G, c, scale)
	return c.y - math.min(depth, math.min(ex, ez) * (S.robotSlope or 2))
end

-- (polish pass 32, perf) The lowest robotFloor at (x, z) among the open-world real holes in `list` (a crater book's
-- list: slab ground, no phase), each hole's fill from `filled` by id; nil outside them all. CraterService.holeFloor
-- answers every robot height read with it (hundreds a frame, up to 48 along one sight line): each hole's square is
-- checked inline first, so a read far from a hole costs no calls (it made three calls a hole, every hole on the map).
-- The same floors as calling robotFloor on each hole.
function SlabRules.floorAmong(
	S: any,
	G: any,
	list: { any },
	filled: { [number]: number },
	x: number,
	z: number
): number?
	local sq = S.square
	local best: number? = nil
	for _, c in list do
		if c.ground == "slab" and c.phase == nil then
			local h = c.r * sq
			if math.abs(x - c.x) <= h and math.abs(z - c.z) <= h then
				local f = SlabRules.robotFloor(S, G, c, x, z, filled[c.id])
				if f and (not best or f < best) then
					best = f
				end
			end
		end
	end
	return best
end

-- How much of its pit a healing hole still has (1 .. 0), in S.fills steps over the craters' heal
function SlabRules.fillScale(S: any, G: any, c: any, now: number): number
	local age = now - c.born
	local h = math.clamp((age - (G.life - G.heal)) / G.heal, 0, 1)
	return 1 - math.floor(h * S.fills) / S.fills
end

-- World (x, z) into a part's own frame (CFrame.Angles(0, ry, 0): local x, z)
function SlabRules.toLocal(p: Slab, x: number, z: number): (number, number)
	local a = math.rad(p.ry or 0)
	local dx, dz = x - p.cx, z - p.cz
	return dx * math.cos(a) - dz * math.sin(a), dx * math.sin(a) + dz * math.cos(a)
end

-- A part-frame point back to the world
function SlabRules.toWorld(p: Slab, lx: number, lz: number): (number, number)
	local a = math.rad(p.ry or 0)
	return p.cx + lx * math.cos(a) + lz * math.sin(a), p.cz - lx * math.sin(a) + lz * math.cos(a)
end

-- The whole part as a rectangle in its own frame
function SlabRules.full(p: Slab): Rect
	return { x0 = -p.sx / 2, z0 = -p.sz / 2, x1 = p.sx / 2, z1 = p.sz / 2 }
end

local function clip(a: Rect, b: Rect): Rect?
	local r = {
		x0 = math.max(a.x0, b.x0),
		z0 = math.max(a.z0, b.z0),
		x1 = math.min(a.x1, b.x1),
		z1 = math.min(a.z1, b.z1),
	}
	if r.x1 <= r.x0 or r.z1 <= r.z0 then
		return nil
	end
	return r
end
SlabRules.clip = clip

-- The hole's square (half-side h round world x, z) in the part's frame, clipped to the part; nil: it misses the part
function SlabRules.holeRect(p: Slab, x: number, z: number, h: number): Rect?
	local lx, lz = SlabRules.toLocal(p, x, z)
	return clip({ x0 = lx - h, z0 = lz - h, x1 = lx + h, z1 = lz + h }, SlabRules.full(p))
end

function SlabRules.overlaps(a: Rect, b: Rect): boolean
	return clip(a, b) ~= nil
end

-- A rectangle with a hole cut out: up to 4 rectangles (BoxKit.around), slivers under S.sliver dropped
function SlabRules.minus(S: any, r: Rect, hole: Rect): { Rect }
	local out = {}
	for _, q in BoxKit.around(r.x0, r.z0, r.x1, r.z1, hole :: any) :: { any } do
		if q.x1 - q.x0 >= S.sliver and q.z1 - q.z0 >= S.sliver then
			table.insert(out, q)
		end
	end
	return out
end

-- A part cut from scratch: its whole rectangle minus every live hole (the server's compaction)
function SlabRules.cut(S: any, full: Rect, holes: { Rect }): { Rect }
	local rects = { full }
	for _, hole in holes do
		local nextR = {}
		for _, r in rects do
			for _, q in SlabRules.minus(S, r, hole) do
				table.insert(nextR, q)
			end
		end
		rects = nextR
	end
	return rects
end

-- The pieces that fill a healed hole's square back in: its square within the part, minus the part's other holes
function SlabRules.patch(S: any, full: Rect, hole: Rect, others: { Rect }): { Rect }
	local sq = clip(hole, full)
	if not sq then
		return {}
	end
	return SlabRules.cut(S, sq, others)
end

function SlabRules.area(rects: { Rect }): number
	local a = 0
	for _, r in rects do
		a += (r.x1 - r.x0) * (r.z1 - r.z0)
	end
	return a
end

-- A part-frame rectangle as a world box: middle x, z and size x, z (the part's turn and height stay)
function SlabRules.worldBox(p: Slab, r: Rect): (number, number, number, number)
	local x, z = SlabRules.toWorld(p, (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2)
	return x, z, r.x1 - r.x0, r.z1 - r.z0
end

-- May a ground part be cut? Only the city's ground level (its top within band of gy), turned about y alone
function SlabRules.cuttable(S: any, gy: number, p: Slab, upY: number?): boolean
	local top = p.cy + p.sy / 2
	return top >= gy + S.band[1] and top <= gy + S.band[2] and (upY == nil or upY > 0.999)
end

local function rng(id: number): (number) -> number
	local seed = id * 7919 + 17
	return function(k: number): number
		local s = math.sin(seed + k * 12.9898) * 43758.5453
		return s - math.floor(s)
	end
end

-- What stands in the hole of crater c with its rim at `top`, `depth` deep (scale: 1 whole .. 0 healed, the rim
-- slabs settle back as it fills). The walls are wedges (local +z the rim, sloping down toward local -z).
function SlabRules.pit(S: any, G: any, c: any, top: number, depth: number, scale: number?): { Piece }
	local out: { Piece } = {}
	local h = SlabRules.half(S, c.r)
	local run = h * S.run
	local k = scale or 1
	local rnd = rng(c.id)
	-- the floor: rock under the whole square, its top `depth` down
	table.insert(out, {
		kind = "floor",
		cx = c.x,
		cy = top - depth - 0.5,
		cz = c.z,
		sx = h * 2,
		sy = 1,
		sz = h * 2,
		yaw = 0,
		tilt = 0,
		roll = 0,
	})
	-- the walls: one wedge a side, its high back edge on the rim
	for _, o in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		table.insert(out, {
			kind = "wall",
			cx = c.x + o[1] * (h - run / 2),
			cy = top - depth / 2 - 0.02,
			cz = c.z + o[2] * (h - run / 2),
			sx = h * 2,
			sy = math.max(depth, 0.2),
			sz = run,
			yaw = math.atan2(o[1], o[2]),
			tilt = 0,
			roll = 0,
		})
	end
	local t = (c.r - G.radius[1]) / (G.radius[2] - G.radius[1])
	-- rubble on the floor
	local nRub = math.floor(lerp(S.rubble[1], S.rubble[2], t) + 0.5)
	for i = 1, nRub do
		local a = rnd(i) * math.pi * 2
		local d = (h - run) * rnd(i + 30) * 0.8
		local s = c.r * (0.12 + rnd(i + 60) * 0.14)
		table.insert(out, {
			kind = "rubble",
			cx = c.x + math.cos(a) * d,
			cy = top - depth + s * 0.3,
			cz = c.z + math.sin(a) * d,
			sx = s,
			sy = s * 0.6,
			sz = s * (0.7 + rnd(i + 90) * 0.5),
			yaw = rnd(i + 120) * math.pi * 2,
			tilt = math.rad(10 + rnd(i + 150) * 30),
			roll = math.rad(rnd(i + 180) * 30 - 15),
		})
	end
	-- the broken slabs round the rim, their inner edge pushed up
	local nRim = math.floor(lerp(S.rim[1], S.rim[2], t) + 0.5)
	for i = 1, nRim do
		local a = (i - 1) / nRim * math.pi * 2 + rnd(i + 200) * 0.5
		local ca, sa = math.cos(a), math.sin(a)
		local edge = h / math.max(math.abs(ca), math.abs(sa)) -- the square's edge along this way
		local len = c.r * (0.3 + rnd(i + 230) * 0.18)
		local wide = c.r * (0.32 + rnd(i + 260) * 0.24)
		local tilt = math.rad(lerp(S.tilt[1], S.tilt[2], rnd(i + 290))) * k
		local dist = edge + len * (0.15 + rnd(i + 320) * 0.25)
		table.insert(out, {
			kind = "slab",
			cx = c.x + ca * dist,
			cy = top + math.sin(tilt) * len * 0.35 - S.slabThick * 0.3,
			cz = c.z + sa * dist,
			sx = wide,
			sy = S.slabThick,
			sz = len,
			yaw = math.atan2(ca, sa), -- local -z looks into the hole
			tilt = tilt,
			roll = math.rad(rnd(i + 350) * 16 - 8) * k,
		})
	end
	return out
end

-- The ground a hole must never open under: spawns, beacons, safehouse pads (pad and keepClear) and mission site
-- points (extra: circles the caller adds, MapSites)
function SlabRules.pins(Config: any, world: any, extra: { Pin }?): { Pin }
	local S = Config.Destruction.ground.slab
	local out: { Pin } = {}
	for _, s in world.spawns or {} do
		table.insert(out, { x = s.x, z = s.z, r = S.pins.spawn })
	end
	local pad = Config.World.safehouse.pad * 0.75 + Config.Destruction.keepClear
	for _, s in world.safehouses or {} do
		table.insert(out, { x = s.x, z = s.z, r = pad })
	end
	for _, b in world.beacons or {} do
		table.insert(out, { x = b.x, z = b.z, r = S.pins.beacon })
	end
	for _, p in (extra or {}) :: { Pin } do
		table.insert(out, p)
	end
	return out
end

-- Mission site points as pins (a MapSites layout's points and lists, the permanent sites' clear circles)
function SlabRules.sitePins(S: any, layout: any?, clear: { any }?): { Pin }
	local out: { Pin } = {}
	if layout then
		for _, p in layout.points or {} do
			table.insert(out, { x = p[1], z = p[3], r = S.pins.point })
		end
		for _, list in layout.lists or {} do
			for _, p in list do
				if type(p[1]) == "number" and type(p[3]) == "number" then
					table.insert(out, { x = p[1], z = p[3], r = S.pins.point })
				end
			end
		end
	end
	for _, c in (clear or {}) :: { any } do
		table.insert(out, { x = c.x, z = c.z, r = c.r })
	end
	return out
end

-- Would a hole of half-side h at (x, z) touch a pin?
function SlabRules.pinned(pins: { Pin }, x: number, z: number, h: number): boolean
	local reach = h * math.sqrt(2)
	for _, p in pins do
		if (p.x - x) ^ 2 + (p.z - z) ^ 2 < (p.r + reach) ^ 2 then
			return true
		end
	end
	return false
end

-- May a new hole of radius r open at (x, z) beside the live ones (craters of ground "slab" in list)? Returns the
-- reason it may not, or nil. "full" means the caller may restore the oldest (oldest) to make room.
function SlabRules.refuse(S: any, list: { any }, x: number, z: number, r: number): string?
	local h = SlabRules.half(S, r)
	local n, inCell = 0, 0
	local cx, cz = math.floor(x / S.cell), math.floor(z / S.cell)
	for _, c in list do
		if c.ground == "slab" then
			n += 1
			local ch = SlabRules.half(S, c.r)
			if math.abs(c.x - x) < h + ch + S.gap and math.abs(c.z - z) < h + ch + S.gap then
				return "overlap"
			end
			if math.floor(c.x / S.cell) == cx and math.floor(c.z / S.cell) == cz then
				inCell += 1
			end
		end
	end
	if inCell >= S.perCell then
		return "cell"
	end
	if n >= S.maxLive then
		return "full"
	end
	return nil
end

-- The oldest live hole nobody stands in (busy(c): a hero is in it), to restore early for a new one; nil: none
function SlabRules.oldest(list: { any }, busy: ((any) -> boolean)?): any?
	local best = nil
	for _, c in list do
		if c.ground == "slab" and (best == nil or c.born < best.born) and not (busy and busy(c)) then
			best = c
		end
	end
	return best
end

-- Is a point (a hero's feet) inside hole c's square, below its rim plus `above` studs?
function SlabRules.inside(S: any, c: any, x: number, y: number, z: number, above: number): boolean
	local h = SlabRules.half(S, c.r) + 1
	return math.abs(x - c.x) <= h and math.abs(z - c.z) <= h and y <= c.y + above
end

return SlabRules
