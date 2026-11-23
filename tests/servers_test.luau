-- Talk between servers and joining a friend (Everything Left 356, 357, 501's helper). What this proves headless: the
-- wire format carries numbers and ids only and refuses anything else, our sends stay inside Roblox's MessagingService
-- quotas for any number of servers, the roster book finds friends and respects private, reserved and full servers,
-- the teleport rules retry only passing failures, the party helper groups a squad, and the services, remotes and
-- cards are wired. ONLY="Servers" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local CrossTalk = require("../src/shared/CrossTalk")
	local TeleportRules = require("../src/shared/TeleportRules")
	local NewsPlan = require("../src/shared/NewsPlan")
	local Remotes = require("../src/shared/Remotes")

	local S = Config.Servers
	local JOB = "0f2a9c1e-77b4-4c1d-9a3e-5b6c7d8e9f01"
	local JOB2 = "aa2a9c1e-77b4-4c1d-9a3e-5b6c7d8e9f02"

	local function has(path: string, needle: string): boolean
		return string.find(fs.readFile(path), needle, 1, true) ~= nil
	end

	test("Servers: a roster encodes and decodes to the same numbers", function()
		local msg = CrossTalk.encodeRoster(
			S,
			{ place = 1234567, job = JOB, open = true, count = 3, max = 30, users = { 1, 2345678901, 99 } }
		)
		check(type(msg) == "string", "it encodes")
		local m = CrossTalk.decode(S, msg)
		check(m ~= nil and m.kind == CrossTalk.KIND.roster, "it decodes as a roster")
		if m then
			check(m.place == 1234567 and m.job == JOB and m.open == true, "header kept")
			check(m.count == 3 and m.max == 30, "fill kept")
			check(#m.users == 3 and m.users[2] == 2345678901, "user ids kept, big ones too")
		end
		-- an empty server's list is allowed
		local e = CrossTalk.decode(
			S,
			CrossTalk.encodeRoster(S, { place = 1, job = JOB, open = false, count = 0, max = 30, users = {} })
		)
		check(e ~= nil and #e.users == 0 and e.open == false, "an empty, private roster")
	end)

	test("Servers: a news fact encodes ids and numbers only", function()
		local msg = CrossTalk.encodeNews(S, {
			place = 5,
			job = JOB,
			open = true,
			count = 10,
			max = 30,
			k = NewsPlan.CODE.bossDown,
			t = 12,
			n = 40,
			a = 3,
		})
		local m = msg and CrossTalk.decode(S, msg)
		check(m ~= nil and m.kind == CrossTalk.KIND.news, "decodes as news")
		if m then
			check(m.k == NewsPlan.CODE.bossDown and m.t == 12 and m.n == 40 and m.a == 3, "fact kept")
		end
		check(
			msg ~= nil and string.match(msg :: string, "^[%d|%x%-]+$") ~= nil,
			"only digits, the id and bars on the wire"
		)
		-- bad facts are refused at the sender
		check(
			CrossTalk.encodeNews(S, { place = 5, job = JOB, open = true, count = 1, max = 30, k = 0 }) == nil,
			"no kind 0"
		)
		check(
			CrossTalk.encodeNews(S, { place = 5, job = "not a job", open = true, count = 1, max = 30, k = 1 })
				== nil,
			"no bad server id"
		)
	end)

	test("Servers: decode refuses anything not exactly ours", function()
		local good = CrossTalk.encodeRoster(
			S,
			{ place = 1, job = JOB, open = true, count = 1, max = 30, users = { 7 } }
		)
		local bad = {
			"",
			"hello",
			{ x = 1 },
			42,
			string.gsub(good :: string, "^1|", "9|"), -- another version
			(good :: string) .. "|extra",
			string.gsub(good :: string, "|7$", "|7,abc"), -- a word in the ids
			string.gsub(good :: string, "|7$", "|-7"), -- a negative id
			"1|1|1|x" .. string.sub(JOB, 2) .. "|1|1|30|7", -- a bad server id
			"1|2|1|" .. JOB .. "|1|1|30|1|0|0|0|hi", -- a word in a fact
			string.rep("1", 2000),
		}
		for i, b in bad do
			check(CrossTalk.decode(S, b) == nil, "refused #" .. i)
		end
		local many = {}
		for i = 1, S.roster.maxUsers + 5 do
			table.insert(many, tostring(i))
		end
		check(
			CrossTalk.decode(S, "1|1|1|" .. JOB .. "|1|1|30|" .. table.concat(many, ",")) == nil,
			"too many ids refused"
		)
	end)

	test("Servers: a roster never goes over the size cap", function()
		local users = {}
		for i = 1, 200 do
			table.insert(users, 1000000000000 + i)
		end
		local msg = CrossTalk.encodeRoster(
			S,
			{ place = 1, job = JOB, open = true, count = 30, max = 30, users = users }
		)
		check(msg ~= nil and #(msg :: string) <= S.quota.maxBytes, "under " .. S.quota.maxBytes .. " bytes")
		local m = msg and CrossTalk.decode(S, msg)
		check(m ~= nil and #m.users <= S.roster.maxUsers, "at most maxUsers ids")
	end)

	test("Servers: our sends stay inside Roblox's MessagingService quotas", function()
		for _, players in { 0, 1, 10, 30 } do
			local cap = CrossTalk.sendCap(S, players)
			local quota = S.quota.sendBase + S.quota.sendPerPlayer * players
			check(cap <= quota, "our cap is inside the publish quota at " .. players .. " players")
			-- what we plan to send a minute: one roster plus the news bucket
			check(
				60 / S.roster.every + S.news.perMinute <= cap,
				"the plan fits our cap at " .. players .. " players"
			)
			check(CrossTalk.subsOk(S, players), "subscriptions inside the limit at " .. players .. " players")
		end
		for _, servers in { 1, 2, 10, 100, 1000, 10000 } do
			for _, topic in { "roster", "news" } do
				check(
					CrossTalk.topicLoad(S, topic, servers) <= CrossTalk.topicCap(S, servers),
					topic .. " topic inside the receive limit at " .. servers .. " servers"
				)
			end
		end
		check(
			string.len(S.topics.roster) <= 80 and string.len(S.topics.news) <= 80,
			"topic names under 80 chars"
		)
	end)

	test("Servers: the token bucket spends and refills", function()
		local b = CrossTalk.bucket(3, 0)
		check(
			CrossTalk.take(b, 3, 0) and CrossTalk.take(b, 3, 0) and CrossTalk.take(b, 3, 0),
			"three at once"
		)
		check(not CrossTalk.take(b, 3, 0), "the fourth waits")
		check(not CrossTalk.take(b, 3, 10), "10 s refills half a token")
		check(CrossTalk.take(b, 3, 21), "20 s refills one")
		local c = CrossTalk.bucket(3, 0)
		for _ = 1, 3 do
			CrossTalk.take(c, 3, 0)
		end
		check(
			CrossTalk.take(c, 3, 600) and CrossTalk.take(c, 3, 600) and CrossTalk.take(c, 3, 600),
			"refill caps at 3"
		)
		check(not CrossTalk.take(c, 3, 600), "never more than the cap")
	end)

	test("Servers: the book finds friends and respects private and full servers", function()
		local book = CrossTalk.book()
		local function roster(job, open, count, users)
			return CrossTalk.decode(
				S,
				CrossTalk.encodeRoster(
					S,
					{ place = 9, job = job, open = open, count = count, max = 30, users = users }
				)
			)
		end
		CrossTalk.see(book, roster(JOB, true, 5, { 11, 12 }), 0, nil)
		CrossTalk.see(book, roster(JOB2, false, 2, { 13 }), 0, nil)
		CrossTalk.see(book, roster(JOB, true, 5, { 11, 12 }), 0, JOB) -- our own: skipped
		local list = CrossTalk.farFriends(book, { [11] = "Bo", [13] = "Al", [99] = "Zed" }, 1)
		check(#list == 2, "two friends found, the third is offline")
		check(list[1].u == 11 and list[1].state == "open", "the open one first")
		check(
			list[2].u == 13 and list[2].state == "private",
			"a private or reserved server is never joinable"
		)
		-- a full server
		CrossTalk.see(book, roster(JOB, true, 30, { 11 }), 1, nil)
		local l2 = CrossTalk.farFriends(book, { [11] = "Bo", [12] = "Cy" }, 1)
		check(#l2 == 1 and l2[1].state == "full", "a full server says full (and 12 left that server)")
		-- a moved user leaves the old server's list
		CrossTalk.see(book, roster(JOB2, false, 2, { 11 }), 2, nil)
		check(CrossTalk.where(book, 11).job == JOB2, "the newest roster wins")
		-- servers go stale
		CrossTalk.expire(book, 1000, S.roster.stale)
		check(CrossTalk.where(book, 11) == nil and next(book.servers) == nil, "silent servers are forgotten")
		check(select(2, CrossTalk.joinable(nil, 1)) == "stale", "no server: stale")
	end)

	test("Servers: the teleport rules retry only passing failures", function()
		local Tp = Config.Places.teleport
		local act, d = TeleportRules.after(Config, "Failure", 1)
		check(act == "retry" and d == Tp.backoff[1], "a failure retries after the first wait")
		act, d = TeleportRules.after(Config, "Flooded", 2)
		check(act == "retry" and d == Tp.backoff[2], "flooded retries with a longer wait")
		act = TeleportRules.after(Config, "Failure", Tp.retries + 1)
		check(act == "stop", "stops after the retries")
		for result, why in { GameFull = "full", GameEnded = "gone", Unauthorized = "unauthorized" } do
			local a, r = TeleportRules.after(Config, result, 1)
			check(a == "stop" and r == why, result .. " stops at once")
			check(S.text.why[r] ~= nil, result .. " has its line")
		end
		check(TeleportRules.after(Config, "IsTeleporting", 1) == "wait", "already teleporting waits")
		check(not TeleportRules.canLeave(true, false), "no hop out of a PvP fight")
		check(not TeleportRules.canLeave(false, true), "no hop while Downed")
		check(TeleportRules.canLeave(false, false), "free otherwise")
		for _, r in
			{ "busy", "downed", "studio", "soon", "wait", "stale", "private", "full", "gone", "failed" }
		do
			check(S.text.why[r] ~= nil, "a line for " .. r)
		end
	end)

	test("Servers: the party helper (501) groups the squad and reads place ids from Config", function()
		local Tp = Config.Places.teleport
		local dists = { b = 10, c = 100, d = 5, e = nil :: number?, f = 1 }
		local g = TeleportRules.party("a", { "b", "c", "d", "e", "f" }, Tp.partyMax, Tp.near, function(p)
			return dists[p]
		end)
		check(g[1] == "a", "the leader first")
		check(#g <= Tp.partyMax, "at most a squad")
		check(table.find(g, "c") == nil, "a far squadmate stays")
		check(table.find(g, "e") == nil, "an unknown one stays")
		check(Tp.partyMax == Config.Squad.max, "a squad's size")
		check(Tp.near == 40, "the spec's 40 studs")
		check(TeleportRules.placeId(Config, "Calder", 77) == 0, "an unpublished place is 0")
		check(TeleportRules.placeId(Config, "Brightharbor", 77) == 77, "the city is this place")
		for key, p in Config.Places.places do
			check(type(p.placeId) == "number" and type(p.role) == "string", key .. " is a place row")
		end
		local j, f = TeleportRules.read(TeleportRules.data(1, 123))
		check(j == 1 and f == 123, "teleport data reads back")
		check(TeleportRules.read({ j = 1, f = "x" }) == nil, "bad data refused")
		check(TeleportRules.read("text") == nil, "text refused")
	end)

	test("Servers: far news reads ELSEWHERE and never flashes", function()
		for _, kind in S.news.share do
			check(NewsPlan.CODE[kind] ~= nil, kind .. " is a news kind")
		end
		local num = Config.Boss.bosses[Config.Boss.order[1]].num
		local far = { k = NewsPlan.CODE.boss, a = num, x = 1 }
		local line = NewsPlan.text(Config, far, nil)
		check(line ~= nil and string.find(line :: string, "ELSEWHERE", 1, true) ~= nil, "the far boss line")
		check(not NewsPlan.flash(Config, far), "a far boss never flashes")
		check(NewsPlan.flash(Config, { k = NewsPlan.CODE.boss, a = num }), "a boss here still flashes")
		local down = NewsPlan.text(Config, { k = NewsPlan.CODE.bossDown, a = num, x = 1 }, "ACE")
		check(down ~= nil and string.sub(down :: string, 1, 9) == "ELSEWHERE", "other kinds get the prefix")
		local feed = NewsPlan.feed()
		check(NewsPlan.push(Config, feed, { k = NewsPlan.CODE.boss, a = num }, 0), "local boss in")
		check(
			NewsPlan.push(Config, feed, { k = NewsPlan.CODE.boss, a = num, x = 1 }, 1),
			"a far one is its own fact"
		)
	end)

	test("Servers: services, remotes, cards and the teleport screen are wired", function()
		for _, r in { "LinkOpen", "LinkJoin" } do
			check(Remotes[r] and Remotes[r].dir == "C2S" and Remotes[r].rate ~= nil, r .. " is rate limited")
		end
		for _, r in { "LinkFriends", "LinkAlert", "LinkTeleport" } do
			check(Remotes[r] and Remotes[r].dir == "S2C", r)
		end
		check(
			Remotes.LinkJoin.schema[1].t == "integer" and Remotes.LinkJoin.schema[2].t == "integer",
			"numbers only up"
		)
		local boot = "src/server/init.server.luau"
		check(has(boot, 'boot("ServerLink"') and has(boot, 'boot("TeleportHub"'), "both boot")
		local link = "src/server/Services/ServerLink.luau"
		check(has(link, "pcall(MessagingService.PublishAsync"), "publish in a pcall")
		check(has(link, "MessagingService:SubscribeAsync"), "subscribes")
		check(has(link, "PrivateServerId"), "private and reserved servers are marked")
		local hub = "src/server/Services/TeleportHub.luau"
		check(has(hub, "TeleportToPlaceInstance"), "joins use TeleportToPlaceInstance")
		check(has(hub, "TeleportInitFailed"), "failures are handled")
		check(has(hub, "TeleportAsync"), "the party helper")
		check(has("src/first/LoadingScreen.client.luau", "SetTeleportGui"), "the teleport screen")
		check(
			Config.Ui.popups.cards.joinConfirm ~= nil and Config.Ui.popups.cards.bossFar ~= nil,
			"cards in the line"
		)
		check(has("src/client/Ui/SquadHud.luau", "LinkClient.askFriend"), "JOIN in the squad panel")
		check(
			Config.Balance.locked.sections and table.find(Config.Balance.locked.sections, "Servers") ~= nil,
			"never live tuned"
		)
	end)
end
