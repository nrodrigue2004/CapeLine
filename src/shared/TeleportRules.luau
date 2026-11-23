--!strict
-- TeleportRules: the teleport helper's rules, pure (Everything Left 357, 501; Config.Places.teleport, TeleportHub).
-- * placeId(Config, key, here): a place's id from Config.Places.places (0: not published yet). Brightharbor with
--   no id set is this place.
-- * after(Config, result, tries): what a failed hop does next: "retry" after a wait, or "stop" with a reason key
--   (Config.Servers.text.why). Only Roblox's passing failures retry (Failure, Flooded); a full, closed or
--   private server stops at once.
-- * canLeave(hero state): a hero may not hop out of a PvP fight (combat logging) or while Downed.
-- * party(leader, mates, cap): who hops with a squad leader: the leader first, then squadmates nearby, up to cap.

local TeleportRules = {}

function TeleportRules.placeId(Config: any, key: string, here: number?): number
	local p = Config.Places.places[key]
	local id = if p then p.placeId or 0 else 0
	if id == 0 and key == "Brightharbor" then
		return here or 0
	end
	return id
end

-- Enum.TeleportResult names to our reason keys
local STOP = {
	GameFull = "full",
	GameEnded = "gone",
	GameNotFound = "gone",
	Unauthorized = "unauthorized",
}

-- After a failed hop (result: the Enum.TeleportResult name; tries: the tries made so far, 1 = the first)
function TeleportRules.after(Config: any, result: string, tries: number): (string, any)
	local T = Config.Places.teleport
	if result == "IsTeleporting" then
		return "wait", nil
	end
	if STOP[result] then
		return "stop", STOP[result]
	end
	if table.find(T.retryOn, result) and tries <= T.retries then
		return "retry", T.backoff[math.min(tries, #T.backoff)]
	end
	return "stop", "failed"
end

-- May this hero hop now? (inPvp: in a PvP fight within the combat log window; downed)
function TeleportRules.canLeave(inPvp: boolean, downed: boolean): (boolean, string?)
	if inPvp then
		return false, "busy"
	end
	if downed then
		return false, "downed"
	end
	return true, nil
end

-- A squad hop's group: the leader, then mates within `near` studs (dist(mate) gives it; nil: unknown, left out)
function TeleportRules.party<P>(leader: P, mates: { P }, cap: number, near: number, dist: (P) -> number?): { P }
	local out = { leader }
	for _, m in mates do
		if #out >= cap then
			break
		end
		local d = dist(m)
		if m ~= leader and d and d <= near then
			table.insert(out, m)
		end
	end
	return out
end

-- The teleport data a join carries ({ j = 1, f = the friend's user id } or { j = 2 } for a boss alert):
-- numbers only. read() takes it back on arrival (nil for anything else).
function TeleportRules.data(kind: number, friend: number?): { [string]: number }
	return { j = kind, f = friend or 0 }
end

function TeleportRules.read(d: any): (number?, number?)
	if type(d) ~= "table" then
		return nil, nil
	end
	local j, f = d.j, d.f
	if (j ~= 1 and j ~= 2) or type(f) ~= "number" or f < 0 or f > 2 ^ 53 or f ~= math.floor(f) then
		return nil, nil
	end
	return j, f
end

return TeleportRules
