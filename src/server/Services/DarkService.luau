-- DarkService: the Dark path's server side (Mystic, 2026-11-21; nate: "For mystic we can go dark, time, space,
-- reality, soul."). CombatService runs the moves themselves (Dread Pulse's fear, Night Siphon's drain, Ink Grasp's
-- drag, the Nightfall hand at the field's end), MinionService the shadow soldiers and ink-bone brutes; this keeps the
-- darkness and answers the shade test.
-- * dark zones (Shared.DarkRules): Pitch Veil and Nightfall are darkness for their time (CombatService.darkHook). A
--   sneaking hero inside one is in shade (StealthService.shadeHook: robots see it at the shade's shorter range), and
--   an Umbra Walk started inside one walks further.
-- * the shade test for Umbra Walk (CombatService.shadeHook): inside a dark zone, or StealthService's own sun test (a
--   building toward the sun, a roof overhead, the night). The server decides it, never the client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local DarkRules = require(Shared:WaitForChild("DarkRules"))

local EnemyService = require(script.Parent.EnemyService)
local CombatService = require(script.Parent.CombatService)
local StealthService = require(script.Parent.StealthService)
local Analytics = require(script.Parent.Analytics)

local DarkService = {}

local zones: { DarkRules.Zone } = {}
local MOST = 32 -- live dark zones on a server (a Pitch Veil lasts 6 to 8 s; 30 heroes cannot reach this)

-- A darkness field cast (CombatService.darkHook)
function DarkService.addDark(hero: any, pos: Vector3, radius: number, untilT: number)
	DarkRules.sweep(zones, os.clock())
	DarkRules.add(zones, pos.X, pos.Y, pos.Z, radius, untilT, EnemyService.soloKey(hero), MOST)
end

-- Is this spot inside a live darkness of the hero's own run?
function DarkService.inDark(hero: any, pos: Vector3): boolean
	if #zones == 0 then
		return false
	end
	return DarkRules.inside(zones, pos.X, pos.Y, pos.Z, os.clock(), EnemyService.soloKey(hero))
end

-- Umbra Walk's shade test (CombatService.shadeHook): a darkness, or the sun test
function DarkService.inShade(hero: any, pos: Vector3): boolean
	local shaded = DarkService.inDark(hero, pos) or StealthService.shadedAt(pos)
	if hero.player and math.random() < Config.Analytics.castSample then
		-- how often a walk starts in shade (sampled like casts): tunes shadeRange
		Analytics.event(hero.player, "dark_walk", 1, { if shaded then "shade" else "open" })
	end
	return shaded
end

function DarkService.count(): number
	DarkRules.sweep(zones, os.clock())
	return #zones
end

function DarkService.init()
	CombatService.darkHook = DarkService.addDark
	CombatService.shadeHook = DarkService.inShade
	StealthService.shadeHook = DarkService.inDark
end

return DarkService
