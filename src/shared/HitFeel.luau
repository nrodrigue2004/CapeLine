--!strict
-- HitFeel: how every hit on a robot feels, as pure rules (missions lane 2026-11-23, Everything Left 839; nate: "game
-- just isnt satisfying to play besides flying through buildings"; Config.Combat.feel). The server never asks it for
-- damage: it picks the device's reaction class, hit-stop, camera kick and punch, the combo counter, the finisher
-- beats and the hurt grace, and the sim's landing reactions (bounce, slide, knockdown). Lune checks it.
-- * react(F, o): the reaction class of one hit: tick, light, heavy, launch, juggle or finisher
-- * row(F, class): that class's numbers; stop(F, class, bucket, now, reduce, scale?): the hit-stop it may take now
--   from the bucket (a hail of hits never freezes the game); kick and punch (capped, Camera motion, Reduce flashing)
-- * combo(F, state, now, n): the combo counter after n more hits (a tier's word once), ramp(F, count)
-- * land(F, speed, stage): what a thrown robot does as it comes down: "bounce", "slide", "down" or nil
-- * wear(F, health): smoke, limp, by health; waveClear(F, ...): the last robot of a fight; parts(F, preset)
-- * grace(F, ...): the hero's hurt grace; evade(F, kind, last, now): a dodge's window on the server's clock

local HitFeel = {}

export type Hit = {
	tick: boolean?, -- a field's or channel's tick
	crit: boolean?,
	heavy: boolean?, -- coeff at or over Config.Combat.heavyCoeff
	kind: string?, -- its knock kind (Shared.KnockRules.kind)
	killed: boolean?,
	boss: boolean?, -- a world boss or a mini-boss: it flinches, it is never thrown
	immune: boolean?, -- immune to knockback (a planted sentry)
	airborne: boolean?, -- already thrown (lifted) when the hit landed
}

local UP = { light = "heavy", heavy = "launch" }

-- The reaction class of one hit
function HitFeel.react(F: any, o: Hit): string
	if o.killed then
		return "finisher"
	end
	if o.tick then
		return "tick"
	end
	local cls = "light"
	if o.kind and F.launchKinds[o.kind] then
		cls = "launch"
	elseif o.heavy or (o.kind ~= nil and o.kind ~= "jab" and o.kind ~= "field") then
		cls = "heavy"
	end
	if o.crit then
		cls = UP[cls] or cls
	end
	if o.boss or o.immune then
		-- a boss or a planted robot staggers at most: it never flies
		return if cls == "light" then "light" else "heavy"
	end
	if o.airborne then
		return "juggle"
	end
	return cls
end

function HitFeel.row(F: any, cls: string): any
	return F.classes[cls] or F.classes.light
end

-- Is class a bigger than class b? (the biggest of a blow's hits sets its feel)
function HitFeel.bigger(F: any, a: string, b: string?): boolean
	if not b then
		return true
	end
	return (table.find(F.order, a) or 0) > (table.find(F.order, b) or 0)
end

export type Bucket = { left: number, at: number }

function HitFeel.bucket(F: any, now: number): Bucket
	return { left = F.caps.bucket, at = now }
end

-- The hit-stop this class takes now (0 under Reduce flashing or when the bucket is spent), at most caps.stop; spends
-- it from the bucket. scale: an extra share (a boss's opening, a finisher's own)
function HitFeel.stop(F: any, cls: string, b: Bucket, now: number, reduce: boolean, scale: number?): number
	local C = F.caps
	b.left = math.min(C.bucket, b.left + math.max(0, now - b.at) * C.refill)
	b.at = now
	if reduce then
		return 0
	end
	local want = math.min(C.stop, HitFeel.row(F, cls).stop * (scale or 1))
	local got = math.min(want, b.left)
	if got < C.minStop then
		return 0
	end
	b.left -= got
	return got
end

-- The camera's kick along the hit (studs) and FOV punch for a class, by Camera motion's scales (shake, push), capped
function HitFeel.kick(F: any, cls: string, shakeScale: number, reduce: boolean): number
	if reduce then
		return 0
	end
	return math.min(F.caps.kick, HitFeel.row(F, cls).kick * math.max(0, shakeScale))
end

function HitFeel.punch(F: any, cls: string, pushScale: number, reduce: boolean): number
	if reduce then
		return 0
	end
	return math.min(F.caps.punch, HitFeel.row(F, cls).punch * math.max(0, pushScale))
end

function HitFeel.shake(F: any, cls: string): (number, number)
	local s = HitFeel.row(F, cls).shake
	return s[1], math.min(F.caps.shake, s[2])
end

---------------------------------------------------------------------------
-- The combo counter
---------------------------------------------------------------------------

export type Combo = { count: number, last: number, tier: number, best: number }

function HitFeel.newCombo(): Combo
	return { count = 0, last = -math.huge, tier = 0, best = 0 }
end

-- Has the chain dropped by now? (resets it)
function HitFeel.comboLapsed(F: any, c: Combo, now: number): boolean
	if c.count > 0 and now - c.last > F.combo.window then
		c.count, c.tier = 0, 0
		return true
	end
	return false
end

-- n more hits landed now: the count, and the tier word when the count just passed a tier (else nil)
function HitFeel.combo(F: any, c: Combo, now: number, n: number): (number, string?)
	HitFeel.comboLapsed(F, c, now)
	c.count += math.max(0, n)
	c.last = now
	c.best = math.max(c.best, c.count)
	local word: string? = nil
	local tiers = F.combo.tiers
	while c.tier < #tiers and c.count >= tiers[c.tier + 1][1] do
		c.tier += 1
		word = tiers[c.tier][2]
	end
	return c.count, word
end

-- The ramp for the count-th hit in a chain: 1 for the first, +step a hit, at most 1 + max
function HitFeel.ramp(F: any, count: number): number
	return 1 + math.min(F.combo.max, F.combo.step * math.max(0, count - 1))
end

-- Is the counter on screen at this count?
function HitFeel.comboShown(F: any, count: number): boolean
	return count >= F.combo.show
end

---------------------------------------------------------------------------
-- Thrown robots coming down (EnemySim, the server's)
---------------------------------------------------------------------------

-- What a thrown robot does as it lands at `speed` studs/s; stage: 0 its first landing, 1 after a bounce, 2 after a
-- slide. "bounce" (a small arc on: only at stage 0), "slide" (skids on along the ground: stage 0 or 1), "down" (lies
-- knocked down) or nil (it lands on its feet)
function HitFeel.land(F: any, speed: number, stage: number): string?
	local L = F.land
	if stage <= 0 and speed >= L.bounce.minSpeed then
		return "bounce"
	end
	if stage <= 1 and speed >= L.slide.minSpeed then
		return "slide"
	end
	if speed >= L.down.minSpeed or stage >= 1 then
		return "down"
	end
	return nil
end

-- The juggle pop for the pops-th pop this air time: (dist, lift, speed), or nil past the cap (the hit spikes it down)
function HitFeel.juggle(F: any, pops: number): (number?, number?, number?)
	local J = F.juggle
	if pops >= J.max then
		return nil, nil, nil
	end
	return J.dist, J.lift, J.speed
end

---------------------------------------------------------------------------
-- Robots wearing down and going down
---------------------------------------------------------------------------

-- What a robot at this health shows: smoke (from under the shell), limp (0 none .. 1 full)
function HitFeel.wear(F: any, health: number, low: boolean): (boolean, number)
	local W = F.wear
	local smoke = not low and health < W.smokeBelow
	local limp = if health < W.limpBelow then W.limp * (1 - health / W.limpBelow * 0.5) else 0
	return smoke, limp
end

-- The last robot of a fight went down: no other robot near you, and you downed enough of them lately
function HitFeel.waveClear(F: any, othersNear: number, recentKills: number): boolean
	return othersNear == 0 and recentKills >= F.finisher.waveMin
end

-- How many of the robot's own pieces burst off on a kill, by preset and what the debris budget has free
function HitFeel.parts(F: any, preset: string, free: number): number
	local n = F.finisher.parts[preset] or F.finisher.parts.medium
	return math.max(0, math.min(n, free))
end

---------------------------------------------------------------------------
-- The hero's hurt
---------------------------------------------------------------------------

-- A robot or boss hit of `amount` on a hero with `maxHealth`: the damage after the grace, and the grace's new end
function HitFeel.grace(
	F: any,
	untilT: number,
	now: number,
	amount: number,
	maxHealth: number
): (number, number)
	local G = F.grace
	local taken = if now < untilT then amount * G.mult else amount
	local newUntil = untilT
	if now >= untilT and taken >= maxHealth * G.heavy then
		newUntil = now + G.time
	end
	return taken, newUntil
end

-- A dodge (kind "slide" or "roll"): may it open now, and until when
function HitFeel.evade(F: any, kind: string, last: number, now: number): (boolean, number)
	local E = F.evade
	local w = E[kind]
	if type(w) ~= "number" or now - last < E.cooldown then
		return false, 0
	end
	return true, now + w
end

return HitFeel
