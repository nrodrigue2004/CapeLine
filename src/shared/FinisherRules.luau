--!strict
-- FinisherRules: the finisher by what is next to you (nate's overhaul doc 3D, 2026-12-25: "Finishers that use what's
-- nearby (a wall, a car, a ledge each gives a different one)"). Pure: the device picks the prompt's word with the same
-- rules the server checks. Numbers in Config.Brawl.finish.
-- * can(F, cfg, share, ...): is this robot ready for one? An elite, a Brute or any strong robot nearly beaten; never a
--   mini-boss, a boss, a famous fake, an enemy hero or a script's robot (their ends are their own scenes)
-- * pick(F, env): which one: in the air, by a lamp post, a car, a wall, a ledge, or in the open, in that order

local FinisherRules = {}

export type Env = {
	air: boolean?, -- the robot (or the hero) is up in the air
	lamp: number?, -- studs from the robot to the nearest lamp post still standing
	car: number?, -- to the nearest free car
	wall: number?, -- to a building's wall
	ledge: number?, -- to a drop of `ledge.drop` studs or more
}

function FinisherRules.strong(F: any, cfg: any): boolean
	if not cfg or cfg.miniBoss or cfg.boss or cfg.fake or cfg.twin or cfg.travel then
		return false
	end
	local body = cfg.body
	if not body or body.small or body.creature then
		return false
	end
	return cfg.elite == true or (cfg.hp or 0) >= F.strongHp
end

-- health: its share left. dist: studs to the hero. air: it is in the air
function FinisherRules.can(
	F: any,
	cfg: any,
	health: number,
	dist: number,
	air: boolean?,
	slack: number?
): boolean
	if health <= 0 or health > F.below or not FinisherRules.strong(F, cfg) then
		return false
	end
	return dist <= (if air then F.airReach else F.reach) + (slack or 0)
end

function FinisherRules.pick(F: any, env: Env): string
	local K = F.kinds
	if env.air then
		return "air"
	end
	for _, id in F.order do
		local d = (env :: any)[id]
		if type(d) == "number" and d <= (K[id].near or 0) then
			return id
		end
	end
	return "open"
end

-- Where both stand through a finisher: the robot's spot `t` (0..1) along it, from its start toward its end, and the
-- hero's beside it. The server moves the robot by it; the devices pose the same path
export type Stage = {
	kind: string,
	x: number, -- the robot's start (its middle)
	y: number,
	z: number,
	tx: number, -- where it ends (the wall, the car, the pole, the ground)
	ty: number,
	tz: number,
}
function FinisherRules.at(F: any, s: Stage, u: number): (number, number, number)
	u = math.clamp(u, 0, 1)
	local hit = F.kinds[s.kind].hitAt
	if s.kind == "open" then
		-- lifted off its feet, then torn apart where it hangs
		local k = math.clamp(u / hit, 0, 1)
		return s.x, s.y + 2.2 * math.sin(k * math.pi / 2), s.z
	end
	-- held for the first part, then into what is there at the blow
	local k = math.clamp((u - hit * 0.55) / (hit * 0.45), 0, 1)
	k = k * k
	local lift = if s.kind == "air" then 0 else 2.6 * math.sin(math.min(1, u / hit) * math.pi)
	return s.x + (s.tx - s.x) * k, s.y + (s.ty - s.y) * k + lift, s.z + (s.tz - s.z) * k
end

return FinisherRules
