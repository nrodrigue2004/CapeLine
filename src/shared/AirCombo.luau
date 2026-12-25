--!strict
-- AirCombo: chase a launched robot up, keep it there, spike it into the street (nate's overhaul doc 3D, 2026-12-25: "Air
-- juggling: launch someone, fly up after them, spike them into the street"). Pure: the server (BrawlService,
-- CombatService), the device (BrawlClient) and the tests share it. Numbers in Config.Brawl.air.
-- It works with every mobility pick: the follow is one short arc to the robot whatever the hero moves with, and every hit
-- landed in the air holds the hero up a beat too (inside a budget an air time), so nobody drops out of their own combo.

local AirCombo = {}

export type P = { x: number, y: number, z: number }

-- May a hero at `h` go up after a robot at `r`? ground: the floor under the robot; launchedAt: when it was thrown
function AirCombo.canFollow(
	A: any,
	h: P,
	r: P,
	ground: number,
	launchedAt: number?,
	now: number,
	slack: number?
): boolean
	if not launchedAt or now - launchedAt > A.followWindow + (slack or 0) then
		return false
	end
	if r.y - ground < A.minUp then
		return false
	end
	local dx, dy, dz = r.x - h.x, r.y - h.y, r.z - h.z
	local d = math.sqrt(dx * dx + dy * dy + dz * dz)
	return d <= A.followReach + (slack or 0) * 20 and d > A.stop
end

-- Where the hero stops: `stop` studs short of it, on the hero's side, level with it
function AirCombo.meet(A: any, h: P, r: P): P
	local dx, dz = h.x - r.x, h.z - r.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 0.5 then
		dx, dz, d = 0, 1, 1
	end
	return { x = r.x + dx / d * A.stop, y = r.y, z = r.z + dz / d * A.stop }
end

-- The nth pop's lift in an air combo (1 first), or nil: it has been up long enough, the next hit spikes it
function AirCombo.pop(A: any, n: number): number?
	return A.lift[n]
end

export type Hang = { used: number, at: number }
-- How long a hit in the air holds the hero up now (0: the budget is spent). grounded: it touched down since
function AirCombo.hang(A: any, h: Hang, now: number, grounded: boolean): number
	if grounded then
		h.used = 0
	end
	local t = math.min(A.hang, A.maxHang - h.used)
	if t <= 0.05 or now - h.at < A.every then
		return 0
	end
	h.used += t
	h.at = now
	return t
end

return AirCombo
