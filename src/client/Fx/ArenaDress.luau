--!strict
-- ArenaDress (2026-11-23, Lane B, EL 888 "boss arena dressing"): while a world boss is live and the camera is near
-- its arena, the city answers the fight: police barricades with flashing red and blue lamps ring the arena's edge
-- and searchlight beams sweep the sky from it (strong at night, faint by day). Device-only parts (no collision, no
-- queries), built once per fight at the boss's first spot and cleared when it ends; never on water; counts by
-- preset (Config.Cinema.arena; Low: barricades only). The boss models and their motion are the missions lane's.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local WorldClient = require(script.Parent.Parent.Controllers.WorldClient)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local ArenaDress = {}

local A = Config.Cinema.arena

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

type Light = { att: Attachment, base: Vector3, phase: number }
type Lamp = { part: BasePart, light: PointLight, red: boolean, phase: number }

local folder: Folder? = nil
local fightKey: string? = nil
local center: Vector3? = nil

local lights: { Light } = {}
local lamps: { Lamp } = {}
local beams: { Beam } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = false

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- The ground under (x, z), or nil on water or nothing
local function ground(x: number, z: number): Vector3?
	local hit = Workspace:Raycast(Vector3.new(x, 600, z), Vector3.new(0, -1200, 0), rayParams)
	if not hit or hit.Material == Enum.Material.Water then
		return nil
	end
	return hit.Position
end

local function clear()
	if folder then
		folder:Destroy()
	end
	folder, fightKey, center = nil, nil, nil
	table.clear(lights)
	table.clear(lamps)
	table.clear(beams)
end

local function build(at: Vector3, r: number, preset: string)
	clear()
	local f = Instance.new("Folder")
	f.Name = "ArenaDress"
	f.Parent = Workspace
	folder = f
	center = at
	rayParams.FilterDescendantsInstances = { f }
	local C = A.colors
	local n = A.barricades[preset] or A.barricades.medium
	local nLamps = A.lamps[preset] or 0
	local ring = r * A.ring
	for i = 1, n do
		local a = (i - 1) / n * math.pi * 2
		local g = ground(at.X + math.cos(a) * ring, at.Z + math.sin(a) * ring)
		if g then
			-- a sawhorse barricade facing the fight: two legs, the striped board
			local cf = CFrame.lookAt(g, Vector3.new(at.X, g.Y, at.Z))
			part({
				Size = Vector3.new(7, 0.9, 0.4),
				CFrame = cf * CFrame.new(0, 2.6, 0),
				Color = rgb(C.barricade),
			}, f)
			part({
				Size = Vector3.new(7, 0.3, 0.42),
				CFrame = cf * CFrame.new(0, 2.6, 0),
				Color = rgb(C.stripe),
			}, f)
			for _, x in { -2.8, 2.8 } do
				part({
					Size = Vector3.new(0.3, 3, 0.3),
					CFrame = cf * CFrame.new(x, 1.5, 0),
					Color = Color3.fromRGB(60, 60, 64),
				}, f)
			end
			if (i - 1) % math.max(1, math.floor(n / math.max(nLamps, 1))) == 0 and #lamps < nLamps then
				local red = #lamps % 2 == 0
				local bulb = part({
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(0.7, 0.7, 0.7),
					CFrame = cf * CFrame.new(0, 3.4, 0),
					Material = Enum.Material.Neon,
					Color = rgb(if red then C.red else C.blue),
				}, f)
				local light = Instance.new("PointLight")
				light.Range = 18
				light.Brightness = 0
				light.Color = bulb.Color
				light.Shadows = false
				light.Parent = bulb
				table.insert(lamps, { part = bulb, light = light, red = red, phase = i * 0.37 })
			end
		end
	end
	local nLights = A.lights[preset] or 0
	for i = 1, nLights do
		local a = (i - 0.5) / nLights * math.pi * 2
		local g = ground(at.X + math.cos(a) * ring * 1.08, at.Z + math.sin(a) * ring * 1.08)
		if g then
			local base = part({
				Size = Vector3.new(2.4, 1.6, 2.4),
				CFrame = CFrame.new(g + Vector3.new(0, 0.8, 0)),
				Color = Color3.fromRGB(70, 72, 78),
			}, f)
			local a0 = Instance.new("Attachment")
			a0.Position = Vector3.new(0, 1, 0)
			a0.Parent = base
			local a1 = Instance.new("Attachment")
			a1.Parent = base
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = a0, a1
			beam.Width0, beam.Width1 = A.beam.width[1], A.beam.width[2]
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.FaceCamera = true
			beam.Segments = 2
			beam.Color = ColorSequence.new(rgb(C.beam))
			beam.Parent = base
			table.insert(beams, beam)
			table.insert(lights, { att = a1, base = g, phase = i * 1.7 })
		end
	end
end

local function nightShare(): number
	local h = Lighting.ClockTime
	if h >= 19 or h <= 5 then
		return 1
	elseif h >= 17.6 then
		return (h - 17.6) / 1.4
	elseif h <= 6.4 then
		return (6.4 - h) / 1.4
	end
	return 0
end

local function step()
	local b = WorldClient.boss
	local def = b and b.id and Config.Boss.bosses[b.id]
	local live = def and (b.state == 1 or b.state == 2 or b.state == 3) and b.x ~= nil
	if not live then
		if folder then
			clear()
		end
		return
	end
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local r = def.arenaRadius or 200
	local key = tostring(b.id)
	if fightKey ~= key then
		local g = ground(b.x, b.z)
		if not g then
			return
		end
		build(g, r, QualityController.name)
		fightKey = key
	end
	local c = center :: Vector3
	local near = (Vector3.new(cam.CFrame.Position.X, c.Y, cam.CFrame.Position.Z) - c).Magnitude <= r * A.near
	if folder then
		(folder :: Folder).Parent = if near then Workspace else nil
	end
	if not near then
		return
	end
	local now = os.clock()
	local night = nightShare()
	local tr = A.beam.day + (A.beam.night - A.beam.day) * night
	local seq = NumberSequence.new({
		NumberSequenceKeypoint.new(0, tr),
		NumberSequenceKeypoint.new(1, 1),
	})
	for _, beam in beams do
		beam.Transparency = seq
	end
	for _, l in lights do
		local a = now * A.beam.speed * math.pi * 2 + l.phase
		local out = Vector3.new(math.cos(a), 0, math.sin(a)) * A.beam.lean
		l.att.WorldPosition = l.base + out + Vector3.new(0, A.beam.height, 0)
	end
	for _, l in lamps do
		local on = math.sin((now * A.blink + l.phase + (if l.red then 0 else 0.5)) * math.pi * 2) > 0
		l.light.Brightness = if on then 3 else 0
		l.part.Transparency = if on then 0 else 0.6
	end
end

function ArenaDress.init()
	RunService.Heartbeat:Connect(step)
end

return ArenaDress
