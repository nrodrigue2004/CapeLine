--!strict
-- BossCinema: the boss fights' cinematic rules (2026-11-23, Everything Left 884; nate: "these boss fights aren't
-- hitting because they aren't cinematic at all and aren't fun or satisfying"; Config.Cinema.boss). Plain data and
-- maths so Lune runs it; Fx.BossFightFx plays it on the device, MissionService and OpeningService name the fights.
-- * introCard: a mission fight's name card lines (a dress's, a fake's title, Config.Cinema.nameCard.mission)
-- * introK / introEye: the entrance push in's ease over time and where its eye stands (never into the boss)
-- * whinePitch, glowAt: the wind-up's rising whine and the glow on the boss over a warning
-- * numberScale, hitStop: hits on a boss read bigger and hold a hit stop (more in an opening)
-- * count: a per-preset count; crossed: the phase line a health drop crossed (a boss with no phases of its own)
-- * orbitAt: the finisher's orbit round the boss
-- * soloSeconds: how long one hero takes a mission boss at its mission's level (the damage-sponge check)

local Formulas = if script then require(script.Parent.Formulas) else (require :: any)("./Formulas")

local BossCinema = {}

local function C(Config: any): any
	return Config.Cinema.boss
end

-- A mission fight's card: (name, title) for a step ({ kind, enemy, dress, script, card }); nil when it has none
function BossCinema.introCard(Config: any, step: any): (string?, string?)
	if type(step) ~= "table" then
		return nil, nil
	end
	local M = Config.Cinema.nameCard.mission or {}
	if step.kind == "warframe" then
		local b = Config.Boss.bosses.NullWarFrame
		return if b then string.upper(b.name) else nil, Config.Cinema.nameCard.titles.NullWarFrame
	end
	local enemy = if step.kind == "twin" then "EvilTwin" else step.enemy
	local def = enemy and Config.Enemies[enemy]
	if type(def) ~= "table" then
		return nil, nil
	end
	local name, title = def.name, nil
	local d = step.dress and Config.Story.dress and Config.Story.dress[step.dress]
	if type(d) == "table" then
		name, title = d.name or name, d.title
	end
	if step.kind == "twin" then
		name = "YOUR EVIL TWIN"
	end
	title = M[step.card or ""] or title or (def.fake and def.fake.title ~= "" and def.fake.title or nil)
	title = title or M[step.script or ""] or M[enemy] or ""
	return string.upper(name), string.upper(title :: string)
end

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- How far in the entrance push is at t seconds into it (0 at the start and the end, 1 held in the middle)
function BossCinema.introK(Config: any, t: number): number
	local I = C(Config).intro
	if t <= 0 or t >= I.seconds then
		return 0
	end
	return math.min(smooth(t / I.ease), smooth((I.seconds - t) / I.ease))
end

-- Where the entrance shot's eye stands: behind the hero (hx, hy, hz) looking at the boss (bx, by, bz) of `height`,
-- moved `share` toward it but never nearer than `near`. Returns eye { x, y, z } and the point it looks at.
function BossCinema.introEye(
	Config: any,
	hx: number,
	hy: number,
	hz: number,
	bx: number,
	by: number,
	bz: number,
	height: number
): ({ number }, { number })
	local I = C(Config).intro
	local look = { bx, by + height * I.look, bz }
	local dx, dz = bx - hx, bz - hz
	local d = math.sqrt(dx * dx + dz * dz)
	local ux, uz = if d > 1e-3 then dx / d else 0, if d > 1e-3 then dz / d else 1
	local ex, ez = hx - ux * I.back, hz - uz * I.back
	local total = d + I.back
	local move = math.max(0, math.min(total * I.share, total - I.near))
	ex, ez = ex + ux * move, ez + uz * move
	return { ex, hy + I.up, ez }, look
end

-- The wind-up whine's pitch for its k-th play (1 to n): rising from `from` to `to`
function BossCinema.whinePitch(Config: any, k: number): number
	local W = C(Config).windup.whine
	local f = if W.n > 1 then (k - 1) / (W.n - 1) else 1
	return W.from + (W.to - W.from) * f
end

-- When the k-th whine plays over a warning of `warn` s (seconds from the warning's start)
function BossCinema.whineAt(Config: any, k: number, warn: number): number
	local W = C(Config).windup.whine
	return warn * 0.85 * (k - 1) / math.max(1, W.n)
end

-- The glow's fill transparency at share f (0 to 1) of the warning: fades up to `glow` at the hit
function BossCinema.glowAt(Config: any, f: number): number
	local W = C(Config).windup
	return W.glowFrom + (W.glow - W.glowFrom) * smooth(f)
end

-- A damage number's size multiplier: a boss's read bigger, more in its opening
function BossCinema.numberScale(Config: any, boss: boolean, exposed: boolean): number
	if not boss then
		return 1
	end
	return C(Config).hit.numberScale * (if exposed then C(Config).opening.numberScale else 1)
end

-- The hit stop a blow on a boss holds now (0: none): heavy hits and crits (or any hit in an opening), at most one
-- every `gap` s since lastAt; Reduce flashing: none
function BossCinema.hitStop(
	Config: any,
	big: boolean,
	exposed: boolean,
	now: number,
	lastAt: number,
	reduce: boolean
): number
	local H = C(Config).hit
	if reduce or not (big or exposed) or now - lastAt < H.gap then
		return 0
	end
	return H.stop
end

-- A per-preset count ({ low, medium, high }); an unknown preset reads medium
function BossCinema.count(row: { [string]: number }, preset: string?): number
	return row[preset or "medium"] or row.medium or 0
end

-- The phase line (index into lines, high to low) a health drop from `before` to `now` crossed, or nil
function BossCinema.crossed(lines: { number }, before: number, now: number): number?
	local got = nil
	for i, at in lines do
		if before > at and now <= at then
			got = i
		end
	end
	return got
end

-- The finisher's orbit at t seconds: the angle (radians from the start), the radius and the height up
function BossCinema.orbitAt(Config: any, t: number): (number, number, number)
	local F = C(Config).finish
	local k = smooth(t / F.seconds)
	return F.turn * k, F.radius * (1 - 0.25 * k), F.up
end

-- How many seconds one hero at `level` takes to beat `enemy` with hpMult (a fake only to its face crack), at the
-- solo model's damage (power x Power(level) a second at `uptime`), the openings' share of the fight dealing more
function BossCinema.soloSeconds(
	Config: any,
	enemy: string,
	level: number,
	hpMult: number,
	fake: boolean
): number
	local def = Config.Enemies[enemy]
	local hp = def.hp * Formulas.robotScale(Config, level) * hpMult -- (polish pass 23) every robot's one level curve
	if fake then
		hp *= 1 - Config.Enemies.fakes.crack
	end
	local S = C(Config).solo
	local P = Config.Stats.power
	local dps = S.power * (P.base + P.perLevel * level) * S.uptime
	return hp / dps
end

return BossCinema
