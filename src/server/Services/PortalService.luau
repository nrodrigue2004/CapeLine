-- PortalService: the Space path's portals on the server (id Pulse, shown as Space since the rework, 2026-11-21;
-- nate: "For mystic we can go dark, time, space, reality, soul."). CombatService runs the other moves; this keeps
-- Portal Gate's pairs (CombatService.portalHook):
-- * a pair: one portal at the hero's feet, one where the aim landed, for the row's `duration`
-- * heroes through it: the caster and every hero it may support (FlagService.canSupport, same phase) standing in
--   one end comes out of the other (Shared.PortalRules: past the rim, moving the way it moved). The body moves on
--   the server (PivotTo, keeping its speed), the owner's device snaps there (MoveCorrect) and the speed check
--   accepts the spot (MoveGuard.reset), as Rewind does: nothing about it is the client's say. Touch and mouse play
--   the same: walk, run or fly into it. A short lockout stops ping-pong. Orbitwear's 4-piece (portalHeal) heals a
--   share of max health a trip.
-- * shots through it: each end is a blocker with the pair's warp id (EnemySim), so a robot shot that flies into one
--   is swallowed, and it flies back out of the other at the nearest robot (CombatService.redirectHit, `redirect` of
--   the hero's power, at most redirectMax a cast)
-- The cast's result carries both ends (r.c the aim's, r.e the hero's) for every device's portals (Fx.RiftFx).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PortalRules = require(Shared:WaitForChild("PortalRules"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local EnemyService = require(script.Parent.EnemyService)
local CombatService = require(script.Parent.CombatService)
local FlagService = require(script.Parent.FlagService)

local PortalService = {}

local EVERY = 0.1 -- seconds between portal checks
local MAX_PAIRS = 12 -- on the server at once (a hero's oldest goes first)
local PER_HERO = 1 -- pairs a hero may hold open (a new cast closes its old pair)

type Portal = {
	id: number,
	hero: any,
	eff: any,
	num: number,
	pair: PortalRules.Pair,
	shots: number,
	inside: { [number]: boolean }, -- heroes standing in an end now: only stepping IN takes you through
}

local portals: { Portal } = {}
local byWarp: { [number]: Portal } = {}
local lastTrip: { [number]: number } = {} -- hero id -> when it last went through
local nextId = 0

local function close(i: number)
	local p = table.remove(portals, i)
	if p then
		byWarp[p.id] = nil
		byWarp[-p.id] = nil
	end
end

-- Portal Gate: open a pair (CombatService.portalHook)
function PortalService.open(hero: any, eff: any, num: number, a: Vector3, b: Vector3, r: any)
	local now = os.clock()
	local held = 0
	for i = #portals, 1, -1 do
		if portals[i].hero == hero then
			held += 1
			if held >= PER_HERO then
				close(i)
			end
		end
	end
	if #portals >= MAX_PAIRS then
		close(1)
	end
	nextId += 1
	local dur = eff.duration or 8
	local radius = eff.portalRadius or 4
	local p: Portal = {
		id = nextId,
		hero = hero,
		eff = eff,
		num = num,
		pair = PortalRules.newPair({ a.X, a.Y, a.Z }, { b.X, b.Y, b.Z }, radius, now + dur),
		shots = 0,
		inside = { [hero.id] = true }, -- the caster stands in end A as it opens: it goes once it steps in again
	}
	table.insert(portals, p)
	-- each end swallows the robots' shots: +id for end A (out of B), -id for end B (out of A)
	byWarp[p.id] = p
	byWarp[-p.id] = p
	local key = EnemyService.soloKey(hero)
	EnemyService.addBlocker(a + Vector3.new(0, 1.5, 0), radius + 1, now + dur, key, p.id)
	EnemyService.addBlocker(b + Vector3.new(0, 2.5, 0), radius + 1, now + dur, key, -p.id)
	r.e = a
	r.dur = dur
end

-- A robot shot flew into a portal: out of the other end at the nearest robot
local function warped(warp: number, _at: Vector3)
	local p = byWarp[warp]
	if not p or os.clock() >= p.pair.untilT or not p.hero.alive then
		return
	end
	local eff = p.eff
	if p.shots >= (eff.redirectMax or 6) or (eff.redirect or 0) <= 0 then
		return
	end
	local entered = if warp > 0 then 1 else 2
	local robots = CombatService.minionCandidates(p.hero)
	local target = PortalRules.redirectTarget(p.pair, entered, robots, eff.redirectRange or 40)
	if not target then
		return
	end
	local q = p.pair
	local from = if entered == 1
		then Vector3.new(q.bx, q.by + 2.5, q.bz)
		else Vector3.new(q.ax, q.ay + 1.5, q.az)
	if CombatService.redirectHit(p.hero, p.num, from, target.id, eff.redirect) then
		p.shots += 1
	end
end

-- Move one hero through a pair (entered: 1 end A, 2 end B)
local function travel(p: Portal, h: any, entered: number, now: number)
	local root = HeroService.rootPart(h)
	local vel = if root then root.AssemblyLinearVelocity else Vector3.zero
	if h.bot then
		vel = Vector3.zero
	end
	local x, y, z = PortalRules.exitPoint(p.pair, entered, vel.X, vel.Z)
	local to = Vector3.new(x, y, z)
	lastTrip[h.id] = now
	if h.bot then
		h.bot.position = to
	else
		local player = h.player
		local model = player and player.Character
		if not model then
			return
		end
		local rot = if root then root.CFrame.Rotation else CFrame.identity
		model:PivotTo(CFrame.new(to) * rot)
		if root then
			root.AssemblyLinearVelocity = vel -- portals keep your speed (fliers shoot out the far side)
		end
		MoveGuard.reset(h)
		Net.fire("MoveCorrect", player, to)
	end
	local heal = p.eff.portalHeal
	if heal and heal > 0 then
		HeroService.heal(h, h.maxHealth * heal) -- Orbitwear's 4-piece
		HeroService.sendStatus(h)
	end
end

local function step()
	local now = os.clock()
	for i = #portals, 1, -1 do
		local p = portals[i]
		if now >= p.pair.untilT or not p.hero.alive then
			close(i)
		end
	end
	if #portals == 0 then
		return
	end
	for _, h in HeroService.all() do
		if
			h.alive
			and not h.downed
			and not h.carry
			and not h.traveling
			and PortalRules.ready(lastTrip[h.id], now)
		then
			local pos = HeroService.position(h)
			if pos then
				for _, p in portals do
					local owner = p.hero
					if
						(h == owner or FlagService.canSupport(owner, h))
						and h.phase == owner.phase
						and h.scene == owner.scene
					then
						local entered = PortalRules.inside(p.pair, pos.X, pos.Y, pos.Z, now)
						local was = p.inside[h.id]
						p.inside[h.id] = entered ~= nil or nil
						if entered and not was then
							travel(p, h, entered, now)
							p.inside[h.id] = nil -- it lands outside the far rim
							break
						end
					end
				end
			end
		end
	end
end

function PortalService.count(): number
	return #portals
end

function PortalService.init()
	CombatService.portalHook = PortalService.open
	EnemyService.warpHook = warped
	HeroService.Removed:Connect(function(hero)
		lastTrip[hero.id] = nil
		for i = #portals, 1, -1 do
			if portals[i].hero == hero then
				close(i)
			end
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("PortalService", function(dt)
		acc += dt
		if acc < EVERY then
			return
		end
		acc = 0
		step()
	end))
end

return PortalService
