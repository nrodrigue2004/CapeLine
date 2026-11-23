-- SideOnly: hides what is only for the other side (side-content, 2026-11-19; nate: "Side/radiant quests should be
-- different for hero/villain. You should only see the ones for your side"). The server tags a model "SideOnly"
-- with the side it serves (SideQuestService: a giver whose chains are all one side's, Duchess Vanta for the
-- Syndicate); on a device of the other side its parts, decals, signs and talk prompt are switched off (local only:
-- the model stays on the server and shows again if this hero's side changes). Event-driven, no per-frame work.
-- (2026-11-22) A model may also be for one point of this hero's story (attributes StoryWho and StoryShown, from a
-- giver's `story`): Lodestar's diner booth while he lives, Patch's relay there once he is gone (The Core on).

local CollectionService = game:GetService("CollectionService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local StoryPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("StoryPlan"))
local State = require(script.Parent.Parent.State)
local StoryClient = require(script.Parent.StoryClient)

local SideOnly = {}

local TAG = "SideOnly"

local function mySide(): string
	return if State.hero and State.hero.side == "villain" then "villain" else "hero"
end

-- Where this hero's story is for one guide: "gone" once the guide's `gone.from` mission is next (or every
-- mission is done), else "alive"; "alive" until the Journal's state has come
local function storyPoint(who: string): string
	local guide = Config.Story.guides[who]
	local from = guide and guide.gone and guide.gone.from
	local j = StoryClient.journal
	if not from or not j then
		return "alive"
	end
	local nxt = StoryPlan.nextMission(Config, { missions = j.missions or 0 }) or (#Config.Story.missions + 1)
	return if nxt >= from then "gone" else "alive"
end
SideOnly.storyPoint = storyPoint

-- Show or hide one thing for this device's side (and story point)
local function apply(m: Instance)
	local hide = m:GetAttribute(TAG) ~= nil and m:GetAttribute(TAG) ~= mySide()
	local who = m:GetAttribute("StoryWho")
	if type(who) == "string" and m:GetAttribute("StoryShown") ~= storyPoint(who) then
		hide = true
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hide then 1 else 0
		elseif d:IsA("Decal") then
			if d:GetAttribute("SideOnlyAlpha") == nil then
				d:SetAttribute("SideOnlyAlpha", d.Transparency)
			end
			d.Transparency = if hide then 1 else d:GetAttribute("SideOnlyAlpha") :: number
		elseif
			d:IsA("BillboardGui")
			or d:IsA("SurfaceGui")
			or d:IsA("ProximityPrompt")
			or d:IsA("ParticleEmitter")
			or d:IsA("Light")
		then
			if d:GetAttribute("SideOnlyOn") == nil then
				d:SetAttribute("SideOnlyOn", (d :: any).Enabled)
			end
			(d :: any).Enabled = not hide and d:GetAttribute("SideOnlyOn") == true
		end
	end
end

local function applyAll()
	for _, m in CollectionService:GetTagged(TAG) do
		apply(m)
	end
end

SideOnly.apply = apply

function SideOnly.init()
	local last = mySide()
	local function watch(m: Instance)
		-- parts that stream in later get the same look (one deferred pass however many arrive at once)
		local queued = false
		m.DescendantAdded:Connect(function()
			if not queued then
				queued = true
				task.defer(function()
					queued = false
					apply(m)
				end)
			end
		end)
		task.defer(apply, m)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(watch)
	for _, m in CollectionService:GetTagged(TAG) do
		watch(m)
	end
	State.Changed:Connect(function()
		local now = mySide()
		if now ~= last then
			last = now
			applyAll()
		end
	end)
	-- (2026-11-22) the story moved past a guide's last mission: swap the givers that follow it
	local lastPoint = storyPoint("lodestar")
	StoryClient.Changed:Connect(function(what)
		if what == "journal" then
			local now = storyPoint("lodestar")
			if now ~= lastPoint then
				lastPoint = now
				applyAll()
			end
		end
	end)
end

return SideOnly
