-- TravelFx: the city answers a hero going past fast (the mobility rework, nate 2026-12-25: "wind, sonic boom, windows
-- shake"; Config.Fx.travel, Shared.PassReact). Looks and sounds on this device only, near the camera only, inside the
-- preset's counts; it never moves anyone and nothing here is on the server.
-- * skimming the street kicks up dust and litter behind (sand on a beach, spray over water), other fast heroes too
-- * a wall beside a fast pass shakes: glints of glass off its face and the rattle of its windows
-- * a car close by may set its alarm off: hazards blinking, a few short beeps (CityLife.alarm; never a siren)
-- * reaching full travel speed (TravelSpeed.Topped) is the big sonic boom: a wide ring, the walls and cars round it
-- Under Reduce flashing the glints and rings go; the dust, the sounds and the alarms' beeps stay.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local PassReact = require(Shared:WaitForChild("PassReact"))

local Controllers = script.Parent.Parent.Controllers
local MoveController = require(Controllers.MoveController)
local TravelSpeed = require(Controllers.TravelSpeed)
local CameraController = require(Controllers.CameraController)
local QualityController = require(Controllers.QualityController)
local AudioController = require(Controllers.AudioController)
local PhaseClient = require(Controllers.PhaseClient)
local FxLib = require(script.Parent.FxLib)
local SpeedFx = require(script.Parent.SpeedFx)
local CityLife = require(script.Parent.CityLife)

local TravelFx = {}

local T = Config.Fx.travel
local S = Config.Life.sounds
local me = Players.LocalPlayer
local GLASS = Color3.fromRGB(225, 240, 255)
local PAPER = Color3.fromRGB(236, 230, 214)
local WATER = Color3.fromRGB(220, 240, 250)

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = false
local filterFor: Instance? = nil

local function rootOf(p: Player): BasePart?
	local char = p.Character
	return (char and char:FindFirstChild("HumanoidRootPart")) :: BasePart?
end

-- dust and litter behind a hero low over the ground
local function kickUp(pos: Vector3, v: Vector3)
	local speed = v.Magnitude
	if PassReact.strength(T, speed) <= 0 then
		return
	end
	local hit = Workspace:Raycast(pos, Vector3.new(0, -(T.low + 4), 0), params)
	if not hit then
		return
	end
	local dust, litter = PassReact.dust(T, QualityController.name, speed, pos.Y - 3 - hit.Position.Y)
	if dust <= 0 then
		return
	end
	local flat = Vector3.new(v.X, 0, v.Z)
	local back = if flat.Magnitude > 1 then -flat.Unit else Vector3.zAxis
	local side = back:Cross(Vector3.yAxis)
	local at = hit.Position + Vector3.new(0, 0.6, 0)
	if hit.Material == Enum.Material.Water then
		FxLib.emit("dust", WATER, at, dust, (back + Vector3.new(0, 0.9, 0)).Unit)
		return
	end
	local color = if hit.Instance:IsA("BasePart")
		then (hit.Instance :: BasePart).Color:Lerp(Color3.fromRGB(196, 188, 172), 0.6)
		else Color3.fromRGB(196, 188, 172)
	for i = 1, dust do
		local s = if i % 2 == 0 then side else -side
		FxLib.emit("dust", color, at + s * 1.5, 1, (back + s * 0.7 + Vector3.new(0, 0.35, 0)).Unit)
	end
	if litter > 0 then
		FxLib.emit("paperbit", PAPER, at, litter, (back * 0.4 + Vector3.new(0, 1, 0)).Unit)
	end
end

-- a wall's windows shake: glints down its face and the rattle
local function shakeWall(at: Vector3, normal: Vector3, speed: number)
	AudioController.playSpec(S.rattle, at)
	if CameraController.reduceMotion then
		return
	end
	local along = Vector3.yAxis:Cross(normal)
	along = if along.Magnitude > 1e-3 then along.Unit else Vector3.xAxis
	for _ = 1, PassReact.glints(T, QualityController.name, speed) do
		local spot = at + along * ((math.random() - 0.5) * 22) + Vector3.new(0, (math.random() - 0.4) * 22, 0)
		FxLib.emit("glitter", GLASS, spot + normal * 0.4, 1, normal)
	end
end

local rattleAt, alarmAt, beatAt = -math.huge, -math.huge, 0
local function around(pos: Vector3, v: Vector3, now: number)
	local speed = v.Magnitude
	if speed < math.min(T.rattle.speed, T.alarm.speed) then
		return
	end
	local flat = Vector3.new(v.X, 0, v.Z)
	if flat.Magnitude > 20 and now - rattleAt >= T.rattle.gap then
		local side = flat.Unit:Cross(Vector3.yAxis)
		for _, s in { side, -side } do
			local hit = Workspace:Raycast(pos, s * T.rattle.side, params)
			if
				hit
				and math.abs(hit.Normal.Y) < 0.3
				and hit.Instance:IsA("BasePart")
				and hit.Instance.Size.Y > 14 -- a building's wall, not a lamp or a kiosk
				and PassReact.rattles(T, speed, hit.Distance, now - rattleAt)
			then
				rattleAt = now
				shakeWall(hit.Position, hit.Normal, speed)
				break
			end
		end
	end
	if now - alarmAt >= T.alarm.gap then
		local car, d = CityLife.nearCar(pos, T.alarm.radius)
		if
			car
			and PassReact.alarms(
				T,
				QualityController.name,
				speed,
				d,
				CityLife.alarms(),
				now - alarmAt,
				math.random()
			)
		then
			alarmAt = now
			CityLife.alarm(car, T.alarm.time, T.alarm.beeps)
		elseif car then
			alarmAt = now - T.alarm.gap * 0.5 -- this one held its nerve: the next chance a little later
		end
	end
end

-- the big boom as the hero reaches full travel speed
local function boom()
	local root = rootOf(me)
	if not root then
		return
	end
	local v = MoveController.velocity
	local B = T.boom
	AudioController.play("sonicBoom", root.Position)
	SpeedFx.boom(root.Position, v, B.ring)
	CameraController.punch(B.punch)
	CameraController.shake(B.shake[1], B.shake[2])
	params.FilterDescendantsInstances = { root.Parent :: Instance }
	filterFor = root.Parent
	local walls = 0
	for i = 0, 5 do
		local a = i / 6 * 2 * math.pi
		local hit =
			Workspace:Raycast(root.Position, Vector3.new(math.cos(a), 0, math.sin(a)) * B.walls, params)
		if hit and walls < 3 and hit.Instance:IsA("BasePart") and hit.Instance.Size.Y > 14 then
			walls += 1
			shakeWall(hit.Position, hit.Normal, T.full)
		end
	end
	local car = CityLife.nearCar(root.Position, B.cars)
	if car and CityLife.alarms() < T.alarm.max then
		CityLife.alarm(car, T.alarm.time, T.alarm.beeps)
	end
end

local function step(_dt: number)
	local now = os.clock()
	local root = rootOf(me)
	if root and root.Parent ~= filterFor then
		filterFor = root.Parent
		params.FilterDescendantsInstances = { root.Parent :: Instance }
	end
	if now - beatAt < T.every then
		return
	end
	beatAt = now
	if root then
		local v = MoveController.velocity
		kickUp(root.Position, v)
		around(root.Position, v, now)
	end
	-- the nearest other heroes going fast
	local cam = Workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local left = T.others[QualityController.name] or T.others.medium
	for _, p in Players:GetPlayers() do
		if left <= 0 then
			break
		end
		if p ~= me then
			local r = rootOf(p)
			local v = r and r.AssemblyLinearVelocity
			if
				r
				and v
				and v.Magnitude >= T.from
				and (r.Position - eye).Magnitude <= T.range
				and PhaseClient.seesPlayer(p)
			then
				left -= 1
				kickUp(r.Position, v)
			end
		end
	end
end

function TravelFx.init()
	TravelSpeed.Topped:Connect(boom)
	RunService.Heartbeat:Connect(FrameProf.wrap("TravelFx", step))
end

return TravelFx
