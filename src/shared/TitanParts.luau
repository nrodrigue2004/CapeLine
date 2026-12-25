--!strict
-- TitanParts: climbing a giant boss and tearing its parts off, as pure rules for any giant (nate 2026-12-25;
-- Config.Titan). A giant is a web of holds in its own frame (x right, y up, z back from its feet), each riding on a rig
-- segment, joined by hold lines. A climber is somewhere along one line; the stick, read against the camera, moves them
-- along it and on to the next. The device (TitanClient) runs the moves and draws them on the posed body; the server
-- (TitanService) runs near, partAt and canRip on its own numbers. Nothing here knows Roblox, so Lune tests it.

local TitanParts = {}

export type V3 = { number }
export type Hold = { id: string, seg: string, at: V3, part: string?, links: { string } }
export type Web = {
	id: string,
	grow: number,
	holds: { [string]: Hold },
	order: { string },
	crawlGone: { [string]: boolean },
}
-- on the line from hold `a` to hold `b`, `t` of the way
export type Climb = { a: string, b: string, t: number }

-- The web of a giant, or nil for a boss nobody climbs. Reused (built once a boss)
local webs: { [any]: { [string]: Web } } = setmetatable({}, { __mode = "k" }) :: any
function TitanParts.web(Config: any, bossId: string): Web?
	local g = Config.Titan and Config.Titan.giants[bossId]
	if not g then
		return nil
	end
	local by = webs[g]
	if by and by[bossId] then
		return by[bossId]
	end
	local web: Web =
		{ id = bossId, grow = g.grow or 1, holds = {}, order = {}, crawlGone = g.crawlGone or {} }
	for id, h in g.holds do
		web.holds[id] = { id = id, seg = h.seg, at = h.at, part = h.part, links = {} }
		table.insert(web.order, id)
	end
	table.sort(web.order)
	for _, l in g.links do
		table.insert(web.holds[l[1]].links, l[2])
		table.insert(web.holds[l[2]].links, l[1])
	end
	webs[g] = webs[g] or {}
	webs[g][bossId] = web
	return web
end

-- Is this hold there now (some go once it is down on one arm)?
function TitanParts.there(web: Web, id: string, crawling: boolean?): boolean
	return web.holds[id] ~= nil and not (crawling == true and web.crawlGone[id] == true)
end

-- What a hold's place is now: in the giant's own frame, studs from its feet at its real size (the device passes the
-- posed place of every hold, the server the rest pose)
export type Place = (Hold) -> (number, number, number)
function TitanParts.rest(web: Web): Place
	return function(h: Hold)
		return h.at[1] * web.grow, h.at[2] * web.grow, h.at[3] * web.grow
	end
end

function TitanParts.at(web: Web, c: Climb, place: Place): (number, number, number)
	local ax, ay, az = place(web.holds[c.a])
	local bx, by, bz = place(web.holds[c.b])
	return ax + (bx - ax) * c.t, ay + (by - ay) * c.t, az + (bz - az) * c.t
end

local function onLine(
	px: number,
	py: number,
	pz: number,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number
): (number, number)
	local dx, dy, dz = bx - ax, by - ay, bz - az
	local len2 = dx * dx + dy * dy + dz * dz
	local t = if len2 > 1e-6
		then math.clamp(((px - ax) * dx + (py - ay) * dy + (pz - az) * dz) / len2, 0, 1)
		else 0
	local qx, qy, qz = ax + dx * t, ay + dy * t, az + dz * t
	return t, math.sqrt((px - qx) ^ 2 + (py - qy) ^ 2 + (pz - qz) ^ 2)
end

-- The nearest place to hold from (px, py, pz) in the giant's frame, and how far it is
function TitanParts.nearest(
	web: Web,
	px: number,
	py: number,
	pz: number,
	place: Place,
	crawling: boolean?
): (Climb?, number)
	local best: Climb?, bestD = nil, math.huge
	for _, id in web.order do
		if TitanParts.there(web, id, crawling) then
			local h = web.holds[id]
			local ax, ay, az = place(h)
			for _, other in h.links do
				if other > id and TitanParts.there(web, other, crawling) then
					local bx, by, bz = place(web.holds[other])
					local t, d = onLine(px, py, pz, ax, ay, az, bx, by, bz)
					if d < bestD then
						best, bestD = { a = id, b = other, t = t }, d
					end
				end
			end
		end
	end
	return best, bestD
end

-- Move a climber `dist` studs for a stick (sx right, sy up; -1 to 1): along the hold line that points most the way the
-- stick does on this screen. screen(dx, dy, dz) turns a direction in the giant's frame into the camera's right and up.
-- Returns the climber (changed in place) and the studs really moved.
function TitanParts.step(
	web: Web,
	c: Climb,
	sx: number,
	sy: number,
	dist: number,
	place: Place,
	screen: (number, number, number) -> (number, number),
	least: number,
	crawling: boolean?
): (Climb, number)
	local sl = math.sqrt(sx * sx + sy * sy)
	if sl < 0.15 or dist <= 0 then
		return c, 0
	end
	sx, sy = sx / sl, sy / sl
	dist *= math.min(sl, 1)
	local moved = 0
	local function toward(from: string, to: string): (number, number)
		local ax, ay, az = place(web.holds[from])
		local bx, by, bz = place(web.holds[to])
		local dx, dy, dz = bx - ax, by - ay, bz - az
		local len = math.max(1e-3, math.sqrt(dx * dx + dy * dy + dz * dz))
		local u, v = screen(dx / len, dy / len, dz / len)
		-- a line running into the screen still counts by its real direction's little share on it
		local l = math.sqrt(u * u + v * v)
		local dot = if l > 0.12 then (u * sx + v * sy) / l else 0
		return dot, len
	end
	for _ = 1, 6 do
		if dist <= 1e-3 then
			break
		end
		local at: string? = if c.t <= 1e-3 then c.a elseif c.t >= 1 - 1e-3 then c.b else nil
		local from, to, along
		if at then
			local best, bestDot = nil, least
			for _, id in web.holds[at].links do
				if TitanParts.there(web, id, crawling) then
					local dot = toward(at, id)
					if dot > bestDot then
						best, bestDot = id, dot
					end
				end
			end
			if not best then
				break
			end
			from, to, along = at, best, 0
		else
			local fwd = toward(c.a, c.b)
			if math.abs(fwd) < least * 0.6 then
				break
			end
			if fwd > 0 then
				from, to, along = c.a, c.b, c.t
			else
				from, to, along = c.b, c.a, 1 - c.t
			end
		end
		local _, len = toward(from, to)
		local go = math.min(dist, (1 - along) * len)
		along = math.min(1, along + go / len)
		c.a, c.b, c.t = from, to, along
		moved += go
		dist -= math.max(go, 1e-3)
		if at and go <= 1e-3 then
			break
		end
	end
	return c, moved
end

-- The part beside a climber: the hold they are at or by has one, and it is still on (alive(partId)); nil when none
function TitanParts.partAt(web: Web, c: Climb, alive: (string) -> boolean): string?
	local near = if c.t <= 0.5 then c.a else c.b
	local far = if near == c.a then c.b else c.a
	for _, id in { near, far } do
		local p = web.holds[id].part
		if p and alive(p) then
			return p
		end
	end
	return nil
end

-- How far a hero at (px, py, pz), in the giant's frame, is from a part's own spot
function TitanParts.partDist(at: V3, grow: number, px: number, py: number, pz: number): number
	return math.sqrt((at[1] * grow - px) ^ 2 + (at[2] * grow - py) ^ 2 + (at[3] * grow - pz) ^ 2)
end

-- May it be torn off now? (loose enough, and the hero beside it)
function TitanParts.canRip(cfg: any, share: number, dist: number, grow: number): boolean
	return share > 0 and share <= cfg.rip.loose and dist <= cfg.rip.reach * grow
end

-- A world point in a giant's frame (its feet at x, y, z, turned by yaw as Roblox turns), and back
function TitanParts.toLocal(
	x: number,
	y: number,
	z: number,
	yaw: number,
	px: number,
	py: number,
	pz: number
): (number, number, number)
	local dx, dz = px - x, pz - z
	local c, s = math.cos(yaw), math.sin(yaw)
	return dx * c - dz * s, py - y, dx * s + dz * c
end

-- Is everything of a web reachable from every other hold of it (no island a climber could never get to)?
function TitanParts.whole(web: Web, crawling: boolean?): boolean
	local start: string?
	local total = 0
	for _, id in web.order do
		if TitanParts.there(web, id, crawling) then
			start = start or id
			total += 1
		end
	end
	if not start then
		return false
	end
	local seen: { [string]: boolean } = { [start] = true }
	local list, n = { start }, 0
	while #list > 0 do
		local id = table.remove(list) :: string
		n += 1
		for _, o in web.holds[id].links do
			if not seen[o] and TitanParts.there(web, o, crawling) then
				seen[o] = true
				table.insert(list, o)
			end
		end
	end
	return n == total
end

---------------------------------------------------------------------------
-- The torn-off cannon: whose it is, its shots and its clock (one a fight)
---------------------------------------------------------------------------

export type Gun = {
	x: number,
	y: number,
	z: number,
	shots: number,
	by: number?,
	untilT: number,
	readyAt: number,
}
function TitanParts.gun(cfg: any, x: number, y: number, z: number, now: number): Gun
	return {
		x = x,
		y = y,
		z = z,
		shots = cfg.cannon.shots,
		by = nil,
		untilT = now + cfg.cannon.life,
		readyAt = now,
	}
end
-- Pick it up: nobody has it, close enough. Returns whether it is theirs
function TitanParts.take(cfg: any, g: Gun, heroId: number, dist: number, now: number): boolean
	if g.by or g.shots <= 0 or now >= g.untilT or dist > cfg.cannon.pickup then
		return false
	end
	g.by = heroId
	g.readyAt = now + 0.5
	return true
end
-- Fire it: theirs, loaded, not too soon. Returns whether a shot left
function TitanParts.shoot(cfg: any, g: Gun, heroId: number, now: number): boolean
	if g.by ~= heroId or g.shots <= 0 or now < g.readyAt then
		return false
	end
	g.shots -= 1
	g.readyAt = now + cfg.cannon.gap
	return true
end
-- Put it down (or its holder went down or left) at a spot
function TitanParts.drop(g: Gun, x: number, y: number, z: number)
	g.by = nil
	g.x, g.y, g.z = x, y, z
end
function TitanParts.gone(g: Gun, now: number): boolean
	return g.shots <= 0 or (g.by == nil and now >= g.untilT)
end

return TitanParts
