-- FinisherFx: slow-mo finishers on bosses and elites (nate's lore, build plan step 7, K1; Shared.CinemaPlan,
-- Config.Cinema.finisher). The blow that brings down a world boss, the mission's battle form or an elite robot,
-- or ends a boss's phase or cracks a fake's face, slows time on this device for a moment: every hero's
-- animation (HeroAnimator.timeScale) and every effect's particles (FxLib.setTimeScale) run slow, the camera
-- pushes in (CameraController, scaled by Camera motion). The server is never slowed.
-- * By the hero's fx style: Comic shows a big impact word and a hit stop; Anime a freeze frame (a pale,
--   inked moment) and speed lines (CinemaHud draws them).
-- * The finishing player gets the full version; players within Config.Cinema.finisher.near see a shorter one.
-- * Reduce flashing drops the hit stop, the freeze and the white frame; Camera motion Off drops the push.
-- * At most one finisher every `gap` seconds on a screen.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local CinemaPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CinemaPlan"))

local State = require(script.Parent.Parent.State)
local HeroAnimator = require(script.Parent.Parent.Controllers.HeroAnimator)
local EnemyRenderer = require(script.Parent.Parent.Controllers.EnemyRenderer)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local WorldClient = require(script.Parent.Parent.Controllers.WorldClient)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local CombatClient = require(script.Parent.Parent.Controllers.CombatClient)
local FxLib = require(script.Parent.FxLib)
local CombatFx = require(script.Parent.CombatFx)
local CinemaHud = require(script.Parent.Parent.Ui.CinemaHud)
local ImpactFrameFx = require(script.Parent.ImpactFrameFx)
local StoryProps = require(script.Parent.StoryProps)

local FinisherFx = {}

local F = Config.Cinema.finisher
local player = Players.LocalPlayer
local nextAt = 0
local restoreAt = 0
local eliteByType: { [number]: boolean } = {}
for _, e in Config.Enemies do
	if type(e) == "table" and e.typeId and e.elite then
		eliteByType[e.typeId] = true
	end
end

local function restore()
	HeroAnimator.timeScale = 1
	EnemyRenderer.timeScale = 1
	FxLib.setTimeScale(1)
end

-- Play a finisher: what (CinemaPlan.FINISHERS), where it landed, the finishing hero's id (a player's
-- UserId), a seed for the word. Returns the plan, or nil when this screen shows none.
function FinisherFx.play(what: string, at: Vector3, by: number?, seed: number?): CinemaPlan.Finisher?
	if not CinemaPlan.FINISHERS[what] then
		return nil
	end
	local now = os.clock()
	if now < nextAt then
		return nil
	end
	local cam = Workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or at
	local role = CinemaPlan.role(Config, by == player.UserId, (eye - at).Magnitude)
	if not role then
		return nil
	end
	nextAt = now + F.gap
	local plan = CinemaPlan.finisher(
		Config,
		State.hero.fxStyle or "Comic",
		role,
		CameraController.motionOption,
		CameraController.reduceMotion
	)
	-- the time-slow feel (this device only)
	HeroAnimator.timeScale = plan.slow
	EnemyRenderer.timeScale = plan.slow
	FxLib.setTimeScale(plan.slow)
	local stop = math.max(plan.hitStop, plan.freeze)
	if stop > 0 then
		HeroAnimator.freeze(stop) -- the hit stop or the freeze frame holds your own clip still
	end
	if plan.push > 0 then
		CameraController.push(plan.push, true)
	end
	CinemaHud.finisher(plan, CinemaPlan.word(Config, what, seed or math.floor(at.X + at.Z)))
	-- first-30: the blow cuts to its black and white impact frames (Reduce flashing: a gentle hit stop instead)
	ImpactFrameFx.cut("finisher", at)
	AudioController.play("bossPhase", at)
	restoreAt = now + plan.seconds
	local mine = restoreAt
	task.delay(plan.seconds, function()
		if restoreAt == mine then
			restore()
		end
	end)
	return plan
end

-- A beat of slow-mo on your own big blow (2026-11-23, nate: "abilities/powers need to feel cinematic";
-- Config.Cinema.camera.beat): animations and effects on this device run at `slow` for `seconds`. A finisher's
-- own slow wins (never cut short); at most one beat every `gap` s; Camera motion Off or Reduce flashing: none.
local beatNext = 0
function FinisherFx.beat(kind: string)
	local B = Config.Cinema.camera.beat
	local row = B[kind]
	local now = os.clock()
	if not row or now < beatNext or now < restoreAt or CameraController.reduceMotion then
		return
	end
	if CameraController.motion.push <= 0 then
		return
	end
	beatNext = now + B.gap
	HeroAnimator.timeScale = row.slow
	EnemyRenderer.timeScale = row.slow -- a flung robot hangs in the air too
	FxLib.setTimeScale(row.slow)
	restoreAt = now + row.seconds
	local mine = restoreAt
	task.delay(row.seconds, function()
		if restoreAt == mine then
			restore()
		end
	end)
end

-- An enemy went down (CombatClient's DIE): a finisher when it was an elite robot
function FinisherFx.enemyDown(typeId: number, at: Vector3, by: number?, id: number?)
	if eliteByType[typeId] then
		FinisherFx.play("eliteDead", at, by, id)
	end
end

-- Act 3: a freed Spark's light streaks up from a broken cell and away over the city: its Blender look (a glowing
-- core with a twinkle and a halo, Art.Story2 StoryFreedSpark; missions lane 2026-11-23) with a trail, else a ball
local function sparkHome(from: Vector3)
	local ang = math.random() * math.pi * 2
	local delta = Vector3.new(math.cos(ang) * 120, 160, math.sin(ang) * 120)
	local look = StoryProps.place("StoryFreedSpark", CFrame.new(from - Vector3.new(0, 1, 0)), Workspace)
	if look then
		for _, mp in look:GetChildren() do
			if mp:IsA("BasePart") then
				mp.CastShadow = false
				if mp.Name == "StoryFreedSparkCore" then
					local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
					a0.Position, a1.Position = Vector3.new(0, 0.6, 0), Vector3.new(0, -0.6, 0)
					a0.Parent, a1.Parent = mp, mp
					local trail = Instance.new("Trail")
					trail.Attachment0, trail.Attachment1 = a0, a1
					trail.Lifetime = 0.6
					trail.Color = ColorSequence.new(Color3.fromRGB(220, 250, 255))
					trail.LightEmission = 1
					trail.Parent = mp
				end
				TweenService:Create(
					mp,
					TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = mp.CFrame * CFrame.Angles(0, math.pi * 3, 0) + delta }
				):Play()
			end
		end
		Debris:AddItem(look, 1.8)
		return
	end
	local p = Instance.new("Part")
	p.Name = "FreedSpark"
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(220, 250, 255)
	p.Size = Vector3.one * 2
	p.Position = from
	p.Parent = Workspace
	local trail = Instance.new("Trail")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.8, 0), Vector3.new(0, -0.8, 0)
	a0.Parent, a1.Parent = p, p
	trail.Attachment0, trail.Attachment1 = a0, a1
	trail.Lifetime = 0.6
	trail.Color = ColorSequence.new(p.Color)
	trail.LightEmission = 1
	trail.Parent = p
	local to = from + delta
	TweenService
		:Create(p, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = to })
		:Play()
	Debris:AddItem(p, 1.8)
end

function FinisherFx.init()
	CombatClient.BigHit:Connect(function(kind: string)
		FinisherFx.beat(kind)
	end)
	CombatClient.Finish:Connect(function(what: string, typeId: number, at: Vector3, by: number?, id: number?)
		if what == "die" then
			FinisherFx.enemyDown(typeId, at, by, id)
		elseif what == "unmask" then
			FinisherFx.play("unmask", at, by, id)
		elseif what == "waveClear" then
			FinisherFx.play("waveClear", at, by, id) -- (EL 839) the last robot of a fight: a slow-mo beat
		end
	end)
	WorldClient.BossAttack:Connect(function(ev: { [string]: any })
		-- a boss's opening (the prologue's Skylance stuck or dizzy, nate 2026-11-22): a big word over it, a
		-- thud and a short punch so the hero knows to go in now
		-- a world boss spent after its signature move (Config.Boss.opening): the same call over its body
		if ev.k == "strike" and ev.open and not ev.story then
			local b = WorldClient.boss
			local at = if b and b.x
				then Vector3.new(b.x, (b.y or 0) + 30, b.z)
				else Vector3.new(ev.x or 0, (ev.y or 0) + 30, ev.z or 0)
			CombatFx.say(at, "OPENING! HIT IT!", Color3.fromRGB(224, 201, 92), true)
			AudioController.playSpec(Config.Audio.impact.heavy, at, { pitch = 1.1 })
			return
		end
		if ev.k == "open" then
			local at = Vector3.new(ev.x or 0, (ev.y or 0) + 4, ev.z or 0)
			CombatFx.say(
				at,
				Config.Story.openWords[ev.a] or "STUCK! HIT IT!", -- each move's own word (Act 2's bosses too)
				Color3.fromRGB(224, 201, 92),
				true
			)
			AudioController.playSpec(Config.Audio.impact.heavy, at, { pitch = 1.2 })
			CameraController.punch(0.25)
			return
		end
		-- Act 3 (2026-11-22): Crane's fight. A new stolen power's name over him; a Spark cell broken (its light streaks
		-- up and away home); the overload (a white-hot shock, a long shake: the arena breaking up round him)
		if ev.k == "form" and type(ev.name) == "string" then
			local at = Vector3.new(ev.x or 0, (ev.y or 0) + 14, ev.z or 0)
			CombatFx.say(at, ev.name, Color3.fromRGB(154, 215, 225), true)
			FxLib.shock(
				Vector3.new(ev.x or 0, (ev.y or 0) + 0.5, ev.z or 0),
				14,
				Color3.fromRGB(154, 215, 225)
			)
			AudioController.playSpec(Config.Audio.impact.heavy, at, { pitch = 0.8 })
			return
		elseif ev.k == "free" then
			local at = Vector3.new(ev.x or 0, ev.y or 0, ev.z or 0)
			FxLib.burst(at, 5, nil, Color3.fromRGB(220, 250, 255), true)
			sparkHome(at)
			CombatFx.say(at + Vector3.new(0, 4, 0), "SPARK FREED!", Color3.fromRGB(220, 250, 255), true)
			CameraController.punch(0.2)
			return
		elseif ev.k == "overload" then
			local at = Vector3.new(ev.x or 0, (ev.y or 0) + 0.5, ev.z or 0)
			FxLib.shock(at, 30, Color3.fromRGB(255, 250, 230))
			FxLib.burst(at + Vector3.new(0, 6, 0), 10, nil, Color3.fromRGB(231, 221, 194), true)
			CombatFx.say(at + Vector3.new(0, 16, 0), "OVERLOAD!", Color3.fromRGB(211, 119, 92), true)
			CameraController.shake(2.5, 0.6)
			return
		end
		if ev.k == "phase" or ev.k == "dead" then
			local at = Vector3.new(ev.x or 0, ev.y or 0, ev.z or 0)
			local b = WorldClient.boss
			if (ev.x == nil or ev.x == 0) and b and b.x then
				at = Vector3.new(b.x, b.y or 0, b.z)
			end
			FinisherFx.play(if ev.k == "dead" then "bossDead" else "bossPhase", at, ev.by, ev.phase)
		end
	end)
end

return FinisherFx
