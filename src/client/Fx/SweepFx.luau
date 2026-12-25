-- SweepFx: the held beam and breath on every screen (nate 2026-11-23, Everything Left 886; Abilities `sweep`,
-- Shared.SweepRules, Config.Combat.sweep). CombatClient starts one for your own press at once (its aim is your
-- camera's, turned like the server's) and for anyone else's from the server's CAST record (their aim follows the
-- TICK records, turned toward each one), and stops it on the END record, the key up or its hold.
-- * Searing Gaze: both eyes blaze, twin rays leave the eyes and meet a few studs out (EyeBeamFx's eye geometry), and a
--   white-hot core inside an orange glow pours on to where it meets a wall or the ground (a ray each frame). Where it
--   burns: a glowing spot, sparks and embers, smoke, and molten glow marks left on the wall or road that cool from
--   white-orange to a dark scorch (a few per beam, reused). Robots set alight flicker with flame (burn ticks).
-- * Rime Breath: a roaring stream of frost mist and flakes from the mouth in the breath's cone (two emitters of the
--   effects sheets), frost where it lands. Frozen robots wear an ice shell (a box of ice, shards at the feet) until
--   it thaws or a hard hit shatters it (shards, flakes, iceShatter).
-- * Your own screen: a slow push in, small shakes, a heat shimmer (the beam) or a frost rim (the breath) at the
--   screen's edge, and the held sound loop (AudioController.loop heatBeam / frostBreath). Others hear the starts,
--   the scorches, the freezes and the shatters where they happen.
-- Particle counts come from FxLib's budget and the preset (Config.Combat.sweep.sparks, mist); a phone draws fewer.
-- The beam, shell and screen edges are part-built (PLACEHOLDER ART until the VFX pass draws textures for them).
-- One RenderStepped step draws what is live; with nothing live it disconnects.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local FxPlan = require(Shared:WaitForChild("FxPlan"))
local SweepRules = require(Shared:WaitForChild("SweepRules"))

local FxLib = require(script.Parent.FxLib)
local EyeBeamFx = require(script.Parent.EyeBeamFx)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local SweepFx = {}

local SW = Config.Combat.sweep
local L = Config.Fx.lib
local player = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local HOT = Color3.fromRGB(210, 118, 63)
local CORE = Color3.fromRGB(231, 221, 194)
local SCORCH = Color3.fromRGB(40, 30, 26)
local ICE = Color3.fromRGB(183, 214, 227)
local DEEP = Color3.fromRGB(124, 171, 205)
local UP = Vector3.new(0, 1, 0)
local MELTS = 8 -- molten marks a beam keeps (reused oldest first)

local function cap(t: { [string]: number }): number
	return t[QualityController.name] or t.medium
end

export type Entry = {
	kind: string,
	userId: number,
	mine: boolean,
	color: Color3,
	row: any,
	dir: Vector3,
	want: Vector3,
	dirFn: (() -> Vector3?)?,
	fallback: Vector3,
	untilT: number,
	last: number,
	fxAt: number,
	meltAt: number,
	shakeAt: number,
	lastTip: Vector3?,
	folder: Folder,
	parts: { [string]: BasePart },
	melts: { BasePart },
	meltNext: number,
	emitters: { ParticleEmitter },
	att: Attachment?,
}

local live: { [number]: Entry } = {}
local conn: RBXScriptConnection? = nil
local screen: ScreenGui? = nil
local holder: Folder? = nil

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.IgnoreWater = false
-- (polish pass 19) the eye beam goes through the water to what it hits under it, as the server's beam does now
-- (CombatService landPoint); the frost breath keeps rayParams and its water
local beamParams = RaycastParams.new()
beamParams.FilterType = Enum.RaycastFilterType.Include
beamParams.IgnoreWater = true
local function refreshRay()
	local city = Workspace:FindFirstChild("City")
	rayParams.FilterDescendantsInstances = if city then { city, Workspace.Terrain } else { Workspace.Terrain }
	beamParams.FilterDescendantsInstances = rayParams.FilterDescendantsInstances
end

local function folderOf(): Folder
	if holder and holder.Parent then
		return holder
	end
	local f = Instance.new("Folder")
	f.Name = "SweepFx"
	f.Parent = Workspace
	holder = f
	return f
end

local function part(name: string, parent: Instance, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	if shape then
		p.Shape = shape
	end
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Transparency = 1 -- shown once drawn
	p.Parent = parent
	return p
end

-- A cylinder from a to b, `w` studs across (a cylinder's axis is its X)
local function span(p: BasePart, a: Vector3, b: Vector3, w: number)
	local d = b - a
	local len = d.Magnitude
	if len < 0.05 then
		p.Transparency = 1
		return
	end
	p.Size = Vector3.new(len, w, w)
	p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
end

local function charOf(userId: number): Model?
	local p = Players:GetPlayerByUserId(userId)
	return p and p.Character
end

-- Where it leaves from now: the eye centre (the beam) or the mouth under it (the breath)
local function originOf(e: Entry): (Vector3?, Vector3?, Vector3?)
	local char = charOf(e.userId)
	local l, r, c = EyeBeamFx.eyes(char)
	if not c then
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return nil, nil, nil
		end
		c = root.Position + Vector3.new(0, 1.72, 0)
	end
	if e.kind == "frost" then
		local head = char and char:FindFirstChild("Head") :: BasePart?
		local s = if head and head:IsA("BasePart") then head.Size.Y / 1.277 else 1
		local x, y, z = SweepRules.mouth(c.X, c.Y, c.Z, SW.mouthDrop, s, Config.Combat.eyeBeam.maxScale)
		return l, r, Vector3.new(x, y, z)
	end
	return l, r, c
end

---------------------------------------------------------------------------
-- your own screen: the heat shimmer or the frost rim (PLACEHOLDER ART: gradient frames until a texture is drawn)
---------------------------------------------------------------------------
local function screenOn(kind: string?)
	if not kind then
		if screen then
			screen.Enabled = false
		end
		return
	end
	if not screen then
		local g = Instance.new("ScreenGui")
		g.Name = "SweepScreen"
		g.IgnoreGuiInset = true
		g.ResetOnSpawn = false
		g.DisplayOrder = 2
		for i, side in
			{
				{ 0, 0, 1, 0.16, 90 },
				{ 0, 0.84, 1, 0.16, -90 },
				{ 0, 0, 0.12, 1, 0 },
				{ 0.88, 0, 0.12, 1, 180 },
			}
		do
			local f = Instance.new("Frame")
			f.Name = "Edge" .. i
			f.BorderSizePixel = 0
			f.Position = UDim2.fromScale(side[1], side[2])
			f.Size = UDim2.fromScale(side[3], side[4])
			f.BackgroundColor3 = WHITE
			local grad = Instance.new("UIGradient")
			grad.Rotation = side[5]
			grad.Transparency = NumberSequence.new(0.35, 1)
			grad.Parent = f
			f.Parent = g
		end
		g.Parent = player:WaitForChild("PlayerGui")
		screen = g
	end
	local g = screen :: ScreenGui
	g.Enabled = true
	g:SetAttribute("Kind", kind)
	for _, f in g:GetChildren() do
		if f:IsA("Frame") then
			f.BackgroundColor3 = if kind == "heat" then HOT else ICE
		end
	end
end

local function screenStep(kind: string, t: number)
	local g = screen
	if not g or not g.Enabled then
		return
	end
	-- the heat shimmers (a quick flicker), the frost creeps in and holds
	local base = if kind == "heat"
		then 1 - SW.screen.shimmer * (0.75 + 0.25 * math.sin(t * 23))
		else 1 - SW.screen.frost * math.clamp(t / 0.8, 0, 1)
	for _, f in g:GetChildren() do
		if f:IsA("Frame") then
			f.BackgroundTransparency = math.clamp(base, 0, 1)
		end
	end
end

---------------------------------------------------------------------------
-- the beam
---------------------------------------------------------------------------
local function meltMark(e: Entry, at: Vector3, normal: Vector3)
	local p: BasePart
	if #e.melts < MELTS then
		p = part("Melt", e.folder, CORE, Enum.PartType.Cylinder)
		table.insert(e.melts, p)
	else
		e.meltNext = e.meltNext % MELTS + 1
		p = e.melts[e.meltNext]
	end
	-- a flat disc on the face it burns (the cylinder's axis along the face's normal), white-hot cooling to a scorch
	p.Parent = folderOf()
	local size = 1.2 + math.random() * 0.6
	p.Size = Vector3.new(0.08, size, size)
	p.CFrame = CFrame.lookAt(at + normal * 0.05, at + normal) * CFrame.Angles(0, math.rad(90), 0)
	p.Color = CORE
	p.Material = Enum.Material.Neon
	p.Transparency = 0
	TweenService:Create(p, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Color = SCORCH,
		Transparency = 0.6,
	}):Play()
	local stamp = (p:GetAttribute("Stamp") or 0) + 1
	p:SetAttribute("Stamp", stamp)
	task.delay(1.2, function()
		if p.Parent and p:GetAttribute("Stamp") == stamp then
			p.Material = Enum.Material.SmoothPlastic -- cooled: the glow is gone, the scorch stays a moment
		end
	end)
end

local function drawHeat(e: Entry, now: number)
	local l, r, c = originOf(e)
	if not c then
		return
	end
	local range = e.row.range or 70
	local hit = Workspace:Raycast(c, e.dir * range, beamParams)
	local tip = if hit then hit.Position else c + e.dir * range
	local P = e.parts
	local flick = 1 + 0.12 * math.sin(now * 47 + e.userId)
	-- the eyes blaze and the twin rays meet a few studs out
	local merge = EyeBeamFx.mergePoint(charOf(e.userId), tip) or c
	for key, eye in { L = l, R = r } do
		local glow, ray = P["Eye" .. key], P["Twin" .. key]
		if eye then
			glow.Transparency = 0
			glow.Size = Vector3.new(0.45, 0.45, 0.45) * flick
			glow.CFrame = CFrame.new(eye)
			ray.Transparency = 0.1
			span(ray, eye, merge, 0.16)
		else
			glow.Transparency, ray.Transparency = 1, 1
		end
	end
	P.Core.Transparency = 0
	P.Glow.Transparency = 0.55
	span(P.Core, merge, tip, 0.32 * flick)
	span(P.Glow, merge, tip, 1.1 * flick)
	P.Tip.Transparency = if hit then 0 else 1
	P.Tip.Size = Vector3.new(1.4, 1.4, 1.4) * flick
	P.Tip.CFrame = CFrame.new(tip)
	if now >= e.fxAt then
		e.fxAt = now + 0.08
		if hit then
			FxLib.emit("spark", e.color, tip, cap(SW.sparks), hit.Normal)
			FxLib.emit("ember", HOT, tip, 1, hit.Normal + UP)
			if math.random() < 0.35 then
				FxLib.emit("smoke", SCORCH, tip + hit.Normal * 0.5, 1, UP)
			end
		end
	end
	if hit and now >= e.meltAt and (not e.lastTip or (e.lastTip - tip).Magnitude > 0.9) then
		e.meltAt = now + 0.12
		e.lastTip = tip
		meltMark(e, tip, hit.Normal)
	end
end

---------------------------------------------------------------------------
-- the breath
---------------------------------------------------------------------------
local function breathEmitters(e: Entry)
	local att = Instance.new("Attachment")
	att.Name = "Breath"
	att.Parent = Workspace.Terrain
	e.att = att
	local speed = (e.row.range or 26) / 0.9
	local spread = (e.row.cone or 40) / 2
	local rate = cap(SW.mist)
	for i, kind in { "cloud", "flake" } do
		local pe = Instance.new("ParticleEmitter")
		pe.Name = "Breath" .. kind
		pe.Texture = (FxPlan.textureOf(L, kind))
		pe.Rate = if i == 1 then rate * 6 else rate * 4
		pe.Lifetime = NumberRange.new(0.6, 0.9)
		pe.Speed = NumberRange.new(speed * 0.8, speed)
		pe.SpreadAngle = Vector2.new(spread, spread)
		pe.Drag = 1.5
		pe.Size = if i == 1
			then NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 5) })
			else NumberSequence.new(0.35, 0.15)
		pe.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, if i == 1 then 0.35 else 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		pe.LightEmission = if i == 1 then 0.35 else 0.7
		pe.Color = ColorSequence.new(WHITE, if i == 1 then ICE else DEEP)
		pe.RotSpeed = NumberRange.new(-120, 120)
		pe.Rotation = NumberRange.new(0, 360)
		pe.EmissionDirection = Enum.NormalId.Front
		pe.Parent = att
		table.insert(e.emitters, pe)
	end
end

local function drawFrost(e: Entry, now: number)
	local _, _, c = originOf(e)
	local att = e.att
	if not c or not att then
		return
	end
	att.WorldCFrame = CFrame.lookAt(c, c + e.dir)
	if now >= e.fxAt then
		e.fxAt = now + 0.15
		local range = e.row.range or 26
		local hit = Workspace:Raycast(c, e.dir * range, rayParams)
		if not hit then
			local tilt = math.rad((e.row.cone or 40) / 2)
			local down = (e.dir * math.cos(tilt) - UP * math.sin(tilt)).Unit
			hit = Workspace:Raycast(c, down * range, rayParams)
		end
		if hit then
			FxLib.emit("flake", ICE, hit.Position + hit.Normal * 0.4, cap(SW.sparks), hit.Normal + UP)
			FxLib.emit("puff", WHITE, hit.Position + hit.Normal * 0.3, 1, hit.Normal)
		end
	end
end

---------------------------------------------------------------------------
-- the frame step
---------------------------------------------------------------------------
local step: () -> ()
local function ensure()
	if not conn then
		conn = RunService.RenderStepped:Connect(FrameProf.wrap("SweepFx", function()
			step()
		end))
	end
end

step = function()
	local now = os.clock()
	local any = false
	for key, e in live do
		if now >= e.untilT then
			SweepFx.stop(key)
			continue
		end
		any = true
		local dt = math.min(0.1, now - e.last)
		e.last = now
		-- your own follows your camera at once (already turned like the server's); others turn toward their ticks
		local want = if e.dirFn then e.dirFn() else nil
		if want then
			e.dir = want
		else
			local x, y, z =
				SweepRules.turn(e.dir.X, e.dir.Y, e.dir.Z, e.want.X, e.want.Y, e.want.Z, SW.turnRate * dt)
			e.dir = Vector3.new(x, y, z)
		end
		if e.kind == "heat" then
			drawHeat(e, now)
		else
			drawFrost(e, now)
		end
		if e.mine then
			-- the camera leans in while you hold it: a slow push, small shakes
			CameraController.push(SW.screen.push)
			if now >= e.shakeAt then
				e.shakeAt = now + 0.3
				CameraController.shake(0.12, if e.kind == "heat" then 0.12 else 0.08)
			end
			screenStep(e.kind, now - (e.untilT - (e.row.hold or 3)))
		end
	end
	if not any and conn then
		conn:Disconnect()
		conn = nil
	end
end

-- Start one (key: the caster's user id). dirFn: your own aim each frame (nil for others: SweepFx.aim steers them)
function SweepFx.start(
	userId: number,
	row: any,
	color: Color3,
	dir: Vector3,
	hold: number,
	dirFn: (() -> Vector3?)?
)
	SweepFx.stop(userId)
	local mine = userId == player.UserId
	if not mine then
		-- at most SW.drawn others at once on this preset (a phone in a crowd of beams); the rest are not drawn
		local others = 0
		for _, e in live do
			if not e.mine then
				others += 1
			end
		end
		if others >= cap(SW.drawn) then
			return
		end
	end
	refreshRay()
	local kind = SweepRules.kind(row) or "heat"
	local f = Instance.new("Folder")
	f.Name = "Sweep" .. userId
	f.Parent = folderOf()
	local e: Entry = {
		kind = kind,
		userId = userId,
		mine = mine,
		color = color,
		row = row,
		dir = dir.Unit,
		want = dir.Unit,
		dirFn = dirFn,
		fallback = dir.Unit,
		untilT = os.clock() + hold + 0.3,
		last = os.clock(),
		fxAt = 0,
		meltAt = 0,
		shakeAt = 0,
		lastTip = nil,
		folder = f,
		parts = {},
		melts = {},
		meltNext = 0,
		emitters = {},
		att = nil,
	}
	local char = charOf(userId)
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local at = if root then root.Position else nil
	if kind == "heat" then
		for _, key in { "L", "R" } do
			e.parts["Eye" .. key] = part("Eye" .. key, f, CORE, Enum.PartType.Ball)
			e.parts["Twin" .. key] = part("Twin" .. key, f, color, Enum.PartType.Cylinder)
		end
		e.parts.Glow = part("Glow", f, color, Enum.PartType.Cylinder)
		e.parts.Core = part("Core", f, CORE, Enum.PartType.Cylinder)
		local tip = part("Tip", f, CORE, Enum.PartType.Ball)
		if QualityController.name ~= "low" then
			local light = Instance.new("PointLight")
			light.Color = HOT
			light.Range = 14
			light.Brightness = 3
			light.Parent = tip
		end
		e.parts.Tip = tip
		if mine then
			AudioController.loop("heatBeam", true)
		end
		AudioController.play("heatBeamStart", at)
	else
		breathEmitters(e)
		if mine then
			AudioController.loop("frostBreath", true)
		end
		AudioController.play("frostBreathStart", at)
	end
	if mine then
		screenOn(kind)
		CameraController.punch(SW.screen.push)
	end
	live[userId] = e
	ensure()
end

-- Others: the server's tick turned the beam toward `dir`
function SweepFx.aim(userId: number, dir: Vector3?)
	local e = live[userId]
	if e and dir and dir.Magnitude > 0.5 then
		e.want = dir.Unit
	end
end

-- Stop one; overheat: the eyes overheated (a burst of steam from them)
function SweepFx.stop(userId: number, overheat: boolean?)
	local e = live[userId]
	if not e then
		return
	end
	live[userId] = nil
	if e.mine then
		AudioController.loop(if e.kind == "heat" then "heatBeam" else "frostBreath", false)
		screenOn(nil)
	end
	for _, pe in e.emitters do
		pe.Enabled = false
	end
	local att = e.att
	if att then
		task.delay(1, function()
			att:Destroy()
		end)
	end
	local _, _, c = originOf(e)
	if overheat and c then
		FxLib.emit("smoke", Color3.fromRGB(230, 230, 230), c, 4, UP)
		FxLib.emit("ember", HOT, c, 3, UP)
		AudioController.play("heatScorch", c)
	end
	-- the beam's parts go now; the molten marks cool on and go after their tween
	for _, p in e.parts do
		p:Destroy()
	end
	local melts = e.melts
	task.delay(3.2, function()
		for _, p in melts do
			p:Destroy()
		end
		e.folder:Destroy()
	end)
end

function SweepFx.active(userId: number): boolean
	return live[userId] ~= nil
end

---------------------------------------------------------------------------
-- what it does to robots: burns, ice shells, shatters
---------------------------------------------------------------------------
local burnAt: { [number]: number } = {}
function SweepFx.burn(at: Vector3, id: number?)
	local now = os.clock()
	if id and (burnAt[id] or 0) > now then
		return
	end
	if id then
		burnAt[id] = now + 0.25
	end
	FxLib.emit("flame", HOT, at, 2, UP)
	FxLib.emit("ember", HOT, at + UP, 1, UP)
end

-- the server's scorch where the beam cut (a wall piece or the road): a heavier spray and the scorch sound
local scorchAt = 0
function SweepFx.scorch(at: Vector3)
	FxLib.emit("spark", HOT, at, cap(SW.sparks) * 2, UP)
	FxLib.emit("smoke", SCORCH, at, 1, UP)
	local now = os.clock()
	if now >= scorchAt then
		scorchAt = now + 0.35
		AudioController.play("heatScorch", at)
	end
end

local shells: { [number]: Model } = {}
local SHARDS = { low = 2, medium = 4, high = 6 }

-- Robot `id` froze solid for `dur` s (model: its drawn body, nil when it is not drawn here)
function SweepFx.freeze(id: number, at: Vector3, dur: number, model: Model?)
	SweepFx.thaw(id)
	AudioController.play("freezeSolid", at)
	FxLib.emit("flake", ICE, at, cap(SW.sparks) + 2)
	local shell = Instance.new("Model")
	shell.Name = "IceShell" .. id
	local cf, size = CFrame.new(at), Vector3.new(4, 6, 3)
	if model then
		local ok, bcf, bsize = pcall(function()
			return model:GetBoundingBox()
		end)
		if ok then
			cf, size = bcf, bsize
		end
	end
	size = Vector3.new(math.clamp(size.X, 2, 14), math.clamp(size.Y, 3, 20), math.clamp(size.Z, 2, 14))
	local block = part("Shell", shell, ICE)
	block.Material = Enum.Material.Ice
	block.Transparency = 0.45
	block.Size = size + Vector3.new(0.6, 0.4, 0.6)
	block.CFrame = cf
	local n = SHARDS[QualityController.name] or 4
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		local w = Instance.new("WedgePart")
		w.Anchored, w.CanCollide, w.CanQuery, w.CanTouch, w.CastShadow = true, false, false, false, false
		w.Material = Enum.Material.Ice
		w.Color = if i % 2 == 0 then ICE else DEEP
		w.Transparency = 0.15
		w.Size = Vector3.new(0.6, 1.6 + (i % 3) * 0.5, 1)
		local foot = cf.Position - Vector3.new(0, size.Y / 2 - 0.6, 0)
		w.CFrame = CFrame.new(foot + Vector3.new(math.cos(a), 0, math.sin(a)) * (size.X / 2 + 0.3))
			* CFrame.Angles(0, -a, math.rad(15))
		w.Parent = shell
	end
	shell.Parent = folderOf()
	shells[id] = shell
	task.delay(dur, function()
		if shells[id] == shell then
			SweepFx.thaw(id)
		end
	end)
end

function SweepFx.thaw(id: number)
	local s = shells[id]
	if s then
		shells[id] = nil
		s:Destroy()
	end
end

-- A frozen robot's ice broke under a hard hit (mine: your hit: a punch of the camera)
function SweepFx.shatter(id: number?, at: Vector3, mine: boolean)
	if id then
		SweepFx.thaw(id)
	end
	FxLib.emit("shard", ICE, at, cap(SW.sparks) * 2 + 2)
	FxLib.emit("flake", WHITE, at, cap(SW.sparks) + 2)
	AudioController.play("iceShatter", at)
	if mine then
		CameraController.punch(0.08)
		CameraController.shake(0.15, 0.35)
	end
end

return SweepFx
