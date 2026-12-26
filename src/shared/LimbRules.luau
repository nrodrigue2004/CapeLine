--!strict
-- LimbRules: which limb a hit takes off a robot, and what is left of it (nate's overhaul doc 3D, 2026-12-25: "robot
-- dismemberment, since they're robots"; numbers in Config.Brawl.limbs). Pure, so the server (Shared.LimbSim in the
-- robots' own sim), the devices (EnemyRenderer, Fx.LimbFx) and the Lune tests share it.
-- A robot's lost limbs are one number, a bit a limb, sent after the robots' rows in Enemy.Delta only for robots that
-- lost one (EnemyBuffer), so a robot that comes into view late shows the same stumps.

local Rng = if script then require(script.Parent.Rng) else (require :: any)("./Rng")

local LimbRules = {}

LimbRules.HEAD, LimbRules.ARM_L, LimbRules.ARM_R, LimbRules.LEG_L, LimbRules.LEG_R = 1, 2, 4, 8, 16
LimbRules.ARMS = 2 + 4
LimbRules.LEGS = 8 + 16
LimbRules.BITS = { 1, 2, 4, 8, 16 }

-- the R15 parts each limb takes with it (a part's extras are fixed to it: EnemyRenderer hides them with it)
LimbRules.PARTS = {
	[1] = { "Head" },
	[2] = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
	[4] = { "RightUpperArm", "RightLowerArm", "RightHand" },
	[8] = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
	[16] = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
} :: { [number]: { string } }
-- where each stump is: the part that stays, and which end of it (x: -1 left 1 right, y: 1 top -1 bottom)
LimbRules.STUMP = {
	[1] = { part = "UpperTorso", x = 0, y = 0.5 },
	[2] = { part = "UpperTorso", x = -0.5, y = 0.32 },
	[4] = { part = "UpperTorso", x = 0.5, y = 0.32 },
	[8] = { part = "LowerTorso", x = -0.25, y = -0.5 },
	[16] = { part = "LowerTorso", x = 0.25, y = -0.5 },
} :: { [number]: { part: string, x: number, y: number } }

local function has(mask: number, bits: number): boolean
	return bit32.band(mask, bits) ~= 0
end
LimbRules.has = has

function LimbRules.count(mask: number): number
	local n = 0
	for _, b in LimbRules.BITS do
		if has(mask, b) then
			n += 1
		end
	end
	return n
end

function LimbRules.headless(mask: number): boolean
	return has(mask, LimbRules.HEAD)
end
function LimbRules.armless(mask: number): boolean
	return bit32.band(mask, LimbRules.ARMS) == LimbRules.ARMS
end
function LimbRules.legless(mask: number): boolean
	return bit32.band(mask, LimbRules.LEGS) == LimbRules.LEGS
end

-- May a robot of this kind lose limbs at all? Never a mini-boss, a boss, a famous fake or a twin (their scripts own
-- their moves), a creature (no metal inside) or a small pack robot (it bursts whole)
function LimbRules.kindCan(cfg: any): boolean
	if not cfg or cfg.miniBoss or cfg.boss or cfg.fake or cfg.twin or cfg.travel or cfg.limbs == false then
		return false
	end
	local body = cfg.body
	return body ~= nil and not body.small and not body.creature
end

-- Which limbs this kind can lose: legs only where legs carry it (a sea robot swims, a sentry is planted)
function LimbRules.allowed(cfg: any): number
	if not LimbRules.kindCan(cfg) then
		return 0
	end
	local mask = LimbRules.HEAD + LimbRules.ARMS
	if not cfg.sea and cfg.ai ~= "sentry" then
		mask += LimbRules.LEGS
	end
	return mask
end

export type Hit = {
	kind: string, -- Shared.KnockRules.kind
	share: number, -- the damage it did as a share of max health
	health: number, -- health left after it, as a share
	last: boolean?, -- a combo's last hit
	elite: boolean?,
	seed: number, -- picks the roll: the server's robot id and its hit count
}

-- The limb bits this hit takes off (0: none). mask: what is already gone; can: LimbRules.allowed
function LimbRules.take(L: any, can: number, mask: number, hit: Hit): number
	if can == 0 or hit.health <= 0 or hit.share < L.minShare or LimbRules.count(mask) >= L.max then
		return 0
	end
	local chance = L.chance[hit.kind] or 0
	if hit.last then
		chance = math.max(chance, L.finisherHit)
	end
	if chance <= 0 then
		return 0
	end
	local rng = Rng.new(Rng.hash(hit.seed, 90127))
	if rng:next() >= chance then
		return 0
	end
	local W = L.weights
	local options: { { bits: number, w: number } } = {}
	local total = 0
	local function add(bits: number, w: number)
		if bit32.band(can, bits) == bits and bit32.band(mask, bits) ~= bits and w > 0 then
			table.insert(options, { bits = bits, w = w })
			total += w
		end
	end
	add(LimbRules.ARM_L, W.armL)
	add(LimbRules.ARM_R, W.armR)
	-- an elite keeps its legs and head until it is badly hurt
	if not hit.elite or hit.health <= L.eliteBelow then
		if L.both[hit.kind] or has(mask, LimbRules.LEGS) then
			add(LimbRules.LEGS, W.legs) -- both at the hips, or the one it still hops on
		else
			add(if rng:next() < 0.5 then LimbRules.LEG_L else LimbRules.LEG_R, W.legs)
		end
		add(LimbRules.HEAD, W.head)
	end
	local r = rng:next() * total
	for _, o in options do
		r -= o.w
		if r <= 0 then
			return bit32.band(o.bits, bit32.bnot(mask))
		end
	end
	return 0
end

-- What a robot missing `mask` is worth: damage and speed multipliers for the moves it still makes with its own brain
function LimbRules.mult(L: any, mask: number): (number, number)
	local dmg, speed = 1, 1
	if LimbRules.armless(mask) then
		dmg *= L.armless.damage
	elseif has(mask, LimbRules.ARMS) then
		dmg *= L.arm.damage
	end
	if has(mask, LimbRules.LEGS) then
		dmg *= L.leg.damage
		speed *= L.leg.speed
	end
	return dmg, speed
end

-- How it moves now: "crawl", "blind", "kick" (no arms), "hop" (one leg), or nil: its own brain
function LimbRules.gait(mask: number): string?
	if mask == 0 then
		return nil
	elseif LimbRules.legless(mask) then
		return "crawl"
	elseif LimbRules.headless(mask) then
		return "blind"
	elseif LimbRules.armless(mask) then
		return "kick"
	elseif has(mask, LimbRules.LEGS) then
		return "hop"
	end
	return nil
end

-- The share of its max health it loses a second once it is badly torn (it always goes down on its own)
function LimbRules.leak(L: any, mask: number): number
	local s = 0
	if LimbRules.legless(mask) then
		s += L.leak.legs
	end
	if LimbRules.headless(mask) then
		s += L.leak.head
	end
	return s
end

return LimbRules
