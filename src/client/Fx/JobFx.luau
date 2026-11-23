-- JobFx: the jobs on screen (Everything Left 492; JobClient). A squad Scout's sweep marks robots: each gets a green
-- diamond over its head seen through walls for the mark's time (EnemyRenderer.position each frame), the sweep's ring
-- sound plays; a rank up plays the badge juice. At most Config.Jobs.sweep.max markers; pooled BillboardGuis on one
-- folder; gone with the mark or the robot.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local JobClient = require(script.Parent.Parent.Controllers.JobClient)
local EnemyRenderer = require(script.Parent.Parent.Controllers.EnemyRenderer)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local Juice = require(script.Parent.Juice)

local J = Config.Jobs
local COLOR = Color3.fromRGB(J.jobs.Scout.color[1], J.jobs.Scout.color[2], J.jobs.Scout.color[3])

local JobFx = {}

type Marker = { part: Part, gui: BillboardGui }
local pool: { Marker } = {}
local used: { [number]: Marker } = {}
local folder: Folder? = nil

local function marker(): Marker
	local m = table.remove(pool)
	if m then
		return m
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	local g = Instance.new("BillboardGui")
	g.AlwaysOnTop = true
	g.Size = UDim2.fromOffset(26, 26)
	g.StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0)
	g.LightInfluence = 0
	g.MaxDistance = 600
	local d = Instance.new("Frame")
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.Position = UDim2.fromScale(0.5, 0.5)
	d.Size = UDim2.fromScale(0.62, 0.62)
	d.Rotation = 45
	d.BackgroundColor3 = COLOR
	d.BorderSizePixel = 0
	local s = Instance.new("UIStroke")
	s.Thickness = 2.5
	s.Color = Color3.new(0, 0, 0)
	s.Parent = d
	d.Parent = g
	g.Adornee = p
	g.Parent = p
	return { part = p, gui = g }
end

local function step()
	local now = os.clock()
	for id, untilT in JobClient.marks do
		local pos = EnemyRenderer.position(id)
		if now > untilT or not pos then
			JobClient.marks[id] = nil
		end
	end
	for id, m in used do
		if not JobClient.marks[id] then
			used[id] = nil
			m.part.Parent = nil
			table.insert(pool, m)
		end
	end
	for id, untilT in JobClient.marks do
		local pos = EnemyRenderer.position(id)
		if pos then
			local m = used[id]
			if not m then
				m = marker()
				used[id] = m
				m.part.Parent = folder
			end
			local mm = m :: Marker
			mm.part.Position = pos
			-- the last two seconds blink
			local left = untilT - now
			mm.gui.Enabled = left > 2 or (left * 4) % 1 > 0.4
		end
	end
end

function JobFx.init()
	if not J.on then
		return
	end
	local f = Instance.new("Folder")
	f.Name = "JobMarks"
	f.Parent = Workspace
	folder = f
	JobClient.Marked:Connect(function(count)
		if count > 0 then
			AudioController.play("trialGate")
		end
	end)
	JobClient.RankUp:Connect(function(name, rank)
		Juice.fire(
			"badgeEarned",
			nil,
			{ stamp = "RANK UP!", name = string.format("%s RANK %d", name, rank), mine = true }
		)
	end)
	RunService.Heartbeat:Connect(step)
end

return JobFx
