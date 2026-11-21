--!strict
-- StealthFx: how stealth looks on this device (2026-11-21, Config.Stealth). Cartoon, no blood: robots power down.
-- * Awareness: a bobbing yellow "?" over every drawn robot that is suspicious (EnemySim.EXTRA.sus), and a red "!"
--   that slams in with an ink burst ring when one is alerted (CombatEvents AWARE rows); the sting plays when it is
--   on you.
-- * Sight cones: while you sneak or are cloaked, the nearest unaware robots' cones lie on the ground as soft light
--   fans (pale yellow, orange when suspicious), as long as they see you now (StealthState r: sneak, shade, night).
-- * Takedown (StealthEvent): your own is a camera beat (letterbox, the world drained of colour, a push and a small
--   orbit), a short lunge to the robot's back, its own clip (StealthAnim takedown or takedownDrop), then the blow: hit
--   stop, a shake, the impact frame, an ink swipe, sparks, a LIGHTS OUT! (down) or TAKEDOWN! (an elite, which then
--   reels with dizzy stars) word and the stamp. Everyone near sees the clip, the swipe, the sparks and the word.
-- * The Rogue's cloak: a heat-haze ring and shimmer burst, the cloakOn swirl, then the hero drawn see-through
--   (StealthRules.cloakAlpha: yourself, squad, a flagged enemy near or far, anyone else) with a pale outline shimmer
--   for those who should see it (PvP fairness: a flagged enemy within the shimmer range always does).
-- * Quiet routes: the run's shadow pools on the floor (dark discs with a faint blue rim, dots between them), only on
--   the members' devices (the run is private). GHOST RUN! when the bonus is paid.
-- PLACEHOLDER ART: parts and billboards until real VFX textures are uploaded.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local StealthRules = require(Shared:WaitForChild("StealthRules"))
local StealthAnim = require(Shared:WaitForChild("StealthAnim"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local Controllers = script.Parent.Parent.Controllers
local StealthClient = require(Controllers.StealthClient)
local EnemyRenderer = require(Controllers.EnemyRenderer)
local HeroAnimator = require(Controllers.HeroAnimator)
local CameraController = require(Controllers.CameraController)
local MoveController = require(Controllers.MoveController)
local PvpClient = require(Controllers.PvpClient)
local SquadClient = require(Controllers.SquadClient)
local Juice = require(script.Parent.Juice)
local JuiceFx = require(script.Parent.JuiceFx)
local ImpactFrameFx = require(script.Parent.ImpactFrameFx)

local StealthFx = {}

local S = Config.Stealth
local AWARE = 18 -- EnemyService.AWARE
local SUS = 128 -- EnemySim.EXTRA.sus
local PATROL = 1
local player = Players.LocalPlayer
local folder: Folder

local YELLOW = Color3.fromRGB(255, 214, 64)
local RED = Color3.fromRGB(255, 70, 70)
local INK = Color3.fromRGB(17, 17, 17)
local HAZE = Color3.fromRGB(170, 220, 255)
local LIGHT = Color3.fromRGB(255, 240, 170)
local WARM = Color3.fromRGB(255, 160, 60)

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = folder
	return p
end

-- A comic word over a spot: Bangers, ink outline, scaled in
local function word(
	adornee: Instance,
	text: string,
	color: Color3,
	size: number,
	offset: number,
	life: number?
): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(size, size)
	bb.StudsOffsetWorldSpace = Vector3.new(0, offset, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 160
	bb.Adornee = adornee :: any
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Font = Enum.Font.Bangers
	l.Text = text
	l.TextScaled = true
	l.TextColor3 = color
	l.TextStrokeColor3 = INK
	l.TextStrokeTransparency = 0
	l.Parent = bb
	local st = Instance.new("UIStroke")
	st.Color = INK
	st.Thickness = 3
	st.Parent = l
	local sc = Instance.new("UIScale")
	sc.Scale = 0.2
	sc.Parent = bb
	bb.Parent = folder
	TweenService
		:Create(sc, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	if life then
		task.delay(life, function()
			TweenService:Create(l, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 })
				:Play()
			TweenService:Create(st, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			task.delay(0.3, function()
				bb:Destroy()
			end)
		end)
	end
	return bb
end

-- An expanding flat ring that fades (ink bursts, the cloak's haze)
local function ring(
	at: Vector3,
	color: Color3,
	from: number,
	to: number,
	time: number,
	material: Enum.Material?
)
	local p = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.15, from, from),
		CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = material or Enum.Material.Neon,
		Transparency = 0.25,
	})
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.15, to, to),
		Transparency = 1,
	}):Play()
	task.delay(time + 0.05, function()
		p:Destroy()
	end)
end

-- A short burst of sparks (powering down: white and gold, never red)
local function sparks(at: Vector3, n: number, color: Color3)
	local a = part({ Size = Vector3.new(0.2, 0.2, 0.2), CFrame = CFrame.new(at), Transparency = 1 })
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	e.LightEmission = 1
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	e.Speed = NumberRange.new(14, 26)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Lifetime = NumberRange.new(0.25, 0.5)
	e.Drag = 4
	e.Rate = 0
	e.Parent = a
	e:Emit(n)
	task.delay(0.8, function()
		a:Destroy()
	end)
end

---------------------------------------------------------------------------
-- Awareness marks
---------------------------------------------------------------------------

local marks: { [number]: { bb: BillboardGui, head: BasePart, at: number } } = {}
local marksAt = 0

local function aware(id: number, lvl: number, heroId: number)
	local head = EnemyRenderer.headOf(id)
	if not head then
		return
	end
	if lvl >= 2 then
		local m = marks[id]
		if m then
			m.bb:Destroy()
			marks[id] = nil
		end
		word(head, "!", RED, 3.2, 3.4, 1.1)
		ring(head.Position + Vector3.new(0, 3.4, 0), INK, 1, 7, 0.35, Enum.Material.SmoothPlastic)
		if heroId == player.UserId then
			Juice.fire("spotted", head.Position, { mine = true })
		end
	elseif not marks[id] then
		marks[id] = { bb = word(head, "?", YELLOW, 2.6, 3.4), head = head, at = os.clock() }
	end
end

local function stepMarks(now: number)
	for id, m in marks do
		local live = EnemyRenderer.headOf(id)
		if
			not live
			or bit32.band(EnemyRenderer.extra(id), SUS) == 0
			or EnemyRenderer.stateOf(id) ~= PATROL
		then
			if now - m.at > 0.4 then
				m.bb:Destroy()
				marks[id] = nil
			end
		else
			m.bb.StudsOffsetWorldSpace = Vector3.new(0, 3.4 + math.sin((now - m.at) * 5) * 0.25, 0)
		end
	end
	-- robots that went suspicious while their event was out of range still get theirs (5 times a second)
	if now - marksAt < 0.2 then
		return
	end
	marksAt = now
	for id in EnemyRenderer.each() do
		if
			not marks[id]
			and bit32.band(EnemyRenderer.extra(id), SUS) ~= 0
			and EnemyRenderer.stateOf(id) == PATROL
		then
			aware(id, 1, 0)
		end
	end
end

---------------------------------------------------------------------------
-- Sight cones (while you sneak): fans of WedgeParts on the ground
---------------------------------------------------------------------------

local SEG = 6
type Cone = { wedges: { WedgePart }, id: number? }
local cones: { Cone } = {}
local coneParams = RaycastParams.new()
coneParams.FilterType = Enum.RaycastFilterType.Exclude

local function wedge(): WedgePart
	local w = Instance.new("WedgePart")
	w.Anchored = true
	w.CanCollide = false
	w.CanQuery = false
	w.CanTouch = false
	w.CastShadow = false
	w.Material = Enum.Material.Neon
	w.Color = LIGHT
	w.Transparency = 1
	w.Parent = folder
	return w
end

-- the classic two-wedge triangle through a, b, c
local function tri(w1: WedgePart, w2: WedgePart, a: Vector3, b: Vector3, c: Vector3): boolean
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local cr = ac:Cross(ab)
	if cr.Magnitude < 1e-4 or bc.Magnitude < 1e-4 then
		w1.Transparency, w2.Transparency = 1, 1
		return false
	end
	local right = cr.Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	w1.Size = Vector3.new(0.05, height, math.abs(ab:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	w2.Size = Vector3.new(0.05, height, math.abs(ac:Dot(back)))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
	return true
end

local function coneFor(i: number): Cone
	local c = cones[i]
	if not c then
		c = { wedges = {}, id = nil }
		for _ = 1, SEG * 2 do
			table.insert(c.wedges, wedge())
		end
		cones[i] = c
	end
	return c
end

local function hideCone(c: Cone)
	if c.id then
		c.id = nil
		for _, w in c.wedges do
			w.Transparency = 1
		end
	end
end

local coneList: { number } = {}
local coneAt = 0
local function pickCones(pos: Vector3)
	table.clear(coneList)
	local dist: { [number]: number } = {}
	for id, at in EnemyRenderer.each() do
		local d = (at - pos).Magnitude
		if d <= S.ui.coneRange and EnemyRenderer.stateOf(id) == PATROL then
			table.insert(coneList, id)
			dist[id] = d
		end
	end
	table.sort(coneList, function(a, b)
		return dist[a] < dist[b]
	end)
end

local function stepCones(now: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local on = root ~= nil and (StealthClient.sneaking() or StealthClient.cloaked())
	if not on or not root then
		for _, c in cones do
			hideCone(c)
		end
		return
	end
	if now - coneAt > 0.2 then
		coneAt = now
		pickCones(root.Position)
	end
	local reach = S.sight.range * math.clamp(StealthClient.data.r or 1, 0.05, 1)
	local half = math.rad(S.sight.halfAngle)
	for i = 1, S.ui.cones do
		local c = coneFor(i)
		local id = coneList[i]
		local at = id and EnemyRenderer.position(id)
		local face = id and EnemyRenderer.facing(id)
		if not id or not at or not face then
			hideCone(c)
			continue
		end
		c.id = id
		local model = EnemyRenderer.modelOf(id)
		local skip: { Instance } = { folder, char :: Model }
		if model then
			table.insert(skip, model)
		end
		coneParams.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(at, Vector3.new(0, -14, 0), coneParams)
		local y = (if hit then hit.Position.Y else at.Y - 3) + 0.12
		local o = Vector3.new(at.X, y, at.Z)
		local yaw = math.atan2(-face.X, -face.Z)
		local sus = bit32.band(EnemyRenderer.extra(id), SUS) ~= 0
		local color = if sus then WARM else LIGHT
		local alpha = if sus then 0.72 else 0.8
		for k = 1, SEG do
			local a0 = yaw - half + (k - 1) / SEG * half * 2
			local a1 = yaw - half + k / SEG * half * 2
			local dx0, dz0 = StealthRules.yawDir(a0)
			local dx1, dz1 = StealthRules.yawDir(a1)
			local w1, w2 = c.wedges[k * 2 - 1], c.wedges[k * 2]
			local ok = tri(
				w1,
				w2,
				o + Vector3.new(dx0 * 1.5, 0, dz0 * 1.5),
				o + Vector3.new(dx0 * reach, 0, dz0 * reach),
				o + Vector3.new(dx1 * reach, 0, dz1 * reach)
			)
			if ok then
				w1.Color, w2.Color = color, color
				w1.Transparency, w2.Transparency = alpha, alpha
			end
		end
	end
end

---------------------------------------------------------------------------
-- The takedown
---------------------------------------------------------------------------

local bars: { Frame }? = nil
local grade: ColorCorrectionEffect? = nil

local function beatOn(on: boolean, time: number)
	if not bars then
		local gui = Instance.new("ScreenGui")
		gui.Name = "StealthBeat"
		gui.IgnoreGuiInset = true
		gui.DisplayOrder = 20
		gui.ResetOnSpawn = false
		local list = {}
		for k = 0, 1 do
			local f = Instance.new("Frame")
			f.BorderSizePixel = 0
			f.BackgroundColor3 = Color3.new(0, 0, 0)
			f.AnchorPoint = Vector2.new(0, k)
			f.Position = UDim2.fromScale(0, k)
			f.Size = UDim2.fromScale(1, 0)
			f.Parent = gui
			table.insert(list, f)
		end
		gui.Parent = player:WaitForChild("PlayerGui")
		bars = list
		local g = Instance.new("ColorCorrectionEffect")
		g.Name = "StealthGrade"
		g.Enabled = true
		g.Parent = Lighting
		grade = g
	end
	local info = TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, f in bars :: { Frame } do
		TweenService:Create(f, info, { Size = UDim2.fromScale(1, if on then 0.085 else 0) }):Play()
	end
	local g = grade :: ColorCorrectionEffect
	TweenService:Create(g, info, {
		Saturation = if on then -0.55 else 0,
		Contrast = if on then 0.12 else 0,
		TintColor = if on then Color3.fromRGB(205, 215, 255) else Color3.new(1, 1, 1),
	}):Play()
end

local function takedown(data: any)
	local id = data.e :: number
	local mine = data.a == player.UserId
	local p = Players:GetPlayerByUserId(data.a)
	local how = data.how
	local beat = data.beat or S.takedown.beat
	local head = EnemyRenderer.headOf(id)
	local clip = if how == "above" then "takedownDrop" else "takedown"
	if p then
		HeroAnimator.play(p, clip, StealthAnim.CLIPS[clip].dur)
	end
	local m = marks[id]
	if m then
		m.bb:Destroy()
		marks[id] = nil
	end
	if mine then
		beatOn(true, 0.14)
		CameraController.push(0.12)
		CameraController.orbit(if (os.clock() * 10) % 2 < 1 then 1 else -1)
		-- a short lunge to the robot's back (within the walk's own budget)
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local at = EnemyRenderer.position(id)
		if root and at and how ~= "above" then
			local d = Vector3.new(at.X - root.Position.X, 0, at.Z - root.Position.Z)
			if d.Magnitude > 3 then
				MoveController.dash(d.Unit, d.Magnitude - 2.5, math.min(0.32, beat * 0.6))
			end
		end
	end
	if head then
		word(head, "shh...", HAZE, 2, 4.2, beat)
	end
	task.delay(beat, function()
		local h = EnemyRenderer.headOf(id) or head
		local at = if h then h.Position else Vector3.new(data.x, data.y, data.z)
		-- the ink swipe: a dark arc that slashes past and fades, then the power-down sparks and the word
		ring(at, INK, 2, 9, 0.28, Enum.Material.SmoothPlastic)
		ring(at - Vector3.new(0, 2.5, 0), Color3.new(1, 1, 1), 1, 12, 0.4)
		sparks(at, 26, YELLOW)
		if h then
			word(
				h,
				if data.kill then "LIGHTS OUT!" else "TAKEDOWN!",
				if data.kill then YELLOW else WARM,
				6,
				4.6,
				1.2
			)
		end
		Juice.fire("takedown", at, { mine = mine })
		if mine then
			HeroAnimator.freeze(S.takedown.hitStop)
			CameraController.shake(0.2, 0.55)
			CameraController.punch(0.06)
			ImpactFrameFx.cut(if data.kill then "finisher" else "crit", at)
			JuiceFx.stamp(
				if data.kill then "TAKEDOWN!" else "STAGGERED!",
				YELLOW,
				if data.kill then "Lights out" else "It's still up: finish it!"
			)
			task.delay(0.32, function()
				beatOn(false, 0.3)
			end)
		end
		if not data.kill and h then
			-- an elite that lives through it reels: three dizzy stars round its head
			local stars = {}
			for k = 1, 3 do
				stars[k] = part({
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(0.5, 0.5, 0.5),
					Color = YELLOW,
					Material = Enum.Material.Neon,
				})
			end
			local t0 = os.clock()
			local conn
			conn = RunService.Heartbeat:Connect(function()
				local t = os.clock() - t0
				local hh = EnemyRenderer.headOf(id)
				if t > S.takedown.stun or not hh then
					conn:Disconnect()
					for _, s in stars do
						s:Destroy()
					end
					return
				end
				for k, s in stars do
					local a = t * 6 + k * math.pi * 2 / 3
					s.CFrame =
						CFrame.new(hh.Position + Vector3.new(math.cos(a) * 1.4, 1.6, math.sin(a) * 1.4))
				end
			end)
		end
	end)
end

---------------------------------------------------------------------------
-- The cloak
---------------------------------------------------------------------------

type Veil = { parts: { BasePart }, decals: { Decal }, hl: Highlight?, alpha: number, scanAt: number }
local veils: { [Player]: Veil } = {}
local enemies: { [Player]: boolean } = {}
local enemiesAt = 0

local function scanVeil(v: Veil, char: Model)
	table.clear(v.parts)
	table.clear(v.decals)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
			table.insert(v.parts, d)
		elseif d:IsA("Decal") then
			table.insert(v.decals, d)
		end
	end
end

local function clearVeil(p: Player)
	local v = veils[p]
	if not v then
		return
	end
	veils[p] = nil
	for _, part_ in v.parts do
		if part_.Parent then
			part_.LocalTransparencyModifier = 0
		end
	end
	for _, d in v.decals do
		if d.Parent then
			d.LocalTransparencyModifier = 0
		end
	end
	if v.hl then
		v.hl:Destroy()
	end
end

local function stepVeils(now: number)
	if now - enemiesAt > 0.5 then
		enemiesAt = now
		table.clear(enemies)
		if PvpClient.flagged() then
			for _, t in PvpClient.targets() do
				enemies[t.player] = true
			end
		end
	end
	local myRoot = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for _, p in Players:GetPlayers() do
		local char = p.Character
		if p:GetAttribute("Cloaked") == true and char then
			local v = veils[p]
			if not v then
				v = { parts = {}, decals = {}, alpha = 0, scanAt = 0 }
				veils[p] = v
			end
			if now - v.scanAt > 1 then
				v.scanAt = now
				scanVeil(v, char)
			end
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local dist = if root and myRoot then (root.Position - myRoot.Position).Magnitude else math.huge
			local alpha = StealthRules.cloakAlpha(S, {
				self = p == player,
				ally = p ~= player and SquadClient.isMate(p),
				enemy = enemies[p] == true,
				dist = dist,
			})
			-- the shimmer: a slow ripple in the see-through
			local a = math.clamp(alpha + math.sin(now * 7 + p.UserId % 7) * 0.04, 0, 0.97)
			for _, part_ in v.parts do
				part_.LocalTransparencyModifier = a
			end
			for _, d in v.decals do
				d.LocalTransparencyModifier = a
			end
			local outline = p == player
				or SquadClient.isMate(p)
				or (enemies[p] == true and dist <= S.rogue.cloak.shimmer)
			if outline and not v.hl then
				local hl = Instance.new("Highlight")
				hl.DepthMode = Enum.HighlightDepthMode.Occluded
				hl.FillColor = HAZE
				hl.OutlineColor = HAZE
				hl.FillTransparency = 0.88
				hl.Adornee = char
				hl.Parent = folder
				v.hl = hl
			elseif not outline and v.hl then
				v.hl:Destroy()
				v.hl = nil
			end
			if v.hl then
				v.hl.OutlineTransparency = 0.45 + math.sin(now * 5) * 0.2
			end
		elseif veils[p] then
			clearVeil(p)
		end
	end
	for p in veils do
		if not p.Parent then
			clearVeil(p)
		end
	end
end

local function cloakBurst(data: any, on: boolean)
	local at = Vector3.new(data.x, data.y - 2.5, data.z)
	ring(at, HAZE, 2, if on then 14 else 9, if on then 0.5 else 0.3)
	sparks(at + Vector3.new(0, 2.5, 0), if on then 30 else 14, HAZE)
	local p = Players:GetPlayerByUserId(data.a)
	if on then
		if p then
			HeroAnimator.play(p, "cloakOn")
		end
		Juice.fire("cloak", at, { mine = data.a == player.UserId })
	end
end

---------------------------------------------------------------------------
-- Quiet routes
---------------------------------------------------------------------------

local pools: { BasePart } = {}
local poolsFor: any = nil

local function clearPools()
	for _, p in pools do
		p:Destroy()
	end
	table.clear(pools)
	poolsFor = nil
end

local function drawPools(spots: { { number } })
	clearPools()
	poolsFor = spots
	for i, s in spots do
		local at = Vector3.new(s[1], s[2] + 0.08, s[3])
		local r = s[4]
		table.insert(
			pools,
			part({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.1, r * 2, r * 2),
				CFrame = CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(16, 20, 40),
				Material = Enum.Material.SmoothPlastic,
				Transparency = 0.4,
			})
		)
		table.insert(
			pools,
			part({
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.06, r * 2 + 1, r * 2 + 1),
				CFrame = CFrame.new(at - Vector3.new(0, 0.03, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(90, 140, 255),
				Material = Enum.Material.Neon,
				Transparency = 0.82,
			})
		)
		local nxt = spots[i + 1]
		if nxt then
			local b = Vector3.new(nxt[1], nxt[2] + 0.1, nxt[3])
			local d = b - at
			local n = math.floor(d.Magnitude / 4)
			for k = 1, n - 1 do
				local q = at + d * (k / n)
				if (q - at).Magnitude > r and (q - b).Magnitude > nxt[4] then
					table.insert(
						pools,
						part({
							Shape = Enum.PartType.Ball,
							Size = Vector3.new(0.5, 0.2, 0.5),
							CFrame = CFrame.new(q),
							Color = Color3.fromRGB(90, 140, 255),
							Material = Enum.Material.Neon,
							Transparency = 0.55,
						})
					)
				end
			end
		end
	end
end

---------------------------------------------------------------------------

function StealthFx.init()
	folder = Instance.new("Folder")
	folder.Name = "StealthFx"
	folder.Parent = Workspace
	Net.listen("CombatEvents", function(list: any)
		if type(list) ~= "table" then
			return
		end
		for _, ev in list do
			if ev[1] == AWARE then
				aware(ev[2], ev[6] or 1, ev[7] or 0)
			end
		end
	end)
	StealthClient.Event:Connect(function(data: any)
		if data.k == "takedown" then
			takedown(data)
		elseif data.k == "cloak" then
			cloakBurst(data, true)
		elseif data.k == "uncloak" then
			cloakBurst(data, false)
		elseif data.k == "ghost" then
			Juice.fire("ghostRun", nil, { mine = true })
			JuiceFx.stamp(
				"GHOST RUN!",
				HAZE,
				string.format("+%d Credits  +%d Renown", data.credits or 0, data.renown or 0)
			)
		end
	end)
	StealthClient.Changed:Connect(function(d: any)
		if d.spots and (d.qr or 0) == 1 and poolsFor ~= d.spots then
			drawPools(d.spots)
		elseif (d.qr or 0) ~= 1 and poolsFor then
			clearPools()
		end
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("StealthFx", function()
		local now = os.clock()
		stepMarks(now)
		stepCones(now)
		stepVeils(now)
	end))
end

return StealthFx
