--!strict
-- CrossTalk: talk between servers as pure rules (Everything Left 356; Config.Servers, ServerLink). Lune tests it.
-- * Messages are short strings of numbers joined by "|", never text a player typed or a name: the wire version,
--   the kind (1 a roster, 2 a news fact), the sender's place id and server id (a JobId, 36 hex digits and
--   dashes), whether it can be joined (open), its players and their max, then the kind's numbers: a roster's
--   user ids (comma-joined), a news fact's NewsPlan kind code, title and noun ids (the safe name system, 0 for
--   none) and its number. decode() refuses anything else (a bad field, a wrong version, too long).
-- * Quotas: sendCap() is our share of Roblox's per-server publish quota; a token bucket spends it. topicLoad()
--   says how many messages a minute every server together puts on a topic, to check against Roblox's per-topic
--   receive limit (a test does, for any number of servers).
-- * The book: the newest roster from each server, by user id. farFriends() lists a player's friends found in
--   other servers, with whether their server can be joined.

local CrossTalk = {}

CrossTalk.KIND = { roster = 1, news = 2 }

export type Header = {
	kind: number,
	place: number,
	job: string,
	open: boolean,
	count: number,
	max: number,
}

export type Roster = Header & { users: { number } }
export type News = Header & { k: number, t: number, n: number, a: number }

local MAX_ID = 2 ^ 53

-- A server id: Roblox's JobId (a GUID); ServerLink makes one of the same shape in Studio
function CrossTalk.jobOk(job: any): boolean
	return type(job) == "string" and #job == 36 and string.match(job, "^[%x%-]+$") ~= nil
end

local function int(v: number): string
	return string.format("%d", math.floor(v))
end

local function head(S: any, kind: number, h: any): string?
	if not CrossTalk.jobOk(h.job) then
		return nil
	end
	local place = math.floor(tonumber(h.place) or -1)
	local count = math.floor(tonumber(h.count) or -1)
	local max = math.floor(tonumber(h.max) or 0)
	if place < 0 or place > MAX_ID or count < 0 or count > 200 or max < 1 or max > 200 then
		return nil
	end
	return table.concat({
		int(S.version),
		int(kind),
		int(place),
		h.job,
		if h.open then "1" else "0",
		int(count),
		int(max),
	}, "|")
end

-- A roster: this server's user ids (at most roster.maxUsers; the rest are left off). nil: a bad header.
function CrossTalk.encodeRoster(S: any, r: any): string?
	local h = head(S, CrossTalk.KIND.roster, r)
	if not h then
		return nil
	end
	local ids = {}
	for _, u in r.users or {} do
		if #ids >= S.roster.maxUsers then
			break
		end
		if type(u) == "number" and u >= 1 and u <= MAX_ID and u == math.floor(u) then
			table.insert(ids, int(u))
		end
	end
	local out = h .. "|" .. table.concat(ids, ",")
	-- never over the size cap: drop ids from the end until it fits
	while #out > S.quota.maxBytes and #ids > 0 do
		table.remove(ids)
		out = h .. "|" .. table.concat(ids, ",")
	end
	return out
end

-- A news fact: NewsPlan kind code k, title and noun ids t and n (0: none), number a
function CrossTalk.encodeNews(S: any, f: any): string?
	local h = head(S, CrossTalk.KIND.news, f)
	if not h then
		return nil
	end
	local k, t, n, a = tonumber(f.k), tonumber(f.t) or 0, tonumber(f.n) or 0, tonumber(f.a) or 0
	if not k or k < 1 or k > 64 or t < 0 or t > 65535 or n < 0 or n > 65535 or math.abs(a) > 2 ^ 31 then
		return nil
	end
	return h .. "|" .. table.concat({ int(k), int(t), int(n), int(a) }, "|")
end

local function num(s: string?, lo: number, hi: number): number?
	if type(s) ~= "string" or not string.match(s, "^%-?%d+$") or #s > 17 then
		return nil
	end
	local v = tonumber(s)
	if not v or v < lo or v > hi then
		return nil
	end
	return v
end

-- Read a message (MessagingService's Data). nil for anything not exactly ours.
function CrossTalk.decode(S: any, data: any): any?
	if type(data) ~= "string" or #data > S.quota.maxBytes + 64 then
		return nil
	end
	local parts = string.split(data, "|")
	if #parts < 8 or num(parts[1], 0, 999) ~= S.version then
		return nil
	end
	local kind = num(parts[2], 1, 2)
	local place = num(parts[3], 0, MAX_ID)
	local job = parts[4]
	local open = num(parts[5], 0, 1)
	local count = num(parts[6], 0, 200)
	local max = num(parts[7], 1, 200)
	if not kind or not place or not CrossTalk.jobOk(job) or not open or not count or not max then
		return nil
	end
	local out: { [string]: any } =
		{ kind = kind, place = place, job = job, open = open == 1, count = count, max = max }
	if kind == CrossTalk.KIND.roster then
		if #parts ~= 8 then
			return nil
		end
		local users = {}
		if parts[8] ~= "" then
			for _, s in string.split(parts[8], ",") do
				local u = num(s, 1, MAX_ID)
				if not u or #users >= S.roster.maxUsers then
					return nil
				end
				table.insert(users, u)
			end
		end
		out.users = users
		return out
	end
	if #parts ~= 11 then
		return nil
	end
	local k, t, n, a =
		num(parts[8], 1, 64),
		num(parts[9], 0, 65535),
		num(parts[10], 0, 65535),
		num(parts[11], -2 ^ 31, 2 ^ 31)
	if not k or not t or not n or not a then
		return nil
	end
	out.k, out.t, out.n, out.a = k, t, n, a
	return out
end

---------------------------------------------------------------------------
-- Quotas
---------------------------------------------------------------------------

-- Messages this server may publish a minute (our share of Roblox's 150 + 60 x players)
function CrossTalk.sendCap(S: any, players: number): number
	local Q = S.quota
	return math.max(1, math.floor((Q.sendBase + Q.sendPerPlayer * math.max(0, players)) * Q.share))
end

-- Roblox's per-topic receive limit a minute for this many servers
function CrossTalk.topicCap(S: any, servers: number): number
	return S.quota.topicBase + S.quota.topicPerServer * servers
end

-- The most messages a minute all servers together put on a topic ("roster" or "news")
function CrossTalk.topicLoad(S: any, topic: string, servers: number): number
	if topic == "roster" then
		return servers * 60 / S.roster.every
	end
	return servers * S.news.perMinute
end

-- Subscriptions this server holds against Roblox's 5 + 2 x players (with no players: the base)
function CrossTalk.subsOk(S: any, players: number): boolean
	local n = 0
	for _ in S.topics do
		n += 1
	end
	return n <= S.quota.subsBase + S.quota.subsPerPlayer * math.max(0, players)
end

export type Bucket = { tokens: number, at: number }

function CrossTalk.bucket(perMinute: number, now: number): Bucket
	return { tokens = perMinute, at = now }
end

-- Spend one token (refilled at perMinute a minute, up to perMinute). False: over the budget, don't send.
function CrossTalk.take(b: Bucket, perMinute: number, now: number): boolean
	b.tokens = math.min(perMinute, b.tokens + math.max(0, now - b.at) * perMinute / 60)
	b.at = now
	if b.tokens < 1 then
		return false
	end
	b.tokens -= 1
	return true
end

---------------------------------------------------------------------------
-- The book: who is in which other server
---------------------------------------------------------------------------

export type Book = { servers: { [string]: any }, users: { [number]: string } }

function CrossTalk.book(): Book
	return { servers = {}, users = {} }
end

local function drop(book: Book, job: string)
	local s = book.servers[job]
	if not s then
		return
	end
	for _, u in s.users do
		if book.users[u] == job then
			book.users[u] = nil
		end
	end
	book.servers[job] = nil
end

-- Take a decoded roster (from another server; selfJob's own are skipped)
function CrossTalk.see(book: Book, r: any, now: number, selfJob: string?)
	if r.kind ~= CrossTalk.KIND.roster or r.job == selfJob then
		return
	end
	drop(book, r.job)
	book.servers[r.job] = {
		job = r.job,
		place = r.place,
		open = r.open,
		count = r.count,
		max = r.max,
		users = r.users,
		at = now,
	}
	for _, u in r.users do
		book.users[u] = r.job
	end
end

-- A server's latest numbers from any message (a news fact also says it is alive and how full it is)
function CrossTalk.touch(book: Book, h: any, now: number)
	local s = book.servers[h.job]
	if s then
		s.open, s.count, s.max, s.at = h.open, h.count, h.max, now
	end
end

-- Forget servers not heard from in `stale` s
function CrossTalk.expire(book: Book, now: number, stale: number)
	local gone = {}
	for job, s in book.servers do
		if now - s.at > stale then
			table.insert(gone, job)
		end
	end
	for _, job in gone do
		drop(book, job)
	end
end

-- The server a user is in, if the book knows one
function CrossTalk.where(book: Book, userId: number): any?
	local job = book.users[userId]
	return job and book.servers[job] or nil
end

-- Can this server be joined with `room` free slots? (open, not full) Returns ok and a reason key.
function CrossTalk.joinable(s: any?, room: number): (boolean, string?)
	if not s then
		return false, "stale"
	end
	if not s.open then
		return false, "private"
	end
	if s.max - s.count < room then
		return false, "full"
	end
	return true, nil
end

-- A player's friends in other servers: friends = { [userId] = display name }. Rows sorted by name:
-- { u, name, state = "open" | "private" | "full", count, max }
function CrossTalk.farFriends(book: Book, friends: { [number]: string }, room: number): { any }
	local out = {}
	for u, name in friends do
		local s = CrossTalk.where(book, u)
		if s then
			local ok, why = CrossTalk.joinable(s, room)
			table.insert(out, {
				u = u,
				name = name,
				state = if ok then "open" else (why or "private"),
				count = s.count,
				max = s.max,
			})
		end
	end
	table.sort(out, function(a, b)
		if a.state ~= b.state then
			return a.state == "open"
		end
		return a.name < b.name
	end)
	return out
end

return CrossTalk
