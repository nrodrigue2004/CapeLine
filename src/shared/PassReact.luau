--!strict
-- PassReact: how the city answers a hero going past fast (the mobility rework, nate 2026-12-25; Config.Fx.travel),
-- as pure rules, so the counts, the gaps and the caps are tested without a screen. Fx.TravelFx draws what it says.
-- * strength: 0 at `from` studs/s .. 1 at `full`
-- * dust: the puffs and litter for this beat, by speed, height over the ground and quality preset
-- * rattles / alarms: whether a wall or a car goes off now (fast enough, near enough, past its gap, under its cap)

local PassReact = {}

function PassReact.strength(T: any, speed: number): number
	return math.clamp((speed - T.from) / (T.full - T.from), 0, 1)
end

local function preset(T: any, name: string): any
	return T.presets[name] or T.presets.medium
end

-- puffs of dust and bits of litter for one beat (0, 0: too slow or too high)
function PassReact.dust(T: any, name: string, speed: number, height: number): (number, number)
	local k = PassReact.strength(T, speed)
	if k <= 0 or height > T.low then
		return 0, 0
	end
	local P = preset(T, name)
	local near = 1 - 0.6 * math.clamp(height / T.low, 0, 1)
	return math.max(1, math.floor(P.dust * k * near + 0.5)), math.floor(P.litter * k * near + 0.5)
end

function PassReact.rattles(T: any, speed: number, distance: number, sinceLast: number): boolean
	local R = T.rattle
	return speed >= R.speed and distance <= R.side and sinceLast >= R.gap
end

-- the glints off a rattling wall
function PassReact.glints(T: any, name: string, speed: number): number
	return math.floor(
		T.rattle.glint * preset(T, name).glint * (0.5 + 0.5 * PassReact.strength(T, speed)) + 0.5
	)
end

-- does a car `distance` away set its alarm off (roll: 0..1)? going: alarms already going
function PassReact.alarms(
	T: any,
	name: string,
	speed: number,
	distance: number,
	going: number,
	sinceLast: number,
	roll: number
): boolean
	local A = T.alarm
	return speed >= A.speed
		and distance <= A.radius
		and going < math.min(A.max, preset(T, name).alarms)
		and sinceLast >= A.gap
		and roll < A.chance
end

return PassReact
