-- ControlFx: the control points on screen (Everything Left 490; ControlClient, Config.Control). Each point near the
-- camera shows a glowing ring on the ground the size of its PvP zone, a tall light column and a sign over it, all in
-- the holder's colour (Vigil blue, Syndicate red, grey for nobody): the point's name, CONTROL POINT and PVP ZONE, and
-- its state (held by, taking with the percent, contested). Seen from far off so nobody walks in by surprise; the
-- column pulses while a point is being taken. No collisions, queries or touches; Low draws the ring and sign only.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local ControlClient = require(script.Parent.Parent.Controllers.ControlClient)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local C = Config.Control
local T = C.text
local NEAR = 900

local ControlFx = {}

type Look = {
	model: Model,
	ring: Part,
	column: Part?,
	name: TextLabel,
	line: TextLabel,
	fill: Frame,
	preset: string,
}
local looks: { [number]: Look } = {}
local folder: Folder? = nil

local function part(props: { [string]: any }, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	for k, v in props do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

local function text(parent: Instance, y: number, h: number, size: number): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = UDim2.fromScale(0, y)
	l.Size = UDim2.fromScale(1, h)
	l.Font = Enum.Font.Bangers
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	local c = Instance.new("UITextSizeConstraint")
	c.MaxTextSize = size
	c.Parent = l
	l.Parent = parent
	return l
end

local function build(p: { [string]: any }): Look
	local m = Instance.new("Model")
	m.Name = "ControlPoint" .. p.id
	local at = Vector3.new(p.x, p.y, p.z)
	local d = C.radius * 2
	local ring = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.3, d, d),
		CFrame = CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Neon,
		Transparency = 0.82,
	}, m)
	-- the ring's edge: a thin brighter band
	local edge = part({
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.35, d + 1.2, d + 1.2),
		CFrame = CFrame.new(at + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Material = Enum.Material.Neon,
		Transparency = 0.4,
	}, m)
	edge.Name = "Edge"
	local column: Part? = nil
	local preset = QualityController.name
	if preset ~= "low" then
		column = part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(160, 5, 5),
			CFrame = CFrame.new(at + Vector3.new(0, 80, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Material = Enum.Material.Neon,
			Transparency = 0.6,
		}, m)
	end
	local anchor = part({ Size = Vector3.new(0.2, 0.2, 0.2), Transparency = 1, CFrame = CFrame.new(at) }, m)
	local g = Instance.new("BillboardGui")
	g.Size = UDim2.fromOffset(220, 86)
	g.StudsOffsetWorldSpace = Vector3.new(0, 18, 0)
	g.AlwaysOnTop = true
	g.LightInfluence = 0
	g.MaxDistance = NEAR
	g.Adornee = anchor
	g.Parent = anchor
	local name = text(g, 0, 0.34, 26)
	local zone = text(g, 0.34, 0.24, 18)
	zone.Text = T.zone .. "  ·  PVP ZONE"
	zone.TextColor3 = Color3.fromRGB(255, 220, 90)
	local line = text(g, 0.58, 0.24, 18)
	local back = Instance.new("Frame")
	back.Position = UDim2.fromScale(0.15, 0.86)
	back.Size = UDim2.fromScale(0.7, 0.1)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	back.BorderSizePixel = 0
	back.Parent = g
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = back
	m.Parent = folder
	return { model = m, ring = ring, column = column, name = name, line = line, fill = fill, preset = preset }
end

local function paint(l: Look, p: { [string]: any })
	local col = ControlClient.color(p.o)
	l.ring.Color = col
	local edge = l.model:FindFirstChild("Edge") :: BasePart?
	if edge then
		edge.Color = col
	end
	if l.column then
		l.column.Color = col
	end
	l.name.Text = string.upper(p.name)
	l.name.TextColor3 = col
	local pct = math.abs(p.p)
	local toward = if p.p > 0 then 1 elseif p.p < 0 then 2 else 0
	if p.c then
		l.line.Text = T.contested
	elseif pct < 100 and pct > 0 and toward ~= p.o then
		l.line.Text = string.format(T.taking, pct)
	elseif p.o ~= 0 then
		l.line.Text = string.format(T.held, if p.o == 1 then T.vigil else T.syndicate)
	else
		l.line.Text = T.neutral
	end
	l.fill.Size = UDim2.fromScale(pct / 100, 1)
	l.fill.BackgroundColor3 = ControlClient.color(toward)
end

local function refresh()
	for _, p in ControlClient.points() do
		local l = looks[p.id]
		if l then
			paint(l, p)
		end
	end
end

local function step()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local at = cam.CFrame.Position
	local now = os.clock()
	for _, p in ControlClient.points() do
		local near = (Vector3.new(p.x - at.X, 0, p.z - at.Z)).Magnitude <= NEAR
		local l = looks[p.id]
		if near and (not l or l.preset ~= QualityController.name) then
			if l then
				l.model:Destroy()
			end
			l = build(p)
			looks[p.id] = l
			paint(l :: Look, p)
		elseif not near and l then
			l.model:Destroy()
			looks[p.id] = nil
			l = nil
		end
		if l and l.column then
			local moving = math.abs(p.p) > 0 and math.abs(p.p) < 100
			l.column.Transparency = if moving or p.c then 0.45 + 0.25 * math.sin(now * 6) else 0.6
		end
	end
end

function ControlFx.init()
	if not C.on then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "ControlPoints"
	f.Parent = Workspace
	folder = f
	ControlClient.Changed:Connect(refresh)
	RunService.Heartbeat:Connect(step)
end

return ControlFx
