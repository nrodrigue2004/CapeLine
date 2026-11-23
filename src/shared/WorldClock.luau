--!strict
-- WorldClock: the shared day and night (spec: World clock "24 minutes per cycle (16 day, 3 dusk, 4 night,
-- 1 dawn)"). One server clock: every client gets the server's cycle start (World.Clock on join and every
-- 60 s) and works out the time itself. Night lets villain-side incidents and contracts spawn 30% more often;
-- no gameplay is locked to night.

local WorldClock = {}

-- Where in the cycle a time is: "day", "dusk", "night" or "dawn", and how far through that part (0 to 1)
function WorldClock.phase(cfg: any, t: number): (string, number)
	local c = t % cfg.cycle
	if c < cfg.day then
		return "day", c / cfg.day
	end
	c -= cfg.day
	if c < cfg.dusk then
		return "dusk", c / cfg.dusk
	end
	c -= cfg.dusk
	if c < cfg.night then
		return "night", c / cfg.night
	end
	c -= cfg.night
	return "dawn", math.min(1, c / cfg.dawn)
end

-- Lighting.ClockTime (hours) for a time: day runs 7:00 to 17:00, dusk to 19:30, night to 4:30, dawn to 7:00
local SPANS = {
	day = { 7, 17 },
	dusk = { 17, 19.5 },
	night = { 19.5, 28.5 },
	dawn = { 4.5, 7 },
}
function WorldClock.clockTime(cfg: any, t: number): number
	local name, f = WorldClock.phase(cfg, t)
	local s = SPANS[name]
	return (s[1] + (s[2] - s[1]) * f) % 24
end

-- The time-of-day light at a ClockTime (Config.World.light.keys, sorted by `at`, wrapping past midnight): each
-- field eased smoothly between the two keys around it. Returns { ambient, shift, tint } as 0-255 triples and
-- { rays, haze } as numbers (0 when a key leaves them out).
local function smooth(f: number): number
	return f * f * (3 - 2 * f)
end
function WorldClock.lightKey(keys: { any }, clockTime: number): { [string]: any }
	local n = #keys
	local h = clockTime % 24
	local a, b = keys[n], keys[1]
	local span = (b.at - a.at) % 24
	local into = (h - a.at) % 24
	for i = 1, n do
		local k, nx = keys[i], keys[i % n + 1]
		local sp = (nx.at - k.at) % 24
		local off = (h - k.at) % 24
		if sp > 0 and off < sp then
			a, b, span, into = k, nx, sp, off
			break
		end
	end
	local f = if span > 0 then smooth(math.clamp(into / span, 0, 1)) else 0
	local out = {}
	for _, field in { "ambient", "shift", "tint" } do
		local x, y = a[field], b[field]
		out[field] = { x[1] + (y[1] - x[1]) * f, x[2] + (y[2] - x[2]) * f, x[3] + (y[3] - x[3]) * f }
	end
	for _, field in { "rays", "haze", "bloom", "glow" } do
		local x, y = a[field] or 0, b[field] or 0
		out[field] = x + (y - x) * f
	end
	return out
end

function WorldClock.isNight(cfg: any, t: number): boolean
	return (WorldClock.phase(cfg, t)) == "night"
end

-- Lamps and neon glow from dusk to dawn
function WorldClock.lampsOn(cfg: any, t: number): boolean
	local name = WorldClock.phase(cfg, t)
	return name ~= "day"
end

return WorldClock
