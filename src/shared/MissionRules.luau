--!strict
-- MissionRules: small pure rules for the story runs (MissionService's pockets, OpeningService's prologue), so
-- the Lune tests check the decisions the services make (2026-11-18 story fixes).
--   advance: a run moves to its next stage only when it has tracks and every one is done, never while a task
--     force's comic panel is up (between legs the run has no tracks: the old check read that as "all done"
--     and ran every leg, paying each one, in about half a second).
--   afterSpawn: a robot step on a full server waits for a free robot slot and tries again (a boss or a chase
--     never skips); a defeat step fights the robots that came; a switched-off type lets the story move on.
--   canJoin: who a mission may pull in with its leader (loaded, standing, free).
--   partyLevels: the levels the sidekick and mentor pay reads (only members still in the run).
--   markSeen: a camera beat counts as seen when the run moves off it (never as it starts).
--   ringSpot: where a squad's robot stands round its step's point, on that point's own floor (stability pass
--     2026-11-23: Uneasy Truce's roof fight put every robot on the street or the next roofs, off the tracker's count).

local MissionRules = {}

-- Does the run start its next stage now? (tracks: the stage's tracks by side; panel: a task force panel is up)
function MissionRules.advance(tracks: { [string]: any }, panel: boolean?): boolean
	if panel or next(tracks) == nil then
		return false -- the fade in, or the panel between legs: nothing has run yet
	end
	for _, t in tracks do
		if not t.done then
			return false
		end
	end
	return true
end

-- After a robot step's spawn: "go" (got robots: fight them), "skip" (none came and the type is switched
-- off: the story moves on) or "wait" (the server is full: try again on the next tick)
function MissionRules.afterSpawn(got: number, enabled: boolean): string
	if got > 0 then
		return "go"
	end
	return if enabled then "wait" else "skip"
end

-- Can this hero come into a mission with its leader? Downed heroes are not alive; inRun, inCombat and trip
-- are the server's own answers (another run, a fight in the last few seconds, a beacon trip).
function MissionRules.canJoin(hero: any, inRun: boolean, inCombat: boolean, trip: boolean): boolean
	return hero ~= nil
		and hero.loaded == true
		and hero.alive == true
		and hero.downed ~= true
		and hero.scene == nil
		and not hero.traveling
		and not inRun
		and not inCombat
		and not trip
end

-- The levels of the members still in the run (levels keeps a member who left, for a rejoin's pay)
function MissionRules.partyLevels(members: { any }, levels: { [any]: number }): { number }
	local out = {}
	for _, p in members do
		local l = levels[p]
		if l then
			table.insert(out, l)
		end
	end
	return out
end

-- (polish pass 5) who leads a run once its leader goes: the next member on the leader's side, else the next member
-- at all (nil when nobody is left)
function MissionRules.nextLead(members: { any }, sides: { [any]: string }, leaving: any): any?
	local side = sides[leaving]
	local any = nil
	for _, p in members do
		if p ~= leaving then
			if sides[p] == side then
				return p
			end
			any = any or p
		end
	end
	return any
end

-- (polish pass 5) the party's robot health share as the party changes size mid-run: the factor that takes a robot
-- tuned for `old` heroes to `new` (SidekickRules.partyHp rows); 1 when nothing changed
function MissionRules.partyScale(rows: { number }, old: number, new: number): number
	local a = rows[math.clamp(old, 1, #rows)]
	local b = rows[math.clamp(new, 1, #rows)]
	if not a or not b or a <= 0 then
		return 1
	end
	return b / a
end

-- (polish pass 5, network) a tracker packet as a string with every field but the step's clock `t` (keys sorted,
-- nested tables too): MissionService sends a member the state only when this changes (or for a keep-alive)
local function keyOf(v: any, out: { string })
	if type(v) ~= "table" then
		table.insert(out, tostring(v))
		return
	end
	local rows = {}
	for k, val in v do
		if k ~= "t" then
			table.insert(rows, { tostring(k), val })
		end
	end
	table.sort(rows, function(a, b)
		return a[1] < b[1]
	end)
	table.insert(out, "{")
	for _, r in rows do
		table.insert(out, r[1])
		table.insert(out, "=")
		keyOf(r[2], out)
		table.insert(out, ",")
	end
	table.insert(out, "}")
end
function MissionRules.packetKey(v: any): string
	local out = {}
	keyOf(v, out)
	return table.concat(out)
end

-- (polish pass 29) the picks a side's branches read: the chooser's saved picks with the run's own picks on top (`picks`:
-- choice number -> option answered or kept in this run). A chooser who left handed the side to a member who never
-- answered that card (0): the branch after it read nothing and its stage was skipped. A copy; nil picks reads as before.
function MissionRules.withPicks(choices: { number }, picks: { [number]: number }?): { number }
	if not picks then
		return choices
	end
	local out = table.clone(choices)
	for c, o in picks do
		if o and o > 0 then
			out[c] = o
		end
	end
	return out
end

-- (polish pass 29) the run's picks a member takes into their own story with a first clear: each of `picks` whose slot
-- in `choices` (the member's saved picks) is still unanswered, in choice order. A member who was not their side's
-- chooser cleared the mission with the slot empty for good (Act 1's cards pay 2 Skill Points; later lines read it).
function MissionRules.picksToTake(choices: { number }, picks: { [number]: number }?): { { number } }
	local out = {}
	for c, o in picks or {} do
		if o and o > 0 and (choices[c] or 0) == 0 then
			table.insert(out, { c, o })
		end
	end
	table.sort(out, function(a, b)
		return a[1] < b[1]
	end)
	return out
end

-- (polish pass 5) the level a member is paid at: the one they finish on when it is higher than the one they came in at
function MissionRules.payLevel(entry: number, now: number?): number
	return math.max(entry, now or entry)
end

-- Mark the beat `from` seen as the prologue goes to `to`? Only a camera beat, only when it really ends (a
-- beat re-entered at its own start is not seen yet), and never while a returning account's menu holds it.
function MissionRules.markSeen(from: string, to: string, cut: boolean, hold: boolean): boolean
	return cut and not hold and from ~= to
end

-- A squad robot's spot round a step's point (cx, cz) at angle a and radius r (stability pass 2026-11-23): the
-- ring spot when its floor is the point's own floor (within tol studs), else the same angle closer in, down to the
-- point itself. floorAt(x, z) is the floor a robot would stand on there (the server's EnemyService.heightAt; a wall
-- or the next building reads its roof). Without this, a ring of 20 to 28 studs round a roof point (Uneasy Truce's
-- contact, The Signal's tower top) or near a wall (Most Wanted's station, the Old Grounds' props) put robots on
-- the street, the next roof or inside a wall: the tracker counted them but nobody could reach them.
MissionRules.RING_TRIES = { 1, 0.66, 0.4, 0.2 }
-- avoid (polish pass 2026-11-23; nate: missions "glitchy", robots spawning on top of the player): the heroes' flat
-- spots { { x, z } }; a spot closer than `clear` studs to any of them is skipped like a wrong floor (a defeat step's
-- squad round the arrival point came down in the arriving party's laps), and when every try is either off the floor
-- or too close, the floor spot farthest from them is used
function MissionRules.ringSpot(
	floorAt: (number, number) -> number,
	cx: number,
	cz: number,
	a: number,
	r: number,
	tol: number?,
	avoid: { { number } }?,
	clear: number?
): (number, number)
	local base = floorAt(cx, cz)
	local t = tol or 3
	local function room(x: number, z: number): number
		local best = math.huge
		for _, p in avoid or {} do
			best = math.min(best, math.sqrt((p[1] - x) ^ 2 + (p[2] - z) ^ 2))
		end
		return best
	end
	local need = if avoid and #avoid > 0 then clear or 0 else 0
	local fx, fz, fRoom = nil, nil, -1
	for _, k in MissionRules.RING_TRIES do
		local x, z = cx + math.cos(a) * r * k, cz + math.sin(a) * r * k
		if math.abs(floorAt(x, z) - base) <= t then
			local d = room(x, z)
			if d >= need then
				return x, z
			end
			if d > fRoom then
				fx, fz, fRoom = x, z, d
			end
		end
	end
	if fx and fz then
		return fx, fz
	end
	-- (a hair apart, so the robots spread out from the point itself)
	return cx + math.cos(a) * 1.5, cz + math.sin(a) * 1.5
end

-- Where an open-world squad's robot k comes down on its ring (polish pass 2, 2026-11-23): SiteKit.squad put each
-- robot at a fixed angle on a 16 to 24 stud ring round the site, so a hero standing on that ring (in an incident's
-- hold, beside an event's train, at a contract's ambush) had a robot land inside them. The robot slides round the
-- ring (30 degree steps either way, never off it: a nest's ring stays on its roof) to the first spot `clear` studs
-- from every hero in `avoid` ({ { x, z } }); with none clear it takes the roomiest. No heroes: the ring spot as before.
function MissionRules.clearRing(
	cx: number,
	cz: number,
	a: number,
	r: number,
	avoid: { { number } }?,
	clear: number?
): (number, number)
	local need = clear or 0
	if not avoid or #avoid == 0 or need <= 0 then
		return cx + math.cos(a) * r, cz + math.sin(a) * r
	end
	local bx, bz, bRoom = cx + math.cos(a) * r, cz + math.sin(a) * r, -1
	for i = 0, 11 do
		local da = (if i % 2 == 0 then 1 else -1) * math.ceil(i / 2) * (math.pi / 6)
		local x, z = cx + math.cos(a + da) * r, cz + math.sin(a + da) * r
		local room = math.huge
		for _, p in avoid do
			room = math.min(room, math.sqrt((p[1] - x) ^ 2 + (p[2] - z) ^ 2))
		end
		if room >= need then
			return x, z
		end
		if room > bRoom then
			bx, bz, bRoom = x, z, room
		end
	end
	return bx, bz
end

-- Does a Downed member stand up as a step starts? (polish pass 2, 2026-11-23) A camera beat ("scene"), a talk or a
-- choice has no fight in it: a member Downed by the last fight's robots stands at once, never left counting down
-- under the letterbox.
function MissionRules.standOnScene(kind: string?, downed: boolean): boolean
	return downed and (kind == "scene" or kind == "talk" or kind == "choice")
end

-- The flat way (unit) a failsafe puts a robot back beside its hero (polish pass 2026-11-23): the way it was off
-- the hero, or, straight over or under them, a way picked from its id (robots of one step spread round)
function MissionRules.besideSpot(dx: number, dz: number, id: number): (number, number)
	local d = math.sqrt(dx * dx + dz * dz)
	if d >= 1 then
		return dx / d, dz / d
	end
	local a = (id or 0) * 2.39996
	return math.cos(a), math.sin(a)
end

-- Does a defeat step's marker lead to its nearest robot? (polish pass 2026-11-23) alive: its robots left; hasPoint:
-- the step has a point of its own; last: from this many robots left the marker goes to them
function MissionRules.markRobot(alive: number, hasPoint: boolean, last: number?): boolean
	if alive <= 0 then
		return false
	end
	return not hasPoint or alive <= (last or 0)
end

-- Does a mission boss's ground strike (a lane, circles or a ring drawn on the floor) reach a hero at height y over
-- the fight's floor? (polish pass 2026-11-23) Only up to `limit` studs: a hero flying high over a telegraph is no
-- longer hit by the floor's slam (world bosses' stomps already worked so); nil limit: always
function MissionRules.strikeReaches(floorY: number, y: number, limit: number?): boolean
	return limit == nil or y - floorY <= limit
end

-- How many of a wave's `want` robots may come now (nate 2026-11-23, Everything Left 881: "keep dying on the 3d
-- mission because there are like 50 robots"): waves came on a clock whether or not the last were beaten, so a slow
-- hold piled them up. A run keeps at most cap.alive robots up (cap.perHero more for each hero past the first);
-- a wave only fills the room left, and none comes while fewer than cap.minRoom would fit (the next wave waits).
function MissionRules.waveRoom(cap: any, alive: number, heroes: number, want: number): number
	local most = cap.alive + cap.perHero * math.max(0, heroes - 1)
	local room = most - alive
	if room < (cap.minRoom or 1) then
		return 0
	end
	return math.max(0, math.min(want, room))
end

-- The mission failsafes (missions lane QA 2026-11-23, Config.Story.failsafe). Is a step's robot out of the party's
-- reach? above: studs its feet stand over the floor under it (negative: under the floor, it fell through); far: flat
-- studs to the nearest member; canFly: a member has Flight (then height alone never counts)
function MissionRules.outOfReach(F: any, above: number, far: number, canFly: boolean): boolean
	return (not canFly and above > F.high) or above < -F.below or far > F.far
end

-- Does a step offer SKIP AHEAD? kind: its step kind; quietFor: seconds since its last progress
function MissionRules.stalled(F: any, kind: string?, quietFor: number): boolean
	if kind == nil or F.noSkip[kind] then
		return false
	end
	return quietFor >= F.stall
end

-- (polish pass 8) The spot of `list` ({x, y, z} each) nearest `from` (flat distance): the next marker of a step that may be done in any order (hold rings, break targets,
-- people to carry). No `from`: the list's first. Empty: nil
function MissionRules.nearest(list: { { number } }, from: { number }?): { number }?
	if not from then
		return list[1]
	end
	local best, bestD = nil, math.huge
	for _, p in list do
		local d = (p[1] - from[1]) ^ 2 + (p[3] - from[3]) ^ 2
		if d < bestD then
			best, bestD = p, d
		end
	end
	return best
end

-- (polish pass 9) A chase runner's speed this tick: its own while the nearest member is within C.far studs, then
-- slowing to C.slow of it at C.far * 2 and beyond, so a hero on foot who fell behind (the run is 20 a second, most
-- runners 24) catches up instead of watching it lap the roofs. C: Config.Story.chaseLead
function MissionRules.chaseSpeed(C: any, speed: number, nearest: number): number
	if not C or nearest <= C.far then
		return speed
	end
	local k = math.min(1, (nearest - C.far) / C.far)
	return speed * (1 - (1 - C.slow) * k)
end

return MissionRules
