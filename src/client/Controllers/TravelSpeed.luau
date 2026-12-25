-- TravelSpeed: this device's side of the travel momentum (the mobility rework, nate 2026-12-25; Shared.Momentum has
-- the rules, Config.Move.momentum the numbers). MoveController steps it every frame and moves with the copy of
-- Config.Move it answers; the camera, the wind, the world's reaction (Fx.TravelFx) and the sounds read k and surge.
-- * fighting(): the server's word (the InFight attribute, MoveGuard): hit or cast in the last few seconds, a time
--   trial, a race or a story scene. The device never decides it is out of a fight by itself.
-- * step: whether the hero is travelling its pick's way now, k, the surge; returns the momentum step.
-- * trick / surge: a well timed release, a bound, an air jump, a dive, a line pull.
-- * Topped fires once as k comes up to full (the big sonic boom), again only after it fell under half.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Momentum = require(Shared:WaitForChild("Momentum"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local player = Players.LocalPlayer

local TravelSpeed = {}
TravelSpeed.k = 0
TravelSpeed.surge = 0
TravelSpeed.fight = false
TravelSpeed.Topped = Signal.new() -- () the hero reached its full travel speed

local st = Momentum.new()
local armed = true

function TravelSpeed.fighting(): boolean
	return player:GetAttribute("InFight") == true
end

function TravelSpeed.reset()
	Momentum.clear(st)
	TravelSpeed.k, TravelSpeed.surge = 0, 0
	armed = true
end

-- Is the hero travelling its pick's way in this mode? on: its fast button or stick (Boost, the sprint, the stick in
-- flight). Returns that, the ramp's share and the most k this way builds.
local AIR = { air = true, glide = true, dash = true }
local FREE_RUN = {
	air = true,
	glide = true,
	flip = true,
	wall = true,
	wallrun = true,
	crawl = true,
	feelVault = true,
	poleSwing = true,
	feelRoll = true,
}
function TravelSpeed.way(
	cfg: any,
	pick: string,
	mode: string,
	on: boolean,
	boosting: boolean
): (boolean, number, number?)
	local T = cfg.mobility[pick] and cfg.mobility[pick].travel
	if not T then
		return false, 0, nil
	end
	if pick == "flight" then
		return mode == "fly" and on, if boosting then T.rate else T.cruiseRate, nil
	elseif pick == "speed" then
		return (mode == "ground" and on)
			or mode == "air"
			or mode == "wall"
			or mode == "wallrun"
			or mode == "water"
			or mode == "powerSlide",
			T.rate,
			nil
	elseif pick == "leap" then
		return AIR[mode] == true or mode == "bound", T.rate, nil
	elseif pick == "acrobat" then
		return (mode == "ground" and on) or FREE_RUN[mode] == true,
			T.rate,
			if st.chain > 0 or mode == "wallrun" or mode == "poleSwing" then nil else T.ground
	elseif pick == "swing" then
		return mode == "swing" or AIR[mode] == true, T.rate, nil
	end
	return false, 0, nil
end

-- One frame; returns the momentum step to move at (Momentum.config's level)
function TravelSpeed.step(
	cfg: any,
	pick: string,
	mode: string,
	speed: number,
	on: boolean,
	boosting: boolean,
	stopped: boolean, -- stunned, rooted, Downed: it all goes
	dt: number
): number
	local fight = TravelSpeed.fighting() or stopped
	TravelSpeed.fight = fight
	local going, rate, most = TravelSpeed.way(cfg, pick, mode, on, boosting)
	Momentum.step(cfg, st, speed, going, fight, rate, most, dt)
	TravelSpeed.k, TravelSpeed.surge = st.k, st.surge
	if st.k >= 0.97 then
		if armed then
			armed = false
			TravelSpeed.Topped:Fire()
		end
	elseif st.k < 0.5 then
		armed = true
	end
	return Momentum.level(cfg, st.k)
end

function TravelSpeed.trick(amount: number, chain: number?)
	if not TravelSpeed.fight then
		Momentum.trick(st, amount, chain)
	end
end

function TravelSpeed.addSurge(cfg: any, amount: number)
	if not TravelSpeed.fight and amount > 0 then
		Momentum.addSurge(cfg, st, amount)
		TravelSpeed.surge = st.surge
	end
end

return TravelSpeed
