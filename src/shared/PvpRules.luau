--!strict
-- PvpRules: every PvP, death and anti-farming rule as plain data (spec: PvP, death and anti-abuse rules;
-- Stat compression; Defeat and death; Anti-farming; PvP rewards; Fame and Infamy). The M8 services hold one
-- Flag per hero and one Ledger per server and ask these functions; nothing here touches Roblox, so Lune runs
-- every rule in tests.
-- * Flag: off by default, on at once (at most every 5 s, level 10+, not in a safe area), off only after 60 s
--   with no PvP damage and never inside the Crater. The Crater forces PvP after a 5 s warning.
-- * Hits: both flags are read at the moment of the hit, safe areas block both ways, spawn protection (5 s,
--   ended by attacking) blocks the target, allies never hit each other.
-- * Support: an unflagged player cannot heal, shield or buff a flagged player who is in PvP combat.
-- * Compression: Power and Health use the level baseline formula; Focus, Precision and Resolve count at a
--   quarter; supers deal 60%.
-- * Rewards: first 2 wins on a target in 30 min pay, nothing 10+ levels down, same side half, boss fights
--   half, 3-and-3 trades in 60 min pay nothing both ways and are logged.

local PvpRules = {}

local NEVER = -1e9

local function P(config: any): any
	return config.Pvp
end

---------------------------------------------------------------------------
-- The flag
---------------------------------------------------------------------------

export type Flag = {
	on: boolean, -- the player's own switch
	setAt: number, -- last accepted switch
	pvpAt: number, -- last PvP damage dealt or taken
	crater: string, -- "out", "warn" or "in"
	warnUntil: number,
	protectUntil: number, -- spawn protection
	protectUsed: boolean, -- this life's protection was already given
	-- (polish pass 24, runtime only) the last PvP damage this hero dealt (safeHold), when its last warning ended
	-- unfinished and how much of it was left (crater.rewarn), and whether its spawn protection is still held in the
	-- safe area it respawned in (protectHoldMax)
	hitAt: number?,
	warnLeft: number?,
	warnOutAt: number?,
	protectHold: number?,
}

function PvpRules.newFlag(): Flag
	return {
		on = false,
		setAt = NEVER,
		pvpAt = NEVER,
		crater = "out",
		warnUntil = 0,
		protectUntil = 0,
		protectUsed = false,
	}
end

export type SetContext = { level: number, safe: boolean, now: number }

-- May the player switch the flag to `want`? Returns ok, reason ("level", "rate", "safe", "combat",
-- "crater", "same").
function PvpRules.canSet(config: any, f: Flag, want: boolean, ctx: SetContext): (boolean, string?)
	local p = P(config)
	if want == f.on then
		return false, "same"
	end
	if ctx.level < p.minLevel then
		return false, "level"
	end
	if ctx.now - f.setAt < p.flag.setEvery then
		return false, "rate"
	end
	if want then
		if ctx.safe then
			return false, "safe"
		end
		return true, nil
	end
	if f.crater ~= "out" then
		return false, "crater"
	end
	if ctx.now - f.pvpAt < p.flag.offAfter then
		return false, "combat"
	end
	return true, nil
end

function PvpRules.set(f: Flag, want: boolean, now: number)
	f.on = want
	f.setAt = now
end

-- Seconds until the flag may turn off (0 = now)
function PvpRules.offIn(config: any, f: Flag, now: number): number
	return math.max(0, P(config).flag.offAfter - (now - f.pvpAt))
end

-- Is this hero open to PvP right now? (its own flag, or forced by the Crater at level 10+)
function PvpRules.flagged(config: any, f: Flag, level: number): boolean
	if f.on then
		return true
	end
	return f.crater == "in" and level >= P(config).minLevel
end

function PvpRules.notePvp(f: Flag, now: number)
	f.pvpAt = now
end

-- (polish pass 24) PvP damage this hero dealt (the attacker's side of notePvp)
function PvpRules.noteHit(f: Flag, now: number)
	f.hitAt = now
end

-- (polish pass 24) Is a hero's safehouse cover off because it dealt PvP damage within Pvp.flag.safeHold s? (no
-- stepping out of a safehouse's ring to hit and back in to hide)
function PvpRules.safeHeld(config: any, f: Flag, now: number): boolean
	local hold = P(config).flag.safeHold or 0
	return f.hitAt ~= nil and now - f.hitAt < hold
end

function PvpRules.inPvpCombat(config: any, f: Flag, now: number): boolean
	return now - f.pvpAt < P(config).flag.combat
end

-- The Crater (id CometCrater, the ruins of a Crane lab): a 400 x 400 square around the landmark's centre
function PvpRules.inCrater(centre: { x: number, z: number }, size: number, x: number, z: number): boolean
	local h = size / 2
	return math.abs(x - centre.x) <= h and math.abs(z - centre.z) <= h
end

-- The Crater as a hero walks in and out: entering starts a 5 s warning (the ring and the Leave button),
-- staying past it forces PvP; leaving resets it. Heroes below level 10 never pass "warn" (never forced).
-- Returns the new state when it changed.
function PvpRules.craterStep(config: any, f: Flag, inside: boolean, level: number, now: number): string?
	local before = f.crater
	-- (polish pass 2026-11-23: a hero on the border flickered in and out, restarting the 5 s warning and flashing
	-- LEAVE; out now counts only after `outGrace` seconds outside, and stepping back in keeps the countdown)
	local fa = f :: any
	if not inside then
		-- (nate 2026-11-23 "could someone cheese it if they keep running in and out of it?": a hero in a PvP fight,
		-- dealt or taken within `combatHold` s, keeps PvP on outside the ring, so nobody hits and hides)
		local held = f.crater == "in" and now - f.pvpAt < (P(config).crater.combatHold or 0)
		if f.crater ~= "out" and not held then
			fa.outSince = fa.outSince or now
			if now - fa.outSince >= (P(config).crater.outGrace or 0) then
				-- (polish pass 24) a warning left unfinished is remembered (crater.rewarn)
				if f.crater == "warn" then
					f.warnLeft = math.max(0, f.warnUntil - fa.outSince)
					f.warnOutAt = now
				else
					f.warnLeft, f.warnOutAt = nil, nil
				end
				f.crater = "out"
				fa.outSince = nil
			end
		end
		return if f.crater ~= before then f.crater else nil
	end
	fa.outSince = nil
	if f.crater == "out" then
		f.crater = "warn"
		f.warnUntil = now + PvpRules.warnFor(config, f, now)
		f.warnLeft, f.warnOutAt = nil, nil
	elseif f.crater == "warn" and now >= f.warnUntil and level >= P(config).minLevel then
		f.crater = "in"
	end
	return if f.crater ~= before then f.crater else nil
end

-- (polish pass 24) The warning a hero walking into the Crater (or a control ring) gets: the full Pvp.crater.warn, or
-- what was left of its last one when it walked out within crater.rewarn s (nate's "could someone cheese it if they
-- keep running in and out of it?": stepping in and out kept a hero in the unhittable warning forever)
function PvpRules.warnFor(config: any, f: Flag, now: number): number
	local c = P(config).crater
	if f.warnLeft and f.warnOutAt and now - f.warnOutAt <= (c.rewarn or 0) then
		return math.min(c.warn, f.warnLeft)
	end
	return c.warn
end

-- (polish pass 24) LEAVE during the warning: what was left of it is remembered like walking out (crater.rewarn)
function PvpRules.leaveWarn(f: Flag, now: number)
	if f.crater == "warn" then
		f.warnLeft = math.max(0, f.warnUntil - now)
		f.warnOutAt = now
	end
end

-- Spawn protection: once per life, from the respawn
function PvpRules.protect(config: any, f: Flag, now: number)
	if not f.protectUsed then
		f.protectUsed = true
		f.protectUntil = now + P(config).spawnProtect
		f.protectHold = now
	end
end

-- (polish pass 24) While the respawned hero is still in the safe area it came back in, its 5 s stays full: the count
-- starts when it steps out (at most Pvp.protectHoldMax s held). Attacking ends it as before. Call every tick.
function PvpRules.protectStep(config: any, f: Flag, safe: boolean, now: number)
	local held = f.protectHold
	if not held then
		return
	end
	if not safe or now >= f.protectUntil or now - held > (P(config).protectHoldMax or 0) then
		f.protectHold = nil
		return
	end
	f.protectUntil = now + P(config).spawnProtect
end

-- (polish pass 24) A revived hero gets Pvp.downed.reviveGrace s of protection from PvP hits too (robot and boss hits
-- already missed it): a flagged player waiting by a Downed body finished it the moment it stood. Ended by attacking.
function PvpRules.reviveProtect(config: any, f: Flag, now: number)
	f.protectUntil = math.max(f.protectUntil, now + (P(config).downed.reviveGrace or 0))
end

-- A new life (after a defeat): protection can be given again
function PvpRules.newLife(f: Flag)
	f.protectUsed = false
	f.protectUntil = 0
end

function PvpRules.endProtect(f: Flag)
	f.protectUntil = 0
	f.protectHold = nil
end

function PvpRules.protected(f: Flag, now: number): boolean
	return now < f.protectUntil
end

---------------------------------------------------------------------------
-- Hits and support
---------------------------------------------------------------------------

export type Side = {
	id: number,
	flag: Flag,
	level: number,
	alive: boolean,
	safe: boolean, -- in a safe area (HQ, safehouse radius, mission pocket) or a story scene
}

-- May `a` damage `b` right now? Read at the moment of every hit, for every shape (bolts, areas, chains,
-- fields, channels, echoes). Returns ok, reason.
function PvpRules.canHit(config: any, a: Side, b: Side, allies: boolean, now: number): (boolean, string?)
	if a.id == b.id or not a.alive or not b.alive then
		return false, "self"
	end
	if not PvpRules.flagged(config, a.flag, a.level) or not PvpRules.flagged(config, b.flag, b.level) then
		return false, "flag"
	end
	if a.safe or b.safe then
		return false, "safe"
	end
	if PvpRules.protected(b.flag, now) then
		return false, "protected"
	end
	if allies then
		return false, "ally"
	end
	return true, nil
end

-- May `giver` heal, shield or buff `target`? An unflagged giver cannot help a flagged target in PvP combat,
-- and a flagged giver helps a flagged target in PvP combat only when they are allies.
function PvpRules.canSupport(config: any, giver: Side, target: Side, allies: boolean, now: number): boolean
	if giver.id == target.id then
		return true
	end
	local tFlag = PvpRules.flagged(config, target.flag, target.level)
	if not tFlag or not PvpRules.inPvpCombat(config, target.flag, now) then
		return true
	end
	return PvpRules.flagged(config, giver.flag, giver.level) and allies
end

---------------------------------------------------------------------------
-- Stat compression
---------------------------------------------------------------------------

-- effective = baseline x (1 + bonus x clamp(total / baseline - 1, 0, 1))
function PvpRules.compress(config: any, baseline: number, total: number): number
	if baseline <= 0 then
		return total
	end
	local over = math.clamp(total / baseline - 1, 0, 1)
	return baseline * (1 + P(config).compressBonus * over)
end

function PvpRules.level(config: any, level: number): number
	return math.min(level, config.Stats.levelCap)
end

-- (polish pass 24) The level a hero's PvP Power and Health baselines read in a fight with a hero of level `other`: its
-- own, lifted to within Pvp.levelBand levels of a higher opponent (the higher hero keeps its own and its ranks, so it
-- still has the edge; a 10-level gap no longer decides every fight: tests/polish_pass24_test.luau #0)
function PvpRules.levels(config: any, level: number, other: number): number
	local L = PvpRules.level(config, level)
	local band = P(config).levelBand
	if not band then
		return L
	end
	return math.max(L, PvpRules.level(config, other) - band)
end

-- (nate's card 2026-11-26, "Tighter: ranks count less") The rank Pvp.rankLift gives a skill or super at a
-- level: the highest step at or under it (1 without the row or under every step)
function PvpRules.liftRank(config: any, slot: string?, level: number): number
	local row = P(config).rankLift
	local steps = row and (if slot == "super" then row.super elseif slot == "skill" then row.skill else nil)
	local r = 1
	if steps then
		for _, st in steps do
			if level >= st[1] then
				r = math.max(r, st[2])
			end
		end
	end
	return r
end

-- (polish pass 32) rankFactor's ratios by config, then by the `effective` passed in, then by ability id and ranks
local rankCache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

-- The damage factor (1 or more) for a lower hero's hit in a fight with a hero of level `other`: its ability's coeff at
-- the rank Pvp.rankLift gives the OTHER hero's level over its coeff at its own rank (both without gear mods, its own mod pick or pick 1). `effective` is
-- AbilityRules.effective (passed in so this module stays free of AbilityRules)
function PvpRules.rankFactor(config: any, eff: any, level: number, other: number, effective: any): number
	local row = eff and eff.id and config.Abilities.list[eff.id]
	if not row or (row.slot ~= "skill" and row.slot ~= "super") then
		return 1
	end
	local L = PvpRules.levels(config, level, other)
	if L <= PvpRules.level(config, level) then
		return 1 -- the higher hero (or an even fight): its own ranks
	end
	local own = eff.rank or 1
	local lifted = PvpRules.liftRank(config, row.slot, PvpRules.level(config, other))
	if lifted <= own then
		return 1
	end
	local pick = eff.modPick or 1
	-- (polish pass 32, perf) the ratio for (ability, own rank, lifted rank, pick) is worked out once per config and
	-- `effective`: every PvP hit of a lower hero built two whole ability rows (a clone, its mods) to compare two coeffs
	local key = own * 10000 + lifted * 100 + pick
	local byFn = rankCache[config]
	if not byFn then
		byFn = setmetatable({}, { __mode = "k" }) :: any
		rankCache[config] = byFn
	end
	local byId = byFn[effective]
	if not byId then
		byId = {}
		byFn[effective] = byId
	end
	local rows = byId[eff.id]
	if not rows then
		rows = {}
		byId[eff.id] = rows
	end
	local kept = rows[key]
	if kept then
		return kept
	end
	local a = effective(config, eff.id, own, pick)
	local b = effective(config, eff.id, lifted, pick)
	local ca, cb = tonumber(a.coeff) or 0, tonumber(b.coeff) or 0
	local f = if ca <= 0 or cb <= 0 then 1 else math.max(1, cb / ca)
	rows[key] = f
	return f
end

-- Power in PvP: the level baseline (30 + 6 x L) against Power with gear Might
function PvpRules.power(config: any, level: number, might: number): number
	local s = config.Stats.power
	local L = PvpRules.level(config, level)
	local base = s.base + s.perLevel * L
	return PvpRules.compress(config, base, base + math.max(0, might))
end

-- Health in PvP: the class baseline at the level against the hero's real max health
function PvpRules.health(config: any, level: number, vitality: number, classId: string): number
	local s = config.Stats.health
	local class = config.Classes[classId]
	local mult = if class then class.healthMult else 1
	local L = PvpRules.level(config, level)
	local base = (s.base + s.perLevel * L) * mult
	local total = (s.base + s.perLevel * L + s.perVitality * math.max(0, vitality)) * mult
	return PvpRules.compress(config, base, total)
end

-- Focus, Precision and Resolve have no level baseline: their gear value counts at minorScale
function PvpRules.minor(config: any, value: number): number
	return value * P(config).minorScale
end

export type DamageContext = {
	power: number, -- the attacker's Power this hit was rolled with
	pvpPower: number, -- PvpRules.power for the attacker
	maxHealth: number, -- the target's real max health
	pvpHealth: number, -- PvpRules.health for the target
	super: boolean?,
	-- (polish pass 24) the fight's level (the higher hero's): with it, Pvp.damage's scale at that level and its
	-- one-hit cap apply (FlagService.damage always sends it)
	level: number?,
}

-- (polish pass 24) PvP's damage scale at the fight's level: Pvp.damage.scale's { level, scale } points, straight
-- between them and flat past the ends (1 without the row). After passes 13 and 14 raised the ability and weapon
-- numbers, two flagged heroes of a level beat each other in 1.6 to 2.7 s of an opener and a super one-shot a level
-- 30 or 40 hero (tests/polish_pass24_test.luau #0)
function PvpRules.damageScale(config: any, level: number): number
	local row = P(config).damage
	local pts = row and row.scale
	if not pts or #pts == 0 then
		return 1
	end
	if level <= pts[1][1] then
		return pts[1][2]
	end
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		if level <= b[1] then
			return a[2] + (b[2] - a[2]) * (level - a[1]) / math.max(1e-6, b[1] - a[1])
		end
	end
	return pts[#pts][2]
end

-- Turn a PvE damage roll into PvP damage: compressed Power, damage scaled so the target dies in as many
-- hits as its compressed health would take, supers at 60%.
function PvpRules.damage(config: any, raw: number, ctx: DamageContext): number
	if raw <= 0 then
		return 0
	end
	local d = raw * (ctx.pvpPower / math.max(1, ctx.power))
	d *= ctx.maxHealth / math.max(1, ctx.pvpHealth)
	if ctx.super then
		d *= P(config).superMult
	end
	if ctx.level then
		d *= PvpRules.damageScale(config, ctx.level)
		-- (polish pass 24) no single hit takes more than Pvp.damage.hitCap of the target's health (no one-shots)
		local cap = P(config).damage and P(config).damage.hitCap
		if cap then
			d = math.min(d, cap * ctx.maxHealth)
		end
	end
	return d
end

-- How a Legendary perk works with PvP: 1 full, 0.5 half, 0 off (Config.Gear.perks[perk].pvp)
function PvpRules.perk(config: any, perk: string): number
	local row = config.Gear.perks[perk]
	if not row or row.pvp == "off" then
		return 0
	end
	return if row.pvp == "half" then 0.5 else 1
end

---------------------------------------------------------------------------
-- Defeat, loss and rewards
---------------------------------------------------------------------------

-- Credits a PvP defeat moves: 5% of on-hand Credits above 500, at most 300
function PvpRules.loss(config: any, onHand: number): number
	local l = P(config).loss
	return math.min(l.max, math.floor(math.max(0, onHand - l.buffer) * l.share))
end

export type Win = { w: number, l: number, t: number, paid: boolean? }
-- losses (polish pass 24): when each hero last paid a defeat's Credits (Pvp.loss.perHour)
export type Ledger = {
	wins: { Win },
	review: { { a: number, b: number, t: number } },
	losses: { [number]: { number } }?,
}

function PvpRules.newLedger(): Ledger
	return { wins = {}, review = {}, losses = {} }
end

-- (polish pass 24) May this defeat take the loser's Credits? At most Pvp.loss.perHour an hour; records it when so.
function PvpRules.lossOk(config: any, ledger: Ledger, loser: number, now: number): boolean
	local cap = P(config).loss.perHour
	if not cap then
		return true
	end
	local book = ledger.losses or {}
	ledger.losses = book
	local list = book[loser] or {}
	for i = #list, 1, -1 do
		if now - list[i] > 3600 then
			table.remove(list, i)
		end
	end
	if #list >= cap then
		book[loser] = list
		return false
	end
	table.insert(list, now)
	book[loser] = list
	return true
end

local function prune(config: any, ledger: Ledger, now: number)
	local keep = P(config).farm.altWindow
	local i = 1
	while i <= #ledger.wins do
		if now - ledger.wins[i].t > keep then
			table.remove(ledger.wins, i)
		else
			i += 1
		end
	end
	-- (polish pass 31) and a loser's hour of paid defeats (lossOk) once it is over: those lists were kept for every
	-- hero who ever lost a PvP fight on the server
	if ledger.losses then
		for id, list in ledger.losses do
			if #list == 0 or now - list[#list] > 3600 then
				ledger.losses[id] = nil
			end
		end
	end
end

local function count(ledger: Ledger, w: number, l: number, since: number): number
	local n = 0
	for _, row in ledger.wins do
		if row.w == w and row.l == l and row.t >= since then
			n += 1
		end
	end
	return n
end

export type WinContext = {
	winnerLevel: number,
	loserLevel: number,
	sameSide: boolean,
	inBoss: boolean,
}

-- Record a win and return the pay factor (0, 0.25, 0.5 or 1) and why it was cut. A 3-and-3 trade inside
-- 60 minutes pays zero both ways and lands in ledger.review once per pair.
function PvpRules.win(
	config: any,
	ledger: Ledger,
	winner: number,
	loser: number,
	now: number,
	ctx: WinContext
): (number, string?)
	local f = P(config).farm
	prune(config, ledger, now)
	local before = count(ledger, winner, loser, now - f.sameWindow)
	-- (polish pass 24) the winner's paid wins this hour over every target (farm.perHour)
	local paidHour = 0
	for _, row in ledger.wins do
		if row.w == winner and row.paid and now - row.t <= 3600 then
			paidHour += 1
		end
	end
	local row: Win = { w = winner, l = loser, t = now }
	table.insert(ledger.wins, row)
	local since = now - f.altWindow
	local ab = count(ledger, winner, loser, since)
	local ba = count(ledger, loser, winner, since)
	if ab >= f.altWins and ba >= f.altWins then
		local logged = false
		for _, r in ledger.review do
			if (r.a == winner and r.b == loser) or (r.a == loser and r.b == winner) then
				logged = true
			end
		end
		if not logged then
			table.insert(ledger.review, { a = winner, b = loser, t = now })
		end
		return 0, "trade"
	end
	-- a pair already logged keeps paying nothing for the hour
	for _, r in ledger.review do
		if
			((r.a == winner and r.b == loser) or (r.a == loser and r.b == winner))
			and now - r.t <= f.altWindow
		then
			return 0, "trade"
		end
	end
	if before >= f.sameTarget then
		return 0, "repeat"
	end
	if ctx.loserLevel <= ctx.winnerLevel - f.levelGap then
		return 0, "gap"
	end
	if f.perHour and paidHour >= f.perHour then
		return 0, "cap"
	end
	row.paid = true
	local m = 1
	local why = nil
	if ctx.sameSide then
		m *= f.sameSide
		why = "side"
	end
	if ctx.inBoss then
		m *= f.boss
		why = "boss"
	end
	return m, why
end

-- What a win pays at a factor: Credits 40 + 2 x target level and Fame 15, scaled (rounded down)
function PvpRules.reward(config: any, loserLevel: number, factor: number): (number, number)
	local r = P(config).reward
	local credits = (r.credits[1] + r.credits[2] * loserLevel) * factor
	return math.floor(credits), math.floor(r.fame * factor)
end

---------------------------------------------------------------------------
-- Downed and revive
---------------------------------------------------------------------------

function PvpRules.reviveTime(config: any, classId: string): number
	local d = P(config).downed
	return if classId == "Mystic" then d.reviveWarden else d.reviveTime
end

-- (polish pass 38) When a Downed count runs out. downAt: when the hero went Down; helpAt: the last time someone who
-- could revive them was near (Pvp.downed.helpRange; downAt when nobody ever was); near: someone is near now;
-- reviveDone: when a revive in progress finishes. With help near the full Pvp.downed.time; with none, `soloTime` after
-- the last help was near (never past the full count); a revive in progress always gets to finish.
function PvpRules.downEnds(
	config: any,
	downAt: number,
	helpAt: number,
	near: boolean,
	reviveDone: number?
): number
	local d = P(config).downed
	local t = downAt + d.time
	if not near then
		t = math.min(t, math.max(downAt, helpAt) + (d.soloTime or d.time))
	end
	if reviveDone then
		t = math.max(t, reviveDone + 0.05)
	end
	return t
end

-- (polish pass 38) Seconds from a defeat to the new body: none when the scene the hero is in has its own respawn spot
-- (ownSpot: a mission pocket's checkpoint or squadmate, the opening's beat), as Give Up, since the Defeated screen's
-- safehouse pick does nothing there; else Pvp.respawn's
function PvpRules.respawnWait(config: any, pvp: boolean, ownSpot: boolean): number
	if ownSpot and not pvp then
		return 0
	end
	local r = P(config).respawn
	return if pvp then r.pvp else r.pve
end

-- (polish pass 38) Is a grace (the revive's, a respawn's: robot and boss hits miss) still on? Until `untilT`, and only
-- while the hero has not cast or thrown since it began at `from` (ended by attacking, as PvP's spawn protection)
function PvpRules.graceOn(untilT: number?, from: number?, lastCast: number?, now: number): boolean
	if untilT == nil or now >= untilT then
		return false
	end
	return from == nil or (lastCast or 0) < from
end

-- (polish pass 38) Does a carrier still hold what they carry (an incident's citizen, a Sunken Line commuter)? Standing
-- or Downed (a revive picks the carry up where it fell), never travelling or defeated
function PvpRules.holdsCarry(alive: boolean, downed: boolean, traveling: boolean): boolean
	return (alive or downed) and not traveling
end

export type ReviveBook = { [number]: { { t: number, target: number } } }

-- (polish pass 38) The revive's Renown pop for helper on target now, recorded in book: Pvp.downed.reviveRenown, or 0
-- past Pvp.downed.renownCap (`pair` revives of one hero every `pairWindow` s, `hour` revives an hour per helper)
function PvpRules.reviveRenown(
	config: any,
	book: ReviveBook,
	helper: number,
	target: number,
	now: number
): number
	local d = P(config).downed
	local cap = d.renownCap
	if not cap then
		return d.reviveRenown
	end
	local list: { { t: number, target: number } } = book[helper] or {}
	book[helper] = list
	for i = #list, 1, -1 do
		if now - list[i].t > math.max(3600, cap.pairWindow) then
			table.remove(list, i)
		end
	end
	local pair, hour = 0, 0
	for _, row in list do
		if now - row.t <= 3600 then
			hour += 1
		end
		if row.target == target and now - row.t <= cap.pairWindow then
			pair += 1
		end
	end
	if pair >= cap.pair or hour >= cap.hour then
		return 0
	end
	table.insert(list, { t = now, target = target })
	return d.reviveRenown
end

-- What a Roblox Reset (the character dies outside the game's own rules) counts as (2026-11-18):
-- * Downed: Give Up, with Give Up's costs only (none past the defeat itself)
-- * standing, PvP damage taken within the combat-log window (attacker set): that PvP defeat, the same as
--   leaving then, so a Reset never dodges a lost fight
-- * otherwise: a plain defeat, as before
function PvpRules.resetOutcome(downed: boolean, alive: boolean, attacker: number?): string
	if downed then
		return "giveUp"
	elseif alive and attacker ~= nil then
		return "pvp"
	end
	return "plain"
end

---------------------------------------------------------------------------
-- Fame and Infamy
---------------------------------------------------------------------------

-- The rank (1 to 10) for a Fame total
function PvpRules.fameRank(config: any, points: number): number
	local rank = 1
	for i, row in P(config).fame.ranks do
		if points >= row.at then
			rank = i
		end
	end
	return rank
end

-- Fame for an earn action (incident, rescue, contract, mission, boss tiers, pvp); villains get 3 a rescue
function PvpRules.fameFor(config: any, action: string, side: string): number
	local f = P(config).fame
	if action == "rescue" and side == "villain" then
		return f.rescueVillain
	end
	local v = f[action]
	return if type(v) == "number" then v else 0
end

-- A flagged player's bounty in Credits (Config.Pvp.bounty; 0: none): its PvP win streak, and for a villain its
-- Infamy rank. Never on an unflagged player (PvP is opt-in).
function PvpRules.bounty(config: any, flagged: boolean, streak: number, side: string?, rank: number): number
	local b = P(config).bounty
	if not b or not flagged then
		return 0
	end
	local v = 0
	if streak >= b.streakAt then
		v += b.base + (streak - b.streakAt) * b.step
	end
	if side == "villain" and rank >= b.infamyRank then
		v += b.infamy
	end
	return math.min(v, b.max)
end

-- What collecting a bounty pays: Credits and Fame, both cut by the win's anti-farming factor
function PvpRules.bountyPay(config: any, bounty: number, factor: number): (number, number)
	if bounty <= 0 or factor <= 0 then
		return 0, 0
	end
	return math.floor(bounty * factor), math.floor(P(config).fame.bounty * factor)
end

-- Points to the next rank, or nil at the top
function PvpRules.nextRank(config: any, points: number): number?
	local ranks = P(config).fame.ranks
	local r = PvpRules.fameRank(config, points)
	local nxt = ranks[r + 1]
	return if nxt then nxt.at else nil
end

return PvpRules
