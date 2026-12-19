-- CraneLiftService (gaps132, nate: "make it easier to get up crane towers. like this is difficult for everyone
-- except flight to get up"): a lift at the foot of each Docks gantry crane and of Crane Tower (Shared.CraneLifts).
-- Its prompt ("Ride up", B / X / a tap, shown as the comic prompt card) puts the hero on top, the way the Hall's
-- lift does (SafehouseService.place, so the move checks expect it). Nothing to climb, any mobility pick.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CraneLifts = require(Shared:WaitForChild("CraneLifts"))
local MapSites = require(Shared:WaitForChild("MapSites"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local CityBuilder = require(script.Parent.CityBuilder)
local HeroService = require(script.Parent.HeroService)
local SafehouseService = require(script.Parent.SafehouseService)

local CraneLiftService = {}

local RANGE = 10 -- studs from the foot's pad

local function pad(lift: CraneLifts.Lift, parent: Instance)
	local f = lift.foot
	local p = Instance.new("Part")
	p.Name = "CraneLift"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = Vector3.new(5, 0.3, 5)
	p.CFrame = CFrame.new(f[1], f[2] + 0.2, f[3])
	p.Color = Color3.fromRGB(255, 196, 40)
	p.Material = Enum.Material.Neon
	p.Parent = parent
	local pr = Instance.new("ProximityPrompt")
	pr.RequiresLineOfSight = false
	pr.MaxActivationDistance = RANGE
	pr.KeyboardKeyCode = Enum.KeyCode.B -- E is Skill 2 (as every terminal)
	pr.GamepadKeyCode = Enum.KeyCode.ButtonX
	pr.ActionText = "Ride up"
	pr.ObjectText = lift.name
	pr.HoldDuration = 0
	pr.Parent = p
	pr.Triggered:Connect(function(player: Player)
		local hero = HeroService.get(player)
		local pos = hero and hero.alive and HeroService.position(hero)
		if not pos or (pos - p.Position).Magnitude > RANGE + 6 then
			return
		end
		local t = lift.top
		local at = Vector3.new(t[1], t[2] + 3.5, t[3])
		local look = Vector3.new(f[1], at.Y, f[3])
		if (look - at).Magnitude < 1 then
			look = at + Vector3.new(0, 0, -1)
		end
		SafehouseService.place(hero :: any, CFrame.lookAt(at, look))
	end)
end

function CraneLiftService.init()
	local world = CityBuilder.world
	if not world then
		return
	end
	local towerTop = nil
	local ok, l = pcall(MapSites.layout, Config, world, "tower")
	if ok and l and l.points and l.points.top then
		towerTop = l.points.top
	end
	local folder = Instance.new("Folder")
	folder.Name = "CraneLifts"
	for _, lift in
		CraneLifts.list(Config, world, towerTop, function(x, z)
			return WorldMap.heightAt(world, x, z)
		end)
	do
		pad(lift, folder)
	end
	folder.Parent = workspace
end

return CraneLiftService
