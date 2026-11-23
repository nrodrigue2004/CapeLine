--!strict
-- SiteDress (2026-11-23, Lane B, EL 888 "city detail near mission spots"): draws Shared.SiteDress's city detail round
-- the mission sites' permanent pieces (Harbour Bridge's lamps, bulb-strung cables, warning lights and name gantries;
-- Crane Tower's CRANE boards, warning lights, uplights and flags; Crane's plant's sign and floodlights) on this device
-- while the camera is near a piece (Config.Life.sites.near). Parts never collide, take queries, touches or shadows.
-- After dusk the lamps and bulbs glow and the nearest `lights[preset]` lamps light the ground (Low: none); warning
-- lights flash. PLACEHOLDER ART (part-built).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local SiteDressPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SiteDress"))

local WorldClient = require(script.Parent.Parent.Controllers.WorldClient)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local S = Config.Life.sites

local SiteDress = {}

type Lit = { part: BasePart, light: Light?, item: SiteDressPlan.Item, base: Color3 }
type Built = { model: Model, lit: { Lit }, blink: { BasePart } }

local plan: { SiteDressPlan.Site } = {}
local built: { [string]: Built } = {}
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local night: boolean? = nil

local function color(key: string): Color3
	local c = S.colors[key]
	if not c then
		local i = tonumber(string.match(key, "^flag(%d)$"))
		c = i and S.colors.flag[i] or S.colors.pole
	end
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function groundAt(x: number, y: number, z: number): number
	local hit = Workspace:Raycast(Vector3.new(x, y + 60, z), Vector3.new(0, -160, 0), rayParams)
	return if hit then hit.Position.Y else 0
end

local function sign(p: BasePart, text: string, faces: { string })
	for _, f in faces do
		local g = Instance.new("SurfaceGui")
		g.Face = (Enum.NormalId :: any)[f]
		g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		g.PixelsPerStud = 24
		g.LightInfluence = 0
		g.Brightness = 1.4
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Text = text
		t.TextScaled = true
		t.Font = Enum.Font.Bangers
		local ink = S.colors.ink
		t.TextColor3 = Color3.fromRGB(ink[1], ink[2], ink[3])
		t.TextStrokeTransparency = 0
		t.TextStrokeColor3 = Color3.new(0, 0, 0)
		t.Parent = g
		g.Parent = p
	end
end

local function build(site: SiteDressPlan.Site): Built
	local m = Instance.new("Model")
	m.Name = "SiteDress_" .. site.name
	local out: Built = { model = m, lit = {}, blink = {} }
	local ground: number? = nil
	for _, it in site.items do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.SmoothPlastic
		p.Color = color(it.color)
		local lift = 0
		if it.ground then
			ground = ground or groundAt(site.x, 0, site.z)
			lift = ground :: number
		end
		if it.kind == "rod" and it.a and it.b then
			local a = Vector3.new(it.a[1], it.a[2], it.a[3])
			local b = Vector3.new(it.b[1], it.b[2], it.b[3])
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new((b - a).Magnitude, it.sx, it.sx)
			p.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0)
			p.Material = Enum.Material.Metal
		else
			if it.kind == "ball" then
				p.Shape = Enum.PartType.Ball
			end
			p.Size = Vector3.new(it.sx, it.sy, it.sz)
			p.CFrame = CFrame.new(it.cx, it.cy + lift, it.cz) * CFrame.Angles(0, math.rad(it.ry or 0), 0)
			if it.kind == "flag" then
				p.Material = Enum.Material.Fabric
			elseif it.kind == "sign" and it.text then
				sign(p, it.text, it.faces or { "Front" })
			elseif it.color == "pole" then
				p.Material = Enum.Material.Metal
			end
		end
		if it.neon then
			local entry: Lit = { part = p, item = it, base = p.Color }
			if it.light then
				local l: Light
				if it.light.kind == "up" or it.light.kind == "down" then
					local sl = Instance.new("SpotLight")
					sl.Face = if it.light.kind == "up" then Enum.NormalId.Top else Enum.NormalId.Bottom
					sl.Angle = it.light.angle or 60
					l = sl
				else
					l = Instance.new("PointLight")
				end
				(l :: any).Range = it.light.range
				l.Color = p.Color
				l.Brightness = 0
				l.Shadows = false
				l.Enabled = false
				l.Parent = p
				entry.light = l
			end
			table.insert(out.lit, entry)
			if it.blink then
				table.insert(out.blink, p)
			end
		end
		p.Parent = m
	end
	return out
end

-- Day or night look, and which lamps light (the nearest within the preset's budget)
local function light(b: Built, isNight: boolean, cam: Vector3)
	local budget = if isNight then (S.lights[QualityController.name] or 0) else 0
	local withLight = {}
	for _, e in b.lit do
		if not e.item.blink then
			e.part.Material = if isNight then Enum.Material.Neon else Enum.Material.SmoothPlastic
			e.part.Color = if isNight then e.base else e.base:Lerp(Color3.fromRGB(200, 200, 200), 0.5)
		end
		if e.light then
			table.insert(withLight, e)
		end
	end
	table.sort(withLight, function(a, c)
		return (a.part.Position - cam).Magnitude < (c.part.Position - cam).Magnitude
	end)
	for i, e in withLight do
		local on = i <= budget
		local l = e.light :: Light
		l.Enabled = on
		l.Brightness = if on then (if e.item.light and e.item.light.kind == "down" then 2 else 3) else 0
	end
end

local lastLight = 0
local function step()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local at = cam.CFrame.Position
	local now = os.clock()
	local isNight = WorldClient.isNight()
	local relight = isNight ~= night or now - lastLight > 2
	for _, site in plan do
		local near = (Vector3.new(at.X, 0, at.Z) - Vector3.new(site.x, 0, site.z)).Magnitude <= S.near
		local b = built[site.name]
		if near then
			if not b then
				b = build(site)
				built[site.name] = b
				relight = true
			end
			local bb = b :: Built
			if not bb.model.Parent then
				bb.model.Parent = Workspace
				relight = true
			end
			if relight then
				light(bb, isNight, at)
			end
			local on = math.sin(now * S.blink * math.pi * 2) > 0
			for _, p in bb.blink do
				p.Transparency = if on then 0 else 0.7
			end
		elseif b and b.model.Parent then
			b.model.Parent = nil
		end
	end
	if relight then
		night = isNight
		lastLight = now
	end
end

function SiteDress.init()
	plan = SiteDressPlan.plan(Config)
	RunService.Heartbeat:Connect(step)
end

return SiteDress
