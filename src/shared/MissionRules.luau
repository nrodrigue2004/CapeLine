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
function MissionRules.ringSpot(
	floorAt: (number, number) -> number,
	cx: number,
	cz: number,
	a: number,
	r: number,
	tol: number?
): (number, number)
	local base = floorAt(cx, cz)
	local t = tol or 3
	for _, k in MissionRules.RING_TRIES do
		local x, z = cx + math.cos(a) * r * k, cz + math.sin(a) * r * k
		if math.abs(floorAt(x, z) - base) <= t then
			return x, z
		end
	end
	-- (a hair apart, so the robots spread out from the point itself)
	return cx + math.cos(a) * 1.5, cz + math.sin(a) * 1.5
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

return MissionRules
