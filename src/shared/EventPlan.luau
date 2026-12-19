--!strict
-- EventPlan: the random event scheduler (spec: "One event every 4 to 6 minutes, max 2 at once, never the
-- same type twice in a row, never inside a mission pocket"). Pure: EventService asks it when the next one
-- is due and which one; the events themselves live in EventService.
-- * The rare tier (lore step 9, scheduler.rare): a rare event takes a due slot on its own roll, at most once a
--   `gap`; Your double (doubleOk, doublePick) is the first, aimed at one eligible hero.

local EventPlan = {}

-- active: id -> end time; rareAt: no rare event before this (lore step 9, scheduler.rare); sideAt: no side event
-- before this (lore step 12, scheduler.side)
export type State = {
	nextAt: number,
	last: string?,
	active: { [string]: number },
	rareAt: number,
	sideAt: number,
	recent: { string }?, -- (polish pass 34) the last scheduler.recent events started, oldest first
}

function EventPlan.new(cfg: any, now: number): State
	local rare = cfg.scheduler.rare
	local side = cfg.scheduler.side
	return {
		nextAt = now + cfg.scheduler.firstAfter,
		last = nil,
		active = {},
		rareAt = now + (if rare then rare.firstAfter else math.huge),
		sideAt = now + (if side then side.firstAfter else math.huge),
	}
end

-- The side tier (lore step 12): when a slot is due (and the rare tier did not take it) and the side gap has
-- passed, the side events that `allowed(id)` says may run now (both sides in the server) are asked first, so a
-- server without both sides never rolls (and the normal mix's draws stay exactly as before); then one roll of
-- scheduler.side.chance picks one of them. Returns the side id or nil.
local function sidePick(
	cfg: any,
	state: State,
	now: number,
	rng: any,
	allowed: ((string) -> boolean)?
): string?
	local T = cfg.scheduler.side
	if not T or not allowed or not cfg.side or now < (state.sideAt or math.huge) then
		return nil
	end
	local ok = {}
	for _, id in cfg.side do
		if state.active[id] == nil and cfg.events[id] and allowed(id) then
			table.insert(ok, id)
		end
	end
	if #ok == 0 or rng:range(0, 1) >= T.chance then
		return nil
	end
	return ok[rng:int(1, #ok)]
end

-- The rare tier (lore step 9): when a slot is due and the rare gap has passed, one roll of scheduler.rare.chance;
-- on a hit, the first rare event (cfg.rare) that is not running and that `allowed(id)` says someone may get.
-- A miss or nobody eligible leaves the slot to the normal mix. Returns the rare id or nil.
local function rarePick(
	cfg: any,
	state: State,
	now: number,
	rng: any,
	allowed: ((string) -> boolean)?
): string?
	local R = cfg.scheduler.rare
	if not R or not allowed or not cfg.rare or now < state.rareAt then
		return nil
	end
	if rng:range(0, 1) >= R.chance then
		return nil
	end
	for _, id in cfg.rare do
		if state.active[id] == nil and cfg.events[id] and allowed(id) then
			return id
		end
	end
	return nil
end

function EventPlan.activeCount(state: State): number
	local n = 0
	for _ in state.active do
		n += 1
	end
	return n
end

-- (polish pass 34) the normal pool without the last scheduler.recent events and any with the last one's goal (two
-- rescues at the Docks, two holds, two generator runs back to back), while something is left (else the pool as it was).
-- Was the last one only: 12 events, so a same-goal pair came in about one of four 30-minute sessions.
function EventPlan.fresh(cfg: any, state: State, pool: { string }): { string }
	local n = cfg.scheduler.recent
	if not n or #pool <= 1 then
		return pool
	end
	local recent = state.recent or {}
	local lastDef = state.last and cfg.events[state.last]
	local goal = lastDef and lastDef.goal
	local out = {}
	for _, id in pool do
		local def = cfg.events[id]
		if table.find(recent, id) == nil and not (goal and def and def.goal == goal) then
			table.insert(out, id)
		end
	end
	return if #out > 0 then out else pool
end

-- (polish pass 34) note an event that started (EventPlan.due) for EventPlan.fresh
local function noteRecent(cfg: any, state: State, id: string)
	local n = cfg.scheduler.recent
	if not n then
		return
	end
	state.recent = state.recent or {}
	local list = state.recent :: { string }
	table.insert(list, id)
	while #list > n do
		table.remove(list, 1)
	end
end
EventPlan.noteRecent = noteRecent

-- Which event starts now, or nil (not due, two running, or nothing allowed). rng: :range and :int.
-- weights (H8, the weekly episode's theme): an event id's weight in the pick; missing ids weigh 1.
-- rare (lore step 9): may a rare event start now (someone eligible)? Without it the rare tier never rolls.
-- side (lore step 12): may this side-vs-side event start now (both sides here)? Without it the side tier never
-- rolls; it rolls after the rare tier, on slots the rare tier left.
function EventPlan.due(
	cfg: any,
	state: State,
	now: number,
	rng: any,
	weights: { [string]: number }?,
	rare: ((string) -> boolean)?,
	side: ((string) -> boolean)?
): string?
	for id, ends in state.active do
		if now >= ends then
			state.active[id] = nil
		end
	end
	if now < state.nextAt or EventPlan.activeCount(state) >= cfg.scheduler.maxActive then
		return nil
	end
	local rid = rarePick(cfg, state, now, rng, rare)
	if rid then
		state.last = rid
		noteRecent(cfg, state, rid)
		state.active[rid] = now + cfg.events[rid].length
		state.rareAt = now + cfg.scheduler.rare.gap
		state.nextAt = now + rng:range(cfg.scheduler.every[1], cfg.scheduler.every[2])
		return rid
	end
	local sid = sidePick(cfg, state, now, rng, side)
	if sid then
		state.last = sid
		noteRecent(cfg, state, sid)
		state.active[sid] = now + cfg.events[sid].length
		state.sideAt = now + cfg.scheduler.side.gap
		state.nextAt = now + rng:range(cfg.scheduler.every[1], cfg.scheduler.every[2])
		return sid
	end
	local pool = {}
	for _, id in cfg.order do
		if id ~= state.last and state.active[id] == nil then
			table.insert(pool, id)
		end
	end
	pool = EventPlan.fresh(cfg, state, pool)
	if #pool == 0 then
		return nil
	end
	local id = pool[rng:int(1, #pool)]
	if weights and next(weights) ~= nil then
		local total = 0
		for _, e in pool do
			total += math.max(0, weights[e] or 1)
		end
		local roll = rng:range(0, total)
		for _, e in pool do
			roll -= math.max(0, weights[e] or 1)
			if roll <= 0 then
				id = e
				break
			end
		end
	end
	state.last = id
	noteRecent(cfg, state, id)
	state.active[id] = now + cfg.events[id].length
	state.nextAt = now + rng:range(cfg.scheduler.every[1], cfg.scheduler.every[2])
	return id
end

-- An event ended early (cleared): free its slot
function EventPlan.finish(state: State, id: string)
	state.active[id] = nil
end

-- Mission pockets sit high above the city; nothing from the world scheduler goes there
function EventPlan.inPocket(cfg: any, y: number): boolean
	return y >= cfg.scheduler.pocketY
end

-- Every goal EventService knows how to build (tests check each event uses one)
EventPlan.GOALS =
	{ "shards", "robots", "rescue", "hold", "train", "generators", "object", "objects", "float", "twin" }

export type Area = { name: string, x: number, z: number, hx: number, hz: number } -- centre and half sizes

-- Is this district a downtown? Its name says so, or it is marked downtown = true (a second downtown joins
-- the downtown events by name, wherever the city places it)
function EventPlan.isDowntown(name: string, d: any): boolean
	return string.find(string.lower(name), "downtown", 1, true) ~= nil
		or (type(d) == "table" and d.downtown == true)
end

local function districtArea(name: string, d: any): Area
	return {
		name = name,
		x = (d.minX + d.maxX) / 2,
		z = (d.minZ + d.maxZ) / 2,
		hx = (d.maxX - d.minX) / 2,
		hz = (d.maxZ - d.minZ) / 2,
	}
end

-- The areas an event may happen in, from its `where` (by name: districts in Config.City.districts and
-- landmark ids in Config.World.landmarks; "downtown" every downtown district). "hub" and "anchor" are
-- decided by the server (the plaza, a hero), so they give an empty list. Sorted by name, so a seed picks
-- the same area every time.
function EventPlan.areas(Config: any, where: any): { Area }
	local out: { Area } = {}
	local districts = Config.City.districts
	if where == "downtown" then
		local listed = (Config.Events and Config.Events.downtowns) or {}
		for name, d in districts do
			if EventPlan.isDowntown(name, d) or table.find(listed, name) then
				table.insert(out, districtArea(name, d))
			end
		end
	elseif type(where) == "table" then
		local tile = Config.City.tile
		local origin = -Config.City.mapSize / 2
		for _, name in where do
			local d = districts[name]
			if d then
				table.insert(out, districtArea(name, d))
			else
				for _, lm in Config.World.landmarks or {} do
					if lm.id == name then
						local half = lm.size * tile / 2
						table.insert(out, {
							name = name,
							x = origin + lm.tx * tile + half,
							z = origin + lm.tz * tile + half,
							hx = half,
							hz = half,
						})
					end
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

-- Where an event starts: a point in one of its areas (a random one; near the middle so a street spot
-- search from it stays inside), or nil when `where` is "hub" / "anchor" or names nothing that exists
function EventPlan.place(Config: any, def: any, rng: any): (number?, number?, string?)
	local list = EventPlan.areas(Config, def.where)
	if #list == 0 then
		return nil, nil, nil
	end
	local a = list[rng:int(1, #list)]
	local x = a.x + rng:range(-0.25, 0.25) * a.hx
	local z = a.z + rng:range(-0.25, 0.25) * a.hz
	return x, z, a.name
end

-- One wave or guard row { kind, n, fallback? } at a level: its robots, the fallback's, or nil. Heroic adds
-- the extra unit (Shared.HeroicRules). ready(kind, level): may this level have this type?
function EventPlan.row(
	Config: any,
	row: { any },
	level: number,
	heroic: boolean?,
	ready: (string, number) -> boolean
): { kind: string, n: number }?
	local kind = row[1]
	if not ready(kind, level) then
		kind = row[3]
		if not kind or not ready(kind, level) then
			return nil
		end
	end
	local n = row[2] + (if heroic then Config.Heroic.extraUnits else 0)
	return { kind = kind, n = n }
end

-- A robots event's goal after a wave the server cap cut short (planned robots, got spawned): it drops by
-- the ones that never came, never below 1; a Swarmer's extra pack never raises it (2026-11-18 fix: at the
-- cap a rampage could not be won)
function EventPlan.shortNeed(need: number, planned: number, got: number): number
	return math.max(1, need - math.max(0, planned - got))
end

-- (polish pass 21) an event follows the heroes at it (Config.Events.crowd; heroes within helpRadius of it or one
-- of its sites, at most crowd.cap): x(1 + per x (n - 1)), solo x1
local function mult(c: any, n: number, per: number): number
	return 1 + per * (math.clamp(n, 1, c.cap) - 1)
end

-- (polish pass 21) a wave or guard row's robots for `n` heroes there (the most seen at once): its own count x
-- crowd.robots a hero past the first. A crowd beat every wave of a rampage in 20 s, before most of the server got
-- there.
function EventPlan.crowdN(cfg: any, rowN: number, n: number): number
	local c = cfg.crowd
	if not c then
		return rowN
	end
	return math.min(rowN + (c.maxAdd or math.huge), math.floor(rowN * mult(c, n, c.robots) + 0.5))
end

-- (polish pass 21) a rescue event's citizens for `n` heroes there: crowd.citizens.solo of its count for one hero
-- (a solo hero could not carry 12 to boats 150 to 220 studs off in 120 s), crowd.citizens.each more a hero past
-- the first, never past its own count; a meteor shower's shards: crowd.shards.each more a hero past the first,
-- never past crowd.shards.max (a crowd of 15 raced for 6). Side events keep their own counts (an odd crystal
-- count always has a winner).
function EventPlan.crowdCount(cfg: any, def: any, n: number): number
	local c = cfg.crowd
	local m = math.clamp(n, 1, if c then c.cap else 1) - 1
	if not c or def.side then
		return def.citizens or def.shards or 1
	end
	if def.goal == "rescue" then
		local k = c.citizens
		return math.clamp(math.floor(def.citizens * k.solo + k.each * m + 0.5), 1, def.citizens)
	elseif def.goal == "shards" then
		local k = c.shards
		return math.max(def.shards, math.min(k.max, math.floor(def.shards + k.each * m + 0.5)))
	end
	return 1
end

-- (polish pass 21) a breakable target's health for the smoothed crowd, keeping its share (never a refill):
-- returns the new hp and max for a one-hero max `base`
function EventPlan.crowdHp(cfg: any, hp: number, maxHp: number, base: number, n: number): (number, number)
	local c = cfg.crowd
	if not c then
		return hp, maxHp
	end
	local want = math.floor(base * mult(c, n, c.objects) + 0.5)
	if want == maxHp or maxHp <= 0 or hp <= 0 then
		return hp, maxHp
	end
	return math.max(1, hp / maxHp * want), want
end

-- (polish pass 21) may the next wave come now? On its time, or once the last is beaten but never sooner than
-- crowd.earlyGap s after the last one came (a crowd called every wave in a few seconds)
function EventPlan.waveDue(
	cfg: any,
	now: number,
	nextWave: number,
	cleared: boolean,
	lastWave: number
): boolean
	if now >= nextWave then
		return true
	end
	local gap = if cfg.crowd then cfg.crowd.earlyGap else 0
	return cleared and now >= lastWave + gap
end

-- An event's guard rows as a list (old events give one row { kind, n })
function EventPlan.guardRows(def: any): { { any } }
	local g = def.guards
	if not g then
		return {}
	end
	if type(g[1]) == "string" then
		return { g }
	end
	return g
end

---------------------------------------------------------------------------
-- Your double (nate's lore A2, build plan step 9): who may meet their twin in the open city
---------------------------------------------------------------------------

-- What the server knows about one hero when the rare tier asks
export type DoubleInfo = {
	level: number,
	copyDone: boolean, -- The Copy (Config.Events.events.YourDouble.mission) is cleared on this character
	prologue: boolean, -- still in the Ceremony prologue
	mission: boolean, -- in a story mission or a task force run
	y: number, -- height (mission pockets sit high above the city)
	crater: boolean, -- in the Crater (the forced PvP zone), its warning ring too
	busy: boolean, -- Downed, in a scene, travelling, or dead
	still: number, -- seconds since the hero last moved (or since a Roblox Idled)
	played: number, -- profile.stats.playSeconds
	lastAt: number?, -- playSeconds at this hero's last double (nil: never)
}

-- May this hero get the double now? (ok, reason) with reasons "level", "copy", "prologue", "mission",
-- "pocket", "crater", "busy", "afk", "cooldown"
function EventPlan.doubleOk(cfg: any, info: DoubleInfo): (boolean, string?)
	local d = cfg.events.YourDouble
	if info.prologue then
		return false, "prologue"
	elseif info.level < d.minLevel then
		return false, "level"
	elseif not info.copyDone then
		return false, "copy"
	elseif info.mission then
		return false, "mission"
	elseif EventPlan.inPocket(cfg, info.y) then
		return false, "pocket"
	elseif info.crater then
		return false, "crater"
	elseif info.busy then
		return false, "busy"
	elseif info.still >= d.afk then
		return false, "afk"
	elseif info.lastAt and info.played - info.lastAt < d.playerGap then
		return false, "cooldown"
	end
	return true, nil
end

-- One of the eligible heroes (keys of `list` whose info passes), picked by rng from a sorted list so a seed
-- always picks the same one; nil when nobody may get it
function EventPlan.doublePick(cfg: any, list: { [number]: DoubleInfo }, rng: any): number?
	local ids = {}
	for id, info in list do
		if EventPlan.doubleOk(cfg, info) then
			table.insert(ids, id)
		end
	end
	if #ids == 0 then
		return nil
	end
	table.sort(ids)
	return ids[rng:int(1, #ids)]
end

---------------------------------------------------------------------------
-- Side-vs-side events (lore step 12): one side defends, the other steals
---------------------------------------------------------------------------

-- Is this a side-vs-side event?
function EventPlan.isSide(cfg: any, id: string): boolean
	return cfg.side ~= nil and table.find(cfg.side, id) ~= nil
end

-- The defending and the stealing side of a side event's def ("hero" or "villain")
function EventPlan.roles(def: any): (string, string)
	local defend = if def.defend == "villain" then "villain" else "hero"
	return defend, if defend == "hero" then "villain" else "hero"
end

-- May a side event start with these many heroes of each side in the server?
function EventPlan.sideOk(cfg: any, heroes: number, villains: number): boolean
	local n = (cfg.scheduler.side and cfg.scheduler.side.minEach) or 1
	return heroes >= n and villains >= n
end

-- The vault's crack rate (seconds of crack a second) with `stealers` and `defenders` in its ring: it only moves
-- while the stealers outnumber the defenders, at the incidents' hold rate for the difference (the same rule as
-- IncidentPlan.holdRate: Config.Incidents.holdRate first, each, max)
function EventPlan.crackRate(incidents: any, stealers: number, defenders: number): number
	local k = stealers - defenders
	if k <= 0 then
		return 0
	end
	local h = incidents.holdRate
	return math.min(h.max, h.first + h.each * (k - 1))
end

-- May this hero's hit crack a side event's objective? Only the stealing side's (the defenders guard it)
function EventPlan.canCrack(def: any, side: string?): boolean
	local _, steal = EventPlan.roles(def)
	return (if side == "villain" then "villain" else "hero") == steal
end

export type SideState = {
	goal: string,
	broken: boolean?, -- float: the stealers cracked it
	arrived: boolean?, -- float: it reached the end of its route
	cracked: boolean?, -- hold: the crack is done
	timeUp: boolean?,
	hero: number, -- shards: the Vigil's grabs
	villain: number, -- shards: the Syndicate's grabs
	need: number?, -- shards: how many there are
}

-- The result of a side event now: "hero" or "villain" (the winning side), "draw", or nil (still on)
function EventPlan.sideResult(def: any, s: SideState): string?
	local defend, steal = EventPlan.roles(def)
	if s.goal == "float" then
		if s.broken then
			return steal
		elseif s.arrived then
			return defend
		elseif s.timeUp then
			return "draw"
		end
	elseif s.goal == "hold" then
		if s.cracked then
			return steal
		elseif s.timeUp then
			return defend
		end
	elseif s.goal == "shards" then
		local all = s.need ~= nil and s.hero + s.villain >= s.need
		if all or s.timeUp then
			if s.hero > s.villain then
				return "hero"
			elseif s.villain > s.hero then
				return "villain"
			end
			return "draw"
		end
	elseif s.timeUp then
		return "draw"
	end
	return nil
end

-- Own-side reputation for taking part (Config.Remembers.earn): every side, the winners a little more
function EventPlan.sideRep(earn: any, result: string?, side: string?): number
	local mine = if side == "villain" then "villain" else "hero"
	return earn.sideEvent + (if result == mine then earn.sideWin else 0)
end

-- (polish pass 34) an event's Credits and Renown for a participant at `level` (Config.Events.reward: base + perLevel x
-- L), times `m` (Progress.multiplier's bonuses), then Config.Economy.scale (credits x1.4, renown x0.35) as every other
-- earn (Progress.earn) while reward.scaled. The M9 scale (2026-11-16) was "on every earn" but events paid their own row
-- raw: 200 Renown at 20, nine incidents' worth, the most Renown a minute of anything in the city
-- (tests/openworld_sim.luau). NATE TO TUNE.
function EventPlan.pay(Config: any, level: number, m: number?): (number, number)
	local r = Config.Events.reward
	local mult = m or 1
	local sc = if r.scaled then Config.Economy.scale else { credits = 1, renown = 1 }
	local credits = (r.credits[1] + r.credits[2] * level) * mult * sc.credits
	local renown = (r.renown[1] + r.renown[2] * level) * mult * sc.renown
	return math.floor(credits + 0.5), math.floor(renown + 0.5)
end

-- (polish pass 34) an event's counter for the devices: a one-target goal's 0 / 1 sat still for the whole fight, so
-- with `part` (the share of the target's health gone) it goes as a percentage (have of 100); else as it is
function EventPlan.shown(have: number, need: number, part: number?): (number, number)
	if part and need == 1 and have < 1 then
		return math.floor(math.clamp(part, 0, 0.99) * 100), 100
	end
	return have, need
end

-- The rare tier's pay on top of an event's (Credits, Renown)
function EventPlan.rarePay(cfg: any, credits: number, renown: number): (number, number)
	local m = (cfg.scheduler.rare and cfg.scheduler.rare.pay) or 1
	return math.floor(credits * m + 0.5), math.floor(renown * m + 0.5)
end

-- side-content (nate, 2026-11-19: each side its own radiant content): every shared event (all but the side-vs-side
-- ones, which have their own two goals, and Double Trouble, which is one hero's own fake) gives the Syndicate its own
-- goal line (and a name, which may be shared); the tests read the gaps
function EventPlan.sideGaps(cfg: any): { string }
	local bad = {}
	for id, def in cfg.events do
		if not def.side and def.goal ~= "twin" then
			-- the name may be the same (both sides face one airship or one siege); the goal line never is
			if not def.villainName then
				table.insert(bad, id .. ": villainName")
			end
			if not def.villainText or def.villainText == def.text then
				table.insert(bad, id .. ": villainText")
			end
		end
	end
	table.sort(bad)
	return bad
end

-- gaps128: what to do in an event (the tracker's line) for a side ("hero" or "villain"): its own hint, else its goal's
function EventPlan.hint(EC: any, id: string, side: string?): string
	local def = EC.events[id]
	if not def then
		return ""
	end
	local villain = side == "villain"
	if villain and def.villainHint then
		return def.villainHint
	end
	if def.hint then
		return def.hint
	end
	local row = EC.hints and EC.hints[def.goal]
	if not row then
		return ""
	end
	return if villain and row[2] then row[2] else row[1]
end

-- gaps128: the world mark's name over an event's pieces still to do, or nil when its pieces get no marks
function EventPlan.pointName(EC: any, id: string): string?
	local def = EC.events[id]
	if not def then
		return nil
	end
	return def.point or (EC.points and EC.points[def.goal])
end

return EventPlan
