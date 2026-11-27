-- AbilityService: ranks, mods, respec and loadouts (spec: Services > Abilities "Cooldowns, ranks, mods, budget
-- check"; Remote events Hero.Loadout, Skills.Rank, Skills.Mod, Skills.Respec). Every request is checked
-- here against AbilityRules; the client's loadout screen only asks.
-- Loadouts change at a safehouse or HQ out of combat (anywhere with the Quick Swap pass; M4); respec is free
-- at a safehouse or HQ with a 10-minute
-- cooldown (spec) and refunds the Credits ranks cost into the bank (Decisions.md), so builds are free to try.
-- Ranks cost Skill Points and Credits (spec: Sinks); Config.Dev.freeRankCredits waives Credits in Studio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local AbilityRules = require(Shared:WaitForChild("AbilityRules"))
local Cooldowns = require(Shared:WaitForChild("Cooldowns"))

local HeroService = require(script.Parent.HeroService)
local EconomyService = require(script.Parent.EconomyService)
local DataService = require(script.Parent.DataService)
local SafehouseService = require(script.Parent.SafehouseService)
local Analytics = require(script.Parent.Analytics)

local AbilityService = {}

local A = Config.Abilities

local function notice(hero: any, ok: boolean, reason: string?)
	if hero.player then
		Net.fire("AbilityNotice", hero.player, { ok = ok, reason = reason })
	end
end

-- The ranked numbers of an ability for this hero
function AbilityService.effective(hero: any, id: string): { [string]: any }
	return HeroService.effective(hero, id)
end

function AbilityService.rank(hero: any, id: string): (boolean, string?)
	local free = Config.Dev.freeRankCredits and game:GetService("RunService"):IsStudio()
	local ok, reason, _, credits = AbilityRules.canRank(Config, hero, id, free)
	if not ok then
		return false, reason
	end
	if not EconomyService.spend(hero, credits) then
		return false, "credits"
	end
	-- a weapon skill is rank 1 once Mastery opens it, so its first bought rank is 2 (weapon ranks, 2026-11-21)
	hero.ranks[id] = (
		if AbilityRules.isWeapon(A.list[id])
			then AbilityRules.weaponRank(hero.ranks, id)
			else hero.ranks[id] or 0
	) + 1
	if hero.player then
		DataService.saveSoon(hero.player)
		Analytics.event(hero.player, "skill_rank", 1, { id, hero.ranks[id] })
		Analytics.step(hero.player, "Combat", "skill_rank")
	end
	return true, nil
end

function AbilityService.pickMod(hero: any, id: string, pick: number): (boolean, string?)
	local row = A.list[id]
	if not row or not row.mods or not row.mods[pick] then
		return false, "no mod"
	end
	local need = if row.slot == "super" then 2 else 3
	if (hero.ranks[id] or 0) < need then
		return false, "rank"
	end
	hero.mods[id] = pick -- changing the pick later is free (players try builds without fear)
	if hero.player then
		DataService.saveSoon(hero.player) -- (polish pass 7) the pick is saved like a rank
	end
	return true, nil
end

function AbilityService.respec(hero: any): (boolean, string?)
	local now = os.clock()
	if now < hero.respecAt then
		return false, "cooldown"
	end
	-- (polish pass 40) SafehouseService.fighting: the HQ's dummies are practice, never a fight
	if SafehouseService.fighting(hero) then
		return false, "combat"
	end
	if hero.player and not SafehouseService.near(hero) then
		return false, "safehouse"
	end
	-- (polish pass 7) back to the main path's starters plus every slotted skill and super at rank 1, so no slot is
	-- empty after a respec; everything above rank 1, every mod and every unslotted skill comes back as points and
	-- Credits (AbilityRules.respecKeep)
	local ranks, loadouts = AbilityRules.respecKeep(Config, hero, hero.loadouts or { hero.loadout })
	local refund = AbilityRules.creditsSpent(Config, hero.ranks, hero.startSet)
		- AbilityRules.creditsSpent(Config, ranks, hero.startSet)
	EconomyService.refund(hero, refund)
	hero.ranks = ranks
	hero.mods = {}
	hero.loadouts = { loadouts[1], loadouts[2] or table.clone(loadouts[1]) }
	if hero.loadoutIndex ~= 2 or hero.level < A.secondLoadoutLevel then
		hero.loadoutIndex = 1
	end
	hero.loadout = hero.loadouts[hero.loadoutIndex]
	hero.setId = hero.loadout.set
	hero.respecAt = now + A.respecCooldown
	Cooldowns.clear(hero.cooldowns)
	if hero.player then
		DataService.saveSoon(hero.player) -- (polish pass 7) a respec, its refund and the kept picks survive a crash
	end
	return true, nil
end

-- index 1 or 2; set and the picks as ability ids
function AbilityService.setLoadout(
	hero: any,
	index: number,
	set: string,
	skills: { string },
	super: string?
): (boolean, string?)
	if index == 2 and hero.level < A.secondLoadoutLevel then
		return false, "second loadout locked"
	end
	if SafehouseService.fighting(hero) then -- (polish pass 40) the HQ's dummies are practice, never a fight
		return false, "combat"
	end
	local here, why = SafehouseService.canSwap(hero)
	local loadout = { set = set, basic = AbilityRules.basicOf(Config, set), skills = skills, super = super }
	-- (polish pass 25) filling a slot that just opened (level 5, 10, the super at 20) is fine anywhere; (polish pass
	-- 31) only in the loadout in use: saving the other one also puts it in hand (loadoutIndex below), so "filling" an
	-- empty slot of loadout 2 swapped to it in the street
	local fills = index == hero.loadoutIndex
		and AbilityRules.fillsOnly(hero.loadouts[index] or hero.loadout, loadout)
	if not here and not fills then
		return false, why
	end
	-- the main path's basic and two starter skills are always learned (borrowed skills are bought)
	if set == hero.startSet then
		for _, id in A.starter[set] do
			hero.ranks[id] = math.max(hero.ranks[id] or 0, 1)
		end
		local basic = AbilityRules.basicOf(Config, set)
		if basic then
			hero.ranks[basic] = 1
		end
	end
	local ok, reason = AbilityRules.validate(Config, hero, loadout)
	if not ok then
		return false, reason
	end
	hero.loadouts[index] = loadout
	hero.loadoutIndex = index
	hero.loadout = loadout
	hero.setId = set
	if hero.player then
		DataService.saveSoon(hero.player)
	end
	return true, nil
end

local function num(n: number): string?
	if n == 0 then
		return nil
	end
	local row = A.byNum[n]
	return row and row.id
end

function AbilityService.init()
	Net.on("SkillsRank", function(player, n: number)
		local hero = HeroService.get(player)
		local id = num(n)
		if hero and id then
			local ok, reason = AbilityService.rank(hero, id)
			notice(hero, ok, reason)
			HeroService.sendState(hero)
		end
	end)
	Net.on("SkillsMod", function(player, n: number, pick: number)
		local hero = HeroService.get(player)
		local id = num(n)
		if hero and id then
			local ok, reason = AbilityService.pickMod(hero, id, pick)
			notice(hero, ok, reason)
			HeroService.sendState(hero)
		end
	end)
	-- side-content (2026-11-19): mobility training: the hero's current pick one rank up (Shared.MoveRanks: in
	-- order, its level, Credits; earned only). MoveTrained answers the device (the TRAINED stamp and the new feel).
	Net.on("MoveTrain", function(player)
		local hero = HeroService.get(player)
		local profile = DataService.get(player)
		if not hero or not profile or not hero.loaded then
			return
		end
		local credits = profile.currency.credits + profile.currency.banked
		local ok, reason, rank = HeroService.trainMobility(hero, credits, function(cost)
			return EconomyService.spend(hero, cost)
		end)
		Net.fire("MoveTrained", player, { ok = ok, reason = reason, rank = rank, pick = hero.mobility })
		if ok then
			Analytics.event(player, "mobility_rank", rank, { hero.mobility })
			DataService.saveSoon(player)
		end
	end)
	-- the mobility upgrade rework (nate 2026-11-20): a choice rank's move (the first pick free anywhere, a swap at a
	-- safehouse or HQ: SafehouseService.canSwap)
	Net.on("MoveChoose", function(player, rank: number, option: number)
		local hero = HeroService.get(player)
		if not hero or not hero.loaded then
			return
		end
		-- (polish pass 40) a swap waits out a fight, as a skill swap or a respec does (it went through mid-fight at a
		-- safehouse or with Quick Swap); the first pick of a rank is still free anywhere, any time
		local fighting = SafehouseService.fighting(hero)
		local canSwap = SafehouseService.canSwap(hero) and not fighting
		local ok, reason = HeroService.chooseMove(hero, math.floor(rank), math.floor(option), canSwap)
		if not ok and reason == "safehouse" and fighting then
			reason = "combat"
		end
		Net.fire("MoveChosen", player, { ok = ok, reason = reason })
		if ok then
			Analytics.event(player, "mobility_move", rank, { hero.mobility, tostring(option) })
			DataService.saveSoon(player)
		end
	end)
	Net.on("SkillsRespec", function(player)
		local hero = HeroService.get(player)
		if hero then
			local ok, reason = AbilityService.respec(hero)
			notice(hero, ok, reason)
			HeroService.sendState(hero)
		end
	end)
	Net.on(
		"HeroLoadout",
		function(
			player,
			index: number,
			setNum: number,
			s1: number,
			s2: number,
			s3: number,
			s4: number,
			sup: number
		)
			local hero = HeroService.get(player)
			local set = A.sets[setNum]
			if not hero or not set then
				return
			end
			local skills = {}
			for _, n in { s1, s2, s3, s4 } do
				local id = num(n)
				if id then
					table.insert(skills, id)
				end
			end
			local ok, reason = AbilityService.setLoadout(hero, index, set, skills, num(sup))
			if ok then
				Analytics.step(player, "Combat", "loadout_swap")
			end
			notice(hero, ok, reason)
			HeroService.sendState(hero)
		end
	)
	Net.on("Awaken", function(player)
		local hero = HeroService.get(player)
		if hero then
			HeroService.awaken(hero)
		end
	end)
end

return AbilityService
