-- FlatFace: every character's face drawn flat on the front of its head (nate's playtest, 2026-11-21: "like every
-- model not even just mines has the regular roblox face but you can see on like the top corner of their head model
-- the actual face they are supposed to have. mainly just their smile"). Roblox's own blocky body's head is a mesh:
-- a Decal on it follows the mesh's UV map, which puts the face image in a corner of the head, and the head's own
-- texture shows Roblox's default face. So each head gets a thin clear "FaceCard" part welded flat on its front,
-- and the face shows as a Decal on that box face (a box maps a decal across its whole face, so it is centred,
-- and it draws in ViewportFrames too, unlike a SurfaceGui). The head's own "face" decal stays the one every
-- script writes (LookKit's pick, NpcRig's catalog faces, the renderers' face swaps): the card copies its Texture,
-- Transparency and Color3 as they change, and the decal itself is turned to the head's underside, out of sight.
-- The head's own texture (a SurfaceAppearance or TextureID with the default face) is taken off.
-- Instances (server and client); apply is safe to call again (a copied head, a rebuilt look).

local FlatFace = {}

local bound: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local DEPTH = 0.02

-- the side the face was meant for (Front, or Back on a shell head turned by its import, Shared.MeshFix)
local function sideOf(decal: Decal): Enum.NormalId
	local s = decal:GetAttribute("FaceSide")
	if s == "Back" then
		return Enum.NormalId.Back
	elseif s == "Front" then
		return Enum.NormalId.Front
	end
	local side = if decal.Face == Enum.NormalId.Back then Enum.NormalId.Back else Enum.NormalId.Front
	decal:SetAttribute("FaceSide", if side == Enum.NormalId.Back then "Back" else "Front")
	return side
end

local function place(head: BasePart, card: BasePart, side: Enum.NormalId)
	local s = head.Size
	card.Size = Vector3.new(s.X * 0.98, s.Y * 0.98, DEPTH)
	local z = s.Z / 2 + DEPTH / 2 + 0.005
	local weld = card:FindFirstChild("FaceWeld") :: WeldConstraint?
	if weld then
		weld.Enabled = false
	end
	card.CFrame = head.CFrame * CFrame.new(0, 0, if side == Enum.NormalId.Back then z else -z)
	if weld then
		weld.Enabled = true
	end
end

-- Draw head's "face" decal flat on its front; returns the card (nil if the head has no face decal)
function FlatFace.apply(head: Instance?): BasePart?
	if not (head and head:IsA("BasePart")) then
		return nil
	end
	local decal = head:FindFirstChild("face")
	if not (decal and decal:IsA("Decal")) then
		return nil
	end
	local side = sideOf(decal)
	for _, c in head:GetChildren() do
		if c:IsA("SurfaceAppearance") then
			c:Destroy() -- the head's own baked look (Roblox's default face); BodyColors colours it
		end
	end
	if head:IsA("MeshPart") and head.TextureID ~= "" then
		head.TextureID = ""
	end
	local card = head:FindFirstChild("FaceCard")
	if not (card and card:IsA("BasePart")) then
		if card then
			card:Destroy()
		end
		local p = Instance.new("Part")
		p.Name = "FaceCard"
		p.Transparency = 1
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		p.Anchored = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		local img = Instance.new("Decal")
		img.Name = "FaceImage"
		img.Face = side
		img.Parent = p
		place(head, p, side)
		local w = Instance.new("WeldConstraint")
		w.Name = "FaceWeld"
		w.Part0 = head
		w.Part1 = p
		w.Parent = p
		p.Parent = head
		card = p
	end
	local cardPart = card :: BasePart
	local img = cardPart:FindFirstChild("FaceImage") :: Decal?
	if not img then
		local d = Instance.new("Decal")
		d.Name = "FaceImage"
		d.Parent = cardPart
		img = d
	end
	local out = img :: Decal
	out.Face = side
	local function copy()
		out.Texture = decal.Texture
		out.Transparency = decal.Transparency
		out.Color3 = decal.Color3
	end
	copy()
	decal.Face = Enum.NormalId.Bottom -- the mesh-mapped copy goes under the chin, out of sight
	if not bound[decal] then
		bound[decal] = true
		pcall(function()
			for _, prop in { "Texture", "Transparency", "Color3" } do
				decal:GetPropertyChangedSignal(prop):Connect(copy)
			end
			head:GetPropertyChangedSignal("Size"):Connect(function()
				if cardPart.Parent == head then
					place(head, cardPart, side)
				end
			end)
		end)
	end
	return cardPart
end

return FlatFace
