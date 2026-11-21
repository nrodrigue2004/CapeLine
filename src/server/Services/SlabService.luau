-- SlabService: real holes in the city's part ground (2026-11-21, nate: "I want ACTUAL terrain damage not just
-- decals"; Shared.SlabRules, Config.Destruction.ground.slab). CraterService opens one for every crater on part ground
-- outside a private run (a road, a sidewalk, a plaza, a field, the sand, the hub's grass):
-- * open: every ground part under the hole's square (under Workspace.City; a fragment counts as its part) is lifted
--   out whole (Parent nil, kept here) and stands in as clones cut round the square (SlabRules.minus; a part already cut
--   splits only the pieces the square touches). Road marks (they never query, so an index of them is kept) and small
--   street props or crops over it are lifted out whole. Anything else in the way (a wall, a building, a landmark)
--   refuses the hole. Then the pit (SlabRules.pit) goes in Workspace.GroundBreaks: dirt wedges, a rock floor, rubble
--   and broken slabs in the ground's own look tilted up round the rim, all anchored and solid, so a hero stands in it.
--   Everything is on the server, so every device sees the same hole.
-- * reshape: the pit again at a new depth (dug deeper, or filling back while it heals).
-- * close: the pit goes, the square is patched (SlabRules.patch) and once a part's last hole closes its pieces go and
--   the part itself comes back where it was; the lifted marks and props come back too. Exact: the same instances.
-- * Caps: SlabRules.refuse in CraterService (holes alive, per cell, never overlapping), perPart holes in one part, a
--   part with more than compactAt pieces is cut again from scratch, and at most S.parts hole parts on the server.
-- PLACEHOLDER ART: the pit's walls, floor and rubble are plain parts (Ground, Slate) in the soil and rock palette.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local SlabRules = require(Shared:WaitForChild("SlabRules"))

local SlabService = {}

local G = Config.Destruction.ground
local S = G.slab
local GY = Config.City.ground.y
local MARK_CELL = 32

-- the ground kinds a hole cuts (CityBuilder names each part by its kind)
local CUT =
	{ ground = true, sand = true, road = true, sidewalk = true, plaza = true, field = true, mark = true }
-- small things over a hole that are lifted out with it
local LIFT = { prop = true, crop = true, glow = true, mark = true }

type Frag = { rect: SlabRules.Rect, part: BasePart }
type Cut = {
	parent: Instance?,
	info: SlabRules.Slab,
	full: SlabRules.Rect,
	holes: { [number]: SlabRules.Rect },
	frags: { Frag },
}
type Hole = {
	origs: { BasePart },
	stash: { { part: Instance, parent: Instance } },
	pit: Model?,
	top: number,
	look: { color: Color3, material: Enum.Material, variant: string },
}

local cuts: { [BasePart]: Cut } = {}
local fragOf: { [BasePart]: BasePart } = {}
local holes: { [number]: Hole } = {}
SlabService.parts = 0 -- hole parts alive (cut pieces and pits; PerfMonitor)
SlabService.opened = 0 -- holes opened since boot
local folder: Folder? = nil

local function city(): Instance?
	return Workspace:FindFirstChild("City")
end

local function pitFolder(): Folder
	if not folder or not folder.Parent then
		local f = Instance.new("Folder")
		f.Name = "GroundBreaks"
		f.Parent = Workspace
		folder = f
	end
	return folder :: Folder
end

local function infoOf(p: BasePart): SlabRules.Slab
	local cf = p.CFrame
	local _, ry = cf:ToOrientation()
	return { cx = cf.X, cy = cf.Y, cz = cf.Z, sx = p.Size.X, sy = p.Size.Y, sz = p.Size.Z, ry = math.deg(ry) }
end

local function inBuilding(p: Instance): boolean
	local m = p.Parent
	while m and m ~= Workspace do
		if m:GetAttribute("BuildingId") ~= nil then
			return true
		end
		m = m.Parent
	end
	return false
end

-- Is p a ground part a hole may cut (a fragment counts as its own part)?
local function groundPart(p: Instance): boolean
	if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block or not CUT[p.Name] then
		return false
	end
	local root = city()
	if not root or not p:IsDescendantOf(root) or p:GetAttribute("Hall") or p:GetAttribute("Tag") then
		return false
	end
	if inBuilding(p) then
		return false
	end
	return SlabRules.cuttable(S, GY, infoOf(p), p.CFrame.UpVector.Y)
end

-- May a hole open on the part a crater's ray hit? (CraterService: else the crater is drawn as before)
function SlabService.cuttable(p: Instance?): boolean
	if not S or not S.on or not p then
		return false
	end
	local orig = if p:IsA("BasePart") then fragOf[p] or p else p
	return groundPart(orig)
end

-- the road marks never answer a query (CanQuery off), so they are indexed by cell
local markGrid: { [number]: { BasePart } }? = nil
local function cellKey(i: number, j: number): number
	return (i + 4096) * 8192 + (j + 4096)
end
local function extents(p: BasePart): (number, number)
	local r = p.CFrame
	local ex = math.abs(r.RightVector.X) * p.Size.X / 2 + math.abs(r.LookVector.X) * p.Size.Z / 2
	local ez = math.abs(r.RightVector.Z) * p.Size.X / 2 + math.abs(r.LookVector.Z) * p.Size.Z / 2
	return ex, ez
end
local function indexMark(d: Instance)
	local grid = markGrid
	if not grid or not d:IsA("BasePart") or d.Name ~= "mark" or d:GetAttribute("GroundCut") then
		return
	end
	local ex, ez = extents(d)
	local i0, i1 = math.floor((d.Position.X - ex) / MARK_CELL), math.floor((d.Position.X + ex) / MARK_CELL)
	local j0, j1 = math.floor((d.Position.Z - ez) / MARK_CELL), math.floor((d.Position.Z + ez) / MARK_CELL)
	if (i1 - i0 + 1) * (j1 - j0 + 1) > 2000 then
		return
	end
	for i = i0, i1 do
		for j = j0, j1 do
			local k = cellKey(i, j)
			local list = grid[k]
			if not list then
				list = {}
				grid[k] = list
			end
			table.insert(list, d)
		end
	end
end
local function marksNear(x: number, z: number, h: number): { BasePart }
	local root = city()
	if not markGrid and root then
		markGrid = {}
		for _, d in root:GetDescendants() do
			indexMark(d)
		end
		root.DescendantAdded:Connect(indexMark)
	end
	local grid = markGrid
	local out, seen = {}, {}
	if not grid then
		return out
	end
	for i = math.floor((x - h) / MARK_CELL), math.floor((x + h) / MARK_CELL) do
		for j = math.floor((z - h) / MARK_CELL), math.floor((z + h) / MARK_CELL) do
			for _, p in grid[cellKey(i, j)] or {} do
				if not seen[p] and p.Parent then
					seen[p] = true
					local ex, ez = extents(p)
					if math.abs(p.Position.X - x) < ex + h and math.abs(p.Position.Z - z) < ez + h then
						table.insert(out, p)
					end
				end
			end
		end
	end
	return out
end

local function newFrag(st: Cut, orig: BasePart, q: SlabRules.Rect): Frag?
	local parent = st.parent
	if not parent or not parent:IsDescendantOf(game) then
		return nil
	end
	local f = orig:Clone()
	if not f then
		return nil
	end
	local x, z, sx, sz = SlabRules.worldBox(st.info, q)
	f.Size = Vector3.new(sx, orig.Size.Y, sz)
	f.CFrame = CFrame.new(x, st.info.cy, z) * orig.CFrame.Rotation
	f:SetAttribute("GroundCut", true)
	f.Parent = parent
	fragOf[f] = orig
	SlabService.parts += 1
	return { rect = q, part = f }
end

local function dropFrag(f: Frag)
	fragOf[f.part] = nil
	f.part:Destroy()
	SlabService.parts -= 1
end

local function holeList(st: Cut): { SlabRules.Rect }
	local list = {}
	for _, r in st.holes do
		table.insert(list, r)
	end
	return list
end

-- a part with too many pieces is cut again from scratch (its whole rectangle minus its live holes)
local function compact(st: Cut, orig: BasePart)
	if #st.frags <= S.compactAt then
		return
	end
	for _, f in st.frags do
		dropFrag(f)
	end
	st.frags = {}
	for _, q in SlabRules.cut(S, st.full, holeList(st)) do
		local f = newFrag(st, orig, q)
		if f then
			table.insert(st.frags, f)
		end
	end
end

local function cutPart(orig: BasePart, id: number, rect: SlabRules.Rect)
	local st = cuts[orig]
	if not st then
		local info = infoOf(orig)
		st = { parent = orig.Parent, info = info, full = SlabRules.full(info), holes = {}, frags = {} }
		cuts[orig] = st
		local s = st :: Cut
		s.holes[id] = rect
		for _, q in SlabRules.minus(S, s.full, rect) do
			local f = newFrag(s, orig, q)
			if f then
				table.insert(s.frags, f)
			end
		end
		orig.Parent = nil
		return
	end
	st.holes[id] = rect
	local keep = {}
	for _, f in st.frags do
		if SlabRules.overlaps(f.rect, rect) then
			for _, q in SlabRules.minus(S, f.rect, rect) do
				local nf = newFrag(st, orig, q)
				if nf then
					table.insert(keep, nf)
				end
			end
			dropFrag(f)
		else
			table.insert(keep, f)
		end
	end
	st.frags = keep
	compact(st, orig)
end

local function uncutPart(orig: BasePart, id: number)
	local st = cuts[orig]
	if not st then
		return
	end
	local rect = st.holes[id]
	st.holes[id] = nil
	if next(st.holes) == nil then
		for _, f in st.frags do
			dropFrag(f)
		end
		cuts[orig] = nil
		if st.parent and st.parent:IsDescendantOf(game) then
			orig.Parent = st.parent -- the part itself, exactly as it was
		end
		return
	end
	if rect then
		for _, q in SlabRules.patch(S, st.full, rect, holeList(st)) do
			local f = newFrag(st, orig, q)
			if f then
				table.insert(st.frags, f)
			end
		end
	end
	compact(st, orig)
end

local SOIL = Config.City.palette.soil or { 110, 84, 60 }
local ROCK = Config.City.palette.rock or { 120, 112, 104 }
local SOIL_C = Color3.fromRGB(SOIL[1], SOIL[2], SOIL[3])
local ROCK_C = Color3.fromRGB(ROCK[1], ROCK[2], ROCK[3]):Lerp(Color3.new(0, 0, 0), 0.35)

local function buildPit(c: any, hole: Hole, scale: number)
	if hole.pit then
		SlabService.parts -= #hole.pit:GetChildren()
		hole.pit:Destroy()
		hole.pit = nil
	end
	local depth = SlabRules.depth(S, G, c, scale)
	if depth < 0.15 then
		return
	end
	local m = Instance.new("Model")
	m.Name = "GroundHole_" .. c.id
	for _, pc in SlabRules.pit(S, G, c, hole.top, depth, scale) do
		local p: BasePart = if pc.kind == "wall" then Instance.new("WedgePart") else Instance.new("Part")
		p.Name = "pit" -- (CraterService treats it as ground: a hit in the hole digs it deeper)
		p.Anchored = true
		p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Size = Vector3.new(math.max(pc.sx, 0.05), math.max(pc.sy, 0.05), math.max(pc.sz, 0.05))
		p.CFrame = CFrame.new(pc.cx, pc.cy, pc.cz)
			* CFrame.Angles(0, pc.yaw, 0)
			* CFrame.Angles(pc.tilt, 0, pc.roll)
		if pc.kind == "wall" then
			p.Material = Enum.Material.Ground
			p.Color = SOIL_C
			p.CastShadow = false
		elseif pc.kind == "floor" then
			p.Material = Enum.Material.Slate
			p.Color = ROCK_C
			p.CastShadow = false
		elseif pc.kind == "rubble" then
			p.Material = Enum.Material.Slate
			p.Color = ROCK_C:Lerp(hole.look.color, 0.4)
			p.CanCollide = pc.sx >= 1.5
		else -- a broken slab of the ground's own look
			p.Material = hole.look.material
			p.MaterialVariant = hole.look.variant
			p.Color = hole.look.color
		end
		p.Parent = m
		SlabService.parts += 1
	end
	m.Parent = pitFolder()
	hole.pit = m
end

-- Open crater c's hole in the part ground its ray hit (hit). Returns false (nothing changed) when it can't: no ground
-- part there, something solid in the way, a part's holes or the server's hole parts at their cap.
function SlabService.open(c: any, hit: BasePart): boolean
	local root = city()
	if not root or holes[c.id] or SlabService.parts >= S.parts then
		return false
	end
	local h = SlabRules.half(S, c.r)
	local depth = SlabRules.depth(S, G, c, 1)
	local top = c.y
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { root }
	local box = CFrame.new(c.x, top - depth / 2 + 1, c.z)
	local found = Workspace:GetPartBoundsInBox(box, Vector3.new(h * 2, depth + 2, h * 2), params)
	for _, m in marksNear(c.x, c.z, h) do
		table.insert(found, m)
	end
	local cutList: { [BasePart]: SlabRules.Rect } = {}
	local lift: { BasePart } = {}
	local seen: { [BasePart]: boolean } = {}
	local n = 0
	for _, part in found do
		local orig = fragOf[part] or part
		if seen[orig] then
			continue
		end
		seen[orig] = true
		local wide = math.max(orig.Size.X, orig.Size.Z)
		local decal = orig:FindFirstChildWhichIsA("Decal") ~= nil
		local isMark = orig.Name == "mark" and not fragOf[part]
		local ground = groundPart(orig)
		local small = LIFT[orig.Name] ~= nil
			and wide <= S.propMax
			and not fragOf[part]
			and orig:GetAttribute("Look") == nil
			and orig:GetAttribute("Tag") == nil
			and not inBuilding(orig)
		if (isMark and (decal or wide <= h * 4)) or (small and not ground) then
			table.insert(lift, orig) -- a road mark or picture, a small prop or crop over the hole goes with it whole
		elseif ground then
			if decal then
				return false -- a picture on the ground can't be cut (it would stretch on every piece)
			end
			local rect = SlabRules.holeRect(infoOf(orig), c.x, c.z, h)
			if rect then
				local st = cuts[orig]
				local count = 0
				for _ in (st and st.holes or {}) :: { [number]: any } do
					count += 1
				end
				if count >= S.perPart then
					return false
				end
				cutList[orig] = rect
				n += 1
			end
		elseif part.CanCollide and part.Transparency < 1 then
			return false -- a wall, a building, a landmark: the hole stays out of its way
		end
	end
	if n == 0 then
		return false
	end
	local look = {
		color = hit.Color,
		material = hit.Material,
		variant = hit.MaterialVariant,
	}
	local hole: Hole = { origs = {}, stash = {}, pit = nil, top = top, look = look }
	for orig, rect in cutList do
		cutPart(orig, c.id, rect)
		table.insert(hole.origs, orig)
	end
	for _, p in lift do
		if p.Parent then
			table.insert(hole.stash, { part = p, parent = p.Parent :: Instance })
			p.Parent = nil
		end
	end
	holes[c.id] = hole
	buildPit(c, hole, 1)
	SlabService.opened += 1
	return true
end

-- Crater c's pit again at its depth now (dug deeper, or scale 0..1 while it fills back)
function SlabService.reshape(c: any, scale: number)
	local hole = holes[c.id]
	if hole then
		buildPit(c, hole, scale)
	end
end

-- Close crater c's hole: everything back exactly as it was
function SlabService.close(c: any)
	local hole = holes[c.id]
	if not hole then
		return
	end
	holes[c.id] = nil
	if hole.pit then
		SlabService.parts -= #hole.pit:GetChildren()
		hole.pit:Destroy()
	end
	for _, orig in hole.origs do
		uncutPart(orig, c.id)
	end
	for _, s in hole.stash do
		if s.parent:IsDescendantOf(game) then
			s.part.Parent = s.parent
		end
	end
end

-- Does a hero stand in crater c's hole now? (a full book restores the oldest hole nobody stands in)
function SlabService.busy(c: any): boolean
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and SlabRules.inside(S, c, root.Position.X, root.Position.Y - 3, root.Position.Z, 4) then
			return true
		end
	end
	return false
end

function SlabService.live(): number
	local n = 0
	for _ in holes do
		n += 1
	end
	return n
end

return SlabService
