-- VehicleService: the 40 cars, trucks and trams in the hub (spec: Destruction "Cars and trams"; Clash
-- moments > Vehicle flip "Any heavy hit on a car or tram: scripted flip arc of 1 s, resets after 30 s; 6
-- vehicles per district").
-- The server builds the vehicles (anchored, a few parts each), and on a heavy hit sets the landed pose at
-- once and tells clients (VehicleFlip), who play the 1 s arc locally from the same VehiclePose.flip. After
-- 30 s it puts the vehicle back (VehicleReset), once no hero stands in its home spot (Vehicles.occupied), so
-- a car never comes back on top of someone. The parts are boxes and wheel cylinders (Shared.VehicleKit.parts);
-- once nate imports art/blender/vehicles.py's meshes as ReplicatedStorage.Art.Vehicles, each vehicle wears its
-- look (VehicleKit.look: Downtown's hatch, sedan and taxi, Old Town's bubble car, the tram, the Docks truck) in
-- its own paint, and its parts stay, hidden, for the collision, flips, throws and queries exactly as before (the
-- meshes take the same Offset, so every pose moves them too). PLACEHOLDER ART until the import (Tasks.md).
-- gap-vehicles (2026-11-19): each road wheel is its own mesh (Config.VehicleArt `wheel`), posed by the same Offset, so
-- a flip, throw or reset keeps the wheels on their axles; a flipped or held vehicle is marked Wrecked (its wheels
-- stay still) until it is back home, where it settles on its springs (Fx.VehicleRig).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Vehicles = require(Shared:WaitForChild("Vehicles"))
local VehiclePose = require(Shared:WaitForChild("VehiclePose"))
local VehicleKit = require(Shared:WaitForChild("VehicleKit"))

local HeroService = require(script.Parent.HeroService)
local SetPieceMeshes = require(script.Parent.SetPieceMeshes)

local VehicleService = {}

local V = Config.Destruction.vehicles
local list: { any } = {}
local models: { [number]: Model } = {}
local homes: { [number]: CFrame } = {}
local flipped: { [number]: number } = {} -- id -> reset time
VehicleService.list = list

local function color(key: string): Color3
	local c = Config.City.palette[key] or { 200, 200, 200 }
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function part(model: Model, size: Vector3, offset: CFrame, col: Color3, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanTouch = false
	p.Size = size
	p.Color = col
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p:SetAttribute("Offset", offset)
	p.Parent = model
	return p
end

-- One vehicle model; parts keep their offset from the model's root so a pose moves them all
local function build(v: any): Model
	local m = Instance.new("Model")
	m.Name = string.format("Vehicle_%d_%s", v.id, v.kind)
	m:SetAttribute("VehicleId", v.id)
	local tones = { body = color(v.color), glass = color("glass"), dark = Color3.fromRGB(30, 32, 38) }
	local place = VehicleKit.place(Config, v)
	local dressed = SetPieceMeshes.ready(place.look)
	for i, b in VehicleKit.parts(v) do
		local p = part(
			m,
			Vector3.new(b.size[1], b.size[2], b.size[3]),
			CFrame.new(b.at[1], b.at[2], b.at[3]),
			tones[b.tone] or tones.dark,
			if b.wheel then Enum.PartType.Cylinder else nil
		)
		if i == 1 then
			p.Name = "Body"
			m.PrimaryPart = p
		end
		if dressed then
			SetPieceMeshes.hide(p)
		end
	end
	if dressed then
		for _, mesh in SetPieceMeshes.add(m, place, CFrame.new()) do
			mesh:SetAttribute("Offset", mesh.CFrame)
		end
	end
	return m
end

local home = VehiclePose.home

function VehicleService.pose(m: Model, root: CFrame)
	VehiclePose.apply(m, root)
end

function VehicleService.flipRoot(v: any, t: number, dx: number, dz: number): CFrame
	return VehiclePose.flip(Config.Destruction, v, t, dx, dz)
end

local function flippedIn(district: string): number
	local n = 0
	for id in flipped do
		if list[id].district == district then
			n += 1
		end
	end
	return n
end

-- A heavy hit at center: vehicles within radius flip away from it. how "dent" (2026-12-25, a new hero's blow:
-- Shared.GrowthRules.car): the nearest one only rocks on its wheels and dents (devices draw it)
local rockedAt: { [number]: number } = {}
function VehicleService.hit(center: Vector3, radius: number, how: string?): number
	local now = os.clock()
	local n = 0
	for _, v in list do
		if not flipped[v.id] then
			local d = Vector3.new(v.x - center.X, 0, v.z - center.Z)
			if d.Magnitude <= radius + v.sz / 2 and math.abs(center.Y - v.y) < radius + 10 then
				if flippedIn(v.district) < V.perDistrict then
					local dir = if d.Magnitude > 0.1 then d.Unit else Vector3.new(1, 0, 0)
					if how == "dent" then
						if now - (rockedAt[v.id] or -math.huge) > 0.6 then
							rockedAt[v.id] = now
							Net.fireAll("VehicleRock", v.id, dir.X, dir.Z, 0)
							n += 1
						end
						continue
					end
					flipped[v.id] = now + V.resetAfter
					models[v.id]:SetAttribute("Wrecked", true) -- gap-vehicles: its wheels stay still (Fx.VehicleRig)
					VehicleService.pose(models[v.id], VehicleService.flipRoot(v, 1, dir.X, dir.Z))
					Net.fireAll("VehicleFlip", v.id, dir.X, dir.Z)
					n += 1
				end
			end
		end
	end
	return n
end

-- The cars round a hero's landing jump off the street and drop back (Config.Brawl.entrance): `lift` studs at the middle
function VehicleService.bounce(center: Vector3, radius: number, lift: number)
	for _, v in list do
		if not flipped[v.id] then
			local d = Vector3.new(v.x - center.X, 0, v.z - center.Z)
			if d.Magnitude <= radius and math.abs(center.Y - v.y) < 12 then
				local dir = if d.Magnitude > 0.1 then d.Unit else Vector3.new(1, 0, 0)
				Net.fireAll("VehicleRock", v.id, dir.X, dir.Z, lift * (1 - 0.6 * d.Magnitude / radius))
			end
		end
	end
end

-- H3 pick up and throw (ThrowService): a hero lifts a car or truck. free() says it stands at home and
-- nobody holds it; take() marks it held (no flips, no reset) and returns its model; drop() poses it where it
-- landed and the usual reset brings it home `resetAfter` seconds later (VehicleReset).
function VehicleService.free(id: number): boolean
	return list[id] ~= nil and not flipped[id]
end

function VehicleService.take(id: number): Model?
	if not VehicleService.free(id) then
		return nil
	end
	flipped[id] = math.huge
	models[id]:SetAttribute("Wrecked", true)
	return models[id]
end

function VehicleService.drop(id: number, root: CFrame)
	if not list[id] then
		return
	end
	VehicleService.pose(models[id], root)
	flipped[id] = os.clock() + V.resetAfter
end

function VehicleService.model(id: number): Model?
	return models[id]
end

function VehicleService.resetAll()
	for id in flipped do
		flipped[id] = 0
	end
end

function VehicleService.init()
	for _, v in Vehicles.place(Config) do
		list[v.id] = v
	end
	local folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	for id, v in list do
		local m = build(v)
		homes[id] = home(v)
		VehicleService.pose(m, homes[id])
		models[id] = m
		m.Parent = folder
	end
	folder.Parent = Workspace:FindFirstChild("City") or Workspace
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			local spots: { Vector3 } = {}
			for _, hero in HeroService.all() do
				local pos = HeroService.position(hero)
				if pos then
					table.insert(spots, pos)
				end
			end
			for id, at in flipped do
				local v = list[id]
				local blocked = false
				if now >= at then
					for _, pos in spots do
						if math.abs(pos.Y - v.y) < v.sy + 6 and Vehicles.occupied(v, pos.X, pos.Z) then
							blocked = true
							break
						end
					end
				end
				if blocked then
					flipped[id] = now + 2 -- someone stands where it parks: try again in a moment
				elseif now >= at then
					flipped[id] = nil
					models[id]:SetAttribute("Wrecked", nil)
					VehicleService.pose(models[id], homes[id])
					Net.fireAll("VehicleReset", id)
				end
			end
		end
	end)
end

return VehicleService
