-- BossFightFx: every boss fight's cinema on this device (2026-11-23, Everything Left 884; nate: "these boss fights
-- aren't hitting because they aren't cinematic at all and aren't fun or satisfying"; Config.Cinema.boss, the rules in
-- Shared.BossCinema). The world bosses, the War-Frame, the mission bosses, the famous fakes and the evil twin all get:
-- 1. the entrance (Boss.Attack intro from MissionService / OpeningService, a world boss's landing): the name card with
--    the bossIntro sting, the boss's landing slam (ring, dust, shake, its slam clip) and a camera push in on it
--    (CameraController.bossShot "intro": skippable by any key or tap, wall-safe, waits for a cutscene to end);
-- 2. every wind-up: the boss glows hotter (a Highlight) and a rising whine plays while the telegraph fills (the
--    telegraph itself is BossTelegraph's); the strike thuds near it;
-- 3. the opening after a big move: its head spits sparks and a gold outline while it lasts; your hits on it
--    hold a hit stop, flinch it and read bigger (CombatClient.bossOf);
-- 4. a stagger at each phase line (the finisher's bossPhase beat is FinisherFx's): Lane B's bossStagger sting, a camera
--    punch and shake, shell chunks flung off it; a boss with no phases of its own (the evil twin) staggers here at
--    Config.Cinema.boss.stagger.lines;
-- 5. hits on a boss: see 3 (heavy hits and crits always; any hit in its opening);
-- 6. the finisher (Boss.Attack dead; FinisherFx plays its slow-mo): the camera's orbit round it, the victory sting and
--    BOSS DEFEATED (a world boss's banner and sting are WorldFx's and Juice's).
-- Camera motion Off or Reduce flashing: no camera moves, no hit stop (CameraController); counts by preset.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BossCinema = require(Shared:WaitForChild("BossCinema"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local State = require(script.Parent.Parent.State)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local EnemyRenderer = require(script.Parent.Parent.Controllers.EnemyRenderer)
local WorldClient = require(script.Parent.Parent.Controllers.WorldClient)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local CombatClient = require(script.Parent.Parent.Controllers.CombatClient)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local CinemaHud = require(script.Parent.Parent.Ui.CinemaHud)
local CombatFx = require(script.Parent.CombatFx)
local FxLib = require(script.Parent.FxLib)
local DebrisBudget = require(script.Parent.DebrisBudget)
local WorldFx = require(script.Parent.WorldFx)
local FinisherFx = require(script.Parent.FinisherFx)

local BossFightFx = {}

local CB = Config.Cinema.boss
local player = Players.LocalPlayer
local GOLD = Color3.fromRGB(CB.opening.outline[1], CB.opening.outline[2], CB.opening.outline[3])
local HOT = Color3.fromRGB(CB.windup.color[1], CB.windup.color[2], CB.windup.color[3])
local SCRAP = Color3.fromRGB(120, 124, 132)
local WORLD = -1 -- the drawn world boss's key in the tables below

local folder: Folder
-- the mission bosses this device was told of (Boss.Attack intro), with the health last seen (the twin's staggers)
local bosses: { [number]: { frac: number, twin: boolean } } = {}
local openUntil: { [number]: number } = {}
type Glow = { hl: Highlight, start: number, dur: number }
local glows: { [number]: Glow } = {}
type Stars = { id: number, parts: { BasePart }, untilT: number, hl: Highlight? }
local stars: { Stars } = {}
-- a boss shot waiting for the camera to be free (a cutscene ending): its kind, where (a function: it moves), until
type Pending = { kind: string, at: () -> (Vector3?, number), untilT: number, from: number }
local pending: Pending? = nil

local function preset(): string
	return QualityController.name
end

local function flashy(): boolean
	return not (CombatFx.reduceFlashing or FxLib.reduceFlashing)
end

local function heroPos(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

local function near(at: Vector3, r: number): boolean
	local p = heroPos()
	return p ~= nil and (p - at).Magnitude <= r
end

-- A boss's model on this device: a mission boss's robot, else the drawn world boss (or the War-Frame)
local function modelOf(id: number?): (Model?, number)
	if id and id ~= WORLD then
		local m = EnemyRenderer.modelOf(id)
		if m then
			return m, m:GetExtentsSize().Y
		end
		return nil, 8
	end
	if id == WORLD then
		return WorldFx.bossModel()
	end
	return nil, 8 -- a story event that names no boss: only its point
end

-- Where a boss stands now (its feet) and its height; the event's point when it is not drawn
local function whereOf(id: number?, ev: { [string]: any }?): (Vector3?, number)
	local m, h = modelOf(id)
	if id and id ~= WORLD then
		local p = EnemyRenderer.position(id)
		if p then
			return p - Vector3.new(0, math.min(h * 0.5, 4), 0), h
		end
	elseif id == WORLD and m then
		return m:GetPivot().Position, h
	end
	if ev and ev.x then
		return Vector3.new(ev.x, ev.y or 0, ev.z), h
	end
	return nil, h
end

---------------------------------------------------------------------------
-- 1. The entrance
---------------------------------------------------------------------------

local function slam(at: Vector3, id: number?)
	local S = CB.intro.slam
	CombatFx.slam(at, S.ring)
	FxLib.dust(at + Vector3.new(0, 0.4, 0), S.dust)
	FxLib.shock(at + Vector3.new(0, 0.6, 0), S.ring * 1.4, HOT)
	if near(at, CB.intro.reach) then
		CameraController.shake(S.shake[1], S.shake[2])
	end
	if id and id ~= WORLD then
		EnemyRenderer.act(id, CB.intro.pose)
	end
	AudioController.playSpec(Config.Audio.impact.heavy, at, { pitch = 0.7 })
end

local function queueShot(kind: string, at: () -> (Vector3?, number), from: number)
	pending = { kind = kind, at = at, untilT = from + CB.intro.wait, from = from }
end

local function intro(ev: { [string]: any })
	local id = ev.id
	if id then
		local cfg = EnemyRenderer.cfgOf(id)
		bosses[id] = { frac = 1, twin = cfg ~= nil and cfg.twin ~= nil }
	end
	if ev.noCard then
		AudioController.play("bossIntro")
	elseif ev.boss then
		CinemaHud.nameCard(ev.boss) -- the world boss's card (its portrait and the bossIntro sting)
	elseif type(ev.name) == "string" then
		CinemaHud.nameCard("", ev.name, ev.title or "")
		AudioController.play("bossIntro")
	end
	task.delay(CB.intro.delay, function()
		local at = whereOf(id, ev)
		if at then
			slam(at, id)
		end
	end)
	queueShot("intro", function()
		return whereOf(id, ev)
	end, os.clock() + CB.intro.delay)
end

---------------------------------------------------------------------------
-- 2. The wind-up
---------------------------------------------------------------------------

local function glowOn(key: number, t: number)
	local m = modelOf(key)
	if not m or not flashy() then
		return
	end
	local g = glows[key]
	if not g or not g.hl.Parent then
		local hl = Instance.new("Highlight")
		hl.Name = "BossWindup"
		hl.FillColor = HOT
		hl.OutlineColor = HOT
		hl.OutlineTransparency = 0.3
		hl.DepthMode = Enum.HighlightDepthMode.Occluded
		hl.FillTransparency = 1
		hl.Parent = m
		g = { hl = hl, start = 0, dur = 1 }
		glows[key] = g
	end
	local gg = g :: Glow
	gg.start, gg.dur = os.clock(), math.max(t, 0.1)
end

local function glowOff(key: number)
	local g = glows[key]
	if g then
		glows[key] = nil
		local hl = g.hl
		TweenService:Create(hl, TweenInfo.new(0.25), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
		Debris:AddItem(hl, 0.3)
	end
end

local function whine(at: Vector3, t: number)
	local W = CB.windup.whine
	if not near(at, CB.windup.hit.near * 3) then
		return
	end
	for k = 1, W.n do
		task.delay(BossCinema.whineAt(Config, k, t), function()
			AudioController.play(W.row, nil, { pitch = BossCinema.whinePitch(Config, k), volume = W.volume })
		end)
	end
end

local function keyOf(ev: { [string]: any }): number?
	if ev.id then
		return ev.id
	end
	if not ev.story and ev.src == "boss" then
		return WORLD
	end
	return nil
end

local function warn(ev: { [string]: any })
	local key = keyOf(ev)
	if not key then
		return
	end
	local t = ev.t or 1
	glowOn(key, t)
	whine(Vector3.new(ev.x or 0, ev.y or 0, ev.z or 0), t)
end

local function strike(ev: { [string]: any })
	local key = keyOf(ev)
	if not key then
		return
	end
	glowOff(key)
	local at = Vector3.new(ev.x or 0, ev.y or 0, ev.z or 0)
	if key ~= WORLD then
		EnemyRenderer.act(key, "slam")
	end
	if near(at, CB.windup.hit.near + (ev.r or 0)) then
		local H = CB.windup.hit
		CameraController.shake(H.shake[1], H.shake[2])
		AudioController.playSpec(Config.Audio.impact.heavy, at, { pitch = 0.8 })
	end
end

---------------------------------------------------------------------------
-- 3. The opening
---------------------------------------------------------------------------

-- one hot sliver off the overloaded machine (tone pass, nate 2026-12-24: the opening's marks were gold cartoon stars
-- circling its head; now its head spits sparks for as long as it stands open)
local function starPart(): BasePart
	local size = CB.opening.starSize
	local p: BasePart = Instance.new("Part")
	p.Size = Vector3.new(size * 0.16, size * 0.16, size * 1.1)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(219, 165, 111)
	p.Parent = folder
	return p
end

local function clearStars(id: number)
	for i = #stars, 1, -1 do
		local s = stars[i]
		if s.id == id then
			for _, p in s.parts do
				p:Destroy()
			end
			if s.hl then
				s.hl:Destroy()
			end
			table.remove(stars, i)
		end
	end
end

local function opening(id: number, t: number)
	openUntil[id] = os.clock() + t
	clearStars(id)
	local row: Stars = { id = id, parts = {}, untilT = os.clock() + t, hl = nil }
	for _ = 1, BossCinema.count(CB.opening.stars, preset()) do
		table.insert(row.parts, starPart())
	end
	local m = modelOf(id)
	if m and flashy() then
		local hl = Instance.new("Highlight")
		hl.Name = "BossOpening"
		hl.FillTransparency = 1
		hl.OutlineColor = GOLD
		hl.OutlineTransparency = 0
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.Parent = m
		row.hl = hl
	end
	table.insert(stars, row)
	glowOff(id)
end

local function starStep(now: number)
	for i = #stars, 1, -1 do
		local s = stars[i]
		local at, h = whereOf(s.id)
		if now >= s.untilT or not at then
			clearStars(s.id)
		else
			local n = #s.parts
			local r = math.max(2, h * 0.18)
			local top = (at :: Vector3) + Vector3.new(0, h + 1, 0)
			for k, p in s.parts do
				-- each flies out of the head, arcs over and starts again, in turn (spin: how many a second)
				local t = (now * CB.opening.spin * 1.5 + k / n) % 1
				local a = k / n * math.pi * 2 + math.floor(now * CB.opening.spin * 1.5 + k / n) * 1.7
				local dir = Vector3.new(math.cos(a), 0, math.sin(a))
				local pos = top + dir * r * 2.4 * t + Vector3.new(0, r * (2.4 * t - 3.4 * t * t), 0)
				local way = dir * 2.4 + Vector3.new(0, 2.4 - 6.8 * t, 0)
				p.CFrame = CFrame.lookAt(pos, pos + way)
			end
		end
	end
end

-- CombatClient's question for a hit: is it on a boss, and is the boss in its opening?
local function bossOf(id: number, at: Vector3): (boolean, boolean)
	local now = os.clock()
	if bosses[id] then
		return true, (openUntil[id] or 0) > now
	end
	local cfg = EnemyRenderer.cfgOf(id)
	if cfg and cfg.miniBoss then
		return true, (openUntil[id] or 0) > now
	end
	-- a world boss's (or the War-Frame's) hit boxes are server targets: a hit on one near its drawn body
	local focus, h = WorldFx.bossFocus()
	if focus and (at - focus).Magnitude <= math.max(h, 12) then
		return true, (openUntil[WORLD] or 0) > now
	end
	return false, false
end

-- CombatClient's hit on a boss: a world boss's (or the War-Frame's) joints bend where it lands (EL 210, Shared.BossRig);
-- a mission boss's robot already recoils through EnemyRenderer.impact
local function bossImpact(id: number, at: Vector3, dir: Vector3, heavy: boolean)
	if bosses[id] or EnemyRenderer.cfgOf(id) then
		return
	end
	WorldFx.bossHit(at, dir, heavy)
end

---------------------------------------------------------------------------
-- 4. The stagger
---------------------------------------------------------------------------

local function chunks(from: Vector3, metal: Color3?)
	local S = CB.stagger
	local n = DebrisBudget.lease(BossCinema.count(S.chunks, preset()), S.chunkLife)
	for i = 1, n do
		local c = Instance.new("Part")
		c.Size = Vector3.new(math.random(8, 18), math.random(4, 10), math.random(8, 16)) / 10
		c.CFrame = CFrame.new(from + Vector3.new(0, i * 0.2, 0))
			* CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		c.Color = (metal or SCRAP):Lerp(Color3.new(1, 1, 1), math.random() * 0.25)
		c.Material = Enum.Material.Metal
		c.CanCollide = true
		c.CanQuery = false
		c.CanTouch = false
		c.CastShadow = false
		c.Parent = folder
		local a = math.random() * math.pi * 2
		c.AssemblyLinearVelocity = Vector3.new(math.cos(a), 0.9 + math.random() * 0.6, math.sin(a))
			* S.chunkSpeed
			* (0.6 + math.random() * 0.5)
		c.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)
			* 14
		task.delay(S.chunkLife - 0.6, function()
			if c.Parent then
				TweenService:Create(c, TweenInfo.new(0.5), { Transparency = 1 }):Play()
			end
		end)
		Debris:AddItem(c, S.chunkLife)
	end
end

local function stagger(key: number?, ev: { [string]: any }?)
	local at, h = whereOf(key, ev)
	if not at then
		return
	end
	local mid = (at :: Vector3) + Vector3.new(0, h * 0.6, 0)
	local S = CB.stagger
	AudioController.play("bossStagger", mid)
	CameraController.punch(S.punch)
	if near(mid, CB.intro.reach) then
		CameraController.shake(S.shake[1], S.shake[2])
	end
	chunks(mid, if key and key ~= WORLD then EnemyRenderer.metalOf(key) else nil)
	FxLib.burst(mid, math.max(4, h * 0.4), nil, GOLD, true)
	if key and key ~= WORLD then
		local hp = heroPos()
		EnemyRenderer.impact(key, if hp then mid - hp else Vector3.zAxis, true, 0)
	end
	if key then
		openUntil[key] = 0
		clearStars(key)
	end
end

-- The evil twin has no phases of its own: it staggers here as its health crosses the stagger lines
local function twinStep()
	for id, b in bosses do
		local f = EnemyRenderer.healthOf(id)
		if f == nil then
			continue
		end
		if not b.twin then
			local cfg = EnemyRenderer.cfgOf(id) -- (it may not have been drawn yet at its intro)
			b.twin = cfg ~= nil and cfg.twin ~= nil
		end
		if b.twin then
			local line = BossCinema.crossed(CB.stagger.lines, b.frac, f)
			if line then
				local at = whereOf(id)
				stagger(id)
				if at then
					FinisherFx.play("bossPhase", at, player.UserId, line + 1)
				end
			end
		end
		b.frac = f
	end
end

---------------------------------------------------------------------------
-- 6. The finisher
---------------------------------------------------------------------------

local function finish(ev: { [string]: any })
	local key = if ev.id then ev.id elseif ev.story then nil else WORLD
	local at0, h0 = whereOf(key, ev)
	if key then
		glowOff(key)
		clearStars(key)
	end
	if not at0 then
		return
	end
	if ev.story then
		AudioController.play(CB.finish.sting)
		local cfg = key and key ~= WORLD and EnemyRenderer.cfgOf(key)
		if not (cfg and cfg.fake) then -- a fake's crack has its own unmask moment
			CombatFx.banner("BOSS DEFEATED!", GOLD, State.hero.fxStyle or "Comic")
		end
	end
	local spot, height = at0 :: Vector3, h0
	if ev.id then
		bosses[ev.id] = nil
	end
	queueShot("orbit", function()
		return spot, height
	end, os.clock() + CB.finish.delay)
end

---------------------------------------------------------------------------

local function onAttack(ev: { [string]: any })
	local k = ev.k
	if k == "intro" then
		intro(ev)
	elseif k == "land" and not ev.story then
		-- a world boss (or the War-Frame) lands: the push in follows its landing slam (WorldFx draws the slam)
		local delay = Config.Cinema.boss.landShot
		queueShot("intro", function()
			local m, h = WorldFx.bossModel()
			if m then
				return m:GetPivot().Position, h
			end
			return Vector3.new(ev.x or 0, ev.y or 0, ev.z or 0), 30
		end, os.clock() + delay)
	elseif k == "warn" then
		warn(ev)
	elseif k == "strike" then
		strike(ev)
		if ev.open and not ev.story then
			opening(WORLD, if type(ev.open) == "number" then ev.open else Config.Boss.opening.time)
		end
	elseif k == "open" and ev.id then
		opening(ev.id, ev.t or 2)
	elseif k == "phase" then
		stagger(if ev.id then ev.id elseif ev.story then nil else WORLD, ev)
	elseif k == "dead" then
		finish(ev)
	end
end

local function frame()
	local now = os.clock()
	for key, g in glows do
		if not g.hl.Parent then
			glows[key] = nil
		else
			local f = (now - g.start) / g.dur
			if f >= 1.4 then
				glowOff(key)
			else
				g.hl.FillTransparency = BossCinema.glowAt(Config, math.min(f, 1))
			end
		end
	end
	starStep(now)
	twinStep()
	local p = pending
	if p and now >= p.from then
		if now > p.untilT then
			pending = nil
		elseif CameraController.bossShotFree() then
			local at, h = p.at()
			pending = nil
			if at and near(at, CB.intro.reach + h) then
				CameraController.bossShot(p.kind, at, h)
			end
		end
	end
end

function BossFightFx.init()
	folder = Instance.new("Folder")
	folder.Name = "BossFightFx"
	folder.Parent = Workspace
	CombatClient.bossOf = bossOf
	CombatClient.bossImpact = bossImpact
	WorldClient.BossAttack:Connect(onAttack)
	RunService.RenderStepped:Connect(FrameProf.wrap("BossFightFx", frame))
end

return BossFightFx
