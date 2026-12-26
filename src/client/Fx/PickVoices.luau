--!strict
-- PickVoices: the city remembers your picks (Lane B, 2026-11-24; the missions lane's pass 10 idea for nate's
-- "choices don't matter"). Now and then a calm citizen near you says one line about a story choice you already
-- made, in a comic speech bubble over their head (Config.Remembers.picks; Shared.PickVoices picks the line). Your
-- own device only: nothing goes to the server, and never in the prologue or a mission.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PickVoicesRules = require(Shared:WaitForChild("PickVoices"))
local Kit = require(script.Parent.Parent.Ui.Kit)
local StoryClient = require(script.Parent.Parent.Controllers.StoryClient)
local CitizenRenderer = require(script.Parent.Parent.Controllers.CitizenRenderer)

local PickVoices = {}

local P = Config.Remembers.picks
local said: { [number]: boolean } = {}
local started = os.clock()
local last = -math.huge
local lastCheck = 0
local gui: BillboardGui? = nil
local text: TextLabel? = nil
local hideAt = 0

local function build(): (BillboardGui, TextLabel)
	local g = Instance.new("BillboardGui")
	g.Name = "PickVoice"
	g.AlwaysOnTop = false
	g.LightInfluence = 0
	g.MaxDistance = P.range * 4
	g.Size = UDim2.fromOffset(230, 74)
	g.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	g.Enabled = false
	local bubble = Kit.frame({
		Size = UDim2.new(1, 0, 1, -12),
		BackgroundColor3 = Kit.color.paper,
		halftone = false,
	})
	bubble.Parent = g
	-- the bubble's tail, a small turned square under its middle
	local tail = Kit.frame({
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(0.5, -7, 1, -19),
		BackgroundColor3 = Kit.color.paper,
		round = false,
	})
	tail.Rotation = 45
	tail.ZIndex = 0
	Kit.stroke(tail, Kit.color.ink, 2)
	tail.Parent = g
	local l = Kit.label({
		Size = UDim2.new(1, -16, 1, -10),
		Position = UDim2.fromOffset(8, 5),
		Font = Kit.bodyFont,
		TextColor3 = Kit.color.ink,
		TextWrapped = true,
		maxText = P.maxChars,
		ink = false,
	})
	l.ZIndex = 2
	l.Parent = bubble
	return g, l
end

local function hide()
	if gui then
		gui.Enabled = false
		gui.Adornee = nil
	end
end

local function say(head: BasePart, line: string)
	local g, t = gui, text
	if not g or not t then
		local pg = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if not pg then
			return
		end
		g, t = build()
		g.Parent = pg
		gui, text = g, t
	end
	if not g or not t then
		return
	end
	t.Text = line
	g.Adornee = head
	g.Enabled = true
	g.Size = UDim2.fromOffset(160, 52)
	TweenService:Create(g, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(230, 74),
	}):Play()
	hideAt = os.clock() + P.show
end

local function step()
	local now = os.clock()
	if gui and gui.Enabled and (now >= hideAt or not (gui.Adornee and gui.Adornee.Parent)) then
		hide()
	end
	if now - lastCheck < 1 then
		return
	end
	lastCheck = now
	if not PickVoicesRules.due(Config, now - started, now - last) then
		return
	end
	if StoryClient.inOpening() or StoryClient.inMission() then
		return
	end
	local journal = StoryClient.journal
	local player = Players.LocalPlayer
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not journal or not root then
		return
	end
	local head = CitizenRenderer.calmNear(root.Position, P.range, P.near)
	if not head then
		return
	end
	local side = if player:GetAttribute("Side") == "villain" then "villain" else "hero"
	local line = PickVoicesRules.pick(Config, side, journal.choices, said, math.random())
	if line then
		last = now
		say(head, line.text)
	end
end

function PickVoices.init()
	if not P then
		return
	end
	RunService.Heartbeat:Connect(step)
end

return PickVoices
