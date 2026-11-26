--!strict
-- AbilityRules: ranks, mods, capstones, skill points, cooldowns and the loadout budget (spec: Loadout rules;
-- Skill points, ranks and respec). Pure, so the server's checks, the loadout screen and the tests agree.
-- Skills have 5 ranks: 1 learn, 2 +10% coeff, 3 pick 1 of 2 mods, 4 -8% cooldown, 5 capstone.
-- Supers have 3 ranks (Decisions.md, 2026-11-16): 1 learn, 2 +10% coeff and the mod pick, 3 capstone and
-- -8% cooldown. Basics have no ranks.

local AbilityRules = {}

local SCALED = { "coeff", "endCoeff", "touchCoeff", "fieldCoeff", "delayCoeff", "hfCoeff", "trail" }
-- (polish pass 3, 2026-11-23) rank 2's +10% also reaches a move's other damage numbers: Grenade Roll's whole hit is its
-- dropCoeff (rank 2 used to add nothing at all), Polarity Flip's clash, Pulse Bound's landing ring, Core Rip's rip,
-- Rust of Ages' decay, Frozen Moment's release, Searing Gaze's and Ward Totem's burn, the summons' minions. The super
-- multiplier stays on SCALED only (a super's minions keep their own tuning).
local RANKED = table.clone(SCALED)
for _, k in
	{
		"dropCoeff",
		"clashCoeff",
		"landCoeff",
		"ripCoeff",
		"rustCoeff",
		"stasisCoeff",
		"burnCoeff",
		"minionCoeff",
	}
do
	table.insert(RANKED, k)
end
AbilityRules.SCALED = SCALED
AbilityRules.RANKED = RANKED

local function applyMod(eff: { [string]: any }, mod: any)
	if mod.add then
		for k, v in mod.add do
			eff[k] = (eff[k] or 0) + v
		end
	end
	if mod.mul then
		for k, v in mod.mul do
			if eff[k] then
				eff[k] *= v
			end
		end
	end
	if mod.set then
		for k, v in mod.set do
			eff[k] = v
		end
	end
end

function AbilityRules.maxRank(row: any): number
	if row.slot == "basic" then
		return 1
	elseif row.slot == "super" then
		return 3
	end
	return 5
end

-- The numbers an ability has at a rank with a mod pick (1 or 2). Returns a new table.
-- extra: mods from gear (Epic set 4-piece bonuses), applied after ranks, mods and the capstone
function AbilityRules.effective(
	config: any,
	id: string,
	rank: number?,
	modPick: number?,
	extra: { any }?
): { [string]: any }
	local A = config.Abilities
	local row = A.list[id]
	assert(row, "unknown ability " .. tostring(id))
	local eff = table.clone(row)
	local r = rank or 1
	eff.rank = r
	if row.slot == "basic" then
		return eff
	end
	local function finish()
		if extra then
			for _, mod in extra do
				applyMod(eff, mod)
			end
		end
		return eff
	end
	local isSuper = row.slot == "super"
	if isSuper and A.superMult then
		for _, k in SCALED do
			if type(eff[k]) == "number" then
				eff[k] *= A.superMult
			end
		end
	end
	if r >= 2 then
		for _, k in RANKED do
			if type(eff[k]) == "number" then
				eff[k] *= 1 + A.rankCoeff
			end
		end
	end
	local modRank = if isSuper then 2 else 3
	if r >= modRank and modPick and row.mods and row.mods[modPick] then
		applyMod(eff, row.mods[modPick])
		eff.modPick = modPick
	end
	local cdRank = if isSuper then 3 else 4
	if r >= cdRank then
		eff.cd *= 1 - A.rankCooldown
	end
	local capRank = if isSuper then 3 else 5
	if r >= capRank and row.cap then
		applyMod(eff, row.cap)
		eff.capstone = true
	end
	return finish()
end

-- Cost to go from toRank - 1 to toRank: skill points, Credits
function AbilityRules.rankCost(config: any, id: string, toRank: number): (number, number)
	local A = config.Abilities
	local row = A.list[id]
	if row.slot == "super" then
		return A.superRankPoints[toRank] or math.huge, A.superRankCredits[toRank] or math.huge
	end
	return A.rankPoints[toRank] or math.huge, A.rankCredits[toRank] or math.huge
end

function AbilityRules.pointsEarned(config: any, level: number, bonus: number?): number
	return level * config.Abilities.pointsPerLevel + (bonus or 0)
end

function AbilityRules.pointsSpent(config: any, ranks: { [string]: number }, startSet: string?): number
	local total = 0
	for id, r in ranks do
		local row = config.Abilities.list[id]
		if row and row.slot ~= "basic" then
			for k = 1, r do
				if
					(not AbilityRules.isStarter(config, id, startSet) or k > 1)
					and not (row.set == "Weapon" and k == 1)
				then
					total += (AbilityRules.rankCost(config, id, k))
				end
			end
		end
	end
	return total
end

-- Credits paid for these ranks (refunded by a respec, so trying builds costs nothing)
function AbilityRules.creditsSpent(config: any, ranks: { [string]: number }, startSet: string?): number
	local total = 0
	for id, r in ranks do
		local row = config.Abilities.list[id]
		if row and row.slot ~= "basic" then
			for k = 1, r do
				if
					(not AbilityRules.isStarter(config, id, startSet) or k > 1)
					and not (row.set == "Weapon" and k == 1)
				then
					total += select(2, AbilityRules.rankCost(config, id, k))
				end
			end
		end
	end
	return total
end

-- The two skills every path starts with are learned for free (spec: 2 skill slots at level 1). With a main
-- path given, only that path's starters are free: a borrowed path's starters cost points like any skill.
function AbilityRules.isStarter(config: any, id: string, startSet: string?): boolean
	local row = config.Abilities.list[id]
	if row and startSet and row.set ~= startSet then
		return false
	end
	local starter = row and config.Abilities.starter[row.set]
	return starter ~= nil and table.find(starter, id) ~= nil
end

-- The archetype a path belongs to (Classes.paths)
function AbilityRules.archetypeOf(config: any, set: string): string?
	for _, id in config.Classes.order do
		if table.find(config.Classes[id].paths, set) then
			return id
		end
	end
	return nil
end

-- A path is playable once it has its abilities (a basic and a super)
function AbilityRules.pathReady(config: any, set: string): boolean
	return AbilityRules.basicOf(config, set) ~= nil and AbilityRules.superOf(config, set) ~= nil
end

-- The paths a hero may pick in one archetype (creator)
function AbilityRules.paths(config: any, classId: string): { string }
	local out = {}
	local class = config.Classes[classId]
	for _, set in (if class then class.paths else {}) do
		if AbilityRules.pathReady(config, set) then
			table.insert(out, set)
		end
	end
	return out
end

-- A Hero Pass path (Abilities.passPaths, 2026-11-23: Gale, season 2's free path) is open only to a player who
-- claimed it (owned: the set of claimed pass paths, PassRules.ownedPaths); every other path is always owned
function AbilityRules.pathOwned(config: any, set: string, owned: { [string]: boolean }?): boolean
	local gate = config.Abilities.passPaths
	if not (gate and gate[set]) then
		return true
	end
	return owned ~= nil and owned[set] == true
end

-- Mostly one path (nate, 2026-11-16): the hero's main path is open from level 1; another path of the same
-- archetype opens for borrowing at Abilities.borrowLevel. A Hero Pass path is borrowed only once claimed (owned).
function AbilityRules.setUnlocked(
	config: any,
	level: number,
	set: string,
	startSet: string?,
	owned: { [string]: boolean }?
): boolean
	local main = startSet or config.Abilities.defaultLoadout.set
	if set == main then
		return true
	end
	if not AbilityRules.pathOwned(config, set, owned) then
		return false
	end
	local arch = AbilityRules.archetypeOf(config, set)
	if arch == nil then
		return false
	end
	if arch == AbilityRules.archetypeOf(config, main) then
		return level >= config.Abilities.borrowLevel
	end
	-- another archetype's path (nate 2026-11-21 03:07Z: up to 2 skills from any class)
	return config.Abilities.crossMax ~= nil and level >= (config.Abilities.crossLevel or math.huge)
end

-- Skills learned from another archetype's paths (the cross-class limit counts these; 2026-11-21)
function AbilityRules.crossBorrowed(config: any, ranks: { [string]: number }, startSet: string?): number
	local main = startSet or config.Abilities.defaultLoadout.set
	local home = AbilityRules.archetypeOf(config, main)
	local n = 0
	for id, rank in ranks do
		local row = config.Abilities.list[id]
		if row and rank > 0 and row.set ~= "Weapon" and AbilityRules.archetypeOf(config, row.set) ~= home then
			n += 1
		end
	end
	return n
end

-- Is this path another archetype's than the main path's?
function AbilityRules.isCross(config: any, set: string, startSet: string?): boolean
	local main = startSet or config.Abilities.defaultLoadout.set
	local arch = AbilityRules.archetypeOf(config, set)
	return arch ~= nil and arch ~= AbilityRules.archetypeOf(config, main)
end

-- (nate 2026-11-24, "Borrowed skills hit at 80%") the damage multiplier on one ability for a hero: a skill learned
-- from another archetype's path (the cross-class borrow) hits at Abilities.crossDamage; the main archetype's skills,
-- same-archetype borrows, weapons, basics and supers at 1
function AbilityRules.crossMult(config: any, row: any, startSet: string?): number
	if not row or row.slot ~= "skill" or row.set == "Weapon" or not row.set then
		return 1
	end
	if AbilityRules.isCross(config, row.set, startSet) then
		return config.Abilities.crossDamage or 1
	end
	return 1
end

-- Skills learned from other paths (the borrow limit counts these)
function AbilityRules.borrowed(config: any, ranks: { [string]: number }, startSet: string?): number
	local main = startSet or config.Abilities.defaultLoadout.set
	local n = 0
	for id, rank in ranks do
		local row = config.Abilities.list[id]
		if row and rank > 0 and row.set ~= main and row.set ~= "Weapon" then
			n += 1
		end
	end
	return n
end

function AbilityRules.skillSlots(config: any, level: number): number
	local n = 0
	for _, need in config.Abilities.slotLevels do
		if level >= need then
			n += 1
		end
	end
	return n
end

function AbilityRules.superUnlocked(config: any, level: number): boolean
	return level >= config.Abilities.superLevel
end

function AbilityRules.basicOf(config: any, set: string): string?
	for _, id in config.Abilities.order do
		local row = config.Abilities.list[id]
		if row.set == set and row.slot == "basic" then
			return id
		end
	end
	return nil
end

function AbilityRules.superOf(config: any, set: string): string?
	for _, id in config.Abilities.order do
		local row = config.Abilities.list[id]
		if row.set == set and row.slot == "super" then
			return id
		end
	end
	return nil
end

function AbilityRules.loadoutPoints(config: any, skills: { string }): number
	local total = 0
	for _, id in skills do
		local row = config.Abilities.list[id]
		total += if row then row.pts else 0
	end
	return total
end

export type HeroView = {
	level: number,
	startSet: string?,
	ranks: { [string]: number },
	bonusPoints: number?,
	credits: number?,
	weapon: number?, -- the equipped weapon (its Z X C V rank like skills: weapon ranks, nate 2026-11-21)
	weaponMastery: number?, -- that weapon's Mastery points
	paths: { [string]: boolean }?, -- the Hero Pass paths this player claimed (PassRules.ownedPaths; 2026-11-23)
}

-- Weapon ranks (nate 2026-11-21, card "Mix": "Mastery from use opens each skill, then you rank it up in the
-- POWERS screen like a power"): a weapon's Z X C V work at rank 1 the moment Mastery opens them (free), and
-- ranks 2 to 5 cost Skill Points and Credits like a power's (rankCost), with the same rank effects (more
-- damage from rank 2, a shorter cooldown at rank 4). Ranked on the equipped weapon only.
function AbilityRules.isWeapon(row: any): boolean
	return row ~= nil and row.set == "Weapon"
end

-- A weapon's Mastery level from its points (0 to max): perLevel points a level, then (polish pass 28) the levels past
-- `tail.from` (V's) cost tail.perLevel each, so max Mastery stays a long goal. WeaponRules.masteryLevel is this.
function AbilityRules.masteryLevel(config: any, points: number?): number
	local M = config.Weapons.mastery
	local p = math.max(0, points or 0)
	local T = M.tail
	local base = if T then T.from * M.perLevel else math.huge
	if p < base then
		return math.min(M.max, math.floor(p / M.perLevel))
	end
	return math.min(M.max, T.from + math.floor((p - base) / T.perLevel))
end

-- The points a weapon needs to reach Mastery `level`
function AbilityRules.masteryPoints(config: any, level: number): number
	local M = config.Weapons.mastery
	local T = M.tail
	local L = math.clamp(level, 0, M.max)
	if not T or L <= T.from then
		return L * M.perLevel
	end
	return T.from * M.perLevel + (L - T.from) * T.perLevel
end

-- Is this weapon skill open by Mastery (key Z is open at once)?
function AbilityRules.weaponOpen(config: any, row: any, masteryPoints: number?): boolean
	local M = config.Weapons.mastery
	local need = M.skills[row.weaponKey or ""] or math.huge
	return AbilityRules.masteryLevel(config, masteryPoints) >= need
end

-- The rank a weapon skill counts as (1 once open; ranks bought on top)
function AbilityRules.weaponRank(ranks: { [string]: number }, id: string): number
	return math.max(ranks[id] or 0, 1)
end

-- Can this hero buy the next rank? Returns ok, reason, points, credits
function AbilityRules.canRank(
	config: any,
	hero: HeroView,
	id: string,
	freeCredits: boolean?
): (boolean, string?, number, number)
	local row = config.Abilities.list[id]
	if not row or row.slot == "basic" then
		return false, "no ranks", 0, 0
	end
	if AbilityRules.isWeapon(row) then
		if hero.weapon ~= row.weapon then
			return false, "weapon", 0, 0
		end
		if not AbilityRules.weaponOpen(config, row, hero.weaponMastery) then
			return false, "mastery", 0, 0
		end
		local wcur = AbilityRules.weaponRank(hero.ranks, id)
		if wcur >= AbilityRules.maxRank(row) then
			return false, "max rank", 0, 0
		end
		local wpts, wcr = AbilityRules.rankCost(config, id, wcur + 1)
		if freeCredits then
			wcr = 0
		end
		local wleft = AbilityRules.pointsEarned(config, hero.level, hero.bonusPoints)
			- AbilityRules.pointsSpent(config, hero.ranks, hero.startSet)
		if wpts > wleft then
			return false, "points", wpts, wcr
		end
		if wcr > (hero.credits or 0) then
			return false, "credits", wpts, wcr
		end
		return true, nil, wpts, wcr
	end
	if row.set ~= hero.startSet and not AbilityRules.pathOwned(config, row.set, hero.paths) then
		return false, "pass path", 0, 0
	end
	if not AbilityRules.setUnlocked(config, hero.level, row.set, hero.startSet, hero.paths) then
		return false, "set locked", 0, 0
	end
	local main = hero.startSet or config.Abilities.defaultLoadout.set
	if row.set ~= main and row.slot ~= "skill" then
		return false, "main path only", 0, 0
	end
	if
		row.set ~= main
		and (hero.ranks[id] or 0) == 0
		and AbilityRules.borrowed(config, hero.ranks, hero.startSet) >= config.Abilities.borrowMax
	then
		return false, "borrow limit", 0, 0
	end
	if
		(hero.ranks[id] or 0) == 0
		and AbilityRules.isCross(config, row.set, hero.startSet)
		and AbilityRules.crossBorrowed(config, hero.ranks, hero.startSet)
			>= (config.Abilities.crossMax or 0)
	then
		return false, "cross limit", 0, 0
	end
	if row.slot == "super" and not AbilityRules.superUnlocked(config, hero.level) then
		return false, "super locked", 0, 0
	end
	local cur = hero.ranks[id] or 0
	if cur >= AbilityRules.maxRank(row) then
		return false, "max rank", 0, 0
	end
	local pts, credits = AbilityRules.rankCost(config, id, cur + 1)
	if cur == 0 and AbilityRules.isStarter(config, id, main) then
		pts, credits = 0, 0 -- a set's two starter skills are free to learn
	end
	if freeCredits then
		credits = 0
	end
	local left = AbilityRules.pointsEarned(config, hero.level, hero.bonusPoints)
		- AbilityRules.pointsSpent(config, hero.ranks, main)
	if pts > left then
		return false, "points", pts, credits
	end
	if credits > (hero.credits or 0) then
		return false, "credits", pts, credits
	end
	return true, nil, pts, credits
end

export type Loadout = { set: string, basic: string?, skills: { string }, super: string? }

-- Server check for Hero.Loadout (spec: points cap 52, unlocked). Returns ok, reason.
function AbilityRules.validate(config: any, hero: HeroView, loadout: Loadout): (boolean, string?)
	local A = config.Abilities
	local main = hero.startSet or A.defaultLoadout.set
	if loadout.set ~= main then
		return false, "not the main path"
	end
	if loadout.basic and loadout.basic ~= AbilityRules.basicOf(config, loadout.set) then
		return false, "basic not of the set"
	end
	if #loadout.skills > AbilityRules.skillSlots(config, hero.level) then
		return false, "too many skills"
	end
	local seen = {}
	for _, id in loadout.skills do
		local row = A.list[id]
		if not row or row.slot ~= "skill" then
			return false, "not a skill"
		end
		if seen[id] then
			return false, "duplicate"
		end
		seen[id] = true
		if row.set ~= main and not AbilityRules.pathOwned(config, row.set, hero.paths) then
			return false, "pass path"
		end
		if not AbilityRules.setUnlocked(config, hero.level, row.set, hero.startSet, hero.paths) then
			return false, "set locked"
		end
		if (hero.ranks[id] or 0) < 1 then
			return false, "not learned"
		end
	end
	if AbilityRules.loadoutPoints(config, loadout.skills) > A.loadoutCap then
		return false, "over budget"
	end
	if loadout.super then
		local row = A.list[loadout.super]
		if not row or row.slot ~= "super" then
			return false, "not a super"
		end
		if not AbilityRules.superUnlocked(config, hero.level) then
			return false, "super locked"
		end
		if row.set ~= main then
			return false, "main path only"
		end
		if (hero.ranks[loadout.super] or 0) < 1 then
			return false, "not learned"
		end
	end
	return true, nil
end

-- (polish pass 25) Does `new` only fill what `old` left empty? The same path, every skill of `old` in its own slot,
-- the super kept (or set in an empty super slot). Level 5's third slot, 10's fourth and 20's super opened with Patch's
-- "Tap POWERS!", but a loadout change was refused away from a safehouse or HQ, so a new hero in the street learned the
-- skill and could not slot it. Filling an empty slot is allowed anywhere (like a mobility rank's first move pick);
-- swapping or taking out a pick still needs a safehouse, the HQ or the Quick Swap pass.
function AbilityRules.fillsOnly(old: Loadout?, new: Loadout): boolean
	if not old or old.set ~= new.set or #new.skills < #old.skills then
		return false
	end
	for i, id in old.skills do
		if new.skills[i] ~= id then
			return false
		end
	end
	if old.super and new.super ~= old.super then
		return false
	end
	return #new.skills > #old.skills or (old.super == nil and new.super ~= nil)
end

-- (polish pass 7, 2026-11-23) A saved loadout with its bad picks taken out (a skill no longer learned, a path no
-- longer open, past the slots or the points budget, a super not learned), the rest kept in their order. On join a
-- loadout with one borrowed skill trimmed used to be refused whole, so the hero met the starter kit with every other
-- pick gone. Returns nil only when the path itself is wrong.
function AbilityRules.repairLoadout(config: any, hero: HeroView, loadout: Loadout): Loadout?
	local A = config.Abilities
	local main = hero.startSet or A.defaultLoadout.set
	if loadout.set ~= main then
		return nil
	end
	local skills = {}
	local cap = AbilityRules.skillSlots(config, hero.level)
	local pts = 0
	for _, id in loadout.skills do
		local row = A.list[id]
		local ok = row ~= nil
			and row.slot == "skill"
			and not table.find(skills, id)
			and #skills < cap
			and (row.set == main or AbilityRules.pathOwned(config, row.set, hero.paths))
			and AbilityRules.setUnlocked(config, hero.level, row.set, hero.startSet, hero.paths)
			and (hero.ranks[id] or 0) >= 1
			and pts + row.pts <= A.loadoutCap
		if ok then
			table.insert(skills, id)
			pts += row.pts
		end
	end
	local super = loadout.super
	if super then
		local row = A.list[super]
		if
			not row
			or row.slot ~= "super"
			or row.set ~= main
			or not AbilityRules.superUnlocked(config, hero.level)
			or (hero.ranks[super] or 0) < 1
		then
			super = nil
		end
	end
	return { set = main, basic = AbilityRules.basicOf(config, main), skills = skills, super = super }
end

-- (polish pass 7) A respec's ranks: the main path's starters, plus every skill and super slotted in a loadout kept
-- at rank 1, so no slot stands empty after a respec (the old respec unlearned them: a level 30 hero walked out of the
-- safehouse with two skills and no super). Ranks above 1 and every mod come back as points and Credits. The rank 1
-- learn cost of the kept picks stays spent (AbilityService refunds creditsSpent(old) - creditsSpent(kept)). Weapon
-- skills go back to their Mastery rank 1 (AbilityRules.weaponRank).
function AbilityRules.respecKeep(
	config: any,
	hero: HeroView,
	loadouts: { Loadout }
): ({ [string]: number }, { Loadout })
	local main = hero.startSet or config.Abilities.defaultLoadout.set
	local ranks, starterLoadout = AbilityRules.starter(config, main)
	for _, l in loadouts do
		for _, id in (l.skills or {}) :: { string } do
			if (hero.ranks[id] or 0) >= 1 then
				ranks[id] = math.max(ranks[id] or 0, 1)
			end
		end
		if l.super and (hero.ranks[l.super] or 0) >= 1 then
			ranks[l.super] = math.max(ranks[l.super] or 0, 1)
		end
	end
	local view = table.clone(hero) :: any
	view.ranks = ranks
	local out = {}
	for i, l in loadouts do
		out[i] = AbilityRules.repairLoadout(config, view, l) or table.clone(starterLoadout)
	end
	if #out == 0 then
		out[1] = starterLoadout
	end
	return ranks, out
end

-- A new hero's ranks and loadout for a primary set
function AbilityRules.starter(config: any, set: string): ({ [string]: number }, Loadout)
	local ranks = {}
	local skills = {}
	for _, id in config.Abilities.starter[set] do
		ranks[id] = 1
		table.insert(skills, id)
	end
	local basic = AbilityRules.basicOf(config, set) :: string
	ranks[basic] = 1
	return ranks, { set = set, basic = basic, skills = skills, super = nil }
end

export type CdContext = {
	classId: string?,
	focus: number?,
	attackSpeed: number?, -- Overcharge buff: +0.25 means 25% faster basics
	awakened: boolean?,
}

-- Seconds of cooldown after a use (Focus, class, attack speed, Awakening)
function AbilityRules.cooldown(config: any, formulas: any, eff: any, ctx: CdContext): number
	local cd = formulas.cooldown(config, eff.cd, ctx.focus or 0, ctx.classId)
	if eff.slot == "basic" then
		return cd / (1 + (ctx.attackSpeed or 0))
	end
	if ctx.awakened then
		local aw = config.Abilities.awakening
		if eff.slot == "super" then
			cd *= aw.superCharge
		else
			cd /= aw.cooldownRate
		end
	end
	if ctx.attackSpeed and ctx.attackSpeed > 0 then
		cd /= 1 + ctx.attackSpeed * 0.5 -- skills get half of the attack speed buff
	end
	return cd
end

-- Recast capstones (Double Back, Double Toss, Twin Step): after the first use a 3 s window allows one free
-- recast; the full cooldown starts after the recast, or counts from the first use if no recast came.
-- state: per hero table. afterUse returns the cooldown to start now; blocked says a lapsed window still owes
-- its cooldown.
AbilityRules.RECAST_WINDOW = 3
export type RecastState = { [string]: { untilT: number, full: number, left: number? } }

-- `recasts` (Sky Step's air steps) allows more than one recast in the window; each recast restarts it
function AbilityRules.afterUse(state: RecastState, id: string, eff: any, now: number, fullCd: number): number
	if not eff.recast and not eff.recasts then
		return fullCd
	end
	local w = state[id]
	if w and now <= w.untilT then
		local left = (w.left or 1) - 1
		if left <= 0 then
			state[id] = nil -- the last recast: now the full cooldown
			return fullCd
		end
		w.left = left
		w.untilT = now + AbilityRules.RECAST_WINDOW
		return 0.35
	end
	state[id] = { untilT = now + AbilityRules.RECAST_WINDOW, full = fullCd, left = eff.recasts or 1 }
	return 0.35
end

-- (polish pass 3, 2026-11-23) the seconds a lapsed recast window still owes (0 while the window is open or nothing is
-- owed), so the HUD's ring shows the wait instead of a ready button that does nothing (Double Back, Second Fold)
function AbilityRules.recastLeft(state: RecastState, id: string, now: number): number
	local w = state[id]
	if not w or now <= w.untilT then
		return 0
	end
	return math.max(0, w.untilT - AbilityRules.RECAST_WINDOW + w.full - now)
end

function AbilityRules.blocked(state: RecastState, id: string, now: number): boolean
	local w = state[id]
	if not w or now <= w.untilT then
		return false
	end
	if now < w.untilT - AbilityRules.RECAST_WINDOW + w.full then
		return true
	end
	state[id] = nil
	return false
end

-- Combo strings (Punch Combo, Blade Slash): the step goes 1, 2, 3 while hits land within `gap` seconds
AbilityRules.COMBO_GAP = 1.0
function AbilityRules.comboStep(lastAt: number?, lastStep: number?, now: number, hits: number): number
	if lastAt and lastStep and now - lastAt <= AbilityRules.COMBO_GAP then
		return lastStep % hits + 1
	end
	return 1
end

-- (polish pass 3, 2026-11-23) the server's step from the step the caster's device claims: a combo's press times reach
-- the server bunched or spread by the network, so its own 1.0 s gap could restart a string the device kept going (the
-- device showed hit 3, the server hit 1: the finisher went off on the wrong press). The claim is taken when it is a
-- fresh string (1) or the next step within the gap plus `slack`; anything else (a skip to the finisher) gets the
-- server's own step.
function AbilityRules.comboClaim(
	lastAt: number?,
	lastStep: number?,
	now: number,
	hits: number,
	claim: number?,
	slack: number
): number
	local own = AbilityRules.comboStep(lastAt, lastStep, now, hits)
	if not claim or claim < 1 or claim > hits or claim ~= math.floor(claim) then
		return own
	end
	if claim == 1 then
		return 1
	end
	if
		lastAt
		and lastStep
		and now - lastAt <= AbilityRules.COMBO_GAP + slack
		and claim == lastStep % hits + 1
	then
		return claim
	end
	return own
end

return AbilityRules
