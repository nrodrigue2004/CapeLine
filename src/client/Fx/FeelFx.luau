-- FeelFx: the feel moves' juice (nate, 2026-11-23, Everything Left 879; Config.Move.feel, MoveController.Feel):
-- * slide: the scrape (feelSlide), a low camera punch, sparks and dust streaming off the heel while it lasts
-- * slideJump: the leap's whoosh and a dust kick
-- * roll: the tumble (feelRoll), a dust puff round the touchdown (the landing's own ring, crack and shake stay)
-- * kick: the push-off (feelKick), chips and dust off the wall in its colour, a small shake
-- * vault: the hand plant (feelVault), a puff where the hand lands
-- * bounce: the spring (feelBounce, feelBouncePerfect), a shock ring, a camera punch, BOUNCE! / DOUBLE! / TRIPLE! and
--   PERFECT! (fixed words, Config.Move.feel.bounce.words)
-- * dolphin: the splash out (feelDolphin), a water ring and bubbles, again as the hero dives back in
-- * poleCatch, poleFling: the clang on the pole (feelPoleCatch), sparks off the hand, then the fling's whoosh
--   (feelPoleFling) with a punch and a ring
-- Particles go through FxLib (its per-preset budget, so phones draw fewer); shakes and punches through the camera's
-- motion setting. The sounds are Config.Audio.sounds feel* rows, Lane B's own clips (World atlas, 2026-11-23).
-- Changes nothing about movement. Client only.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local MoveController = require(script.Parent.Parent.Controllers.MoveController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local FxLib = require(script.Parent.FxLib)

local FeelFx = {}

local player = Players.LocalPlayer
local SPARK = Color3.fromRGB(255, 214, 120)
local DUST = Color3.fromRGB(196, 186, 168)
local WATER = Color3.fromRGB(150, 210, 240)
local folder: Folder? = nil

local function holder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "FeelFx"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

-- (polish pass 26, phones) one RaycastParams, its filter set only when the character or the folder changes (a new
-- one every 0.06 s of a slide's heel dust)
local rays = RaycastParams.new()
rays.FilterType = Enum.RaycastFilterType.Exclude
local raysChar: Instance? = nil
local raysFolder: Instance? = nil
local function params(): RaycastParams
	local char, f = player.Character, holder()
	if char ~= raysChar or f ~= raysFolder then
		raysChar, raysFolder = char, f
		rays.FilterDescendantsInstances = if char then { char, f } else { f }
	end
	return rays
end

-- the ground under a spot and its colour (dust takes the street's own colour)
local function ground(at: Vector3): (Vector3?, Color3)
	local hit = Workspace:Raycast(at + Vector3.new(0, 1, 0), Vector3.new(0, -8, 0), params())
	if hit and hit.Instance:IsA("BasePart") then
		return hit.Position, hit.Instance.Color:Lerp(DUST, 0.5)
	end
	return nil, DUST
end

-- the wall's colour at a contact
local function wallColor(at: Vector3, normal: Vector3): Color3
	local hit = Workspace:Raycast(at + normal * 1.5, -normal * 3, params())
	return if hit and hit.Instance:IsA("BasePart") then hit.Instance.Color else DUST
end

-- a flat ring that grows and fades (a part, cheap)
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
	p.Parent = holder()
	TweenService:Create(p, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.1, size, size),
		Transparency = 1,
	}):Play()
	Debris:AddItem(p, 0.5)
end

-- a fixed comic word over the hero (BOUNCE!, PERFECT!): rises and fades
local function word(pos: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.1
	anchor.CFrame = CFrame.new(pos)
	anchor.Parent = holder()
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(160, 56)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.Bangers
	label.TextColor3 = color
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

-- The bounce's words (pure: tests read it): the chain's word, and PERFECT! on a perfect one
function FeelFx.bounceWords(chain: number, perfect: boolean): { string }
	local W = Config.Move.feel.bounce.words
	local out = { W.chain[math.clamp(chain + 1, 1, #W.chain)] }
	if perfect then
		table.insert(out, W.perfect)
	end
	return out
end

local function onFeel(kind: string, at: Vector3, dir: Vector3, extra: any)
	local back = if dir.Magnitude > 1e-3 then -dir.Unit else Vector3.yAxis
	if kind == "slide" then
		AudioController.play("feelSlide", at)
		CameraController.punch(0.05)
		local g, c = ground(at)
		if g then
			FxLib.throwMoment("land", g, c, Vector3.yAxis, 3)
		end
	elseif kind == "slideJump" then
		AudioController.play("leap", at)
		local g, c = ground(at)
		if g then
			ring(g + Vector3.new(0, 0.2, 0), c, 10)
		end
	elseif kind == "roll" then
		AudioController.play("feelRoll", at)
		local g, c = ground(at)
		if g then
			FxLib.dust(g, 3, c)
		end
	elseif kind == "kick" then
		AudioController.play("feelKick", at)
		FxLib.throwMoment("grab", at, wallColor(at, dir), dir, 2)
		CameraController.shake(0.08, 0.15)
	elseif kind == "vault" then
		AudioController.play("feelVault", at)
		FxLib.emit("dust", DUST, at + Vector3.new(0, 0.3, 0), 3, Vector3.yAxis)
	elseif kind == "bounce" then
		local perfect = type(extra) == "table" and extra.perfect == true
		local chain = if type(extra) == "table" then extra.chain or 0 else 0
		AudioController.play(if perfect then "feelBouncePerfect" else "feelBounce", at)
		local g, c = ground(at)
		local foot = g or (at - Vector3.new(0, 2.8, 0))
		FxLib.shock(foot + Vector3.new(0, 0.3, 0), 8 + chain * 3, c)
		ring(foot + Vector3.new(0, 0.2, 0), if perfect then SPARK else c, 14 + chain * 4)
		CameraController.punch(if perfect then 0.14 else 0.08)
		CameraController.shake(0.12, 0.25 + chain * 0.1)
		for i, w in FeelFx.bounceWords(chain, perfect) do
			word(
				at + Vector3.new(0, 3 + i * 1.6, 0),
				w,
				if i == 1 then Color3.fromRGB(255, 236, 120) else Color3.fromRGB(120, 255, 200)
			)
		end
	elseif kind == "dolphin" then
		AudioController.play("feelDolphin", at)
		ring(at + Vector3.new(0, 0.2, 0), WATER, 10)
		FxLib.emit("bubble", WATER, at, 6, Vector3.yAxis)
		FxLib.emit("shard", WATER, at, 4, Vector3.yAxis) -- spray
	elseif kind == "poleCatch" then
		AudioController.play("feelPoleCatch", at)
		FxLib.emit("spark", SPARK, at, 6, back)
	elseif kind == "poleFling" then
		AudioController.play("feelPoleFling", at)
		CameraController.punch(0.1)
		ring(at, Color3.fromRGB(240, 236, 226), 9)
	end
end

function FeelFx.init()
	MoveController.Feel:Connect(onFeel)
	-- back into the water after a dolphin leap: the splash again
	MoveController.ModeChanged:Connect(function(mode: string, old: string)
		if mode == "ground" and old == "air" and os.clock() < MoveController.feelPoseUntil + 0.3 then
			if MoveController.feelPose == "dolphin" then
				local root = player.Character
					and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				-- only back into water (a dolphin leap onto a beach just lands)
				local wet = RaycastParams.new()
				wet.FilterType = Enum.RaycastFilterType.Exclude
				wet.FilterDescendantsInstances = { player.Character :: Instance }
				wet.IgnoreWater = false
				local hit = root
					and Workspace:Raycast(root.Position + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), wet)
				if root and hit and hit.Material == Enum.Material.Water then
					AudioController.play("feelDolphin", root.Position)
					ring(root.Position, WATER, 8)
				end
			end
		end
	end)
	-- while sliding: sparks and dust streaming off the heel
	local nextPuff = 0
	RunService.RenderStepped:Connect(FrameProf.wrap("FeelFx", function()
		if MoveController.mode ~= "powerSlide" then
			return
		end
		local now = os.clock()
		if now < nextPuff then
			return
		end
		nextPuff = now + 0.06
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local v = MoveController.velocity
		local flat = Vector3.new(v.X, 0, v.Z)
		local back = if flat.Magnitude > 1 then -flat.Unit else -root.CFrame.LookVector
		local heel = root.Position + Vector3.new(0, -1.4, 0) - back * 1.2
		local g, c = ground(heel)
		local at = g or heel
		FxLib.emit("spark", SPARK, at + Vector3.new(0, 0.2, 0), 2, back + Vector3.new(0, 0.4, 0))
		FxLib.emit("dust", c, at + Vector3.new(0, 0.3, 0), 1, back + Vector3.new(0, 0.3, 0))
	end))
end

return FeelFx
