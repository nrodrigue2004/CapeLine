--!strict
-- StealthRules: the stealth rules as plain maths (nate, 2026-11-21, Config.Stealth): how well a robot sees a quiet
-- hero (its cone, the dark, shade, sneaking, the Rogue's cloak, cover), the shade test, the takedown's checks and
-- damage share, the cloak's look per viewer (PvP fairness) and the quiet routes' shadow pools. No Roblox instances:
-- Shared.EnemySim, StealthService, the device and the Lune tests all use it.

local StealthRules = {}

export type Eye = { x: number, y: number, z: number, yaw: number, cfg: any? }
export type Seen = {
	x: number,
	y: number,
	z: number,
	vis: number?, -- the hero's visibility multiplier (StealthRules.visibility), 1 when nil
	cloak: boolean?,
}

-- yaw 0 faces -Z (Roblox's forward), as in EnemySim
local function yawDir(yaw: number): (number, number)
	return -math.sin(yaw), -math.cos(yaw)
end
StealthRules.yawDir = yawDir

-- How visible a hero is to robots (1 a hero standing in the light): sneaking, shade and the cloak multiply
function StealthRules.visibility(S: any, sneak: boolean?, shade: boolean?, cloak: boolean?): number
	local v = 1
	if sneak then
		v *= S.sneak.sight
	end
	if shade then
		v *= S.dark.shade
	end
	if cloak then
		v *= S.rogue.cloak.sight
	end
	return v
end

-- How dark it is (0 day, 1 full night) for a WorldClock phase and how far through it
function StealthRules.darkness(phase: string, f: number): number
	if phase == "night" then
		return 1
	elseif phase == "dusk" then
		return math.clamp(f, 0, 1)
	elseif phase == "dawn" then
		return 1 - math.clamp(f, 0, 1)
	end
	return 0
end

-- Is the sight line from (ax, ay, az) to (bx, by, bz) blocked? cover(x, z, y) answers the roof or box height there
-- for an asker at height y (EnemySim's heightAt); samples every coverStep studs, leaving the ends alone
function StealthRules.blocked(
	S: any,
	cover: ((number, number, number) -> number)?,
	ax: number,
	ay: number,
	az: number,
	bx: number,
	by: number,
	bz: number
): boolean
	if not cover then
		return false
	end
	local dx, dz = bx - ax, bz - az
	local flat = math.sqrt(dx * dx + dz * dz)
	local step = S.sight.coverStep
	if flat <= step * 1.5 then
		return false
	end
	local n = math.floor(flat / step)
	for i = 1, n - 1 do
		local t = i / n
		local y = ay + (by - ay) * t
		if cover(ax + dx * t, az + dz * t, y) > y + S.sight.coverSlack then
			return true
		end
	end
	return false
end

-- (polish pass 35) Is the flat offset (dx, dz) from a robot facing `yaw` inside its back arc: within
-- takedown.behind degrees of straight behind it (the same arc a takedown is made from)?
function StealthRules.inBackArc(S: any, yaw: number, dx: number, dz: number, flat: number?): boolean
	local l = flat or math.sqrt(dx * dx + dz * dz)
	if l < 1e-3 then
		return false
	end
	local fx, fz = yawDir(yaw)
	return -(fx * dx + fz * dz) / l >= math.cos(math.rad(S.takedown.behind))
end

-- Suspicion a second a robot gets from seeing a quiet hero (0: it does not see it). dark: 0 day to 1 night.
-- In the cone (halfAngle either side, not too far above the eye) out to the range shortened by the hero's
-- visibility and the dark; very close beside or behind it is sensed slowly (peripheral); touch range always;
-- a building or pocket box between them blocks it.
function StealthRules.sightRate(
	S: any,
	e: Eye,
	h: Seen,
	dark: number?,
	cover: ((number, number, number) -> number)?
): number
	local G = S.sight
	local ex, ey, ez = e.x, e.y + G.eye, e.z
	local hx, hy, hz = h.x, h.y + G.chest - 2.5, h.z -- h.y is the hero's root (2.5 over its feet's centre)
	local dx, dy, dz = hx - ex, hy - ey, hz - ez
	local flat = math.sqrt(dx * dx + dz * dz)
	local d = math.sqrt(flat * flat + dy * dy)
	if h.cloak then
		-- the cloak: only a bump (body to body)
		local by = h.y - e.y
		return if math.sqrt(flat * flat + by * by) <= S.rogue.cloak.bump then G.rateNear else 0
	end
	if d <= G.touch then
		return G.rateNear
	end
	local base = (e.cfg and e.cfg.sight) or G.range
	local range = base * (h.vis or 1) * (1 - S.dark.night * math.clamp(dark or 0, 0, 1))
	if d > range then
		return 0
	end
	local rate = G.rate + (G.rateNear - G.rate) * (1 - d / range)
	local inCone = true
	if flat > 0.5 then
		local fx, fz = yawDir(e.yaw)
		local cos = (fx * dx + fz * dz) / flat
		inCone = cos >= math.cos(math.rad(G.halfAngle))
	end
	if inCone and dy > 0 and dy / math.max(flat, 0.5) > math.tan(math.rad(G.upAngle)) then
		inCone = false -- robots do not look up
	end
	if not inCone then
		if d > range * G.peripheral then
			return 0
		end
		-- (polish pass 35) its back arc (the takedown's, Config.Stealth.takedown.behind) senses nothing short of touch:
		-- a sneak up behind a robot got 0.1 s at takedown reach before the "?" took the prompt away
		if flat > 0.5 and StealthRules.inBackArc(S, e.yaw, dx, dz, flat) then
			return 0
		end
		rate *= G.peripheralRate
	end
	if StealthRules.blocked(S, cover, ex, ey, ez, hx, hy, hz) then
		return 0
	end
	return rate
end

-- The direction toward the sun at a clock time in hours (WorldClock.clockTime): up from the east at 6:00, highest
-- (sunElev degrees past the zenith's side, a little to the south) at noon, down in the west at 18:00; below the
-- horizon at night (y <= 0). An approximation of Roblox's sky for the shade test (the server has no ClockTime).
function StealthRules.sunDir(S: any, hours: number): (number, number, number)
	local a = (hours - 6) / 12 * math.pi
	local high = math.rad(90 - S.dark.sunElev / 2) -- the noon sun's height
	local y = math.sin(a) * math.sin(high)
	local x = math.cos(a)
	local z = 0.35
	local l = math.sqrt(x * x + y * y + z * z)
	return x / l, y / l, z / l
end

-- Is a hero at (x, y, z) in shade? heightAt(x, z, y): roof heights; sun: the direction toward the sun (y up);
-- ceiling: a roof over the hero (a tunnel, a room) counts as shade
function StealthRules.shaded(
	S: any,
	heightAt: (number, number, number) -> number,
	x: number,
	y: number,
	z: number,
	sunX: number,
	sunY: number,
	sunZ: number,
	ceiling: number?
): boolean
	if ceiling then
		return true
	end
	local flat = math.sqrt(sunX * sunX + sunZ * sunZ)
	if sunY <= 0.02 then
		return true -- the sun is down: everything is in shadow (the night's own dark counts too)
	end
	local ux, uz = 0, -1
	if flat > 1e-3 then
		ux, uz = sunX / flat, sunZ / flat
	end
	local slope = if flat > 1e-3 then sunY / flat else math.tan(math.rad(S.dark.sunElev))
	local feet = y - 2.5
	for _, s in S.dark.sunSteps do
		local top = heightAt(x + ux * s, z + uz * s, feet + 40)
		if top - feet > s * slope + 1 then
			return true
		end
	end
	return false
end

export type Robot = {
	x: number,
	y: number,
	z: number,
	yaw: number,
	aware: number?,
	target: number?,
	state: number?,
	alive: boolean?,
	cfg: any?,
	untouchable: boolean?,
	scripted: boolean?,
	disguised: boolean?,
	launch: any?,
	held: number?,
	boss: boolean?, -- a mission's boss robot
}

-- May a hero at (x, y, z) take this robot down now? ok, then how ("behind" or "above") or why not
-- ("aware", "boss", "far", "front", "busy")
function StealthRules.canTakedown(
	S: any,
	x: number,
	y: number,
	z: number,
	e: Robot,
	slack: number?
): (boolean, string)
	local T = S.takedown
	local cfg = e.cfg or {}
	if e.alive == false or e.untouchable or e.scripted or e.disguised or e.launch or e.held then
		return false, "busy"
	end
	if e.boss or cfg.miniBoss or cfg.boss or cfg.fake or cfg.twin then
		return false, "boss"
	end
	-- (polish pass 35) an unaware robot only, as the device's prompt shows it (no "?"): the server took a "?" robot
	-- too, so a changed client could chain takedowns through the robots a takedown's thud had just turned to look
	if (e.aware or 0) >= 1 or e.target ~= nil then
		return false, "aware"
	end
	local dx, dz = x - e.x, z - e.z
	local flat = math.sqrt(dx * dx + dz * dz)
	local up = y - e.y
	local extra = slack or 0
	if up >= T.above and flat <= T.aboveRange + extra and up <= T.aboveRange * 2 + extra then
		return true, "above"
	end
	if math.sqrt(flat * flat + up * up) > T.range + extra then
		return false, "far"
	end
	if flat < 0.5 then
		return true, "behind"
	end
	local fx, fz = yawDir(e.yaw)
	-- behind: the hero is on the robot's back side, within `behind` degrees of straight behind
	local cos = -(fx * dx + fz * dz) / flat
	if cos >= math.cos(math.rad(T.behind)) then
		return true, "behind"
	end
	return false, "front"
end

-- The share of its max health a takedown takes (>= 1: down at once), nil: never (mini-bosses, bosses)
function StealthRules.takedownShare(S: any, cfg: any, rogue: boolean?): number?
	if cfg and (cfg.miniBoss or cfg.boss or cfg.fake or cfg.twin) then
		return nil
	end
	if cfg and cfg.elite then
		return if rogue then S.takedown.rogueEliteShare else S.takedown.eliteShare
	end
	return 1
end

-- (polish pass 35) The hit a takedown deals (EnemyService.damage with no `from`, so a guard or a Shield Bearer's
-- cover never takes it: the blow lands on its back panel), for a share from takedownShare: a kill is enough for its
-- whole health through its mitigation; an elite's share of its max health the same way
function StealthRules.takedownAmount(cfg: any, health: number, maxHealth: number, share: number): number
	local through = math.max(0.05, 1 - ((cfg and cfg.mitigation) or 0))
	if share >= 1 then
		return health / through + 1
	end
	return maxHealth * share / through
end

-- (polish pass 35) Is a sneaking hero moving at a sneak's pace (the server's check; Config.Stealth.sneak.pace)?
-- flat: its flat speed over sneak.paceWindow s; walk: its own walk speed now (the sneak's scale and its buffs in)
function StealthRules.sneakPace(S: any, flat: number, walk: number): boolean
	local N = S.sneak
	return flat <= walk * (N.pace or math.huge) + (N.paceFlat or 0)
end

-- (polish pass 35) When a cloak started at cloakAt ends for a hero now flagged or not: flagged mid-cloak (the
-- Crater's warning ran out, the PVP button), it ends at most cloak.pvpTime after it started
function StealthRules.cloakEnd(S: any, cloakAt: number, cloakUntil: number, flagged: boolean?): number
	if flagged then
		return math.min(cloakUntil, cloakAt + S.rogue.cloak.pvpTime)
	end
	return cloakUntil
end

-- (polish pass 35) May a flagged enemy's auto-aim or lock-on take this hero? Not while cloaked past the shimmer's
-- range (where every device draws it near see-through): a phone's or pad's auto-aim found a cloaked hero anywhere
-- while a mouse had to find it by eye
function StealthRules.aimable(S: any, cloaked: boolean?, dist: number): boolean
	return not cloaked or dist <= S.rogue.cloak.shimmer
end

-- How long the Rogue's cloak lasts (shorter for a hero flagged for PvP)
function StealthRules.cloakTime(S: any, flagged: boolean?): number
	local C = S.rogue.cloak
	return if flagged then C.pvpTime else C.time
end

-- How see-through a cloaked hero is drawn for one viewer (0 solid, 1 gone): yourself, a squadmate, a flagged enemy
-- near (the shimmer) or far, or anyone else. A flagged viewer always sees a flagged enemy's shimmer up close.
function StealthRules.cloakAlpha(
	S: any,
	viewer: { self: boolean?, ally: boolean?, enemy: boolean?, dist: number? }
): number
	local C = S.rogue.cloak
	if viewer.self then
		return C.alphaSelf
	elseif viewer.ally then
		return C.alphaAlly
	elseif viewer.enemy then
		return if (viewer.dist or math.huge) <= C.shimmer then C.alphaNear else C.alphaFar
	end
	return C.alphaOther
end

-- The noise radius a hero's act makes (sneaking hushes landings)
function StealthRules.noise(S: any, kind: string, sneaking: boolean?): number
	local r = S.noise[kind] or 0
	if sneaking and kind == "landing" then
		r *= S.sneak.hush
	end
	return r
end

-- The meter's state for a hero: 0 hidden, 1 watched (a robot is suspicious of it), 2 seen (a robot is on it)
function StealthRules.meterState(S: any, sus: number, alerted: boolean): number
	if alerted or sus >= S.awareness.alerted then
		return 2
	elseif sus >= S.awareness.suspicious * 0.5 then
		return 1
	end
	return 0
end

-- The quiet route's shadow pools for a mission layout: beside each point of the route's list, pushed `push` studs
-- away from the layout's centre along the point's main axis (negative: toward it) and `back` studs along the other
-- axis. layout: { lists, cx?, cz? } (a map site's lists have no centre: their mean stands in)
function StealthRules.routeSpots(def: any, layout: any): { { number } }
	local list = layout and layout.lists and layout.lists[def.list]
	local out = {}
	if not list or #list == 0 then
		return out
	end
	local cx, cz = layout.cx, layout.cz
	if not cx or not cz then
		local sx, sz = 0, 0
		for _, p in list do
			sx += p[1]
			sz += p[3]
		end
		cx, cz = sx / #list, sz / #list
	end
	for _, p in list do
		local ox, oz = p[1] - cx, p[3] - cz
		local x, z = p[1], p[3]
		if math.abs(ox) >= math.abs(oz) then
			local s = if ox >= 0 then 1 else -1
			x += s * def.push
			z += def.back
		else
			local s = if oz >= 0 then 1 else -1
			z += s * def.push
			x += def.back
		end
		table.insert(out, { x, p[2], z, def.r })
	end
	return out
end

-- Is (x, z) inside one of these pools?
function StealthRules.inSpots(spots: { { number } }?, x: number, z: number): boolean
	if not spots then
		return false
	end
	for _, s in spots do
		local dx, dz = x - s[1], z - s[3]
		if dx * dx + dz * dz <= s[4] * s[4] then
			return true
		end
	end
	return false
end

return StealthRules
