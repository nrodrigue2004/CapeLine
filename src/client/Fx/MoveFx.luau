-- MoveFx: movement juice (spec juice rows: Leap dust ring, Land thud with a crack for 30 s, Glide faint
-- trail, Boost trail in your color, speed lines at boost). Anime style adds speed lines at cruise too.
-- The crack (gap polish 2026-11-19) is one of three comic crack decals (art/fx/textures.py --cracks, uploaded;
-- Config.Fx.crack.decals), picked and turned by the landing spot (PolishPlan.crackPick), fading out over its
-- last seconds; a variant whose id is 0 falls back to the old dark flat disc.
-- move-2 (2026-11-19): the climbs' juice: the Hulk grab (a comic crack on the wall where the hands bite, chips and
-- dust in the wall's colour, a thud and a small shake), each bound's push-off puff, the vault; the Acrobat's crawl
-- taking a face (a dust puff), the flip's whoosh and ring, and DODGE! when the server says a hit missed it.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local PolishPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PolishPlan"))

local MoveController = require(script.Parent.Parent.Controllers.MoveController)
local HeroAnimator = require(script.Parent.Parent.Controllers.HeroAnimator)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local State = require(script.Parent.Parent.State)
local TravelSpeed = require(script.Parent.Parent.Controllers.TravelSpeed)
local Juice = require(script.Parent.Juice)
local FxLib = require(script.Parent.FxLib)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local MoveFx = {}

local F = Config.Fx
local player = Players.LocalPlayer
local folder: Folder
local cracks: { BasePart } = {}
local trail: Trail? = nil
local lines: { Frame } = {}

local function ring(pos: Vector3, color: Color3, size: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = 0.3
	p.Size = Vector3.new(0.3, 2, 2)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, size, size),
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, 0.5)
end

-- (polish pass 26, phones) one RaycastParams, its filter set only when the character changes (a new one and a new
-- list on every call: every frame of a Leap's crouch, every landing, grab and crawl)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
local paramsFor: Instance? = nil
local function rayParams(): RaycastParams
	local char = player.Character
	if char ~= paramsFor then
		paramsFor = char
		params.FilterDescendantsInstances = if char then { char, folder } else { folder }
	end
	return params
end

-- the ground under a spot and whether it is the water's surface (polish pass 26: a landing in the sea drew a
-- cracked-street decal floating on the water)
local function groundBelow(pos: Vector3): (Vector3?, boolean)
	local hit = Workspace:Raycast(pos, Vector3.new(0, -8, 0), rayParams())
	return hit and hit.Position, hit ~= nil and hit.Material == Enum.Material.Water
end

local function crackPart(pos: Vector3, size: number): BasePart
	local C = F.crack
	local pick, turn = PolishPlan.crackPick(#C.decals, pos.X, pos.Z)
	local id = C.decals[pick] or 0
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	if id ~= 0 then
		-- the comic crack decal on an invisible slab, turned by the spot; it fades over the last C.fade seconds
		p.Transparency = 1
		p.Size = Vector3.new(size * 1.5, 0.05, size * 1.5)
		p.CFrame = CFrame.new(pos + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, math.rad(turn), 0)
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Top
		d.Texture = "rbxassetid://" .. tostring(id)
		d.Transparency = PolishPlan.crackAlpha(0, C.life, C.fade, 0)
		d.Parent = p
		TweenService:Create(
			d,
			TweenInfo.new(C.fade, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, C.life - C.fade),
			{ Transparency = 1 }
		):Play()
	else
		-- the fallback while that decal has no id: a dark flat disc
		p.Shape = Enum.PartType.Cylinder
		p.Material = Enum.Material.Slate
		p.Color = Color3.fromRGB(40, 40, 44)
		p.Transparency = 0.35
		p.Size = Vector3.new(0.1, size, size)
		p.CFrame = CFrame.new(pos + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90))
	end
	return p
end

local function crack(pos: Vector3, size: number)
	local p = crackPart(pos, size)
	p.Parent = folder
	table.insert(cracks, p)
	while #cracks > QualityController.preset.craters do
		local old = table.remove(cracks, 1)
		if old then
			old:Destroy()
		end
	end
	task.delay(F.crack.life, function()
		local i = table.find(cracks, p)
		if i then
			table.remove(cracks, i)
		end
		p:Destroy()
	end)
end

-- The comic crack on a wall (the Hulk grab): the same decals as a landing's, on a thin slab whose top faces out
-- of the wall, turned by the spot; shares the landing cracks' budget (QualityController.preset.craters)
local function wallCrack(pos: Vector3, normal: Vector3, size: number)
	local C = F.crack
	local n = if normal.Magnitude > 1e-3 then normal.Unit else Vector3.zAxis
	local pick, turn = PolishPlan.crackPick(#C.decals, pos.X + pos.Y, pos.Z - pos.Y)
	local id = C.decals[pick] or 0
	local side = Vector3.yAxis:Cross(n)
	if side.Magnitude < 1e-3 then
		side = Vector3.xAxis
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(size, 0.05, size)
	p.CFrame = CFrame.fromMatrix(pos + n * 0.06, side.Unit, n) * CFrame.Angles(0, math.rad(turn), 0)
	if id ~= 0 then
		local d = Instance.new("Decal")
		d.Face = Enum.NormalId.Top
		d.Texture = "rbxassetid://" .. tostring(id)
		d.Parent = p
		TweenService:Create(
			d,
			TweenInfo.new(C.fade, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, C.life - C.fade),
			{ Transparency = 1 }
		):Play()
	end
	p.Parent = folder
	table.insert(cracks, p)
	while #cracks > QualityController.preset.craters do
		local old = table.remove(cracks, 1)
		if old then
			old:Destroy()
		end
	end
	task.delay(C.life, function()
		local i = table.find(cracks, p)
		if i then
			table.remove(cracks, i)
		end
		p:Destroy()
	end)
end

-- the colour of the face at `at` (chips and dust in the wall's own colour)
local function faceColor(at: Vector3, normal: Vector3): Color3
	local hit = Workspace:Raycast(at + normal * 1.5, -normal * 3, rayParams())
	return if hit and hit.Instance:IsA("BasePart") then hit.Instance.Color else Color3.fromRGB(170, 162, 150)
end

-- DODGE! over the hero (fixed word, Config.Move.mobility.acrobat.flip.word)
local function dodgeWord(pos: Vector3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.1
	anchor.CFrame = CFrame.new(pos)
	anchor.Parent = folder
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(150, 54)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = Config.Move.mobility.acrobat.flip.word
	label.TextScaled = true
	label.Font = Enum.Font.Bangers
	label.TextColor3 = Color3.fromRGB(120, 255, 200)
	label.TextStrokeTransparency = 0
	label.Rotation = (math.random() - 0.5) * 14
	label.Parent = gui
	gui.Parent = anchor
	TweenService:Create(anchor, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)),
	}):Play()
	TweenService:Create(
		label,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.45),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
	Debris:AddItem(anchor, 0.8)
end

local function heroColor(): Color3
	local c = Config.Ui.colors.volt
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function attachTrail(char: Model)
	local root = char:WaitForChild("HumanoidRootPart") :: BasePart
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.8, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.8, 0)
	a1.Parent = root
	local t = Instance.new("Trail")
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Color = ColorSequence.new(heroColor())
	t.Transparency = NumberSequence.new(0.2, 1)
	t.Lifetime = F.trail.boostLife
	t.LightEmission = 0.8
	t.FaceCamera = true
	t.Enabled = false
	t.Parent = root
	trail = t
end

local function makeLines()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SpeedLines"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -2
	for i = 1, 14 do
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BorderSizePixel = 0
		f.BackgroundTransparency = 1
		local ang = (i / 14) * math.pi * 2
		f.Position = UDim2.fromScale(0.5 + math.cos(ang) * 0.46, 0.5 + math.sin(ang) * 0.46)
		f.Size = UDim2.fromOffset(2, 90)
		f.Rotation = math.deg(ang) + 90
		f.Parent = gui
		table.insert(lines, f)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
end

function MoveFx.init()
	folder = Instance.new("Folder")
	folder.Name = "MoveFx"
	folder.Parent = Workspace
	makeLines()
	if player.Character then
		task.spawn(attachTrail, player.Character)
	end
	player.CharacterAdded:Connect(attachTrail)

	MoveController.Leaped:Connect(function(pos)
		Juice.fire("leap", pos)
		local g = groundBelow(pos)
		if g then
			ring(g + Vector3.new(0, 0.2, 0), Color3.fromRGB(200, 196, 186), 12)
		end
	end)
	MoveController.Landed:Connect(function(pos, fallSpeed)
		local g, wet = groundBelow(pos + Vector3.new(0, 1, 0))
		if fallSpeed >= 30 then
			Juice.fire("land", pos, { mine = true })
		end
		if not g then
			return
		end
		-- on the water: a pale water ring, never the dust colour or a crack (polish pass 26)
		ring(
			g + Vector3.new(0, 0.2, 0),
			if wet then Color3.fromRGB(210, 236, 250) else Color3.fromRGB(200, 196, 186),
			math.clamp(fallSpeed / 3, 8, 26)
		)
		if fallSpeed >= F.crack.minFall and not wet then
			crack(g, math.clamp(fallSpeed / 6, 5, 14))
		end
	end)

	-- a drop that smashes a roof (Config.Combat.drop): a wide dust ring, a second big crack and a heavy shake
	MoveController.Dropped:Connect(function(pos: Vector3, fall: number)
		local Dp = Config.Combat.drop
		local t = math.clamp((fall - Dp.minFall) / (Dp.fullFall - Dp.minFall), 0, 1)
		local r = Dp.radius[1] + (Dp.radius[2] - Dp.radius[1]) * t
		ring(pos + Vector3.new(0, 0.3, 0), Color3.fromRGB(214, 206, 190), r * 2.4)
		crack(pos, math.clamp(r * 1.4, 10, 20))
		Juice.fire("land", pos, { mine = true })
		HeroAnimator.play(Players.LocalPlayer, "poundLandHeavy")
	end)

	-- the Hulk grab: fingers dig in (a crack, chips and dust where the hands bite, a thud and a small shake)
	MoveController.Grabbed:Connect(function(hands: Vector3, normal: Vector3)
		local color = faceColor(hands, normal)
		wallCrack(hands - normal * 0.4, normal, 4.5)
		FxLib.throwMoment("grab", hands, color, normal, 2)
		FxLib.emit("chip", color, hands + normal * 0.5, 5, normal)
		Juice.fire("land", hands, { mine = true })
		CameraController.shake(0.12, 0.3)
	end)
	-- each bound: the push-off puff off the face under the feet, the leap's whoosh
	MoveController.Bounded:Connect(function(pos: Vector3)
		Juice.fire("leap", pos)
		local look = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local n = if look then -look.CFrame.LookVector else Vector3.yAxis
		FxLib.throwMoment("grab", pos - Vector3.new(0, 2.5, 0), Color3.fromRGB(210, 204, 192), n, 2)
	end)
	MoveController.Vaulted:Connect(function(pos: Vector3)
		Juice.fire("leap", pos)
	end)
	-- the Acrobat sticks to a face: a small puff
	MoveController.Crawled:Connect(function(at: Vector3, normal: Vector3)
		FxLib.throwMoment("grab", at, faceColor(at, normal), normal, 1.5)
	end)
	-- the flip: a whoosh and a ring round it
	MoveController.Flipped:Connect(function(pos: Vector3)
		Juice.fire("boost", pos, { mine = true })
		ring(pos, heroColor(), 9)
	end)
	Net.listen("MoveDodged", function()
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			dodgeWord(root.Position + Vector3.new(0, 3.5, 0))
		end
	end)

	local phase = 0
	local linesHidden = true -- every speed line fully clear (nothing to write until they show again)
	local lastMode, wasBoosting = "", false
	local nextCharge, chargeFull = 0, false
	RunService.RenderStepped:Connect(FrameProf.wrap("MoveFx", function(dt)
		local mode = MoveController.mode
		-- hold to charge: rings at the feet grow as the Leap's crouch fills, a bright one when it is full
		if mode == "charge" then
			local now = os.clock()
			local frac = MoveController.chargeFraction()
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local g = root and groundBelow(root.Position)
			if g and frac >= 1 and not chargeFull then
				chargeFull = true
				ring(g + Vector3.new(0, 0.2, 0), heroColor(), F.charge.full)
			elseif g and frac < 1 and now >= nextCharge then
				nextCharge = now + F.charge.every
				local s = F.charge.size
				ring(g + Vector3.new(0, 0.2, 0), Color3.fromRGB(255, 236, 170), s[1] + (s[2] - s[1]) * frac)
			end
		else
			chargeFull = false
		end
		local speed = MoveController.velocity.Magnitude
		local anime = State.hero.fxStyle == "Anime"
		-- sounds: a soft air on glide, a burst on boost, wind that rises with flight speed
		if mode == "glide" and lastMode ~= "glide" then
			Juice.fire("glide")
		end
		if MoveController.boosting and not wasBoosting then
			Juice.fire("boost", nil, { mine = true })
		end
		lastMode, wasBoosting = mode, MoveController.boosting
		-- the Swing (2026-11-19): the wind and the speed lines come in with the swing's speed (feel.lines of its top)
		local swingPose = MoveController.swingPose.state
		local swinging = swingPose ~= "none"
		local swingFast = swinging
			and speed > Config.Move.mobility.swing.maxSpeed * Config.Move.mobility.swing.feel.lines
		Juice.hold(
			"flyCruise",
			mode == "fly" or mode == "glide" or swinging or TravelSpeed.k > 0.15, -- (2026-12-25) every pick's travel has wind
			math.clamp(speed / 220, 0.05, 0.5)
		)
		-- (polish pass 26, phones) the trail's and the 14 speed lines' properties are written only when they change:
		-- every one of them was set every frame, the lines all the time they were hidden too
		if trail then
			local on = MoveController.boosting or mode == "glide" or mode == "dash" or TravelSpeed.k > 0.4
			local life = if mode == "glide" then 0.2 else F.trail.boostLife
			if trail.Enabled ~= on then
				trail.Enabled = on
			end
			if trail.Lifetime ~= life then
				trail.Lifetime = life
			end
		end
		-- (polish pass 26) none under Reduce flashing: the lines pulse about 10 times a second (Fx.SpeedFx's streaks
		-- already go there)
		local show = (
			MoveController.boosting
			or (anime and mode == "fly" and speed > 45)
			or mode == "dash"
			or swingFast
			or TravelSpeed.k > 0.6
		) and not CameraController.reduceMotion
		phase += dt * 30
		if show or not linesHidden then
			local hidden = true
			for i, f in lines do
				local target = if show then 0.55 + 0.35 * math.abs(math.sin(phase + i * 1.7)) else 1
				local a = f.BackgroundTransparency
				a += (target - a) * math.min(1, dt * 10)
				if not show and a > 0.99 then
					a = 1
				end
				f.BackgroundTransparency = a
				hidden = hidden and a >= 1
			end
			linesHidden = hidden
		end
	end))
end

return MoveFx
