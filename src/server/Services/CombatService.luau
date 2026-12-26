-- CombatService: server-authoritative hit resolution for all 40 abilities (spec: Hit resolution, Damage and
-- stats formulas, the ability table). The client plays effects at once (prediction); the server checks the
-- ability is equipped, off cooldown (100 ms leeway), the hero is up, and builds a CastPlan from the
-- attacker's position rewound by its lag (at most 150 ms) with line of sight through the city. Damage,
-- statuses, dashes, fields, channels, buffs, walls and ramps are applied here only. Results go out in 10 Hz
-- batches to players within 150 studs. Clients never send damage, targets' positions or results.
-- Also here: class passives (Overcharge, Momentum, the Bruiser taunt), Awakening's damage and super boost,
-- the meter gains, recasts, combo strings, echoes, cast windups, Parry Stance ripostes and team-up combos.
-- M5: abilities with structDmg (every super, and by slot every other damaging ability) hit buildings and flip vehicles where they land; a heavy hit
-- (coeff 2.5+) flips nearby vehicles and knocks a robot through a wall it is near (the wall turns Damaged).
-- M8: a flagged attacker's candidates include the flagged heroes it may hit (FlagService.targetsFor). Every
-- hit on a hero re-checks both flags when it lands, uses compressed stats (supers 60%, Lucky Strike off,
-- set bonuses half), and crowd control on players has diminishing returns; knockbacks, pulls and knockups
-- reach the target's own client as an impulse (HeroKnock). Heals, shields and buffs skip flagged fighters
-- an unflagged helper may not support. Stunned, lifted or Downed heroes cannot cast.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Formulas = require(Shared:WaitForChild("Formulas"))
local Cooldowns = require(Shared:WaitForChild("Cooldowns"))
local LabRules = require(Shared:WaitForChild("LabRules"))
local HitQuery = require(Shared:WaitForChild("HitQuery"))
local CastPlan = require(Shared:WaitForChild("CastPlan"))
local DeepLayout = require(Shared:WaitForChild("DeepLayout"))
local AbilityRules = require(Shared:WaitForChild("AbilityRules"))
local ChargeRules = require(Shared:WaitForChild("ChargeRules"))
local WeaponRules = require(Shared:WaitForChild("WeaponRules"))
local Awakening = require(Shared:WaitForChild("Awakening"))
local ClashRules = require(Shared:WaitForChild("ClashRules"))
local KnockRules = require(Shared:WaitForChild("KnockRules"))
local LockRules = require(Shared:WaitForChild("LockRules")) -- dash-in strikes (2026-12-16)
local EnemySim = require(Shared:WaitForChild("EnemySim")) -- (polish pass 27) knockWeight
local BuildingState = require(Shared:WaitForChild("BuildingState"))
local Status = require(Shared:WaitForChild("Status"))
local ShiftRules = require(Shared:WaitForChild("ShiftRules"))
local EyeBeams = require(Shared:WaitForChild("EyeBeams"))
local RageRules = require(Shared:WaitForChild("RageRules"))
local PvpRules = require(Shared:WaitForChild("PvpRules"))
local TimeRules = require(Shared:WaitForChild("TimeRules"))
local SoulRules = require(Shared:WaitForChild("SoulRules")) -- the Soul path (the rework, 2026-11-21)
local RogueRules = require(Shared:WaitForChild("RogueRules")) -- Marksman, Engineer, Trickster (2026-11-21)
local DarkRules = require(Shared:WaitForChild("DarkRules")) -- the Dark path (2026-11-21)
local SoundRules = require(Shared:WaitForChild("SoundRules")) -- the Sound path (Elemental, 2026-11-21)
local MorphRules = require(Shared:WaitForChild("MorphRules")) -- the Morph path's forms (2026-11-21)
local RealityRules = require(Shared:WaitForChild("RealityRules")) -- the Reality path (Mystic, 2026-11-21)
local MagnetRules = require(Shared:WaitForChild("MagnetRules")) -- the Magnetism path (Elemental, 2026-11-21)
local EnergyRules = require(Shared:WaitForChild("EnergyRules")) -- the Energy path (Elemental, 2026-11-21)
local GaleRules = require(Shared:WaitForChild("GaleRules")) -- the Gale path (Elemental, 2026-11-23)
local MimicRules = require(Shared:WaitForChild("MimicRules")) -- the Mimic path (Shapeshifter, 2026-11-21)
local SweepRules = require(Shared:WaitForChild("SweepRules")) -- held beams and breaths (2026-11-23, EL 886)
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local EnemyService = require(script.Parent.EnemyService)
local PerfMonitor = require(script.Parent.PerfMonitor)
local BuildingService = require(script.Parent.BuildingService)
local VehicleService = require(script.Parent.VehicleService)
local FlagService = require(script.Parent.FlagService)
local EconomyService = require(script.Parent.EconomyService)
local Analytics = require(script.Parent.Analytics)
local BlockService = require(script.Parent.BlockService) -- H1: block, breaker, interrupt
local ImpactService = require(script.Parent.ImpactService) -- 2026-11-19: throws and rams break walls
local GrowthRules = require(Shared:WaitForChild("GrowthRules")) -- 2026-12-25: what a hero's level looks like
local GuardMath = require(Shared:WaitForChild("GuardMath"))

local CombatService = {}
-- DeathService sets this: Dawnburst stands up every Downed ally within the radius
CombatService.reviveHook = nil :: ((any, Vector3, number) -> ())?

-- MinionService sets these (Mirror Double's copies, the Mimic path, nate 2026-11-22): the copies an attacker may hit
-- in PvP (its candidates, c.copy set), and a hit on one (returns what it took and whether that popped it)
CombatService.copyTargets = nil :: ((hero: any) -> { any })?
CombatService.copyHitHook = nil :: ((decoy: number, damage: number) -> (number, boolean))?
-- MinionService sets this: a cast with `minions` (Sprout Brood, Elderwood Rising) raises them where it lands
CombatService.summonHook = nil :: ((any, any, number, Vector3) -> ())?

-- TimeService sets this: Rewind takes the hero back along its own trail (true when it went; Time, 2026-11-21)
CombatService.rewindHook = nil :: ((any, any, any) -> boolean)?

-- PortalService sets this: Portal Gate opens its two portals (hero, eff, num, the hero's end, the aim's end, record;
-- Space, the rework 2026-11-21)
CombatService.portalHook = nil :: ((any, any, number, Vector3, Vector3, any) -> ())?

-- StealthService sets this: Vanishing Act (Trickster, the Rogue rework 2026-11-21) starts the Shadowcraft cloak for
-- the vanish's time (hero, seconds), its cooldown left alone
CombatService.cloakHook = nil :: ((any, number) -> ())?
-- DarkService sets these (the Dark path, 2026-11-21): is the hero in shade now (Umbra Walk's longer reach from a
-- shadow), and a darkness field (Pitch Veil, Nightfall) cast at a spot for its time
CombatService.shadeHook = nil :: ((any, Vector3) -> boolean)?
CombatService.darkHook = nil :: ((any, Vector3, number, number) -> ())?

-- The interactive fighting pass (2026-12-25, nate's overhaul doc 3D; BrawlService and its neighbours set these):
-- * brawlHit: a hero's direct hit landed on a robot that still stands (its limbs, a clash, the crowd)
-- * brawlPvp: a big hit landed on a flagged player (a clash)
-- * carHook: a heavy hit beside a car, by the hero's level: true when it saw to the car itself (a throw through a wall)
CombatService.brawlHit = nil :: ((any, any, { [string]: any }) -> ())?
CombatService.brawlPvp = nil :: ((any, any, { [string]: any }) -> ())?
CombatService.carHook = nil :: ((any, Vector3, Vector3) -> boolean)?
-- * structHook: a hero's blast strong enough to break walls went off (center, radius, wall damage): billboards
CombatService.structHook = nil :: ((any, Vector3, number, number) -> ())?

CombatService.Killed = Signal.new() -- (hero, enemy) a hero's hit finished a machine
CombatService.WeaponHits = Signal.new() -- (hero, weaponId, hits) a weapon move landed hits (Mastery)

local A = Config.Abilities
local C = Config.Combat
local DS = Config.Destruction
local CHEST = Vector3.new(0, 1.5, 0)

-- Result kinds on the wire (r.k)
local K = { CAST = 1, WINDUP = 2, TICK = 3, LAND = 4, ECHO = 5, END = 6, COMBO = 7, RIPOSTE = 8, CLASH = 9 }
-- Burn Bright's detonations are drawn as its END records (Energy, 2026-11-21; Fx.EnergyFx)
local OVER_NUM = A.list.BurnBright.num
CombatService.KIND = K

local losParams = RaycastParams.new()
losParams.FilterType = Enum.RaycastFilterType.Include

-- A Damaged building's real body stops blocking on the server (BuildingService), so each ray also stops on
-- its standing Structure pieces (BuildingService.ray): shots pass only its holes, and a bolt, dash or leap
-- still lands on what is left of it (audit 2026-11-18: they passed through and could never finish it off)
local function los(ox: number, oy: number, oz: number, tx: number, ty: number, tz: number): boolean
	local from = Vector3.new(ox, oy, oz)
	local dir = Vector3.new(tx, ty, tz) - from
	local len = dir.Magnitude
	local hit = Workspace:Raycast(from, dir, losParams)
	if hit and (hit.Position - from).Magnitude < len - 3 then
		return false
	end
	return len < 1e-3 or BuildingService.ray(from, dir / len, len) >= len - 3
end

local world: CastPlan.World = {
	los = los,
	rayDist = function(ox, oy, oz, dx, dy, dz, max)
		if max <= 0 then
			return 0
		end
		local from, dir = Vector3.new(ox, oy, oz), Vector3.new(dx, dy, dz)
		local hit = Workspace:Raycast(from, dir * max, losParams)
		local d = if hit then (hit.Position - from).Magnitude else max
		if dir.Magnitude > 0.5 then
			-- (polish pass 19) and on the seabed under the sea (Terrain, which losParams does not see)
			local u = dir.Unit
			d = math.min(d, DeepLayout.rayFloor(Config, ox, oy, oz, u.X, u.Y, u.Z, d))
		end
		return if dir.Magnitude > 0.5 then BuildingService.ray(from, dir.Unit, d) else d
	end,
	groundY = function(x, y, z)
		local from = Vector3.new(x, y + 2, z)
		local hit = Workspace:Raycast(from, Vector3.new(0, -600, 0), losParams)
		local d = if hit then from.Y - hit.Position.Y else 600
		local piece = BuildingService.ray(from, Vector3.new(0, -1, 0), d)
		if piece < d or hit then
			return from.Y - piece
		end
		-- (polish pass 19) under the water the ground is the seabed (Terrain, which these rays do not see): fields,
		-- leaps, throws, placed things, walls and minions cast under the sea came down at street height, above the
		-- surface and far from every sea robot
		return DeepLayout.seabed(Config, x, y, z) or 0
	end,
}

CombatService.groundY = world.groundY -- the ground under a point (MinionService walks its minions on it)

local pending: { any } = {}
local timers: { { at: number, fn: () -> () } } = {}
local fields: { any } = {}
local shareLinked: (hero: any, id: number, dealt: number) -> ()
local supportMult: (hero: any) -> number
-- Spectral Double (Soul, the rework 2026-11-21): copies a hit a beat later (set after applyHit)
local mirrorLater: (hero: any, eff: any, r: any, id: number, coeff: number, from: Vector3) -> ()
local combos = Awakening.comboBook()
local clashes = ClashRules.book()
local partsFolder: Folder

local PVP_BASE = HeroService.PVP_BASE
-- Weak Spot (Marksman, the Rogue rework 2026-11-21): robot id -> the hero whose hits on it crit (Shared.RogueRules)
local weakSpots: { [number]: RogueRules.Mark } = {}
-- Held beams and breaths (Searing Gaze, Rime Breath; 2026-11-23, Everything Left 886; Shared.SweepRules): robots set
-- alight by a beam, robots frozen solid by a breath (a hard hit shatters them), the ice patches and frozen water
-- sheets alive now, and the server's own cap on what beams may break a second
local SW = Config.Combat.sweep
local burns: { [number]: { hero: any, eff: any, num: number, untilT: number, nextAt: number } } = {}
local frozen: { [number]: { untilT: number, shatter: number, hero: any, num: number } } = {}
local icePatches: { { x: number, y: number, z: number, hero: any, untilT: number, size: number } } = {}
local waterSheets: { { x: number, z: number, hero: any, untilT: number, region: Region3? } } = {}
local sweepBucket = SweepRules.newBucket(0, SW.struct.serverPerSecond)
local SWEEP_END = -5 -- r.x on a held beam's or breath's END record: it stopped (released, done or cut off)
local OVERHEAT_MARK = -6 -- ... the eyes overheated (the caster's device locks the power and shows the meter)
local FREEZE_MARK = -7 -- r.x on an END record: robot r.fz froze solid for r.dur s (devices draw the ice shell)
local SHATTER_MARK = -8 -- r.x on an END record: robot r.fz's ice shattered at r.c (shards, iceShatter)
-- (polish pass 3, 2026-11-23) r.x on a channel's END record: it stopped early (the key again, a stun, a lift, Downed, a
-- block, a new cast, its targets gone), so every device stops drawing the held beam or the flurry then, not at its
-- full time
local CHANNEL_END = -9
CombatService.CHANNEL_END = CHANNEL_END

-- What this hero's abilities can hit: robots and targets, plus flagged heroes when it may fight them
local function cands(hero: any): { any }
	local list = EnemyService.candidates()
	-- the prologue's solo rule (nate's playtest 2026-11-18): a hero in its own story scene aims only at its own
	-- story's robots, and nobody else's casts land on them
	local key = EnemyService.soloKey(hero)
	for i = #list, 1, -1 do
		if list[i].solo ~= key then
			list[i] = list[#list]
			list[#list] = nil
		end
	end
	for _, c in FlagService.targetsFor(hero) do
		table.insert(list, c)
	end
	-- Mirror Double's copies of the heroes it may hit (MinionService, Shared.MirrorCopy; nate 2026-11-22): glass
	-- stand-ins an enemy player can pop (their ids are their decoys', below zero; c.copy is the minion)
	if CombatService.copyTargets then
		for _, c in CombatService.copyTargets(hero) do
			table.insert(list, c)
		end
	end
	return list
end

-- A candidate for one combat id (channels and ripostes keep ids, not positions)
local function candOf(id: number): any?
	if id > PVP_BASE then
		local h = HeroService.bySlot(id)
		local pos = h and h.alive and HeroService.position(h)
		return pos
			and {
				id = id,
				x = pos.X,
				y = pos.Y,
				z = pos.Z,
				r = ShiftRules.bodyRadius(2.5, h.formScale),
				hero = h,
			}
	end
	local e = EnemyService.get(id)
	if e and e.alive then
		return { id = id, x = e.x, y = e.y, z = e.z, r = 2 }
	end
	local t = EnemyService.target(id)
	return t and { id = id, x = t.x, y = t.y, z = t.z, r = t.r }
end

local function after(delay: number, fn: () -> ())
	table.insert(timers, { at = os.clock() + delay, fn = fn })
end
CombatService.after = after

-- The slot of an ability in what the hero holds now: the power's loadout, or the weapon's moves (key 2)
local function slotOf(hero: any, id: string): string?
	local kit = WeaponRules.kit(Config, hero.loadout, hero.held, hero.weapon, hero.weaponMastery)
	return WeaponRules.slotIn(kit, id)
end

-- Damage for one hit: Power x coeff x class x crit, then passives and Awakening
-- eff: the ability (its power set gets the Epic 2-piece bonus). Crits come from Precision (gear),
-- Lucky Strike (every 8th hit), the Elemental's Attunement and the Rogue's Opening.
local function rollDamage(
	hero: any,
	coeff: number,
	eff: any?,
	pvp: boolean?,
	targetId: number?
): (number, boolean)
	local crit = false
	local precision = if pvp then hero.stats.Precision * Config.Pvp.minorScale else hero.stats.Precision
	local chance = Formulas.critChance(Config, precision)
	if chance > 0 and math.random() < chance then
		crit = true
	end
	if (hero.critHits or 0) > 0 and os.clock() < (hero.critUntil or 0) then
		-- Deadeye Mark: the next few hits are critical
		hero.critHits -= 1
		crit = true
	end
	local weak = if not pvp and targetId
		then RogueRules.weakMult(weakSpots[targetId], hero.id, os.clock())
		else nil
	if weak then
		-- Weak Spot (Marksman): every hit on the robot this hero marked is critical, weakBonus harder on top
		crit = true
	end
	if hero.perks.LuckyStrike and not pvp then -- off in PvP (the Legendary perk table)
		hero.luckyCount += 1
		if hero.luckyCount % Config.Gear.perks.LuckyStrike.every == 0 then
			crit = true
		end
	end
	-- Shrink (Size path, 2026-11-21): every hit from the tiny form is a critical hit, tinyBonus harder on top
	local tiny, tinyMult = ShiftRules.tinyHit(hero.tinyCrit, HeroService.inForm(hero, "tiny"))
	crit = crit or tiny
	local dmg = Formulas.damage(Config, HeroService.power(hero), coeff, hero.classId, crit, 0) * tinyMult
	dmg *= weak or 1
	-- powers hit hardest (nate 2026-11-23: "The weapon damage isn't horrible but my powers do barely any damage",
	-- "I want to FEEL like a superhero"): a power's hits on robots x Combat.powerDamage by slot (weapons and PvP
	-- keep their own numbers)
	if eff and not pvp and eff.set ~= "Weapon" then
		dmg *= C.powerDamage and C.powerDamage[eff.slot or "skill"] or 1
	end
	-- (nate 2026-11-24) a skill borrowed from another archetype hits at Abilities.crossDamage (robots and PvP alike);
	-- only one the hero learned (a Mimic copy or a guise's move is not a borrow)
	if eff and eff.id and (hero.ranks and (hero.ranks[eff.id] or 0) > 0) then
		dmg *= AbilityRules.crossMult(Config, eff, hero.startSet)
	end
	local passive = Config.Classes[hero.classId].passive
	dmg *= (ShiftRules.adapt(passive, os.clock(), hero.adaptUntil)) -- the Shapeshifter just changed form
	if passive.id == "Attunement" then
		-- Elemental: every 5th hit deals +30%
		hero.hitCount += 1
		if hero.hitCount % passive.everyNth == 0 then
			dmg *= 1 + passive.bonus
			crit = true -- drawn as a crit so the pop reads
		end
	elseif passive.id == "Opening" and not crit and not pvp and targetId then
		-- Rogue: a robot that is not fighting this hero (or a hit from stealth) takes a critical hit
		local e = EnemyService.get(targetId)
		-- (stealth, 2026-11-21: sneaking or cloaked and not yet loud counts as from stealth, StealthService)
		local hidden = Status.has(hero.status, "hidden", os.clock()) or hero.quiet == true
		if e and (e.target ~= hero.id or hidden) then
			dmg *= 1 + Config.Stats.precision.critBonus
			crit = true
		end
	end
	if eff and eff.set and hero.setDamage[eff.set] then
		-- Epic set, 2 pieces (half in PvP)
		dmg *= 1 + hero.setDamage[eff.set] * (if pvp then Config.Pvp.setMult else 1)
	end
	dmg *= Awakening.damageMult(Config, hero.meter, os.clock(), pvp) -- PvP: Abilities.awakening.pvpDamage
	if hero.perks.Rage and hero.rage then
		-- Rage (2026-11-21, Shared.RageRules): up to +25% from the hits taken, half in PvP (PvpRules.perk)
		local value = RageRules.step(Config, hero.rage, os.clock(), hero.lastCast)
		dmg *= RageRules.mult(Config, value, if pvp then PvpRules.perk(Config, "Rage") else 1)
	end
	return dmg, crit
end

-- The body's scale (Grow's giant, Shrink's tiny form: Model.ScaleTo), 1 for bots
local function bodyScale(hero: any): number
	local char = hero.player and hero.player.Character
	if not char then
		return 1
	end
	local ok, s = pcall(function()
		return char:GetScale()
	end)
	return if ok and type(s) == "number" then s else 1
end

-- Where a cast starts from the (rewound) root: the chest, or the eyes for a beam power when the hero picked eye
-- beams (2026-11-21, Shared.EyeBeams; a look only: the same row, range and damage, aimed from the head)
local function castOrigin(hero: any, row: any, root: Vector3, dir: Vector3): Vector3
	if not EyeBeams.uses(Config, hero.beamFrom, row) then
		return root + CHEST
	end
	local x, y, z = EyeBeams.origin(Config, true, root.X, root.Y, root.Z, dir.X, dir.Z, bodyScale(hero))
	return Vector3.new(x, y, z)
end

-- Each pending result's caster key (EnemyService.soloKey; not sent): a private run's casts and numbers go only to
-- its own party's devices, and the open world's never reach them (missions lane, 2026-11-20)
local resultKey: { [any]: number } = {}

local function record(hero: any, num: number, seq: number, kind: number, origin: Vector3, dir: Vector3): any
	local r = { a = hero.id, n = num, s = seq, k = kind, o = origin, d = dir, h = {} }
	table.insert(pending, r)
	local key = EnemyService.soloKey(hero)
	if key then
		resultKey[r] = key
	end
	return r
end

local function flatDir(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
end

-- (polish pass 3, 2026-11-23) end the hero's channel (Freeze Beam, Night Siphon, Thousand Cuts, Hundred Fists, Maul)
-- and tell every device (CHANNEL_END), so the beam or the flurry stops where the hits stop
local function endChannel(hero: any)
	local ch = hero.channel
	if not ch then
		return
	end
	hero.channel = nil
	local pos = HeroService.position(hero)
	local r =
		record(hero, ch.num, ch.seq, K.END, if pos then pos + CHEST else Vector3.zero, Vector3.new(0, 0, -1))
	r.x = CHANNEL_END
end
CombatService.endChannel = endChannel

local function ccMult(hero: any): number
	local class = Config.Classes[hero.classId]
	return 1 + (class.ccBonus or 0)
end

-- Crowd control on a player hit in PvP. Stuns and roots have diminishing returns (Status, pvp); Resolve
-- shortens it at its PvP quarter. Moves (knockback, pull, knockup) go to the target's own client as an
-- impulse, and MoveGuard allows the distance.
local KNOCK_KINDS = { knockback = true, pull = true, knockup = true }
local function pvpStatus(
	hero: any,
	eff: any,
	kind: string,
	dur: number,
	target: any,
	at: Vector3,
	from: Vector3,
	knockDir: Vector3?
)
	local K8 = Config.Pvp.knock
	-- Reality (2026-11-21): a toy is only a slow on a player, and Flip Panel's float too (its pvpKind)
	kind = RealityRules.pvpKind(eff, kind)
	local resist = 1 - Formulas.ccMultiplier(Config, target.stats.Resolve * Config.Pvp.minorScale)
	if eff.pvpCC then
		dur = math.min(dur, eff.pvpCC) -- Frozen Moment, Zero Hour: a player is never held longer (Time, 2026-11-21)
	end
	if KNOCK_KINDS[kind] then
		local move: Vector3
		local time = 0.35
		if kind == "knockback" then
			move = (knockDir or flatDir(at - from)) * math.min(eff.knock or 8, K8.maxDistance)
		elseif kind == "pull" then
			local d = from - at
			local len = math.clamp(d.Magnitude - 4, 0, K8.maxDistance)
			move = if d.Magnitude > 0.1 then d.Unit * len else Vector3.zero
			time = math.max(0.3, dur)
		else
			move = Vector3.new(0, K8.upSpeed * 0.3, 0)
			-- (polish pass 24) a knockup the hero's control count turns away (Config.Pvp.dr families) does not lift it
			if HeroService.cc(target, "knockup", math.min(dur, 1), nil, resist, true) <= 0 then
				move = Vector3.zero
			end
		end
		if target.player and move.Magnitude > 0.5 then
			if kind == "knockback" then
				-- thrown back: through a building in the way when it is fast enough (ImpactService, 2026-11-19)
				ImpactService.knockHero(target, Vector3.new(move.X, 0, move.Z), time, math.max(2, move.Y))
			else
				MoveGuard.grant(target, move.Magnitude + 10)
				Net.fire("HeroKnock", target.player, { x = move.X, y = move.Y, z = move.Z, time = time })
			end
		end
	elseif kind == "slow" or kind == "fear" then
		-- fear (Dread Pulse, Dark 2026-11-21) only slows a player: nobody's hero runs off on its own
		HeroService.cc(target, "slow", dur * ccMult(hero), eff.pvpSlow or eff.slow or 0.6, resist, true)
	elseif kind == "stun" or kind == "root" or kind == "float" then
		HeroService.cc(target, kind, dur * ccMult(hero), nil, resist, true)
	end
	-- taunt and blind have no meaning on a player
end

-- One status on one enemy from an ability (`from` is where it came from: the hero or a field's centre)
local function applyStatus(
	hero: any,
	eff: any,
	kind: string,
	dur: number,
	id: number,
	at: Vector3,
	from: Vector3,
	knockDir: Vector3?
)
	if id > PVP_BASE then
		local target = HeroService.bySlot(id)
		if target and FlagService.canHit(hero, target) then
			pvpStatus(hero, eff, kind, dur, target, at, from, knockDir)
		end
		return
	end
	if kind == "knockback" then
		local dir = knockDir or flatDir(at - from)
		local wall = EnemyService.knock(id, dir, eff.knock or 8)
		EnemyService.applyStatus(id, "stun", 0.25) -- a moment of stagger so it does not shoot mid-flight
		if wall then
			ImpactService.robotWall(hero, id, dir, eff.knock or 8) -- the wall it hit breaks (2026-11-19)
		end
		if wall and eff.stunOnWall then
			EnemyService.applyStatus(id, "stun", eff.stunOnWall * ccMult(hero))
		end
	elseif kind == "pull" then
		local d = (at - from).Magnitude
		local time = math.max(0.35, dur)
		EnemyService.applyStatus(id, "pull", time, {
			x = from.X,
			y = from.Y,
			z = from.Z,
			speed = math.max(Config.Abilities.status.pullSpeed, d / 0.4),
			src = hero.id,
		})
	elseif kind == "slow" then
		EnemyService.applyStatus(id, "slow", dur * ccMult(hero), { value = eff.slow or 0.6, src = hero.id })
	elseif kind == "taunt" then
		EnemyService.applyStatus(id, "taunt", dur, { src = hero.id })
	elseif kind == "fear" then
		-- Dread Pulse (Dark, 2026-11-21): it runs from where the dread came from and holds its fire (EnemySim)
		EnemyService.applyStatus(
			id,
			"fear",
			dur * ccMult(hero),
			{ x = from.X, y = from.Y, z = from.Z, src = hero.id }
		)
	elseif kind == "float" and eff.pocketLift then
		-- Pocket Dimension (Space): swallowed into a pocket high over the street (pocketLift float heights); no
		-- Mystic bonus, so the drop lands as the end hit does
		EnemyService.applyStatus(id, "float", dur, { src = hero.id, value = eff.pocketLift })
	else
		EnemyService.applyStatus(id, kind, dur * ccMult(hero), { src = hero.id })
	end
end

-- Structure damage where an ability lands (spec: Destruction "Ability field structDmg"). kind 1: a slam or
-- landing (crater), 2: a blast (cracks).
-- An ability's structure damage: its own structDmg, else a default by slot for anything that deals damage
-- (BuildingState.abilityStruct); which casts hit where they land: BuildingState.castStruct
local function structOf(eff: any): number
	return BuildingState.abilityStruct(DS, eff)
end

-- Where a move meets a wall (list-combat 2026-11-20, nate: "weapons/powers aren't really causing any sort of
-- destruction"): a slash, cone or missed shot used to blast at its full reach, which for a hero at a wall is
-- inside the building, past the wall pieces (only floors and pillars were in range, often nothing). The blast now
-- lands on the first wall along the move (a little short of reach slack past it), just in front of the face.
local function wallPoint(origin: Vector3, at: Vector3): Vector3
	local x, y, z = BuildingState.wallPoint(DS, origin.X, origin.Y, origin.Z, at.X, at.Y, at.Z, world.rayDist)
	return Vector3.new(x, y, z)
end
CombatService.wallPoint = wallPoint

-- Where a move's line first meets the ground (2026-11-23, nate: "having difficulty destroying terrain. Abilities and
-- powers dont really seem to do it"): the wall ray only knew the city's parts, so a shot or slash aimed down at a
-- lawn, a hill or the seabed (Terrain) went on to its full reach, under the ground or far past it, and dug nothing.
-- The line now stops on the ground parts and Terrain too (a little past its reach), and the blast lands there.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = false
-- (polish pass 19) the same, through the water: a line (Searing Gaze's beam, a shot or slash's blast point) cast from
-- over the sea at a robot or the seabed under it stopped on the water's top and hit or dug nothing there (the frost
-- breath keeps groundParams: it freezes the water it meets)
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Include
landParams.IgnoreWater = true
local function landPoint(origin: Vector3, at: Vector3): Vector3
	local d = at - origin
	local len = d.Magnitude
	if len < 0.5 then
		return at
	end
	local hit = Workspace:Raycast(origin, d / len * (len + (DS.ground.landReach or 8)), landParams)
	return if hit then hit.Position else at
end

-- hero: whose move (its private mission run's ground marks only its party sees: PhaseRules, 2026-11-21)
local function structural(eff: any, center: Vector3, radius: number, kind: number, hero: any?)
	local dmg = structOf(eff)
	if hero and hero.formStruct and os.clock() < (hero.formUntil or 0) then
		dmg = math.floor(dmg * hero.formStruct) -- a Grow giant's hits break more (2026-11-21)
	end
	if not eff.structDmg and eff.slot == "basic" then
		radius = math.min(radius, DS.basicStructRadius)
	elseif eff.slot == "super" then
		radius *= DS.superRadiusMult or 1 -- supers do crazy destruction (nate 2026-11-21)
	end
	if dmg > 0 then
		-- a basic hit only scorches or dents the ground; skills, supers and slams dig real holes (2026-11-21)
		local light = eff.slot == "basic" and not eff.structDmg
		BuildingService.hit(center, radius, dmg, kind, hero and hero.phase, light)
		if dmg >= DS.structure.chunkCost then
			VehicleService.hit(center, radius)
		end
		if hero and CombatService.structHook then
			CombatService.structHook(hero, center, radius, dmg) -- (2026-12-25) SignService: a billboard's posts
		end
	end
end

-- (polish pass 11, 2026-11-24, nate: "abilities and powers don't really seem to do it") a damaging field's or
-- channel's ticks broke nothing between its cast and its end (only Siege Mode's and the Orb Scepter's had their own):
-- a Blade Storm whirled against a wall for 4 s or a held beam on a robot by a wall left both standing. Every
-- `every`th tick now breaks a `share` of the move's structure damage (BuildingState.tickStruct) at the tick's spot
-- within `radius` x its reach: small hits that add up per building (chips) and scorch the ground.
local TS = DS.tickStruct
local function tickBreak(hero: any, eff: any, holder: any, at: Vector3, radius: number)
	if not TS then
		return
	end
	holder.breakTicks = (holder.breakTicks or 0) + 1
	if holder.breakTicks % TS.every ~= 0 then
		return
	end
	local dmg = BuildingState.tickStruct(DS, eff)
	if dmg > 0 then
		-- (a super's ticks break as a skill's: its cast and end blasts carry its x3)
		local slot = if eff.slot == "super" then "skill" else eff.slot
		structural({ structDmg = dmg, slot = slot }, at, math.max(4, radius * TS.radius), 2, hero)
	end
end

-- One hit on a flagged hero: both flags are read again now, then compressed damage and PvP crowd control
-- Night Siphon (Dark, 2026-11-21): a share of what the hit dealt heals the caster (Shared.DarkRules.drainHeal: capped
-- a hit, smaller off a player)
local function drainFrom(hero: any, eff: any, dealt: number, pvp: boolean)
	if not hero.alive then
		return
	end
	local heal =
		DarkRules.drainHeal(dealt, eff.drain, eff.pvpDrain, eff.drainCap, hero.health, hero.maxHealth, pvp)
	if heal > 0 then
		HeroService.heal(hero, heal, true) -- (polish pass 24) off the hit's dealt damage: already in PvP terms
		HeroService.sendStatus(hero)
	end
end

-- (polish pass 41) a hit that fills the Awakening meter: a real foe, a robot (EnemySim), a world or mission boss's
-- body, weak point or objective (`fight`), a site's object (`objective`: the tram, a relay) or a flagged player; never a
-- training dummy (HQ, Hall, Studio), the HQ boss sim or a Mirror Double copy, which never fall or fight back. Such a hit
-- opens the hero's fight window (hero.meterAt); the meter's hits and kills count only inside it (fightMeter)
local function fightCand(cand: any): boolean
	if cand.copy then
		return false
	end
	if cand.hero then
		return true
	end
	if cand.id <= 0 then
		return false
	end
	local t = EnemyService.target(cand.id) :: any
	return t == nil or t.fight == true or t.objective == true
end
CombatService.fightCand = fightCand

-- (polish pass 41) the meter for a hit or kill, only in a real fight (Awakening.fighting on hero.meterAt)
local function fightMeter(hero: any, kind: string, count: number)
	if count > 0 and Awakening.fighting(Config, hero.meterAt, os.clock()) then
		HeroService.gainMeter(hero, kind, count)
	end
end

local function pvpHit(
	hero: any,
	eff: any,
	r: any,
	cand: any,
	coeff: number,
	primary: boolean,
	from: Vector3,
	knockDir: Vector3?,
	noStatus: boolean?
): boolean
	local target = cand.hero
	if eff.perk or not FlagService.canHit(hero, target) then
		return false -- perk bursts (Quakeheel, Echo Trail) are off in PvP
	end
	local dmg, crit = 0, false
	if coeff > 0 then
		dmg, crit = rollDamage(hero, coeff, eff, true)
		if eff.awakenedSuper then
			dmg *= Awakening.pvpSuper(Config) -- (polish pass 41) Awakening's super boost at PvP's half, as its damage
		end
		dmg = FlagService.damage(hero, target, dmg, eff.slot == "super" or eff.combo == true, eff)
	end
	FlagService.notePvp(hero, target)
	hero.meterAt = os.clock() -- (polish pass 41) a flagged player is a real fight (fightCand)
	-- H1: the target's block (on the compressed damage), then any interrupt of its wind-up or charge
	local guardInfo = {
		damage = dmg,
		coeff = coeff,
		charged = eff.chargedBig,
		grab = eff.grab,
		breaker = eff.breaker,
		status = eff.status,
		status2 = eff.status2,
		from = from,
		attacker = hero,
	}
	local guard = BlockService.resolveHero(target, guardInfo)
	dmg *= guard.mult
	if guard.noKnock then
		noStatus = true
	elseif guard.outcome == "hit" then
		BlockService.interruptHero(target, guardInfo)
	end
	local gflag = if guard.outcome == "shatter" then 2 elseif guard.outcome ~= "hit" then 1 else 0
	local dealt = if dmg > 0
		then HeroService.damage(
			target,
			dmg,
			-- shape, set and weapon: what an Echo Shot copies off the hit (its kind and path colour only, Mimic)
			{ pvp = hero, at = from, guarded = true, shape = eff.shape, set = eff.set, weapon = eff.weapon }
		)
		else 0
	if eff.drain then
		drainFrom(hero, eff, dealt, true) -- Night Siphon off a player: its smaller pvpDrain (Dark)
	end
	local killed = not target.alive
	-- (polish pass 24) a PvP hit the target fully avoided (a flip's dodge, a parry, the tiny form's evade, a block or
	-- shield that took it all) carries no knockback or crowd control, as robots' hits (EnemyService.hitLands); a pure
	-- control move (no damage) misses a hero mid-flip. A stun used to land through a perfect dodge.
	if not killed and ((dmg > 0 and dealt <= 0) or (dmg <= 0 and (target.dodgeUntil or 0) > os.clock())) then
		noStatus = true
	end
	local pos = HeroService.position(target) or Vector3.new(cand.x, cand.y, cand.z)
	table.insert(r.h, {
		cand.id,
		math.floor(dealt + 0.5),
		if crit then 1 else 0,
		if killed then 1 else 0,
		pos.X,
		pos.Y,
		pos.Z,
		gflag,
	})
	if killed then
		if hero.perks.CoolingKill and hero.loadout.super then
			-- Cooling Kill works at half in PvP
			local sup = hero.loadout.super
			local left = Cooldowns.left(hero.cooldowns, sup, os.clock())
			if left > 0 then
				local cut = (hero.cooldowns.length[sup] or left) * Config.Gear.perks.CoolingKill.refund * 0.5
				Cooldowns.reduce(hero.cooldowns, sup, cut)
				if hero.player then
					Net.fire("CooldownCut", hero.player, A.list[sup].num, cut)
				end
			end
		end
		return true
	end
	if noStatus then
		return false
	end
	if CombatService.brawlPvp and primary and r.k ~= K.TICK then
		CombatService.brawlPvp(
			hero,
			target,
			{ kind = KnockRules.kind(C.knock, eff), coeff = coeff, from = from }
		)
	end
	-- knockback by move in PvP (Config.Combat.knock.pvpKinds): only the big kinds throw a player, compressed by
	-- Config.Pvp.knock.scale and capped at its maxDistance; a row's own knockback status keeps its own rule
	if
		primary
		and r.k ~= K.TICK
		and eff.status ~= "knockback"
		and eff.status2 ~= "knockback"
		and target.player
	then
		local plan = KnockRules.plan(C.knock, KnockRules.kind(C.knock, eff), {
			charge = eff.chargedBig or eff.chargeLevel,
			crit = crit,
		})
		local d = KnockRules.pvp(C.knock, Config.Pvp, plan.kind, plan.dist)
		if d > 0.5 then
			local dir = knockDir or flatDir(pos - from)
			ImpactService.knockHero(
				target,
				dir * d,
				math.max(0.3, d / math.max(plan.speed, 30)),
				plan.lift * 0.5
			)
		end
	end
	if eff.status and (primary or not eff.firstOnly) then
		pvpStatus(hero, eff, eff.status, eff.statusDur or 1, target, pos, from, knockDir)
	end
	if eff.status2 then
		pvpStatus(hero, eff, eff.status2, eff.status2Dur or 1, target, pos, from, knockDir)
	end
	return false
end

-- Apply one hit. Returns true when it killed.
-- Soul Chains (Soul): robots chained together share a part of every hit any of them takes
local links: { [number]: { ids: { number }, untilT: number, share: number, hero: any } } = {}
local sharing = false
shareLinked = function(hero: any, id: number, dealt: number)
	local g = links[id]
	if sharing or not g or dealt <= 0 or dealt == math.huge then
		return
	end
	if os.clock() > g.untilT then
		links[id] = nil
		return
	end
	sharing = true
	for _, other in g.ids do
		if other ~= id and EnemyService.alive(other) then
			EnemyService.damage(other, dealt * g.share, hero.id, nil)
		end
	end
	sharing = false
end

-- Time (2026-11-21): a frozen robot's banked hits (Frozen Moment, Zero Hour: Shared.TimeRules) and rusted robots
-- (Rust of Ages: they take `value` more damage until `untilT`). Robots only, never players.
local banks: { [number]: TimeRules.Bank } = {}
local rusted: { [number]: { untilT: number, value: number } } = {}
-- Sound (2026-11-21): the robots an Echo Pulse found take more damage for a while (Shared.SoundRules), robots only
local exposed: { [number]: SoundRules.Mark } = {}
-- Magnetism (2026-11-21): the robots Plate Ripper stripped take more damage for a while (Shared.MagnetRules), robots only
local stripped: { [number]: MagnetRules.Mark } = {}

local function applyHit(
	hero: any,
	eff: any,
	r: any,
	cand: any,
	coeff: number,
	primary: boolean,
	from: Vector3,
	knockDir: Vector3?,
	noStatus: boolean?
): boolean
	if coeff <= 0 and not eff.status then
		return false
	end
	if cand.hero then
		return pvpHit(hero, eff, r, cand, coeff, primary, from, knockDir, noStatus)
	end
	if cand.copy then
		-- a Mirror Double copy of a hero this one may hit: PvP damage on glass, no statuses (MinionService pops it)
		if coeff <= 0 or not CombatService.copyHitHook or not FlagService.canHit(hero, cand.owner) then
			return false
		end
		local raw, hit = rollDamage(hero, coeff, eff, true)
		if eff.awakenedSuper then
			raw *= Awakening.pvpSuper(Config) -- (polish pass 41) as on the player it copies
		end
		raw = FlagService.damage(hero, cand.owner, raw, eff.slot == "super", eff)
		local dealt, popped = CombatService.copyHitHook(cand.id, raw)
		table.insert(r.h, {
			cand.id,
			math.floor(dealt + 0.5),
			if hit then 1 else 0,
			if popped then 1 else 0,
			cand.x,
			cand.y,
			cand.z,
			0,
		})
		return dealt > 0
	end
	local dmg, crit = 0, false
	if coeff > 0 then
		dmg, crit = rollDamage(hero, coeff, eff, false, cand.id)
	end
	-- H1: a robot's timed block (or the Sentinel's guard) against breakers, and interrupts on its wind-up
	local gmult, gflag, gblocked = BlockService.robotHit(hero, cand.id, {
		coeff = coeff,
		charged = eff.chargedBig,
		grab = eff.grab,
		breaker = eff.breaker,
		status = eff.status,
		status2 = eff.status2,
		from = from,
	})
	dmg *= gmult * BlockService.robotMult(hero, cand.id, from) -- H5: the nemesis's plates, cloak, weak point
	local rust = rusted[cand.id]
	if rust and os.clock() < rust.untilT then
		dmg *= 1 + rust.value -- Rust of Ages: the aged armour gives
	end
	dmg *= SoundRules.exposeMult(exposed, cand.id, os.clock()) -- Echo Pulse: found robots take more
	local ice = frozen[cand.id]
	if ice and SweepRules.shatters(ice.untilT, os.clock(), coeff, SW.chill.shatterMin, r.k == K.TICK) then
		-- Rime Breath (2026-11-23): a hard hit on a robot frozen solid shatters its ice for a bonus share of the hit
		dmg += SweepRules.shatterBonus(dmg, ice.shatter)
		frozen[cand.id] = nil
		local at = Vector3.new(cand.x, cand.y, cand.z)
		local sr = record(hero, ice.num, 0, K.END, at, Vector3.new(0, 1, 0)) -- the hitter's (its camera punch)
		sr.c, sr.r, sr.x, sr.fz = at, 4, SHATTER_MARK, cand.id
	end
	-- Magnetism: a stripped robot's endoskeleton takes more, and metal moves bite harder on machines (never players:
	-- pvpHit above takes the plain hit)
	dmg *= MagnetRules.stripMult(stripped, cand.id, os.clock()) * MagnetRules.metalMult(eff, true)
	if gblocked then
		noStatus = true -- a blocked hit pushes nothing
	end
	-- (WP6: a timed block stands in for a guard's own front check, so a braced Warden is not also flanked)
	local killed, e, dealt, flag = EnemyService.damage(cand.id, dmg, hero.id, if gblocked then nil else from)
	if not e then
		return false
	end
	if fightCand(cand) then
		hero.meterAt = os.clock() -- (polish pass 41) the meter's fight window (a dummy's hits open none)
	end
	if gflag and flag == 0 then
		flag = gflag
	end
	shareLinked(hero, cand.id, dealt or 0)
	if eff.drain then
		drainFrom(hero, eff, dealt or 0, false) -- Night Siphon drinks the robot's power (Dark)
	end
	TimeRules.bankHit(banks, cand.id, dealt or 0, os.clock()) -- a frozen robot stores the hit (Time)
	if primary and coeff > 0 then
		-- Spectral Double (Soul): while it stands, the double lands a copy of every direct hit a beat later
		local mirror = Status.get(hero.status, "mirror", os.clock())
		local share =
			SoulRules.mirrorShare(mirror and mirror.value, r.k == K.TICK, eff.mirrored == true, false)
		if share > 0 then
			mirrorLater(hero, eff, r, cand.id, coeff * share, from)
		end
	end
	table.insert(r.h, {
		cand.id,
		math.floor(dealt + 0.5),
		if crit then 1 else 0,
		if killed then 1 else 0,
		e.x,
		e.y,
		e.z,
		flag,
	})
	local heavy = coeff >= C.heavyCoeff
	if heavy and primary then
		-- Collision freeze (spec: Clash moments): another hero's heavy hit lands here at the same moment
		local other = ClashRules.note(
			C.clash,
			clashes,
			{ hero = hero.id, x = e.x, y = e.y, z = e.z, t = os.clock(), phase = hero.phase }
		)
		if other then
			local mid = (Vector3.new(e.x, e.y, e.z) + Vector3.new(other.x, other.y, other.z)) / 2
			local c = record(hero, r.n, r.s, K.CLASH, mid, Vector3.new(0, 1, 0))
			c.c, c.r, c.p = mid, C.clash.radius, other.hero
		end
	end
	if heavy then
		-- Vehicle flip (spec: Clash moments): any heavy hit flips cars and trams next to the target
		-- (2026-12-25: a new hero's blow only rocks and dents it, a veteran's sends it through a building; GrowthRules.car)
		local at = Vector3.new(e.x, e.y, e.z)
		if not (CombatService.carHook and CombatService.carHook(hero, at, from)) then
			VehicleService.hit(at, DS.vehicles.hitRadius, GrowthRules.car(Config.Brawl.growth, hero.level))
		end
	end
	if killed then
		fightMeter(hero, "kill", 1)
		CombatService.Killed:Fire(hero, e)
		if hero.perks.CoolingKill then
			-- Cooling Kill: a kill refunds 20% of the super's cooldown
			local sup = hero.loadout.super
			if sup then
				local left = Cooldowns.left(hero.cooldowns, sup, os.clock())
				if left > 0 then
					local full = hero.cooldowns.length[sup] or left
					local cut = full * Config.Gear.perks.CoolingKill.refund
					Cooldowns.reduce(hero.cooldowns, sup, cut)
					if hero.player then
						Net.fire("CooldownCut", hero.player, A.list[sup].num, cut)
					end
				end
			end
		end
		return true
	end
	if noStatus then
		return false
	end
	local at = Vector3.new(e.x, e.y, e.z)
	-- Knockback by move (nate's playtest 2026-11-19; Config.Combat.knock, Shared.KnockRules): every damaging
	-- move throws the robot by its kind (jabs shove, strikes knock, heavies, charged hits and supers launch it
	-- along an arc and through the buildings it meets). Not on ticks (channels and fields). A row's own knockback
	-- status rides in the same throw (its distance when bigger). Mini-bosses barely move; world bosses not at all.
	local launched = false
	if primary and r.k ~= K.TICK then
		local own = if eff.status == "knockback" or eff.status2 == "knockback" then eff.knock or 8 else nil
		local plan = KnockRules.plan(C.knock, KnockRules.kind(C.knock, eff), {
			charge = eff.chargedBig or eff.chargeLevel,
			last = eff.hits ~= nil and r.m == #eff.hits,
			crit = crit,
			miniBoss = e.cfg ~= nil and e.cfg.miniBoss == true,
			knock = own,
			weight = EnemySim.knockWeight(Config, e.cfg), -- (polish pass 27) heavy robots fly short
		})
		-- (2026-12-25, nate's overhaul doc 3H: visible growth) a hero's throws carry further as it levels
		local grow = GrowthRules.mult(Config.Brawl.growth, "knock", hero.level)
		plan.dist *= grow
		local airborne = EnemyService.launching(cand.id)
		if airborne and hero.airCombo and not C.feel.slams[plan.kind] then
			-- an air combo (Shared.AirCombo): the hero is up there with it, each hit keeps it up with less lift, then spikes it
			EnemyService.juggle(cand.id, knockDir or flatDir(at - from), hero.id, true)
			launched = true
		elseif airborne and not C.feel.launchKinds[plan.kind] then
			-- a juggle (EL 839, Shared.HitFeel): a jab or a strike on a robot already thrown pops it up again from
			-- where it is (past the cap it spikes it down instead)
			EnemyService.juggle(cand.id, knockDir or flatDir(at - from), hero.id)
			launched = true
		elseif plan.dist > 0 then
			local dir = knockDir or flatDir(at - from)
			launched = EnemyService.launch(
				cand.id,
				dir,
				plan.dist,
				plan.lift,
				plan.speed,
				hero.id,
				GrowthRules.buildings(Config.Brawl.growth, hero.level, plan.kind == "super")
			)
			if launched and plan.speed > 0 then
				EnemyService.applyStatus(cand.id, "stun", 0.25) -- a moment of stagger so it does not shoot mid-flight
			end
		end
	end
	if CombatService.brawlHit and primary and r.k ~= K.TICK and coeff > 0 then
		CombatService.brawlHit(hero, e, {
			id = cand.id,
			kind = KnockRules.kind(C.knock, eff),
			dealt = dealt or 0,
			last = eff.hits ~= nil and r.m == #eff.hits,
			heavy = heavy,
			coeff = coeff,
			from = from,
			launched = launched,
			blocked = gblocked,
			object = eff.thrownObject == true,
		})
	end
	if heavy and primary and not launched then
		-- Knockback arc (spec: Clash moments): a heavy hit near a wall throws the robot through it
		local through = BuildingService.clash(hero, at, from)
		if through then
			EnemyService.knock(cand.id, through, DS.clash.knock)
		end
	end
	-- (a knockback status already rode in the launch above)
	if eff.status and (primary or not eff.firstOnly) and not (launched and eff.status == "knockback") then
		applyStatus(hero, eff, eff.status, eff.statusDur or 1, cand.id, at, from, knockDir)
	end
	if eff.status2 and not (launched and eff.status2 == "knockback") then
		applyStatus(hero, eff, eff.status2, eff.status2Dur or 1, cand.id, at, from, knockDir)
	end
	local class = Config.Classes[hero.classId]
	if class.passive.id == "StandFirm" then
		applyStatus(hero, eff, "taunt", C.tauntTime, cand.id, at, from) -- the Bruiser draws fire
	end
	return false
end

-- Spectral Double: the copies of one cast's hits share one ECHO record from the double (beside the hero) to the
-- robots; devices draw the double's strike (Fx.SoulFx)
local MIRROR_ROW = A.list.GuardianRush
local mirrorRecs: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any
mirrorLater = function(hero: any, eff: any, r: any, id: number, coeff: number, from: Vector3)
	after(MIRROR_ROW.mirrorDelay or 0.25, function()
		local c = candOf(id)
		if not c or not hero.alive then
			return
		end
		local r2 = mirrorRecs[r]
		if not r2 then
			local p = HeroService.position(hero) or from
			r2 = record(hero, MIRROR_ROW.num, r.s or 0, K.ECHO, p + CHEST, r.d or Vector3.new(0, 0, -1))
			mirrorRecs[r] = r2
		end
		r2.e = Vector3.new(c.x, c.y, c.z)
		applyHit(
			hero,
			{ set = eff.set, slot = eff.slot, mirrored = true },
			r2,
			c,
			coeff,
			true,
			from,
			nil,
			true
		)
	end)
end

-- (polish pass 28) a hit that earns weapon Mastery: a machine in a real fight (an EnemySim robot, or a world or
-- mission boss's body, weak point or objective: BossService marks those targets `fight`), never a player, a Mirror
-- Double copy, a training dummy (HQ, Hall, Studio), the HQ boss sim or an incident's breakable prop. Standing at the
-- HQ dummies mashing M1 opened every weapon move and the Mastered glow with nothing fought.
local function masteryCand(c: any): boolean
	if c.hero or c.copy or c.id <= 0 or c.id > PVP_BASE then
		return false
	end
	local t = EnemyService.target(c.id) :: any
	return t == nil or t.fight == true
end
CombatService.masteryCand = masteryCand

local function masteryCount(list: { any }): number
	local n = 0
	for _, c in list do
		if masteryCand(c) then
			n += 1
		end
	end
	return n
end

-- Returns how many it hit, and how many of those earn weapon Mastery (gainFor takes both)
local function hitArea(
	hero: any,
	eff: any,
	r: any,
	center: Vector3,
	radius: number,
	coeff: number,
	noStatus: boolean?
): (number, number)
	local list = CastPlan.area(center.X, center.Y, center.Z, radius, cands(hero), los)
	for _, c in list do
		applyHit(hero, eff, r, c, coeff, true, center, nil, noStatus)
	end
	return #list, masteryCount(list)
end

-- Time (2026-11-21): a frozen moment breaks. Everything the robot stored lands at once (its bank's share, drawn as a
-- crit), then the move's own release hit (stasisCoeff; with stasisRadius a burst on everything round it) and the
-- ground and walls round it crack. r: the record to draw into (a field's end shares its own), or nil for a new one.
-- Returns how many it hit.
local STASIS_MARK = -2 -- r.x on an END record: devices draw the moment breaking (Fx.TimeFx)
local function releaseBank(hero: any, eff: any, num: number, id: number, r: any?): number
	local amount = TimeRules.bankRelease(banks, id)
	local c = candOf(id)
	if not c or not hero.alive then
		return 0
	end
	local at = Vector3.new(c.x, c.y, c.z)
	local radius = eff.stasisRadius or 6
	local rec = r
	if not rec then
		rec = record(hero, num, 0, K.END, at, Vector3.new(0, 1, 0))
		rec.c, rec.r, rec.x = at, radius, STASIS_MARK
	end
	local n = 0
	if amount > 0 then
		local killed, e, dealt, flag = EnemyService.damage(id, amount, hero.id, nil)
		if e then
			n += 1
			hero.meterAt = os.clock() -- (polish pass 41) a frozen robot's store is a real fight
			table.insert(rec.h, {
				id,
				math.floor(dealt + 0.5),
				1,
				if killed then 1 else 0,
				e.x,
				e.y,
				e.z,
				flag,
			})
			if killed then
				fightMeter(hero, "kill", 1)
				CombatService.Killed:Fire(hero, e)
			end
		end
	end
	if eff.stasisCoeff and not r then
		local burst = { set = eff.set, slot = eff.slot }
		if eff.stasisRadius then
			n += hitArea(hero, burst, rec, at, radius, eff.stasisCoeff, true)
		else
			local c2 = candOf(id)
			if c2 then
				applyHit(hero, burst, rec, c2, eff.stasisCoeff, true, at, nil, true)
				n += 1
			end
		end
		structural({ structDmg = DS.slotStruct.skill or 0, slot = "skill" }, at, radius, 2, hero)
	end
	return n
end

-- A robot frozen by a Time move starts banking (robots only; a stun it shrugged off, a boss's, opens none).
-- timed: Frozen Moment's own release when the stun ends; a field's banks are released by the field's end
local function freezeBank(hero: any, eff: any, num: number, id: number, untilT: number, timed: boolean)
	if id > PVP_BASE then
		return
	end
	local e = EnemyService.get(id)
	if not (e and e.alive and Status.has(e.status, "stun", os.clock())) then
		return
	end
	local _, made = TimeRules.bankOpen(banks, id, hero.id, eff.stasis or 0.5, untilT)
	if made and timed then
		after(math.max(0.05, untilT - os.clock()), function()
			local n = releaseBank(hero, eff, num, id)
			if n > 0 then
				fightMeter(hero, "skillHit", n)
			end
		end)
	end
end

-- A perk burst around a point (Quakeheel, Echo Trail), drawn like an area hit of the hero's basic.
-- quiet: no result record (the trail ticks too often to draw each one)
function CombatService.burst(hero: any, center: Vector3, radius: number, coeff: number, quiet: boolean?)
	local basic = A.list[hero.loadout.basic or "ZapBolt"]
	local eff = { set = basic.set, perk = true }
	local r = record(hero, basic.num, 0, K.END, center, Vector3.new(0, -1, 0))
	r.c, r.r = center, radius
	if hitArea(hero, eff, r, center, radius, coeff, true) > 0 then
		hero.loudAt = os.clock() -- (polish pass 35) a hit is loud: it breaks the cloak and sneaking (StealthService)
	end
	if quiet and #r.h == 0 then
		table.remove(pending, table.find(pending, r) :: number)
	end
end

-- A mobility move's hit (Shared.MoveActs, MoveActService): an area hit of the hero's basic look that carries a
-- crowd control (stun, knockup, knockback with `knock` studs). Robots take it as any ability's status; a flagged
-- hero takes it through pvpHit, so damage and control follow PvpRules compression and the PvP knock caps.
-- Returns how many it hit.
function CombatService.moveHit(
	hero: any,
	center: Vector3,
	radius: number,
	coeff: number,
	status: string?,
	statusDur: number?,
	knock: number?
): number
	local basic = A.list[hero.loadout.basic or "ZapBolt"]
	local eff = { set = basic.set, perk = true, status = status, statusDur = statusDur, knock = knock }
	local r = record(hero, basic.num, 0, K.END, center, Vector3.new(0, -1, 0))
	r.c, r.r = center, radius
	local n = hitArea(hero, eff, r, center, radius, coeff)
	if n > 0 then
		hero.loudAt = os.clock() -- (polish pass 35) a hit is loud: it breaks the cloak and sneaking (StealthService)
	end
	if #r.h == 0 then
		table.remove(pending, table.find(pending, r) :: number)
	end
	return n
end

-- A Mystic's heals and shields on allies are stronger (Classes.Mystic.supportBonus)
supportMult = function(hero: any): number
	return 1 + (Config.Classes[hero.classId].supportBonus or 0)
end

-- Heroes a support effect from `giver` reaches: in range, and allowed (FlagService.canSupport)
local function heroesNear(pos: Vector3, radius: number, giver: any): { any }
	local out = {}
	for _, h in HeroService.all() do
		local p = h.alive and HeroService.position(h)
		if p and (p - pos).Magnitude <= radius and FlagService.canSupport(giver, h) then
			table.insert(out, h)
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Fields, walls, ramps, buffs
---------------------------------------------------------------------------

local function addField(
	hero: any,
	eff: any,
	num: number,
	pos: Vector3,
	follow: boolean,
	duration: number,
	overrides: any?
)
	if eff.construct and not overrides then
		-- the Rogue rework's constructs (Sentry Construct, Drone Buddy, Mirror Clones, Card Trap): capped per hero
		-- and per server, the oldest going first (Config.Combat.rogue, Shared.RogueRules)
		local drop = RogueRules.evictConstruct(fields, hero.id, C.rogue)
		if drop then
			table.remove(fields, drop)
		end
	end
	if #fields >= C.maxFields then
		table.remove(fields, CastPlan.evictIndex(fields, hero)) -- this hero's oldest first, never others' first
	end
	local now = os.clock()
	local f = {
		hero = hero,
		eff = eff,
		num = num,
		pos = pos,
		follow = follow,
		untilT = now + duration,
		nextTick = now,
		tick = eff.tick or 0.5,
		radius = eff.radius or 10,
		coeff = eff.coeff,
	}
	if overrides then
		for k, v in overrides do
			f[k] = v
		end
	end
	table.insert(fields, f)
	return f
end

-- the ice pieces (Snow Wall slabs, the Ice Slide ramp, Frost's raft) are tagged "IceLook" with their kind so
-- every device dresses them (IceFx, gap polish 2026-11-19: shards, snow, frost motes); the part itself, its
-- size, collision and life, is the same as before
local function iceLook(p: BasePart, kind: string)
	p:SetAttribute("IceKind", kind)
	CollectionService:AddTag(p, "IceLook")
end

local function icePart(size: Vector3, cf: CFrame, life: number, collide: boolean, kind: string?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = collide
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Ice
	p.Color = Color3.fromRGB(200, 235, 255)
	p.Transparency = 0.15
	p.Size = size
	p.CFrame = cf
	iceLook(p, kind or "slab")
	p.Parent = partsFolder
	Debris:AddItem(p, life)
	return p
end

-- Frost in the water: a floating ice raft at the surface over where the cast lands (one per hero at a time)
local raftUntil: { [number]: number } = {}
local function iceRaft(hero: any, at: Vector3)
	local now = os.clock()
	local f = Config.Deep.reactions.frostPlatform
	if (raftUntil[hero.id] or 0) > now then
		return
	end
	-- (polish pass 19) only over open sea: from the Sunken Line the raft came up through the Docks' street (a slab
	-- that collides, in the road), and near the shore on the land
	if not DeepLayout.openWater(Config, at.X, at.Z) then
		return
	end
	raftUntil[hero.id] = now + f.life
	local y = Config.World.coast.waterY + 0.4
	icePart(Vector3.new(f.size, 1.2, f.size), CFrame.new(at.X, y, at.Z), f.life, true, "raft")
end

-- Hex Barrier (Energy, 2026-11-21): a panel of hard magenta energy, tagged "HexLook" so every device dresses it
-- with its hexagon cells and edges (Fx.EnergyFx); the same size, collision and life as a Snow Wall slab
local function hexPart(size: Vector3, cf: CFrame, life: number, _collide: boolean?, _kind: string?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.ForceField
	local c = A.setColor.Energy or { 250, 40, 225 }
	p.Color = Color3.fromRGB(c[1], c[2], c[3])
	p.Transparency = 0.2
	p.Size = size
	p.CFrame = cf
	CollectionService:AddTag(p, "HexLook")
	p.Parent = partsFolder
	Debris:AddItem(p, life)
	return p
end

local function makeWall(hero: any, eff: any, num: number, pieces: { { number } })
	local now = os.clock()
	for _, pc in pieces do
		local pos = Vector3.new(pc[1], pc[2], pc[3])
		-- the wall stops shots, not heroes (no griefing doorways); IceFx dresses each slab with shards and snow
		-- (Hex Barrier's panels are hard energy instead: hexPart, the same size, and EnergyFx dresses them)
		local slab = if eff.hex then hexPart else icePart
		slab(
			Vector3.new(6.5, 8, 1.6),
			CFrame.new(pos) * CFrame.Angles(0, math.rad(pc[4]), 0),
			eff.duration,
			false,
			"wall"
		)
		EnemyService.addBlocker(pos, 4.2, now + eff.duration, EnemyService.soloKey(hero))
		if eff.touchCoeff then
			addField(
				hero,
				eff,
				num,
				pos,
				false,
				eff.duration,
				{ radius = 4.5, tick = 0.5, coeff = eff.touchCoeff, status = false }
			)
		end
	end
end

local function makeRamp(hero: any, eff: any, num: number, piece: { number })
	local len = eff.range
	local yaw = math.rad(piece[4])
	local height = len * 0.22
	local base = CFrame.new(piece[1], piece[2] + height / 2, piece[3]) * CFrame.Angles(0, yaw, 0)
	-- a wedge rising along the aim; slick ice (IceFx dresses it: snow rails, a frost glaze and motes)
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanQuery = false
	w.Material = Enum.Material.Ice
	w.Color = Color3.fromRGB(200, 235, 255)
	w.Transparency = 0.1
	w.Size = Vector3.new(8, height, len)
	w.CFrame = base * CFrame.Angles(0, math.pi, 0)
	w.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0, 0.5, 100, 1)
	iceLook(w, "ramp")
	w.Parent = partsFolder
	Debris:AddItem(w, eff.duration)
	if eff.slowTouch then
		addField(hero, eff, num, Vector3.new(piece[1], piece[2], piece[3]), false, eff.duration, {
			radius = len / 2,
			tick = 0.5,
			coeff = 0,
			status = "slow",
			slow = 0.6,
			statusDur = 0.6,
		})
	end
end

local function applyBuff(hero: any, eff: any, r: any)
	local pos = HeroService.position(hero)
	if not pos then
		return
	end
	local targets = { hero }
	if eff.allies then
		for _, h in heroesNear(pos, eff.radius or 20, hero) do
			if h ~= hero then
				table.insert(targets, h)
			end
		end
	end
	local class = Config.Classes[hero.classId]
	for _, h in targets do
		local value = eff.value or 0
		if h ~= hero and class.supportBonus then
			value *= 1 + class.supportBonus -- Controller: buffs on allies are 25% stronger
		end
		if eff.buff == "shield" then
			value = math.floor(h.maxHealth * value + 0.5)
		end
		HeroService.buff(h, eff.buff, value, eff.duration)
		local healed = 0
		if eff.heal then
			-- (polish pass 46) a Mystic's heal on a friend takes supportBonus too, as its shields, buffs and field heals
			-- do (Radiant Heal and Psychic Link healed friends at the caster's own share)
			healed =
				HeroService.heal(h, h.maxHealth * eff.heal * (if h ~= hero then supportMult(hero) else 1))
		end
		if h ~= hero then
			-- support for the world boss ledger: shield points and healing given to allies (polish pass 20: the health
			-- really restored, not a full ally's overheal)
			local given = (if eff.buff == "shield" then value else 0) + healed
			HeroService.Supported:Fire(hero, if given > 0 then given else h.maxHealth * 0.05)
		end
		if eff.staminaFree then
			MoveGuard.freeStamina(h, os.clock() + eff.duration)
			HeroService.buff(h, "zeroG", 1, eff.duration)
		end
	end
	if eff.buff == "harvest" then
		-- Soul Harvest (Soul): every hero it reached counts up to harvestMax fallen robots while it lasts
		for _, h in targets do
			h.harvest =
				{ left = eff.harvestMax or 5, shield = eff.harvestShield, untilT = os.clock() + eff.duration }
		end
	end
	if eff.cdCut then
		-- Borrowed Time (Quickening's capstone, Time 2026-11-21): every running skill cooldown of each hero reached
		-- loses cdCut s (never a super, never Quickening itself)
		local now = os.clock()
		for _, h in targets do
			for id, at in h.cooldowns.readyAt do
				local row = A.list[id]
				if row and row.slot == "skill" and not row.weapon and id ~= eff.id and at > now then
					local cut = math.min(eff.cdCut, at - now)
					Cooldowns.reduce(h.cooldowns, id, cut)
					if h.player then
						Net.fire("CooldownCut", h.player, row.num, cut)
					end
				end
			end
		end
	end
	r.dur = eff.duration
	r.x = #targets
	-- second buffs (Spirit Focus, Grow, Siege Mode...), forms, Deadeye, parry riposte
	-- (a form that outlasts its first buff, Shrink Dodge: formDur for the form and its extras, 2026-11-21)
	local formDur = eff.formDur or eff.duration
	if eff.extra then
		for _, h in targets do
			for _, x in eff.extra do
				HeroService.buff(h, x[1], x[2], formDur)
			end
		end
	end
	if eff.zeroG then
		HeroService.buff(hero, "zeroG", 1, eff.duration) -- Weightless: gravity lets go, the hero can fly
	end
	if eff.roar and pos then
		-- Chimera Stampede (Morph): its roar sends every robot round it running for `roar` s (fear; on a flagged
		-- player only a slow, Status)
		CombatService.moveHit(hero, pos, eff.radius or 20, 0, "fear", eff.roar)
	end
	if eff.adapt then
		HeroService.adapt(hero) -- Many Arms (Morph): sprouting arms is a change of shape too (the Adapt passive)
	end
	if eff.guise and CombatService.guiseStart then
		-- Robot Guise (Mimic): the hero wears the nearest robot's look and robots take it for one of them
		-- (StealthService); the guise row is kept for its ambush
		local kind = Config.Mimic.guise.default
		local best = (eff.guiseRange or 45) ^ 2
		for _, c in cands(hero) do
			if c.id < PVP_BASE then
				local e = EnemyService.get(c.id)
				local d2 = (c.x - pos.X) ^ 2 + (c.z - pos.Z) ^ 2
				if e and e.alive and d2 < best and Config.Enemies[e.kind] then
					best, kind = d2, e.kind
				end
			end
		end
		CombatService.guiseStart(hero, eff, kind, eff.duration)
		HeroService.adapt(hero) -- a new shape: the Shapeshifter's Adapt
		r.gk = Config.Enemies[kind] and Config.Enemies[kind].typeId or 0
		if hero.player and Config.Analytics.castSample > math.random() then
			Analytics.event(hero.player, "mimic_copy", 1, { MimicRules.copyLabel("guise", kind) })
		end
	end
	if eff.skinName then
		-- Material Skin (Mimic): the slap hits round the hand and cracks what it touched; the skin lasts the buff's
		-- time (hero.skin: the basic jab reads it; the Skin attribute every device draws)
		local at = hero.skinTouch or pos
		local r2 = record(hero, eff.num or 0, 0, K.END, at, Vector3.new(0, -1, 0))
		r2.c, r2.r = at, eff.radius or 8
		r2.sk = MimicRules.skinId(Config.Mimic, eff.skinName)
		hitArea(hero, eff, r2, at, eff.radius or 8, eff.coeff or 0)
		structural(eff, at, 6, 1, hero)
		hero.skinTouch = nil
		hero.skin = eff.skinName
		hero.skinUntil = os.clock() + eff.duration
		hero.skinToken = (hero.skinToken or 0) + 1
		local token = hero.skinToken
		if hero.player then
			hero.player:SetAttribute("Skin", eff.skinName)
		end
		HeroService.adapt(hero)
		if hero.player and Config.Analytics.castSample > math.random() then
			Analytics.event(hero.player, "mimic_copy", 1, { MimicRules.copyLabel("skin", eff.skinName) })
		end
		local shed = eff.shed
		after(eff.duration, function()
			if hero.skinToken ~= token then
				return
			end
			hero.skin, hero.skinUntil = nil, nil
			if hero.player then
				hero.player:SetAttribute("Skin", nil)
			end
			local p = HeroService.position(hero)
			if shed and hero.alive and p then
				-- Shed Skin: the skin bursts off round the hero in a spray of what it was made of
				local r3 = record(hero, eff.num or 0, 0, K.END, p, Vector3.new(0, 1, 0))
				r3.c, r3.r = p, (eff.radius or 8) * 1.3
				r3.sk = MimicRules.skinId(Config.Mimic, eff.skinName)
				r3.sh = 2
				hitArea(hero, eff, r3, p, (eff.radius or 8) * 1.3, shed)
				structural(eff, p, 6, 1, hero)
			end
		end)
	end
	if eff.floatFoes and pos then
		-- Weightless (2026-11-21): the robots round the hero float helpless too
		CombatService.moveHit(hero, pos, eff.radius or 20, 0, "float", eff.floatFoes)
	end
	if eff.reflect then
		HeroService.buff(hero, "reflect", eff.reflect, eff.duration) -- Thorns
	end
	if eff.form and ShiftRules.keepsForm(hero.formEff, hero.formUntil, os.clock(), eff) then
		HeroService.adapt(hero) -- (polish pass 41) a super's form stays on; the shift still counts for Adapt
	elseif eff.form then
		HeroService.setForm(hero, eff.form, eff.scale or 1, formDur)
		hero.formStruct = eff.giantStruct -- Grow: a giant's hits break more (structural)
		hero.tinyCrit = if eff.tinyCrit then eff.tinyBonus or 0 else nil -- Shrink: the tiny form's hits crit
		hero.formEff = eff -- Morph: the form's capstones count for its basic (MorphRules.apply)
		-- (the sample test reads the other way round: the audit finds the first cast's skill_cast step before the first
		-- "math.random() < castSample", tests/analytics_audit.luau)
		if hero.player and eff.set == "Morph" and Config.Analytics.castSample > math.random() then
			Analytics.event(hero.player, "morph_shift", formDur, { eff.form })
		end
	end
	if eff.buff == "regen" then
		-- Wild Mend (nate 2026-11-21, self-healing approved): value x max health every second for the duration,
		-- the caster only; Heartwood Bloom (Nature, `allies`) heals every hero it reached the same way (2026-11-21)
		for _, at in ShiftRules.regenTicks(eff) do
			after(at, function()
				for _, h in targets do
					if h.alive and Status.has(h.status, "regen", os.clock()) then
						local amount = h.maxHealth * (eff.value or 0)
						local healed = HeroService.heal(h, amount)
						HeroService.sendStatus(h)
						if h ~= hero and healed > 0 then
							HeroService.Supported:Fire(hero, healed)
						end
					end
				end
			end)
		end
	end
	if eff.critHits then
		hero.critHits = eff.critHits
		hero.critUntil = os.clock() + eff.duration
	end
	if eff.buff == "parry" then
		hero.parryId = eff.id
	end
	if eff.revive and CombatService.reviveHook then
		CombatService.reviveHook(hero, pos, eff.radius or 20)
	end
	if eff.taunt then
		-- Brace: machines within the taunt radius attack this hero
		for _, c in CastPlan.area(pos.X, pos.Y, pos.Z, eff.taunt, EnemyService.candidatesFor(hero), nil) do
			EnemyService.applyStatus(c.id, "taunt", eff.duration, { src = hero.id })
		end
	end
	if eff.absorb then
		-- Kinetic Sink (Energy): the sink stores what the hero takes (HeroService.damage, after mitigation and PvP
		-- compression) until it ends, then it all comes out as one blast round the hero, the fuller the harder
		-- (EnergyRules.releaseMult, capped at a full store); r2.x = how full in percent (devices size the blast)
		local store = EnergyRules.open(hero.maxHealth, eff.absorbFull or 0.5, os.clock() + eff.duration)
		hero.kinetic = store
		if hero.player then
			hero.player:SetAttribute("EnergyStore", 0)
		end
		after(eff.duration, function()
			if hero.kinetic == store then
				hero.kinetic = nil
				if hero.player then
					hero.player:SetAttribute("EnergyStore", nil)
				end
			end
			local p = HeroService.position(hero)
			if not (hero.alive and p) then
				return
			end
			local share = EnergyRules.share(store)
			local radius = EnergyRules.releaseRadius(eff, store)
			local r2 = record(hero, r.n, r.s, K.END, p + CHEST, r.d)
			r2.c, r2.r, r2.x = p, radius, math.floor(share * 100 + 0.5)
			local blast = {
				set = eff.set,
				slot = eff.slot,
				status = "knockback",
				knock = eff.knock or 12,
				pvpCC = eff.pvpCC,
			}
			local n =
				hitArea(hero, blast, r2, p, radius, (eff.burst or 1) * EnergyRules.releaseMult(eff, store))
			if n > 0 then
				fightMeter(hero, "skillHit", n)
			end
			structural(eff, p, radius, 1, hero)
			if hero.player and Config.Analytics.castSample > math.random() then
				Analytics.event(
					hero.player,
					"energy_release",
					math.floor(share * 100 + 0.5),
					{ "sink", EnergyRules.storeBucket(share) }
				)
			end
		end)
	end
	if eff.overcharge then
		-- Burn Bright (Energy): the hero's basic hits detonate until it ends (resolve below)
		hero.overcharge = EnergyRules.overcharge(eff, os.clock() + eff.duration)
	end
	if eff.burst and not eff.absorb then
		-- Shatter Shell: the armor bursts when it ends
		after(eff.duration, function()
			local p = HeroService.position(hero)
			if hero.alive and p then
				local r2 = record(hero, r.n, r.s, K.END, p + CHEST, r.d)
				r2.c, r2.r = p, eff.radius or 12
				hitArea(hero, eff, r2, p, eff.radius or 12, eff.burst)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Resolve one use
---------------------------------------------------------------------------

-- real: how many of the hits earn weapon Mastery (masteryCand; hitArea's second return), all of them when not given
local function gainFor(hero: any, eff: any, count: number, real: number?)
	if count <= 0 then
		return
	end
	local mastery = math.min(count, real or count)
	if eff.weapon and mastery > 0 then
		CombatService.WeaponHits:Fire(hero, eff.weapon, mastery) -- Mastery (WeaponService)
	end
	local kind = if eff.slot == "basic"
		then "basicHit"
		elseif eff.slot == "super" then "superHit"
		else "skillHit"
	fightMeter(hero, kind, count) -- (polish pass 41) only in a real fight: dummies and copies fill nothing
end

-- Team-up combos pair friends, never two heroes who may fight each other right now (M8)
local function comboPair(a: number, b: number): boolean
	local ha, hb = HeroService.byId(a), HeroService.byId(b)
	return not (ha and hb and FlagService.canHit(ha, hb))
end

-- (polish pass 18) a combo's pay for one hero: the window shown on the device (ComboBonus, server time) and the
-- one-time Renown bonus while this hour's cap allows (a ledger per user id, so a rejoin keeps it)
local comboLedger: { [number]: { number } } = {}
local function comboReward(h: any, now: number)
	local player = h and h.player
	if not player then
		return -- bots are paid nothing
	end
	player:SetAttribute("ComboBonus", Workspace:GetServerTimeNow() + A.combos.bonusTime)
	local ledger = comboLedger[player.UserId] or {}
	comboLedger[player.UserId] = ledger
	if Awakening.comboRenownOk(Config, ledger, now) then
		EconomyService.addRenown(player, Awakening.comboRenown(Config, h.level or 1))
	end
end

local function comboCheck(hero: any, eff: any, pos: Vector3, num: number, seq: number)
	local pair, other = Awakening.noteSuper(Config, combos, {
		hero = hero.id,
		set = eff.set,
		key = EnemyService.soloKey(hero), -- (polish pass 17) only heroes in the same phase pair (Awakening.noteSuper)
		x = pos.X,
		y = pos.Y,
		z = pos.Z,
		t = os.clock(),
	}, comboPair)
	if not pair or not other then
		return
	end
	local partner = HeroService.byId(other.hero)
	local mid = (pos + Vector3.new(other.x, other.y, other.z)) / 2
	local r = record(hero, num, seq, K.COMBO, mid, Vector3.new(0, 1, 0))
	r.c, r.r = mid, pair.radius
	-- (polish pass 18) every combo row has one number (Awakening.comboRows: the named pairs keep 1-10)
	r.x = Awakening.comboIndex(Config, pair)
	r.p = other.hero
	local now = os.clock()
	-- (polish pass 18) the window pays: street-work rewards x reward.mult for both (EconomyService.reward reads it),
	-- and each gets the one-time Renown bonus, at most reward.perHour an hour. (polish pass 41) only with a real foe
	-- near where the supers met (Awakening.foeNear): two supers into empty air (a safehouse, the HQ dummies) pay none
	if Awakening.foeNear(Config, mid.X, mid.Y, mid.Z, cands(hero), fightCand) then
		hero.comboBonusUntil = now + A.combos.bonusTime
		if partner then
			partner.comboBonusUntil = now + A.combos.bonusTime
		end
		for _, h in { hero, partner } do
			comboReward(h, now)
		end
	end
	-- (polish pass 17) `combo`: two supers meeting count as a super on a flagged player caught in it (PvP's 60%)
	local comboEff = {
		coeff = pair.coeff,
		status = pair.status,
		statusDur = pair.statusDur,
		slow = pair.slow,
		combo = true,
		knock = pair.knock, -- (polish pass 18) a knockback family combo's throw
	}
	hitArea(hero, comboEff, r, mid, pair.radius, pair.coeff)
	-- (polish pass 3, 2026-11-23) two supers meeting break the block like a super does (they broke nothing at all)
	structural({ slot = "super" }, mid, pair.radius, 1, hero)
end

local function echo(hero: any, eff: any, num: number, seq: number, origin: Vector3, dir: Vector3, plan: any)
	after(C.echoDelay, function()
		if not hero.alive then
			return
		end
		local r = record(hero, num, seq, K.ECHO, origin, dir)
		local list
		if plan.cx then
			local c = Vector3.new(plan.cx, plan.cy, plan.cz)
			r.c, r.r = c, plan.radius
			list = CastPlan.area(c.X, c.Y, c.Z, plan.radius, cands(hero), los)
		else
			local e = Vector3.new(plan.ex or origin.X, plan.ey or origin.Y, plan.ez or origin.Z)
			r.e = e
			list = HitQuery.capsule(origin.X, origin.Y, origin.Z, e.X, e.Y, e.Z, eff.width or 6, cands(hero))
		end
		for _, c in list do
			applyHit(hero, eff, r, c, eff.coeff * eff.echo, true, origin, nil)
		end
		-- (polish pass 3, 2026-11-23) the echo (Aftershock, Twin Quake) shakes the walls again, at its share
		local at = r.c or (r.e and landPoint(origin, wallPoint(origin, r.e)))
		if at then
			local share =
				{ structDmg = math.floor(structOf(eff) * math.clamp(eff.echo, 0, 1)), slot = eff.slot }
			structural(share, at, plan.radius or eff.radius or 10, if r.c then 1 else 2, hero)
		end
	end)
end

-- Travel powers (nate 2026-11-16): the hero rides for `duration` at up to `speed` (the owner's MoveController
-- drives the ride, MoveGuard allows the speed); others see the Ride attribute. A `trail` coeff hurts what the
-- ride passes.
local function startRide(hero: any, eff: any, num: number, r: any)
	local dur = eff.duration or 4
	HeroService.buff(hero, "ride", eff.speed or 80, dur)
	MoveGuard.grant(hero, (eff.speed or 80) * 0.4) -- the owner started riding before this arrived
	local player = hero.player
	if player then
		player:SetAttribute("Ride", eff.ride or "surf")
		local token = os.clock()
		hero.rideToken = token
		after(dur, function()
			if hero.rideToken == token and hero.player then
				hero.player:SetAttribute("Ride", nil)
			end
		end)
	end
	if (eff.trail or 0) > 0 then
		local pos = HeroService.position(hero)
		if pos then
			addField(hero, eff, num, pos, true, dur, {
				coeff = eff.trail,
				radius = eff.trailRadius or 8,
				tick = eff.tick or 0.5,
				status = eff.trailStatus or false,
			})
		end
	end
	if eff.husk and eff.returnCoeff then
		-- Soul Return (Out of Body's capstone, Soul): the soul slams back into the world where the walk ends
		after(dur, function()
			local p = HeroService.position(hero)
			if hero.alive and p then
				local radius = eff.returnRadius or 12
				local r2 = record(hero, num, r.s, K.END, p, Vector3.new(0, -1, 0))
				r2.c, r2.r = p, radius
				gainFor(hero, eff, hitArea(hero, eff, r2, p, radius, eff.returnCoeff))
				structural(eff, p, radius, 1, hero)
			end
		end)
	end
	r.dur = dur
end

-- Soul Fire (Soul, the rework 2026-11-21): the robot hit burns, and so does every robot linked to it by Soul Chains;
-- each second every burning robot takes burnCoeff, then the fire jumps to the nearest robot not yet alight within
-- `spread` (Shared.SoulRules, at most burnMax alight). A burning robot that falls bursts (Soul Pyre's pyreCoeff).
-- Robots only; the fire is out after `burn` seconds for every robot it reached.
local function soulFire(hero: any, eff: any, num: number, seq: number, first: number)
	local g = links[first]
	local linked = if g and os.clock() <= g.untilT then g.ids else nil
	local lit: { [number]: boolean } = {}
	for _, id in SoulRules.burnStart(first, linked, eff.burnMax or 6) do
		lit[id] = true
	end
	local fire = { set = eff.set, slot = eff.slot }
	local k = 0
	local function tick()
		k += 1
		if not hero.alive then
			return
		end
		local burning = {}
		local r2: any = nil
		for id in lit do
			local c = candOf(id)
			if not c then
				lit[id] = nil
				continue
			end
			local at = Vector3.new(c.x, c.y, c.z)
			if not r2 then
				r2 = record(hero, num, seq, K.TICK, at, Vector3.new(0, 1, 0))
			end
			if applyHit(hero, fire, r2, c, eff.burnCoeff or 0.25, true, at, nil, true) then
				lit[id] = nil
				if eff.pyreCoeff then
					-- Soul Pyre: the burning robot falls and its core bursts round it
					local r3 = record(hero, num, seq, K.END, at, Vector3.new(0, 1, 0))
					r3.c, r3.r = at, eff.pyreRadius or 10
					gainFor(hero, eff, hitArea(hero, fire, r3, at, eff.pyreRadius or 10, eff.pyreCoeff, true))
				end
			else
				table.insert(burning, { id = id, x = c.x, y = c.y, z = c.z })
			end
		end
		if k >= (eff.burn or 4) then
			return
		end
		-- the fire jumps on (robots only)
		local near = {}
		for _, c in cands(hero) do
			if c.id < PVP_BASE then
				table.insert(near, c)
			end
		end
		local count = 0
		for _ in lit do
			count += 1
		end
		local pick = if count < (eff.burnMax or 6)
			then SoulRules.spreadPick(burning, near, eff.spread or 10, eff.burnMax or 6)
			else nil
		if pick then
			lit[pick] = true
		end
		if next(lit) then
			after(1, tick)
		end
	end
	after(1, tick)
end

local function resolve(
	hero: any,
	eff: any,
	num: number,
	seq: number,
	origin: Vector3,
	dir: Vector3,
	hint: number
): boolean
	local now = os.clock()
	local rangeBonus = 0
	if eff.slot == "basic" and eff.shape == "bolt" and hero.classId == "Elemental" and not eff.weapon then
		rangeBonus = math.max(0, Config.Classes.Elemental.basicRange - eff.range)
	end
	local comboStep = 1
	if eff.hits then
		-- (polish pass 3) the device's own step when it is the next one in time (AbilityRules.comboClaim)
		comboStep = AbilityRules.comboClaim(
			hero.combo.at,
			hero.combo.step,
			now,
			#eff.hits,
			eff.comboClaim,
			C.comboSlack or 0
		)
		hero.combo.at, hero.combo.step = now, comboStep
	end
	local plan =
		CastPlan.build(eff, origin.X, origin.Y, origin.Z, dir.X, dir.Y, dir.Z, hint, cands(hero), world, {
			comboStep = comboStep,
			rangeBonus = rangeBonus,
			aimSlack = C.aimSlack,
			reach = C.reachSlack,
		})
	if not plan then
		return false
	end
	local r = record(hero, num, seq, K.CAST, origin, dir)
	r.m = comboStep
	if eff.awakenedSuper then
		r.aw = 1
	end
	if plan.ex then
		r.e = Vector3.new(plan.ex, plan.ey, plan.ez)
	end
	if plan.cx then
		r.c, r.r = Vector3.new(plan.cx, plan.cy, plan.cz), plan.radius
	end
	if plan.twin then
		r.t = Vector3.new(plan.twin[1], plan.twin[2], plan.twin[3])
	end
	if eff.fromShade then
		r.sh = 1 -- Umbra Walk from shade: devices draw the deeper pools (Fx.DarkFx)
	end
	if eff.set == "Mimic" then
		-- the Mimic path (2026-11-21): what devices draw the copy as (Fx.MimicFx). ef: Echo Shot's family; es: the
		-- echoed ally's or rival's path (its colours only); hm: Blade Arms' hammers; sk: the jab's or the new skin;
		-- ab: the first attack out of a guise
		if eff.echoFam then
			r.ef = MimicRules.familyId(Config.Mimic, eff.echoFam)
			r.es = if eff.echoSet then table.find(A.sets, eff.echoSet) else nil
		end
		if eff.hammer then
			r.hm = 1
		end
		if eff.mimicSkin or eff.skinName then
			r.sk = MimicRules.skinId(Config.Mimic, eff.skinName or eff.mimicSkin)
		end
	end
	if eff.ambushed then
		r.ab = 1
	end

	-- hero travel (dashes, the Thunder Drop dive)
	if plan.moveHero and plan.ex and plan.shape ~= "leap" then
		local to = Vector3.new(plan.ex, plan.ey, plan.ez)
		-- Unreal Step (Reality): a phase dash ending inside a building carries on out of it (MoveController's
		-- phase exit), so it is allowed a little further
		MoveGuard.grant(hero, (to - origin).Magnitude + (if eff.phase then 30 else 10))
		if hero.bot then
			hero.bot.position = to - CHEST
		end
	end

	if eff.iceRaft then
		iceRaft(hero, if plan.cx then Vector3.new(plan.cx, plan.cy, plan.cz) else origin)
	end
	if eff.form and not plan.buff then
		-- a Morph form on a leap or a dash (Prowler Shift, Ramhorn Charge, 2026-11-21): the hero shifts as the move
		-- starts; its extras last the form's time (formDur), its speed goes through MoveGuard like any speed buff
		local form, scale, dur = MorphRules.shiftOf(eff)
		if form then
			for _, x in eff.extra or {} do
				HeroService.buff(hero, x[1], x[2], dur)
			end
			if ShiftRules.keepsForm(hero.formEff, hero.formUntil, os.clock(), eff) then
				HeroService.adapt(hero) -- (polish pass 41) the Chimera stays on: the leap or charge lands as itself
			else
				HeroService.setForm(hero, form, scale, dur)
				hero.formStruct = eff.giantStruct
				hero.tinyCrit = nil
				hero.formEff = eff
				r.dur = r.dur or dur
			end
			if hero.player and Config.Analytics.castSample > math.random() then
				Analytics.event(hero.player, "morph_shift", dur, { form })
			end
		end
	end
	local knockDir = if plan.shape == "dash" then flatDir(dir) else nil
	local from = if plan.shape == "nova" and plan.cx then Vector3.new(plan.cx, plan.cy, plan.cz) else origin
	for _, h in plan.hits do
		applyHit(hero, eff, r, h.c, h.coeff, h.primary, from, knockDir)
	end
	local planReal = 0
	for _, h in plan.hits do
		if masteryCand(h.c) then
			planReal += 1
		end
	end
	gainFor(hero, eff, #plan.hits, planReal)
	if
		eff.slot == "basic"
		and not eff.weapon
		and #plan.hits > 0
		and EnergyRules.overcharged(hero.overcharge, now)
	then
		-- Burn Bright (Energy, 2026-11-21): the basic's first hits detonate, a burst round each that cracks the street
		-- (any Elemental basic: a borrowed Burn Bright works too); drawn as Burn Bright's END (Fx.EnergyFx)
		local o = hero.overcharge :: EnergyRules.Over
		for _, c in EnergyRules.overchargeHits(plan.hits, o.max) do
			local at = Vector3.new(c.x, c.y, c.z)
			local r2 = record(hero, OVER_NUM, seq, K.END, at, dir)
			r2.c, r2.r = at, o.radius
			gainFor(
				hero,
				eff,
				hitArea(hero, { set = "Energy", slot = "skill" }, r2, at, o.radius, o.coeff, true)
			)
			if o.struct > 0 then
				structural({ structDmg = o.struct, slot = "skill" }, at, o.radius, 2, hero)
			end
		end
	end
	if eff.weakSpot and plan.hits[1] and plan.hits[1].c.id < PVP_BASE then
		-- Weak Spot (Marksman): the robot's weak spot shows; this hero's hits on it crit (rollDamage)
		local id = plan.hits[1].c.id
		weakSpots[id] = RogueRules.newMark(eff, hero.id, now)
		r.x, r.dur = id, eff.weakSpot
	end
	if eff.stasis and not plan.field then
		-- Frozen Moment (Time, 2026-11-21): the robots it froze bank every hit until the stun ends, then it all lands
		for _, h in plan.hits do
			freezeBank(hero, eff, num, h.c.id, now + (eff.statusDur or 2), true)
		end
	end
	if eff.rust then
		-- Rust of Ages (Time): the robots it aged take more damage for rustDur s and decay rustTicks times
		local ids = {}
		for _, h in plan.hits do
			if h.c.id < PVP_BASE then
				table.insert(ids, h.c.id)
				rusted[h.c.id] = { untilT = now + (eff.rustDur or 4), value = eff.rust }
			end
		end
		if #ids > 0 and (eff.rustCoeff or 0) > 0 then
			local decay = { set = eff.set, slot = eff.slot }
			for k = 1, eff.rustTicks or 3 do
				after(k, function()
					if not hero.alive then
						return
					end
					local r2 = record(hero, num, seq, K.TICK, origin, dir)
					for _, id in ids do
						local c = candOf(id)
						if c then
							applyHit(hero, decay, r2, c, eff.rustCoeff, true, origin, nil, true)
						end
					end
				end)
			end
		end
	end
	if eff.expose then
		-- Echo Pulse (Sound): every robot the echo found is exposed for exposeDur s; devices outline them (r.dur)
		local n = 0
		for _, h in plan.hits do
			if h.c.id < PVP_BASE then
				SoundRules.expose(exposed, h.c.id, eff.expose, now + (eff.exposeDur or 6))
				n += 1
			end
		end
		r.x, r.dur = n, eff.reveal or eff.exposeDur
		if hero.player and Config.Analytics.castSample > math.random() then -- sampled like casts
			-- how many robots one echo finds (tunes its radius and the reveal cap)
			Analytics.event(hero.player, "sound_echo", n, { SoundRules.foundBucket(n) })
		end
	end
	if eff.burn and plan.hits[1] and plan.hits[1].c.id < PVP_BASE then
		soulFire(hero, eff, num, seq, plan.hits[1].c.id) -- Soul Fire (Soul)
	end
	if eff.status == "toy" and hero.player and Config.Analytics.castSample > math.random() then
		-- Rubber Reality (Reality): how many robots one cast turned into toys (tunes its radius and the toy cap)
		local n = 0
		for _, h in plan.hits do
			if h.c.id < PVP_BASE then
				n += 1
			end
		end
		Analytics.event(hero.player, "reality_toy", n, { RealityRules.turnedBucket(n) })
	end
	-- structure damage where it lands (leaps and throws land later, below)
	if BuildingState.castStruct(plan.shape, plan.cx ~= nil) and structOf(eff) > 0 and not eff.structAtEnd then
		local at = if plan.cx
			then Vector3.new(plan.cx, plan.cy, plan.cz)
			elseif plan.ex then Vector3.new(plan.ex, plan.ey, plan.ez)
			else origin + dir * math.min(eff.range or 20, 60)
		if eff.phase then
			-- Unreal Step (Reality): the walls it went through were unwritten, never hit; the street cracks where the
			-- hero steps back out of the page
			structural(eff, at, 6, 1, hero)
		else
			if not plan.cx then
				at = landPoint(origin, wallPoint(origin, at))
			end
			structural(
				eff,
				at,
				BuildingState.blastRadius(DS, eff, plan.radius),
				if plan.shape == "nova" then 1 else 2,
				hero
			)
			local LB = DS.lineBreak
			if plan.shape == "line" and LB and eff.slot ~= "basic" then
				-- (polish pass 11) a line breaks along its way too (the street and walls beside it), not only its end
				local share = { structDmg = math.floor(structOf(eff) * LB.share), slot = "skill" }
				if eff.slot == "super" then
					share.slot = "super"
					share.structDmg = math.floor((eff.structDmg or DS.superStruct) * LB.share)
				end
				for _, p in BuildingState.lineSpots(DS, origin.X, origin.Y, origin.Z, at.X, at.Y, at.Z) do
					structural(share, Vector3.new(p[1], p[2], p[3]), LB.radius, 2, hero)
				end
			end
		end
	end
	-- Epic set 4-piece changes on novas: Rimeguard ally shields, Ironclad shockwave field
	if plan.shape == "nova" then
		if eff.allyShield then
			for _, h in heroesNear(from, eff.radius or 14, hero) do
				if h ~= hero then
					local pts = math.floor(h.maxHealth * eff.allyShield + 0.5)
					HeroService.buff(h, "shield", pts, 4)
					HeroService.Supported:Fire(hero, pts)
				end
			end
		end
		if eff.fieldCoeff then
			addField(
				hero,
				eff,
				num,
				from,
				false,
				eff.fieldDur or 3,
				{ coeff = eff.fieldCoeff, tick = 0.5, status = false }
			)
			r.dur = eff.fieldDur or 3
		end
	end
	-- a hit that heals allies near the lifted target each second (allyHeal on a held robot; Orbitwear did, before the
	-- Space rework moved its 4-piece to Portal Gate: PortalService)
	if eff.allyHeal and plan.hits[1] then
		local c = plan.hits[1].c
		local at = Vector3.new(c.x, c.y, c.z)
		local ticks = math.floor(eff.statusDur or 3)
		for t = 1, ticks do
			after(t, function()
				for _, h in heroesNear(at, eff.allyRadius or 12, hero) do
					local healed = HeroService.heal(h, h.maxHealth * eff.allyHeal)
					if h ~= hero and healed > 0 then
						HeroService.Supported:Fire(hero, healed)
					end
				end
			end)
		end
	end

	if plan.channel and #plan.channel.ids > 0 then
		hero.channel = {
			ids = plan.channel.ids,
			ticksLeft = plan.channel.ticks,
			tick = plan.channel.tick,
			nextAt = now,
			eff = eff,
			num = num,
			seq = seq,
		}
		r.dur = plan.channel.ticks * plan.channel.tick
		r.x = plan.channel.ids[1]
	end
	if plan.field then
		local f = plan.field
		local pos = Vector3.new(f.x, f.y, f.z)
		local made = addField(hero, eff, num, pos, f.follow, eff.duration)
		r.c, r.r, r.dur, r.f = pos, eff.radius, eff.duration, if f.follow then 1 else 0
		local fieldEnd = pos
		if eff.drift then
			-- Howling Funnel (Gale, 2026-11-23): the tornado travels down the flat aim (stepFields moves the centre by
			-- GaleRules.driftAt; devices draw it from r.c and r.d the same way); what it carries comes down at its end
			local dx, dz = GaleRules.flat(dir.X, dir.Z)
			made.drift = { sx = pos.X, sz = pos.Z, dx = dx, dz = dz, born = os.clock() }
			local ex, ez =
				GaleRules.driftEnd(pos.X, pos.Z, dx, dz, eff.drift, eff.driftMax or 0, eff.duration)
			fieldEnd = Vector3.new(ex, world.groundY(ex, pos.Y + 2, ez) + 1, ez)
		end
		if eff.vortex and CombatService.magnetVortex then
			-- Iron Maelstrom (Magnetism): the cars and props in the block ride up into the ball of scrap and come down
			-- on the centre as the field ends (ThrowService.vortex); r.x = how many it took. Howling Funnel (Gale)
			-- tears them up where it lands and drops them where it dies (fieldEnd)
			local n = GaleRules.carryCount(eff.vortex, C.magnet.vortexMax)
			local landAt = if eff.drift then fieldEnd else nil
			local took = CombatService.magnetVortex(hero, pos, eff.radius or 30, n, eff.duration, landAt)
			r.x = took
			if took > 0 and hero.player and Config.Analytics.castSample > math.random() then
				if eff.drift then
					Analytics.event(hero.player, "gale_carry", took, { "funnel" })
				else
					Analytics.event(hero.player, "magnet_metal", took, { "vortex" })
				end
			end
		end
		if eff.mimicGiant then
			-- Grand Mimicry (Mimic): the giant copies the strongest robot in range (a boss first); devices draw that
			-- robot's frame in quicksilver (r.mk: its kind's typeId, 0 a boss or nothing to copy)
			local foes = {}
			for _, c in cands(hero) do
				if c.id < PVP_BASE then
					local dx, dz = c.x - pos.X, c.z - pos.Z
					if dx * dx + dz * dz <= (eff.radius or 30) ^ 2 then
						local e = EnemyService.get(c.id)
						if e and e.alive then
							table.insert(foes, { id = c.id, kind = e.kind, maxHp = e.maxHealth or 0 })
						elseif EnemyService.target(c.id) then
							table.insert(foes, { id = c.id, kind = "boss", maxHp = 0, boss = true })
						end
					end
				end
			end
			local pick = MimicRules.strongest(foes)
			local k = pick and Config.Enemies[pick.kind]
			r.mk = if k then k.typeId else 0
			if hero.player and Config.Analytics.castSample > math.random() then
				Analytics.event(
					hero.player,
					"mimic_copy",
					1,
					{ MimicRules.copyLabel("giant", pick and pick.kind) }
				)
			end
		end
		if eff.dark and CombatService.darkHook then
			-- Pitch Veil, Nightfall (Dark): the field is darkness for its time (stealth shade, Umbra Walk, the dusk)
			CombatService.darkHook(hero, pos, eff.radius or 12, now + eff.duration)
		end
		if eff.drag ~= nil then
			-- Dilation Dome, Zero Hour (Time): the robots' shots inside crawl or stop (EnemySim drag zones)
			EnemyService.addDrag(
				pos,
				eff.radius or 10,
				now + eff.duration,
				eff.drag,
				EnemyService.soloKey(hero)
			)
		end
	end
	if plan.buff then
		applyBuff(hero, eff, r)
		if eff.rewind and CombatService.rewindHook and not CombatService.rewindHook(hero, eff, r) then
			-- nothing to go back to yet (just arrived, respawned, teleported): the cooldown comes back
			local left = Cooldowns.left(hero.cooldowns, eff.id, os.clock())
			if left > 1 then
				Cooldowns.reduce(hero.cooldowns, eff.id, left - 1)
				if hero.player then
					Net.fire("CooldownCut", hero.player, num, left - 1)
				end
			end
		end
	end
	if plan.pieces then
		if plan.shape == "wall" then
			makeWall(hero, eff, num, plan.pieces)
		else
			makeRamp(hero, eff, num, plan.pieces[1])
		end
		r.dur = eff.duration
	end
	if plan.shape == "leap" and plan.cx then
		local land = Vector3.new(plan.cx, plan.cy, plan.cz)
		MoveGuard.grant(hero, (land - origin).Magnitude + 40)
		r.dur = plan.delay
		after(plan.delay or 1, function()
			if not hero.alive then
				return
			end
			if hero.bot then
				hero.bot.position = land
			end
			local r2 = record(hero, num, seq, K.LAND, origin, dir)
			r2.c, r2.r = land, plan.radius
			gainFor(hero, eff, hitArea(hero, eff, r2, land, plan.radius, eff.coeff))
			structural(eff, land, plan.radius or 12, 1, hero)
			if eff.fieldCoeff then
				addField(
					hero,
					eff,
					num,
					land,
					false,
					eff.fieldDur or 3,
					{ coeff = eff.fieldCoeff, tick = 0.5, status = false }
				)
				r2.dur = eff.fieldDur or 3
			end
			if eff.echo then
				echo(hero, eff, num, seq, origin, dir, plan)
			end
		end)
	elseif plan.shape == "throw" and plan.cx then
		local land = Vector3.new(plan.cx, plan.cy, plan.cz)
		if plan.thrown and plan.thrown > PVP_BASE then
			plan.thrown = nil -- players are never carried by a throw
		end
		r.x = plan.thrown or 0
		r.dur = plan.delay
		local landCoeff = eff.coeff
		local primed = false
		if eff.core then
			-- Core Rip (Soul): the spark core is torn out of the robot (it slumps, stunned, where it stands) and only
			-- the core flies; with no robot in reach the hero hurls its own soul flame, at half the burst
			local id = plan.thrown
			plan.thrown = nil
			if id then
				local c = candOf(id)
				if c then
					-- (no knock: the shell stays put while its core flies)
					local rip = { set = eff.set, slot = eff.slot }
					if not applyHit(hero, rip, r, c, eff.ripCoeff or 0.5, true, origin, nil, true) then
						local at = Vector3.new(c.x, c.y, c.z)
						applyStatus(hero, eff, "stun", eff.ripStun or 1.5, id, at, origin)
					end
					gainFor(hero, eff, 1)
				end
			else
				landCoeff *= 0.5
			end
		elseif eff.conjure then
			-- Sketch Drop (Reality): nothing is lifted; a sketched car, boulder or bus is drawn out of nothing and
			-- thrown (devices draw r.cj: RealityRules.conjurePick)
			plan.thrown = nil
			r.x = -2
			local pick = RealityRules.conjurePick(seq, eff.chargeLevel)
			r.cj = if pick == "bus" then 3 elseif pick == "boulder" then 2 else 1
		elseif eff.prime then
			-- Primed Pitch (Energy): the nearest car or prop by the hero is charged (it glows on every device) and
			-- pitched at the aim, detonating `prime` x harder where it lands; nothing in reach, a ball of raw plasma
			-- flies instead (r.x -4 a primed thing, -3 the plasma ball: Fx.EnergyFx)
			plan.thrown = nil
			primed = CombatService.primeHook ~= nil
				and CombatService.primeHook(hero, origin, land, plan.delay or 0.5)
			r.x = if primed then -4 else -3
			landCoeff *= EnergyRules.pitchMult(eff, primed)
			if hero.player and Config.Analytics.castSample > math.random() then
				Analytics.event(hero.player, "energy_release", if primed then 1 else 0, {
					"pitch",
					if primed then "thing" else "plasma",
				})
			end
		elseif plan.thrown then
			EnemyService.applyStatus(plan.thrown, "float", plan.delay or 0.5)
		elseif CombatService.titanLift and CombatService.titanLift(hero, origin, land, plan.delay or 0.5) then
			-- H3: no robot to lift, so the Titan throws the nearest world thing (any weight), a bigger nova
			r.x = -1 -- clients draw the glow trail; ThrowFx flies the thing itself
			plan.radius = (plan.radius or 8) * Config.Throw.titan.radiusMult
		end
		after(plan.delay or 0.5, function()
			if plan.thrown then
				EnemyService.place(plan.thrown, land)
			end
			local r2 = record(hero, num, seq, K.LAND, origin, dir)
			r2.c, r2.r = land, plan.radius
			gainFor(hero, eff, hitArea(hero, eff, r2, land, plan.radius, landCoeff))
			structural(eff, land, plan.radius or 8, 1, hero)
			if eff.prime then
				-- Primed Pitch's blast blows the walls round it out too; with Cluster Charge it throws out sparks that
				-- burst in a ring round it a beat later
				structural(eff, land, (plan.radius or 8) * (if primed then 1.25 else 1), 2, hero)
				for k = 1, eff.cluster or 0 do
					after(0.25 + k * 0.08, function()
						if not hero.alive then
							return
						end
						local ox, oz = EnergyRules.clusterSpot(k, eff.cluster, (plan.radius or 8) * 0.9)
						local at = land + Vector3.new(ox, 0, oz)
						local r3 = record(hero, num, seq, K.END, at, dir)
						r3.c, r3.r = at, 6
						gainFor(
							hero,
							eff,
							hitArea(hero, { set = eff.set }, r3, at, 6, eff.clusterCoeff or 0.5, true)
						)
						structural({ structDmg = DS.slotStruct.skill or 0, slot = "skill" }, at, 6, 2, hero)
					end)
				end
			end
		end)
	elseif eff.echo then
		echo(hero, eff, num, seq, origin, dir, plan)
	end
	if plan.ride then
		startRide(hero, eff, num, r)
	end
	if eff.portal and plan.cx and CombatService.portalHook then
		-- Portal Gate (Space): one portal at the hero's feet, one where the aim lands (PortalService)
		local feet = HeroService.position(hero) or (origin - CHEST)
		CombatService.portalHook(hero, eff, num, feet, Vector3.new(plan.cx, plan.cy, plan.cz), r)
	end
	local first0 = plan.hits[1] and plan.hits[1].c
	if eff.yank and #plan.hits == 0 and CombatService.yankHook then
		-- Tendril Grab (Morph): no robot on the tendril, so it snatches the nearest car or prop by the aim into the
		-- hands (ThrowService.yank); r.x = -2 tells devices the tendril reached for a thing
		local at = if plan.ex
			then Vector3.new(plan.ex, plan.ey, plan.ez)
			else origin + dir * (eff.range or 40)
		if CombatService.yankHook(hero, at, eff.range or 45) then
			r.yk = 1
		end
	end
	if eff.pullMetal and #plan.hits == 0 and CombatService.magnetPull then
		-- Attract (Magnetism): no robot in the cone, so the nearest car, lamp post or sign in it is pulled into the
		-- hands (ThrowService.yank); r.yk = 1 tells devices the field lines took a thing
		if CombatService.magnetPull(hero, origin, dir, eff.range or 34, eff.cone or 45) then
			r.yk = 1
			if hero.player and Config.Analytics.castSample > math.random() then
				Analytics.event(hero.player, "magnet_metal", 1, { "pull" })
			end
		end
	end
	if eff.fling and CombatService.magnetFling then
		-- Repel Wave (Magnetism): the street things in the cone are hurled down the aim and smash the walls they
		-- meet (ThrowService.fling, inside the throw and impact caps); r.x = how many flew
		local n = MagnetRules.flingCount(eff, C.magnet.flingMax)
		local flew = if n > 0
			then CombatService.magnetFling(hero, origin, dir, eff.range or 28, eff.cone or 60, n)
			else 0
		r.x = flew
		if flew > 0 and hero.player and Config.Analytics.castSample > math.random() then
			Analytics.event(hero.player, "magnet_metal", flew, { "fling" })
		end
	end
	if eff.flip and first0 and first0.id < PVP_BASE then
		-- Polarity Flip (Magnetism): the robot hit turns red, the ones round it blue; opposite poles attract, so they
		-- are pulled into it and everything slams together `flipTime` s later (robots only: players are not metal)
		local hitC = first0
		local at0 = Vector3.new(hitC.x, hitC.y, hitC.z)
		local mates = MagnetRules.partners(cands(hero), hitC, eff.flipRadius or 20, eff.flip)
		local time = eff.flipTime or 0.5
		local ids = { hitC.id }
		for _, m in mates do
			table.insert(ids, m.id)
			local d = (Vector3.new(m.x, m.y, m.z) - at0).Magnitude
			EnemyService.applyStatus(m.id, "pull", time, {
				x = at0.X,
				y = at0.Y,
				z = at0.Z,
				speed = math.max(Config.Abilities.status.pullSpeed, d / time),
				src = hero.id,
			})
		end
		r.x = #mates -- devices draw a polarity line to each partner (Fx.MagnetFx)
		after(time, function()
			if not hero.alive then
				return
			end
			local c0 = candOf(hitC.id)
			local meet = if c0 then Vector3.new(c0.x, c0.y, c0.z) else at0
			local r2 = record(hero, num, seq, K.END, meet, dir)
			r2.c, r2.r = meet, 6
			local clash = { set = eff.set, slot = eff.slot, metal = eff.metal }
			local n = 0
			for _, id in ids do
				local c = candOf(id)
				if c and not applyHit(hero, clash, r2, c, eff.clashCoeff or 1, true, meet, nil, true) then
					applyStatus(hero, eff, "stun", eff.clashStun or 1, id, Vector3.new(c.x, c.y, c.z), meet)
					n += 1
				end
			end
			gainFor(hero, eff, n)
			structural(eff, meet, 8, 1, hero)
		end)
	end
	if eff.minions and CombatService.summonHook then
		-- Sprout Brood, Elderwood Rising (2026-11-21): the minions come up where the cast lands
		local at = if plan.cx then Vector3.new(plan.cx, plan.cy, plan.cz) else origin
		CombatService.summonHook(hero, eff, num, at)
	end
	if plan.shape == "launch" and plan.ex then
		MoveGuard.grant(hero, (Vector3.new(plan.ex, plan.ey, plan.ez) - origin).Magnitude + 30)
		r.dur = eff.time or 0.5
		if eff.landCoeff then
			-- Pulse Bound (Energy, 2026-11-21): a second shock ring where the hero comes down, cracking the street
			local radius = eff.landRadius or 10
			after(eff.time or 0.5, function()
				local p = HeroService.position(hero)
				if not (hero.alive and p) then
					return
				end
				local at = Vector3.new(p.X, world.groundY(p.X, p.Y + 2, p.Z) + 1, p.Z)
				local r2 = record(hero, num, seq, K.LAND, origin, dir)
				r2.c, r2.r = at, radius
				gainFor(hero, eff, hitArea(hero, eff, r2, at, radius, eff.landCoeff))
				structural(eff, at, radius, 1, hero)
			end)
		end
	end
	if eff.trench and plan.ex then
		-- Railbreaker (Marksman): the shot tears a trench down the street; the ground and every building along the
		-- line break (each point half the super's destruction, so the whole line is three supers' worth)
		local half = { structDmg = math.floor(structOf(eff) / 2), slot = "skill" }
		for _, pt in
			RogueRules.trenchPoints(origin.X, origin.Y, origin.Z, plan.ex, plan.ey, plan.ez, eff.trench)
		do
			structural(half, Vector3.new(pt[1], pt[2], pt[3]), eff.trenchRadius or 10, 1, hero)
		end
		if plan.twin then
			structural(
				half,
				Vector3.new(plan.twin[1], plan.twin[2], plan.twin[3]),
				eff.trenchRadius or 10,
				1,
				hero
			)
		end
	elseif eff.through and plan.ex then
		-- Unstoppable: the buildings along the path take the hit too (and Root Eruption's roots, a line: the street
		-- and the walls along it, 2026-11-21)
		local to = Vector3.new(plan.ex, plan.ey, plan.ez)
		for k = 1, 3 do
			structural(eff, origin:Lerp(to, k / 3), 10, 2, hero)
		end
	end
	local first = plan.hits[1] and plan.hits[1].c
	if eff.delay and first then
		-- Flashpoint, Night Mark: the marked robot bursts `delay` s later, hitting what stands around it
		local id = first.id
		after(eff.delay, function()
			local c = candOf(id)
			if not c or not hero.alive then
				return
			end
			local at = Vector3.new(c.x, c.y, c.z)
			local radius = eff.delayRadius or 10
			local r2 = record(hero, num, seq, K.END, at, dir)
			r2.c, r2.r = at, radius
			local burstEff =
				{ set = eff.set, status = eff.delayStatus, statusDur = eff.delayStatusDur, slow = eff.slow }
			gainFor(hero, eff, hitArea(hero, burstEff, r2, at, radius, eff.delayCoeff or 1))
			if eff.delayStruct then
				-- Wild Card (Trickster): the card's burst cracks the wall and the street round it
				structural(eff, at, radius, 1, hero)
			else
				-- (polish pass 3, 2026-11-23) every marked burst (Flashpoint, Night Mark, Overload Exit) cracks what
				-- stands round the robot; it broke nothing before
				structural(eff, at, radius, 2, hero)
			end
		end)
	end
	if eff.hfDur and first then
		-- Override, Soul Chains: an area that ticks around the robot that was hit and follows it; the robot
		-- itself is left out (it is the one fighting for you)
		local at = Vector3.new(first.x, first.y, first.z)
		local radius = eff.hfRadius or 10
		addField(hero, eff, num, at, false, eff.hfDur, {
			coeff = eff.hfCoeff or 0,
			radius = radius,
			tick = eff.hfTick or 0.5,
			status = eff.hfStatus or false,
			followId = first.id,
			exclude = first.id,
		})
		r.c, r.r, r.dur, r.x = at, radius, eff.hfDur, first.id
	end
	if eff.link and #plan.hits > 1 then
		local ids = {}
		for _, h in plan.hits do
			if h.c.id < PVP_BASE then
				table.insert(ids, h.c.id)
			end
		end
		local g = { ids = ids, untilT = os.clock() + eff.link, share = eff.share or 0.4, hero = hero }
		for _, id in ids do
			links[id] = g
		end
		r.dur = eff.link
	end
	if eff.decoy then
		-- Holo Decoy, Tide Mirror, Out of Body's husk: a fake hero the robots around chase
		local at = if plan.cx
			then Vector3.new(plan.cx, plan.cy, plan.cz)
			elseif eff.decoyAt == "origin" then origin
			elseif plan.ex then Vector3.new(plan.ex, plan.ey, plan.ez)
			else origin + dir * 10
		local id = HeroService.addDecoy(at, eff.decoy, EnemyService.soloKey(hero), hero) -- capped per owner (RogueRules)
		for _, c in
			CastPlan.area(at.X, at.Y, at.Z, eff.decoyRadius or 40, EnemyService.candidatesFor(hero), nil)
		do
			EnemyService.applyStatus(c.id, "taunt", eff.decoy, { src = id })
		end
		r.c, r.dur = at, eff.decoy
	end
	if eff.dropCoeff then
		-- Grenade Roll, Holo Decoy's blast, Fold Strike's Crease: a burst `dropDelay` s later where the cast landed
		-- (or where the hero stood)
		local at = if plan.cx then Vector3.new(plan.cx, plan.cy, plan.cz) else origin
		local radius = eff.dropRadius or 10
		after(eff.dropDelay or 1, function()
			if not hero.alive then
				return
			end
			local r2 = record(hero, num, seq, K.END, at, dir)
			r2.c, r2.r = at, radius
			gainFor(hero, eff, hitArea(hero, { set = eff.set }, r2, at, radius, eff.dropCoeff))
			structural(eff, at, radius, 2, hero)
		end)
	end
	if eff.followUp and first then
		-- Sky Cut: a second strike on the same robots while they are still in the air
		local ids = {}
		for _, h in plan.hits do
			table.insert(ids, h.c.id)
		end
		after(0.45, function()
			if not hero.alive then
				return
			end
			local r2 = record(hero, num, seq, K.END, origin, dir)
			local n = 0
			for _, id in ids do
				local c = candOf(id)
				if c and applyHit(hero, eff, r2, c, eff.coeff * eff.followUp, true, origin, nil, true) then
					n += 1
				end
			end
			gainFor(hero, eff, n)
		end)
	end
	if eff.endCoeff and first and not plan.field and not eff.channel then
		-- Drop (Float), Pop (Bubble Prison): the held robots take a hit when the hold ends
		local ids = {}
		for _, h in plan.hits do
			table.insert(ids, h.c.id)
		end
		after(eff.statusDur or 1, function()
			if not hero.alive then
				return
			end
			local r2 = record(hero, num, seq, K.END, origin, dir)
			for _, id in ids do
				local c = candOf(id)
				if c then
					applyHit(hero, eff, r2, c, eff.endCoeff, true, origin, nil, true)
					if not eff.pocketLift then
						-- (polish pass 3, 2026-11-23) the held robot's drop or pop cracks the street under it
						structural(eff, Vector3.new(c.x, c.y, c.z), 6, 1, hero)
					end
					if eff.pocketLift then
						-- Pocket Dimension (Space): spat out of the pocket, the robot crashes into the street; the
						-- ground cracks (and with Pocket Collapse everything round the landing takes the hit)
						local e = EnemyService.get(id)
						local at = if e
							then Vector3.new(e.x, (e.liftBase or e.y), e.z)
							else Vector3.new(c.x, c.y, c.z)
						r2.c, r2.r = at, eff.endRadius or 6
						structural(eff, at, eff.endRadius or 8, 1, hero)
						if eff.endRadius then
							gainFor(
								hero,
								eff,
								hitArea(
									hero,
									{ set = eff.set },
									r2,
									at,
									eff.endRadius,
									eff.endCoeff * 0.5,
									true
								)
							)
						end
					end
				end
			end
		end)
	end
	if eff.revive and not plan.buff and CombatService.reviveHook then
		CombatService.reviveHook(hero, origin, eff.radius or 20) -- Dawnburst
	end
	if eff.selfShield then
		HeroService.buff(hero, "shield", math.floor(hero.maxHealth * eff.selfShield + 0.5), 4)
	end
	if eff.selfBuff then
		-- a travel or attack that also buffs the hero (Smoke Bomb hides, Shrink Dodge, Shadow Step)
		HeroService.buff(hero, eff.selfBuff, eff.selfValue or 1, eff.selfDur or 2)
	end
	if eff.cloakLink and CombatService.cloakHook then
		-- Vanishing Act (Trickster): the Rogue's Shadowcraft cloak comes on for the vanish (StealthService.vanish)
		CombatService.cloakHook(hero, eff.selfDur or 2)
	end
	if eff.slot == "super" then
		comboCheck(hero, eff, origin, num, seq)
	end
	return true
end

-- Elements react in the water (Config.Deep.reactions; the approved class doc): Storm chains jump farther,
-- Fire bursts into blinding steam that pushes, Frost freezes an ice raft at the surface, Earth stirs a silt
-- cloud that hides the hero, and Tide is stronger and faster. `eff` is this use's own copy.
local function wetReaction(hero: any, eff: any)
	local rx = Config.Deep.reactions
	local set = eff.set
	eff.wet = true
	if set == "Volt" then
		eff.jump = (eff.jump or 18) * rx.stormJump
	elseif set == "Fire" then
		if not eff.status then
			eff.status, eff.statusDur = "blind", rx.fireBlind
		end
		if not eff.status2 then
			eff.status2, eff.status2Dur = "knockback", 1
			eff.knock = math.max(eff.knock or 0, rx.fireKnock)
		end
	elseif set == "Frost" then
		eff.iceRaft = eff.slot ~= "basic"
	elseif set == "Earth" and eff.slot ~= "basic" then
		-- (polish pass 44) at most once every rx.earthEvery s (DeepLayout.siltReady): every skill stirred one, so robots
		-- lost an Earth hero under the water 61-70% of a fight
		local now = os.clock()
		if DeepLayout.siltReady(Config, hero.siltAt, now) then
			hero.siltAt = now
			HeroService.buff(hero, "hidden", 1, rx.earthHide)
		end
	elseif set == "Tide" then
		eff.coeff *= rx.tideDamage
		eff.cd *= rx.tideCooldown
	end
end

-- Shared by players (CombatUse) and load bots. Returns true when the use was accepted.
function CombatService.use(
	hero: any,
	num: number,
	aim: Vector3,
	hint: number,
	seq: number,
	latency: number,
	charge: number?,
	claim: number? -- (polish pass 3) the combo step the device showed (AbilityRules.comboClaim)
): boolean
	local row = A.byNum[num]
	if hero.creatorSafe and hero.scene ~= "creator" then
		hero.creatorSafe = nil -- (EL 893) a cast ends the creator's god mode: nobody fights with it on
	end
	if
		not row
		or not hero.alive
		or HeroService.disabled(hero)
		or hero.traveling -- fast travel's flight (BeaconService)
		or hero.scene == "creator" -- in the creator (mission, HQ and the prologue's scenes have fights)
		or BlockService.blocking(hero)
		or hero.carry
	then
		return false -- H1: no casting while blocking
	end
	local slot = slotOf(hero, row.id)
	if not slot then
		return false
	end
	local now = os.clock()
	if not Cooldowns.ready(hero.cooldowns, row.id, now, C.cooldownLeeway) then
		return false
	end
	if AbilityRules.blocked(hero.recast, row.id, now) then
		return false
	end
	if aim.Magnitude < 0.5 then
		return false
	end
	local sweepKind = SweepRules.kind(row)
	if sweepKind == "heat" then
		-- Searing Gaze (2026-11-23): not while the eyes are locked out or too hot (the meter, Config.Combat.sweep.heat)
		hero.heat = hero.heat or SweepRules.newHeat(now)
		if not SweepRules.canStart(SW.heat, hero.heat, now) then
			return false
		end
	end
	local dir = aim.Unit
	local root = MoveGuard.rewound(hero, latency)
	if not root then
		return false
	end
	local eff = HeroService.effective(hero, row.id)
	eff.comboClaim = claim
	if eff.set == "Morph" then
		-- the Morph path (2026-11-21): a form's own basic, Many Arms' punches, Wild Wings in the water
		local t = os.clock()
		local form = if hero.form and t < (hero.formUntil or 0) then hero.form else nil
		MorphRules.apply(
			Config.Morph,
			eff,
			form,
			Status.value(hero.status, "arms", t, 0),
			if form then hero.formEff else nil,
			DeepLayout.underwater(Config, root.X, root.Y, root.Z)
		)
	end
	if eff.set == "Mimic" then
		-- the Mimic path (2026-11-21): the skin's jab, Echo Shot's copy, Material Skin's touch
		local t = os.clock()
		local skin = if hero.skin and t < (hero.skinUntil or 0) then hero.skin else nil
		local M = Config.Mimic
		MimicRules.apply(
			M,
			eff,
			skin,
			MimicRules.echoNow(hero.echo, t, M.echo.memory + (eff.echoMemory or 0))
		)
		if
			eff.echoFam
			and eff.echoFam ~= "self"
			and hero.player
			and Config.Analytics.castSample > math.random()
		then
			Analytics.event(hero.player, "mimic_copy", 1, { MimicRules.copyLabel("echo", eff.echoFam) })
		end
		if eff.skin then
			-- what the slap touches: the water at the feet, a car beside the hero, a wall in front or beside it
			local T = M.touch
			local wet = DeepLayout.underwater(Config, root.X, root.Y - T.wetBelow, root.Z)
			local car = CombatService.carNearHook ~= nil and CombatService.carNearHook(root, T.car)
			local wall, touch = false, nil
			local f = flatDir(aim)
			for _, d in { f, Vector3.new(-f.Z, 0, f.X), Vector3.new(f.Z, 0, -f.X), -f } do
				local hit = world.rayDist(root.X, root.Y, root.Z, d.X, d.Y, d.Z, T.wall)
				if hit < T.wall then
					wall, touch = true, root + d * hit
					break
				end
			end
			MimicRules.skinBuff(M, eff, MimicRules.pickSkin(wet, car, wall))
			hero.skinTouch = touch or (root - Vector3.new(0, 2.5, 0))
		end
	end
	-- hold to charge: capped by the hold the server timed from the key press (CombatCharge)
	local pressed = hero.chargeAt and hero.chargeAt[num]
	if hero.chargeAt then
		hero.chargeAt[num] = nil
		CombatService.chargeEnded(hero)
	end
	if ChargeRules.chargeable(row) then
		ChargeRules.apply(C, eff, ChargeRules.allowed(C, charge, pressed, now, latency, row))
	end
	if eff.bladeArms and MimicRules.armsPick(eff.chargeLevel) == "hammers" then
		MimicRules.hammers(Config.Mimic, eff) -- Blade Arms (Mimic): a full charge swings hammers
	end
	if not eff.guise and CombatService.guiseBreak then
		-- the first attack out of a Robot Guise breaks it and lands as an ambush (Mimic)
		local guise = CombatService.guiseBreak(hero, "attack")
		if guise then
			MimicRules.ambush(eff, guise)
		end
	end
	if eff.shadeRange and eff.range then
		-- Umbra Walk (Dark, 2026-11-21): from shade it walks further (the server's own shade test, DarkService)
		local shaded = CombatService.shadeHook ~= nil and CombatService.shadeHook(hero, root)
		eff.range = DarkRules.walkRange(eff.range, eff.shadeRange, shaded)
		eff.fromShade = shaded or nil
	end
	local awake = HeroService.awakened(hero)
	if slot == "super" and awake then
		-- (polish pass 3, 2026-11-23) every damage number of the super, not only `coeff` (Lightforge Mech's end blast,
		-- the field supers' end slams were left at their plain size); (polish pass 17) the same sums the casting device
		-- draws with (Awakening.boostSuper), so its ring is the size that hits
		Awakening.boostSuper(Config, eff, AbilityRules.SCALED)
	end
	if DeepLayout.underwater(Config, root.X, root.Y, root.Z) then
		wetReaction(hero, eff)
	end
	local full = AbilityRules.cooldown(Config, Formulas, eff, {
		classId = hero.classId,
		focus = hero.stats.Focus * (if FlagService.flagged(hero) then Config.Pvp.minorScale else 1),
		attackSpeed = Status.value(hero.status, "attackSpeed", now, 0),
		awakened = awake,
	})
	full = LabRules.cooldown(Config, hero.lab, slot, full) -- Studio's Test Lab: "Cooldowns off"
	-- from when it was due, not from now: the leeway lets a use in early, never shortens the cycle
	Cooldowns.startNext(
		hero.cooldowns,
		row.id,
		now,
		AbilityRules.afterUse(hero.recast, row.id, eff, now, full)
	)
	endChannel(hero) -- any new use ends a channel
	if hero.sweep then
		CombatService.endSweep(hero, false) -- and a held beam or breath
	end
	hero.lastCast = now
	if row.travel then
		hero.travelCast = now -- a travel power is no fight: the travel momentum goes on (MoveGuard, 2026-12-25)
	end
	if row.slot == "skill" and not row.weapon then
		-- Echo Shot (Mimic): allies near remember this skill as an echo (its kind of hit and this path's colours)
		local fam = MimicRules.familyOfShape(row.shape)
		if fam then
			for _, h in heroesNear(root, Config.Mimic.echo.allyRange, hero) do
				if h ~= hero then
					h.echo = { fam = fam, set = row.set, ally = true, at = now }
				end
			end
		end
	end
	FlagService.attacked(hero) -- attacking ends spawn protection
	if hero.player then
		-- the Combat funnel's first step once per account (a ladder; a sent step returns at once), the event
		-- sampled (Config.Analytics.castSample)
		Analytics.step(hero.player, "Combat", "skill_cast")
		if math.random() < Config.Analytics.castSample then
			Analytics.event(hero.player, "skill_cast", 1, { row.id, slot })
		end
	end
	if sweepKind then
		return CombatService.startSweep(hero, eff, num, seq, root, dir, sweepKind)
	end
	local origin = castOrigin(hero, row, root, dir)
	if eff.cast and eff.cast > 0 then
		-- windup: others see it coming; the hit lands from where the hero is when it finishes
		local r = record(hero, num, seq, K.WINDUP, origin, dir)
		r.dur = eff.cast
		-- H1: a heavy wind-up can be interrupted (BlockService.interruptHero cancels it). (polish pass 17) Every wind-up
		-- is kept on the hero (a light one marked `light`, which a hit never interrupts), so a Downed, a Reset or a
		-- server move cancels any of them: a light super wind-up landed from the pocket it was carried into
		local w = {
			num = num,
			id = row.id,
			untilT = now + eff.cast,
			full = full,
			cancelled = false,
			light = not GuardMath.heavyWindup(Config.Guard, eff),
		}
		hero.windup = w
		after(eff.cast, function()
			if hero.windup == w then
				hero.windup = nil
			end
			if w.cancelled then
				return
			end
			local pos = HeroService.position(hero)
			if hero.alive and pos and (HeroService.disabled(hero) or hero.carry or hero.traveling) then
				-- (polish pass 3, 2026-11-23) stunned, knocked up or lifted through the wind-up (any wind-up, not only
				-- a heavy one a hit can cut): it fizzles like an interrupt, with the same cooldown back
				BlockService.cutWindup(hero, num, row.id, full)
				return
			end
			if hero.alive and pos then
				resolve(hero, eff, num, seq, castOrigin(hero, row, pos, dir), dir, hint)
			end
		end)
		return true
	end
	return resolve(hero, eff, num, seq, origin, dir, hint)
end

-- Parry Stance: a blocked hit ripostes at the attacker
local function riposte(hero: any, source: any)
	local row = A.list[hero.parryId or "ParryStance"] or A.list.ParryStance
	local eff = HeroService.effective(hero, row.id)
	local pos = HeroService.position(hero)
	local c = if source.enemy
		then candOf(source.enemy)
		elseif source.pvp and source.pvp.pvpSlot > 0 then candOf(PVP_BASE + source.pvp.pvpSlot)
		else nil
	if not pos or not c then
		return
	end
	local target = Vector3.new(c.x, c.y, c.z)
	local r = record(hero, row.num, 0, K.RIPOSTE, pos + CHEST, (target - pos).Unit)
	r.e = target
	if (target - pos).Magnitude <= 45 then
		applyHit(hero, eff, r, c, eff.coeff, true, pos)
		if eff.weapon and masteryCand(c) then
			-- (polish pass 28) a weapon's counter (Counter Stance, Sheathe Counter, Catch) is a landed hit of it: the
			-- counter weapons' signature move earned no Mastery
			CombatService.WeaponHits:Fire(hero, eff.weapon, 1)
		end
		-- (polish pass 3, 2026-11-23) the counter cracks the wall or street behind the robot it sends back
		local back = (target - pos) * Vector3.new(1, 0, 1)
		local hitAt = if back.Magnitude > 0.1 then target + back.Unit * 3 else target
		structural(eff, landPoint(pos + CHEST, wallPoint(pos + CHEST, hitAt)), 6, 2, hero)
	end
	if eff.refund then
		Cooldowns.reduce(hero.cooldowns, row.id, eff.cd * eff.refund)
	end
	if eff.riposteHeal then
		HeroService.heal(hero, hero.maxHealth * eff.riposteHeal) -- Edgewalker 4-piece
	end
end

---------------------------------------------------------------------------
-- Ticking: channels, fields, timers
---------------------------------------------------------------------------

---------------------------------------------------------------------------
-- Held beams and breaths (nate 2026-11-23, Everything Left 886; Abilities `sweep`, Shared.SweepRules,
-- Config.Combat.sweep). Searing Gaze pours a beam from the eyes, Rime Breath a cone of frost from the mouth. The
-- key down starts one (CombatService.use), the caster's camera steers it (CombatAim, turned at most turnRate a
-- second), the key up (CombatCancel), its `hold`, a stun, a block, a new cast or (the beam) an overheat ends it.
-- Every tick is the server's: hits from the hero's own position now, burns, freezes, shatters (applyHit), wall cuts
-- and ground marks (BuildingService.hit, capped a second per hero and on the server), ice patches and frozen water
-- (capped per hero and on the server, timed, put back). Devices draw from the records: CAST (r.sw, r.dur), a TICK
-- every tick with the beam's direction and end (r.e; sent within the result radius even with no hits), END marks.
---------------------------------------------------------------------------

-- Where it leaves from: the eyes (the beam) or the mouth just under them (the breath), on the body's scale
local function sweepOrigin(hero: any, eff: any, root: Vector3, dir: Vector3): Vector3
	local scale = bodyScale(hero)
	local x, y, z = EyeBeams.origin(Config, true, root.X, root.Y, root.Z, dir.X, dir.Z, scale)
	if eff.sweep == "frost" then
		x, y, z = SweepRules.mouth(x, y, z, SW.mouthDrop, scale, Config.Combat.eyeBeam.maxScale)
	end
	return Vector3.new(x, y, z)
end

local function sweepRecord(hero: any, s: any, kind: number, origin: Vector3, dir: Vector3): any
	local r = record(hero, s.num, s.seq, kind, origin, dir)
	r.sw = 1
	return r
end

-- End the hero's held beam or breath (overheat: the eyes overheated, the power locks out)
function CombatService.endSweep(hero: any, overheat: boolean?)
	local s = hero.sweep
	if not s then
		return
	end
	hero.sweep = nil
	local now = os.clock()
	if s.kind == "heat" and hero.heat then
		if overheat then
			SweepRules.overheat(SW.heat, hero.heat, now)
			-- the power waits out the lockout (the caster's device does the same from the END mark)
			if Cooldowns.left(hero.cooldowns, s.eff.id, now) < SW.heat.lockout then
				Cooldowns.start(hero.cooldowns, s.eff.id, now, SW.heat.lockout)
			end
		else
			SweepRules.setOn(SW.heat, hero.heat, false, now)
		end
	end
	local pos = HeroService.position(hero)
	local r =
		sweepRecord(hero, s, K.END, if pos then sweepOrigin(hero, s.eff, pos, s.dir) else Vector3.zero, s.dir)
	r.x = if overheat then OVERHEAT_MARK else SWEEP_END
end

function CombatService.startSweep(
	hero: any,
	eff: any,
	num: number,
	seq: number,
	root: Vector3,
	dir: Vector3,
	kind: string
): boolean
	local now = os.clock()
	if hero.sweep then
		CombatService.endSweep(hero, false)
	end
	local hold = eff.hold or 3
	if kind == "heat" then
		local h = hero.heat or SweepRules.newHeat(now)
		hero.heat = h
		SweepRules.setOn(SW.heat, h, true, now)
		hold = math.min(hold, SweepRules.timeLeft(SW.heat, h.v) + 0.05)
	end
	hero.sweep = {
		kind = kind,
		eff = eff,
		num = num,
		seq = seq,
		dir = dir,
		want = dir,
		untilT = now + hold,
		nextAt = now,
		last = now,
		ticks = 0,
		hits = 0,
		structAt = 0,
		iceAt = 0,
		waterAt = 0,
		chill = {},
		bucket = SweepRules.newBucket(now, SW.struct.perSecond),
	}
	local origin = sweepOrigin(hero, eff, root, dir)
	local r = sweepRecord(hero, hero.sweep, K.CAST, origin, dir)
	r.dur = hold
	return true
end

-- The caster's camera steers it (CombatAim): where it turns toward; the turn itself is capped in stepSweeps
function CombatService.steerSweep(hero: any, seq: number, aim: Vector3)
	local s = hero.sweep
	if s and s.seq == seq and aim.Magnitude > 0.5 then
		s.want = aim.Unit
	end
end

local function countOf(list: { any }, hero: any): number
	local n = 0
	for _, e in list do
		if e.hero == hero then
			n += 1
		end
	end
	return n
end

local function dropEntry(list: { any }, entry: any)
	local i = table.find(list, entry)
	if i then
		table.remove(list, i)
	end
end

local WATER_PARTS = { water = true, sea = true }

-- Rime Breath on open water: a walkable frozen sheet at the surface (Terrain water turns to Ice in a small slab and
-- back; a pool's or the sea's part gets an ice sheet on top), capped and timed
local function freezeWater(hero: any, hit: RaycastResult)
	local W = SW.water
	local p = hit.Position
	if
		not SweepRules.room(countOf(waterSheets, hero), #waterSheets, W.perHero, W.max)
		or not SweepRules.spotFree(waterSheets, p.X, p.Z, W.gap)
	then
		return
	end
	local entry = { x = p.X, z = p.Z, hero = hero, untilT = os.clock() + W.life, region = nil :: Region3? }
	if hit.Instance == Workspace.Terrain then
		local x0, y0, z0, x1, y1, z1 = SweepRules.sheetRegion(p.X, p.Y, p.Z, W.size, W.depth)
		local region = Region3.new(Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1))
		local ok = pcall(function()
			Workspace.Terrain:ReplaceMaterial(region, 4, Enum.Material.Water, Enum.Material.Ice)
		end)
		if not ok then
			return
		end
		entry.region = region
	else
		icePart(Vector3.new(W.size, 0.8, W.size), CFrame.new(p.X, p.Y + 0.3, p.Z), W.life, true, "sheet")
	end
	table.insert(waterSheets, entry)
	after(W.life, function()
		dropEntry(waterSheets, entry)
		local region = entry.region
		if region then
			pcall(function()
				Workspace.Terrain:ReplaceMaterial(region, 4, Enum.Material.Ice, Enum.Material.Water)
			end)
		end
	end)
end

-- Rime Breath on the ground: a slippery ice patch where it lands (heroes slide on it, robots on it slow)
local function icePatch(hero: any, hit: RaycastResult)
	local I = SW.ice
	local p = hit.Position
	if
		hit.Normal.Y < 0.6
		or not SweepRules.room(countOf(icePatches, hero), #icePatches, I.perHero, I.max)
		or not SweepRules.spotFree(icePatches, p.X, p.Z, I.gap)
	then
		return
	end
	local part =
		icePart(Vector3.new(I.size, 0.2, I.size), CFrame.new(p.X, p.Y + 0.1, p.Z), I.life, true, "patch")
	part.CustomPhysicalProperties = PhysicalProperties.new(0.9, 0.02, 0, 100, 1)
	part.Transparency = 0.35
	local entry = { x = p.X, y = p.Y, z = p.Z, hero = hero, untilT = os.clock() + I.life, size = I.size }
	table.insert(icePatches, entry)
	after(I.life, function()
		dropEntry(icePatches, entry)
	end)
end

-- Freeze one robot solid (a breath kept on it): stopped (a stun), an ice shell on every device; bosses that shrug
-- off a stun never freeze
local function freezeRobot(hero: any, s: any, id: number, c: any)
	local eff = s.eff
	if id > PVP_BASE or not EnemyService.get(id) then
		return
	end
	local n = 0
	for _, f in frozen do
		if f.hero == hero then
			n += 1
		end
	end
	if n >= SW.chill.frozenMax then
		return
	end
	local dur = EnemyService.applyStatus(id, "stun", (eff.freezeDur or 3) * ccMult(hero), { src = hero.id })
	if dur <= 0 then
		return
	end
	local now = os.clock()
	frozen[id] = { untilT = now + dur, shatter = eff.shatter or 1, hero = hero, num = s.num }
	burns[id] = nil -- the ice puts the fire out
	local at = Vector3.new(c.x, c.y, c.z)
	local r = record(hero, s.num, s.seq, K.END, at, Vector3.new(0, 1, 0))
	r.c, r.r, r.x, r.fz, r.dur = at, 3, FREEZE_MARK, id, dur
end

local function tickHeat(hero: any, s: any, origin: Vector3, now: number)
	local eff = s.eff
	local dir = s.dir
	-- the beam stops on the first wall, and on the ground or Terrain it reaches
	local d = world.rayDist(origin.X, origin.Y, origin.Z, dir.X, dir.Y, dir.Z, eff.range)
	local tip = origin + dir * d
	local ground = landPoint(origin, tip)
	if (ground - origin).Magnitude < d - 0.05 then
		tip = ground -- the ground (or Terrain) comes first
	end
	local r = sweepRecord(hero, s, K.TICK, origin, dir)
	r.e = tip
	local list = HitQuery.capsule(
		origin.X,
		origin.Y,
		origin.Z,
		tip.X,
		tip.Y,
		tip.Z,
		(eff.width or 2.5) + 1,
		cands(hero)
	)
	local B = SW.burn
	local burning = 0
	for _, b in burns do
		if b.hero == hero then
			burning += 1
		end
	end
	for _, c in list do
		applyHit(hero, eff, r, c, eff.coeff, true, origin, nil, true)
		s.hits += 1
		if c.id < PVP_BASE and (eff.burn or 0) > 0 and EnemyService.get(c.id) then
			local b = burns[c.id]
			if b then
				b.untilT = now + eff.burn
			elseif burning < B.max then
				burning += 1
				burns[c.id] =
					{ hero = hero, eff = eff, num = s.num, untilT = now + eff.burn, nextAt = now + B.every }
			end
			frozen[c.id] = nil -- the heat melts any ice
		end
	end
	-- the cut: the beam's end on a wall or the ground, every structEvery s, inside the caps
	local reached = (tip - origin).Magnitude < eff.range - 0.5
	if
		reached
		and now >= s.structAt
		and not FlagService.safe(hero)
		and hero.scene ~= "creator"
		and SweepRules.budget(s.bucket, now, SW.struct.perSecond)
		and SweepRules.budget(sweepBucket, now, SW.struct.serverPerSecond)
	then
		s.structAt = now + (eff.structEvery or 0.4)
		local back = tip - dir * 0.3 -- just in front of the face it burns
		BuildingService.hit(back, SW.struct.radius, math.floor(eff.tickStruct or 0), 2, hero.phase)
		r.c = back -- devices: the scorch and the melting glow
	end
end

local function tickFrost(hero: any, s: any, origin: Vector3, now: number)
	local eff = s.eff
	local dir = s.dir
	local r = sweepRecord(hero, s, K.TICK, origin, dir)
	r.e = origin + dir * eff.range
	local list = HitQuery.coneAll(
		origin.X,
		origin.Y,
		origin.Z,
		dir.X,
		dir.Y,
		dir.Z,
		eff.range + SW.reachSlack,
		eff.cone or 40,
		cands(hero),
		world.los,
		eff.maxTargets
	)
	local seen = {}
	for _, c in list do
		applyHit(hero, eff, r, c, eff.coeff, true, origin)
		s.hits += 1
		seen[c.id] = true
		if c.id < PVP_BASE and not frozen[c.id] then
			local _, solid = SweepRules.chill(s.chill, c.id, eff.tick, eff.freezeAt or 1.25)
			if solid then
				freezeRobot(hero, s, c.id, c)
			end
		end
	end
	SweepRules.fade(s.chill, seen, eff.tick, SW.chill.fade)
	-- the ground and the water it reaches: along the breath, or tipped down by half the cone when that meets nothing
	local iceDue = now >= s.iceAt
	local waterDue = now >= s.waterAt
	if (iceDue or waterDue) and not FlagService.safe(hero) and hero.scene ~= "creator" then
		local hit = Workspace:Raycast(origin, dir * eff.range, groundParams)
		if not hit then
			local f = flatDir(dir)
			local tilt = math.rad((eff.cone or 40) / 2)
			local down = (dir * math.cos(tilt) - Vector3.new(0, math.sin(tilt), 0) + f * 0.001).Unit
			hit = Workspace:Raycast(origin, down * eff.range, groundParams)
		end
		if hit then
			local water = (hit.Instance == Workspace.Terrain and hit.Material == Enum.Material.Water)
				or (hit.Instance:IsA("BasePart") and WATER_PARTS[hit.Instance.Name] == true)
			if water and waterDue then
				s.waterAt = now + SW.water.every
				freezeWater(hero, hit)
				r.c = hit.Position
			elseif not water and iceDue then
				s.iceAt = now + SW.ice.every
				icePatch(hero, hit)
				r.c = hit.Position
			end
		end
	end
end

local burnAt = 0
local patchAt = 0
local function stepSweeps(now: number)
	for _, hero in HeroService.all() do
		local s = hero.sweep
		if not s then
			continue
		end
		local pos = HeroService.position(hero)
		if
			not hero.alive
			or not pos
			or now >= s.untilT
			or (HeroService.disabled(hero) and not HeroService.steady(hero)) -- (polish pass 39) Steady Beam
			or BlockService.blocking(hero)
			or hero.carry
		then
			CombatService.endSweep(hero, false)
			continue
		end
		if
			s.kind == "heat" and SweepRules.overheated(SW.heat, SweepRules.heatAt(SW.heat, hero.heat, now))
		then
			CombatService.endSweep(hero, true)
			continue
		end
		local dt = now - s.last
		s.last = now
		local x, y, z =
			SweepRules.turn(s.dir.X, s.dir.Y, s.dir.Z, s.want.X, s.want.Y, s.want.Z, SW.turnRate * dt)
		s.dir = Vector3.new(x, y, z)
		if now < s.nextAt then
			continue
		end
		local tick = s.eff.tick or 0.25
		s.nextAt = math.max(s.nextAt + tick, now + tick * 0.5)
		s.ticks += 1
		local origin = sweepOrigin(hero, s.eff, pos, s.dir)
		if s.kind == "heat" then
			tickHeat(hero, s, origin, now)
		else
			tickFrost(hero, s, origin, now)
		end
		if s.ticks % math.max(1, math.floor(1 / tick + 0.5)) == 0 then
			gainFor(hero, s.eff, s.hits) -- the meter fills like one skill hit a second per robot it touched
			s.hits = 0
		end
	end
	if now >= burnAt then
		-- robots set alight: a burn tick every `every` s while they burn (one record per burning robot)
		burnAt = now + 0.1
		for id, b in burns do
			if now >= b.untilT or not b.hero.alive or not EnemyService.alive(id) then
				burns[id] = nil
			elseif now >= b.nextAt then
				b.nextAt = now + SW.burn.every
				local c = candOf(id)
				if c then
					local at = Vector3.new(c.x, c.y, c.z)
					local r = record(b.hero, b.num, 0, K.TICK, at, Vector3.new(0, 1, 0))
					r.bn = 1 -- devices: a lick of flame on it
					applyHit(
						b.hero,
						b.eff,
						r,
						c,
						(b.eff.burnCoeff or 0) * SW.burn.every,
						false,
						at,
						nil,
						true
					)
				end
			end
		end
		for id, f in frozen do
			if now >= f.untilT then
				frozen[id] = nil
			end
		end
	end
	if now >= patchAt and #icePatches > 0 then
		-- robots on an ice patch slip and slow
		patchAt = now + 0.5
		for _, p in icePatches do
			local at = Vector3.new(p.x, p.y + 2.5, p.z)
			for _, e in EnemyService.near(at, p.size * 0.6, EnemyService.soloKey(p.hero)) do
				EnemyService.applyStatus(e.id, "slow", 0.6, { value = SW.ice.slow, src = p.hero.id })
			end
		end
	end
end

local function stepChannels(now: number)
	for _, hero in HeroService.all() do
		if hero.chargeAt and next(hero.chargeAt) and HeroService.disabled(hero) then
			-- (polish pass 3) a charge a stun, a lift or Downed dropped on the device: its glow and slow go here too
			table.clear(hero.chargeAt)
			CombatService.chargeEnded(hero)
		end
		local ch = hero.channel
		if
			ch
			and (
				not hero.alive
				or (HeroService.disabled(hero) and not HeroService.steady(hero)) -- (polish pass 39) Steady Beam
				or BlockService.blocking(hero)
				or hero.carry
				or hero.traveling
			)
		then
			-- (polish pass 3, 2026-11-23) stunned, knocked up, lifted, Downed, defeated, blocking, carrying or flying
			-- off on a fast travel: the channel stops (only a stun did, and the beam kept drawing its full time)
			endChannel(hero)
			continue
		end
		if ch and now >= ch.nextAt then
			local pos = HeroService.position(hero)
			if not pos then
				endChannel(hero)
				continue
			end
			local eff = ch.eff
			-- a held eye beam ticks from the eyes, facing its first target (the reach check is the same)
			local first = ch.ids[1] and candOf(ch.ids[1])
			local face = if first then Vector3.new(first.x, first.y, first.z) - pos else Vector3.new(0, 0, -1)
			local origin = castOrigin(hero, A.byNum[ch.num] or eff, pos, face)
			local reach = (eff.range or 10) * 1.5 + C.reachSlack
			local r = record(hero, ch.num, ch.seq, K.TICK, origin, Vector3.new(0, 0, -1))
			local live = {}
			local real = 0
			for _, id in ch.ids do
				local c = candOf(id)
				if c and (Vector3.new(c.x, c.y, c.z) - origin).Magnitude <= reach then
					table.insert(live, id)
					applyHit(hero, eff, r, c, eff.coeff, true, origin)
					if masteryCand(c) then
						real += 1
					end
				end
			end
			if ch.ticksLeft % 4 == 0 then
				gainFor(hero, eff, #live, real) -- a channel fills the meter like one skill hit per second
			end
			local held = live[1] and candOf(live[1])
			if held then
				-- (polish pass 11) a held beam or flurry cuts the wall or street at its target as it goes
				local at = Vector3.new(held.x, held.y, held.z)
				tickBreak(hero, eff, ch, landPoint(origin, wallPoint(origin, at)), 6)
			end
			ch.ids = live
			ch.ticksLeft -= 1
			ch.nextAt = now + ch.tick
			if ch.ticksLeft <= 0 or #live == 0 then
				if #live == 0 then
					endChannel(hero) -- its targets are gone or out of reach: the beam stops on every device now
				end
				hero.channel = nil
				if #live > 0 and (eff.endStatus or eff.endCoeff) then
					local r2 = record(hero, ch.num, ch.seq, K.END, origin, Vector3.new(0, 0, -1))
					for _, id in live do
						local c = candOf(id)
						if c then
							applyHit(hero, eff, r2, c, eff.endCoeff or 0, true, origin, nil, true)
							if (eff.endCoeff or 0) > 0 then
								-- (polish pass 3) the channel's last blow cracks the wall or street at the robot
								local at = Vector3.new(c.x, c.y, c.z)
								structural(eff, landPoint(origin, wallPoint(origin, at)), 6, 2, hero)
							end
							if eff.endStatus then
								applyStatus(
									hero,
									eff,
									eff.endStatus,
									eff.endStatusDur or 1,
									id,
									Vector3.new(c.x, c.y, c.z),
									origin
								)
							end
						end
					end
				end
			end
		end
	end
end

local function stepFields(now: number)
	local i = 1
	while i <= #fields do
		local f = fields[i]
		local hero = f.hero
		if f.follow and not hero.alive and not f.quiet then
			-- (polish pass 3, 2026-11-23) Downed or defeated: what followed the hero (an aura, Lightforge Mech, Siege
			-- Mode, a ride's trail) ends with no end blast, never ticking round a kneeling hero or the respawn
			f.untilT, f.quiet = now, true
		end
		if f.follow then
			local p = HeroService.position(hero)
			if p then
				f.pos = p
			end
		end
		if f.drift then
			-- Howling Funnel (Gale): the funnel travels down its aim, at most driftMax (Shared.GaleRules)
			local d = f.drift
			local x, z =
				GaleRules.driftAt(d.sx, d.sz, d.dx, d.dz, f.eff.drift, f.eff.driftMax or 0, now - d.born)
			f.pos = Vector3.new(x, f.pos.Y, z)
		end
		if f.followId then
			local c = candOf(f.followId)
			if c then
				f.pos = Vector3.new(c.x, c.y, c.z)
			else
				f.untilT = now -- the robot is gone: the field ends with it
			end
		end
		local eff = f.eff
		if now >= f.nextTick and not f.quiet then
			f.nextTick = now + f.tick
			local r = record(hero, f.num, 0, K.TICK, f.pos, Vector3.new(0, 1, 0))
			r.c = f.pos
			local fieldEff = CastPlan.tickEff(eff, f)
			-- Bassquake (Sound): each tick is a ring of bass one step further out (SoundRules.ringRadius)
			local reach = f.radius
			if eff.rings then
				f.ring = (f.ring or 0) + 1
				reach = SoundRules.ringRadius(f.radius, f.ring, eff.rings)
				r.r = reach
			end
			local inside = if f.coeff > 0 or fieldEff.status
				then CastPlan.area(f.pos.X, f.pos.Y, f.pos.Z, reach, cands(hero), nil)
				else {}
			if f.exclude then
				for k = #inside, 1, -1 do
					if inside[k].id == f.exclude then
						table.remove(inside, k)
					end
				end
			end
			if eff.single and #inside > 1 then
				-- a summon (turret, guardian, drone, clones) strikes the nearest robot each tick
				local best, bestD = inside[1], math.huge
				for _, c in inside do
					local d = (Vector3.new(c.x, c.y, c.z) - f.pos).Magnitude
					if d < bestD then
						best, bestD = c, d
					end
				end
				inside = { best }
			end
			for _, c in inside do
				-- Calm Eye (Gale): robots are thrown round the eye and out (GaleRules.swirlDir), not straight away
				local knockDir = nil
				if eff.swirl then
					local kx, kz = GaleRules.swirlDir(f.pos.X, f.pos.Z, c.x, c.z, eff.swirl)
					knockDir = Vector3.new(kx, 0, kz)
				end
				applyHit(hero, fieldEff, r, c, f.coeff, true, f.pos, knockDir)
				if eff.strip and c.id < PVP_BASE then
					-- Plate Ripper (Magnetism): the robot's plates are torn off; its endoskeleton takes more for a while
					MagnetRules.strip(stripped, c.id, eff.strip, now + (eff.stripDur or 6))
				end
				if eff.feed and c.id < PVP_BASE then
					-- Soul Colossus (Soul): this robot's core streams up into the colossus
					f.fed = f.fed or {}
					f.fed[c.id] = true
				end
				if eff.stasis and c.id < PVP_BASE then
					-- Zero Hour (Time): every frozen robot banks what it takes until time starts again
					freezeBank(hero, eff, f.num, c.id, f.untilT, false)
					f.banked = f.banked or {}
					f.banked[c.id] = true
				end
			end
			if eff.weapon and f.coeff > 0 then
				-- (polish pass 28) a weapon's field (Bullet Storm, Card Storm, Typhoon, Cat's Cradle, the wisp) earns Mastery
				-- like a channel, one hit a second for each robot inside: its ticks earned none
				f.masteryT = (f.masteryT or 0) + f.tick
				if f.masteryT >= 1 then
					f.masteryT -= 1
					local n = masteryCount(inside)
					if n > 0 then
						CombatService.WeaponHits:Fire(hero, eff.weapon, n)
					end
				end
			end
			if f.coeff > 0 and not (eff.tickStruct or eff.ringStruct or eff.zapStruct or eff.structAtEnd) then
				-- (polish pass 11) the ticks break things too: a summon at the robot it strikes, else the field's spot
				local at = if eff.single and inside[1]
					then Vector3.new(inside[1].x, inside[1].y, inside[1].z)
					else f.pos
				tickBreak(hero, eff, f, at, if eff.single then 5 else reach)
			end
			if eff.zapStruct and eff.single and inside[1] then
				-- the Orb Scepter's wisp (2026-11-21): each zap cracks the street and walls at the robot it hits
				local c = inside[1]
				structural({ structDmg = eff.zapStruct }, Vector3.new(c.x, c.y, c.z), 5, 2, hero)
			end
			if eff.allyHeal then
				-- Healing Rain, Fix-It Drone: heroes inside heal a part of their health each tick
				for _, h in heroesNear(f.pos, f.radius, hero) do
					local amount = h.maxHealth * eff.allyHeal * (if h ~= hero then supportMult(hero) else 1)
					local healed = HeroService.heal(h, amount)
					if h ~= hero and healed > 0 then
						HeroService.Supported:Fire(hero, healed)
					end
				end
			end
			if eff.tickStruct then
				-- Siege Mode: every tick hits the buildings in the area (Resonance: the walls shake and crack)
				structural({ structDmg = eff.tickStruct }, f.pos, f.radius, 1, hero)
			end
			if eff.ringStruct then
				-- Bassquake: every window and wall out to this ring shatters (a super's: x superStructMult, wider)
				structural({ structDmg = eff.ringStruct, slot = eff.slot }, f.pos, reach, 1, hero)
			end
			if eff.allyBuff then
				-- Sandstorm hides heroes inside, Sanctuary makes them untouchable
				for _, h in heroesNear(f.pos, f.radius, hero) do
					HeroService.buff(h, eff.allyBuff, eff.allyBuffValue or 1, f.tick + 0.3)
				end
			end
			if eff.allyResist then
				-- Blizzard Dome: allies inside resist 15%
				for _, h in heroesNear(f.pos, f.radius, hero) do
					HeroService.buff(h, "resist", eff.allyResist, f.tick + 0.3)
				end
			end
		end
		if now >= f.untilT then
			table.remove(fields, i)
			-- Zero Hour: the frozen block breaks all at once as time starts again; (polish pass 3, 2026-11-23) any field's
			-- end blast (Apex Rampage, Psychic Storm's Crushing Mind, the Mirror Clones' shatter) breaks what stands in it
			-- too, where only Zero Hour's did
			local endBlast = eff.structAtEnd or ((eff.endCoeff or 0) > 0 and not f.followId)
			if endBlast and hero.alive and not f.quiet then
				structural(eff, f.pos, f.radius, 1, hero)
			end
			if (eff.endCoeff or eff.endStatus) and not f.quiet then
				local r = record(hero, f.num, 0, K.END, f.pos, Vector3.new(0, 1, 0))
				r.c, r.r = f.pos, f.radius
				if f.banked then
					-- Zero Hour: time starts again and everything stacked lands at once
					for id in f.banked do
						releaseBank(hero, eff, f.num, id, r)
					end
					r.x = STASIS_MARK
				end
				local endCoeff = eff.endCoeff or 0
				if f.fed then
					-- Soul Colossus: the more cores it tore out, the harder it slams (Shared.SoulRules.feedMult)
					local n = 0
					for _ in f.fed do
						n += 1
					end
					endCoeff *= SoulRules.feedMult(eff.feed, eff.feedMax, n)
					r.x = n
				end
				for _, c in CastPlan.area(f.pos.X, f.pos.Y, f.pos.Z, f.radius, cands(hero), nil) do
					applyHit(hero, eff, r, c, endCoeff, true, f.pos, nil, true)
					if eff.endStatus then
						applyStatus(
							hero,
							eff,
							eff.endStatus,
							eff.endStatusDur or 1,
							c.id,
							Vector3.new(c.x, c.y, c.z),
							f.pos
						)
					end
				end
			end
		else
			i += 1
		end
	end
end

-- Ended Soul Chains links (their robots may never be hit again) and spent raft timers, every few seconds
local sweepAt = 0
local function sweepStale(now: number)
	if now < sweepAt then
		return
	end
	sweepAt = now + 5
	for id, g in links do
		if now > g.untilT then
			links[id] = nil
		end
	end
	for id, untilT in raftUntil do
		if now >= untilT then
			raftUntil[id] = nil
		end
	end
	SoundRules.sweep(exposed, now)
	MagnetRules.sweep(stripped, now)
	for id, rs in rusted do
		if now >= rs.untilT then
			rusted[id] = nil
		end
	end
	for id, m in weakSpots do
		if now >= m.untilT then
			weakSpots[id] = nil
		end
	end
	for id, b in banks do
		if now > b.untilT + 2 then
			banks[id] = nil -- its robot or hero went before the release (never left to grow)
		end
	end
end

-- Super-speed from level 12: running flat out leaves a trail that hurts the robots it passes
local trailAt = 0
local function stepTrails(now: number)
	if now < trailAt then
		return
	end
	trailAt = now + 0.5
	local m = Config.Move.mobility.speed
	for _, hero in HeroService.all() do
		if
			hero.alive
			and hero.player
			and hero.mobility == "speed"
			and hero.level >= m.up.trailLevel
			and MoveGuard.speed(hero) >= m.up.trailSpeed
		then
			local pos = HeroService.position(hero)
			if pos then
				CombatService.burst(hero, pos, m.up.trailRadius, m.up.trailCoeff, true)
			end
		end
	end
end

local function stepTimers(now: number)
	local i = 1
	while i <= #timers do
		local t = timers[i]
		if now >= t.at then
			table.remove(timers, i)
			local ok, err = pcall(t.fn)
			if not ok then
				warn("[CombatService] timer failed: " .. tostring(err))
			end
		else
			i += 1
		end
	end
end

-- Portal Gate (Space, the rework 2026-11-21; PortalService): a robot shot swallowed by one portal flies out of the
-- other at robot `id` as the hero's hit (`coeff`), drawn as a star bolt from the far portal (an ECHO record)
function CombatService.redirectHit(hero: any, num: number, from: Vector3, id: number, coeff: number): boolean
	local row = A.byNum[num]
	local c = candOf(id)
	if not row or not c or not hero.alive or id > PVP_BASE then
		return false
	end
	local r = record(hero, num, 0, K.ECHO, from, Vector3.new(0, 1, 0))
	r.e = Vector3.new(c.x, c.y, c.z)
	applyHit(hero, { set = row.set, slot = row.slot, knockKind = "jab" }, r, c, coeff, true, from, nil)
	gainFor(hero, row, 1)
	return true
end

-- What a hero's minions may go for (MinionService): its robots and targets, never players (PvP stays hero on hero)
function CombatService.minionCandidates(hero: any): { any }
	local out = {}
	for _, c in cands(hero) do
		if not c.hero and not c.copy and c.id < PVP_BASE then
			table.insert(out, c)
		end
	end
	return out
end

-- A minion's bite or slam (MinionService): the hero's own power x coeff on each candidate, drawn as a tick of the
-- move that raised it (numbers, crits), so its kills count as the hero's; a slam (struct > 0) also breaks the ground
-- and walls round `at` (Destruction pillar). Returns how many it hit.
function CombatService.minionHit(
	hero: any,
	eff: any,
	num: number,
	list: { any },
	coeff: number,
	at: Vector3,
	struct: number?,
	radius: number?
): number
	if not hero.alive then
		return 0
	end
	local r = record(hero, num, 0, K.TICK, at, Vector3.new(0, 1, 0))
	r.c = at
	local hitEff = { set = eff.set, slot = eff.slot, id = eff.id, num = eff.num, minion = true }
	for _, c in list do
		applyHit(hero, hitEff, r, c, coeff, true, at, nil, true)
	end
	if struct and struct > 0 then
		structural({ structDmg = struct, slot = "skill" }, at, radius or 8, 1, hero)
	end
	return #list
end

local function flush()
	if #pending == 0 then
		return
	end
	local batch = pending
	pending = {}
	local keys = resultKey
	resultKey = {}
	local r2 = C.resultRadius * C.resultRadius
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local mine = {}
			local myKey = EnemyService.soloKey(HeroService.get(player))
			for _, r in batch do
				if keys[r] ~= myKey then
					continue
				end
				-- ticks with no hits are only for the caster's own numbers; skip them for others
				if r.k == K.TICK and #r.h == 0 and not r.sw then
					continue
				end
				local d = r.o - root.Position
				if r.a == player.UserId or d:Dot(d) <= r2 then
					table.insert(mine, r)
				end
			end
			if #mine > 0 then
				Net.fire("CombatResult", player, mine)
			end
		end
	end
end

-- H2: is the hero charging one of the charge-up powers now?
function CombatService.chargingPower(hero: any): boolean
	local now = os.clock()
	for num, at in hero.chargeAt or {} do
		local row = A.byNum[num]
		if row and ChargeRules.power(row) and now - at <= C.charge.maxHold then
			return true
		end
	end
	return false
end

-- A charge ended (cast, interrupted or timed out): the glow and the slow go
function CombatService.chargeEnded(hero: any)
	if hero.player and hero.player:GetAttribute("Charging") and not CombatService.chargingPower(hero) then
		hero.player:SetAttribute("Charging", nil)
	end
	HeroService.applyWalkSpeed(hero)
end

-- H3 pick up and throw: a thrown thing lands (ThrowService). It hits robots, and heroes only when they may
-- fight the thrower (cands: FlagService.targetsFor), drawn like Lift and Throw's landing; a heavy one is a
-- breaker and blasts the Structure grid. hit: ThrowMath.hit. Returns how many it hit.
function CombatService.thrown(hero: any, land: Vector3, from: Vector3, hit: any): number
	local row = A.list.LiftAndThrow
	local basic = A.list[hero.loadout.basic or "ZapBolt"]
	local eff = {
		set = basic.set,
		slot = "skill",
		coeff = hit.coeff,
		knock = hit.knock,
		status = hit.status,
		statusDur = hit.statusDur,
		breaker = hit.breaker or nil,
		structDmg = hit.structDmg,
		thrownObject = true,
		knockKind = hit.knockKind,
	}
	local r = record(hero, row.num, 0, K.LAND, from, flatDir(land - from))
	r.c, r.r = land, hit.radius
	local n = hitArea(hero, eff, r, land, hit.radius, hit.coeff)
	gainFor(hero, eff, n)
	if hit.structDmg then
		structural(eff, land, hit.radius, hit.structKind or 2, hero)
	end
	return n
end
-- A hero's drop onto a roof (ImpactService checked it; Config.Combat.drop): the robots round the landing are hit
-- and thrown as a heavy, drawn like a Leaping pound's landing
function CombatService.dropHit(hero: any, at: Vector3, _fall: number)
	local Dp = C.drop
	local basic = A.list[hero.loadout.basic or "ZapBolt"]
	local eff = { set = basic.set, slot = "skill", coeff = Dp.coeff, knockKind = "heavy" }
	local radius = Dp.radius[2]
	local r = record(hero, basic.num, 0, K.LAND, at, Vector3.new(0, -1, 0))
	r.c, r.r = at, radius
	local n = hitArea(hero, eff, r, at, radius, Dp.coeff)
	gainFor(hero, eff, n)
	return n
end

-- A robot swung as a weapon (ThrowService; Config.Throw.swing): everything in the arc `arc` degrees wide round
-- the hero's facing (yaw dir), within radius, is hit and thrown as "swing"; `except` is the swung robot itself
function CombatService.swung(
	hero: any,
	center: Vector3,
	dir: Vector3,
	arc: number,
	radius: number,
	coeff: number,
	except: number?
): number
	local basic = A.list[hero.loadout.basic or "ZapBolt"]
	-- Many Arms (Morph, 2026-11-21): hold and punch at once; the extra arms punch with every swing of what the
	-- hands hold (Config.Morph.arms.swing more an arm)
	local arms = math.floor(Status.value(hero.status, "arms", os.clock(), 0) + 0.5)
	if arms > 0 then
		coeff *= 1 + Config.Morph.arms.swing * arms
	end
	local eff = { set = basic.set, slot = "skill", coeff = coeff, knockKind = "swing", thrownObject = true }
	local r = record(hero, basic.num, 0, K.LAND, center, flatDir(dir))
	r.c, r.r = center, radius
	if arms > 0 then
		r.ar = arms -- devices draw the extra arms' punches with the swing (Fx.MorphFx)
	end
	local face = flatDir(dir)
	local half = math.cos(math.rad(arc / 2))
	local n = 0
	for _, c in CastPlan.area(center.X, center.Y, center.Z, radius, cands(hero), los) do
		if c.id ~= except then
			local to = Vector3.new(c.x - center.X, 0, c.z - center.Z)
			if to.Magnitude < 1 or to.Unit:Dot(face) >= half then
				applyHit(hero, eff, r, c, coeff, true, center, flatDir(to))
				n += 1
			end
		end
	end
	gainFor(hero, eff, n)
	return n
end

-- The fighting pass's own hits (2026-12-25; BrawlService, FinisherService, WeaponThrowService, ThrowService): robots
-- (and flagged players, unless robotsOnly) by combat id, or all in a radius, hit once at `coeff` and thrown as `kind`
-- (Config.Combat.knock.kinds). struct: structure damage at the middle. Returns how many it hit.
local function brawlEff(hero: any, coeff: number, kind: string?): (any, any)
	local basic = A.list[hero.loadout.basic or "ZapBolt"]
	return { set = basic.set, slot = "skill", coeff = coeff, knockKind = kind, thrownObject = true }, basic
end
function CombatService.brawlCands(hero: any, robotsOnly: boolean?): { any }
	local list = cands(hero)
	if robotsOnly then
		for i = #list, 1, -1 do
			if list[i].hero or list[i].copy then
				table.remove(list, i)
			end
		end
	end
	return list
end
function CombatService.strikeIds(
	hero: any,
	ids: { number },
	coeff: number,
	from: Vector3,
	kind: string?,
	pvpCoeff: number?
): number
	local want: { [number]: boolean } = {}
	for _, id in ids do
		want[id] = true
	end
	local eff, basic = brawlEff(hero, coeff, kind)
	local n = 0
	local r = nil
	for _, c in cands(hero) do
		if want[c.id] then
			want[c.id] = nil
			local at = Vector3.new(c.x, c.y, c.z)
			if not r then
				r = record(hero, basic.num, 0, K.END, at, flatDir(at - from))
				r.c, r.r = at, 3
			end
			applyHit(
				hero,
				eff,
				r,
				c,
				if c.hero then coeff * (pvpCoeff or 1) else coeff,
				true,
				from,
				flatDir(at - from)
			)
			n += 1
		end
	end
	gainFor(hero, eff, n)
	return n
end
function CombatService.strikeArea(
	hero: any,
	center: Vector3,
	radius: number,
	coeff: number,
	kind: string?,
	struct: number?,
	except: number?,
	robotsOnly: boolean?
): number
	local eff, basic = brawlEff(hero, coeff, kind)
	local r = record(hero, basic.num, 0, K.LAND, center, Vector3.new(0, -1, 0))
	r.c, r.r = center, radius
	local n = 0
	for _, c in CastPlan.area(center.X, center.Y, center.Z, radius, cands(hero), los) do
		if c.id ~= except and not (robotsOnly and (c.hero or c.copy)) then
			applyHit(hero, eff, r, c, coeff, true, center, flatDir(Vector3.new(c.x, c.y, c.z) - center))
			n += 1
		end
	end
	gainFor(hero, eff, n)
	if struct and struct > 0 then
		eff.structDmg = struct
		structural(eff, center, radius, 1, hero)
	end
	return n
end
-- What a line from `from` meets first: studs along dir to a wall, at most `max`
function CombatService.clearTo(from: Vector3, dir: Vector3, max: number): number
	return world.rayDist(from.X, from.Y, from.Z, dir.X, dir.Y, dir.Z, max)
end
-- A robot brought down by a scene of its own (a finisher): the kill's meter, Mastery, badges and pay as any other
function CombatService.finishRobot(hero: any, id: number, extraMeter: number?): boolean
	local e = EnemyService.get(id)
	if not e or not e.alive then
		return false
	end
	e.hitLife = nil
	e.shieldUntil = 0
	local killed, dead = EnemyService.damage(id, math.huge, hero.id, nil)
	if killed and dead then
		fightMeter(hero, "kill", 1 + (extraMeter or 0))
		CombatService.Killed:Fire(hero, dead)
	end
	return killed
end

-- ThrowService sets this: Lift and Throw with no robot in its grip lifts the nearest world thing (any weight,
-- Config.Throw.titan.reach) and flies it to the landing; returns true when it took one
CombatService.titanLift = nil :: ((any, Vector3, Vector3, number) -> boolean)?
-- ThrowService sets this: Tendril Grab with no robot on it snatches the nearest car or prop within reach of `at`
-- into the hands (Morph, 2026-11-21); true when it took one
CombatService.yankHook = nil :: ((any, Vector3, number) -> boolean)?
-- ThrowService sets these (Magnetism, 2026-11-21): Attract with no robot pulls the nearest street thing in the cone
-- into the hands; Repel Wave hurls up to n of them down the aim (how many flew); Iron Maelstrom drags up to n into
-- the ball over `hold` s and drops them on the centre (how many it took)
CombatService.magnetPull = nil :: ((any, Vector3, Vector3, number, number) -> boolean)?
CombatService.magnetFling = nil :: ((any, Vector3, Vector3, number, number, number) -> number)?
CombatService.magnetVortex = nil :: ((any, Vector3, number, number, number, Vector3?) -> number)?
-- ThrowService sets this: is a car (a vehicle throwable) within `reach` of the point? (Material Skin, Mimic 2026-11-21)
CombatService.carNearHook = nil :: ((Vector3, number) -> boolean)?
-- StealthService sets these (Robot Guise, Mimic 2026-11-21): start a guise (the row, the copied robot's kind, its
-- seconds), and break it (why); guiseBreak returns the guise row when the hero was in one
CombatService.guiseStart = nil :: ((any, any, string, number) -> ())?
CombatService.guiseBreak = nil :: ((any, string) -> any?)?
-- ThrowService sets this (Energy, 2026-11-21): Primed Pitch charges the nearest car or prop by the hero and flies it
-- to `to` over `delay` s (glowing on every device); true when it took one
CombatService.primeHook = nil :: ((any, Vector3, Vector3, number) -> boolean)?

function CombatService.fieldCount(): number
	return #fields
end

-- Soul Harvest (Soul, the rework 2026-11-21): a robot a harvesting hero brings down gives up its core, which flies
-- into that hero and every hero round it (FlagService.canSupport) and heals them `value` of their max health (a
-- shield too with Reaper's Due), at most harvestMax robots a cast. Devices draw the cores flying (an END record at
-- the robot with r.x = HARVEST_MARK, r.p the hero it flew to; Fx.SoulFx).
local HARVEST_MARK = -3
local HARVEST_ROW = A.list.GuardianShield
local function harvestKill(hero: any, e: any)
	local hv = hero.harvest
	local now = os.clock()
	if not hv or now > hv.untilT or hv.left <= 0 or not hero.alive then
		return
	end
	local st = Status.get(hero.status, "harvest", now)
	local value = if st then st.value else 0
	if value <= 0 then
		return
	end
	hv.left -= 1
	local pos = HeroService.position(hero)
	if not pos then
		return
	end
	local at = Vector3.new(e.x, e.y, e.z)
	local r = record(hero, HARVEST_ROW.num, 0, K.END, at, Vector3.new(0, 1, 0))
	r.c, r.r, r.x, r.p = at, 4, HARVEST_MARK, hero.id
	for _, h in heroesNear(pos, HARVEST_ROW.radius or 20, hero) do
		local amount = SoulRules.harvestHeal(h.maxHealth, value, 1)
			* (if h ~= hero then supportMult(hero) else 1)
		local given = HeroService.heal(h, amount)
		if hv.shield then
			local pts = math.floor(h.maxHealth * hv.shield + 0.5)
			HeroService.buff(h, "shield", pts, 4)
			given += pts
		end
		HeroService.sendStatus(h)
		if h ~= hero and given > 0 then
			HeroService.Supported:Fire(hero, given)
		end
	end
end

-- (polish pass 3, 2026-11-23) Downed or defeated: everything the hero was holding stops now and is told to every
-- device: a channel, a held beam or breath, a wind-up on its way, a charge's glow and slow, a ride (its board and the
-- Ride attribute), a form (the body back to its size). What followed the hero ends in stepFields.
function CombatService.heroDown(hero: any)
	endChannel(hero)
	hero.channel = nil
	CombatService.endSweep(hero, false)
	local w = hero.windup
	if w then
		hero.windup.cancelled = true
		hero.windup = nil
		-- (polish pass 17) a wind-up the Downed cut (a super going off as the hero fell) costs what an interrupt costs
		-- (GuardMath.refund of its cooldown), not the whole cooldown; the device's sweep is told (CooldownCut)
		local now = os.clock()
		if now < w.untilT then
			local keep = GuardMath.refund(Config.Guard, w.full)
			local left = Cooldowns.left(hero.cooldowns, w.id, now)
			if left > keep then
				Cooldowns.reduce(hero.cooldowns, w.id, left - keep)
				if hero.player then
					Net.fire("CooldownCut", hero.player, w.num, left - keep)
				end
			end
		end
	end
	-- (polish pass 17) Downed or defeated ends an Awakening (its aura, form and power stayed on the kneeling hero and
	-- came back with the new body after a respawn)
	HeroService.endAwakening(hero)
	if hero.chargeAt and next(hero.chargeAt) then
		table.clear(hero.chargeAt)
		CombatService.chargeEnded(hero)
	end
	hero.rideToken = nil
	Status.remove(hero.status, "ride")
	if hero.player and hero.player:GetAttribute("Ride") then
		hero.player:SetAttribute("Ride", nil)
	end
	HeroService.endForm(hero)
end

-- (polish pass 16) a server move (a mission pocket, a task force leg, the HQ, a fall's set-down): what the hero was
-- holding stops where it was. A channel, a held beam or breath or a wind-up kept hitting from the new spot (a Freeze
-- Beam carried into the pocket). A ride and a form are kept: they go with the body.
function CombatService.serverMoved(hero: any)
	if hero.channel then
		endChannel(hero)
	end
	if hero.sweep then
		CombatService.endSweep(hero, false)
	end
	if hero.windup then
		hero.windup.cancelled = true
		hero.windup = nil
	end
end

function CombatService.init()
	CombatService.Killed:Connect(harvestKill)
	-- Echo Shot (Mimic, 2026-11-21): every hit a hero takes is remembered as its family (a robot's by its brain and
	-- whether it was a melee blow, a boss's a blast, a rival's by its move's shape and its path's colour; a weapon
	-- move's colour is never copied)
	HeroService.echoHook = function(hero: any, source: any)
		local fam: string?
		local set: string? = nil
		if source.boss then
			fam = "blast"
		elseif source.enemy then
			local e = EnemyService.get(source.enemy)
			local k = e and Config.Enemies[e.kind]
			fam = MimicRules.familyOfRobot(k and k.ai, source.melee, false)
		elseif source.pvp then
			fam = MimicRules.familyOfShape(source.shape) or "shot"
			set = if source.weapon then nil else source.set
		end
		if fam then
			hero.echo = { fam = fam, set = set, ally = false, at = os.clock() }
		end
	end
	partsFolder = Instance.new("Folder")
	partsFolder.Name = "AbilityParts"
	partsFolder.Parent = Workspace
	local city = Workspace:WaitForChild("City")
	losParams.FilterDescendantsInstances = { city }
	groundParams.FilterDescendantsInstances = { city, Workspace.Terrain }
	landParams.FilterDescendantsInstances = { city, Workspace.Terrain }
	Net.on(
		"CombatUse",
		function(player, num: number, aim: Vector3, hint: number, seq: number, charge: number?, step: number?)
			local hero = HeroService.get(player)
			if not hero then
				return
			end
			local t0 = os.clock()
			CombatService.use(hero, num, aim, hint, seq, player:GetNetworkPing(), charge, step)
			PerfMonitor.add("combat", (os.clock() - t0) * 1000)
		end
	)
	-- dash-in strike (2026-12-16, the Storm-style fight): a melee basic lunges to a locked robot; the move is granted
	-- only toward a live robot within the lunge's reach (never a player), at most once every gap s
	Net.on("CombatLunge", function(player, id: number)
		local hero = HeroService.get(player)
		local root = hero and HeroService.rootPart(hero)
		local e = EnemyService.get(id)
		if not hero or not root or not e or not hero.alive or hero.downed or HeroService.disabled(hero) then
			return
		end
		if (e.health or 0) <= 0 then
			return
		end
		local L = Config.Combat.lock.duel.lunge
		local now = os.clock()
		local dist = (Vector3.new(e.x, e.y, e.z) - root.Position).Magnitude
		local r = root.Position
		if
			LockRules.lungeOk(L, dist, now - (hero.lungeAt or -math.huge))
			and los(r.X, r.Y + 1.5, r.Z, e.x, e.y + 1.5, e.z) -- never through a wall
		then
			hero.lungeAt = now
			MoveGuard.grant(hero, dist + L.slack)
		end
	end)
	-- hold to charge: the server times the hold from the press
	Net.on("CombatCharge", function(player, num: number)
		local hero = HeroService.get(player)
		local row = A.byNum[num]
		if hero and row and ChargeRules.chargeable(row) and slotOf(hero, row.id) then
			hero.chargeAt = hero.chargeAt or {}
			local at = os.clock()
			hero.chargeAt[num] = at
			if ChargeRules.power(row) and not BlockService.blocking(hero) then
				-- H2: a charge-up power: the glow others see (the Charging attribute) and the 60% slow
				player:SetAttribute("Charging", num)
				HeroService.applyWalkSpeed(hero)
				task.delay(C.charge.maxHold + 0.5, function()
					if hero.chargeAt and hero.chargeAt[num] == at then
						hero.chargeAt[num] = nil
						CombatService.chargeEnded(hero)
					end
				end)
			end
		end
	end)
	BlockService.chargeCut = CombatService.chargeEnded
	ImpactService.dropHit = CombatService.dropHit -- a drop onto a roof hits the robots round it
	-- H2: charging a charge-up power slows the hero (HeroService.speedMult)
	HeroService.speedHooks.charge = function(hero: any): number
		return if CombatService.chargingPower(hero) then C.charge.powerSlow else 1
	end
	-- Leaping (nate 2026-11-16): the ground pound lands as a burst; the server checks the mobility, the
	-- cooldown and that the hero really fell (MoveGuard.dropped)
	local poundAt: { [number]: number } = {}
	Net.on("MovePound", function(player)
		local hero = HeroService.get(player)
		if not hero or not hero.alive or hero.mobility ~= "leap" then
			return
		end
		local m = HeroService.moveConfig(hero).mobility.leap -- side-content: the trained ranks (a wider pound)
		local now = os.clock()
		if now < (poundAt[hero.id] or 0) then
			return
		end
		if MoveGuard.dropped(hero, 1.5) < m.pound.minFall then
			return
		end
		local pos = HeroService.position(hero)
		if pos then
			poundAt[hero.id] = now + m.pound.cooldown
			local radius = if hero.level >= m.up.poundLevel then m.up.poundRadius else m.pound.radius
			CombatService.burst(hero, pos - Vector3.new(0, 2, 0), radius, m.pound.coeff)
			-- the pound breaks what it lands on and next to (2026-11-19: it broke nothing before); never in a safe area
			if not FlagService.safe(hero) and not hero.scene then
				BuildingService.hit(pos - Vector3.new(0, 2, 0), radius, C.impact.pound, 1, hero.phase)
				VehicleService.hit(pos, radius)
			end
		end
	end)
	Net.on("CombatCancel", function(player, seq: number)
		local hero = HeroService.get(player)
		if hero and hero.channel and hero.channel.seq == seq then
			endChannel(hero)
		end
		if hero and hero.sweep and hero.sweep.seq == seq then
			CombatService.endSweep(hero, false) -- a held beam or breath: the key came up
		end
	end)
	-- a held beam or breath follows the caster's camera (Config.Combat.sweep.aimRate a second at most)
	Net.on("CombatAim", function(player, seq: number, aim: Vector3)
		local hero = HeroService.get(player)
		if hero then
			CombatService.steerSweep(hero, seq, aim)
		end
	end)
	HeroService.Parried:Connect(riposte)
	HeroService.Reflected:Connect(function(hero: any, enemyId: number, amount: number)
		local pos = HeroService.position(hero)
		if pos and EnemyService.alive(enemyId) then
			EnemyService.damage(enemyId, amount, hero.id, pos)
		end
	end)
	HeroService.Defeated:Connect(function(hero)
		CombatService.heroDown(hero)
	end)
	HeroService.cutChannel = endChannel -- a stun on a hero ends its channel, and its devices are told
	-- a hero who leaves takes their fields, links, raft and pound timer along (nothing ticks for a gone hero)
	HeroService.Removed:Connect(function(hero)
		for i = #fields, 1, -1 do
			if fields[i].hero == hero then
				table.remove(fields, i)
			end
		end
		for id, g in links do
			if g.hero == hero then
				links[id] = nil
			end
		end
		raftUntil[hero.id] = nil
		poundAt[hero.id] = nil
		hero.sweep = nil
		for id, b in burns do
			if b.hero == hero then
				burns[id] = nil
			end
		end
		for id, f in frozen do
			if f.hero == hero then
				frozen[id] = nil
			end
		end
	end)
	PerfMonitor.watch("fields", function()
		return #fields
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("CombatService", function(dt)
		local t0 = os.clock()
		stepTimers(t0)
		stepChannels(t0)
		stepSweeps(t0)
		stepFields(t0)
		stepTrails(t0)
		sweepStale(t0)
		PerfMonitor.add("combat", (os.clock() - t0) * 1000)
		acc += dt
		if acc >= 1 / C.resultRate then
			acc = 0
			local t1 = os.clock()
			flush()
			PerfMonitor.add("replication", (os.clock() - t1) * 1000)
		end
	end))
end

return CombatService
