--!strict
-- HangoutClient: the city's hangouts on this device (Config.Hangouts, Everything Left 737; the server's
-- HangoutService builds the rooms, doors, hosts and prompts).
-- * Draws each room's city kit props (benches, planters, barrels, the vending machine, lanterns, the wall clock:
--   Shared.HangoutLayout's props) as their Blender meshes through CityProps, once the rooms are there.
-- * Says where you are: HangoutClient.room() (the player's Hangout attribute) and the room's jukebox track, for
--   the music (init.client's MusicPlan context) and WeatherFx (no weather indoors).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HangoutLayout = require(Shared:WaitForChild("HangoutLayout"))

local CityProps = require(script.Parent.CityProps)

local HangoutClient = {}

local player = Players.LocalPlayer

-- The hangout this player is in, or nil
function HangoutClient.room(): string?
	local id = player:GetAttribute("Hangout")
	return if type(id) == "string" and Config.Hangouts.rooms[id] then id else nil
end

-- The jukebox's loop in the room you are in (a Config.Audio.music name), or nil
function HangoutClient.track(): string?
	local id = HangoutClient.room()
	local f = Workspace:FindFirstChild("Hangouts")
	local m = id and f and f:FindFirstChild(id)
	local t = m and m:GetAttribute("Track")
	return if type(t) == "string" and Config.Audio.music[t] then t else nil
end

local function dress(parent: Folder)
	local made = 0
	for _, id in Config.Hangouts.order do
		if HangoutLayout.known(id) then
			for _, p in HangoutLayout.room(Config, id).props do
				made += CityProps.make(
					p.name,
					CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, math.rad(p.ry), 0),
					parent
				)
			end
		end
	end
	return made
end

function HangoutClient.init()
	if not Config.Hangouts.on then
		return
	end
	task.spawn(function()
		local f = Workspace:WaitForChild("Hangouts", 120)
		if not f then
			return
		end
		local props = Instance.new("Folder")
		props.Name = "HangoutProps"
		props.Parent = f
		-- the street kit's meshes may land a little after the start (ReplicatedStorage.Art); try for a while
		for _ = 1, 20 do
			if dress(props) > 0 then
				return
			end
			task.wait(3)
		end
	end)
end

return HangoutClient
