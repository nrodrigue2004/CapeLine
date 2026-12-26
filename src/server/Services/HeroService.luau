-- HeroService: one Hero record per player, and per load-test bot (spec: Stats, Classes, Loadout rules).
-- The hero's level, class, power set, movement styles, ranks, loadout, cooldowns, buffs, Awakening meter and
-- health live here on the server; the client gets a copy through HeroState (rare changes), HeroStatus
-- (buffs and the meter, on change) and player attributes (what other players draw). Saves arrive in M3, so
-- every hero starts at level 1 for now.
-- Every hit on a hero goes through HeroService.damage: parry, class and buff mitigation, Anchor, shields.
-- M8: a player's PvE defeat goes to DeathService first (HeroService.downHandler: the Downed state); PvP
-- hits carry source.pvp. Crowd control on heroes (PvP stuns, roots, slows) lives in hero.status too and
-- rides HeroStatus to the owner, whose movement obeys it. Each hero has a PvP slot: its combat id is
-- HeroService.PVP_BASE + slot (CombatService targets flagged heroes by it).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Formulas = require(Shared:WaitForChild("Formulas"))
local SidekickRules = require(Shared:WaitForChild("SidekickRules"))
local RogueRules = require(Shared:WaitForChild("RogueRules")) -- decoy caps (the Rogue rework, 2026-11-21)
local Cooldowns = require(Shared:WaitForChild("Cooldowns"))
local HitFeel = require(Shared:WaitForChild("HitFeel")) -- the hurt grace (EL 839)
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local Status = require(Shared:WaitForChild("Status"))
local ShiftRules = require(Shared:WaitForChild("ShiftRules"))
local PhaseRules = require(Shared:WaitForChild("PhaseRules"))
local Awakening = require(Shared:WaitForChild("Awakening"))
local AbilityRules = require(Shared:WaitForChild("AbilityRules"))
local MoveRanks = require(Shared:WaitForChild("MoveRanks"))
local LabRules = require(Shared:WaitForChild("LabRules"))
local EyeBeams = require(Shared:WaitForChild("EyeBeams"))
local RageRules = require(Shared:WaitForChild("RageRules"))
local EnergyRules = require(Shared:WaitForChild("EnergyRules")) -- Kinetic Sink's store (Energy, 2026-11-21)
local PassRules = require(Shared:WaitForChild("PassRules")) -- the Hero Pass paths a player claimed (Gale, 2026-11-23)
local PvpRules = require(Shared:WaitForChild("PvpRules")) -- (polish pass 38) the revive and respawn grace (graceOn)
local GearMath = require(Shared:WaitForChild("GearMath")) -- (polish pass 39) the Steady Beam perk (steadyKeep)

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)

local HeroService = {}

export type Hero = {
	id: number,
	player: Player?,
	bot: any?,
	name: string,
	brawl: string?, -- (2026-12-25, BrawlKit) held in a scene: a finisher, a clash, thrown by a friend
	brawlUntil: number?,
	brawlSafe: number?, -- nothing hurts them until then
	lastBlow: { share: number, source: any, at: number }?, -- RagdollService: how a beaten hero is thrown
	level: number,
	side: string, -- "hero" (the Vigil) or "villain" (the Dread Syndicate)
	classId: string, -- the archetype (Elemental, Rogue, Powerhouse, Mystic)
	mobility: string, -- flight, speed, leap, acrobat, swing (Config.Move.mobility)
	mobRanks: { number }, -- side-content: each pick's trained rank (Config.Move.mobilityOrder; Shared.MoveRanks)
	mobMoves: { number }, -- the move picked at each pick's choice ranks (Shared.MoveRanks.slotOf; nate 2026-11-20)
	graceUntil: number?, -- hit feel (EL 839): after a heavy robot or boss hit, more of them do less until then
	reviveSafeUntil: number?, -- (polish pass) robot and boss hits miss until then (a just-revived hero: DeathService)
	reviveSafeFrom: number?, -- (polish pass 38) when that grace began: a cast or throw after it ends it
	evadeAt: number?, -- hit feel (EL 839): the last slide or roll dodge window (MoveEvade, MoveGuard)
	dodgeUntil: number?, -- move-2: an Acrobat's flip makes attacks miss until then (MoveGuard's MoveFlip)
	flipAt: number?, -- when its last flip was taken (the cooldown on the server's clock)
	formToken: number?,
	form: string?, -- the form on now (setForm) and when it ends
	formUntil: number?,
	formStruct: number?, -- a giant's structure damage multiplier (Grow's giantStruct)
	adaptUntil: number?, -- the Shapeshifter's Adapt window
	formScale: number?, -- the body's scale the form set (setForm)
	formEff: any?, -- the Morph move that started the form (its capstones count for the form's basic)
	setId: string,
	fxStyle: string, -- "Comic" or "Anime": how this hero's powers look to everyone
	beamFrom: number, -- eye beams (2026-11-21, Shared.EyeBeams): 0 the hands, 1 the eyes (a look only)
	rage: RageRules.Meter, -- the Rage Legendary perk's meter (2026-11-21; PerkService drains it and shows it)
	kinetic: EnergyRules.Store?, -- Kinetic Sink's open store (Energy, 2026-11-21; CombatService opens and releases it)
	overcharge: EnergyRules.Over?, -- Burn Bright (Energy): basic hits detonate until untilT (CombatService)
	paths: { [string]: boolean }?, -- the Hero Pass paths this player claimed (Gale, 2026-11-23; PassRules.ownedPaths)
	startSet: string?, -- the creator's starting set (Volt or Blade), open from level 1 (M9)
	styles: { [string]: boolean },
	loadout: AbilityRules.Loadout,
	loadouts: { AbilityRules.Loadout }, -- 2 slots; the second opens at level 15
	loadoutIndex: number,
	ranks: { [string]: number },
	mods: { [string]: number },
	bonusPoints: number, -- story Skill Points (Act 1 choices, M7)
	credits: number, -- M3 brings the real wallet
	respecAt: number,
	cooldowns: Cooldowns.Book,
	recast: AbilityRules.RecastState,
	status: Status.Book, -- buffs on the hero
	meter: Awakening.Meter,
	meterAt: number?, -- (polish pass 41) the last hit on a real foe: the meter fills only near it (CombatService.fightMeter)
	combo: { at: number, step: number }, -- Punch Combo and Blade Slash strings
	held: string, -- "power" or "weapon"
	weapon: number, -- the carried weapon (Config.Weapons)
	weaponMastery: number, -- its Mastery points
	channel: any?, -- Freeze Beam or Thousand Cuts running
	lastCast: number,
	travelCast: number?, -- lastCast, when that cast was a travel power (MoveGuard: no fight in it, 2026-12-25)
	paceUntil: number?, -- a trial or a race keeps the control speeds until then (MoveGuard.holdPace, 2026-12-25)
	loudAt: number?, -- (polish pass 35) a mobility move's or perk burst's hit (StealthService: loud, breaks the cloak)
	health: number,
	maxHealth: number,
	alive: boolean,
	lastDamaged: number,
	hitCount: number, -- Blaster Overcharge: every 5th hit
	god: boolean,
	meterDirty: boolean?,
	-- M3: saved progress and gear
	xp: number,
	loaded: boolean, -- the profile has been applied (until then nothing is written back)
	stats: { [string]: number }, -- Might, Vitality, Focus, Precision, Resolve from gear
	gearScore: number,
	setDamage: { [string]: number }, -- power set -> 2-piece damage bonus
	gearMods: { [string]: { any } }, -- ability id -> 4-piece set changes
	perks: { [string]: boolean },
	gadget: string?,
	luckyCount: number, -- Lucky Strike: every 8th hit
	traveling: boolean, -- on a fast-travel flight: untargetable (BeaconService)
	creatorSafe: number?, -- (EL 893) god mode in the character creator until this os.clock() (CreatorService.open)
	travelRoute: { from: Vector3, to: Vector3 }?, -- the fast-travel arc it flies (MoveGuard; gap polish 2026-11-19)
	placedAt: number?, -- when SafehouseService.place last moved the body (a fast travel in the air does not land)
	raise: number?, -- H4: a sidekick's level inside a mission pocket (MissionService.setRaise)
	carry: any?, -- H3: what the hero holds overhead (ThrowService)
	safehouse: number?, -- the safehouse the hero stands in (SafehouseService)
	secondWindAt: number, -- Second Wind ready again (os.clock)
	floor: number?, -- lore step 3: the prologue's fight never takes health below this share
	scene: string?, -- "opening" or "mission": in a story scene (no incidents, contracts or world events)
	phase: number?, -- a private mission run's phase (PhaseService; Shared.PhaseRules): its robots, targets and pieces only
	downed: boolean?, -- M8: Downed (PvE health hit 0): crawling, waiting for a revive
	pvpSlot: number, -- M8: combat id PVP_BASE + slot when flagged heroes are targets
	lab: LabRules.Lab?, -- Studio's Test Lab (DevService): the session's lab build; the save keeps lab.home
}

local heroes: { [number]: Hero } = {}
local byPlayer: { [Player]: Hero } = {}
local bySlot: { [number]: Hero } = {}

HeroService.PVP_BASE = 65000 -- hero combat ids: above every robot (EnemySim) and target (50,000+) id
HeroService.MAX_SLOTS = 500

local function freeSlot(): number
	for i = 1, HeroService.MAX_SLOTS do
		if not bySlot[i] then
			return i
		end
	end
	return 0
end

-- The hero behind a combat id (PVP_BASE + slot), or nil
function HeroService.bySlot(combatId: number): Hero?
	return bySlot[combatId - HeroService.PVP_BASE]
end

-- DeathService: called when a player's health hits 0 from a PvE hit; returns true when it took over (Downed)
HeroService.downHandler = nil :: ((Hero, any?) -> boolean)?
-- DeathService: called when a player's humanoid dies outside the game's rules (Reset, the void); returns true
-- when it took over (Reset while Downed is Give Up, a Reset mid PvP fight is that defeat)
HeroService.resetHandler = nil :: ((Hero) -> boolean)?

HeroService.Spawned = Signal.new() -- (hero) a player's character spawned or respawned
HeroService.Defeated = Signal.new() -- (hero, source)
HeroService.Removed = Signal.new() -- (hero)
-- Hero MMO features: BlockService resolves blocks on hits (amount in, amount out) and the movement
-- scales (blocking, charging, carrying) each return a multiplier
HeroService.guardHook = nil :: ((any, number, any?) -> number)?
HeroService.speedHooks = {} :: { [string]: (any) -> number }
-- CombatService sets this: end a hero's channel and tell every device (polish pass 3)
HeroService.cutChannel = nil :: ((any) -> ())?
HeroService.Parried = Signal.new() -- (hero, source) a hit was turned aside by Parry Stance
HeroService.Dodged = Signal.new() -- (hero, source) a hit missed an Acrobat mid-flip (move-2)
-- (2026-12-18) is this hero holding BLOCK (BlockService sets it; the duel brain reads it)
HeroService.blockingHook = nil :: ((any) -> boolean)?
HeroService.Reflected = Signal.new() -- (hero, enemyId, amount) Thorns sends part of a robot's hit back
HeroService.Awakened = Signal.new() -- (hero)
HeroService.SecondWind = Signal.new() -- (hero) the Second Wind perk saved this hero
HeroService.RageFull = Signal.new() -- (hero) the Rage perk's meter just filled (2026-11-21; PerkService)
HeroService.Leveled = Signal.new() -- (hero, gained)
HeroService.Supported = Signal.new() -- (hero, points) this hero healed or shielded an ally (boss support)

-- The hero's movement style: its one mobility (nate 2026-11-16); Studio can open flight for every hero
local function stylesFor(mobility: string): { [string]: boolean }
	local s = { [mobility] = true }
	if Config.Dev.unlockAllStyles then
		s.flight = true
	end
	return s
end

local function newHero(id: number, name: string, player: Player?, bot: any?): Hero
	local level = 1
	local classId = Config.Classes.default
	local maxHealth = Formulas.health(Config, level, 0, classId)
	local ranks, loadout = AbilityRules.starter(Config, "Volt")
	return {
		id = id,
		player = player,
		bot = bot,
		name = name,
		level = level,
		side = "hero",
		classId = classId,
		setId = "Volt",
		fxStyle = "Comic",
		beamFrom = 0,
		rage = RageRules.new(),
		mobility = "flight",
		mobRanks = { 0, 0, 0, 0, 0 },
		mobMoves = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
		styles = stylesFor("flight"),
		loadout = loadout,
		loadouts = { loadout, table.clone(loadout) },
		loadoutIndex = 1,
		ranks = ranks,
		mods = {},
		bonusPoints = 0,
		credits = 0,
		respecAt = 0,
		cooldowns = Cooldowns.new(),
		recast = {},
		status = Status.new(),
		meter = Awakening.new(),
		combo = { at = 0, step = 0 },
		held = "power", -- "power" or "weapon" (key 1 or 2; WeaponService)
		weapon = Config.Weapons.defaultWeapon, -- the carried weapon (WeaponService loads it from the save)
		weaponMastery = 0, -- the carried weapon's Mastery points
		channel = nil,
		lastCast = 0,
		health = maxHealth,
		maxHealth = maxHealth,
		alive = true,
		lastDamaged = 0,
		hitCount = 0,
		god = false,
		xp = 0,
		loaded = false,
		stats = { Might = 0, Vitality = 0, Focus = 0, Precision = 0, Resolve = 0 },
		gearScore = 0,
		setDamage = {},
		gearMods = {},
		perks = {},
		gadget = nil,
		luckyCount = 0,
		traveling = false,
		safehouse = nil,
		secondWindAt = 0,
		downed = nil,
		pvpSlot = 0,
	}
end

local function takeSlot(hero: Hero)
	local slot = freeSlot()
	hero.pvpSlot = slot
	if slot > 0 then
		bySlot[slot] = hero
	end
end

-- Might from Shared Spark: 10% of the Might of each ally within 20 studs who wears it
local function sharedMight(hero: Hero): number
	local perk = Config.Gear.perks.SharedSpark
	-- (polish pass 32, perf) this hero's own position is read only once another hero with the perk is found: Power is
	-- worked out on every hit and almost nobody wears Shared Spark (the same sum: no body, no share)
	local pos: Vector3? = nil
	local extra = 0
	for _, other in heroes do
		if other ~= hero and other.perks.SharedSpark and other.alive then
			if not pos then
				pos = HeroService.position(hero)
				if not pos then
					return 0
				end
			end
			local p = HeroService.position(other)
			if p and (p - (pos :: Vector3)).Magnitude <= perk.radius then
				extra += other.stats.Might * perk.share
			end
		end
	end
	return extra
end

-- Power with gear Might, Shared Spark and buffs (Rally Roar +10%)
-- H4: the level stats use: a sidekick's raise inside a mission pocket, else the real level
function HeroService.statLevel(hero: Hero): number
	return SidekickRules.level(hero.level, hero.raise, hero.scene == "mission")
end

function HeroService.power(hero: Hero): number
	local base = Formulas.power(Config, HeroService.statLevel(hero), hero.stats.Might + sharedMight(hero))
	return base * (1 + Status.value(hero.status, "power", os.clock(), 0))
end

-- An ability's numbers for this hero: ranks, mod pick and gear set changes
function HeroService.effective(hero: Hero, id: string): { [string]: any }
	return AbilityRules.effective(Config, id, hero.ranks[id] or 1, hero.mods[id], hero.gearMods[id])
end

-- Run speed multiplier: Speedster +10%, Weightless +30%
function HeroService.speedMult(hero: Hero): number
	local class = Config.Classes[hero.classId]
	local now = os.clock()
	if Status.has(hero.status, "stun", now) or Status.has(hero.status, "root", now) then
		return 0
	end
	local slow = Status.get(hero.status, "slow", now)
	local extra = 1
	for _, fn in HeroService.speedHooks do
		extra *= fn(hero) -- Hero MMO features: blocking, charging, carrying
	end
	return (1 + (class.moveSpeed or 0))
		* (1 + Status.value(hero.status, "speed", now, 0))
		* (if slow then slow.value else 1)
		* extra
end

-- (polish pass 39) the Steady Beam perk: this hero's channel or held beam runs on through a stun, knockup or float (not
-- Downed). CombatService's channel and sweep steps ask this before ending one on HeroService.disabled.
function HeroService.steady(hero: Hero): boolean
	return hero.alive and not hero.downed and GearMath.steadyKeep(Config, hero.perks, false) > 0
end

-- (polish pass 39) a stun, knockup or float landed on a Steady Beam hero: keep `keep` of the channel's ticks and the held
-- beam's time left (1 against robots; PvP's half cuts half of what is left)
local function steadyCut(hero: Hero, keep: number)
	if keep >= 1 then
		return
	end
	local ch = (hero :: any).channel
	if ch and ch.ticksLeft then
		ch.ticksLeft = math.max(1, math.floor(ch.ticksLeft * keep + 0.5))
	end
	local sw = (hero :: any).sweep
	if sw and sw.untilT then
		local now = os.clock()
		sw.untilT = now + math.max(0, sw.untilT - now) * keep
	end
end

-- Crowd control on a hero (PvP): Resolve shortens it (at its PvP quarter), stuns and roots have
-- diminishing returns. Returns the seconds applied. pvp (polish pass 39): another hero's hit (the Steady Beam perk
-- counts half there).
function HeroService.cc(
	hero: Hero,
	kind: string,
	duration: number,
	value: number?,
	resist: number?,
	pvp: boolean?
): number
	if not hero.alive then
		return 0
	end
	local now = os.clock()
	local applied = Status.apply(
		hero.status,
		kind,
		duration,
		now,
		-- (polish pass 24) Config.Pvp.dr: its window, immunity and families (a stun, a float and a knockup share one)
		{ value = value, resist = resist, pvp = true, dr = Config.Pvp.dr }
	)
	if applied > 0 then
		local holds = kind == "stun" or kind == "knockup" or kind == "float"
		local keep = if holds then GearMath.steadyKeep(Config, hero.perks, pvp) else 0
		if keep > 0 then
			steadyCut(hero, keep) -- (polish pass 39) Steady Beam: the channel runs on (CombatService asks steady)
		elseif kind == "stun" then
			-- (polish pass 3) CombatService tells every device the beam stopped (its END mark)
			if HeroService.cutChannel then
				HeroService.cutChannel(hero)
			end
			hero.channel = nil
		end
		HeroService.applyWalkSpeed(hero)
		task.delay(applied + 0.05, function()
			if heroes[hero.id] == hero then
				HeroService.applyWalkSpeed(hero)
				HeroService.sendStatus(hero)
			end
		end)
		HeroService.sendStatus(hero)
	end
	return applied
end

-- Stunned, lifted or Downed: no casting
function HeroService.disabled(hero: Hero): boolean
	local now = os.clock()
	return hero.downed == true
		or hero.brawl ~= nil -- (2026-12-25) in a finisher, a clash, or thrown by a friend (BrawlKit)
		or Status.has(hero.status, "stun", now)
		or Status.has(hero.status, "knockup", now)
		or Status.has(hero.status, "float", now)
end

function HeroService.awakened(hero: Hero): boolean
	return Awakening.active(hero.meter, os.clock())
end

function HeroService.inCombat(hero: Hero): boolean
	local now = os.clock()
	return now - hero.lastDamaged < Config.Combat.outOfCombat
		or now - hero.lastCast < Config.Combat.outOfCombat
end

function HeroService.pointsLeft(hero: Hero): number
	return AbilityRules.pointsEarned(Config, hero.level, hero.bonusPoints)
		- AbilityRules.pointsSpent(Config, hero.ranks, hero.startSet)
end

function HeroService.get(player: Player): Hero?
	return byPlayer[player]
end

function HeroService.byId(id: number): Hero?
	return heroes[id]
end

function HeroService.all(): { [number]: Hero }
	return heroes
end

local function humanoidOf(hero: Hero): Humanoid?
	local player = hero.player
	local char = player and player.Character
	return char and char:FindFirstChildOfClass("Humanoid")
end

function HeroService.rootPart(hero: Hero): BasePart?
	local player = hero.player
	local char = player and player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- World position, or nil when the hero has no body right now
function HeroService.position(hero: Hero): Vector3?
	if hero.bot then
		return hero.bot.position
	end
	local root = HeroService.rootPart(hero)
	return root and root.Position
end

function HeroService.sendState(hero: Hero)
	local player = hero.player
	if not player then
		return
	end
	player:SetAttribute("Level", hero.level)
	player:SetAttribute("Class", hero.classId)
	player:SetAttribute("Mobility", hero.mobility)
	player:SetAttribute("PowerSet", hero.setId)
	player:SetAttribute("FxStyle", hero.fxStyle)
	player:SetAttribute("BeamFrom", hero.beamFrom) -- eye beams: other devices draw this hero's beams from its eyes
	player:SetAttribute("Side", hero.side)
	Net.fire("HeroState", player, {
		level = hero.level,
		side = hero.side,
		classId = hero.classId,
		setId = hero.setId,
		fxStyle = hero.fxStyle,
		beamFrom = hero.beamFrom,
		startSet = hero.startSet,
		mobility = hero.mobility,
		mobRanks = hero.mobRanks,
		mobMoves = hero.mobMoves,
		power = HeroService.power(hero),
		maxHealth = hero.maxHealth,
		styles = hero.styles,
		loadout = hero.loadout,
		loadouts = hero.loadouts,
		loadoutIndex = hero.loadoutIndex,
		ranks = hero.ranks,
		mods = hero.mods,
		points = HeroService.pointsLeft(hero),
		bonusPoints = hero.bonusPoints,
		credits = hero.credits,
		respecIn = math.max(0, hero.respecAt - os.clock()),
		xp = hero.xp,
		stats = hero.stats,
		gearScore = hero.gearScore,
		gearMods = hero.gearMods,
		perks = hero.perks,
		gadget = hero.gadget,
		held = hero.held,
		weapon = hero.weapon,
		weaponMastery = hero.weaponMastery,
		paths = hero.paths or {}, -- the Hero Pass paths claimed (2026-11-23; the creator and POWERS screens show the rest locked)
		lab = LabRules.view(hero.lab, hero.god), -- Studio's Test Lab switches (always a table: the merge clears it)
	})
end

-- Buff bits for the Aura attribute (other players draw these on the hero)
local AURA = {
	shield = 1,
	mitigation = 2,
	attackSpeed = 4,
	power = 8,
	speed = 16,
	parry = 32,
	resist = 64,
	zeroG = 128,
	ride = 256, -- a travel power (Rock Ride, Wave Surf, Hoverboard...): value = its speed cap
	hidden = 512, -- Smoke Bomb, Shadow Step: robots lose the hero
	ironhide = 1024, -- Iron Hide: damage taken turns into shield
	form = 2048, -- a transformation (Grow, Mech Suit, Titan Form, Siege Mode): value = scale
	evade = 8192, -- Shrink's tiny form: value = the share of attacks that miss
	regen = 16384, -- Wild Mend: value = the share of max health healed a second
	bark = 32768, -- Heartwood Bloom (Nature, 2026-11-21): bark armour, value = the share less damage taken
	slip = 4096, -- Slipstream: in a flying ally's wake, value = the cruise multiplier (MoveActService)
	mirror = 65536, -- Spectral Double (Soul, the rework 2026-11-21): value = the share of each hit it copies
	harvest = 131072, -- Soul Harvest (Soul): value = the share of max health a fallen robot gives back
	swim = 262144, -- the Coilfin (Morph, 2026-11-21): value = the share faster it swims (MoveGuard's swim cap too)
	arms = 524288, -- Many Arms (Morph): value = the extra arms' punches (Fx.MorphFx draws the arms)
	guise = 1048576, -- Robot Guise (Mimic, 2026-11-21): in a robot's look (the Guise attribute names the robot)
	kinetic = 2097152, -- Kinetic Sink (Energy, 2026-11-21): the sink is open (Fx.EnergyFx draws the glow it fills)
	bright = 4194304, -- Burn Bright (Energy): basic hits detonate (Fx.EnergyFx draws the burning outline)
}
HeroService.AURA = AURA

-- Buffs, shield and the Awakening meter: to the owner (HeroStatus) and as attributes for everyone
function HeroService.sendStatus(hero: Hero)
	local now = os.clock()
	local buffs = {}
	local aura = 0
	for kind, bit in AURA do
		local e = Status.get(hero.status, kind, now)
		if e then
			buffs[kind] = { left = e.untilT - now, value = e.value }
			aura += bit
		end
	end
	local cc = {}
	for _, kind in { "stun", "root", "slow", "knockup", "float" } do
		local e = Status.get(hero.status, kind, now)
		if e then
			cc[kind] = { left = e.untilT - now, value = e.value }
		end
	end
	local awake = Awakening.active(hero.meter, now)
	local player = hero.player
	if player then
		player:SetAttribute("Aura", aura)
		player:SetAttribute("Awakened", awake)
		Net.fire("HeroStatus", player, {
			meter = hero.meter.value,
			awakeLeft = if awake then hero.meter.untilT - now else 0,
			buffs = buffs,
			cc = cc,
		})
	end
end

-- A buff on the hero. kind: shield (value = points), mitigation, attackSpeed, power, speed, parry, resist.
-- (polish pass 24) FlagService sets it: the share heals and shields keep on a hero in a PvP fight (the fight's
-- Pvp.damage scale, so a heal is worth the same share of a PvP fight as its numbers give it against robots), else 1
HeroService.pvpHealScale = nil :: ((hero: any) -> number)?

function HeroService.buff(hero: Hero, kind: string, value: number, duration: number)
	if kind == "shield" and HeroService.pvpHealScale then
		value = math.floor(value * HeroService.pvpHealScale(hero) + 0.5)
	end
	Status.apply(hero.status, kind, duration, os.clock(), { value = value })
	if kind == "speed" then
		HeroService.applyWalkSpeed(hero)
		task.delay(duration + 0.05, function()
			HeroService.applyWalkSpeed(hero)
		end)
	end
	HeroService.sendStatus(hero)
	task.delay(duration + 0.05, function()
		if heroes[hero.id] == hero then
			HeroService.sendStatus(hero)
		end
	end)
end

-- Returns the health it really gave (polish pass 20: the world boss's support counts that, not the overheal)
-- raw: (polish pass 24) a heal already in PvP terms (a drain off a PvP hit's dealt damage, Rewind's past health) skips
-- pvpHealScale
function HeroService.heal(hero: Hero, amount: number, raw: boolean?): number
	if not hero.alive then
		return 0
	end
	if not raw and HeroService.pvpHealScale then
		amount *= HeroService.pvpHealScale(hero)
	end
	local before = hero.health
	hero.health = math.min(hero.maxHealth, hero.health + amount)
	local hum = humanoidOf(hero)
	if hum then
		hum.Health = hero.health
	end
	return math.max(0, hero.health - before)
end

function HeroService.applyWalkSpeed(hero: Hero)
	local hum = humanoidOf(hero)
	if hum then
		hum.WalkSpeed = if hero.downed
			then Config.Pvp.downed.crawlSpeed
			else Config.Move.run.speed * HeroService.speedMult(hero)
	end
end

function HeroService.humanoid(hero: Hero): Humanoid?
	return humanoidOf(hero)
end

-- Add Awakening meter. kind: basicHit, skillHit, superHit, kill
function HeroService.gainMeter(hero: Hero, kind: string, count: number)
	local before = hero.meter.value
	Awakening.gain(Config, hero.meter, kind, count, os.clock())
	if hero.meter.value ~= before then
		hero.meterDirty = true
	end
end

function HeroService.awaken(hero: Hero): boolean
	-- (polish pass 17) never spent where it cannot fight: Downed (not alive), on a fast-travel flight or in the
	-- character creator (the 15 s ran out on the flight or behind the creator's screen)
	if
		not hero.alive
		or hero.downed
		or hero.traveling
		or hero.scene == "creator"
		or not Awakening.start(Config, hero.meter, os.clock())
	then
		return false
	end
	-- (polish pass 17) "skill cooldowns 35% faster" holds for the ones already running too (only casts made while
	-- awake were sped): each running skill cooldown is cut by what the faster clock saves (Awakening.cooldownCut)
	local now = os.clock()
	for id, at in hero.cooldowns.readyAt do
		local row = Config.Abilities.list[id]
		if row and row.slot ~= "super" and row.slot ~= "basic" and at > now then
			local cut = Awakening.cooldownCut(Config, at - now)
			if cut > 0 then
				Cooldowns.reduce(hero.cooldowns, id, cut)
				if hero.player then
					Net.fire("CooldownCut", hero.player, row.num, cut)
				end
			end
		end
	end
	HeroService.Awakened:Fire(hero)
	HeroService.sendStatus(hero)
	task.delay(Config.Abilities.awakening.duration + 0.05, function()
		if heroes[hero.id] == hero then
			HeroService.sendStatus(hero)
		end
	end)
	return true
end

-- (polish pass 17) end the hero's Awakening now (Downed, defeated, a slot switch): every device sees it end (the
-- Awakened attribute: the aura and the power-up form come off)
function HeroService.endAwakening(hero: Hero)
	if Awakening.stop(hero.meter, os.clock()) then
		HeroService.sendStatus(hero)
	end
end

-- Recompute health and styles after a level, class or gear change
function HeroService.refresh(hero: Hero)
	local frac = if hero.maxHealth > 0 then hero.health / hero.maxHealth else 1
	hero.maxHealth = Formulas.health(Config, HeroService.statLevel(hero), hero.stats.Vitality, hero.classId)
	hero.health = math.max(1, math.floor(hero.maxHealth * frac + 0.5))
	hero.styles = stylesFor(hero.mobility or "flight")
	local hum = humanoidOf(hero)
	if hum then
		hum.MaxHealth = hero.maxHealth
		hum.Health = hero.health
	end
	HeroService.sendState(hero)
end

-- side-content: this hero's own Config.Move (its pick's trained ranks applied; Shared.MoveRanks). The device moves
-- with the same copy, so MoveGuard's caps and the stamina mirror follow every rank.
function HeroService.moveConfig(hero: Hero): any
	local pick = hero.mobility or "flight"
	return MoveRanks.config(Config.Move, pick, MoveRanks.rankOf(Config.Move, hero.mobRanks, pick))
end

-- side-content: train the hero's current pick one rank up (MoveRanks.canTrain: in order, its level, Credits
-- through `spend`). Returns ok, the reason and the new rank.
function HeroService.trainMobility(
	hero: Hero,
	credits: number,
	spend: (number) -> boolean
): (boolean, string?, number)
	local pick = hero.mobility or "flight"
	local ok, why, rank, cost = MoveRanks.canTrain(Config.Move, hero.mobRanks, pick, hero.level, credits)
	if not ok then
		return false, why, rank
	end
	if not spend(cost) then
		return false, "credits", rank
	end
	hero.mobRanks = MoveRanks.withRank(Config.Move, hero.mobRanks, pick, rank)
	HeroService.sendState(hero)
	return true, nil, rank
end

-- The mobility upgrade rework (nate 2026-11-20): does this hero have move `id` on its current pick (trained to its
-- rank and picked)? Every move's server path asks this first.
function HeroService.hasMove(hero: Hero, id: string): boolean
	return MoveRanks.active(Config.Move, hero.mobRanks, hero.mobMoves, hero.mobility)[id] == true
end

-- Pick (or swap) the move at the current pick's choice rank: MoveRanks.canChoose (trained; a swap needs canSwap)
function HeroService.chooseMove(
	hero: Hero,
	rank: number,
	option: number,
	canSwap: boolean
): (boolean, string?)
	local pick = hero.mobility or "flight"
	local ok, why =
		MoveRanks.canChoose(Config.Move, hero.mobRanks, hero.mobMoves, pick, rank, option, canSwap)
	if not ok then
		return false, why
	end
	hero.mobMoves = MoveRanks.withChoice(Config.Move, hero.mobMoves, pick, rank, option)
	HeroService.sendState(hero)
	return true, nil
end

function HeroService.setMobility(hero: Hero, mobility: string)
	if Config.Move.mobility[mobility] then
		hero.mobility = mobility
		hero.styles = stylesFor(mobility)
		if hero.player then
			hero.player:SetAttribute("Mobility", mobility)
		end
		HeroService.sendState(hero)
	end
end

function HeroService.setClass(hero: Hero, classId: string)
	if Config.Classes[classId] then
		hero.classId = classId
		HeroService.refresh(hero)
	end
end

function HeroService.setLevel(hero: Hero, level: number)
	hero.level = math.clamp(math.floor(level), 1, Config.Stats.levelCap)
	hero.xp = 0
	HeroService.refresh(hero)
end

function HeroService.setFxStyle(hero: Hero, _style: string)
	-- gaps129 (nate: "get rid of the anime option"): Comic for everyone, whatever an old look or save asks for
	hero.fxStyle = "Comic"
	HeroService.sendState(hero)
end

-- Eye beams (2026-11-21): where this hero's beam and ray powers fire from (0 hands, 1 eyes), a look only
function HeroService.setBeamFrom(hero: Hero, v: number)
	hero.beamFrom = EyeBeams.clean(v)
	HeroService.sendState(hero)
end

-- Damage taken after mitigation: Bruiser Stand Firm, Brace, Blizzard Dome resist, a Controller's Anchor
-- aura (allies within 25 studs take 8% less), then the shield.
function HeroService.mitigate(hero: Hero, amount: number, now: number): number
	local taken = amount
	local class = Config.Classes[hero.classId]
	if class.passive.id == "StandFirm" then
		taken *= 1 - class.passive.mitigation
	end
	taken *= select(2, ShiftRules.adapt(class.passive, now, hero.adaptUntil)) -- the Shapeshifter just changed form
	taken *= 1 - Status.value(hero.status, "mitigation", now, 0)
	taken *= 1 - math.min(0.6, Status.value(hero.status, "bark", now, 0)) -- Heartwood Bloom's bark armour
	taken *= 1 - math.min(1, Status.value(hero.status, "resist", now, 0))
	local iron = Status.value(hero.status, "ironhide", now, 0)
	if iron > 0 and taken > 0 then
		-- Iron Hide: part of every hit comes back as shield (capped at half the hero's health)
		local cur = Status.value(hero.status, "shield", now, 0)
		local add = math.min(taken * iron, hero.maxHealth * 0.5 - cur)
		if add > 0 then
			Status.apply(hero.status, "shield", 4, now, { value = cur + add })
		end
	end
	local pos = HeroService.position(hero)
	if pos then
		local anchor = Config.Classes.Mystic.passive
		for _, other in heroes do
			if other ~= hero and other.alive and other.classId == "Mystic" then
				local op = HeroService.position(other)
				if op and (op - pos).Magnitude <= anchor.radius then
					taken *= 1 - anchor.mitigation
					break
				end
			end
		end
	end
	return Status.absorb(hero.status, taken, now)
end

-- (hero, source): set by CombatService; every hit a hero takes (after a dodge) is remembered for Echo Shot (Mimic)
HeroService.echoHook = nil :: ((Hero, any) -> ())?

-- (EL 893) Is the hero in the character creator's god mode? The creator scene of a new hero always is; an edit
-- lasts until the device closes it, a cast, or its time runs out
function HeroService.creatorSafe(hero: Hero, now: number?): boolean
	if hero.scene == "creator" then
		return true
	end
	local untilT = hero.creatorSafe
	if untilT and (now or os.clock()) < untilT then
		return true
	end
	hero.creatorSafe = nil
	return false
end

-- All damage to heroes goes through here (enemy shots and slams now, PvP from M8)
-- Is a just-revived hero safe from this hit? (robot and boss hits only, inside the revive grace)
-- (polish pass 38) a respawn's grace too (SafehouseService), and either ends at the hero's first cast or throw since it
-- began (PvpRules.graceOn): a revived hero swung at a boss for 2.5 s that nothing could touch
function HeroService.reviveSafe(hero: any, now: number, source: any?): boolean
	return PvpRules.graceOn(hero.reviveSafeUntil, hero.reviveSafeFrom, hero.lastCast, now)
		and source ~= nil
		and (source.enemy ~= nil or source.boss ~= nil)
		and not source.pvp
end

function HeroService.damage(hero: Hero, amount: number, source: any?)
	if not hero.alive or amount <= 0 or hero.traveling then
		return 0
	end
	local now = os.clock()
	if hero.brawlSafe and now < hero.brawlSafe and source and (source.enemy or source.pvp or source.boss) then
		return 0 -- (2026-12-25) in a finisher or locked in a power clash: nothing else reaches them (BrawlKit.begin)
	end
	if HeroService.creatorSafe(hero, now) then
		return 0 -- in the character creator: god mode (EL 893, CreatorService.open)
	end
	-- move-2: an Acrobat's flip (MoveFlip, the server's own window) dodges every attack (not falls, fields' ticks
	-- from no one, or story damage)
	if
		hero.dodgeUntil
		and now < hero.dodgeUntil
		and source
		and (source.enemy or source.pvp or source.boss)
	then
		HeroService.Dodged:Fire(hero, source)
		return 0
	end
	-- (polish pass 2026-11-23) just revived: robot and boss hits miss for Config.Pvp.downed.reviveGrace s
	if HeroService.reviveSafe(hero, now, source) then
		return 0
	end
	-- Shrink (2026-11-21): a tiny hero is hard to hit; that share of robot, boss and PvP attacks miss outright
	local evade = Status.value(hero.status, "evade", now, 0)
	if
		ShiftRules.evades(
			evade,
			math.random(),
			source ~= nil and (source.enemy or source.pvp or source.boss) ~= nil
		)
	then
		HeroService.Dodged:Fire(hero, source)
		return 0
	end
	hero.lastDamaged = now
	if HeroService.echoHook and source then
		HeroService.echoHook(hero, source) -- Echo Shot (Mimic, 2026-11-21): the hit is remembered as an echo
	end
	if Status.has(hero.status, "parry", now) and source and (source.enemy or source.pvp) then
		Status.remove(hero.status, "parry")
		HeroService.Parried:Fire(hero, source)
		HeroService.sendStatus(hero)
		return 0
	end
	if HeroService.guardHook then
		amount = HeroService.guardHook(hero, amount, source) -- H1: block, perfect block, shatter
		if amount <= 0 then
			return 0
		end
	end
	local hadShield = Status.has(hero.status, "shield", now)
	amount = HeroService.mitigate(hero, amount, now)
	if source and (source.enemy or source.boss) and amount > 0 then
		-- hit feel (EL 839, nate: "the player takes too much damage"; Shared.HitFeel.grace): a heavy hit opens a short
		-- grace where robot and boss hits land at a share, so a pack never stun-locks a hero down
		amount, hero.graceUntil =
			HitFeel.grace(Config.Combat.feel, hero.graceUntil or 0, now, amount, math.max(1, hero.maxHealth))
	end
	if hadShield then
		hero.meterDirty = true -- the shield bar changed
	end
	if hero.god or amount <= 0 then
		return 0
	end
	local reflect = Status.value(hero.status, "reflect", now, 0)
	if reflect > 0 and source and source.enemy then
		HeroService.Reflected:Fire(hero, source.enemy, amount * reflect)
	end
	-- (polish pass 17) only the health the hit really took (an overkill blow filled the whole meter); (polish pass 40)
	-- practice hits (the HQ boss sim's slam, which stops at 1 health) fill nothing: standing in it was an AFK fill
	if not (source and source.practice) then
		Awakening.hurt(Config, hero.meter, Awakening.hurtShare(amount, hero.health, hero.maxHealth), now)
		hero.meterDirty = true
	end
	-- Kinetic Sink (Energy, 2026-11-21): an open sink stores the hit as it is taken (after mitigation, and for a PvP
	-- hit after compression), capped at its full store; every device shows how full (the EnergyStore attribute)
	if EnergyRules.store(hero.kinetic, amount, now) and hero.player then
		hero.player:SetAttribute("EnergyStore", math.floor(EnergyRules.share(hero.kinetic) * 100 + 0.5))
	end
	if hero.perks.Rage then
		-- Rage (2026-11-21): the hit taken fills the meter (PerkService shows it and fires the full moment)
		local _, filled = RageRules.hurt(Config, hero.rage, amount / math.max(1, hero.maxHealth), now)
		if filled then
			HeroService.RageFull:Fire(hero)
		end
	end
	-- (2026-12-25) the last blow, for how a beaten hero is thrown (RagdollService): its share of their health and its source
	hero.lastBlow = { share = amount / math.max(1, hero.maxHealth), source = source, at = now }
	hero.health = math.max(0, hero.health - amount)
	if hero.floor and hero.health < hero.maxHealth * hero.floor then
		hero.health = math.ceil(hero.maxHealth * hero.floor) -- a story beat that never defeats its hero
	end
	local hum = humanoidOf(hero)
	if hum and hero.health > 0 then
		hum.Health = hero.health
	end
	if hero.health <= 0 and hero.perks.SecondWind and now >= hero.secondWindAt then
		-- Second Wind: back up once every 5 minutes with 30% health
		-- in PvP the perk works at half (spec: Legendary perks in PvP)
		local perk = Config.Gear.perks.SecondWind
		local share = perk.health * (if source and source.pvp then 0.5 else 1)
		hero.secondWindAt = now + perk.every
		hero.health = math.max(1, math.floor(hero.maxHealth * share + 0.5))
		if hum then
			hum.Health = hero.health
		end
		HeroService.SecondWind:Fire(hero)
		return amount
	end
	if hero.health <= 0 and HeroService.downHandler and HeroService.downHandler(hero, source) then
		return amount -- Downed (PvE) or a PvP defeat: DeathService has it (and the humanoid)
	end
	if hero.health <= 0 then
		-- bots, and players when DeathService is not running: straight to Defeated and the Roblox respawn
		hero.alive = false
		HeroService.endAwakening(hero) -- (polish pass 17) a defeat ends an Awakening
		HeroService.Defeated:Fire(hero, source)
		if hero.bot then
			task.delay(Config.Stats.respawnTime, function()
				if heroes[hero.id] == hero then
					hero.health = hero.maxHealth
					hero.alive = true
				end
			end)
		elseif hum then
			hum.Health = 0
		end
	end
	return amount
end

-- Gear totals from GearService (stats, gear score, sets, perks, gadget)
function HeroService.applyGear(hero: Hero, totals: any)
	hero.stats = totals.stats
	hero.gearScore = totals.gearScore
	if hero.player and next(totals.setDamage or {}) and not next(hero.setDamage or {}) then
		Analytics.step(hero.player, "Combat", "set_bonus_active") -- a 2-piece set bonus just switched on
	end
	hero.setDamage = totals.setDamage
	hero.gearMods = totals.abilityMods
	hero.perks = totals.perks
	hero.gadget = totals.gadget
	HeroService.refresh(hero)
end

local function validLoadout(hero: Hero, l: any): AbilityRules.Loadout?
	if type(l) ~= "table" or type(l.set) ~= "string" or not Config.Abilities.setColor[l.set] then
		return nil
	end
	local loadout = {
		set = l.set,
		basic = AbilityRules.basicOf(Config, l.set),
		skills = if type(l.skills) == "table" then l.skills else {},
		super = l.super,
	}
	if AbilityRules.validate(Config, hero, loadout) then
		return loadout
	end
	-- (polish pass 7) a bad pick is taken out and the rest kept, not the whole loadout thrown away
	local fixed = AbilityRules.repairLoadout(Config, hero, loadout)
	if fixed and AbilityRules.validate(Config, hero, fixed) then
		return fixed
	end
	return nil
end

-- Copy a saved character onto the live hero (on join). Anything invalid falls back to the starter kit.
local function applyProfileInner(hero: Hero, char: any, currency: any)
	hero.lab = nil -- a wipe or a character switch ends the Studio Test Lab
	if hero.loaded then
		-- (polish pass 17) a slot switch or a Legacy retire loads another character into this hero: the old one's
		-- Awakening (its time and its meter) and its form (a giant, a mech, a Morph creature) are not the new one's
		HeroService.endAwakening(hero)
		hero.meter.value = 0
		hero.meterDirty = true
		HeroService.endForm(hero)
	end
	hero.level = char.level
	hero.xp = char.xp
	hero.side = if char.side == "villain" then "villain" else "hero"
	hero.fxStyle = char.fxStyle
	hero.beamFrom = EyeBeams.clean(char.beamFrom)
	-- the main path decides the archetype; a path without its abilities yet falls back to Storm
	local path = if AbilityRules.pathReady(Config, char.startSet) then char.startSet else "Volt"
	hero.startSet = path
	hero.classId = AbilityRules.archetypeOf(Config, path) or Config.Classes.default
	hero.mobility = if Config.Move.mobility[char.mobility] then char.mobility else "flight"
	hero.styles = stylesFor(hero.mobility)
	hero.mobRanks = table.clone(char.mobRanks or { 0, 0, 0, 0, 0 })
	hero.mobMoves = table.clone(char.mobMoves or { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 })
	hero.ranks = table.clone(char.ranks)
	-- the Hero Pass power paths this player claimed (Gale, 2026-11-23): borrowing one needs it (AbilityRules.pathOwned)
	hero.paths = if hero.player then PassRules.ownedPaths(Config, DataService.get(hero.player)) else nil
	-- skills past the borrow limits are dropped; their points return. Weapon skills keep their ranks (weapon
	-- ranks, 2026-11-21), and up to crossMax skills of other archetypes stay (nate 2026-11-21 03:07Z)
	-- (polish pass 7) in a fixed order, slotted picks first, then the highest ranks: the trim used to walk the ranks
	-- in hash order, so which borrowed skills survived was luck and a slotted one could go while an unused one stayed;
	-- a dropped cross-class skill no longer uses up a borrow place either. Credits the dropped ranks cost go back to
	-- the bank below, like their points.
	local spentBefore = AbilityRules.creditsSpent(Config, hero.ranks, path)
	local slotted: { [string]: boolean } = {}
	for _, l in (if type(char.loadouts) == "table" then char.loadouts else {}) do
		if type(l) == "table" and type(l.skills) == "table" then
			for _, sid in l.skills do
				if type(sid) == "string" then
					slotted[sid] = true
				end
			end
		end
	end
	local order = {}
	for id in hero.ranks do
		table.insert(order, id)
	end
	table.sort(order, function(a, b)
		local sa, sb = slotted[a] == true, slotted[b] == true
		if sa ~= sb then
			return sa
		end
		local ra, rb = hero.ranks[a] or 0, hero.ranks[b] or 0
		if ra ~= rb then
			return ra > rb
		end
		return a < b
	end)
	local kept, cross = 0, 0
	for _, id in order do
		local row = Config.Abilities.list[id]
		local open = row ~= nil
		if row and row.set == "Weapon" then
			open = row.slot == "skill"
		elseif row and not AbilityRules.pathOwned(Config, row.set, hero.paths) and row.set ~= path then
			open = false -- a Hero Pass path not claimed on this save: its borrowed skills drop and their points return
		elseif row and row.set ~= path then
			open = row.slot == "skill" and kept < Config.Abilities.borrowMax
			if open and AbilityRules.archetypeOf(Config, row.set) ~= hero.classId then
				open = cross < (Config.Abilities.crossMax or 0)
				if open then
					cross += 1
				end
			end
			if open then
				kept += 1
			end
		end
		if not open then
			hero.ranks[id] = nil
		end
	end
	hero.mods = table.clone(char.mods)
	hero.bonusPoints = char.bonusPoints
	if
		AbilityRules.pointsSpent(Config, hero.ranks, hero.startSet)
		> AbilityRules.pointsEarned(Config, hero.level, hero.bonusPoints)
	then
		-- more points spent than earned (a tuning change): free respec
		hero.ranks = AbilityRules.starter(Config, hero.startSet or "Volt")
		hero.mods = {}
	end
	-- (polish pass 7) points come back by themselves (they are counted from the ranks); the Credits those ranks cost
	-- go to the bank, once: the save then holds the trimmed ranks
	local back = spentBefore - AbilityRules.creditsSpent(Config, hero.ranks, path)
	if back > 0 and type(currency) == "table" and type(currency.banked) == "number" then
		currency.banked += back
		char.ranks = table.clone(hero.ranks) -- at once, so a second load before the next save never pays it again
	end
	local l1 = validLoadout(hero, char.loadouts[1])
	local starterRanks, starterLoadout = AbilityRules.starter(Config, hero.startSet or "Volt")
	for id, r in starterRanks do
		hero.ranks[id] = math.max(hero.ranks[id] or 0, r)
	end
	l1 = l1 or starterLoadout
	local l2 = validLoadout(hero, char.loadouts[2]) or table.clone(l1)
	hero.loadouts = { l1, l2 }
	hero.loadoutIndex = if char.loadoutIndex == 2
			and hero.level >= Config.Abilities.secondLoadoutLevel
		then 2
		else 1
	hero.loadout = hero.loadouts[hero.loadoutIndex]
	hero.setId = hero.loadout.set
	hero.respecAt = os.clock() + math.max(0, char.respecAt - os.time())
	hero.credits = currency.credits + currency.banked
	hero.loaded = true
	if hero.player then
		hero.player:SetAttribute("HeroLoaded", true) -- the loading screen waits for it (ReplicatedFirst)
	end
	HeroService.refresh(hero)
	HeroService.applyWalkSpeed(hero)
end

-- (nate's playtest 2026-11-23: side quests stuck on "Still loading", no damage dealt, huge damage taken) one bad
-- field in a save must never leave the hero half-loaded for the whole session: on any error the hero is still
-- marked loaded (with whatever was copied, the rest the starter kit's) and the error goes to the Studio error box
function HeroService.applyProfile(hero: Hero, char: any, currency: any)
	local ok, err = xpcall(applyProfileInner, debug.traceback, hero, char, currency)
	if ok then
		return
	end
	local text = "[Capeline] the saved hero failed to load: " .. tostring(err)
	warn(text)
	local log = ReplicatedStorage:FindFirstChild("ServerErrors") :: StringValue?
	if log then
		log.Value = string.sub(log.Value .. text .. "\n", -3000)
	end
	hero.loaded = true
	if hero.player then
		hero.player:SetAttribute("HeroLoaded", true)
	end
	pcall(HeroService.refresh, hero)
	pcall(HeroService.applyWalkSpeed, hero)
end

-- Write the live hero back into its saved character (before every save)
function HeroService.writeBack(hero: Hero, char: any)
	if not hero.loaded then
		return
	end
	-- Studio's Test Lab: its build is the session's only; the save keeps the build from before the lab opened
	local b: any = if hero.lab then hero.lab.home else hero
	char.level = b.level
	char.xp = b.xp
	char.classId = b.classId
	char.startSet = b.startSet
	char.mobility = b.mobility
	char.mobRanks = table.clone(b.mobRanks)
	char.mobMoves = table.clone(b.mobMoves)
	char.fxStyle = hero.fxStyle
	char.beamFrom = hero.beamFrom
	char.ranks = table.clone(b.ranks)
	char.mods = table.clone(b.mods)
	char.bonusPoints = b.bonusPoints
	local saved = {}
	for i, l in b.loadouts do
		saved[i] = { set = l.set, basic = l.basic, skills = table.clone(l.skills), super = l.super }
	end
	char.loadouts = saved
	char.loadoutIndex = b.loadoutIndex
	char.respecAt = os.time() + math.max(0, math.ceil(hero.respecAt - os.clock()))
end

-- Renown in; level ups out (EconomyService calls this). Returns levels gained.
function HeroService.setProgress(hero: Hero, level: number, xp: number): number
	local gained = level - hero.level
	hero.xp = xp
	if gained ~= 0 then
		hero.level = level
		HeroService.refresh(hero)
		if gained > 0 then
			-- a level up refills health (polish pass 25: not a Downed or defeated hero's: a boss or incident paid to a
			-- hero kneeling at the end set its bar full under the Downed ring; a revive sets its own share)
			if hero.alive and not hero.downed then
				hero.health = hero.maxHealth
			end
			HeroService.Leveled:Fire(hero, gained)
		end
	else
		HeroService.sendState(hero)
	end
	return gained
end

function HeroService.addBot(id: number, name: string, bot: any): Hero
	local hero = newHero(id, name, nil, bot)
	heroes[id] = hero
	takeSlot(hero)
	return hero
end

function HeroService.remove(hero: Hero)
	heroes[hero.id] = nil
	if hero.pvpSlot > 0 and bySlot[hero.pvpSlot] == hero then
		bySlot[hero.pvpSlot] = nil
	end
	if hero.player then
		byPlayer[hero.player] = nil
	end
	HeroService.Removed:Fire(hero)
end

-- A transformation (nate 2026-11-16 paths): the character scales (Grow, Titan Form, Shrink Dodge) and others
-- see the form (Form attribute: giant, titan, mech, siege, aura, tiny). Back to normal after `duration`.
-- The server keeps the form too (hero.form, hero.formUntil): the tiny form's crits (CombatService.rollDamage), a
-- giant's structure damage and the Shapeshifter's Adapt passive (Classes.Shapeshifter.passive: every change of
-- form, in or out, gives a few seconds of more damage dealt and less taken) read it.
function HeroService.adapt(hero: Hero)
	local passive = Config.Classes[hero.classId] and Config.Classes[hero.classId].passive
	hero.adaptUntil = ShiftRules.adaptUntil(passive, os.clock()) or hero.adaptUntil
end

-- Is this form on right now?
function HeroService.inForm(hero: Hero, form: string): boolean
	return hero.form == form and os.clock() < (hero.formUntil or 0)
end

-- Sets a body's size for a form (Model.ScaleTo is absolute) and checks it took: nate 2026-11-22 "titan ability
-- isnt making me larger, mmaybe because i used grow first". A giant going titan (or any scaled form into another)
-- now confirms the new scale and tries again next frame if the body did not take it; Studio prints a [Form] line.
local function scaleBody(char: Model, scale: number, form: string)
	local before = 1
	pcall(function()
		before = char:GetScale()
	end)
	local ok, err = pcall(function()
		char:ScaleTo(scale)
	end)
	local after = before
	pcall(function()
		after = char:GetScale()
	end)
	if RunService:IsStudio() then
		print(
			string.format(
				"[Form] %s %s: scale %.2f -> %.2f (want %.2f)%s",
				char.Name,
				form,
				before,
				after,
				scale,
				if ok then "" else " ERROR " .. tostring(err)
			)
		)
	end
	if math.abs(after - scale) > 0.01 then
		task.defer(function()
			if char.Parent then
				pcall(function()
					char:ScaleTo(scale)
				end)
			end
		end)
	end
end

function HeroService.setForm(hero: Hero, form: string, scale: number, duration: number)
	local player = hero.player
	local char = player and player.Character
	hero.formToken = (hero.formToken or 0) + 1
	local token = hero.formToken
	if hero.form == "tiny" and form ~= "tiny" then
		-- a new form ends the tiny one: its slip past attacks goes with it
		Status.remove(hero.status, "evade")
	end
	if hero.form ~= form and os.clock() < (hero.formUntil or 0) then
		-- a new Morph form ends the old one's way of moving (2026-11-21): the Skyhawk's flight, the Coilfin's swim
		if hero.form == "hawk" then
			Status.remove(hero.status, "zeroG")
		elseif hero.form == "coil" then
			Status.remove(hero.status, "swim")
		end
	end
	-- a form at scale 1 after a scaled one (the Chimera, then the Prowler) puts the body back to its size: the scaled
	-- form's own end is cancelled by the new token
	local wasScaled = (hero.formScale or 1) ~= 1
	hero.formScale = scale
	hero.form = form
	hero.formUntil = os.clock() + duration
	hero.formStruct = nil
	HeroService.adapt(hero)
	if char and (scale ~= 1 or wasScaled) then
		scaleBody(char, scale, form)
	end
	if player then
		player:SetAttribute("Form", form)
		-- (polish pass 18) the device's form timer: when it ends (server time) and its whole length
		player:SetAttribute("FormEnds", Workspace:GetServerTimeNow() + duration)
		player:SetAttribute("FormDur", duration)
	end
	task.delay(duration, function()
		if hero.formToken ~= token then
			return
		end
		local c = hero.player and hero.player.Character
		if c and c == char and scale ~= 1 then
			scaleBody(c, 1, "none")
		end
		if hero.player then
			hero.player:SetAttribute("Form", nil)
			hero.player:SetAttribute("FormEnds", nil)
			hero.player:SetAttribute("FormDur", nil)
		end
		hero.form = nil
		hero.formStruct = nil
		hero.formScale = 1
		hero.formEff = nil
		HeroService.adapt(hero) -- back to normal is a change of form too
	end)
end

-- (polish pass 3, 2026-11-23) a form ends now (Downed, defeated): the body back to its size, the look off, its extras
-- gone, so a kneeling Titan or a respawned hero never stays giant or keeps a mech's look and destruction
function HeroService.endForm(hero: Hero)
	if not hero.form then
		return
	end
	hero.formToken = (hero.formToken or 0) + 1
	if hero.form == "tiny" then
		Status.remove(hero.status, "evade")
	elseif hero.form == "hawk" then
		Status.remove(hero.status, "zeroG")
	elseif hero.form == "coil" then
		Status.remove(hero.status, "swim")
	end
	local char = hero.player and hero.player.Character
	if char and (hero.formScale or 1) ~= 1 then
		scaleBody(char, 1, "none")
	end
	if hero.player then
		hero.player:SetAttribute("Form", nil)
		hero.player:SetAttribute("FormEnds", nil)
		hero.player:SetAttribute("FormDur", nil)
	end
	hero.form = nil
	hero.formUntil = nil
	hero.formStruct = nil
	hero.formScale = 1
	hero.formEff = nil
end

-- Decoys (the Decoy gadget, Holo Decoy, Tide Mirror, Out of Body's husk): fake heroes robots chase for a few seconds. Ids are negative.
local decoys: { { id: number, pos: Vector3, untilT: number, solo: number?, lure: number? } } = {}
local nextDecoy = 0
-- key: its hero's solo key (EnemyService.soloKey): only that key's robots chase it (a private run's decoy fools only
-- its own run's robots)
-- owner: the hero who made it (stealth, 2026-11-21: a Rogue's decoys lure robots from Config.Stealth.rogue.lure,
-- HeroService.lureOf)
HeroService.lureOf = nil :: ((any) -> number?)?
-- A decoy with an owner (Switcheroo, Tide Mirror, Out of Body's husk, the Decoy gadget, a move act's) counts
-- against its owner's and the server's decoy caps (the Rogue rework, 2026-11-21: Config.Combat.rogue,
-- Shared.RogueRules.evictDecoy), the oldest going first; minions' stand-ins have no owner here (MinionService caps them)
function HeroService.addDecoy(pos: Vector3, duration: number, key: number?, owner: any?): number
	nextDecoy -= 1
	local lure = if owner and HeroService.lureOf then HeroService.lureOf(owner) else nil
	local ownerId = if owner then owner.id else nil
	if ownerId then
		local drop = RogueRules.evictDecoy(decoys, ownerId, Config.Combat.rogue)
		if drop then
			table.remove(decoys, drop)
		end
	end
	table.insert(decoys, {
		id = nextDecoy,
		pos = pos,
		untilT = os.clock() + duration,
		solo = key,
		lure = lure,
		owner = ownerId,
	})
	return nextDecoy
end

-- A summoned minion stands in for a hero too (Config.Minions, MinionService, 2026-11-21): the robots may pick it as
-- the nearest "hero" and their hits on it come back through EnemyService.decoyHitHook. It moves with its minion and
-- goes when the minion does.
function HeroService.moveDecoy(id: number, pos: Vector3)
	for _, d in decoys do
		if d.id == id then
			d.pos = pos
			return
		end
	end
end

function HeroService.dropDecoy(id: number)
	for i, d in decoys do
		if d.id == id then
			table.remove(decoys, i)
			return
		end
	end
end

-- The list EnemySim reads every tick (every Heartbeat: its shots and bombs home on these positions each frame).
-- Perf pass (2026-11-18): each hero's (and decoy's) entry is one table kept from frame to frame and written in
-- place, by id, instead of 30 new tables a frame; an id gone this frame drops its entry. EnemySim keeps ids,
-- never these tables.
local simList = {}
local simEntry: { [number]: { [string]: any } } = {}
local simMark: { [number]: number } = {}
local simStamp = 0
local function entryFor(id: number): { [string]: any }
	local e = simEntry[id]
	if not e then
		e = { id = id }
		simEntry[id] = e
	end
	simMark[id] = simStamp
	table.insert(simList, e)
	return e
end

function HeroService.simHeroes(): { any }
	table.clear(simList)
	simStamp += 1
	local now = os.clock()
	for _, hero in heroes do
		local pos = HeroService.position(hero)
		if pos then
			local lx, lz = 0, -1
			local root = if hero.bot then nil else HeroService.rootPart(hero)
			if root then
				local look = root.CFrame.LookVector
				local l = math.sqrt(look.X * look.X + look.Z * look.Z)
				if l > 0.05 then
					lx, lz = look.X / l, look.Z / l
				end
			end
			local e = entryFor(hero.id)
			e.x, e.y, e.z = pos.X, pos.Y, pos.Z
			-- a hidden hero (Smoke Bomb, Shadow Step) is lost by every robot until it shows again
			e.alive = hero.alive
				and not hero.traveling
				and not Status.has(hero.status, "hidden", now)
				and not HeroService.creatorSafe(hero, now) -- in the character creator (EL 893)
			e.lx, e.lz = lx, lz
			e.scene = hero.scene -- the opening or a mission: no ambient robots spawn around them
			-- the prologue: alone with its own story's robots (EnemySim's solo rule); a private mission run's hero with
			-- its own run's (its phase's key, Shared.PhaseRules)
			e.solo = PhaseRules.heroKey(hero)
			-- stealth (StealthService writes these at 10 Hz): quiet heroes must be seen or heard (EnemySim)
			e.quiet, e.vis, e.cloak, e.lure = hero.quiet, hero.vis, hero.cloaked, nil
			-- what an enemy hero's duel brain reads (Shared.DuelSim): its last attack, its guard, its health share
			e.atk = hero.lastCast
			e.blk = if HeroService.blockingHook then HeroService.blockingHook(hero) else nil
			e.hp = if (hero.maxHealth or 0) > 0 then hero.health / hero.maxHealth else nil
		end
	end
	for i = #decoys, 1, -1 do
		local d = decoys[i]
		if now >= d.untilT then
			table.remove(decoys, i)
		else
			local e = entryFor(d.id)
			e.x, e.y, e.z = d.pos.X, d.pos.Y, d.pos.Z
			e.alive, e.lx, e.lz = true, 0, -1
			e.solo = d.solo
			e.quiet, e.vis, e.cloak, e.lure = nil, nil, nil, d.lure
		end
	end
	for id, mark in simMark do
		if mark ~= simStamp then
			simMark[id] = nil
			simEntry[id] = nil
		end
	end
	return simList
end

local function onCharacter(player: Player, char: Model)
	local hero = byPlayer[player]
	if not hero then
		return
	end
	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hero.health = hero.maxHealth
	hero.alive = true
	hero.downed = nil
	hero.lastDamaged = 0
	hero.channel = nil
	Cooldowns.clear(hero.cooldowns)
	table.clear(hero.recast)
	hero.status = Status.new()
	hum.MaxHealth = hero.maxHealth
	hum.Health = hero.maxHealth
	hum.WalkSpeed = Config.Move.run.speed * HeroService.speedMult(hero)
	hum.UseJumpPower = true
	hum.JumpPower = 0 -- Leap replaces the jump; this also hides the default touch jump button
	hum.BreakJointsOnDeath = false
	hum.Died:Connect(function()
		if player.Character == char and HeroService.resetHandler and HeroService.resetHandler(hero) then
			return -- DeathService settled it (Give Up, or the PvP defeat)
		end
		if hero.alive then
			hero.alive = false
			hero.health = 0
			HeroService.Defeated:Fire(hero, nil)
		end
	end)
	HeroService.sendState(hero)
	HeroService.Spawned:Fire(hero)
end

function HeroService.init()
	Players.RespawnTime = Config.Stats.respawnTime
	local function added(player: Player)
		local hero = newHero(player.UserId, player.DisplayName, player, nil)
		heroes[hero.id] = hero
		byPlayer[player] = hero
		takeSlot(hero)
		player.CharacterAdded:Connect(function(char)
			onCharacter(player, char)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, p in Players:GetPlayers() do
		added(p)
	end
	-- eye beams (2026-11-21): the POWERS screen's BEAMS FROM pick (schema-checked 0 or 1, rate-limited by Net)
	Net.on("HeroBeamFrom", function(player, v: number)
		local hero = byPlayer[player]
		if hero then
			HeroService.setBeamFrom(hero, v)
		end
	end)
	-- a leaving player's hero goes once DataService's leave-save has read it (DataService.Left): Roblox runs
	-- PlayerRemoving handlers in no set order, and removing it first lost everything since the last save
	local function gone(player: Player)
		local hero = byPlayer[player]
		if hero then
			HeroService.remove(hero)
		end
	end
	DataService.Left:Connect(gone)
	Players.PlayerRemoving:Connect(function(player)
		if not DataService.holds(player) then
			gone(player) -- no loaded profile (or its leave already ran): nothing to save from the hero
			return
		end
		-- a safety net: the hero never outlives its player if Left somehow never comes
		task.delay(10, gone, player)
	end)
	-- Out-of-combat regen (Decisions.md, 2026-11-16) and the meter push (4 Hz at most)
	task.spawn(function()
		local step = 0.25
		while true do
			task.wait(step)
			local now = os.clock()
			for _, hero in heroes do
				if hero.meterDirty then
					hero.meterDirty = false
					HeroService.sendStatus(hero)
				end
				if
					hero.alive
					and hero.health < hero.maxHealth
					and now - hero.lastDamaged >= Config.Stats.regen.delay
				then
					hero.health = math.min(
						hero.maxHealth,
						hero.health + hero.maxHealth * Config.Stats.regen.perSecond * step
					)
					local hum = humanoidOf(hero)
					if hum then
						hum.Health = hero.health
					end
				end
			end
		end
	end)
	if RunService:IsStudio() and Config.Dev.unlockAllStyles then
		print("[HeroService] Studio: Flight unlocked for every hero (Config.Dev.unlockAllStyles)")
	end
end

return HeroService
