-- AfkService (gaps125, launch completeness: AFK handling). A player is away (attribute "Afk" on the Player) once
-- Roblox's Player.Idled fires (2 minutes with no input) and their hero has not moved `move` studs since; any move of
-- `move` studs or more brings them back. What it changes, gently (nothing is ever taken away, nobody is kicked by
-- the game: Roblox's own 20-minute idle kick still applies):
-- * other players see AFK on the hero's name plate (Ui.Plates), so a still hero in a fight reads as away, not stuck;
-- * a due world boss waits while every hero out in the city is away (BossService's anyoneOut skips them), as it
--   already waits while everyone is in a story scene: it never lands and stands its minutes for nobody.
-- Config.Safety.afk: move studs and the check's period.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local HeroService = require(script.Parent.HeroService)

local AfkService = {}

local A = Config.Safety.afk
local idleAt: { [Player]: number } = {}
local lastPos: { [Player]: Vector3 } = {}
local movedAt: { [Player]: number } = {}

function AfkService.away(player: Player): boolean
	return player:GetAttribute("Afk") == true
end

local function watch(player: Player)
	player.Idled:Connect(function()
		idleAt[player] = os.clock()
	end)
end

local function tick()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local hero = HeroService.get(player)
		local pos = hero and HeroService.position(hero)
		if pos then
			local last = lastPos[player]
			if not last or (pos - last).Magnitude >= A.move then
				lastPos[player] = pos
				movedAt[player] = now
			end
		end
		local idle = idleAt[player]
		local away = idle ~= nil and idle >= (movedAt[player] or 0)
		if away ~= (player:GetAttribute("Afk") == true) then
			player:SetAttribute("Afk", if away then true else nil)
		end
		if not away then
			idleAt[player] = nil
		end
	end
end

function AfkService.init()
	Players.PlayerAdded:Connect(watch)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		idleAt[p], lastPos[p], movedAt[p] = nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(A.every)
			tick()
		end
	end)
end

return AfkService
