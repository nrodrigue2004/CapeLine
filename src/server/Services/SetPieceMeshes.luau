--!strict
-- SetPieceMeshes: the side quests' set pieces drawn with art/blender/setpieces.py's meshes once nate imports them
-- as ReplicatedStorage.Art.SetPieces (Tasks.md "Set piece meshes"), and the escorts and the hub's vehicles with
-- art/blender/vehicles.py's, imported as ReplicatedStorage.Art.Vehicles (Tasks.md "Vehicle meshes").
-- Shared.SetPieceKit says which placements are drawn (every mesh of the look found) and Config.SetPieceArt or
-- Config.VehicleArt how each mesh sits; this module finds and clones them. Used by SideQuestService (the gala, the
-- racers' meet, the escort trucks), VehicleService (the hub's 40 cars, trams and trucks) and MissionService (the
-- toy shop, sea cave, fight pit and Velmara pockets). The meshes never collide, take queries or touches: the boxes
-- they stand in for stay (hidden) and do all of that exactly as before. Nothing imported: nothing is drawn and
-- every box shows as today (PLACEHOLDER ART until the import).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local SetPieceKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SetPieceKit"))
local MeshFix = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MeshFix"))
local SignKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SignKit"))
local VehicleKit = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleKit"))

local SetPieceMeshes = {}

local found: { [string]: MeshPart } = {}

-- The imported models (Art.SetPieces, Art.Vehicles, Art.Hideout), looked up each time until there, so a later import counts
local ROOTS = { "SetPieces", "Vehicles", "Hideout", "RailYard" } -- (Hideout: the stairwell head and mission 2's wall kit;
-- RailYard: the prologue's rail yard, art/blender/railyard.py)
local function roots(): { Instance }
	local out = {}
	local art = ReplicatedStorage:FindFirstChild("Art")
	for _, name in ROOTS do
		local r = art and art:FindFirstChild(name)
		if r then
			table.insert(out, r)
		end
	end
	return out
end

-- The source MeshPart named `name`, or nil
local function source(name: string): MeshPart?
	local hit = found[name]
	if hit and hit.Parent then
		return hit
	end
	for _, r in roots() do
		local src = r:FindFirstChild(name, true)
		if src and src:IsA("MeshPart") then
			found[name] = src
			return src
		end
	end
	return nil
end

function SetPieceMeshes.has(name: string): boolean
	return source(name) ~= nil
end

-- The placements of a set or pocket drawn as meshes (index -> true; empty before the import)
function SetPieceMeshes.drawn(places: { SetPieceKit.Place }?): { [number]: boolean }
	return SetPieceKit.drawn(Config, places, SetPieceMeshes.has)
end

-- Is every mesh of this look imported?
function SetPieceMeshes.ready(look: string): boolean
	return SetPieceKit.ready(Config, look, SetPieceMeshes.has)
end

-- A box a drawn look stands in for: unseen, but it still collides, takes queries and stays in its piece
function SetPieceMeshes.hide(p: BasePart)
	p.Transparency = 1
	p.CastShadow = false
	for _, gui in p:GetChildren() do
		if gui:IsA("SurfaceGui") then
			gui.Enabled = false
		end
	end
end

-- One placement's meshes under parent, with the placement's foot at cf (turned already); returns them
function SetPieceMeshes.add(parent: Instance, place: SetPieceKit.Place, cf: CFrame): { MeshPart }
	local out = {}
	for _, m in SetPieceKit.meshes(Config, place) do
		local src = source(m.name)
		if src then
			local p = MeshFix.clone(src)
			-- a textured mesh keeps its SurfaceAppearance (the baked colour, normal, roughness and metal maps; the
			-- colour map's alpha shows the part colour below, so a tint still paints it); anything else goes
			for _, c in p:GetChildren() do
				if m.maps and c:IsA("SurfaceAppearance") then
					c.AlphaMode = Enum.AlphaMode.Overlay
				else
					c:Destroy()
				end
			end
			p.Name = m.name
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.Size = Vector3.new(m.size[1], m.size[2], m.size[3])
			p.CFrame = cf * CFrame.new(m.offset[1], m.offset[2], m.offset[3]) * MeshFix.of(p) -- the import's turn
			p.Color = Color3.fromRGB(m.color[1], m.color[2], m.color[3])
			local ok, mat = pcall(function()
				return (Enum.Material :: any)[m.mat]
			end)
			p.Material = if ok and mat then mat else Enum.Material.SmoothPlastic
			p.Transparency = m.alpha
			p.CastShadow = m.mat ~= "Neon" and m.alpha == 0
			local w = m.wheel
			if w then
				-- a road wheel: the devices spin it by its radius and steer the front pair (Fx.VehicleRig)
				p:SetAttribute("WheelR", w.r)
				p:SetAttribute("Steer", w.steer)
				p:SetAttribute("Axle", w.axle)
			end
			p.Parent = parent
			table.insert(out, p)
		end
	end
	-- a vehicle look's side lettering (Shared.VehicleKit.LETTERS): a see-through panel as wide as the body, the
	-- words on its left and right faces; it rides with the meshes (returned with them, so a rig moves it too)
	local L = VehicleKit.LETTERS[place.look]
	if L and #out > 0 then
		local panel = Instance.new("Part")
		panel.Name = "Lettering"
		panel.Size = Vector3.new(L.x * 2, L.h, L.len)
		panel.CFrame = cf * CFrame.new(0, L.y, L.z)
		panel.Transparency = 1
		panel.Anchored = true
		panel.CanCollide = false
		panel.CanQuery = false
		panel.CanTouch = false
		panel.CastShadow = false
		panel.Massless = true
		SignKit.letter(panel, L.text, Color3.fromRGB(L.ink[1], L.ink[2], L.ink[3]), {
			faces = { Enum.NormalId.Left, Enum.NormalId.Right },
			stroke = 3,
			strokeColor = Color3.fromRGB(L.stroke[1], L.stroke[2], L.stroke[3]),
		})
		panel.Parent = parent
		table.insert(out, panel :: any)
	end
	return out
end

-- gap-vehicles (2026-11-19): a vehicle that drives (an escort, the towed car). Each of its meshes keeps where it
-- sits on the model's root (the Offset attribute, as VehicleService's hub vehicles do) and the model is tagged
-- DriveRig, so every device near it rolls its wheels, steers the front pair and sways the body as the server
-- moves it (Fx.VehicleRig). Call it with the model at its origin pose, right after add().
function SetPieceMeshes.rig(model: Model, meshes: { MeshPart })
	local root = model.PrimaryPart
	local base = if root then root.CFrame else model:GetPivot()
	if root then
		root:SetAttribute("Offset", CFrame.new())
	end
	for _, p in meshes do
		p:SetAttribute("Offset", base:ToObjectSpace(p.CFrame))
	end
	CollectionService:AddTag(model, "DriveRig")
	-- car surfing (EL 879, 2026-11-23): a Swing hero may ride its roof (RideService, Controllers.RideClient)
	CollectionService:AddTag(model, Config.Move.feel.surf.tag)
end

-- The turn of a placement about up
function SetPieceMeshes.yaw(place: SetPieceKit.Place): CFrame
	return CFrame.Angles(0, math.rad(place.ry or 0), 0)
end

return SetPieceMeshes
