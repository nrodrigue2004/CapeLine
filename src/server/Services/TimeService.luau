-- TimeService: the Time path's server side (Mystic, 2026-11-21; nate: "For mystic we can go dark, time, space,
-- reality, soul." Time first). CombatService runs the moves themselves (Frozen Moment's and Zero Hour's banks, the
-- drag zones, Rust of Ages, Quickening's Borrowed Time); this keeps every hero's own trail for Rewind.
-- * the trail: every `every` s, each hero's position and health with its scene and phase (Shared.TimeRules). A
--   teleport, respawn, fast travel or a change of scene breaks it, so a rewind never reaches across one.
-- * Rewind (CombatService.rewindHook): back to the sample `rewind` s ago, health restored to what it had then but
--   at most rewindHeal x max health above now (pvpRewindHeal while flagged), never less than now. The body moves on
--   the server (PivotTo), the owner's device snaps there (MoveCorrect) and the speed check accepts the spot
--   (MoveGuard.reset), so nothing about it is the client's say. The result record carries where it came back (r.e)
--   for every device's ghost trail.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TimeRules = require(Shared:WaitForChild("TimeRules"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local CombatService = require(script.Parent.CombatService)
local FlagService = require(script.Parent.FlagService)
local Analytics = require(script.Parent.Analytics)

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local TimeService = {}

local EVERY = 0.2 -- seconds between samples
local KEEP = 5 -- seconds kept (Long Rewind goes back 4)
local JUMP = 60 -- studs between two samples that count as a teleport (the fastest flight covers ~25 in 0.2 s)
local MIN_BACK = 0.6 -- a rewind needs at least this much past

local trails: { [number]: TimeRules.Trail } = {}

local function keyOf(hero: any): string
	return TimeRules.keyOf(hero.scene, hero.phase)
end

local function trailOf(hero: any): TimeRules.Trail
	local t = trails[hero.id]
	if not t then
		t = TimeRules.newTrail(KEEP, JUMP)
		trails[hero.id] = t
	end
	return t
end

-- Rewind: true when the hero went back (false leaves it where it is and CombatService gives the cooldown back)
function TimeService.rewind(hero: any, eff: any, r: any): boolean
	local trail = trails[hero.id]
	local now = os.clock()
	if not trail or not hero.alive or hero.downed or hero.carry or hero.traveling then
		return false
	end
	local s = TimeRules.pick(trail, now, eff.rewind or 3, keyOf(hero), MIN_BACK)
	if not s then
		return false
	end
	local to = Vector3.new(s.x, s.y, s.z)
	local cap = if FlagService.flagged(hero)
		then (eff.pvpRewindHeal or eff.rewindHeal or 0)
		else (eff.rewindHeal or 0)
	local before = hero.health
	local target = TimeRules.rewindHealth(hero.health, s.health, hero.maxHealth, cap)
	if target > hero.health then
		HeroService.heal(hero, target - hero.health, true) -- (polish pass 24) Rewind's past health (its own PvP cap)
		HeroService.sendStatus(hero)
	end
	if hero.bot then
		hero.bot.position = to
	else
		local player = hero.player
		local model = player and player.Character
		if not model then
			return false
		end
		local root = HeroService.rootPart(hero)
		local rot = if root then root.CFrame.Rotation else CFrame.identity
		model:PivotTo(CFrame.new(to) * rot)
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
		end
		MoveGuard.reset(hero)
		Net.fire("MoveCorrect", player, to)
	end
	-- the trail from here starts again (a second rewind cannot chain back further than the first)
	TimeRules.clear(trail)
	r.e = to + Vector3.new(0, 1.5, 0)
	r.x = math.floor(math.max(0, hero.health - before) + 0.5)
	if hero.player and math.random() < Config.Analytics.castSample then
		-- how much a rewind gives back (sampled like casts): tunes rewindHeal
		Analytics.event(hero.player, "time_rewind", r.x, { if r.x > 0 then "healed" else "moved" })
	end
	return true
end

function TimeService.init()
	CombatService.rewindHook = TimeService.rewind
	HeroService.Spawned:Connect(function(hero)
		trails[hero.id] = nil
	end)
	HeroService.Removed:Connect(function(hero)
		trails[hero.id] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("TimeService", function(dt)
		acc += dt
		if acc < EVERY then
			return
		end
		acc = 0
		local now = os.clock()
		for _, hero in HeroService.all() do
			-- only heroes with Time's Rewind in hand keep a trail (a few dozen numbers each)
			if hero.alive and hero.loadout and table.find(hero.loadout.skills or {}, "Rewind") then
				local pos = HeroService.position(hero)
				if pos then
					TimeRules.push(trailOf(hero), now, pos.X, pos.Y, pos.Z, hero.health, keyOf(hero))
				end
			elseif trails[hero.id] then
				trails[hero.id] = nil
			end
		end
	end))
end

return TimeService
