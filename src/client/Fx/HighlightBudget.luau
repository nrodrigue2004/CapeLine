--!strict
-- HighlightBudget (Lane C mobile8): keeps the Highlight outlines drawn at once inside the device preset's share
-- (Config.Presets.<preset>.highlights; Shared.HighlightRules). Four times a second it looks at every Highlight in the
-- Workspace that its owner has on (or that this turned off), keeps your own hero's first, then any with a higher
-- HlPriority attribute, then the nearest, and turns the rest off (marked BudgetOff) until there is room again. An
-- owner that turns its own Highlight on or off clears the mark, so this never turns back on one its owner put out.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local HighlightRules = require(Shared:WaitForChild("HighlightRules"))

local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local HighlightBudget = {}

local OWN = 1000 -- your own hero's outlines come first
local tracked: { [Highlight]: boolean } = {}
local writing = false -- set while this module writes Enabled, so its own writes do not clear the mark
local wait = 0

local function track(d: Instance)
	if not d:IsA("Highlight") or tracked[d] then
		return
	end
	local h = d :: Highlight
	tracked[h] = true
	h:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not writing and h:GetAttribute("BudgetOff") then
			h:SetAttribute("BudgetOff", nil) -- its owner turned it on or off: the owner's word stands
		end
	end)
	h.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			tracked[h] = nil
		end
	end)
end

local function where(h: Highlight): (Vector3?, boolean)
	local target = h.Adornee or h.Parent
	local own = false
	local char = Players.LocalPlayer and Players.LocalPlayer.Character
	if char and target and (target == char or target:IsDescendantOf(char)) then
		own = true
	end
	if target and target:IsA("Model") then
		local p = (target :: Model).PrimaryPart or target:FindFirstChildWhichIsA("BasePart")
		return if p then p.Position else nil, own
	elseif target and target:IsA("BasePart") then
		return (target :: BasePart).Position, own
	end
	return nil, own
end

local function step(dt: number)
	wait -= dt
	if wait > 0 then
		return
	end
	wait = 0.25
	local cap = QualityController.preset.highlights or 28
	local cam = Workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local list: { HighlightRules.Candidate } = {}
	for h in tracked do
		if h.Parent and (h.Enabled or h:GetAttribute("BudgetOff")) then
			local pos, own = where(h)
			local pri = (if own then OWN else 0) + (tonumber(h:GetAttribute("HlPriority")) or 0)
			table.insert(list, { id = h, pri = pri, dist = if pos then (pos - eye).Magnitude else math.huge })
		end
	end
	if #list <= cap then
		-- room for all: put back any this turned off
		for _, c in list do
			local h = c.id :: Highlight
			if h:GetAttribute("BudgetOff") then
				h:SetAttribute("BudgetOff", nil)
				writing = true
				h.Enabled = true
				writing = false
			end
		end
		return
	end
	local on = HighlightRules.pick(list, cap)
	for _, c in list do
		local h = c.id :: Highlight
		local want = on[h] == true
		if want and h:GetAttribute("BudgetOff") then
			h:SetAttribute("BudgetOff", nil)
			writing = true
			h.Enabled = true
			writing = false
		elseif not want and h.Enabled then
			h:SetAttribute("BudgetOff", true)
			writing = true
			h.Enabled = false
			writing = false
		end
	end
end

function HighlightBudget.init()
	for _, d in Workspace:GetDescendants() do
		track(d)
	end
	Workspace.DescendantAdded:Connect(track)
	RunService.Heartbeat:Connect(FrameProf.wrap("HighlightBudget", step))
end

return HighlightBudget
