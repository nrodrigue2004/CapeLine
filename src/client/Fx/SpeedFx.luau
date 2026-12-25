-- SpeedFx: cinematic movement (2026-11-23, nate: "the movement needs to feel more cinematic", "making MOVEMENT
-- cinematic is very important"; Everything Left 848-851, Config.Cinema.move). This device only, cheap on phones:
-- * streaks: thin wind lines rush past the camera along your travel once you move faster than `from` (full at
--   `full`), a small pool moved with one BulkMoveTo (count per preset; none on Reduce flashing)
-- * boom: the sonic boom (Fx.MoveAudio's moment) blows a ring out round you facing your travel, and the view
--   punches wide
-- * pass: flying (or sprinting, dashing, riding) fast past a wall or a robot close at your side whooshes (the
--   passWhoosh row) with a small shake and a flash of the streaks
-- * superLand: a landing from a fall faster than `fall` slows time for a beat (FinisherFx.beat "land"), thumps
--   (superLand row) and blows a shock ring along the ground
-- * takeoff: lifting off into flight from the ground blows a ground ring and punches the view (861)
-- * dive: diving at `vy` or faster rumbles the camera (862; the landing is the super landing)
-- * brake: flight slowing from `from` to under `to` within `within` s puffs a ring ahead (863)
-- * skim: flying fast low over water throws a spray ring at the surface and splashes (864)
-- * ghosts: past `speed` the body leaves fading afterimages (866; medium and high presets)
-- * cloud: crossing the cloud layer fast washes the view white, by the Clouds' cover (865)
-- * apex: a leap or a swing's fling that rose at `rise`+ studs/s hangs a beat at its top (867, camera.beat.apex)
-- Changes nothing about movement.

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
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local TravelSpeed = require(script.Parent.Parent.Controllers.TravelSpeed)
local FinisherFx = require(script.Parent.FinisherFx)

local SpeedFx = {}

local S = Config.Cinema.move
local player = Players.LocalPlayer

local folder: Folder? = nil
local function holder(): Instance
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "SpeedFx"
		f.Parent = Workspace.CurrentCamera
		folder = f
	end
	return folder :: Folder
end

local function bare(size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.Transparency = 1
	return p
end

-- Which streak count a preset draws (pure: tests read it)
function SpeedFx.count(preset: string, reduce: boolean): number
	if reduce then
		return 0
	end
	return S.streaks.count[preset] or S.streaks.count.medium
end

-- How strong the streaks are at a speed (0..1)
function SpeedFx.strength(speed: number): number
	local T = S.streaks
	return math.clamp((speed - T.from) / (T.full - T.from), 0, 1)
end

-- the pool: each line's distance ahead along the travel, angle and radius round it
type Streak = { part: Part, d: number, a: number, r: number }
local pool: { Streak } = {}
local shown = false
local flash = 0

local function respawn(s: Streak, far: boolean)
	local T = S.streaks
	s.d = if far then T.ahead * (0.5 + 0.5 * math.random()) else T.ahead * math.random()
	s.a = math.random() * 2 * math.pi
	s.r = T.radius[1] + (T.radius[2] - T.radius[1]) * math.random()
end

local function ensure(n: number)
	local T = S.streaks
	while #pool < n do
		local s = {
			part = bare(Vector3.new(T.width, T.width, T.len), Color3.new(1, 1, 1)),
			d = 0,
			a = 0,
			r = 0,
		}
		respawn(s, false)
		s.part.Parent = holder()
		table.insert(pool, s)
	end
end

local function hide()
	if shown then
		shown = false
		for _, s in pool do
			s.part.Transparency = 1
		end
	end
end

local parts: { BasePart } = {}
local cfs: { CFrame } = {}
local function stepStreaks(dt: number)
	local cam = Workspace.CurrentCamera
	local v = MoveController.velocity
	local speed = v.Magnitude
	local k = math.max(SpeedFx.strength(speed), flash)
	local n = SpeedFx.count(QualityController.name, CameraController.reduceMotion)
	if not cam or k <= 0 or n <= 0 or speed < 1 then
		hide()
		return
	end
	ensure(n)
	local T = S.streaks
	local dir = v.Unit
	local up = if math.abs(dir.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = dir:Cross(up).Unit
	local up2 = right:Cross(dir).Unit
	local eye = cam.CFrame.Position
	table.clear(parts)
	table.clear(cfs)
	local alpha = 1 - T.alpha * k
	for i, s in pool do
		local part = s.part
		if i > n then
			if part.Transparency < 1 then
				part.Transparency = 1
			end
			continue
		end
		s.d -= speed * T.rel * dt
		if s.d < -T.behind then
			respawn(s, true)
		end
		local off = right * (math.cos(s.a) * s.r) + up2 * (math.sin(s.a) * s.r)
		local at = eye + dir * s.d + off
		table.insert(parts, part)
		table.insert(cfs, CFrame.lookAt(at, at + dir))
		if math.abs(part.Transparency - alpha) > 0.02 then
			part.Transparency = alpha
		end
	end
	shown = true
	Workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- a ring that blows out and fades: its flat face across `axis`
local function ring(at: Vector3, axis: Vector3, from: number, to: number, time: number, color: Color3)
	if CameraController.reduceMotion then
		return
	end
	local p = bare(Vector3.new(0.25, from, from), color)
	p.Shape = Enum.PartType.Cylinder
	p.Transparency = S.ring.alpha
	local a = if axis.Magnitude > 1e-3 then axis.Unit else Vector3.yAxis
	-- a cylinder's round faces are across its X axis
	p.CFrame = CFrame.lookAt(at, at + a) * CFrame.Angles(0, math.rad(90), 0)
	p.Parent = holder()
	local tw = TweenService:Create(
		p,
		TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.05, to, to), Transparency = 1 }
	)
	tw.Completed:Connect(function()
		p:Destroy()
	end)
	tw:Play()
end

-- The sonic boom's look (Fx.MoveAudio calls this when the boom plays)
-- (wide: { from, to, time } for the travel speed's own bigger ring, Fx.TravelFx, 2026-12-25)
function SpeedFx.boom(at: Vector3?, vel: Vector3, wide: { number }?)
	if not at or vel.Magnitude < 1 then
		return
	end
	local B = S.ring
	if wide then
		ring(at, vel, wide[1], wide[2], wide[3], Color3.fromRGB(235, 245, 255))
	end
	ring(at, vel, B.from, B.to, B.time, Color3.fromRGB(235, 245, 255))
	task.delay(B.time * 0.3, function()
		ring(at - vel.Unit * 3, vel, B.from * 0.7, B.to * 0.7, B.time, Color3.fromRGB(200, 225, 255))
	end)
	CameraController.punch(B.punch)
	flash = 1
end

-- whether a close pass whooshes (pure: tests read it): fast enough, in a moving mode, past the gap
function SpeedFx.passNow(speed: number, mode: string, sinceLast: number): boolean
	local P = S.pass
	return speed >= P.speed and P.modes[mode] == true and sinceLast >= P.gap
end

local passParams = RaycastParams.new()
passParams.FilterType = Enum.RaycastFilterType.Exclude
passParams.IgnoreWater = true
local lastPass, lastProbe = -99, 0
local function stepPass(now: number)
	local P = S.pass
	if now - lastProbe < P.every then
		return
	end
	lastProbe = now
	local v = MoveController.velocity
	local speed = v.Magnitude
	if not SpeedFx.passNow(speed, MoveController.mode, now - lastPass) then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	passParams.FilterDescendantsInstances = { char, holder() }
	local dir = v.Unit
	local up = if math.abs(dir.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	local right = dir:Cross(up).Unit
	local pos = root.Position + dir * (speed * P.every) -- a little ahead: the whoosh lands as it passes
	for _, side in { right, -right, up, -up } do
		local hit = Workspace:Raycast(pos, side * P.side, passParams)
		if hit and hit.Instance.Transparency < 0.9 then
			lastPass = now
			AudioController.play("passWhoosh", hit.Position)
			CameraController.shake(P.shake[1], P.shake[2])
			flash = math.max(flash, P.flash)
			return
		end
	end
end

-- whether a flight slowdown is an air brake (pure: tests read it): from `from`+ to under `to` within `within` s
function SpeedFx.braked(fastAt: number, speed: number, now: number): boolean
	local B = S.brake
	return speed < B.to and now - fastAt <= B.within
end

local ghostParts =
	{ "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg" }
local ghostLive = 0
local function ghost(char: Model)
	local G = S.ghosts
	if ghostLive >= G.max then
		return
	end
	ghostLive += 1
	local made: { Part } = {}
	for _, name in ghostParts do
		local src = char:FindFirstChild(name) :: BasePart?
		if src then
			local p =
				bare(src.Size, G.color and Color3.fromRGB(G.color[1], G.color[2], G.color[3]) or src.Color)
			p.CFrame = src.CFrame
			p.Transparency = G.alpha
			p.Parent = holder()
			table.insert(made, p)
		end
	end
	for _, p in made do
		TweenService:Create(p, TweenInfo.new(G.life), { Transparency = 1 }):Play()
	end
	task.delay(G.life, function()
		ghostLive -= 1
		for _, p in made do
			p:Destroy()
		end
	end)
end

local waterParams = RaycastParams.new()
waterParams.FilterType = Enum.RaycastFilterType.Include
waterParams.IgnoreWater = false

local fastAt, lastBrake, lastGhost, lastSkim, lastDive = -99, -99, -99, -99, -99
local peakVy, prevVy = 0, 0
local lastCloud = -99
local mistFrame: Frame? = nil
local function mist(cover: number)
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return
	end
	if not mistFrame or not mistFrame.Parent then
		local sg = Instance.new("ScreenGui")
		sg.Name = "CloudMist"
		sg.IgnoreGuiInset = true
		sg.ResetOnSpawn = false
		sg.DisplayOrder = -5 -- under the HUD
		local f = Instance.new("Frame")
		f.Size = UDim2.fromScale(1, 1)
		f.BorderSizePixel = 0
		f.BackgroundColor3 = Color3.fromRGB(245, 248, 255)
		f.BackgroundTransparency = 1
		f.Parent = sg
		sg.Parent = gui
		mistFrame = f
	end
	local f = mistFrame :: Frame
	f.BackgroundTransparency = 1 - S.cloud.alpha * cover
	TweenService:Create(f, TweenInfo.new(S.cloud.time, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
		:Play()
end
local function stepMoves(now: number)
	local v = MoveController.velocity
	local speed = v.Magnitude
	local mode = MoveController.mode
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or CameraController.reduceMotion then
		return
	end
	-- the dive bomb's rumble
	if mode == "fly" and v.Y <= S.dive.vy and now - lastDive >= S.dive.every then
		lastDive = now
		CameraController.shake(S.dive.shake[1], S.dive.shake[2])
	end
	-- the air brake
	if mode == "fly" then
		if speed >= S.brake.from then
			fastAt = now
		elseif SpeedFx.braked(fastAt, speed, now) and now - lastBrake >= S.brake.gap then
			lastBrake, fastAt = now, -99
			local look = root.CFrame.LookVector
			ring(
				root.Position + look * 4,
				look,
				S.ring.from,
				S.ring.to * 0.6,
				S.ring.time,
				Color3.fromRGB(235, 245, 255)
			)
			CameraController.push(S.brake.push)
		end
	end
	-- skimming low over water
	if (mode == "fly" or mode == "dash") and speed >= S.skim.speed and now - lastSkim >= S.skim.every then
		waterParams.FilterDescendantsInstances = { Workspace.Terrain }
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -S.skim.height, 0), waterParams)
		if hit and hit.Material == Enum.Material.Water then
			lastSkim = now
			ring(
				hit.Position + Vector3.new(0, 0.3, 0),
				Vector3.yAxis,
				2,
				S.skim.ring,
				0.5,
				Color3.fromRGB(225, 245, 255)
			)
			if now - lastPass >= S.pass.gap then
				lastPass = now
				AudioController.play("splash", hit.Position)
			end
		end
	end
	-- the top of a big leap or a swing's fling hangs a beat (867)
	local A = S.apex
	if (mode == "air" or mode == "glide") and v.Y > 0 then
		peakVy = math.max(peakVy, v.Y)
	elseif mode ~= "air" and mode ~= "glide" then
		peakVy = 0
	end
	if prevVy > 0 and v.Y <= 0 and peakVy >= A.rise then
		peakVy = 0
		if TravelSpeed.k < 0.2 then -- (2026-12-25) never in the middle of a chain of swings or bounds: it would stutter
			FinisherFx.beat("apex")
		end
	end
	prevVy = v.Y
	-- punching through the cloud layer (865): crossing City.ceilingCloudY fast, a white mist washes the view,
	-- scaled by the Clouds' cover (WeatherFx eases it per weather), none under `minCover`
	local CL = S.cloud
	local y = root.Position.Y
	local cloudY = Config.City.ceilingCloudY
	if
		cloudY
		and math.abs(v.Y) >= CL.vy
		and math.abs(y - cloudY) <= CL.band
		and now - lastCloud >= CL.gap
	then
		local clouds = Workspace.Terrain:FindFirstChildOfClass("Clouds")
		local cover = if clouds and clouds.Enabled then clouds.Cover else 0
		if cover >= CL.minCover then
			lastCloud = now
			mist(math.clamp(cover, 0, 1))
			flash = 1
		end
	end
	-- afterimages
	local G = S.ghosts
	if
		speed >= G.speed
		and QualityController.name ~= "low"
		and now - lastGhost >= G.every * (1 + 2 * TravelSpeed.k)
		and char
	then
		lastGhost = now
		ghost(char)
	end
end

function SpeedFx.init()
	RunService.RenderStepped:Connect(FrameProf.wrap("SpeedFx", function(dt: number)
		flash = math.max(0, flash - dt * S.streaks.flashFade)
		stepStreaks(math.min(dt, 0.1))
		stepPass(os.clock())
		stepMoves(os.clock())
	end))
	-- the takeoff burst: off the ground into flight
	MoveController.ModeChanged:Connect(function(mode: string, old: string)
		if mode ~= "fly" or (old ~= "ground" and old ~= "charge") then
			return
		end
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local T = S.takeoff
			ring(
				root.Position - Vector3.new(0, 2.8, 0),
				Vector3.yAxis,
				T.ring[1],
				T.ring[2],
				T.time,
				Color3.fromRGB(240, 236, 226)
			)
			CameraController.punch(T.punch)
			CameraController.shake(T.shake[1], T.shake[2])
		end
	end)
	MoveController.Landed:Connect(function(pos: Vector3, fallSpeed: number, rolled: boolean?)
		local L = S.superLand
		if fallSpeed < L.fall then
			return
		end
		-- a feel-move landing roll (Config.Move.feel.roll) keeps running: the ring and thump, never the time beat
		if not rolled then
			FinisherFx.beat("land")
		end
		AudioController.play("superLand", pos)
		local foot = pos - Vector3.new(0, 2.5, 0)
		ring(foot, Vector3.yAxis, L.ring[1], L.ring[2], L.time, Color3.fromRGB(255, 244, 220))
	end)
end

return SpeedFx
