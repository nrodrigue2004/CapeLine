--!strict
-- RideMath: car and tram surfing and the hero carry as pure rules (nate, 2026-11-23, Everything Left 879, the rest
-- of his movement list; Config.Move.feel.surf and .carry). RideService (server) and Controllers.RideClient (every
-- device) run the same sums, and Lune tests them. Positions on a vehicle are in its own frame: x across, y up from
-- its root, z along (Roblox's: the nose at -z).
-- Surfing:
-- * surfPick: may this mobility pick surf at all (Config `picks`)
-- * catches: do feet at a local spot land on a roof of half size (hx, hz) at roof height ry, falling at vy
-- * clampRoof: keep a rider's feet inside the roof (its edge less `inset`)
-- * holds: does a rider keep its footing through the vehicle's acceleration (standing or crouched)
-- * jumpOff / throwOff: the velocity leaving a vehicle (its velocity kept, the stick's push, the hop up)
-- * grantCap: the speed the server allows a rider (the vehicle's most and the jump off)
-- * overLane: the server's check for a traffic rider: over a road lane's middle at roof height
-- * overRoof: the server's check for a rider of a tagged vehicle: over its footprint (lag grown) near its roof
-- Carrying:
-- * canCarry: the ask's rules (flying, squadmates, reach, both free, PvP flags alike, nobody Downed or stunned)
-- * dropWhy: why a carry ends now (nil while it goes on)
-- * leashOk: is the carried hero near where the carrier was in the lag window
-- * carryCap: the speed the server allows the carried hero

local RideMath = {}

local function len2(x: number, z: number): number
	return math.sqrt(x * x + z * z)
end

---------------------------------------------------------------------------
-- Surfing
---------------------------------------------------------------------------

function RideMath.surfPick(S: any, pick: string?): boolean
	for _, p in S.picks do
		if p == pick then
			return true
		end
	end
	return false
end

-- Feet at (lx, ly, lz) in the vehicle's frame over a roof of half size hx, hz at height roofY, moving down at
-- fall studs a second (positive is down): do they catch it?
function RideMath.catches(
	S: any,
	lx: number,
	ly: number,
	lz: number,
	hx: number,
	hz: number,
	roofY: number,
	fall: number
): boolean
	if fall > S.maxFall then
		return false
	end
	local up = ly - roofY
	if up > S.catchAbove or up < -S.catchBelow then
		return false
	end
	return math.abs(lx) <= hx - S.inset and math.abs(lz) <= hz - S.inset
end

-- The feet kept on the roof (its edge less `inset`)
function RideMath.clampRoof(S: any, lx: number, lz: number, hx: number, hz: number): (number, number)
	local ex, ez = math.max(0, hx - S.inset), math.max(0, hz - S.inset)
	return math.clamp(lx, -ex, ex), math.clamp(lz, -ez, ez)
end

-- One frame of walking the roof with the stick (local wish wx, wz, at most 1 long): crouched riders hold still
function RideMath.walk(
	S: any,
	lx: number,
	lz: number,
	wx: number,
	wz: number,
	crouched: boolean,
	dt: number,
	hx: number,
	hz: number
): (number, number)
	if crouched then
		return RideMath.clampRoof(S, lx, lz, hx, hz)
	end
	local l = len2(wx, wz)
	if l > 1 then
		wx, wz = wx / l, wz / l
	end
	return RideMath.clampRoof(S, lx + wx * S.walk * dt, lz + wz * S.walk * dt, hx, hz)
end

-- Does the rider keep its footing through `accel` studs/s^2 (the vehicle's brake, pull away or turn)?
function RideMath.holds(S: any, accel: number, crouched: boolean): boolean
	return accel <= (if crouched then S.crouchGrip else S.standGrip)
end

-- Leap off: the vehicle's velocity (x keep), the stick's way (flat unit wish, may be zero) x add, and the hop up
function RideMath.jumpOff(
	S: any,
	vx: number,
	vy: number,
	vz: number,
	wx: number,
	wz: number
): (number, number, number)
	local J = S.jump
	local l = len2(wx, wz)
	local ax, az = 0, 0
	if l > 1e-3 then
		ax, az = wx / l * J.add, wz / l * J.add
	end
	return vx * J.keep + ax, math.max(0, vy) + J.up, vz * J.keep + az
end

-- Thrown off by a hard brake or turn: the vehicle's velocity and a small pop up
function RideMath.throwOff(S: any, vx: number, vy: number, vz: number): (number, number, number)
	return vx, math.max(0, vy) + S.throwUp, vz
end

-- The fastest a rider may move: the most a vehicle may go plus a full jump off it
function RideMath.grantCap(S: any): number
	local J = S.jump
	return S.maxSpeed * J.keep + J.add + J.up
end

-- A traffic rider (the car is on its own device): over the middle of a road lane (lanes as Shared.LifePlan gives
-- them: ax "x" runs along x at z = c from a0 to a1, "z" along z at x = c), at roof height over the street (groundY)
function RideMath.overLane(
	S: any,
	lanes: { { ax: string, c: number, a0: number, a1: number, y: number? } },
	x: number,
	y: number,
	z: number,
	groundY: number
): boolean
	local width = S.lane + 3.6 -- the lane's middle sits 3.6 studs off the dashes (Config.Life.traffic.lane)
	for _, l in lanes do
		local up = y - (l.y or groundY)
		local along, across = if l.ax == "x" then x else z, if l.ax == "x" then z else x
		if
			up >= S.height[1]
			and up <= S.height[2]
			and along >= l.a0 - S.slack
			and along <= l.a1 + S.slack
			and math.abs(across - l.c) <= width
		then
			return true
		end
	end
	return false
end

-- A tagged vehicle's rider: local (lx, ly, lz) over a roof of half size hx, hz at roofY, the vehicle moving at
-- speed (the footprint grows by `lagSpeed` s of it, for the rider's lag)
function RideMath.overRoof(
	S: any,
	lx: number,
	ly: number,
	lz: number,
	hx: number,
	hz: number,
	roofY: number,
	speed: number
): boolean
	local grow = S.slack + math.max(0, speed) * S.lagSpeed
	local up = ly - roofY
	if up < -S.catchBelow - 2 or up > S.height[2] then
		return false
	end
	return math.abs(lx) <= hx + grow and math.abs(lz) <= hz + grow
end

---------------------------------------------------------------------------
-- Carrying
---------------------------------------------------------------------------

export type CarryAsk = {
	flying: boolean, -- the carrier flies now (the Flight pick, or a Weightless buff)
	mates: boolean, -- squadmates
	dist: number, -- studs between them
	carrierBusy: boolean, -- already carrying or carried, or surfing
	targetBusy: boolean,
	flagsMatch: boolean, -- both flagged for PvP, or neither
	downed: boolean, -- either is Downed
	stunned: boolean, -- either is stunned
	since: number, -- seconds since this carrier's last ask or carry
}

-- May this carry be asked (and, asked again on the answer, start)? Returns ok and the refusal's reason key
function RideMath.canCarry(C: any, a: CarryAsk, slack: number?): (boolean, string?)
	if not a.mates then
		return false, "mate"
	end
	if not a.flying then
		return false, "fly"
	end
	if a.downed or a.stunned then
		return false, "busy"
	end
	if a.carrierBusy or a.targetBusy then
		return false, "busy"
	end
	if not a.flagsMatch then
		return false, "flag"
	end
	if a.dist > C.reach * (slack or 1) then
		return false, "far"
	end
	if a.since < C.cooldown then
		return false, "wait"
	end
	return true, nil
end

export type CarryNow = {
	age: number, -- seconds since the carry began
	mates: boolean,
	flagsMatch: boolean,
	carrierDown: boolean, -- Downed, dead or gone
	carriedDown: boolean,
	stunned: boolean, -- either stunned by a hit
	moved: boolean, -- the server moved either hero (a pocket, fast travel, respawn)
	landed: number, -- seconds the carrier has stood on the ground
	leash: boolean, -- leashOk
}

-- Why the carry ends now (a reason key), or nil while it goes on
function RideMath.dropWhy(C: any, n: CarryNow): string?
	if n.carrierDown or n.carriedDown then
		return "downed"
	end
	if n.moved then
		return "moved"
	end
	if n.stunned then
		return "stun"
	end
	if not n.mates then
		return "mate"
	end
	if not n.flagsMatch then
		return "flag"
	end
	if n.age >= C.maxTime then
		return "time"
	end
	if n.landed >= C.landedFor then
		return "landed"
	end
	if not n.leash then
		return "far"
	end
	return nil
end

-- Is (x, y, z) within the leash of any of the carrier's spots over the lag window (points: { x, y, z } lists)
function RideMath.leashOk(C: any, points: { { number } }, x: number, y: number, z: number): boolean
	local h = C.hold
	local lim = C.leash * C.leash
	for _, p in points do
		local dx, dy, dz = x - p[1], y - (p[2] + h[2]), z - p[3]
		if dx * dx + dy * dy + dz * dz <= lim then
			return true
		end
	end
	return #points == 0
end

-- The fastest the carried hero may move: the carrier's own top speed (its cap)
function RideMath.carryCap(C: any, carrierCap: number): number
	return carrierCap * math.max(1, C.scale)
end

-- Where the carried hero's root hangs from the carrier's root, the rise into it (f 0..1 of `snap`) eased
function RideMath.rise(C: any, age: number): number
	local f = math.clamp(age / math.max(1e-3, C.snap), 0, 1)
	return 1 - (1 - f) * (1 - f)
end

return RideMath
