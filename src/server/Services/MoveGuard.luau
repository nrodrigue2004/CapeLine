-- MoveGuard: samples every hero's position (spec: Anti-exploit > Speed and teleport, Flight).
-- * 30 Hz position history for the lag rewind in hit checks (PosHistory).
-- * 10 Hz speed check (MoveCheck) against the hero's style cap (x speed buffs) x 1.15. A fail pulls the hero
--   back to the last good spot (MoveCorrect), after one sample's wait for a grant still on its way. Only teleport-sized jumps count as strikes; 3 in 10 minutes kick with a
--   generic message. Nothing is banned automatically (Config.Safety).
-- * Boost drains stamina on the server too, so a client that never runs out still gets the cruise cap.
-- * The travel momentum (the mobility rework, nate 2026-12-25; Shared.Momentum): this service says who is in a fight
--   (hit or cast in the last few seconds; a trial, a race or a story scene keeps the control speeds too) with the
--   player's InFight attribute. Out of one the caps are the pick's travel ones; once one starts they stay open a
--   moment and close behind the device's own easing (Momentum.guardStep), so nobody honest is pulled back.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Status = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Status"))
local MoveMath = require(Shared:WaitForChild("MoveMath"))
local MoveCheck = require(Shared:WaitForChild("MoveCheck"))
local HitFeel = require(Shared:WaitForChild("HitFeel")) -- the slide and roll dodges (EL 839)
local PosHistory = require(Shared:WaitForChild("PosHistory"))
local Travel = require(Shared:WaitForChild("Travel"))
local ClimbMath = require(Shared:WaitForChild("ClimbMath"))
local LabRules = require(Shared:WaitForChild("LabRules"))
local DeepLayout = require(Shared:WaitForChild("DeepLayout"))
local MorphRules = require(Shared:WaitForChild("MorphRules")) -- the Coilfin's swim (Morph, 2026-11-21)
local Momentum = require(Shared:WaitForChild("Momentum")) -- the travel speed (2026-12-25)

local HeroService = require(script.Parent.HeroService)
local PerfMonitor = require(script.Parent.PerfMonitor)

local MoveGuard = {}

type Track = {
	check: MoveCheck.State,
	history: PosHistory.History,
	boosting: boolean,
	stamina: number,
	graceUntil: number,
	corrections: number,
	freeUntil: number?,
	drainAt: number, -- when the boost last drained (regen waits Config.Move.stamina.regenDelay after it)
	allowCap: number?, -- a ride's speed (surfing a vehicle, carried by a squadmate: RideService.allow) until allowUntil
	allowUntil: number?,
	wantBoost: boolean?, -- (polish pass 26) the device's last MoveBoost: still boosting there
	travel: Momentum.Guard, -- the travel caps, open out of a fight (2026-12-25)
	castAt: number, -- the last cast that was a fight (never a travel power)
}

local tracks: { [number]: Track } = {}

local function newTrack(pos: Vector3, now: number): Track
	return {
		check = MoveCheck.new(pos.X, pos.Y, pos.Z, now),
		history = PosHistory.new(Config.Combat.historyKeep),
		boosting = false,
		stamina = Config.Move.stamina.max,
		graceUntil = now + 1,
		corrections = 0,
		drainAt = -math.huge,
		travel = Momentum.newGuard(),
		castAt = -math.huge,
	}
end

-- Keep a hero at the control speeds until `untilT` (os.clock): a time trial, a race
function MoveGuard.holdPace(hero: any, untilT: number)
	hero.paceUntil = math.max(hero.paceUntil or 0, untilT)
end

-- Is the hero in a fight (or held to the control speeds)? Tells its device when that changes.
local function fightNow(hero: any, t: Track, now: number): boolean
	if hero.lastCast ~= hero.travelCast then
		t.castAt = math.max(t.castAt, hero.lastCast)
	end
	local player = hero.player :: Player
	local on = Momentum.fighting(
		Config.Move,
		now - math.max(t.castAt, hero.lastDamaged),
		player:GetAttribute("Pvp") == true,
		hero.scene ~= nil or now < (hero.paceUntil or 0)
	)
	if (player:GetAttribute("InFight") == true) ~= on then
		player:SetAttribute("InFight", on or nil)
	end
	return on
end

local function trackFor(hero: any, pos: Vector3, now: number): Track
	local t = tracks[hero.id]
	if not t then
		t = newTrack(pos, now)
		tracks[hero.id] = t
	end
	return t
end

-- A legal jump (respawn, fast travel, mission pocket): accept the new spot
-- GuardService sets this: (player, kind) counts a strike (M8)
MoveGuard.strikeHook = nil :: ((Player, string) -> ())?

-- The check also expects the hero at the new spot for Safety.teleportKeep seconds, so a device whose lag
-- outlasts the 1 s grace is not pulled back to where it came from when the move finally lands there.
MoveGuard.onReset = nil :: ((hero: any) -> ())? -- RideService: a server move ends a carry or a surf
function MoveGuard.reset(hero: any)
	if MoveGuard.onReset then
		(MoveGuard.onReset :: (any) -> ())(hero)
	end
	if HeroService.byId(hero.id) ~= hero then
		return -- left (or respawned as a new hero) while being moved: no track for a gone hero
	end
	local pos = HeroService.position(hero)
	if pos then
		local now = os.clock()
		local t = trackFor(hero, pos, now)
		MoveCheck.reset(t.check, pos.X, pos.Y, pos.Z, now)
		MoveCheck.expect(t.check, pos.X, pos.Y, pos.Z, now + Config.Safety.teleportKeep)
		t.graceUntil = now + 1
	end
end

-- A server-approved burst such as Dash Strike
function MoveGuard.grant(hero: any, distance: number)
	local t = tracks[hero.id]
	if t then
		MoveCheck.grant(t.check, distance, os.clock())
	end
end

-- Car and tram surfing and the hero carry (EL 879, RideService): the hero may move as fast as `cap` (the
-- vehicle it rides, the squadmate carrying it) until `untilT` (os.clock); never slower than its own cap
function MoveGuard.allow(hero: any, cap: number, untilT: number)
	local t = tracks[hero.id]
	if t then
		t.allowCap = math.max(if t.allowUntil and os.clock() < t.allowUntil then t.allowCap or 0 else 0, cap)
		t.allowUntil = math.max(t.allowUntil or 0, untilT)
	end
end

-- Where the hero was over the last `window` seconds, every `step` s (newest first): { { x, y, z } }
function MoveGuard.trail(hero: any, window: number, step: number): { { number } }
	local t = tracks[hero.id]
	local out = {}
	if not t then
		return out
	end
	local now = os.clock()
	local k = 0
	while k * step <= window do
		local x, y, z = PosHistory.at(t.history, now - k * step)
		if x then
			table.insert(out, { x, y :: number, z :: number })
		end
		k += 1
	end
	return out
end

-- Rewound position for hit checks (attacker lag, at most 150 ms)
function MoveGuard.rewound(hero: any, latency: number): Vector3?
	local t = tracks[hero.id]
	if t then
		local x, y, z = PosHistory.rewind(t.history, os.clock(), latency, Config.Combat.rewindMax)
		if x then
			return Vector3.new(x, y :: number, z :: number)
		end
	end
	return HeroService.position(hero)
end

-- Studs per second over the last 0.2 s (Speedster Momentum)
function MoveGuard.speed(hero: any): number
	local t = tracks[hero.id]
	if not t then
		return 0
	end
	local now = os.clock()
	local x1, y1, z1 = PosHistory.at(t.history, now)
	local x0, y0, z0 = PosHistory.at(t.history, now - 0.2)
	if not x1 or not x0 then
		return 0
	end
	local dx, dy, dz = x1 - x0, (y1 :: number) - (y0 :: number), (z1 :: number) - (z0 :: number)
	return math.sqrt(dx * dx + dy * dy + dz * dz) / 0.2
end

-- The hero's top speed over the last `window` seconds, in 0.1 s steps (ImpactService: a ram claimed at a wall
-- must be no faster than the hero really moved just before it, while the wall has already stopped it)
function MoveGuard.peakSpeed(hero: any, window: number): number
	local t = tracks[hero.id]
	if not t then
		return 0
	end
	local now = os.clock()
	local top = 0
	local steps = math.max(1, math.floor(window / 0.1 + 0.5))
	for k = 0, steps - 1 do
		local x1, y1, z1 = PosHistory.at(t.history, now - k * 0.1)
		local x0, y0, z0 = PosHistory.at(t.history, now - (k + 1) * 0.1)
		if x1 and x0 then
			local dx, dy, dz = x1 - x0, (y1 :: number) - (y0 :: number), (z1 :: number) - (z0 :: number)
			top = math.max(top, math.sqrt(dx * dx + dy * dy + dz * dz) / 0.1)
		end
	end
	return top
end

-- How far the hero has dropped from the highest point of the last `window` seconds (the ground pound needs
-- a real fall, so a client cannot pound on flat ground)
function MoveGuard.dropped(hero: any, window: number): number
	local t = tracks[hero.id]
	if not t then
		return 0
	end
	local now = os.clock()
	local _, y1 = PosHistory.at(t.history, now)
	if not y1 then
		return 0
	end
	local top = y1 :: number
	for k = 1, 10 do
		local _, y = PosHistory.at(t.history, now - window * k / 10)
		if y and (y :: number) > top then
			top = y :: number
		end
	end
	return top - (y1 :: number)
end

-- Zero G (Weightless capstone): boosting costs no stamina for a while
function MoveGuard.freeStamina(hero: any, untilT: number)
	local t = tracks[hero.id]
	if t then
		t.freeUntil = untilT
	end
end

function MoveGuard.stamina(hero: any): number
	local t = tracks[hero.id]
	return if t then t.stamina else Config.Move.stamina.max
end

-- Is the hero boosting now (the server's own mirror of it)?
function MoveGuard.boosting(hero: any): boolean
	local t = tracks[hero.id]
	return t ~= nil and t.boosting
end

-- The mobility moves (MoveActService): a cost taken off the stamina mirror (Barrel Roll, Blazing Ram) or a refill
-- (Slipstream); the device does the same sum on its own copy
function MoveGuard.spend(hero: any, amount: number)
	local t = tracks[hero.id]
	if t then
		local cap = HeroService.moveConfig(hero).stamina.max
		t.stamina = math.clamp(t.stamina - amount, 0, cap)
		if amount > 0 then
			t.drainAt = os.clock()
		end
		if t.stamina <= 0 then
			t.boosting = false
		end
	end
end

local function correct(hero: any, t: Track)
	local player = hero.player
	local root = HeroService.rootPart(hero)
	if not player or not root then
		return
	end
	local c = t.check
	local pos = Vector3.new(c.x, c.y, c.z)
	t.corrections += 1
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.new(pos) * root.CFrame.Rotation
	Net.fire("MoveCorrect", player, pos)
end

function MoveGuard.init()
	-- looks only (HeroAnimator poses the hero on other devices); the speed checks never trust it
	Net.on("MoveMode", function(player, mode: number)
		player:SetAttribute("Move", mode)
	end)
	-- the Swing's line, for other devices to draw (looks only): a Swing hero's anchor within the line's reach
	Net.on("MoveLine", function(player, at: Vector3)
		local hero = HeroService.get(player)
		local root = hero and HeroService.rootPart(hero)
		local ok = hero ~= nil
			and root ~= nil
			and hero.mobility == "swing"
			and at.Magnitude > 1e-3
			and at == at -- not NaN
			and (at - root.Position).Magnitude
				<= HeroService.moveConfig(hero).mobility.swing.up.range * 1.5
		player:SetAttribute("SwingAt", if ok then at else nil)
	end)
	-- move-2: an Acrobat's flip dodges for its i-frames, timed on the server's own clock (the cooldown with 15% slack
	-- for lag); a stunned, Downed or other-pick hero gets nothing. The flip's burst sits inside the Acrobat's cap,
	-- and the grant covers a late packet so it never pulls back
	Net.on("MoveFlip", function(player)
		local hero = HeroService.get(player)
		if
			not hero
			or not hero.alive
			or hero.downed
			or hero.mobility ~= "acrobat"
			or HeroService.disabled(hero)
		then
			return
		end
		local cfg = HeroService.moveConfig(hero)
		local now = os.clock()
		local ok, untilT = ClimbMath.flipOk(cfg, hero.flipAt or -math.huge, now, 0.85)
		if not ok then
			return
		end
		hero.flipAt = now
		hero.dodgeUntil = untilT
		local f = cfg.mobility.acrobat.flip
		MoveGuard.grant(hero, f.speed * f.time + 4)
	end)
	-- hit feel (EL 839): a power slide's start or a landing roll dodges robot, boss and PvP hits for a beat
	-- (Shared.HitFeel.evade: its window on this clock, at most once every cooldown); a stunned or Downed hero none
	local EVADE_KINDS = { "slide", "roll" }
	Net.on("MoveEvade", function(player, n: number)
		local hero = HeroService.get(player)
		if not hero or not hero.alive or hero.downed or HeroService.disabled(hero) then
			return
		end
		local now = os.clock()
		local ok, untilT =
			HitFeel.evade(Config.Combat.feel, EVADE_KINDS[n] or "", hero.evadeAt or -math.huge, now)
		if ok then
			hero.evadeAt = now
			hero.dodgeUntil = math.max(hero.dodgeUntil or 0, untilT)
		end
	end)
	HeroService.Dodged:Connect(function(hero)
		if hero.player then
			Net.fire("MoveDodged", hero.player)
		end
	end)
	Net.on("MoveBoost", function(player, on: boolean)
		local hero = HeroService.get(player)
		if hero then
			local t = tracks[hero.id]
			if t then
				t.wantBoost = on
				t.boosting = on
					and hero.styles.flight == true
					and t.stamina >= HeroService.moveConfig(hero).stamina.boostMin
			end
		end
	end)
	HeroService.Spawned:Connect(function(hero)
		tracks[hero.id] = nil
		if hero.player then
			hero.player:SetAttribute("SwingAt", nil) -- a new body has no line out
		end
		task.defer(MoveGuard.reset, hero)
	end)
	HeroService.Removed:Connect(function(hero)
		tracks[hero.id] = nil
	end)

	local histAcc, checkAcc = 0, 0
	local histStep = 1 / Config.Combat.historyRate
	local checkStep = 1 / Config.Safety.sampleRate
	RunService.Heartbeat:Connect(FrameProf.wrap("MoveGuard", function(dt)
		local t0 = os.clock()
		histAcc += dt
		checkAcc += dt
		local now = os.clock()
		if histAcc >= histStep then
			histAcc = 0
			for _, hero in HeroService.all() do
				local pos = HeroService.position(hero)
				if pos then
					local t = trackFor(hero, pos, now)
					PosHistory.push(t.history, now, pos.X, pos.Y, pos.Z)
				end
			end
		end
		if checkAcc >= checkStep then
			local step = checkAcc
			checkAcc = 0
			for _, hero in HeroService.all() do
				local pos = HeroService.position(hero)
				if pos and hero.player and (hero.alive or hero.downed) then -- a Downed crawl is checked too
					local t = trackFor(hero, pos, now)
					-- side-content: the hero's own Config.Move (its trained mobility ranks), as on its device
					-- (2026-12-25) moved toward its travel speeds while the travel caps are open
					local moveCfg = HeroService.moveConfig(hero)
					local open = Momentum.guardStep(moveCfg, t.travel, fightNow(hero, t, now), step)
					moveCfg = Momentum.config(
						moveCfg,
						hero.mobility,
						math.ceil(open * moveCfg.momentum.steps - 1e-6)
					)
					-- server stamina mirror
					-- (polish pass 26) any Weightless (zeroG) boosts free, as the device's does (MoveController's fly
					-- step): only the capstone's freeStamina counted here, so a Flight hero boosting through a plain
					-- Weightless ran the mirror dry, and after it the device's full bar boosted against the cruise cap
					-- (pulled back every sample until Boost was let go)
					local free = (t.freeUntil ~= nil and now < (t.freeUntil :: number))
						or Status.has(hero.status, "zeroG", now)
						or LabRules.freeStamina(hero.lab) -- Studio's Test Lab: infinite stamina
					local drain = t.boosting and not free
					t.stamina = MoveMath.staminaStep(moveCfg, t.stamina, true, drain, step, now - t.drainAt)
					if drain then
						t.drainAt = now
					end
					if t.stamina <= 0 then
						t.boosting = false
					elseif
						not t.boosting
						and t.wantBoost
						and hero.styles.flight == true
						and t.stamina >= moveCfg.stamina.boostMin
					then
						-- (polish pass 26) the device still boosts (its bar was fuller than this mirror's): the
						-- mirror takes it back up once it has boostMin again, never cruise-capped the whole hold
						t.boosting = true
					end
					-- a fast-travel flight (gap polish 2026-11-19): free while the body stays on the trip's arc;
					-- off it the normal check runs and pulls the hero back (BeaconService sets travelRoute)
					local route = hero.travelRoute
					local onRoute = route ~= nil
						and Travel.routeGap(
								route.from.X,
								route.from.Y,
								route.from.Z,
								route.to.X,
								route.to.Y,
								route.to.Z,
								pos.X,
								pos.Y,
								pos.Z
							)
							<= Config.World.beacon.routeSlack
					if now < t.graceUntil or onRoute then
						MoveCheck.reset(t.check, pos.X, pos.Y, pos.Z, now)
					else
						-- travel powers: a ride's own speed; Weightless lets anyone fly for its time; speed buffs
						-- (and a class's run bonus) scale the cap as they scale the client's run
						local class = Config.Classes[hero.classId]
						local cap = MoveMath.guardCap(moveCfg, hero.styles, t.boosting, {
							ride = Status.value(hero.status, "ride", now, 0),
							zeroG = Status.has(hero.status, "zeroG", now),
							speedBuff = Status.value(hero.status, "speed", now, 0),
							classSpeed = class and class.moveSpeed or 0,
							slip = Status.value(hero.status, "slip", now, 0), -- Slipstream (MoveActService)
						})
						-- the Coilfin (Morph, 2026-11-21): in the water it swims faster, and the cap grows by the same share
						local swim = Status.value(hero.status, "swim", now, 0)
						if swim > 0 then
							cap *= MorphRules.swimMult(
								swim,
								DeepLayout.underwater(Config, pos.X, pos.Y, pos.Z)
							)
						end
						-- a ride (EL 879): surfing a vehicle or carried by a squadmate moves at its speed
						if t.allowUntil and now < t.allowUntil then
							cap = math.max(cap, t.allowCap or 0)
						end
						local ok, strike, wait =
							MoveCheck.sample(t.check, pos.X, pos.Y, pos.Z, now, cap, moveCfg, Config.Safety)
						if not ok and not wait then
							correct(hero, t)
							if strike then
								warn(string.format("[MoveGuard] strike for %s (%d)", hero.name, hero.id))
								if MoveGuard.strikeHook then
									-- GuardService (M8) counts every kind of strike together
									MoveGuard.strikeHook(hero.player :: Player, "speed")
								else
									local kick = MoveCheck.addStrike(t.check, now, Config.Safety)
									if kick and not RunService:IsStudio() then
										(hero.player :: Player):Kick("Connection problem. Please rejoin.")
									end
								end
							end
						end
					end
				end
			end
		end
		PerfMonitor.add("move", (os.clock() - t0) * 1000)
	end))
	Players.PlayerRemoving:Connect(function(player)
		tracks[player.UserId] = nil
	end)
end

return MoveGuard
