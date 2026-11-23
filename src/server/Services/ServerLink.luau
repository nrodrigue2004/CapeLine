-- ServerLink: talk between servers with MessagingService (Everything Left 356, 357; Shared.CrossTalk, Config.Servers).
-- * Two topics: rosters (each server's user ids, whether it can be joined and how full it is, once a minute) and
--   news (a few NewsPlan facts: a world boss landing, a boss beaten, Double Trouble, a side event won). Ids and
--   numbers only: every line is drawn on the device from Config. Sends spend a token bucket sized to our share
--   of Roblox's publish quota; what comes in is capped a minute too, and anything that is not exactly our format
--   is dropped (CrossTalk.decode).
-- * The news from other servers joins this server's feed as "ELSEWHERE IN BRIGHTHARBOR" lines (NewsService.far),
--   a few a minute at most. A world boss landing in another open server with room left becomes the boss alert
--   (LinkAlert, at most one per Config.Servers.alert.gap): JOIN THE FIGHT hops there (TeleportHub).
-- * Friends: each player's Roblox friends (Players:GetFriendsAsync, re-read every few minutes) are matched to the
--   rosters; the squad panel lists the ones in other servers (LinkFriends) with JOIN when their server is open
--   and has room. A private or reserved server's roster says open = 0: listed, never joinable.
-- * Fail soft: every MessagingService and friends call is in a pcall; a topic that can't be joined is tried again
--   every minute, and until then the panel says other servers can't be seen. Studio subscribes too (its own
--   messages only, ignored by server id), so the code runs the same; joins say "live game only" there.

local HttpService = game:GetService("HttpService")
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CrossTalk = require(Shared:WaitForChild("CrossTalk"))
local NewsPlan = require(Shared:WaitForChild("NewsPlan"))
local TeleportRules = require(Shared:WaitForChild("TeleportRules"))

local NewsService = require(script.Parent.NewsService)
local TeleportHub = require(script.Parent.TeleportHub)

local ServerLink = {}

local S = Config.Servers
local selfJob = if CrossTalk.jobOk(game.JobId)
	then game.JobId
	else string.lower(HttpService:GenerateGUID(false))
local book = CrossTalk.book()
local subscribed: { [string]: boolean } = {}
local sendBucket = CrossTalk.bucket(CrossTalk.sendCap(S, 0), os.clock())
local inBucket = CrossTalk.bucket(S.quota.inPerMinute, os.clock())
local farBucket = CrossTalk.bucket(S.news.farPerMinute, os.clock())
local newsBucket = CrossTalk.bucket(S.news.perMinute, os.clock())
local lastAlert = -math.huge
local tickets: { [number]: { job: string, place: number, at: number } } = {}
local nextTicket = 0

type Friends = { names: { [number]: string }, at: number, sentAt: number, sent: string }
local friends: { [Player]: Friends } = {}
local joinAt: { [Player]: number } = {}

-- Is the link up (both topics joined)?
function ServerLink.on(): boolean
	return S.on and subscribed.roster == true and subscribed.news == true
end

-- This server can be joined: a public server (a private or reserved one has a PrivateServerId)
local function openHere(): boolean
	return game.PrivateServerId == ""
end

local function header(): { [string]: any }
	return {
		place = game.PlaceId,
		job = selfJob,
		open = openHere(),
		count = #Players:GetPlayers(),
		max = Players.MaxPlayers,
	}
end

local function publish(topic: string, msg: string?)
	if not msg or not ServerLink.on() then
		return
	end
	if not CrossTalk.take(sendBucket, CrossTalk.sendCap(S, #Players:GetPlayers()), os.clock()) then
		return -- over our share of the quota: this one is skipped
	end
	task.spawn(function()
		local ok, err = pcall(MessagingService.PublishAsync, MessagingService, S.topics[topic], msg)
		if not ok then
			warn("[ServerLink] publish " .. topic .. ": " .. tostring(err))
		end
	end)
end

local function sendRoster()
	local h = header()
	if h.count == 0 then
		return -- nobody here to be found
	end
	local users = {}
	for _, p in Players:GetPlayers() do
		table.insert(users, p.UserId)
	end
	h.users = users
	publish("roster", CrossTalk.encodeRoster(S, h))
end

-- Share one of this server's news facts (NewsService.Posted)
local function shareNews(kind: string, t: number?, n: number?, a: number?)
	if not table.find(S.news.share, kind) then
		return
	end
	if not CrossTalk.take(newsBucket, S.news.perMinute, os.clock()) then
		return
	end
	local h = header()
	h.k, h.t, h.n, h.a = NewsPlan.CODE[kind], t or 0, n or 0, a or 0
	publish("news", CrossTalk.encodeNews(S, h))
end

-- A world boss landed in another server: the alert, when that server is open with room and the gap has passed
local function bossAlert(m: any)
	local A = S.alert
	local now = os.clock()
	if not A.on or m.place ~= game.PlaceId or now - lastAlert < A.gap then
		return
	end
	if not CrossTalk.joinable(m, A.roomLeft) then
		return
	end
	lastAlert = now
	nextTicket += 1
	tickets[nextTicket] = { job = m.job, place = m.place, at = now }
	Net.fireAll("LinkAlert", { boss = m.a, ticket = nextTicket, life = A.life })
end

local function onMessage(topic: string, packet: any)
	if not CrossTalk.take(inBucket, S.quota.inPerMinute, os.clock()) then
		return
	end
	local m = CrossTalk.decode(S, type(packet) == "table" and packet.Data or nil)
	if not m or m.job == selfJob then
		return
	end
	local now = os.clock()
	if topic == "roster" and m.kind == CrossTalk.KIND.roster then
		CrossTalk.see(book, m, now, selfJob)
	elseif topic == "news" and m.kind == CrossTalk.KIND.news then
		CrossTalk.touch(book, m, now)
		if NewsPlan.KINDS[m.k] == "boss" then
			bossAlert(m)
		end
		if CrossTalk.take(farBucket, S.news.farPerMinute, now) then
			NewsService.far(m.k, m.t, m.n, m.a)
		end
	end
end

local function subscribe(topic: string)
	if subscribed[topic] then
		return
	end
	local ok, err = pcall(function()
		MessagingService:SubscribeAsync(S.topics[topic], function(packet)
			onMessage(topic, packet)
		end)
	end)
	subscribed[topic] = ok
	if not ok then
		warn("[ServerLink] subscribe " .. topic .. ": " .. tostring(err))
	end
end

---------------------------------------------------------------------------
-- Friends
---------------------------------------------------------------------------

local function readFriends(player: Player)
	local names: { [number]: string } = {}
	local ok = pcall(function()
		local pages = Players:GetFriendsAsync(player.UserId)
		local n = 0
		while true do
			for _, f in pages:GetCurrentPage() do
				if n >= S.friends.max then
					return
				end
				if type(f.Id) == "number" then
					n += 1
					names[f.Id] = if type(f.DisplayName) == "string"
						then f.DisplayName
						else tostring(f.Username)
				end
			end
			if pages.IsFinished then
				return
			end
			pages:AdvanceToNextPageAsync()
		end
	end)
	local fr = friends[player]
	if player.Parent ~= Players then
		return
	end
	if ok or not fr then
		friends[player] = { names = names, at = os.clock(), sentAt = 0, sent = "" }
	else
		fr.at = os.clock() -- keep the old list; try again after the refresh time
	end
end

-- The list for one device (force: send even if nothing changed)
local function sendFriends(player: Player, force: boolean?)
	local fr = friends[player]
	local now = os.clock()
	local list = if fr then CrossTalk.farFriends(book, fr.names, S.join.roomLeft) else {}
	local key = HttpService:JSONEncode(list)
	if fr and not force and (key == fr.sent or now - fr.sentAt < S.friends.sendGap) then
		return
	end
	if fr then
		fr.sent, fr.sentAt = key, now
	end
	Net.fire("LinkFriends", player, { on = ServerLink.on(), list = list })
end

local function why(player: Player, reason: string?)
	Net.fire("LinkTeleport", player, { state = "failed", why = reason or "failed" })
end

local function join(player: Player, kind: number, id: number)
	local now = os.clock()
	if now - (joinAt[player] or -math.huge) < S.join.cooldown then
		why(player, "wait")
		return
	end
	joinAt[player] = now
	if kind == 1 then
		local fr = friends[player]
		if not fr or not fr.names[id] then
			why(player, "stale")
			return
		end
		local s = CrossTalk.where(book, id)
		if s and s.place ~= game.PlaceId then
			why(player, "gone")
			return
		end
		local ok, reason = CrossTalk.joinable(s, S.join.roomLeft)
		if not ok or not s then
			sendFriends(player, true)
			why(player, reason)
			return
		end
		local okGo, r = TeleportHub.toServer(player, s.place, s.job, TeleportRules.data(1, id), "friend")
		if not okGo then
			why(player, r)
		end
	else
		local tk = tickets[id]
		if not tk or now - tk.at > S.alert.ticketLife then
			why(player, "gone")
			return
		end
		local s = book.servers[tk.job]
		if s then
			local ok, reason = CrossTalk.joinable(s, S.join.roomLeft)
			if not ok then
				why(player, reason)
				return
			end
		end
		local okGo, r = TeleportHub.toServer(player, tk.place, tk.job, TeleportRules.data(2), "boss")
		if not okGo then
			why(player, r)
		end
	end
end

function ServerLink.init()
	if not S.on then
		return
	end
	Net.on("LinkOpen", function(player: Player)
		sendFriends(player, true)
	end)
	Net.on("LinkJoin", join)
	NewsService.Posted:Connect(shareNews)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(readFriends, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(readFriends, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		friends[player] = nil
		joinAt[player] = nil
	end)
	task.spawn(function()
		subscribe("roster")
		subscribe("news")
		local lastRoster = -math.huge
		local lastSubTry = os.clock()
		while true do
			local now = os.clock()
			if (not subscribed.roster or not subscribed.news) and now - lastSubTry >= 60 then
				lastSubTry = now
				subscribe("roster")
				subscribe("news")
			end
			if now - lastRoster >= S.roster.every then
				lastRoster = now
				sendRoster()
			end
			CrossTalk.expire(book, now, S.roster.stale)
			for tk, t in tickets do
				if now - t.at > S.alert.ticketLife then
					tickets[tk] = nil
				end
			end
			for _, player in Players:GetPlayers() do
				local fr = friends[player]
				if fr and now - fr.at > S.friends.refresh then
					fr.at = now
					task.spawn(readFriends, player)
				end
				sendFriends(player) -- only when the list changed
			end
			task.wait(S.friends.sendGap)
		end
	end)
end

return ServerLink
