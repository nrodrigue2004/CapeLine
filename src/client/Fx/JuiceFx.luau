-- JuiceFx: the juice table's visuals that no other module draws (spec: Audio, VFX and juice). Since the tone pass
-- (nate 2026-12-24/25: "kiddish" is the top thing to fix; a serious superhero movie) nothing here is a party: no
-- confetti, no coin bursts, no stars, no fireworks. A win is heavy: a steel plate slams onto the screen and throws
-- sparks, embers rise off the bottom of the picture, a downed robot spits sparks and scrap, a fallen boss goes up in
-- secondary blasts and smoke. The rest: the safe-zone glow and Renown line on a rescue, the ring on a revive, the
-- level plate with the next unlock, the tier colour beam on a gear drop, the shield on a respawn, and the smoke,
-- sparks and STUNNED tag while a stun holds you. Reduce flashing drops the embers, the sparks and the slam.
-- No emitters past the budget (Fx.FxLib). World pieces are Blender meshes (art/blender/juice.py, Art.Juice: the glow
-- ring, the tier beam; the respawn shield wears Art.Guard's bubble); the plate's worn frame is a picture
-- (art/ui/juice_ui.py, Config.Ui.juiceArt.stamp). While a set is not imported the old parts stand in.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FxTone = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FxTone"))
local MeshFix = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeshFix"))
local Progress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progress"))

local Kit = require(script.Parent.Parent.Ui.Kit)
local Popups = require(script.Parent.Parent.Ui.Popups) -- pt-ui: one line for every popup
local State = require(script.Parent.Parent.State)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local FxLib = require(script.Parent.FxLib)

local JuiceFx = {}

JuiceFx.reduce = false -- Settings: reduce flashing (no spins, softer flashes)

local player = Players.LocalPlayer
local folder: Folder
local gui: ScreenGui
local stunned: Folder? = nil -- the stun's smoke, sparks and tag over your head
local ART = Config.Ui.juiceArt
local TONE = Config.Fx.tone

local GOLD = Color3.fromRGB(222, 176, 84) -- brass, not candy yellow
local HOT = Color3.fromRGB(255, 170, 90) -- hot metal: sparks and embers
local SOOT = Color3.fromRGB(58, 55, 54)
local STEEL = Color3.fromRGB(26, 29, 34)
local MEDAL = {
	gold = Color3.fromRGB(222, 176, 84),
	silver = Color3.fromRGB(188, 196, 208),
	bronze = Color3.fromRGB(178, 116, 72),
}

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function bit(size: Vector3, cf: CFrame, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.Shape = shape or Enum.PartType.Block
	p.CFrame = cf
	p.Parent = folder
	return p
end

-- One of an Art set's meshes placed like bit (nil while the set is not imported); its CFrame needs the set's turn
local function meshBit(set: string, name: string, size: Vector3, cf: CFrame, color: Color3): MeshPart?
	local art = ReplicatedStorage:FindFirstChild("Art")
	local folderSet = art and art:FindFirstChild(set)
	local src = folderSet and folderSet:FindFirstChild(name, true)
	if not (src and src:IsA("MeshPart")) then
		return nil
	end
	local p = MeshFix.clone(src)
	for _, c in p:GetChildren() do
		c:Destroy()
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf * MeshFix.turn(set)
	p.Parent = folder
	return p
end
local JTURN = MeshFix.turn("Juice")

local function fadeOut(p: BasePart, time: number, props: { [string]: any }?)
	local goal = props or {}
	goal.Transparency = 1
	TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(p, time + 0.1)
end

local function ring(at: Vector3, radius: number, color: Color3, time: number)
	-- the glow ring lies flat and turns a little as it spreads
	local m = meshBit("Juice", "JuiceRing", Vector3.new(1, 0.3, 1), CFrame.new(at), color)
	if m then
		m.Transparency = 0.2
		local spin = if JuiceFx.reduce then 0 else 0.6
		fadeOut(m, time, {
			Size = Vector3.new(radius * 2, 0.3, radius * 2),
			CFrame = CFrame.new(at) * CFrame.Angles(0, spin, 0) * JTURN,
		})
		return
	end
	local p = bit(
		Vector3.new(0.4, 1, 1),
		CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.PartType.Cylinder
	)
	p.Transparency = 0.3
	fadeOut(p, time, { Size = Vector3.new(0.4, radius * 2, radius * 2) })
end

-- The words here do not shout: no exclamation marks at the end
local function plain(text: string): string
	return (string.gsub(text, "!+$", ""))
end

-- A line that lifts off a spot and fades (+Renown, +Credits)
local function pop(at: Vector3, text: string, color: Color3)
	local a = Instance.new("Part")
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.Transparency = 1
	a.Size = Vector3.one
	a.Position = at
	a.Parent = folder
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(160, 40)
	b.AlwaysOnTop = true
	b.MaxDistance = 220
	b.Parent = a
	local l =
		Kit.label({ Text = plain(text), Size = UDim2.fromScale(1, 1), TextColor3 = color, maxText = 24 })
	l.TextStrokeTransparency = 0
	l.Parent = b
	TweenService
		:Create(a, TweenInfo.new(1.2, Enum.EasingStyle.Quad), { Position = at + Vector3.new(0, 4, 0) })
		:Play()
	TweenService:Create(l, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	Debris:AddItem(a, 1.3)
end

-- Hot sparks off a spot of the screen (a plate landing): thin streaks thrown out and down, cooling as they fall
local function screenSparks(x: UDim2, n: number, spread: number)
	n = FxTone.embers(TONE, n, QualityController.name, JuiceFx.reduce)
	for _ = 1, n do
		local a = math.random() * math.pi * 2
		local far = spread * (0.5 + math.random() * 0.7)
		local dx, dy = math.cos(a) * far, math.sin(a) * far * 0.45
		local p = Kit.frame({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = x + UDim2.fromOffset(dx * 0.35, dy * 0.35),
			Size = UDim2.fromOffset(math.random(8, 20), 2),
			BackgroundColor3 = Color3.fromRGB(255, 226, 180),
			round = false,
			Rotation = math.deg(math.atan2(dy, dx)),
		})
		p.Parent = gui
		local t = 0.35 + math.random() * 0.35
		TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = x + UDim2.fromOffset(dx, dy + 40),
			Size = UDim2.fromOffset(3, 1),
			BackgroundColor3 = Color3.fromRGB(190, 70, 30),
			BackgroundTransparency = 1,
		}):Play()
		Debris:AddItem(p, t + 0.05)
	end
end

-- Embers over the screen for a win: small hot flecks that lift off the bottom of the picture, drift and burn out
local EMBER = Config.Fx.lib.textures.ember
local function embers(n: number)
	n = FxTone.embers(TONE, n, QualityController.name, JuiceFx.reduce)
	for _ = 1, n do
		local size = math.random(4, 11)
		local x = math.random()
		local img = Instance.new("ImageLabel")
		img.Name = "Ember"
		img.BackgroundTransparency = 1
		img.Image = if EMBER.id ~= 0 then "rbxassetid://" .. EMBER.id else EMBER.builtin
		img.ImageColor3 = HOT
		img.ImageTransparency = 0.15
		img.Size = UDim2.fromOffset(size, size)
		img.Position = UDim2.fromScale(x, 1.02)
		img.Parent = gui
		local t = 1.4 + math.random() * 1.4
		TweenService:Create(img, TweenInfo.new(t, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(x + (math.random() - 0.4) * 0.18, 0.35 + math.random() * 0.45),
			ImageColor3 = Color3.fromRGB(150, 52, 28),
			ImageTransparency = 1,
		}):Play()
		Debris:AddItem(img, t + 0.05)
	end
end

-- A steel plate that slams onto the screen (medals, contracts, unlocks): dark metal in the medal's worn frame, dead
-- level, falling in from close to the lens and stopping hard, with sparks where it lands
local function stampNow(text: string, color: Color3, sub: string?): Frame
	-- nate 2026-11-21: "The big words on the screen in the yellow font are too big": small and high
	local at = UDim2.fromScale(0.5, 0.26)
	local f = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(210, if sub then 84 else 60),
		BackgroundColor3 = STEEL,
		BackgroundTransparency = 0.1,
	})
	Kit.stroke(f, color, 3)
	if ART and ART.stamp then
		-- the worn double frame in the medal's metal, a little past the plate's edge
		local ink = Instance.new("ImageLabel")
		ink.Name = "StampArt"
		ink.BackgroundTransparency = 1
		ink.Image = "rbxassetid://" .. ART.stamp
		ink.ImageColor3 = color
		ink.ScaleType = Enum.ScaleType.Slice
		ink.SliceCenter = Rect.new(48, 48, 472, 172)
		ink.AnchorPoint = Vector2.new(0.5, 0.5)
		ink.Position = UDim2.fromScale(0.5, 0.5)
		ink.Size = UDim2.new(1, 18, 1, 18)
		ink.ZIndex = 0 -- under the word (a child still draws over the card)
		ink.Parent = f
		for _, c in f:GetChildren() do
			if c:IsA("UIStroke") then
				c.Enabled = false -- the worn picture is the frame now
			end
		end
	end
	-- struck metal: lit from above, dark at the foot
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(130, 130, 136))
	shade.Parent = f
	local l = Kit.label({
		Text = plain(text),
		Size = UDim2.new(1, -16, 0, 44),
		Position = UDim2.fromOffset(8, 8),
		TextColor3 = color,
		maxText = 34,
	})
	l.TextStrokeTransparency = 0
	l.Parent = f
	if sub then
		local s = Kit.label({
			Text = sub,
			Size = UDim2.new(1, -16, 0, 22),
			Position = UDim2.fromOffset(8, 54),
			TextColor3 = Kit.color.paper,
			Font = Kit.bodyFont,
			maxText = 15,
		})
		s.Parent = f
	end
	local scale = Instance.new("UIScale")
	scale.Scale = if JuiceFx.reduce then 1 else 1.7
	scale.Parent = f
	f.Parent = gui
	if not JuiceFx.reduce then
		TweenService
			:Create(scale, TweenInfo.new(0.13, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 })
			:Play()
		task.delay(0.13, function()
			if f.Parent then
				-- it lands: sparks off its edges and one hard knock down
				screenSparks(at, 14, 150)
				f.Position = at + UDim2.fromOffset(0, 5)
				TweenService:Create(f, TweenInfo.new(0.12), { Position = at }):Play()
			end
		end)
	end
	task.delay(1.8, function()
		TweenService:Create(f, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
		for _, d in f:GetDescendants() do
			if d:IsA("TextLabel") then
				TweenService
					:Create(d, TweenInfo.new(0.25), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			elseif d:IsA("ImageLabel") then
				TweenService:Create(d, TweenInfo.new(0.25), { ImageTransparency = 1 }):Play()
			elseif d:IsA("UIStroke") then
				TweenService:Create(d, TweenInfo.new(0.25), { Transparency = 1 }):Play()
			end
		end
		task.delay(0.3, function()
			f:Destroy()
		end)
	end)
	return f
end

-- pt-ui: a stamp waits its turn with every other card in Ui.Popups ("stamp": dropped if it could not show
-- within a few seconds, so a late stamp never lands on a quiet moment)
local function stamp(text: string, color: Color3, sub: string?)
	Popups.show("stamp", function()
		return stampNow(text, color, sub)
	end)
end
JuiceFx.stamp = stamp -- (first-30) Ui.MoveTutor stamps a move's name

local function myRoot(): BasePart?
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

---------------------------------------------------------------------------
-- The juice rows
---------------------------------------------------------------------------

-- Enemy defeated: hot sparks, a few nuts and a puff of soot off the wreck (was a burst of gold coins); the Credits
-- line and sound say what it paid
function JuiceFx.defeat(at: Vector3?)
	if not at then
		return
	end
	local up = Vector3.new(0, 1, 0)
	FxLib.emit("hitspark", HOT, at, 8, up)
	FxLib.emit("bolt", Color3.fromRGB(96, 92, 86), at, 3, up)
	FxLib.emit("ember", HOT, at, 4)
	FxLib.emit("smoke", SOOT, at, 1)
end

-- Citizen rescued: a safe-zone glow and a Renown pop
function JuiceFx.rescue(at: Vector3?, data: { [string]: any }?)
	if not at then
		return
	end
	ring(at - Vector3.new(0, 2.5, 0), 12, Color3.fromRGB(120, 190, 150), 0.9)
	local renown = data and data.renown
	pop(at + Vector3.new(0, 3, 0), if renown then "+" .. renown .. " RENOWN" else "SAFE", GOLD)
end

-- Incident cleared: the medal struck on its plate (gold, silver or bronze)
function JuiceFx.incidentClear(_at: Vector3?, data: { [string]: any }?)
	local medal = data and data.medal or "bronze"
	stamp(string.upper(medal), MEDAL[medal] or MEDAL.bronze, "INCIDENT CLEARED")
end

-- Revived: a low ring on the ground and embers off the hero
function JuiceFx.revive(at: Vector3?)
	if not at then
		return
	end
	ring(at - Vector3.new(0, 2.5, 0), 8, GOLD, 0.8)
	FxLib.emit("ember", HOT, at, 12)
	FxLib.dust(at - Vector3.new(0, 2.5, 0), 6)
end

-- Level up: a dark steel plate with the new level struck on it drops in hard, sparks fly, the ground rings under the
-- hero and embers rise (was a spinning gold rosette); the next unlock lights up below it
local function levelBadge(_at: Vector3?, data: { [string]: any }?): Frame
	local lvl = data and data.level or State.hero.level or 1
	local at = UDim2.fromScale(0.5, 0.42)
	local badge = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = at,
		Size = UDim2.fromOffset(132, 104), -- smaller (nate 2026-11-21: unlocks on screen too big)
		BackgroundColor3 = STEEL,
		BackgroundTransparency = 0.08,
	})
	Kit.stroke(badge, GOLD, 3)
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(120, 120, 126))
	shade.Parent = badge
	local l = Kit.label({
		Text = "LEVEL",
		Size = UDim2.new(1, -16, 0, 20),
		Position = UDim2.fromOffset(8, 8),
		TextColor3 = Kit.color.paper,
		maxText = 18,
	})
	l.Parent = badge
	local n = Kit.label({
		Text = tostring(lvl),
		Size = UDim2.new(1, -16, 1, -34),
		Position = UDim2.fromOffset(8, 28),
		TextColor3 = GOLD,
		maxText = 66,
	})
	n.Parent = badge
	badge.Parent = gui
	if not JuiceFx.reduce then
		local scale = Instance.new("UIScale")
		scale.Scale = 1.9
		scale.Parent = badge
		TweenService
			:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 })
			:Play()
		task.delay(0.15, function()
			if badge.Parent then
				screenSparks(at, 24, 190)
				badge.Position = at + UDim2.fromOffset(0, 6)
				TweenService:Create(badge, TweenInfo.new(0.14), { Position = at }):Play()
			end
		end)
	end
	embers(26)
	-- the next unlock: a dark silhouette that lights up
	local nextAt, unlock = nil, nil
	for L = lvl + 1, math.min(lvl + 20, Config.Stats.levelCap) do
		local text = Progress.unlockAt(Config, L, data and data.story) -- (polish pass 25 #1) the Journal from Toasts
		if text then
			nextAt, unlock = L, text
			break
		end
	end
	-- EL 906: what this level opened (the toast no longer lists it), else the next unlock
	local now = data and (data.unlock or data.perk)
	if now then
		unlock = if data
				and data.unlock
				and data.perk
			then string.upper(data.unlock) .. "  +  MOBILITY: " .. string.upper(data.perk)
			elseif data and data.unlock then string.upper(data.unlock)
			else "MOBILITY: " .. string.upper(now)
	end
	if unlock then
		local s = Kit.label({
			Text = if now
				then "UNLOCKED: " .. unlock
				else string.format("NEXT AT %d: %s", nextAt, string.upper(unlock)),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.42, 66),
			Size = UDim2.fromOffset(340, 30),
			TextColor3 = Kit.color.muted,
			maxText = 22,
		})
		s.TextStrokeTransparency = 0.2
		s.Parent = gui
		TweenService:Create(s, TweenInfo.new(0.8, Enum.EasingStyle.Sine), { TextColor3 = GOLD }):Play()
		Debris:AddItem(s, 2.6)
	end
	local root = myRoot()
	if root then
		-- the ground takes the hit: a low ring, dust off the street and embers off the hero
		local feet = root.Position - Vector3.new(0, 2.5, 0)
		ring(feet, 11, GOLD, 0.8)
		FxLib.dust(feet, 9)
		FxLib.emit("ember", HOT, root.Position, 16)
	end
	task.delay(2.2, function()
		for _, c in badge:GetChildren() do
			if c:IsA("UIStroke") then
				TweenService:Create(c, TweenInfo.new(0.3), { Transparency = 1 }):Play()
			end
		end
		TweenService:Create(badge, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		n.Visible = false
		l.Visible = false
		Debris:AddItem(badge, 0.35)
	end)
	return badge
end

function JuiceFx.levelUp(at: Vector3?, data: { [string]: any }?)
	-- pt-ui: the plate waits its turn in Ui.Popups ("levelBadge"); the LEVEL toast always shows
	Popups.show("levelBadge", function()
		return levelBadge(at, data)
	end)
end

-- Gear drop: a beam in the tier's colour (Legendary and up chime twice; Juice plays the chimes)
function JuiceFx.gearDrop(at: Vector3?, data: { [string]: any }?)
	local tier = data and data.tier or "Common"
	local def = Config.Gear.tiers[tier]
	local color = if def then rgb(def.color) else Kit.color.paper
	local where = at or (myRoot() and (myRoot() :: BasePart).Position)
	if not where then
		return
	end
	local top = where + Vector3.new(0, 28, 0)
	local m = meshBit("Juice", "JuiceBeam", Vector3.new(2.4, 60, 2.4), CFrame.new(top), color)
	if m then
		-- the twisting light column turns as it thins, over a ground ring in the tier's colour
		m.Transparency = 0.25
		local spin = if JuiceFx.reduce then 0 else 3
		fadeOut(m, 2.5, {
			Size = Vector3.new(0.4, 60, 0.4),
			CFrame = CFrame.new(top) * CFrame.Angles(0, spin, 0) * JTURN,
		})
		ring(where - Vector3.new(0, 2.5, 0), 5, color, 1.2)
		return
	end
	local beam = bit(Vector3.new(1.2, 60, 1.2), CFrame.new(top), color)
	beam.Transparency = 0.35
	fadeOut(beam, 2.5, { Size = Vector3.new(0.2, 60, 0.2) })
end

-- Boss defeated: it goes up. Secondary blasts walk through the body, each with a core flash, fire, thrown sparks and a
-- column of soot, the last one the biggest with a ring of street dust; embers over the screen (was fireworks and
-- confetti). WorldFx draws the collapse itself.
function JuiceFx.bossDefeated(at: Vector3?)
	local where = at or (myRoot() and (myRoot() :: BasePart).Position)
	if where then
		local blasts = if JuiceFx.reduce then 3 else 6
		for i = 1, blasts do
			task.delay(i * 0.28, function()
				local last = i == blasts
				local spot = where
					+ (
						if last
							then Vector3.new(0, 4, 0)
							else Vector3.new(
								math.random(-18, 18),
								math.random(3, 26),
								math.random(-18, 18)
							)
					)
				local up = Vector3.new(0, 1, 0)
				FxLib.emit("core", HOT, spot, 1)
				FxLib.emit("flame", HOT, spot, if last then 14 else 6)
				FxLib.emit("hitspark", HOT, spot, if last then 26 else 12, up)
				FxLib.emit("smoke", SOOT, spot, if last then 10 else 4)
				FxLib.emit("chip", Color3.fromRGB(80, 76, 72), spot, if last then 14 else 5, up)
				if last then
					ring(where, 26, HOT, 0.7)
					FxLib.dust(where, 20)
				end
			end)
		end
	end
	embers(40)
end

-- The boss loot fly-in (boss fights pass 2, 2026-11-20): slivers of hot metal and one bright core a gear drop arc out
-- of the fallen boss to this hero, each landing with a short metal tick, the last one with the gear sound and a ring at
-- the feet (tone pass: were spinning gold coins and a tick that climbed in pitch like an arcade). Returns how long it runs (WorldHud shows the result card after it); 0 when this hero or the
-- boss is too far away to see it.
local LOOT_ORB = Color3.fromRGB(150, 196, 214)
function JuiceFx.bossLoot(from: Vector3, data: { [string]: any }?): number
	local L = Config.Fx.boss.loot
	local root = myRoot()
	if not root or (root.Position - from).Magnitude > L.range then
		return 0
	end
	local d = data or {}
	local coins = math.clamp(math.floor((d.credits or 0) / L.perCoin), L.coins[1], L.coins[2])
	local orbs = math.min(d.drops or 0, L.orbs)
	local total = coins + orbs
	local last = (total - 1) * L.gap + L.fly
	local landed = 0
	local function one(i: number, orb: boolean)
		task.delay((i - 1) * L.gap, function()
			local a = math.random() * math.pi * 2
			local start = from + Vector3.new(math.cos(a) * 6, 4, math.sin(a) * 6)
			local p: BasePart
			if orb then
				p = bit(Vector3.one * 0.9, CFrame.new(start), LOOT_ORB, Enum.PartType.Ball)
			else
				p = bit(Vector3.new(0.14, 0.14, 1.5), CFrame.new(start), HOT)
			end
			local t, was = 0, start
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function(dt)
				t += dt
				local k = math.min(t / L.fly, 1)
				local me = myRoot()
				local to = if me then me.Position else start
				-- a high arc: the bend point over the midpoint, `up` studs above the higher end
				local mid = (start + to) / 2 + Vector3.new(0, L.up + math.abs(start.Y - to.Y) * 0.3, 0)
				local pos = start:Lerp(mid, k):Lerp(mid:Lerp(to, k), k)
				if (pos - was).Magnitude > 0.05 then
					p.CFrame = CFrame.lookAt(pos, pos + (pos - was)) -- it flies point first, like a spark
				end
				was = pos
				if k >= 1 then
					conn:Disconnect()
					p:Destroy()
					landed += 1
					if orb then
						AudioController.play("gearDrop", nil, { volume = 0.6, pitch = 1 })
					else
						AudioController.play("skillRank", nil, { volume = 0.3, pitch = 0.9 })
					end
					if landed == total then
						ring(to - Vector3.new(0, 2.5, 0), 6, if orbs > 0 then LOOT_ORB else GOLD, 0.9)
					end
				end
			end)
			Debris:AddItem(p, L.fly + 1)
		end)
	end
	for i = 1, total do
		-- the gear orbs come last, after the coins
		one(i, i > coins)
	end
	return last
end

-- Purchase: the UNLOCKED plate
function JuiceFx.purchase(_at: Vector3?, data: { [string]: any }?)
	stamp("UNLOCKED", GOLD, data and data.name)
end

-- Respawn: the protect shield ring for 5 s
function JuiceFx.respawn()
	local root = myRoot()
	if not root then
		return
	end
	-- the geodesic shield bubble from the block's set (Art.Guard), turning slowly; else a ForceField ball
	local bubble = meshBit("Guard", "GuardBubble", Vector3.one * 9, root.CFrame, Kit.color.volt)
	local shell: BasePart = bubble or bit(Vector3.one * 9, root.CFrame, Kit.color.volt, Enum.PartType.Ball)
	local turn = if bubble then MeshFix.turn("Guard") else CFrame.identity
	shell.Material = Enum.Material.ForceField
	shell.Transparency = 0.2
	local alive = true
	local born = os.clock()
	local conn = RunService.RenderStepped:Connect(FrameProf.wrap("JuiceFx", function()
		local r = myRoot()
		if alive and r then
			local spin = if JuiceFx.reduce then 0 else (os.clock() - born) * 0.6
			shell.CFrame = CFrame.new(r.Position) * CFrame.Angles(0, spin, 0) * turn
		end
	end))
	task.delay(Config.Pvp.spawnProtect, function()
		alive = false
		conn:Disconnect()
		fadeOut(shell, 0.3)
	end)
end

-- Contract done: a stamp and the reward banner
function JuiceFx.contractDone(_at: Vector3?, data: { [string]: any }?)
	stamp("CONTRACT DONE", Kit.color.health, data and data.name and string.upper(data.name) or nil)
end

-- H7: a badge earned: the plate with the badge's name, then embers
function JuiceFx.badgeEarned(_at: Vector3?, data: { [string]: any }?)
	-- (a job's rank up, Everything Left 492, stamps RANK UP! with the job and rank)
	stamp(data and data.stamp or "BADGE", GOLD, data and data.name and string.upper(data.name) or nil)
	embers(24)
end

-- The Rogues File: a page filled (NEW PAGE with the rogue's name), a gold boss page (gold, embers) or a
-- collection milestone (the page count and the look piece it gave)
function JuiceFx.roguePage(_at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	if d.milestone then
		stamp(
			string.format("%d PAGES!", d.milestone),
			GOLD,
			d.piece and string.upper(d.piece) or "ROGUES FILE"
		)
		embers(30)
	elseif d.gold then
		stamp("GOLD PAGE", GOLD, d.name and string.upper(d.name) or "ROGUES FILE")
		embers(30)
	else
		stamp("NEW PAGE", Kit.color.paper, d.name and string.upper(d.name) or "ROGUES FILE")
	end
end

-- WP1: the daily streak reward claimed: the DAY N plate (the title's name on day 7) and embers
function JuiceFx.dailyClaim(_at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	local sub = if d.title
		then "NEW TITLE: " .. string.upper(d.title)
		else string.format("STREAK %d", d.streak or 1)
	stamp(string.format("DAY %d!", d.day or 1), GOLD, sub)
	embers(if d.title then 60 else 24)
end

-- WP1: a daily quest done: the DAILY plate with its line; all three done adds embers
function JuiceFx.dailyQuest(_at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	stamp(if d.all then "ALL DONE" else "DAILY", Kit.color.health, d.text and string.upper(d.text) or nil)
	if d.all then
		embers(40)
	end
end

---------------------------------------------------------------------------
-- Side quest chains (the juice pass, 2026-11-18; Config.Audio.sideQuest, StoryHud fires them). data: name (the
-- chain's or villain's, from Config), word (the step's stamp word), sub, credits, wait
---------------------------------------------------------------------------

-- A chain taken: the NEW QUEST plate with its name
function JuiceFx.questAccept(_at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	stamp("NEW QUEST", GOLD, d.name)
	local root = myRoot()
	if root then
		ring(root.Position - Vector3.new(0, 2.5, 0), 9, GOLD, 0.7)
	end
end

-- A step done: the step's word stamp (CAUGHT!, HELD!...) with how far along the chain is, a ring round the hero
-- and the pay pop; your part done while the other side works: the ring and the word pop only
function JuiceFx.questStep(_at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	local root = myRoot()
	if root then
		ring(root.Position - Vector3.new(0, 2.5, 0), if d.wait then 7 else 10, Kit.color.health, 0.7)
	end
	if d.wait then
		if root then
			pop(root.Position + Vector3.new(0, 4, 0), d.word or "DONE", Kit.color.health)
		end
		return
	end
	stamp(d.word or "STEP DONE", Kit.color.health, d.sub)
	if root and (d.credits or 0) > 0 then
		pop(root.Position + Vector3.new(0, 4, 0), "+" .. Kit.comma(d.credits) .. " CREDITS", GOLD)
	end
end

-- The second villain lands once the first is down: the NOT OVER YET plate, and the street jumps where it lands
function JuiceFx.questEncore(at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	stamp("NOT OVER YET", Color3.fromRGB(206, 84, 62), d.name)
	if at then
		ring(at, 16, Color3.fromRGB(206, 84, 62), 0.8)
		FxLib.dust(at, 14)
		FxLib.emit("chip", Color3.fromRGB(104, 98, 90), at, 10, Vector3.new(0, 1, 0))
	end
end

-- The finale won: the wreck blows out where the villain fell (sparks, fire, soot and a ring of dust; was fireworks) and
-- the plate with its name
function JuiceFx.questFinale(at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	local where = at or (myRoot() and (myRoot() :: BasePart).Position)
	if where then
		local up = Vector3.new(0, 1, 0)
		FxLib.emit("core", HOT, where, 1)
		FxLib.emit("hitspark", HOT, where, 26, up)
		FxLib.emit("flame", HOT, where, 8)
		FxLib.emit("ember", HOT, where, 16)
		FxLib.emit("smoke", SOOT, where, 6)
		FxLib.dust(where, 14)
		ring(where, 16, HOT, 0.8)
	end
	stamp(d.word or "TAKEN DOWN", GOLD, d.name or nil)
end

-- The chain done: embers over the result card (StoryHud draws the card) and a low brass ring round the hero
function JuiceFx.questDone()
	embers(40)
	local root = myRoot()
	if root then
		ring(root.Position - Vector3.new(0, 2.5, 0), 12, GOLD, 1)
		FxLib.emit("ember", HOT, root.Position, 12)
	end
end

-- The finale lost (Downed while the villain stands): the plate with the villain's name
function JuiceFx.questRetry(_at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	stamp("STILL STANDING", Kit.color.paper, d.name)
end

-- H7: a collection find: a small ring where it lay and a "2 / 8" line with the set's name
function JuiceFx.collectFind(at: Vector3?, data: { [string]: any }?)
	local where = at or (myRoot() and (myRoot() :: BasePart).Position)
	if not where then
		return
	end
	ring(where, 6, Color3.fromRGB(150, 186, 200), 0.6)
	local text = if data and data.count
		then string.format("%s %d / %d", string.upper(data.name or "FIND"), data.found or 0, data.count)
		else "FOUND"
	pop(where + Vector3.new(0, 3, 0), text, GOLD)
end

-- side-content (2026-11-19): a lore page read: a few scorched pages lift off the book, a low ring and the
-- "LORE 3 / 21" line (LoreClient shows the caption card itself); a district or the whole set done adds the plate with
-- its title and embers
function JuiceFx.lorePage(at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	local where = at or (myRoot() and (myRoot() :: BasePart).Position)
	if not where then
		return
	end
	local paper = Color3.fromRGB(176, 164, 142)
	ring(where, 7, GOLD, 0.7)
	FxLib.emit("ember", HOT, where, 6)
	local n = if JuiceFx.reduce then 3 else 6
	for i = 1, n do
		local a = i / n * math.pi * 2
		local out = Vector3.new(math.cos(a), 0.6 + (i % 3) * 0.35, math.sin(a))
		local pg = bit(
			Vector3.new(0.9, 0.05, 1.2),
			CFrame.new(where) * CFrame.Angles(math.random() * 3, a, math.random() * 3),
			paper
		)
		pg.Material = Enum.Material.SmoothPlastic
		fadeOut(pg, 0.9 + (i % 4) * 0.1, {
			CFrame = CFrame.new(where + out * (5 + (i % 3) * 2))
				* CFrame.Angles(math.random() * 6, a * 2, math.random() * 6),
		})
	end
	if d.count then
		pop(where + Vector3.new(0, 3, 0), string.format("LORE %d / %d", d.found or 0, d.count), GOLD)
	end
	if d.title then
		stamp(if d.all then "ARCHIVE COMPLETE" else "DISTRICT READ", GOLD, "TITLE: " .. string.upper(d.title))
		embers(if d.all then 60 else 24)
	end
end

-- side-content (2026-11-19): a mobility rank trained: a rush of speed lines and dust out from your feet and the
-- TRAINED plate with the rank's name
function JuiceFx.moveTrain(_at: Vector3?, data: { [string]: any }?)
	local d = data or {}
	local root = myRoot()
	if root then
		local feet = root.Position - Vector3.new(0, 2.5, 0)
		ring(feet, 10, Color3.fromRGB(122, 160, 190), 0.6)
		FxLib.dust(feet, 8)
		for i = 1, (if JuiceFx.reduce then 4 else 10) do
			local a = i / 10 * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0.15, math.sin(a))
			local line =
				bit(Vector3.new(0.2, 0.2, 3), CFrame.lookAt(feet, feet + dir), Color3.fromRGB(196, 208, 218))
			fadeOut(
				line,
				0.45,
				{ CFrame = CFrame.lookAt(feet + dir * 9, feet + dir * 10), Size = Vector3.new(0.1, 0.1, 6) }
			)
		end
	end
	stamp("TRAINED", Color3.fromRGB(122, 160, 190), d.name and string.upper(d.name) or nil)
end

-- H7: a costume contest calls for contestants: a small CONTEST plate
function JuiceFx.contestCall()
	stamp("CONTEST", Color3.fromRGB(168, 146, 196), "COSTUME CONTEST ON THE PLAZA")
end

-- H7: the results: embers, and the WINNER plate on the winner's screen
function JuiceFx.contestWin(_at: Vector3?, data: { [string]: any }?)
	if data and data.mine then
		stamp("WINNER", GOLD, "COSTUME CONTEST")
		embers(60)
	else
		embers(20)
	end
end

-- A famous fake unmasked (lore step 4; Juice.fire("unmask")): its face cracks to show metal: a white flash on
-- the screen when it is near you (soft with reduce flashing), a burst of metal glints and a red FAKE line
function JuiceFx.unmask(at: Vector3?, data: { [string]: any }?)
	if not at then
		return
	end
	ring(at, 9, Color3.fromRGB(255, 240, 220), 0.35)
	ring(at, 5, Color3.fromRGB(214, 62, 52), 0.5)
	FxLib.emit("hitspark", HOT, at, 10, Vector3.new(0, 1, 0))
	for i = 1, 8 do
		local a = i / 8 * math.pi * 2
		local g = bit(
			Vector3.new(0.2, 0.2, 1.4),
			CFrame.lookAt(at, at + Vector3.new(math.cos(a), 0.5, math.sin(a))),
			Color3.fromRGB(205, 210, 220)
		)
		g.Material = Enum.Material.Metal
		fadeOut(g, 0.45, { CFrame = g.CFrame * CFrame.new(0, 0, -6) })
	end
	pop(at + Vector3.new(0, 3, 0), "FAKE", Color3.fromRGB(214, 62, 52))
	if data and data.near then
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.new(1, 1, 1)
		f.BackgroundTransparency = if JuiceFx.reduce then 0.85 else 0.35
		f.ZIndex = 50
		f.Parent = gui
		TweenService:Create(f, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
			:Play()
		Debris:AddItem(f, 0.4)
	end
end

-- Stunned (PvP crowd control): your bell is rung. Soot and sparks come off the head and a small STUNNED tag stays over
-- it until it wears off, so you and the hero who did it both read it (was three stars circling the head)
function JuiceFx.dazed(on: boolean)
	if not on then
		if stunned then
			stunned:Destroy()
			stunned = nil
		end
		return
	end
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if stunned or not head then
		return
	end
	local mine = Instance.new("Folder")
	mine.Name = "Dazed"
	mine.Parent = folder
	stunned = mine
	local b = Instance.new("BillboardGui")
	b.Name = "Tag"
	b.Size = UDim2.fromOffset(84, 20)
	b.StudsOffset = Vector3.new(0, 2.4, 0)
	b.AlwaysOnTop = true
	b.Adornee = head
	b.Parent = mine
	local l = Kit.label({
		Text = "STUNNED",
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Color3.fromRGB(226, 208, 176),
		maxText = 18,
	})
	l.TextStrokeTransparency = 0
	l.Parent = b
	task.spawn(function()
		while stunned == mine and head.Parent do
			local at = head.Position + Vector3.new(0, 0.6, 0)
			FxLib.emit("smoke", SOOT, at, 1)
			FxLib.emit("hitspark", HOT, at, 3, Vector3.new(0, 1, 0))
			task.wait(0.35)
		end
	end)
end

function JuiceFx.init()
	folder = Instance.new("Folder")
	folder.Name = "JuiceFx"
	folder.Parent = Workspace
	gui = Kit.screen("Juice", 15)
	-- the stun's look follows the local stun
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("JuiceFx", function(dt)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		local cc = State.status and State.status.cc
		local stun = cc and cc.stun
		JuiceFx.dazed(stun ~= nil and os.clock() < stun.untilT)
	end))
end

return JuiceFx
