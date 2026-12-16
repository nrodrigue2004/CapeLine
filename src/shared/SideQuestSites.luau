--!strict
-- SideQuestSites: where side quest chains happen in the city (nate's lore, build plan step 11). Pure, so Lune
-- checks the picks for the seeded layout; SideQuestService stands the giver at the door, puts up the sign or
-- the set piece and marks the map.
-- * building(Config, world, id): the building for Config.SideQuests.sites[id]. Downtown: of the buildings that
--   fit (a height in range, no skyscraper crown, `away` studs from the Beacon Tower's plaza, every roof of the
--   prologue's chase row, the Vigil's stairwell and the open squares), the one nearest `near` (studs from the
--   Beacon Tower). Uptown (chain 2's bank): the one nearest `near` from Uptown's landmark tower, `away`.landmark
--   from it. nate (2026-11-17): the Hero Academy is an existing building, not an open square. The Docks and
--   Old Town (lore step 11, the character lines): of that district's buildings (world.buildings, fixed every
--   week) a height in range, `away` studs from every safehouse pad, the Vigil's stairwell and the Foundry door,
--   with a way in on open ground (districtDoor), the one nearest `near` (studs from the district's middle). Any
--   city site with `away.site` also keeps that far from every other city site (buildings and squares).
-- * square(Config, world, id): a site in one of Downtown's open squares (`square`: a Config.City.downtown.open
--   id; nate kept both for The Gala Heist): the square's record { id, x, z, size }.
-- * door(world, b, ox?, oz?): the face of that building that opens on a street (a point 10 studs out is in no
--   building), nearest the plaza (or the point ox, oz): { x, z, fx, fz } (fx, fz: the way out).
-- * place / spot: a site's building or square and where its giver stands (a door, or the square's `spot`).
-- * course(Config, world, id): a rooftop race course (Config.SideQuests.courses, chain 2): `count` roofs of the
--   start site's district from the roof nearest it, heading toward `toward`, every hop inside the 6-roof chase
--   row's rules (hopOk: at least the row's shortest gap apart, an edge-to-edge jump within one Leap, no rise
--   past a Leap's climb), never on the row, a skyscraper or another chain's building.
-- * farm(Config, world, id) (lore step 11, chain 4: The Harvest King): a Farmland site on this week's outskirts
--   tiles (`farm`: a red clapboard barn, a pair of grain silos or a crop field, read from the tile's own plan;
--   `road`: a spot on a farm road), clear of every safehouse, beacon and landmark: { kind, x, z, sx, sz, top,
--   tx, tz, door }. tileLots lists one tile's lots; roadPath runs an escort down a farm road toward town.
-- * outskirts(Config, world, id): a site out in the seeded Suburbs (a site with `lot`, the Suburbs chain's toy
--   shop): of the lots of that kind on Suburbs tiles `rings` out from the hub edge, built with their building
--   (a lot under a safehouse pad stays empty) and a height in range, the one nearest `near` (map studs) that
--   keeps `away` studs from every safehouse, beacon, landmark centre, city district and every other chain site
--   (Downtown ones, and outskirts ones earlier by id). The outskirts change weekly with the seed, so the shop
--   does too; the same seed always picks the same shop. Its door is the front (outskirts buildings face +z).
-- * shore(Config, world, id): a site on the seeded coast (a site with `shore`, the Coast chain's Gull Point
--   Pier): of the coast tiles with that feature in `rings`, the pier whose foot is nearest `near` and keeps the
--   same `away` distances; its way in is the sand at the pier's foot, facing inland. Weekly like the shop.
-- * deep(Config, id) (lore step 11, the Underwater chain): a site on the sea floor (a site with `deep`, a
--   Shared.DeepLayout area), picked by rule from the underwater world, which is fixed (never seeded, so it never
--   moves and needs no tile plans): on a `grid` of seabed spots within `reach` of `near`, the one nearest it in
--   that area whose water is `depth` studs deep, `away`.edge from the area's sides and clear of every sunken
--   cache (away.cache), Sunken Line rescue (away.rescue), the Leviathan Engine's arena (away.arena past its
--   edge), every reef, kelp stand and wreck (away.reef, the layout's boxes) and the deep sites before it by id
--   (away.site): { x, y (the seabed), z, area, depth }. Its way in faces the shore. deepSpot and deepPath pick
--   a side quest goal's spots in the open water round it.
-- * quarry(Config, world, id) (lore step 11, chain 6: The Pit): a spot on the Old Quarry landmark, read from the
--   landmark's own boxes (WorldGen.landmark; hand-placed, so fixed every week): `quarry` "gate" (the gap in its
--   north wall) or "floor" (the open floor point nearest `spot` that keeps `clear` studs from every wall,
--   terrace and boulder): { kind, x, z, sx, sz, top, door }. quarryPlan holds the landmark's floor, walls and gate.
-- * hill(Config, world, id) (lore step 11, the origin lines): a Radio Hill site (`hill`: "terrace") stands on
--   the hill's first terrace, read from the landmark's own boxes (hand-placed: fixed every week), on the side
--   facing town: { kind, x, z, sx, sz, top, door } (door.y the terrace's top).
-- * park(Config, world, id) (2026-11-27, Lane B: the park chains): a site in the city park (`park`: a
--   Config.Park.places id, the carousel or the bandshell), `spot` studs from the place's middle (x, z), on the paved
--   round or apron the park lays round it (hand-placed: fixed every week): { kind, x, z, sx, sz, top, door } (door.y
--   the paving's top, facing out from the place). parkRect is the park's own rectangle (a goal near a park site
-- 	 stays on its paths, SideQuestService).

local HqRules = if script then require(script.Parent.HqRules) else (require :: any)("./HqRules")
local DeepLayout = if script then require(script.Parent.DeepLayout) else (require :: any)("./DeepLayout")
local WorldGen = if script then require(script.Parent.WorldGen) else (require :: any)("./WorldGen")
local WorldMap = if script then require(script.Parent.WorldMap) else (require :: any)("./WorldMap")
local IncidentSpots = if script
	then require(script.Parent.IncidentSpots)
	else (require :: any)("./IncidentSpots")

local SideQuestSites = {}

-- A street race's rings (missions lane QA, 2026-11-23: a hero without Flight must finish every step). They were
-- 30 to 66 studs up in the open air, over whatever stood there, so a Super-speed or Swing hero could not reach them:
-- now they follow open street from `x, z` (IncidentSpots.streetPath, `gap` apart, never over a roof) at `lift` over
-- the street, so any pick runs, leaps or swings through each one. At least one ring, at the start, if the street is
-- boxed in. { x, y, z } each.
function SideQuestSites.raceRings(
	Config: any,
	world: any,
	x: number,
	z: number,
	n: number,
	gap: number,
	lift: number,
	rng: any
): { { number } }
	local path = IncidentSpots.streetPath(Config, world, x, z, n + 1, gap, rng)
	local out = {}
	for i = 2, #path do
		local p = path[i]
		table.insert(out, { p[1], p[2] + lift, p[3] })
	end
	if #out == 0 then
		local p = path[1]
		table.insert(out, { p[1], p[2] + lift, p[3] })
	end
	return out
end

-- y: a deep site's seabed (lore step 11, the Underwater chain); a site on land stands on the ground
export type Door = { x: number, z: number, fx: number, fz: number, y: number? }

local function flat(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local FACES = { { 0, 1 }, { 0, -1 }, { 1, 0 }, { -1, 0 } }

-- The districts whose existing buildings a site may be in (lore step 11: the character lines add the Docks and
-- Old Town to Downtown and Uptown)
SideQuestSites.CITY = { Downtown = true, Uptown = true, Docks = true, OldTown = true }

-- Is this a site inside an existing city building (not a square, an outskirts lot, a farm, the quarry or the
-- deep)?
function SideQuestSites.isBuilding(st: any): boolean
	return type(st) == "table"
		and SideQuestSites.CITY[st.district] == true
		and not st.square
		and not SideQuestSites.isOutskirts(st)
		and not st.farm
		and not st.road
		and not st.quarry
		and not st.deep
end

-- The middles of the other city sites (buildings and open squares) a site with `away.site` keeps clear of (lore
-- step 11, the character lines): every one that keeps no such distance itself, and those earlier by id, so two
-- sites never wait on each other
-- (worked out once per world, Config and site: every candidate building checks the same list)
local othersMemo: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local function cityOthers(Config: any, world: any, id: string): { { number } }
	local byWorld = othersMemo[world]
	if not byWorld then
		byWorld = setmetatable({}, { __mode = "k" })
		othersMemo[world] = byWorld
	end
	local byConfig = byWorld[Config]
	if not byConfig then
		byConfig = {}
		byWorld[Config] = byConfig
	end
	if byConfig[id] then
		return byConfig[id]
	end
	local out = {}
	byConfig[id] = out
	for other, o in Config.SideQuests.sites do
		local waits = o.away and o.away.site ~= nil
		if other ~= id and (SideQuestSites.isBuilding(o) or o.square) and (not waits or other < id) then
			local b = SideQuestSites.place(Config, world, other)
			if b then
				table.insert(out, { b.x, b.z })
			end
		end
	end
	return out
end

local function clearOfSites(Config: any, world: any, st: any, id: string?, b: any): boolean
	local gap = st.away and st.away.site
	if not gap or not id then
		return true
	end
	for _, o in cityOthers(Config, world, id) do
		if flat(b.x, b.z, o[1], o[2]) < gap then
			return false
		end
	end
	return true
end

-- Does building b keep every distance site st asks for? (id: the site's own, for `away.site`)
function SideQuestSites.fits(Config: any, world: any, st: any, b: any, id: string?): boolean
	local a = st.away
	if b.crown or b.h < st.height[1] or b.h > st.height[2] then
		return false
	end
	if st.district == "Uptown" then
		-- chain 2's bank: clear of Uptown's landmark tower and the plaza round it
		local lm = world.uptown.landmark
		return flat(b.x, b.z, lm.x, lm.z) >= a.landmark and clearOfSites(Config, world, st, id, b)
	end
	local L = world.downtown
	local bt = L.beacon
	if flat(b.x, b.z, bt.x, bt.z) < a.plaza then
		return false
	end
	for _, r in L.row or {} do
		if flat(b.x, b.z, r.x, r.z) < a.row then
			return false
		end
	end
	local hd = HqRules.heroDoor(Config, world)
	if hd and flat(b.x, b.z, hd.x, hd.z) < a.door then
		return false
	end
	for _, o in L.open or {} do
		if math.abs(b.x - o.x) <= o.size / 2 + a.open and math.abs(b.z - o.z) <= o.size / 2 + a.open then
			return false
		end
	end
	return clearOfSites(Config, world, st, id, b)
end

-- The middle of a Config.City district's rectangle
function SideQuestSites.districtMid(Config: any, district: string): (number, number)
	local d = Config.City.districts[district]
	return (d.minX + d.maxX) / 2, (d.minZ + d.maxZ) / 2
end

-- Is a point on open ground (no building, fence or prop on it in the heightmap)?
local function openGround(Config: any, world: any, x: number, z: number): boolean
	return not world.heights or WorldMap.heightAt(world, x, z) <= Config.City.ground.y + 1.5
end

-- The way into a Docks or Old Town building (lore step 11, the character lines): the face whose step-out
-- points (6 and 10 studs) are open ground in the heightmap (those districts' buildings are not all in
-- world.buildings), nearest the district's middle, or nil
function SideQuestSites.districtDoor(Config: any, world: any, b: any, district: string): Door?
	local mx, mz = SideQuestSites.districtMid(Config, district)
	local best: Door? = nil
	local bestD = math.huge
	for _, f in FACES do
		local half = if f[1] ~= 0 then b.sx / 2 else b.sz / 2
		local ok = true
		for _, out in { 6, 10, 14 } do
			for _, side in { -3, 0, 3 } do
				local px = b.x + f[1] * (half + out) + f[2] * side
				local pz = b.z + f[2] * (half + out) + f[1] * side
				if not openGround(Config, world, px, pz) then
					ok = false
				end
			end
		end
		local x, z = b.x + f[1] * (half + 6), b.z + f[2] * (half + 6)
		local d = flat(x, z, mx, mz)
		if ok and d < bestD then
			best, bestD = { x = x, z = z, fx = f[1], fz = f[2] }, d
		end
	end
	return best
end

-- Does a Docks or Old Town building keep every distance its site asks for (lore step 11, the character lines)?
-- `away`: pad (every safehouse), door (the Vigil's stairwell and the Foundry door), site (other city sites);
-- its height (body top less base) in range, and a way in on open ground.
function SideQuestSites.districtFits(Config: any, world: any, st: any, b: any, id: string?): boolean
	local a = st.away
	local h = b.top - b.base
	if b.crown or h < st.height[1] or h > st.height[2] then
		return false
	end
	for _, s in world.safehouses do
		if flat(b.x, b.z, s.x, s.z) < a.pad then
			return false
		end
	end
	local hd = HqRules.heroDoor(Config, world)
	local fd = world.spots and world.spots.foundryDoor
	for _, dr in { hd, fd } do
		if dr and flat(b.x, b.z, dr.x, dr.z) < a.door then
			return false
		end
	end
	if not SideQuestSites.districtDoor(Config, world, b, st.district) then
		return false
	end
	return clearOfSites(Config, world, st, id, b)
end

-- The Docks or Old Town building a site is in: of that district's buildings in world.buildings (fixed: the hub
-- never moves with the weekly seed) that fit, the one nearest `near` (studs from the district's middle)
local function districtBuilding(Config: any, world: any, id: string, st: any): any?
	if not world or not world.buildings then
		return nil
	end
	local mx, mz = SideQuestSites.districtMid(Config, st.district)
	local tx, tz = mx + st.near[1], mz + st.near[2]
	local best, bestD = nil, math.huge
	for _, b in world.buildings do
		if b.district == st.district then
			local d = flat(b.x, b.z, tx, tz)
			if d < bestD and SideQuestSites.districtFits(Config, world, st, b, id) then
				best, bestD = b, d
			end
		end
	end
	return best
end

-- The building a site is in, or nil (no such district, a square site, or nothing fits)
function SideQuestSites.building(Config: any, world: any, id: string): any?
	local st = Config.SideQuests.sites[id]
	if
		not st
		or st.square
		or SideQuestSites.isOutskirts(st)
		or st.farm
		or st.road
		or st.quarry
		or st.deep
		or st.hill
		or st.park
	then
		return nil
	end
	if st.district == "Docks" or st.district == "OldTown" then
		return districtBuilding(Config, world, id, st)
	end
	local L, ox, oz
	if st.district == "Uptown" then
		L = world and world.uptown
		if not L or not L.landmark then
			return nil
		end
		ox, oz = L.landmark.x, L.landmark.z
	else
		L = world and world.downtown
		if not L or not L.beacon then
			return nil
		end
		ox, oz = L.beacon.x, L.beacon.z
	end
	local tx, tz = ox + st.near[1], oz + st.near[2]
	local best, bestD = nil, math.huge
	for _, b in L.buildings do
		local d = flat(b.x, b.z, tx, tz)
		if d < bestD and SideQuestSites.fits(Config, world, st, b, id) then
			best, bestD = b, d
		end
	end
	return best
end

-- The way in: the street-side face nearest the plaza (or the point ox, oz)
function SideQuestSites.door(world: any, b: any, ox: number?, oz: number?): Door
	local tx = ox or world.downtown.beacon.x
	local tz = oz or world.downtown.beacon.z
	local best: Door? = nil
	local bestD = math.huge
	for _, f in FACES do
		local half = if f[1] ~= 0 then b.sx / 2 else b.sz / 2
		local x, z = b.x + f[1] * (half + 10), b.z + f[2] * (half + 10)
		local clear = true
		for _, o in world.buildings do
			for _, out in { 6, 10 } do
				local px, pz = b.x + f[1] * (half + out), b.z + f[2] * (half + out)
				if math.abs(px - o.x) < o.sx / 2 + 2 and math.abs(pz - o.z) < o.sz / 2 + 2 then
					clear = false
				end
			end
		end
		local d = flat(x, z, tx, tz)
		if clear and d < bestD then
			best, bestD =
				{ x = b.x + f[1] * (half + 6), z = b.z + f[2] * (half + 6), fx = f[1], fz = f[2] }, d
		end
	end
	return best or { x = b.x, z = b.z + b.sz / 2 + 6, fx = 0, fz = 1 }
end

-----------------------------------------------------------------------------------------------------------
-- Outskirts sites (the seeded Suburbs)
-----------------------------------------------------------------------------------------------------------

-- Is this site out in the outskirts (picked from a Suburbs lot, or a coast tile's feature with `shore`) rather
-- than in a Downtown building?
function SideQuestSites.isOutskirts(st: any): boolean
	return type(st) == "table" and (st.lot ~= nil or st.shore ~= nil)
end

-- Is this an outskirts site on the coast (a `shore` feature: The Salt Dogs' pier)?
function SideQuestSites.isShore(st: any): boolean
	return type(st) == "table" and st.shore ~= nil
end

-- A shore site's way in (lore step 11, the Coast chain): on the sand 14 studs in from the pier's foot (clear of
-- the deck's 10-stud height cell), facing inland, where the giver stands
function SideQuestSites.shoreDoor(b: any): Door
	local p = b.pier
	return { x = p.foot[1] - p.ox * 14, z = p.foot[2] - p.oz * 14, fx = -p.ox, fz = -p.oz }
end

-- A site's way in once its outskirts building (or pier) is known
local function outskirtsDoor(st: any, b: any): Door
	return if SideQuestSites.isShore(st) then SideQuestSites.shoreDoor(b) else SideQuestSites.frontDoor(b)
end

-- Distance from a point to a rectangle (0 inside it)
local function toRect(x: number, z: number, r: any): number
	local dx = math.max(r.minX - x, 0, x - r.maxX)
	local dz = math.max(r.minZ - z, 0, z - r.maxZ)
	return math.sqrt(dx * dx + dz * dz)
end

-- The front door of an outskirts building (its +z face, where the kit puts the shop window and mailbox)
function SideQuestSites.frontDoor(b: any): Door
	return { x = b.x, z = b.z + b.sz / 2 + 6, fx = 0, fz = 1 }
end

-- The centres of the other chain sites this one keeps away from (Downtown sites, and outskirts sites that come
-- earlier by id, so two outskirts sites never wait on each other)
local function otherSites(Config: any, world: any, id: string): { { number } }
	local out = {}
	for other, st in Config.SideQuests.sites do
		-- (a deep site under the sea keeps apart from the other deep sites only: SideQuestSites.deep)
		if other ~= id and not SideQuestSites.isDeep(st) then
			local b = nil
			if not SideQuestSites.isOutskirts(st) then
				b = SideQuestSites.place(Config, world, other)
			elseif other < id then
				b = SideQuestSites.outskirts(Config, world, other)
			end
			if b then
				table.insert(out, { b.x, b.z })
			end
		end
	end
	return out
end

-- Does an outskirts building keep every distance its site asks for?
function SideQuestSites.outskirtsFits(
	Config: any,
	world: any,
	st: any,
	b: any,
	others: { { number } }?
): boolean
	local a = st.away
	local gy = Config.City.ground.y
	-- (a shore site's pier has no height rule: its deck is the beach's own)
	if st.height and (b.h < st.height[1] or b.h > st.height[2]) then
		return false
	end
	for _, s in world.safehouses do
		if flat(b.x, b.z, s.x, s.z) < a.pad then
			return false
		end
	end
	for _, bc in world.beacons do
		if flat(b.x, b.z, bc.x, bc.z) < a.beacon then
			return false
		end
	end
	for _, lm in Config.World.landmarks do
		local x0, z0 = WorldGen.tileOrigin(Config.City, lm.tx, lm.tz)
		local half = lm.size * Config.City.tile / 2
		if flat(b.x, b.z, x0 + half, z0 + half) < a.landmark then
			return false
		end
	end
	for _, d in Config.City.districts do
		if toRect(b.x, b.z, d) < a.district then
			return false
		end
	end
	for _, o in others or {} do
		if flat(b.x, b.z, o[1], o[2]) < a.site then
			return false
		end
	end
	-- the way in is open ground (not a fence, a tree or the next lot's house; for a pier, the sand at its foot)
	local door = outskirtsDoor(st, b)
	if world.heights and WorldMap.heightAt(world, door.x, door.z) > gy + 1.5 then
		return false
	end
	return true
end

-- picks per world, kept once found: CityBuilder drops world.tilePlans after building, so a site read later
-- (a giver met an hour in) uses the pick made while the plans were there (SideQuestSites.warm)
local outskirtsCache: { [any]: { [string]: any } } = setmetatable({}, { __mode = "k" }) :: any

-- The outskirts building a site is in, or nil: { x, z, sx, sz, h, top, tx, tz, lot }
function SideQuestSites.outskirts(Config: any, world: any, id: string): any?
	local st = Config.SideQuests.sites[id]
	if not SideQuestSites.isOutskirts(st) or not world or not world.tiles then
		return nil
	end
	local byWorld = outskirtsCache[world]
	if byWorld and byWorld[id] ~= nil then
		return byWorld[id] or nil
	end
	local best
	if SideQuestSites.isShore(st) then
		-- read from WorldGen, never the plans; (2026-12-16, nate: "stuck on building the city 98%") kept like the
		-- lots' picks: each shore search asks every older site where it is, so uncached shore picks searched again
		-- inside each other (about 6 s of the build's last frame)
		best = SideQuestSites.shore(Config, world, id)
	else
		if not world.tilePlans or #world.tilePlans == 0 then
			return nil
		end
		best = SideQuestSites.pickOutskirts(Config, world, id, st)
	end
	if not byWorld then
		byWorld = {}
		outskirtsCache[world] = byWorld
	end
	byWorld[id] = best or false
	return best
end

-- Every outskirts site's pick, made now while world.tilePlans still holds the tiles' boxes
-- (`step`, 2026-12-16: called between sites, so the server can yield a frame)
function SideQuestSites.warm(Config: any, world: any, step: (() -> ())?)
	for id, st in Config.SideQuests.sites do
		if SideQuestSites.isOutskirts(st) then
			SideQuestSites.outskirts(Config, world, id)
			if step then
				step()
			end
		end
	end
end

-- The crop fields that carry a side quest's field set (SideQuestSets.FIELDS, 2026-11-27): { x0, x1, z0, z1 }
-- each, so CityBuilder leaves their crop rows out and the set stands on bare soil
function SideQuestSites.setFields(Config: any, world: any): { { number } }
	local out = {}
	for id, st in Config.SideQuests.sites do
		if st.farm == "field" and st.set ~= nil then
			local b = SideQuestSites.place(Config, world, id)
			if b then
				table.insert(out, { b.x - b.sx / 2, b.x + b.sx / 2, b.z - b.sz / 2, b.z + b.sz / 2 })
			end
		end
	end
	return out
end

-- Is this box's middle on one of those fields?
function SideQuestSites.onSetField(rects: { { number } }, b: any): boolean
	for _, r in rects do
		if b.cx > r[1] and b.cx < r[2] and b.cz > r[3] and b.cz < r[4] then
			return true
		end
	end
	return false
end

-- (2026-12-16, nate: "stuck on building the city 98%") every Suburbs lot of the outskirts with the plain building
-- body standing inside it, found once per world: each site's search re-walked every tile's lots and every box of
-- the tile (about 0.4 s a site, 6-7 s in one frame for the 15 outskirts sites, past Studio's script timeout)
local lotCache: { [any]: { any } } = setmetatable({}, { __mode = "k" }) :: any
local function lotBodies(Config: any, world: any): { any }
	local have = lotCache[world]
	if have then
		return have
	end
	local w = Config.World
	local out = {}
	for _, plan in world.tilePlans do
		local tx, tz = plan.tx, plan.tz
		local lots = WorldGen.suburbLots(Config.City, w, world.tiles, tx, tz)
		if #lots > 0 then
			local bodies = {}
			for _, x in plan.boxes do
				if x.kind == "building" and x.shape == nil then
					table.insert(bodies, x)
				end
			end
			for _, lot in lots do
				for _, x in bodies do
					if x.cx > lot.x0 and x.cx < lot.x1 and x.cz > lot.z0 and x.cz < lot.z1 then
						table.insert(
							out,
							{ tx = tx, tz = tz, ring = WorldGen.ring(w, tx, tz), lot = lot, body = x }
						)
						break
					end
				end
			end
		end
	end
	lotCache[world] = out
	return out
end

-- The search behind SideQuestSites.outskirts (no cache of its own; the lots' bodies are found once a world)
function SideQuestSites.pickOutskirts(Config: any, world: any, id: string, st: any): any?
	local others = otherSites(Config, world, id)
	local best, bestD = nil, math.huge
	for _, e in lotBodies(Config, world) do
		if e.lot.kind == st.lot and e.ring >= st.rings[1] and e.ring <= st.rings[2] then
			local body = e.body
			local b = {
				x = body.cx,
				z = body.cz,
				sx = body.sx,
				sz = body.sz,
				h = body.sy,
				top = body.cy + body.sy / 2,
				tx = e.tx,
				tz = e.tz,
				lot = e.lot,
			}
			local d = flat(b.x, b.z, st.near[1], st.near[2])
			if d < bestD and SideQuestSites.outskirtsFits(Config, world, st, b, others) then
				best, bestD = b, d
			end
		end
	end
	return best
end

-- A shore site's pier (lore step 11, the Coast chain: The Salt Dogs' Gull Point Pier), or nil: of the coast
-- tiles in `rings` whose feature is `shore` (Shared.WorldGen.COAST; only "pier" has a placing rule), the one
-- whose foot is nearest `near` and keeps every `away` distance (the same rule as a Suburbs lot). The record is
-- { x, z (the pier's foot on the sand), sx, sz (its deck), h, top, tx, tz, pier }.
function SideQuestSites.shore(Config: any, world: any, id: string): any?
	local st = Config.SideQuests.sites[id]
	if not SideQuestSites.isShore(st) or st.shore ~= "pier" or not world or not world.tiles then
		return nil
	end
	local w = Config.World
	local gy = Config.City.ground.y
	local others = otherSites(Config, world, id)
	local best, bestD = nil, math.huge
	for tz = 0, w.tiles - 1 do
		for tx = 0, w.tiles - 1 do
			local ring = WorldGen.ring(w, tx, tz)
			if ring >= st.rings[1] and ring <= st.rings[2] then
				local p = WorldGen.pier(Config.City, w, world.tiles, tx, tz)
				if p then
					local b = {
						x = p.foot[1],
						z = p.foot[2],
						sx = p.sx,
						sz = p.sz,
						h = 0,
						top = gy + 2.5, -- the deck
						tx = tx,
						tz = tz,
						pier = p,
					}
					local d = flat(b.x, b.z, st.near[1], st.near[2])
					if d < bestD and SideQuestSites.outskirtsFits(Config, world, st, b, others) then
						best, bestD = b, d
					end
				end
			end
		end
	end
	return best
end

-- A square site's open square (chain 2: The Gala Heist), or nil
function SideQuestSites.square(Config: any, world: any, id: string): any?
	local st = Config.SideQuests.sites[id]
	local L = world and world.downtown
	if not st or not st.square or not L then
		return nil
	end
	for _, o in L.open or {} do
		if o.id == st.square then
			return o
		end
	end
	return nil
end

-- A site's building (or open square, or outskirts lot's building) and its way in, or nil. A square's way in is
-- its `spot` (studs from the square's middle), facing out of the square's nearer side; an outskirts building's
-- is its front.
function SideQuestSites.place(Config: any, world: any, id: string): (any?, Door?)
	local st = Config.SideQuests.sites[id]
	if not st then
		return nil, nil
	end
	if SideQuestSites.isOutskirts(st) then
		local b = SideQuestSites.outskirts(Config, world, id)
		if not b then
			return nil, nil
		end
		return b, outskirtsDoor(st, b)
	end
	if SideQuestSites.isDeep(st) then
		-- lore step 11, the Underwater chain: a spot on the sea floor (the underwater world never changes)
		local d = SideQuestSites.deep(Config, id)
		if not d then
			return nil, nil
		end
		return d, SideQuestSites.deepDoor(d)
	end
	if st.square then
		local o = SideQuestSites.square(Config, world, id)
		if not o then
			return nil, nil
		end
		local s = st.spot or { 0, 0 }
		return o, { x = o.x + s[1], z = o.z + s[2], fx = 0, fz = if s[2] < 0 then -1 else 1 }
	end
	if st.quarry then
		-- lore step 11, chain 6: a spot on the Old Quarry landmark (its gate or its floor)
		local q = SideQuestSites.quarry(Config, world, id)
		if not q then
			return nil, nil
		end
		return q, q.door
	end
	if st.farm or st.road then
		-- lore step 11, chain 4: a Farmland site on the outskirts tiles
		local lot = SideQuestSites.farm(Config, world, id)
		if not lot then
			return nil, nil
		end
		return lot, lot.door
	end
	if st.park then
		-- 2026-11-27: a spot on the paving round one of the city park's places (the park never moves)
		local pk = SideQuestSites.park(Config, world, id)
		if not pk then
			return nil, nil
		end
		return pk, pk.door
	end
	if st.hill then
		-- lore step 11, the origin lines: a spot on Radio Hill's first terrace (the landmark never moves)
		local h = SideQuestSites.hill(Config, world, id)
		if not h then
			return nil, nil
		end
		return h, h.door
	end
	local b = SideQuestSites.building(Config, world, id)
	if not b then
		return nil, nil
	end
	if st.district == "Uptown" then
		local lm = world.uptown.landmark
		return b, SideQuestSites.door(world, b, lm.x, lm.z)
	end
	if st.district == "Docks" or st.district == "OldTown" then
		return b, SideQuestSites.districtDoor(Config, world, b, st.district)
	end
	return b, SideQuestSites.door(world, b)
end

-- Where a site is on the ground (its door or its square's spot), or nil
function SideQuestSites.spot(Config: any, world: any, id: string): (number?, number?)
	local _, door = SideQuestSites.place(Config, world, id)
	if not door then
		return nil, nil
	end
	return door.x, door.z
end

---------------------------------------------------------------------------
-- Deep sites (lore step 11, the Underwater chain: The Sunken City)
---------------------------------------------------------------------------

-- Is this site on the sea floor (a `deep` area of Shared.DeepLayout)?
function SideQuestSites.isDeep(st: any): boolean
	return type(st) == "table" and st.deep ~= nil
end

-- The underwater world, built once per Config (DeepLayout is fixed: the same layout on every server)
local deepCache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local function deepWorld(Config: any): any
	local hit = deepCache[Config]
	if not hit then
		hit = { layout = DeepLayout.build(Config), picks = {} }
		deepCache[Config] = hit
	end
	return hit
end

-- The open sea a goal or a site may use: the Coral Shelf or the open sea ring (never the harbour basin or the
-- Sunken Line, which hold the commuter rescues, nor the Trench, whose depths run at the hardest zone floor)
local OPEN = { shelf = true, sea = true }

-- How far (x, z) is inside its ring area's sides: the land's edge, the ring's outer wall and, on the shelf,
-- its east and west ends (0 or less outside)
local function inside(Config: any, area: string, x: number, z: number): number
	local half = Config.City.mapSize / 2
	local D = Config.Deep
	local d = math.max(math.abs(x), math.abs(z)) - half
	local m = math.min(d, D.ring.width - d)
	if area == "shelf" then
		m = math.min(m, x - D.shelf.minX, D.shelf.maxX - x)
	end
	return m
end

-- Does a spot on the sea floor keep a deep site's distances? (all but the other sites)
function SideQuestSites.deepFits(Config: any, st: any, x: number, z: number): boolean
	local a = st.away
	if DeepLayout.area(Config, x, z, nil) ~= st.deep then
		return false
	end
	local floor = DeepLayout.floorAt(Config, x, z, nil)
	if not floor then
		return false
	end
	local depth = Config.World.coast.waterY - floor
	if depth < st.depth[1] or depth > st.depth[2] then
		return false
	end
	if inside(Config, st.deep, x, z) < a.edge then
		return false
	end
	local L = deepWorld(Config).layout
	local ar = L.arena
	if flat(x, z, ar.x, ar.z) - ar.radius < a.arena then
		return false
	end
	for _, c in L.caches do
		if flat(x, z, c.x, c.z) < a.cache then
			return false
		end
	end
	for _, r in L.rescues do
		if flat(x, z, r.x, r.z) < a.rescue then
			return false
		end
	end
	-- reefs, kelp and wrecks: clear of every box's footprint (its longest side, so a turned box counts too)
	for _, b in L.boxes do
		local r = math.max(b.sx, b.sz) / 2 + a.reef
		if math.abs(b.cx - x) < r and math.abs(b.cz - z) < r and flat(x, z, b.cx, b.cz) < r then
			return false
		end
	end
	return true
end

-- A deep site's spot on the sea floor, or nil (no such site, or nothing fits): { x, y, z, area, depth }
function SideQuestSites.deep(Config: any, id: string): any?
	local st = Config.SideQuests.sites[id]
	if not SideQuestSites.isDeep(st) then
		return nil
	end
	local dw = deepWorld(Config)
	if dw.picks[id] ~= nil then
		return dw.picks[id] or nil
	end
	-- the deep sites before this one by id (each keeps away.site from them)
	local others = {}
	for other, o in Config.SideQuests.sites do
		if other < id and SideQuestSites.isDeep(o) then
			local p = SideQuestSites.deep(Config, other)
			if p then
				table.insert(others, p)
			end
		end
	end
	local g = st.grid
	local n = math.floor(st.reach / g)
	local best, bestD = nil, math.huge
	for i = -n, n do
		for j = -n, n do
			local x, z = st.near[1] + i * g, st.near[2] + j * g
			local d = flat(x, z, st.near[1], st.near[2])
			if d <= st.reach and d < bestD and SideQuestSites.deepFits(Config, st, x, z) then
				local ok = true
				for _, o in others do
					if flat(x, z, o.x, o.z) < st.away.site then
						ok = false
					end
				end
				if ok then
					best, bestD = { x = x, z = z }, d
				end
			end
		end
	end
	if best then
		local floor = DeepLayout.floorAt(Config, best.x, best.z, nil) :: number
		best = {
			x = best.x,
			y = floor,
			z = best.z,
			area = st.deep,
			depth = Config.World.coast.waterY - floor,
			sx = 8,
			sz = 8,
		}
	end
	dw.picks[id] = best or false
	return best
end

-- A deep site's way in: the spot itself on the seabed, facing the shore (the nearer map edge)
function SideQuestSites.deepDoor(d: any): Door
	local fx, fz = 0, -1
	if math.abs(d.x) > math.abs(d.z) then
		fx, fz = if d.x > 0 then -1 else 1, 0
	elseif d.z < 0 then
		fz = 1
	end
	return { x = d.x, z = d.z, fx = fx, fz = fz, y = d.y }
end

-- Is (x, y, z) open sea a deep goal may use: underwater play space on the shelf or the open ring, clear of the
-- Leviathan Engine's arena by `arena` studs?
function SideQuestSites.openSea(Config: any, x: number, y: number, z: number, arena: number): boolean
	local area = DeepLayout.area(Config, x, z, y)
	if not area or not OPEN[area] or not DeepLayout.underwater(Config, x, y, z) then
		return false
	end
	local ar = deepWorld(Config).layout.arena
	return flat(x, z, ar.x, ar.z) - ar.radius >= arena and inside(Config, area, x, z) >= 10
end

-- A goal's spot on the sea floor r0 to r1 studs from (x, z) (lore step 11, the Underwater chain): a random
-- open-sea spot (rnd() in [0, 1)), 2 studs over the seabed; nil when none fits
function SideQuestSites.deepSpot(
	Config: any,
	x: number,
	z: number,
	r0: number,
	r1: number,
	rnd: () -> number
): { number }?
	local arena = Config.SideQuests.deep.arena
	for _ = 1, 40 do
		local a = rnd() * math.pi * 2
		local r = r0 + rnd() * math.max(0, r1 - r0)
		local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
		local floor = DeepLayout.floorAt(Config, px, pz, nil)
		if floor and SideQuestSites.openSea(Config, px, floor + 2, pz, arena) then
			return { px, floor + 2, pz }
		end
	end
	return nil
end

-- A swim through open water from (x, z) (a deep race's rings, a deep chase's legs): n points `gap` apart, each
-- turned a little from the last (rnd() in [0, 1)), at mid depth (`lift` share of the way from the seabed to the
-- surface, at least 4 under it); a turn that would leave the open sea bends back. At least 2 points, or nil.
function SideQuestSites.deepPath(
	Config: any,
	x: number,
	z: number,
	n: number,
	gap: number,
	lift: number,
	rnd: () -> number
): { { number } }?
	local arena = Config.SideQuests.deep.arena
	local wy = Config.World.coast.waterY
	local path = {}
	local px, pz = x, z
	local heading = rnd() * math.pi * 2
	for _ = 1, n do
		local placed = false
		for t = 0, 11 do
			local a = heading + (rnd() - 0.5) * 1.2 + t * math.pi / 6
			local qx, qz = px + math.cos(a) * gap, pz + math.sin(a) * gap
			local floor = DeepLayout.floorAt(Config, qx, qz, nil)
			if floor then
				local y = math.min(floor + (wy - floor) * lift, wy - 4)
				if SideQuestSites.openSea(Config, qx, y, qz, arena) then
					table.insert(path, { qx, y, qz })
					px, pz, heading = qx, qz, a
					placed = true
					break
				end
			end
		end
		if not placed then
			break
		end
	end
	return if #path >= 2 then path else nil
end

---------------------------------------------------------------------------
-- Rooftop race courses (chain 2: The Gala Heist with Rooftop Racers)
---------------------------------------------------------------------------

-- The gap between two roofs' edges (0 when they touch or overlap)
function SideQuestSites.edge(a: any, b: any): number
	local dx = math.max(0, math.abs(a.x - b.x) - (a.sx + b.sx) / 2)
	local dz = math.max(0, math.abs(a.z - b.z) - (a.sz + b.sz) / 2)
	return math.sqrt(dx * dx + dz * dz)
end

-- Is the hop from roof a to roof b inside the 6-roof chase row's rules? (Config.Story.opening.roofs: at least
-- gap[1] apart centre to centre and no rise past a Leap's climb; the jump, edge to edge, within
-- Config.SideQuests.courses.jump, the widest the row's own rule allows on its narrowest roofs)
function SideQuestSites.hopOk(Config: any, a: any, b: any): boolean
	local R = Config.Story.opening.roofs
	return flat(a.x, a.z, b.x, b.z) >= R.gap[1]
		and SideQuestSites.edge(a, b) <= Config.SideQuests.courses.jump
		and b.top <= a.top + R.climb
end

-- The roofs a course may use in a district: real roofs (no crown, minH to maxH tall), never the chase row,
-- never another chain's building (keep: the course's own site building, which it may start on)
local function roofPool(Config: any, world: any, district: string, keep: any?): { any }
	local R = Config.Story.opening.roofs
	local gy = Config.City.ground.y
	local skip = {}
	for sid, st in Config.SideQuests.sites do
		if not st.square then
			local sb = SideQuestSites.building(Config, world, sid)
			if sb and sb ~= keep then
				skip[math.floor(sb.x) .. "," .. math.floor(sb.z)] = true
			end
		end
	end
	local row = world.downtown and world.downtown.row or {}
	local out = {}
	for _, b in world.buildings do
		local h = b.top - gy
		if b.district == district and not b.crown and h >= R.minH and h <= R.maxH then
			local onRow = false
			for _, r in row do
				if math.abs(r.x - b.x) < 1 and math.abs(r.z - b.z) < 1 then
					onRow = true
				end
			end
			if not onRow and not skip[math.floor(b.x) .. "," .. math.floor(b.z)] then
				table.insert(out, b)
			end
		end
	end
	table.sort(out, function(p, q)
		return p.id < q.id
	end)
	return out
end

-- A course's roofs in running order (world building records: x, z, sx, sz, top, id), or nil
function SideQuestSites.course(Config: any, world: any, id: string): { any }?
	local C = Config.SideQuests.courses
	local cs = C and C[id]
	local st = cs and Config.SideQuests.sites[cs.from]
	if not cs or not st or not world or not world.buildings then
		return nil
	end
	local sx, sz = SideQuestSites.spot(Config, world, cs.from)
	if not sx or not sz then
		return nil
	end
	local tx, tz
	if type(cs.toward) == "string" then
		tx, tz = SideQuestSites.spot(Config, world, cs.toward)
	elseif type(cs.toward) == "table" then
		tx, tz = sx + cs.toward[1], sz + cs.toward[2]
	end
	if not tx or not tz then
		return nil
	end
	local fx, fz, gx, gz = sx :: number, sz :: number, tx :: number, tz :: number
	local keep = if st.square then nil else SideQuestSites.building(Config, world, cs.from)
	local district = if st.square then "Downtown" else st.district
	local pool = roofPool(Config, world, district, keep)
	-- `avoid`: other courses whose roofs this one leaves alone (so two runs from one site differ)
	if type(cs.avoid) == "table" then
		local taken = {}
		for _, other in cs.avoid do
			for _, b in (other ~= id and SideQuestSites.course(Config, world, other)) or {} do
				taken[b] = true
			end
		end
		local kept = {}
		for _, b in pool do
			if not taken[b] then
				table.insert(kept, b)
			end
		end
		pool = kept
	end
	-- the start: the site's own roof (the crew goes up through the bank), else the roofs nearest the spot
	local starts = {}
	for _, b in pool do
		local own = keep ~= nil and math.abs(b.x - keep.x) < 1 and math.abs(b.z - keep.z) < 1
		local d = flat(b.x, b.z, fx, fz)
		if own or d <= C.startNear then
			table.insert(starts, { b = b, d = if own then -1 else d })
		end
	end
	table.sort(starts, function(p, q)
		if p.d ~= q.d then
			return p.d < q.d
		end
		return p.b.id < q.b.id
	end)
	local budget = 20000 -- hop tries: a course takes far fewer, so a dead end never stalls a server
	for _, s in starts do
		local path = { s.b }
		local used = { [s.b] = true }
		local function grow(): boolean
			if #path >= cs.count then
				return true
			end
			local cur = path[#path]
			local options = {}
			for _, b in pool do
				if not used[b] and SideQuestSites.hopOk(Config, cur, b) then
					table.insert(options, b)
				end
			end
			-- head for the finish: the nearest to it first (ties by id, so every server builds the same course)
			table.sort(options, function(p, q)
				local dp, dq = flat(p.x, p.z, gx, gz), flat(q.x, q.z, gx, gz)
				if dp ~= dq then
					return dp < dq
				end
				return p.id < q.id
			end)
			for _, b in options do
				budget -= 1
				if budget <= 0 then
					return false
				end
				table.insert(path, b)
				used[b] = true
				if grow() then
					return true
				end
				table.remove(path)
				used[b] = nil
			end
			return false
		end
		if grow() then
			return path
		end
	end
	return nil
end

-- A course's length in studs, roof centre to roof centre
function SideQuestSites.length(path: { any }): number
	local n = 0
	for i = 2, #path do
		n += flat(path[i].x, path[i].z, path[i - 1].x, path[i - 1].z)
	end
	return n
end

---------------------------------------------------------------------------
-- Farmland sites (lore step 11, chain 4: The Harvest King)
---------------------------------------------------------------------------

SideQuestSites.FARM_KINDS = { barn = true, silo = true, field = true }

local lotCache: { [any]: { [number]: { any } } } = setmetatable({}, { __mode = "k" }) :: any
local farmCache: { [any]: { [any]: any } } = setmetatable({}, { __mode = "k" }) :: any

-- Is tile (tx, tz) one of this week's Farmland tiles (not a hand-placed safehouse or windmill tile)?
local function farmTile(Config: any, world: any, tx: number, tz: number): any?
	local W = Config.World
	if not world or not world.tiles or tx < 0 or tz < 0 or tx >= W.tiles or tz >= W.tiles then
		return nil
	end
	local t = WorldGen.get(W, world.tiles, tx, tz)
	if t.zone ~= W.zones.farmland or t.variant == W.special then
		return nil
	end
	return t
end

-- The farm lots on one Farmland tile, read from the tile's own plan for this week's seed (the very boxes
-- CityBuilder stands up): barns (a red clapboard barn's body; its door is on the +z front, BoxKit.house), silo
-- pairs (one lot between the two silos) and crop fields, each { kind, x, z, sx, sz, top, tx, tz }.
function SideQuestSites.tileLots(Config: any, world: any, tx: number, tz: number): { any }
	local byWorld = lotCache[world]
	if not byWorld then
		byWorld = {}
		lotCache[world] = byWorld
	end
	local key = tz * Config.World.tiles + tx
	local hit = byWorld[key]
	if hit then
		return hit
	end
	local out = {}
	if farmTile(Config, world, tx, tz) then
		local W = Config.World
		local clear = {}
		for _, sh in world.safehouses or {} do
			table.insert(clear, { x = sh.x, z = sh.z, r = W.safehouse.pad * 0.75 })
		end
		local boxes = WorldGen.tilePlan(Config.City, W, world.tiles, world.seed, tx, tz, clear)
		local silos = {}
		for _, b in boxes do
			local top = b.cy + b.sy / 2
			if b.kind == "building" and b.color == "roofRed" and b.shape == nil then
				table.insert(
					out,
					{ kind = "barn", x = b.cx, z = b.cz, sx = b.sx, sz = b.sz, top = top, tx = tx, tz = tz }
				)
			elseif b.kind == "prop" and b.color == "steel" and b.shape == "cylinder" and b.sx >= 10 then
				table.insert(silos, b)
			elseif b.kind == "field" and b.color == "soil" then
				table.insert(
					out,
					{ kind = "field", x = b.cx, z = b.cz, sx = b.sx, sz = b.sz, top = top, tx = tx, tz = tz }
				)
			end
		end
		-- a silo lot stands two silos side by side on one line: one site between them
		local used = {}
		for i, a in silos do
			if not used[i] then
				for j = i + 1, #silos do
					local b = silos[j]
					if not used[j] and math.abs(a.cz - b.cz) < 1 and math.abs(a.cx - b.cx) <= 16 then
						used[i], used[j] = true, true
						table.insert(out, {
							kind = "silo",
							x = (a.cx + b.cx) / 2,
							z = a.cz,
							sx = math.abs(a.cx - b.cx) + a.sx,
							sz = a.sz,
							top = math.max(a.cy + a.sy / 2, b.cy + b.sy / 2),
							tx = tx,
							tz = tz,
						})
						break
					end
				end
			end
		end
	end
	byWorld[key] = out
	return out
end

-- The middle of a landmark (Config.World.landmarks: its corner tile and size in tiles)
function SideQuestSites.landmarkMid(Config: any, lm: any): (number, number)
	local x0, z0 = WorldGen.tileOrigin(Config.City, lm.tx, lm.tz)
	local half = lm.size * Config.City.tile / 2
	return x0 + half, z0 + half
end

-- Is a farm spot clear of the city's safehouses, beacons and landmarks (the site's `away`)?
local function clearOf(Config: any, world: any, st: any, x: number, z: number): boolean
	local a = st.away or {}
	for _, sh in world.safehouses or {} do
		if flat(x, z, sh.x, sh.z) < (a.safehouse or 0) then
			return false
		end
	end
	for _, b in world.beacons or {} do
		if flat(x, z, b.x, b.z) < (a.beacon or 0) then
			return false
		end
	end
	for _, lm in Config.World.landmarks do
		local lx, lz = SideQuestSites.landmarkMid(Config, lm)
		if flat(x, z, lx, lz) < (a.landmark or 0) then
			return false
		end
	end
	return true
end

-- A spot on a farm road: the middle line of a Farmland tile's road (a N-S road runs down the tile's middle in
-- x, an E-W road in z), the point on it nearest (x, z) between r0 and r1 studs: { x, z, axis }, or nil
local function roadNear(Config: any, world: any, st: any, x: number, z: number, r0: number, r1: number): any?
	local C = Config.City
	local cx, cz = WorldGen.tileOf(C, x, z)
	local span = math.ceil(r1 / C.tile) + 1
	local best, bestD = nil, math.huge
	for tz = cz - span, cz + span do
		for tx = cx - span, cx + span do
			local t = farmTile(Config, world, tx, tz)
			if t then
				local x0, z0 = WorldGen.tileOrigin(C, tx, tz)
				local cands = {}
				if t.roadNS then
					table.insert(
						cands,
						{ x = x0 + C.tile / 2, z = math.clamp(z, z0, z0 + C.tile), axis = "ns" }
					)
				end
				if t.roadEW then
					table.insert(
						cands,
						{ x = math.clamp(x, x0, x0 + C.tile), z = z0 + C.tile / 2, axis = "ew" }
					)
				end
				for _, c in cands do
					local d = flat(x, z, c.x, c.z)
					if d >= r0 and d <= r1 and d < bestD and clearOf(Config, world, st, c.x, c.z) then
						best, bestD = c, d
					end
				end
			end
		end
	end
	return best
end

-- A Farmland site (Config.SideQuests.sites with `farm` or `road`), or nil when none fits this week's tiles.
-- `near`: the lot nearest that point (studs from the map's middle) within `reach`; `from`: the lot nearest that
-- site's way in, inside `range`; never within away.site of a site in `apart`. The way in (door): a barn's
-- front door (+z), a silo pair's front, a field's middle or the road spot, facing +z.
function SideQuestSites.farm(Config: any, world: any, id: string, depth: number?): any?
	local st = Config.SideQuests.sites[id]
	if not st or not (st.farm or st.road) or not world or not world.tiles then
		return nil
	end
	local byWorld = farmCache[world]
	if not byWorld then
		byWorld = {}
		farmCache[world] = byWorld
	end
	local hit = byWorld[st]
	if hit ~= nil then
		return if hit then hit else nil
	end
	local level = depth or 0
	if level > 4 then
		return nil -- a loop of `from` links (the validator reports it)
	end
	local ox, oz, r0, r1
	if st.from then
		local parent = SideQuestSites.farm(Config, world, st.from, level + 1)
		if not parent or type(st.range) ~= "table" then
			byWorld[st] = false
			return nil
		end
		ox, oz = parent.door.x, parent.door.z
		r0, r1 = st.range[1], st.range[2]
	elseif type(st.near) == "table" then
		ox, oz = st.near[1], st.near[2]
		r0, r1 = 0, st.reach or 600
	else
		return nil
	end
	local others = {}
	for _, other in st.apart or {} do
		local o = other ~= id and SideQuestSites.farm(Config, world, other, level + 1)
		if o then
			table.insert(others, o)
		end
	end
	local gap = (st.away and st.away.site) or 0
	local function apartOk(x: number, z: number): boolean
		for _, o in others do
			if flat(x, z, o.x, o.z) < gap then
				return false
			end
		end
		return true
	end
	local found = nil
	if st.road then
		local r = roadNear(Config, world, st, ox, oz, r0, r1)
		if r and apartOk(r.x, r.z) then
			local w = Config.World.roads.localWidth
			local tx, tz = WorldGen.tileOf(Config.City, r.x, r.z)
			found = {
				kind = "road",
				x = r.x,
				z = r.z,
				sx = w,
				sz = w,
				top = Config.City.ground.y,
				tx = tx,
				tz = tz,
				axis = r.axis,
				door = { x = r.x, z = r.z, fx = 0, fz = 1 },
			}
		end
	else
		local C = Config.City
		local cx, cz = WorldGen.tileOf(C, ox, oz)
		local span = math.ceil(r1 / C.tile) + 1
		local bestD = math.huge
		local lot = nil
		for tz = cz - span, cz + span do
			for tx = cx - span, cx + span do
				for _, l in SideQuestSites.tileLots(Config, world, tx, tz) do
					if l.kind == st.farm then
						local d = flat(l.x, l.z, ox, oz)
						if
							d >= r0
							and d <= r1
							and d < bestD
							and clearOf(Config, world, st, l.x, l.z)
							and apartOk(l.x, l.z)
						then
							bestD, lot = d, l
						end
					end
				end
			end
		end
		if lot then
			local front = if lot.kind == "field" then 0 else lot.sz / 2 + 6
			found = table.clone(lot)
			found.door = { x = lot.x, z = lot.z + front, fx = 0, fz = 1 }
		end
	end
	byWorld[st] = found or false
	return found
end

-- An escort's way down a farm road toward town (lore step 11, chain 4): from the road spot nearest (x, z),
-- along that road toward the map's middle in `legs` even legs, `length` studs in all, stopping where the road
-- ends (a tile with no road that way, the hub, a landmark or a hand-placed tile): { { x, y, z } }, or nil when
-- no farm road is within 300 studs or fewer than two points fit.
function SideQuestSites.roadPath(
	Config: any,
	world: any,
	x: number,
	z: number,
	length: number,
	legs: number
): { { number } }?
	local C, W = Config.City, Config.World
	local spot = roadNear(Config, world, {}, x, z, 0, 300)
	if not spot then
		return nil
	end
	local ns = spot.axis == "ns"
	local dir = if ns then (if spot.z > 0 then -1 else 1) else (if spot.x > 0 then -1 else 1)
	local y = C.ground.y + 0.5
	local path = {}
	local step = length / math.max(1, legs)
	for i = 0, legs do
		local px = if ns then spot.x else spot.x + dir * step * i
		local pz = if ns then spot.z + dir * step * i else spot.z
		local tx, tz = WorldGen.tileOf(C, px, pz)
		if tx < 0 or tz < 0 or tx >= W.tiles or tz >= W.tiles then
			break
		end
		local t = WorldGen.get(W, world.tiles, tx, tz)
		local outskirts = (t.zone == W.zones.farmland or t.zone == W.zones.suburbs) and t.variant ~= W.special
		if not outskirts or not (if ns then t.roadNS else t.roadEW) then
			break
		end
		table.insert(path, { px, y, pz })
	end
	if #path < 2 then
		return nil
	end
	return path
end

---------------------------------------------------------------------------
-- The Old Quarry (lore step 11, chain 6: The Pit)
---------------------------------------------------------------------------

SideQuestSites.QUARRY_KINDS = { gate = true, floor = true }
SideQuestSites.QUARRY = "OldQuarry" -- the Config.World.landmarks id the quarry sites stand on

local planCache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
local quarryCache: { [any]: { [any]: any } } = setmetatable({}, { __mode = "k" }) :: any

-- The Old Quarry's own plan: the very boxes CityBuilder stands up for the landmark (WorldGen.landmark; it is
-- hand-placed on fixed tiles, so it never moves with the weekly seed and needs no tile plans): { centre, size,
-- floor (the pit floor's box), walls (its four rock walls, the north one in two pieces round the gate), solid
-- (every box that rises off the floor: walls, terraces, boulders), gate { x, z, width, outer } }, or nil.
function SideQuestSites.quarryPlan(Config: any): any?
	local hit = planCache[Config]
	if hit ~= nil then
		return if hit then hit else nil
	end
	local W = Config.World
	local index = nil
	for i, lm in W.landmarks do
		if lm.id == SideQuestSites.QUARRY then
			index = i
		end
	end
	if not index then
		planCache[Config] = false
		return nil
	end
	local lm = WorldGen.landmark(Config.City, W, index)
	local wallH = W.quarry.wallHeight
	local floor, walls, solid = nil, {}, {}
	for _, b in lm.boxes do
		if b.kind == "field" then
			floor = b
		else
			table.insert(solid, b)
			if b.kind == "rock" and math.abs(b.sy - wallH) < 0.01 then
				table.insert(walls, b)
			end
		end
	end
	-- the gate: the gap between the two wall pieces on the north side (-z), the side that faces town
	local north = {}
	for _, b in walls do
		if b.sx > b.sz and b.cz < lm.centre.z then -- an east-west wall piece on the north half
			table.insert(north, b)
		end
	end
	table.sort(north, function(p, q)
		return p.cx < q.cx
	end)
	local gate = nil
	if #north == 2 then
		local a, b = north[1], north[2]
		local x0, x1 = a.cx + a.sx / 2, b.cx - b.sx / 2
		gate = { x = (x0 + x1) / 2, z = a.cz, width = x1 - x0, outer = a.cz - a.sz / 2 }
	end
	if not floor or not gate then
		planCache[Config] = false
		return nil
	end
	local plan =
		{ centre = lm.centre, size = lm.size, floor = floor, walls = walls, solid = solid, gate = gate }
	planCache[Config] = plan
	return plan
end

-- How far a floor point is from the nearest thing standing on the quarry floor (a wall, a terrace, a boulder)
local function clearance(plan: any, x: number, z: number): number
	local best = math.huge
	for _, b in plan.solid do
		local r =
			{ minX = b.cx - b.sx / 2, maxX = b.cx + b.sx / 2, minZ = b.cz - b.sz / 2, maxZ = b.cz + b.sz / 2 }
		best = math.min(best, toRect(x, z, r))
	end
	return best
end

-- The same, for a point anywhere on the quarry floor (tests; 0 when the quarry is missing)
function SideQuestSites.quarryClearance(Config: any, x: number, z: number): number
	local plan = SideQuestSites.quarryPlan(Config)
	return if plan then clearance(plan, x, z) else 0
end

-- A quarry site (Config.SideQuests.sites with `quarry`), read from the landmark's own plan, or nil:
-- * "gate": the middle of the gate in the north wall (the way out faces north, toward town);
-- * "floor": of the open floor points (a 4-stud grid over the pit floor, each `clear` studs from every wall,
--   terrace and boulder), the one nearest `spot` (studs from the quarry's middle, x east and z south).
-- The record is { kind, x, z, sx, sz, top, door }; the world is not needed (the landmark is fixed), so every
-- server and every week agree.
function SideQuestSites.quarry(Config: any, _world: any, id: string): any?
	local st = Config.SideQuests.sites[id]
	if not st or not SideQuestSites.QUARRY_KINDS[st.quarry] then
		return nil
	end
	local byConfig = quarryCache[Config]
	if not byConfig then
		byConfig = {}
		quarryCache[Config] = byConfig
	end
	local hit = byConfig[st]
	if hit ~= nil then
		return if hit then hit else nil
	end
	local plan = SideQuestSites.quarryPlan(Config)
	local found = nil
	if plan then
		local top = plan.floor.cy + plan.floor.sy / 2
		if st.quarry == "gate" then
			local g = plan.gate
			found = {
				kind = "gate",
				x = g.x,
				z = g.z,
				sx = g.width,
				sz = g.z - g.outer,
				top = top,
				door = { x = g.x, z = g.z, fx = 0, fz = -1 },
			}
		elseif type(st.spot) == "table" then
			local f = plan.floor
			local tx, tz = plan.centre.x + st.spot[1], plan.centre.z + st.spot[2]
			local need = st.clear or 0
			local bestD = math.huge
			local x0, z0 = f.cx - f.sx / 2, f.cz - f.sz / 2
			for ix = 0, math.floor(f.sx / 4) do
				for iz = 0, math.floor(f.sz / 4) do
					local x, z = x0 + ix * 4, z0 + iz * 4
					local d = flat(x, z, tx, tz)
					if d < bestD and clearance(plan, x, z) >= need then
						bestD = d
						found = {
							kind = "floor",
							x = x,
							z = z,
							sx = need * 2,
							sz = need * 2,
							top = top,
							door = { x = x, z = z, fx = 0, fz = -1 },
						}
					end
				end
			end
		end
	end
	byConfig[st] = found or false
	return found
end

---------------------------------------------------------------------------
-- Radio Hill sites (lore step 11, the origin lines: the Alien line's radio mast)
---------------------------------------------------------------------------

SideQuestSites.HILL_KINDS = { terrace = true, back = true, side = true, flank = true }
SideQuestSites.HILL = "RadioHill" -- the Config.World.landmarks id the hill sites stand on

local hillCache: { [any]: { [any]: any } } = setmetatable({}, { __mode = "k" }) :: any

-- Radio Hill's steps from the landmark's own boxes (WorldGen.landmark; hand-placed, so fixed every week): the
-- stacked rock and grass slabs, widest first, and the hill's middle; nil when the landmark is missing
function SideQuestSites.hillSteps(Config: any): (any?, any?)
	local W = Config.World
	for i, lm in W.landmarks do
		if lm.id == SideQuestSites.HILL then
			local l = WorldGen.landmark(Config.City, W, i)
			local steps = {}
			for _, b in l.boxes do
				if b.kind == "rock" and math.abs(b.sx - b.sz) < 0.01 then
					table.insert(steps, b)
				end
			end
			table.sort(steps, function(p, q)
				return p.sx > q.sx
			end)
			return if #steps >= 2 then steps else nil, l.centre
		end
	end
	return nil, nil
end

-- A hill site (Config.SideQuests.sites with `hill`), or nil: "terrace" is the middle of the first terrace (the
-- top of the widest step, between its edge and the next step's) on the side facing the map's middle, where the
-- town is; the way in faces town. "back" (Off the Air, 2026-11-23) is the same spot on the hill's far side, its
-- way in facing away from town; "side" (The Kite Festival, 2026-11-24) is a quarter turn round between them, and
-- "flank" (The Stargazers, 2026-11-26) the other quarter turn, across the hill from "side".
-- { kind, x, z, sx, sz, top, door } with door.y the terrace's top.
function SideQuestSites.hill(Config: any, _world: any, id: string): any?
	local st = Config.SideQuests.sites[id]
	if not st or not SideQuestSites.HILL_KINDS[st.hill] then
		return nil
	end
	local byConfig = hillCache[Config]
	if not byConfig then
		byConfig = {}
		hillCache[Config] = byConfig
	end
	local hit = byConfig[st]
	if hit ~= nil then
		return if hit then hit else nil
	end
	local steps, centre = SideQuestSites.hillSteps(Config)
	local found = nil
	if steps and centre then
		local s1, s2 = steps[1], steps[2]
		-- the side facing the map's middle (x and z from 0, the hub's centre)
		local fx, fz = 0, 0
		if math.abs(centre.x) >= math.abs(centre.z) then
			fx = if centre.x < 0 then 1 else -1
		else
			fz = if centre.z < 0 then 1 else -1
		end
		if st.hill == "back" then -- the far side: away from town
			fx, fz = -fx, -fz
		end
		if st.hill == "side" then -- a quarter turn round from the town side (The Kite Festival, 2026-11-24)
			fx, fz = -fz, fx
		elseif st.hill == "flank" then -- the other quarter turn, across from "side" (The Stargazers, 2026-11-26)
			fx, fz = fz, -fx
		end
		local out = (s1.sx / 2 + s2.sx / 2) / 2 -- the terrace's middle, from the hill's middle
		local top = s1.cy + s1.sy / 2
		local x, z = s1.cx + fx * out, s1.cz + fz * out
		found = {
			kind = st.hill,
			x = x,
			z = z,
			sx = (s1.sx - s2.sx) / 2,
			sz = (s1.sx - s2.sx) / 2,
			top = top,
			door = { x = x, z = z, fx = fx, fz = fz, y = top },
		}
	end
	byConfig[st] = found or false
	return found
end

---------------------------------------------------------------------------
-- Park sites (2026-11-27, Lane B: the park chains)
---------------------------------------------------------------------------

SideQuestSites.PARK = "Park" -- the side quest district of the city park's sites

-- Is this site in the city park (a `park` place of Config.Park)?
function SideQuestSites.isPark(st: any): boolean
	return type(st) == "table" and st.park ~= nil
end

-- The paving (a paved round or a rect apron of Config.Park.plazas) under a point, or nil
function SideQuestSites.parkPaving(Config: any, x: number, z: number): any?
	for _, pz in Config.Park.plazas do
		if pz.rect then
			if math.abs(x - pz.x) <= pz.rect[1] / 2 and math.abs(z - pz.z) <= pz.rect[2] / 2 then
				return pz
			end
		elseif (x - pz.x) ^ 2 + (z - pz.z) ^ 2 <= pz.r * pz.r then
			return pz
		end
	end
	return nil
end

-- Is a point inside the city park's wall (pad studs in from it)?
function SideQuestSites.inPark(Config: any, x: number, z: number, pad: number?): boolean
	local r = Config.City.park
	local d = pad or 0
	return x >= r.minX + d and x <= r.maxX - d and z >= r.minZ + d and z <= r.maxZ - d
end

function SideQuestSites.park(Config: any, _world: any, id: string): any?
	local st = Config.SideQuests.sites[id]
	local pl = st and st.park and Config.Park.places[st.park]
	if not pl then
		return nil
	end
	local s = st.spot or { 0, 0 }
	local x, z = pl.x + s[1], pl.z + s[2]
	-- facing out from the place (the way a visitor comes up to it)
	local len = math.sqrt(s[1] * s[1] + s[2] * s[2])
	local fx, fz = 0, 1
	if len > 0 then
		if math.abs(s[1]) >= math.abs(s[2]) then
			fx, fz = if s[1] < 0 then -1 else 1, 0
		else
			fx, fz = 0, if s[2] < 0 then -1 else 1
		end
	end
	local top = Config.City.ground.y + 0.4 -- the park's paving (ParkLayout: 0.4 thick on the ground)
	return {
		kind = "park",
		place = st.park,
		x = x,
		z = z,
		sx = 8,
		sz = 8,
		top = top,
		door = { x = x, z = z, fx = fx, fz = fz, y = top },
	}
end

return SideQuestSites
