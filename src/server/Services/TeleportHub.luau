-- TeleportHub: every hop out of this server (Everything Left 357, 501; Shared.TeleportRules, Config.Places).
-- * toServer(player, placeId, jobId, data): join one server of a place (a friend's, or a boss alert's) with
--   TeleportService:TeleportToPlaceInstance. ServerLink checks the target first (open, room, fresh); here the hero
--   must be free to leave (not in a PvP fight, the combat-log rule, nor Downed). The save is written first, then
--   the device shows the comic teleport card (LinkTeleport "going"; the same card Roblox shows in between, set by
--   the LoadingScreen with SetTeleportGui).
-- * party(leader, key, data): the party helper for later places (entry 501): the squad leader and squadmates
--   within Config.Places.teleport.near studs go together into one server of Config.Places.places[key] with
--   TeleportAsync. A place with no id yet answers "soon" and nobody moves.
-- * A failed hop (TeleportInitFailed) retries Failure and Flooded after the backoff (LinkTeleport "retry"), up to
--   Config.Places.teleport.retries; a full, closed or private server stops at once and the device says why
--   (LinkTeleport "failed", a Config.Servers.text.why key). Private and reserved servers are never targets:
--   their rosters say open = 0.
-- * Arrival: the teleport data holds numbers only ({ j, f }); a friend join tells both players by display name.
-- * Studio can't teleport: the device is told so (why.studio) and nothing moves.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TeleportRules = require(Shared:WaitForChild("TeleportRules"))

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local DeathService = require(script.Parent.DeathService)
local FlagService = require(script.Parent.FlagService)
local HeroService = require(script.Parent.HeroService)
local SquadService = require(script.Parent.SquadService)

local TeleportHub = {}

local T = Config.Places.teleport

type Attempt = {
	tries: number,
	kind: string,
	placeId: number,
	jobId: string?,
	data: any,
	group: { Player }?,
	at: number?,
}
local STUCK = 60 -- s: a hop with no answer from Roblox by then is given up (the device's card goes at 45 s)
local attempts: { [Player]: Attempt } = {}

local function tell(player: Player, state: string, extra: { [string]: any }?)
	local d = extra or {}
	d.state = state
	Net.fire("LinkTeleport", player, d)
end

-- May this player leave now? (reason key when not)
function TeleportHub.free(player: Player): (boolean, string?)
	local hero = HeroService.get(player)
	if not hero then
		return true, nil
	end
	local okPvp, inPvp = pcall(FlagService.inPvpCombat, hero)
	local okDown, downed = pcall(DeathService.isDowned, hero)
	return TeleportRules.canLeave(okPvp and inPvp == true, okDown and downed == true)
end

local function go(player: Player, a: Attempt): boolean
	a.at = os.clock()
	local ok, err = pcall(function()
		if a.kind == "instance" then
			TeleportService:TeleportToPlaceInstance(a.placeId, a.jobId :: string, player, "", a.data)
		else
			local options = Instance.new("TeleportOptions")
			options:SetTeleportData(a.data)
			TeleportService:TeleportAsync(a.placeId, a.group or { player }, options)
		end
	end)
	if not ok then
		warn("[TeleportHub] " .. tostring(err))
	end
	return ok
end

local function failed(player: Player, why: string)
	attempts[player] = nil
	tell(player, "failed", { why = why })
	Analytics.event(player, "server_hop", 0, { why })
end

-- Join one server of a place (a friend's or a boss fight's). kind: "friend" or "boss" (the device's card line).
function TeleportHub.toServer(
	player: Player,
	placeId: number,
	jobId: string,
	data: any,
	kind: string
): (boolean, string?)
	local was = attempts[player]
	if was and os.clock() - (was.at or os.clock()) < STUCK then
		return false, "wait"
	end
	attempts[player] = nil
	local free, why = TeleportHub.free(player)
	if not free then
		return false, why
	end
	if RunService:IsStudio() or placeId == 0 then
		return false, "studio"
	end
	local a: Attempt = { tries = 0, kind = "instance", placeId = placeId, jobId = jobId, data = data }
	attempts[player] = a
	tell(player, "going", { kind = kind })
	task.spawn(function()
		pcall(DataService.save, player) -- the newest progress goes with them (the lock stays until they leave)
		if player.Parent ~= Players or attempts[player] ~= a then
			return
		end
		if not go(player, a) then
			failed(player, "failed")
		end
	end)
	return true, nil
end

-- The party helper (entry 501): the leader and nearby squadmates into one server of a place in Config.Places
function TeleportHub.party(leader: Player, key: string, data: { [string]: any }?): (boolean, string?)
	local placeId = TeleportRules.placeId(Config, key, game.PlaceId)
	if placeId == 0 or placeId == game.PlaceId then
		return false, "soon"
	end
	if RunService:IsStudio() then
		return false, "studio"
	end
	local free, why = TeleportHub.free(leader)
	if not free then
		return false, why
	end
	local from = HeroService.get(leader)
	local fromPos = from and HeroService.position(from)
	local group = TeleportRules.party(
		leader,
		SquadService.mates(leader),
		T.partyMax,
		T.near,
		function(p: Player)
			local h = HeroService.get(p)
			local pos = h and HeroService.position(h)
			if not pos or not fromPos then
				return nil
			end
			local ok = TeleportHub.free(p)
			return if ok then (pos - fromPos).Magnitude else nil
		end
	)
	local d = data or {}
	d.party = {}
	for _, p in group do
		table.insert(d.party, p.UserId)
	end
	local a: Attempt = { tries = 0, kind = "party", placeId = placeId, data = d, group = group }
	for _, p in group do
		attempts[p] = a
		tell(p, "going", { kind = "party" })
		pcall(DataService.save, p)
	end
	if not go(leader, a) then
		for _, p in group do
			failed(p, "failed")
		end
		return false, "failed"
	end
	return true, nil
end

function TeleportHub.init()
	TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult)
		local a = attempts[player]
		if not a then
			return
		end
		a.tries += 1
		local act, v = TeleportRules.after(Config, result.Name, a.tries)
		if act == "wait" then
			return
		elseif act == "stop" then
			failed(player, v)
			return
		end
		tell(player, "retry", { n = a.tries, of = T.retries })
		task.delay(v, function()
			if player.Parent ~= Players or attempts[player] ~= a then
				return
			end
			-- a party's retry sends just this player (the rest may already be on their way)
			local single: Attempt = if a.kind == "party"
				then {
					tries = a.tries,
					kind = "party",
					placeId = a.placeId,
					data = a.data,
					group = { player },
				}
				else a
			attempts[player] = single
			if not go(player, single) then
				failed(player, "failed")
			end
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		local a = attempts[player]
		attempts[player] = nil
		if a then
			Analytics.event(player, "server_hop", 1, { a.kind })
		end
	end)
	-- Arrival: a friend join says hello on both devices (display names only)
	local function arrived(player: Player)
		local ok, join = pcall(function()
			return player:GetJoinData()
		end)
		local j, f = TeleportRules.read(ok and type(join) == "table" and join.TeleportData or nil)
		if not j then
			return
		end
		task.wait(8) -- after the loading card
		if player.Parent ~= Players then
			return
		end
		local friend = if j == 1 and f then Players:GetPlayerByUserId(f) else nil
		tell(player, "arrived", { name = friend and friend.DisplayName or nil, boss = j == 2 })
		if friend then
			tell(friend, "friendArrived", { name = player.DisplayName })
		end
	end
	Players.PlayerAdded:Connect(function(player)
		task.spawn(arrived, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(arrived, player)
	end
end

return TeleportHub
