-- Servers: talk between servers and joining a friend's server (Everything Left 356, 357; Shared.CrossTalk,
-- Shared.TeleportRules, ServerLink, TeleportHub). Pure data.
-- * MessagingService carries ids and numbers only, never text: a roster (who is in this server) once a minute
--   and a few news facts (a world boss landing, a boss beaten, the rare Double Trouble, a side event won). Every
--   line a player reads is drawn on their own device from Config (NewsPlan templates, the lines below).
-- * Roblox's MessagingService limits (create.roblox.com "MessagingService limits", the older and lower set, so a
--   later quota change can only give more room): a server may publish 150 + 60 x players a minute; a topic may
--   be received (10 + 20 x servers) a minute across the game; a server may hold 5 + 2 x players subscriptions;
--   a message is at most 1 kB. We use a small share of the publish quota (`quota.share`) and send far less than
--   the per-topic limit: one roster a minute and at most `news.perMinute` facts (a test checks the sums).
-- * Fail soft: every call is in a pcall; in Studio, an unpublished place or with MessagingService down the
--   game plays on with no cross-server news and no friends list (the panel says so).
-- * Friends in other servers: a server keeps the newest roster from each server (dropped after `roster.stale`
--   s) and shows each player the friends (Roblox friends, up to `friends.max`) it finds there. A private or
--   reserved server sends its roster with open = 0: its friends are listed "in a private server" with no JOIN.
-- DRAFT TEXT: the lines below are Claude's, for nate's OK.
return {
	on = true,
	version = 1, -- the wire version: a message from another version is dropped
	topics = { roster = "CapelineRoster1", news = "CapelineNews1" },
	-- Roblox's limits (per minute) and our share of the publish quota
	quota = {
		sendBase = 150,
		sendPerPlayer = 60,
		share = 0.1,
		topicBase = 10, -- received per topic per minute, across the game: topicBase + topicPerServer x servers
		topicPerServer = 20,
		subsBase = 5,
		subsPerPlayer = 2,
		maxBytes = 1000, -- under the 1 kB message cap (the envelope adds a little)
		inPerMinute = 240, -- messages this server handles a minute; the rest are dropped (a burst never stalls it)
	},
	roster = {
		every = 60, -- seconds between rosters
		stale = 150, -- a server not heard from for this long is gone
		maxUsers = 50, -- user ids in one roster (a server holds 30)
	},
	friends = {
		max = 200, -- Roblox friends read per player (Players:GetFriendsAsync pages)
		refresh = 600, -- s between friend list reads for a player
		sendGap = 5, -- s between friend list packets to one device
	},
	news = {
		perMinute = 3, -- news facts this server sends a minute (token bucket)
		-- the NewsPlan kinds that go to other servers (all carry a hero's safe name ids, a number, or neither)
		share = { "boss", "bossDown", "double", "sideVigil", "sideSyndicate" },
		farPerMinute = 4, -- facts from other servers that reach this server's news feed a minute
	},
	-- the world boss alert: a boss landed in another open server with room
	alert = {
		on = true,
		gap = 900, -- s between alerts on one device (and on one server: the server sends one in this time)
		life = 20, -- s the card stays up
		roomLeft = 4, -- the other server needs at least this many free slots
		ticketLife = 300, -- s an alert's JOIN still works
	},
	join = {
		cooldown = 8, -- s between JOIN taps (server side)
		confirmLife = 20, -- s the confirm card stays up
		roomLeft = 1, -- free slots a friend's server needs
	},
	-- the device's own lines (fixed text; %s is a Roblox display name or a world boss's name)
	text = {
		heading = "FRIENDS IN OTHER SERVERS",
		none = "No friends in other Capeline servers right now.",
		off = "Can't see other servers right now. Try again in a minute.",
		row = "%s", -- a friend's row: their display name
		count = "%d/%d here", -- the friend's server: players / max
		privateRow = "in a private server",
		fullRow = "server full",
		join = "JOIN",
		confirm = "Join %s in their server? You will leave this one.",
		confirmMission = "Join %s in their server? You will leave this one and your mission.",
		yes = "JOIN",
		no = "NO",
		alert = "%s just landed in another server. Join the fight?",
		alertJoin = "JOIN THE FIGHT",
		going = "JOINING YOUR FRIEND",
		goingBoss = "HEADING TO THE FIGHT",
		retry = "TRYING AGAIN (%d/%d)",
		arrived = "You joined %s's server",
		friendArrived = "%s joined you from another server",
		-- why a join stopped (TeleportRules reasons)
		why = {
			private = "That server is private.",
			full = "That server is full.",
			gone = "That server has closed.",
			stale = "Your friend moved on. Try again in a minute.",
			busy = "Finish your PvP fight first.",
			downed = "Get back up first.",
			wait = "One moment...",
			studio = "Joining other servers works in the live game only.",
			failed = "Couldn't join that server. Try again later.",
			unauthorized = "You can't join that server.",
			soon = "That place isn't open yet.",
		},
	},
}
