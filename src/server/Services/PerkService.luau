-- PerkService: the Legendary perks that watch movement (spec: Legendary perks). Quakeheel sends a shockwave
-- when a hero lands from 30 studs or higher; Echo Trail makes a fast airborne hero's trail hurt nearby
-- machines (0.1 coeff a second). The other perks live where their trigger is: Cooling Kill and Lucky Strike
-- in CombatService, Second Wind in HeroService.damage, Shared Spark in HeroService.power, Magnet Palm in
-- rescues (M6) and Steady Beam in channel interrupts (PvP, M8).
-- Rage (2026-11-21, Shared.RageRules): HeroService.damage fills the meter, CombatService's damage roll reads it;
-- here it drains out of combat and shows as the Rage attribute (in Config.Gear.perks.Rage.step points; nil without
-- the perk), which the HUD's RAGE row and every device's aura (Fx.RageFx) read.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local RageRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RageRules"))
local DeepLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DeepLayout"))

local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local CombatService = require(script.Parent.CombatService)

local PerkService = {}

local P = Config.Gear.perks
local STEP = 0.1
local TRAIL_EVERY = 0.5
local TRAIL_SPEED = 30 -- studs/s: flying or boosting, not hovering

type Track = { airborne: boolean, peak: number, trailAt: number }
local tracks: { [any]: Track } = {}

-- Rage: drain and show (the attribute changes only when its step does)
local function rage(hero: any, now: number)
	local player = hero.player
	if not player then
		return
	end
	local shown: number? = nil
	if hero.perks.Rage and hero.alive then
		shown = RageRules.shown(Config, RageRules.step(Config, hero.rage, now, hero.lastCast))
	elseif hero.rage.value > 0 then
		hero.rage = RageRules.new() -- the perk came off (or the hero went down): empty
	end
	if player:GetAttribute("Rage") ~= shown then
		player:SetAttribute("Rage", shown)
	end
end

local function step(now: number)
	for _, hero in HeroService.all() do
		rage(hero, now)
		if not hero.player or not hero.alive or not (hero.perks.Quakeheel or hero.perks.EchoTrail) then
			tracks[hero] = nil
			continue
		end
		local char = hero.player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local pos = HeroService.position(hero)
		if not hum or not pos then
			continue
		end
		local t = tracks[hero]
		if not t then
			t = { airborne = false, peak = pos.Y, trailAt = 0 }
			tracks[hero] = t
		end
		local inAir = hum.FloorMaterial == Enum.Material.Air
		-- (polish pass 44) the water breaks a fall: a swim is never a fall for Quakeheel (a dive from the surface to the
		-- seabed, 10 to 240 studs, sent its shockwave at the bottom: one every 2 s diving up and down by the Anchors),
		-- and a fast swim leaves Echo Trail's trail as a fast flight does (it read the floor, which the water does not set)
		local wet = DeepLayout.underwater(Config, pos.X, pos.Y, pos.Z)
		if wet then
			t.airborne, t.peak = false, pos.Y
			if hero.perks.EchoTrail and now >= t.trailAt and MoveGuard.speed(hero) >= TRAIL_SPEED then
				t.trailAt = now + TRAIL_EVERY
				CombatService.burst(
					hero,
					pos,
					P.EchoTrail.radius,
					P.EchoTrail.coeffPerSecond * TRAIL_EVERY,
					true
				)
			end
		elseif inAir then
			if not t.airborne then
				t.airborne = true
				t.peak = pos.Y
			end
			t.peak = math.max(t.peak, pos.Y)
			if hero.perks.EchoTrail and now >= t.trailAt and MoveGuard.speed(hero) >= TRAIL_SPEED then
				t.trailAt = now + TRAIL_EVERY
				CombatService.burst(
					hero,
					pos,
					P.EchoTrail.radius,
					P.EchoTrail.coeffPerSecond * TRAIL_EVERY,
					true
				)
			end
		elseif t.airborne then
			t.airborne = false
			if hero.perks.Quakeheel and t.peak - pos.Y >= P.Quakeheel.fall then
				CombatService.burst(hero, pos, P.Quakeheel.radius, P.Quakeheel.coeff, false)
			end
		end
	end
end

function PerkService.init()
	task.spawn(function()
		while true do
			task.wait(STEP)
			step(os.clock())
		end
	end)
	HeroService.Removed:Connect(function(hero)
		tracks[hero] = nil
	end)
	HeroService.Spawned:Connect(function(hero)
		hero.rage = RageRules.new() -- a fresh body starts calm
	end)
end

return PerkService
