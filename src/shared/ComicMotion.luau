--!strict
-- ComicMotion: one comic panel's motion at a moment (EL 826, nate 2026-11-22: "I do like animated comic panels"),
-- as plain numbers for Ui.CinemaHud: the picture's zoom and drift (a slow push-in, each panel drifting its own
-- way), how many caption letters show (typed on) and the sound word's pop and wobble. Pure, so Lune tests it.
local ComicMotion = {}

export type Motion = { zoom: number, x: number, y: number, chars: number, word: number, wobble: number }

-- the drift directions panels take in turn (as shares of `pan`): across, up, down-left, the other way
local WAYS = { { 1, 0 }, { 0, -1 }, { -0.7, 0.7 }, { -1, 0 }, { 0.6, 0.8 } }

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function backOut(k: number): number
	local c1, c3 = 1.70158, 2.70158
	return 1 + c3 * (k - 1) ^ 3 + c1 * (k - 1) ^ 2
end

-- M: Config.Cinema.comic.motion; p: the panel ({ at, caption, word, move? }); i: its place on the page; nextAt: when
-- the next panel lands (nil for the last)
function ComicMotion.at(M: any, p: any, i: number, t: number, nextAt: number?): Motion
	local age = t - (p.at or 0)
	local hold = M.hold
	if nextAt then
		hold = math.max(hold, nextAt - (p.at or 0) + 2)
	end
	local k = smooth(age / hold)
	local mv = p.move
	local z0, z1 = M.zoom[1], M.zoom[2]
	local wx, wy
	if mv then
		wx, wy = mv[1] or 0, mv[2] or 0
		z1 = mv[3] or z1
	else
		local w = WAYS[(i - 1) % #WAYS + 1]
		wx, wy = w[1], w[2]
	end
	local zoom = z0 + (z1 - z0) * k
	-- the drift never shows the panel's edge: it stays inside the picture's extra margin
	local room = (zoom - 1) / 2
	local x = math.clamp(wx * M.pan * (k - 0.5) * 2, -room, room)
	local y = math.clamp(wy * M.pan * (k - 0.5) * 2, -room, room)
	local n = utf8.len(p.caption or "") or 0
	local chars = math.floor(math.max(0, age) * M.type)
	if chars >= n then
		chars = -1 -- all of it
	end
	local word, wobble = 0, 0
	if p.word then
		local wa = age - M.wordAt
		if wa >= 0 then
			word = if wa < M.wordPop then math.max(0.01, backOut(wa / M.wordPop)) else 1
			wobble = math.sin(wa * 2.2) * M.wobble * math.exp(-wa * 0.4)
		end
	end
	return { zoom = zoom, x = x, y = y, chars = chars, word = word, wobble = wobble }
end

return ComicMotion
