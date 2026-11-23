-- LinkClient: this device's view of other servers (Everything Left 356, 357; ServerLink, TeleportHub). Friends in
-- other servers (LinkFriends: Roblox display names, their server's fill and whether it can be joined), the world
-- boss alert from another server (LinkAlert) and the state of a join (LinkTeleport). Only numbers go up: the
-- friend's user id or the alert's ticket, after the confirm card (Ui.JoinHud).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local LinkClient = {}

LinkClient.Changed = Signal.new() -- () the friends list came in
LinkClient.Alert = Signal.new() -- ({ boss, ticket, life }) a world boss landed in another server
LinkClient.Teleport = Signal.new() -- ({ state, ... }) going, retry, failed, arrived, friendArrived
LinkClient.Ask = Signal.new() -- ({ kind, id, name }) a JOIN tap: the confirm card asks first
LinkClient.on = false -- other servers can be seen
LinkClient.friends = {} :: { any } -- { u, name, state = "open" | "private" | "full", count, max }
LinkClient.loaded = false

-- Ask for the list (the squad panel opening)
function LinkClient.refresh()
	Net.send("LinkOpen")
end

-- JOIN on a friend's row: the confirm card first
function LinkClient.askFriend(row: any)
	LinkClient.Ask:Fire({ kind = 1, id = row.u, name = row.name })
end

-- After the confirm card's JOIN: kind 1 a friend (user id), 2 a boss alert (ticket)
function LinkClient.join(kind: number, id: number)
	Net.send("LinkJoin", kind, id)
end

function LinkClient.init()
	Net.listen("LinkFriends", function(d)
		if type(d) ~= "table" then
			return
		end
		LinkClient.on = d.on == true
		LinkClient.friends = if type(d.list) == "table" then d.list else {}
		LinkClient.loaded = true
		LinkClient.Changed:Fire()
	end)
	Net.listen("LinkAlert", function(d)
		if type(d) == "table" and type(d.boss) == "number" and type(d.ticket) == "number" then
			LinkClient.Alert:Fire(d)
		end
	end)
	Net.listen("LinkTeleport", function(d)
		if type(d) == "table" and type(d.state) == "string" then
			LinkClient.Teleport:Fire(d)
		end
	end)
end

return LinkClient
