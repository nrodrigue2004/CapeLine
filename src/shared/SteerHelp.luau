--!strict
-- SteerHelp: the gentle steering help round buildings on touch (the mobility rework, nate 2026-12-25;
-- Config.Move.momentum.steer). Pure: CameraController casts and turns the view by what it says, so every pick (whose
-- moves all follow the camera) goes round with it.
-- * want: how hard to turn, -1 (left) .. 1 (right), for a hero going (dx, dz) at `speed` along the ground plane.
--   ray(yaw degrees, reach) answers how far that way is open (nil: open to the end) and, for a hit, how square the
--   wall is to that way (0 along it .. 1 head-on).
-- * 0 when the way ahead is open, when it is slow, or when the wall ahead is met square on: that is a smash, a climb or
--   a wall run the player means.

local SteerHelp = {}

function SteerHelp.reach(S: any, speed: number): number
	return math.clamp(speed * S.look, S.near, S.far)
end

function SteerHelp.want(S: any, speed: number, ray: (number, number) -> (number?, number)): number
	if speed < S.from then
		return 0
	end
	local reach = SteerHelp.reach(S, speed)
	local gap, square = ray(0, reach)
	if not gap or square >= S.square then
		return 0
	end
	-- the first way open that is nearest to straight on; none all open: the one open farthest
	local best, bestGap = 0, gap
	for _, yaw in S.yaws do
		local g = ray(yaw, reach)
		if not g then
			best, bestGap = yaw, reach
			break
		elseif g > bestGap * 1.15 then
			best, bestGap = yaw, g
		end
	end
	if best == 0 then
		return 0
	end
	-- the nearer the wall, the harder the turn
	local near = 1 - math.clamp(gap / reach, 0, 1)
	return (if best > 0 then 1 else -1) * math.clamp(0.35 + near * 0.65, 0, 1)
end

return SteerHelp
