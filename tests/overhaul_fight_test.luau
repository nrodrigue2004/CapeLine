-- The interactive fighting pass (nate's Duet Overhaul Doc 3D, 3E and the combat half of 3H, 2026-12-25): limbs, crippled
-- robots, rips, weapon throws, finishers, clashes, juggles, team throws, crowds, growth, ragdolls and getting up.
-- ONLY="Overhaul fight" runs just these. Called from tests/run.luau.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local EnemySim = require("../src/shared/EnemySim")
	local EnemyBuffer = require("../src/shared/EnemyBuffer")
	local LimbRules = require("../src/shared/LimbRules")
	local LimbSim = require("../src/shared/LimbSim")
	local RobotDamage = require("../src/shared/RobotDamage")
	local GetUp = require("../src/shared/GetUp")
	local B = Config.Brawl
	local L = B.limbs

	local function flat(): any
		return EnemySim.new(Config, {
			heightAt = function()
				return 0
			end,
			water = function()
				return false
			end,
		})
	end

	test("Overhaul fight limbs: who can lose one, and what a hit takes", function()
		for _, kind in Config.Enemies.order do
			local cfg = Config.Enemies[kind]
			local can = LimbRules.allowed(cfg)
			if cfg.miniBoss or cfg.fake or cfg.twin or cfg.body.small then
				check(can == 0, kind .. " never loses a limb")
			else
				check(LimbRules.has(can, LimbRules.HEAD), kind .. " can lose its head")
				if cfg.sea or cfg.ai == "sentry" then
					check(not LimbRules.has(can, LimbRules.LEGS), kind .. " has no legs to lose")
				end
			end
		end
		local all = LimbRules.allowed(Config.Enemies.BruteBot)
		local function rate(kind: string, share: number, health: number, elite: boolean?): (number, number)
			local n, big = 0, 0
			for seed = 1, 2000 do
				local got = LimbRules.take(L, all, 0, {
					kind = kind,
					share = share,
					health = health,
					seed = seed,
					elite = elite,
				})
				if got ~= 0 then
					n += 1
					if LimbRules.has(got, LimbRules.LEGS + LimbRules.HEAD) then
						big += 1
					end
				end
			end
			return n / 2000, big
		end
		check(rate("field", 0.5, 0.5) == 0, "a burn never tears")
		check(rate("super", 0.05, 0.5) == 0, "a scratch never tears")
		check(rate("super", 0.5, 0) == 0, "the killing blow bursts it, no limb")
		check(math.abs(rate("heavy", 0.3, 0.5) - L.chance.heavy) < 0.05, "a heavy tears about half the time")
		local _, eliteBig = rate("super", 0.3, 0.9, true)
		check(eliteBig == 0, "a fresh elite keeps its head and legs")
		-- the same roll on every run
		local h = { kind = "heavy", share = 0.3, health = 0.5, seed = 77 }
		check(LimbRules.take(L, all, 0, h) == LimbRules.take(L, all, 0, h), "one seed, one answer")
	end)

	test(
		"Overhaul fight limbs: the wire: 2 bytes a torn robot, none for whole ones, inside the packet's limit",
		function()
			local sim = flat()
			local list = {}
			for i = 1, 80 do
				local e = EnemySim.spawn(sim, "SparkDrone", i, 10, 0, 5)
				if e then
					table.insert(list, e)
				end
			end
			local whole = EnemyBuffer.encodeFor(1, 0, list, 0, 0, 0, 500, 60)
			check(
				buffer.len(whole) == EnemyBuffer.HEADER + 60 * EnemyBuffer.PER,
				"a whole pack costs what it did"
			)
			for i, e in list do
				e.limbs = if i % 2 == 0 then LimbRules.ARM_L else nil
			end
			list[1].limbs = LimbRules.HEAD + LimbRules.LEGS
			local b = EnemyBuffer.encodeFor(2, 0, list, 0, 0, 0, 500, 65)
			check(
				buffer.len(b) <= EnemyBuffer.LIMIT - EnemyBuffer.MARGIN,
				"inside the limit: " .. buffer.len(b)
			)
			local _, _, rows = EnemyBuffer.decode(b)
			check(#rows >= 50, "still " .. #rows .. " robots")
			local map, spare = {}, {}
			EnemyBuffer.decodeInto(b, map, spare)
			for _, row in rows do
				local e = sim.byId[row.id]
				check((row.limbs or 0) == (e.limbs or 0), "robot " .. row.id .. "'s limbs arrive")
				check((map[row.id].limbs or 0) == (e.limbs or 0), "and through decodeInto")
			end
		end
	)

	test(
		"Overhaul fight limbs: a torn robot keeps coming, never harder than a whole one, and always goes down",
		function()
			local function run(kind: string, bits: number, seconds: number): (number, any, any)
				local sim = flat()
				local e = EnemySim.spawn(
					sim,
					kind,
					0,
					if Config.Enemies[kind].ai == "flyer" then 8 else 0,
					0,
					10
				) :: any
				local hero = { id = 1, x = 0, y = 3, z = -12, alive = true, lx = 0, lz = 1 }
				if bits ~= 0 then
					EnemySim.tear(sim, e.id, bits, 1)
				end
				local dmg, t = 0, 0
				while t < seconds do
					t += 1 / 30
					EnemySim.step(sim, t, { hero })
					for _, ev in EnemySim.drainEvents(sim) do
						if ev.k == "hit" then
							dmg += ev.damage
						end
					end
					if not e.alive then
						break
					end
				end
				return dmg / seconds, e, sim
			end
			for _, kind in Config.Enemies.order do
				local cfg = Config.Enemies[kind]
				local can = LimbRules.allowed(cfg)
				if can == 0 or cfg.sea or cfg.disguise then
					continue
				end
				local whole = run(kind, 0, 20)
				for name, bits in
					{
						arm = LimbRules.ARM_R,
						arms = LimbRules.ARMS,
						legs = LimbRules.LEGS,
						head = LimbRules.HEAD,
					}
				do
					if bit32.band(can, bits) ~= bits then
						continue
					end
					local torn = run(kind, bits, 20)
					-- (a Medic whole barely fights and a Sentry is slow to line up: a small flat allowance over a very low number)
					check(
						torn <= math.max(whole * 1.05, 6),
						kind .. " without " .. name .. string.format(": %.1f against %.1f", torn, whole)
					)
				end
				-- it leaks out by itself
				for _, bits in { LimbRules.LEGS, LimbRules.HEAD } do
					if bit32.band(can, bits) == bits then
						local _, e, sim = run(kind, bits, 40)
						check(not e.alive, kind .. " torn " .. bits .. " goes down on its own")
						check(sim.byId[e.id] == nil, "and is gone from the sim")
					end
				end
			end
			-- a crawler moves in on you and grabs
			local sim = flat()
			local e = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 5) :: any
			EnemySim.tear(sim, e.id, LimbRules.LEGS, 1)
			local hero = { id = 1, x = 0, y = 3, z = -14, alive = true }
			local rooted = false
			for i = 1, 240 do
				EnemySim.step(sim, i / 30, { hero })
				for _, ev in EnemySim.drainEvents(sim) do
					rooted = rooted or (ev.k == "hit" and ev.cc == "root")
				end
			end
			check(e.z < -6, "it dragged itself over (z " .. math.floor(e.z) .. ")")
			check(rooted, "and grabbed an ankle")
			-- a jet flyer without its boots comes down
			sim = flat()
			e = EnemySim.spawn(sim, "SparkDrone", 0, 14, 0, 5) :: any
			EnemySim.tear(sim, e.id, LimbRules.LEGS, 1)
			for i = 1, 60 do
				EnemySim.step(sim, i / 30, { hero })
			end
			check(e.y < 4, "a flyer with no boots is on the street")
			-- a headless robot hits its friends
			sim = flat()
			e = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 5) :: any
			local o = EnemySim.spawn(sim, "BruteBot", 5, 0, 0, 5) :: any
			EnemySim.tear(sim, e.id, LimbRules.HEAD, 1)
			local hurt = false
			for i = 1, 300 do
				o.x, o.z = e.x + 4, e.z -- kept beside it
				EnemySim.step(sim, i / 30, {})
				hurt = hurt or o.health < o.maxHealth
			end
			check(hurt, "swinging blind it caught the robot next to it")
		end
	)

	test("Overhaul fight limbs: the fake skin peels with every hit", function()
		local n = 18
		check(RobotDamage.peel(1, n, 0.8, 0, 1, 3) == 0, "whole: all on")
		check(RobotDamage.peel(0.95, n, 0.8, 4, 1, 3) == 4, "four light hits, four pieces")
		check(RobotDamage.peel(0.95, n, 0.8, 90, 1, 3) == n - 3, "hits alone never bare the last pieces")
		check(
			RobotDamage.peel(0.05, n, 0.8, 1, 1, 3) == RobotDamage.count(0.05, n, 0.8),
			"health still rules"
		)
	end)

	test(
		"Overhaul fight get up: robots thrown into anything stand back up on a good floor in bounded time",
		function()
			local G = B.ragdoll.getUp
			-- a rough block: a wall, a building to go through, a ledge, a pit, a crater, a canal, a pillar field, a narrow alley
			local function height(x: number, z: number): number
				if x > 40 and x < 80 and math.abs(z) < 30 then
					return 60 -- a building
				elseif x > -60 and x < -40 then
					return 14 -- a ledge (a low roof) to fall off or land on
				elseif math.abs(x + 100) < 8 and math.abs(z) < 8 then
					return -22 -- a shaft with sheer sides
				elseif (x - 0) ^ 2 + (z - 70) ^ 2 < 144 then
					return -10 * (1 - ((x - 0) ^ 2 + (z - 70) ^ 2) / 144) -- a crater
				elseif z < -60 and z > -90 then
					return -12 -- the canal's bed
				elseif z > 110 and (math.floor(x / 5) % 2 == 0) and (math.floor(z / 5) % 2 == 0) then
					return 30 -- pillars five studs apart
				end
				return 0
			end
			local function wet(x: number, y: number, z: number): boolean
				return z < -60 and z > -90 and y < -1
			end
			local spots = {
				{ 30, 0 },
				{ 36, 10 },
				{ 85, 0 },
				{ -38, 0 },
				{ -50, 0 },
				{ -90, 0 },
				{ -100, 12 },
				{ 0, 55 },
				{ 0, 70 },
				{ 10, -55 },
				{ 10, -95 },
				{ 0, 108 },
				{ 12, 118 },
				{ 0, 0 },
			}
			local worst, throws, worstWhy = 0, 0, ""
			for _, kind in { "SneakBot", "BruteBot", "NullSentinel", "BurglarBot" } do
				for _, through in { true, false } do
					for si, s in spots do
						for a = 0, 7 do
							local sim = EnemySim.new(Config, {
								heightAt = height,
								water = wet,
								wallHit = function()
									return through
								end,
							})
							sim.waterTop = -2
							local e = EnemySim.spawn(sim, kind, s[1], 0, s[2], 5) :: any
							e.homeX, e.homeY, e.homeZ = 0, EnemySim.halfHeight(e.cfg), 0
							EnemySim.step(sim, 0.05, {})
							local ang = a / 8 * math.pi * 2 + si
							local plan =
								Config.Combat.knock.kinds[({ "strike", "heavy", "charged", "super" })[a % 4 + 1]]
							EnemySim.launch(
								sim,
								e.id,
								math.cos(ang),
								math.sin(ang),
								plan.dist,
								plan.lift,
								plan.speed,
								1
							)
							throws += 1
							local t, upAt = 0.05, nil
							local rest = nil
							while t < 14 do
								t += 1 / 30
								EnemySim.step(sim, t, {})
								if not e.launch then
									rest = rest or t
									if not bit32.btest(e.flags, 1) and t > e.nextTick - 0.2 then
										upAt = t
										if t - rest > 0.2 then
											break
										end
									end
								else
									rest, upAt = nil, nil
								end
							end
							local half = EnemySim.halfHeight(e.cfg)
							local why = string.format(
								"%s from %d,%d way %d %s: at %.1f %.1f %.1f",
								kind,
								s[1],
								s[2],
								a,
								tostring(through),
								e.x,
								e.y,
								e.z
							)
							check(upAt ~= nil, "it got up: " .. why)
							if (upAt or 99) > worst then
								worst = upAt or 99
								worstWhy = why
							end
							local floor = height(e.x, e.z)
							check(
								math.abs(e.y - half - floor) < 0.6,
								"on its floor (" .. floor .. "): " .. why
							)
							check(
								not wet(e.x, floor + 1, e.z) and not (e.z < -60 and e.z > -90),
								"dry: " .. why
							)
							check(
								GetUp.wayOut(
									G,
									{ heightAt = height },
									e.x,
									e.z,
									floor,
									math.min(e.cfg.radius or 2.5, 2)
								),
								"and it can walk off: " .. why
							)
						end
					end
				end
			end
			check(
				worst < 8,
				string.format("%d throws, the slowest up in %.1f s: %s", throws, worst, worstWhy)
			)
		end
	)

	---------------------------------------------------------------------------
	-- the moves (2026-12-25, second half)
	---------------------------------------------------------------------------
	local fs = require("@lune/fs")
	local AirCombo = require("../src/shared/AirCombo")
	local CripplePose = require("../src/shared/CripplePose")
	local CitizenBuffer = require("../src/shared/CitizenBuffer")
	local CitizenSim = require("../src/shared/CitizenSim")
	local CrowdMood = require("../src/shared/CrowdMood")
	local EnemyVariety = require("../src/shared/EnemyVariety")
	local FinisherRules = require("../src/shared/FinisherRules")
	local Formulas = require("../src/shared/Formulas")
	local GrowthRules = require("../src/shared/GrowthRules")
	local HeroAnim = require("../src/shared/HeroAnim")
	local PowerClash = require("../src/shared/PowerClash")
	local Ragdoll = require("../src/shared/Ragdoll")
	local Remotes = require("../src/shared/Remotes")
	local SignDrop = require("../src/shared/SignDrop")
	local ThrowMath = require("../src/shared/ThrowMath")
	local WeaponThrow = require("../src/shared/WeaponThrow")
	local WorldMap = require("../src/shared/WorldMap")

	test(
		"Overhaul fight clash: a macro gains nothing, holding is nearly mashing, nobody can spam it",
		function()
			local C = B.clash
			-- how far one side pushes in the whole clash, pressing `rate` times a second or holding
			local function push(rate: number, held: boolean): number
				local d = PowerClash.new(C, 1, 2, 0)
				if held then
					PowerClash.hold(d, 1, true)
				end
				local due = 0
				local steps = math.floor(C.time * 60)
				d.b.push = 1000 -- (no early end: only the push is measured)
				d.a.push = 1000
				for i = 1, steps do
					local now = i / 60
					d.b.push = d.a.push
					due += rate / 60
					while due >= 1 do
						due -= 1
						PowerClash.press(C, d, 1)
					end
					PowerClash.step(C, d, now)
				end
				return d.a.push - 1000
			end
			local thumb, fast, macro, hold = push(6, false), push(10, false), push(60, false), push(0, true)
			check(macro <= C.rate * C.time + C.rate * 0.25 + 1, "a macro is capped (" .. macro .. ")")
			check(macro <= fast * 1.12, "60 presses a second beat 10 by nothing worth having")
			check(
				hold >= thumb * 0.95 and hold <= macro,
				string.format("holding %.1f, a thumb %.1f", hold, thumb)
			)
			check(push(60, true) <= macro + 1.01, "both at once are worth no more")
			-- against an elite: anyone holding wins on a fair share of clashes, a hero who does nothing loses
			local function fight(held: boolean, id: number, health: number): string
				local d = PowerClash.new(C, 1, -id, 0, nil, PowerClash.ai(C, health, "elite"))
				PowerClash.hold(d, 1, held)
				for i = 1, 600 do
					local out = PowerClash.step(C, d, i / 60)
					if out then
						return out
					end
				end
				return "never"
			end
			local won = 0
			for id = 1, 40 do
				won += if fight(true, id, 0.6) == "a" then 1 else 0
				check(fight(false, id, 0.6) == "b", "standing there loses")
			end
			check(won >= 28, "a hero who holds on beats a hurt elite most times (" .. won .. " of 40)")
			-- the cooldowns
			local book = PowerClash.book()
			check(PowerClash.ready(C, book, 1, 2, 0), "the first one")
			PowerClash.began(book, 1, 2, 0)
			check(not PowerClash.ready(C, book, 1, 3, C.cooldown - 1), "not again so soon, with anyone")
			check(not PowerClash.ready(C, book, 2, 1, C.pairCooldown - 1), "nor the same pair")
			check(PowerClash.ready(C, book, 1, 2, C.pairCooldown + 1), "later, yes")
			PowerClash.forget(book, 1)
			check(book.own[1] == nil and next(book.pair) == nil, "a hero who left is forgotten")
			-- two heroes: only blows thrown at each other in the window meet
			local function hit(id: number, x: number, dx: number, t: number): any
				return { id = id, x = x, y = 0, z = 0, dx = dx, dz = 0, t = t }
			end
			book = PowerClash.book()
			check(PowerClash.note(C, book, hit(1, 0, 1, 0)) == nil, "one alone")
			local met = PowerClash.note(C, book, hit(2, 10, -1, C.window * 0.8))
			check(met ~= nil and met.id == 1, "two at each other meet")
			book = PowerClash.book()
			PowerClash.note(C, book, hit(1, 0, 1, 0))
			check(PowerClash.note(C, book, hit(2, 10, 1, 0.1)) == nil, "not with a back turned")
			check(PowerClash.note(C, book, hit(3, 200, -1, 0.1)) == nil, "not across the street")
			check(PowerClash.note(C, book, hit(2, 10, -1, 5)) == nil, "not seconds apart")
		end
	)

	test("Overhaul fight finishers: who, and which one", function()
		local F = B.finish
		for _, kind in Config.Enemies.order do
			local cfg = Config.Enemies[kind]
			if cfg.miniBoss or cfg.fake or cfg.twin or cfg.body.small then
				check(not FinisherRules.can(F, cfg, 0.05, 3), kind .. " never gets one")
			elseif cfg.elite then
				check(FinisherRules.can(F, cfg, 0.1, 5), kind .. " does")
				check(not FinisherRules.can(F, cfg, 0.5, 5), kind .. " not while it still fights")
				check(not FinisherRules.can(F, cfg, 0, 5), kind .. " not once it is down")
				check(not FinisherRules.can(F, cfg, 0.1, 40), kind .. " not from across the street")
			end
		end
		check(FinisherRules.pick(F, {}) == "open", "nothing near: in the open")
		check(FinisherRules.pick(F, { air = true, wall = 1 }) == "air", "in the air first")
		check(FinisherRules.pick(F, { wall = 5, lamp = 5 }) == "lamp", "a lamp post before a wall")
		check(FinisherRules.pick(F, { wall = 50, car = 5 }) == "car", "the car that is near")
		check(FinisherRules.pick(F, { ledge = 5 }) == "ledge", "a drop")
		local names = {}
		for kind, row in F.kinds do
			check(
				names[row.name] == nil and row.hitAt < 1 and row.time <= 1.3,
				kind .. " is its own and short"
			)
			names[row.name] = true
			local s = { kind = kind, x = 0, y = 5, z = 0, tx = 8, ty = 5, tz = 0 }
			local x, y, z = FinisherRules.at(F, s, 0)
			check(x == 0 and math.abs(y - 5) < 0.01 and z == 0, kind .. " starts where it stands")
			for u = 0, 1, 0.05 do
				x, y = FinisherRules.at(F, s, u)
				check(x >= 0 and x <= 8 and y > 4 and y < 9, kind .. " stays between")
			end
			if kind ~= "open" then
				check(
					math.abs(FinisherRules.at(F, s, row.hitAt) - 8) < 0.01,
					kind .. " is there as the blow lands"
				)
			end
		end
	end)

	test("Overhaul fight weapon throw: every family flies, hits and always comes home", function()
		local W = B.weapon
		for _, w in Config.Weapons.list do
			check(W.styles[w[2]] ~= nil, w[3] .. " has a throw (" .. w[2] .. ")")
		end
		check(#W.order == 7, "seven families")
		local cands = {}
		for i = 1, 8 do
			table.insert(cands, { id = i, x = i * 7, y = 1, z = (i % 3) - 1, r = 2.5 })
		end
		local from = { x = 0, y = 1, z = 0 }
		for _, family in W.order do
			for _, clear in { 4, 30, 200 } do
				for _, some in { {}, cands } do
					local plan = WeaponThrow.plan(
						W,
						family,
						from,
						{ x = 1, y = 0, z = 0 },
						clear,
						some,
						function()
							return 0
						end
					)
					check(#plan.legs > 0 and plan.time > 0 and plan.time < 4, family .. " flies a while")
					local S = WeaponThrow.style(W, family)
					check(
						#plan.hits <= S.pierce + 1 + S.bounces,
						family .. " hits no more than its style allows"
					)
					local seen = {}
					for _, id in plan.hits do
						check(not seen[id], family .. " hits each once")
						seen[id] = true
					end
					local x, y, z = WeaponThrow.at(plan, 99)
					check(x == plan.x and y == plan.y and z == plan.z, "and rests where it says")
					check(x == x and math.abs(x) < 400 and y >= 0, "somewhere real")
					if S.kind ~= "bounce" and #some == 0 then
						check(x <= math.max(3, clear) + 0.01, family .. " never through the wall")
					end
					local time, ids = WeaponThrow.home(W, family, { x = x, y = y, z = z }, from, some)
					check(time > 0 and time < 3 and #ids <= 4, family .. " comes home in " .. time)
				end
			end
		end
		local stuck = WeaponThrow.plan(W, "one", from, { x = 1, y = 0, z = 0 }, 200, cands)
		check(stuck.stuck == 1, "a sword sticks in the first robot")
		local big = WeaponThrow.plan(W, "two", from, { x = 1, y = 0, z = 0 }, 200, cands)
		check(
			#big.hits == 3 and big.stuck == big.hits[3],
			"a greatsword goes through two and sticks in the third"
		)
		check(
			#WeaponThrow.plan(W, "shield", from, { x = 1, y = 0, z = 0 }, 200, cands).hits == 4,
			"a shield bounces"
		)
	end)

	test("Overhaul fight air combo: up after it, each hit lifts less, then the street", function()
		local A = B.air
		for i = 2, #A.lift do
			check(A.lift[i] < A.lift[i - 1], "the lift decays")
		end
		local h, r = { x = 0, y = 3, z = 0 }, { x = 10, y = 20, z = 0 }
		check(AirCombo.canFollow(A, h, r, 0, 10, 10.5), "just launched, up there")
		check(not AirCombo.canFollow(A, h, r, 0, 10, 15), "not seconds later")
		check(not AirCombo.canFollow(A, h, r, 18, 10, 10.5), "not one skimming the ground")
		check(not AirCombo.canFollow(A, h, r, 0, nil, 10.5), "not one nobody threw")
		check(not AirCombo.canFollow(A, h, { x = 200, y = 20, z = 0 }, 0, 10, 10.5), "not a street away")
		local m = AirCombo.meet(A, h, r)
		check(math.abs(r.x - m.x - A.stop) < 0.01 and m.y == r.y, "it stops beside it, level")
		-- the hang is a budget: hitting as fast as it lets you never holds a hero up for good
		local hang, total = { used = 0, at = -10 }, 0
		for i = 1, 400 do
			total += AirCombo.hang(A, hang, i * 0.1, false)
		end
		check(
			total <= A.maxHang + 0.01 and total >= A.maxHang * 0.8,
			"at most " .. A.maxHang .. " s up there"
		)
		check(AirCombo.hang(A, hang, 100, true) > 0, "and fresh after a landing")
		-- in the sim: launched, popped, spiked by the hit after the last pop, down and up again on its own
		local sim = flat()
		local landed = 0
		sim.spikeHit = function()
			landed += 1
		end
		local e = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 5) :: any
		local half = EnemySim.halfHeight(e.cfg)
		EnemySim.step(sim, 0.03, {})
		check(EnemySim.launch(sim, e.id, 1, 0, 12, 14, 40, 1), "up it goes")
		local t, pops, last, spiked = 0.03, 0, 0, false
		while t < 12 do
			t += 1 / 30
			EnemySim.step(sim, t, {})
			if e.launch and not e.launch.rise and t - last > 0.2 and e.y - half > 3 and not spiked then
				last = t
				if EnemySim.juggle(sim, e.id, 1, 0, 1, true) then
					pops += 1
				end
				spiked = e.launch ~= nil and e.launch.spike == true
			end
		end
		check(pops >= 4, "it stays up for " .. pops .. " hits")
		check(landed == 1, "then it meets the street once (" .. landed .. ")")
		check(e.launch == nil and math.abs(e.y - half) < 0.6, "and is back on its feet")
	end)

	test("Overhaul fight growth: a dent at level 1, through the building at the top", function()
		local G = B.growth
		check(GrowthRules.car(G, 1) == "dent" and GrowthRules.car(G, 60) == "wreck", "cars")
		check(
			GrowthRules.buildings(G, 1, true) == 1 and GrowthRules.buildings(G, 60, true) == 3,
			"one, then three buildings"
		)
		for _, key in { "knock", "throw", "impact", "wall" } do
			local was = 0
			for level = 1, 60 do
				local m = GrowthRules.mult(G, key, level)
				check(m >= was, key .. " never shrinks")
				was = m
			end
			check(
				GrowthRules.mult(G, key, 60) == GrowthRules.mult(G, key, G.full),
				key .. " is full at " .. G.full
			)
		end
		check(GrowthRules.entrance(B.entrance, 10) == nil, "a hop is no entrance")
		check(GrowthRules.entrance(B.entrance, 500) == 1, "from the sky it is")
		-- looks and reach only: a hero's damage does not read it (PvP keeps its caps)
		local cs = fs.readFile("src/server/Services/CombatService.luau")
		check(string.find(cs, "GrowthRules.mult(", 1, true) ~= nil, "the knock reads it")
		check(string.find(cs, "dealt * GrowthRules", 1, true) == nil, "the damage never does")
	end)

	test(
		"Overhaul fight fodder: grunts break in a couple of hits, more of them, the strong untouched",
		function()
			local F = B.fodder
			for kind, share in F.hp do
				local cfg = Config.Enemies[kind]
				check(cfg ~= nil and share < 1, kind .. " is weaker")
				check(not cfg.elite and not cfg.miniBoss, kind .. " is rank and file")
				check(
					Formulas.enemyHealth(Config, kind, 10)
						== math.floor(cfg.hp * share * Formulas.robotScale(Config, 10) + 0.5),
					kind .. "'s health reads it"
				)
			end
			for _, kind in Config.Enemies.order do
				local cfg = Config.Enemies[kind]
				if cfg.elite or cfg.miniBoss then
					check(F.hp[kind] == nil, kind .. " keeps every point")
				end
			end
			local rows = { { kind = "SparkDrone", n = 4 }, { kind = "BruteBot", n = 2 } }
			local more = EnemyVariety.crowd(Config, rows, 0)
			check(
				more[1].n == 6 and more[2].n == 2 and rows[1].n == 4,
				"half as many again, the row itself untouched"
			)
			check(EnemyVariety.crowd(Config, rows, F.room)[1].n == 4, "none on top of a full server")
			check(EnemyVariety.crowd(Config, rows, F.room - 7)[1].n == 5, "only as many as fit")
		end
	)

	test("Overhaul fight crowd: they film, cheer or run by what you did lately, and it fades", function()
		local C = B.crowd
		local m = CrowdMood.new(0)
		check(CrowdMood.act(C, CrowdMood.score(C, m, 0)) == CrowdMood.FILM, "a stranger is filmed")
		for _ = 1, 8 do
			CrowdMood.note(C, m, "kill", 0)
		end
		check(CrowdMood.act(C, CrowdMood.score(C, m, 0)) == CrowdMood.CHEER, "a hero at work is cheered")
		check(CrowdMood.act(C, CrowdMood.score(C, m, C.fade * 3)) == CrowdMood.FILM, "yesterday's news")
		for _ = 1, 12 do
			CrowdMood.note(C, m, "building", 1)
		end
		check(
			CrowdMood.act(C, CrowdMood.score(C, m, 1)) == CrowdMood.RUN,
			"one who levels the block is run from"
		)
		check(CrowdMood.score(C, m, 1) >= -C.clamp, "inside its limits")
		check(CrowdMood.act(C, CrowdMood.score(C, nil, 0, 0, 5)) == CrowdMood.RUN, "Infamy goes before you")
	end)

	test("Overhaul fight people: they watch, and anyone knocked over gets up", function()
		local walls = function(x: number, _: number, z: number): boolean
			return x % 40 < 6 and z % 40 < 30
		end
		local sim = CitizenSim.new(Config, { { x = 0, z = 0 } }, 7, walls)
		CitizenSim.populate(sim)
		local now = 0
		local function run(seconds: number)
			for _ = 1, math.floor(seconds * 10) do
				now += 0.1
				CitizenSim.step(sim, 0.1, now)
			end
		end
		run(5)
		local c0 = sim.citizens[1]
		local n = 0
		for _ = 1, 10 do
			n = CitizenSim.watch(sim, c0.x + 25, c0.z, CrowdMood.FILM, B.crowd)
		end
		check(n >= 1 and n <= B.crowd.maxWatchers, "someone films, never a mob (" .. n .. ")")
		local b = CitizenBuffer.encodeFor(3, sim.citizens, c0.x, c0.z, 400)
		local seq, rows = CitizenBuffer.decode(b)
		local acts = 0
		for _, r in rows do
			acts += if r.act == 1 then 1 else 0
		end
		check(seq == 3 and acts >= n, "and the packet says so")
		check(buffer.len(b) <= 900, "in one packet (" .. buffer.len(b) .. " bytes)")
		run(B.crowd.time * 2)
		for _, c in sim.citizens do
			check(c.act == nil, "and they walk on after")
		end
		-- blown over, again and again, everywhere they are
		local down = 0
		for round = 1, 12 do
			local c = sim.citizens[round * 3 % #sim.citizens + 1]
			local was = {}
			for _, o in sim.citizens do
				was[o] = walls(o.x, o.y, o.z)
			end
			down += CitizenSim.tumble(sim, c.x + 1, c.z, 30, 12)
			run(CitizenSim.DOWN + 0.3)
			for _, o in sim.citizens do
				check(o.downUntil == nil and o.act ~= 3, "up again")
				check(
					was[o] or not walls(o.x, o.y, o.z) or o.state ~= CitizenSim.PAUSE,
					"never left inside a wall"
				)
			end
			run(4)
		end
		check(down >= 6, "plenty went over (" .. down .. ")")
	end)

	test("Overhaul fight ragdoll: the last blow decides the throw, the limbs stay on", function()
		local H = B.ragdoll.hero
		local lx, ly = Ragdoll.throw(H, 1, 0, 0.02)
		local hx, hy = Ragdoll.throw(H, 1, 0, 0.6)
		local bx = Ragdoll.throw(H, 1, 0, 0.1, true)
		check(hx > lx * 3 and hy > ly and lx > 0 and ly > 0, "a big blow throws far")
		check(bx >= hx, "a boss's further")
		local ox, _, oz = Ragdoll.throw(H, 0, 0, 0.3)
		check(ox == ox and oz == oz and ox * ox + oz * oz > 1, "no direction is still a throw")
		local s = Ragdoll.new()
		local rng = 1
		local function r(): number
			rng = (rng * 1103515245 + 12345) % 2147483648
			return rng / 2147483648 * 2 - 1
		end
		for i = 1, 3000 do
			local wild = if i % 50 == 0 then 1e6 else 200
			Ragdoll.step(
				B.ragdoll.robot,
				s,
				if i % 97 == 0 then 0.5 else 1 / 60,
				r() * wild,
				r() * wild,
				if i % 211 == 0 then 0 / 0 else r() * wild,
				r() * 40,
				r() * 40,
				i % 300 > 200
			)
			for name, J in Ragdoll.JOINTS do
				local v = s[name]
				if not (math.abs(v[1]) <= J[1] + 1e-6 and math.abs(v[2]) <= J[2] + 1e-6) then
					check(false, name .. " bent past its joint at step " .. i)
				end
			end
		end
		check(s.LeftKnee[1] <= 0 and s.LeftElbow[1] >= 0, "knees and elbows bend their own way")
		-- only when beaten: nothing but the defeat hooks start it
		local rs = fs.readFile("src/server/Services/RagdollService.luau")
		local starts = 0
		for _ in string.gmatch(rs, "RagdollService%.start%(") do
			starts += 1
		end
		check(starts == 3, "started by a defeat and a PvP defeat only")
		for _, name in { "CombatService", "BrawlService", "ImpactService", "FinisherService", "ClashService" } do
			local src = fs.readFile("src/server/Services/" .. name .. ".luau")
			check(string.find(src, "RagdollService.start", 1, true) == nil, name .. " never ragdolls a hero")
		end
	end)

	test("Overhaul fight crippled: the poses stay on the floor and inside the joints", function()
		for _, gait in { "crawl", "hop", "blind", "kick" } do
			for i = 0, 200 do
				local dy, pitch, roll = CripplePose.body(gait, i * 0.2, i * 0.07, 6)
				check(dy > -3 and dy < 1 and math.abs(pitch) <= 90 and math.abs(roll) <= 20, gait .. " body")
				for joint, a in CripplePose.joints(gait, i * 0.2, i * 0.07, 24, i % 3 == 0) do
					check(Ragdoll.JOINTS[joint] ~= nil, joint .. " is a joint")
					check(math.abs(a[1]) <= 180 and math.abs(a[2]) <= 60 and math.abs(a[3]) <= 60, joint)
				end
			end
		end
		local dy0, p0 = CripplePose.rise(0, 6)
		local dy1, p1 = CripplePose.rise(1, 6)
		check(dy0 < -1 and p0 > 60 and dy1 == 0 and p1 == 0, "from flat on its back to its feet")
	end)

	test("Overhaul fight poles: only poles and arms swing, the arc drawn is the arc hit", function()
		local TT = Config.Throw
		local row = ThrowMath.swingRow(TT, B, "lampPost")
		check(row.style == "pole" and row.radius >= 12 and row.gap >= row.time, "one sweep at a time")
		check(ThrowMath.swingRow(TT, B, "robot").radius == TT.swing.radius, "a robot swings as before")
		-- it goes round the hero through the middle of the aim, laid flat, both ends inside the arc
		local half = 7
		local x, _, z, a = ThrowMath.sweepAt(row, 0, 0.5, half)
		check(math.abs(x) < 0.05 and z < -2 and math.abs(a) < 0.01, "in front at half way")
		local _, _, _, a0 = ThrowMath.sweepAt(row, 0, 0, half)
		local _, _, _, a1 = ThrowMath.sweepAt(row, 0, 1, half)
		check(math.abs(math.deg(a0 - a1) - row.arc) < 0.1, "through the whole arc")
		local far = 0
		for u = 0, 1, 0.02 do
			local px, _, pz, _, lay = ThrowMath.sweepAt(row, 0, u, half)
			far = math.max(far, math.sqrt(px * px + pz * pz) + half * lay)
		end
		check(far <= row.radius + 2.5 and far >= row.radius * 0.7, "its tip is where it hits (" .. far .. ")")
	end)

	test("Overhaul fight signs: every billboard can come down, on the street in front of it", function()
		local world = WorldMap.build(Config, 1)
		local signs = SignDrop.find(world.hubBoxes, B.drop.max)
		check(#signs >= 3, #signs .. " billboards")
		local function height(x: number, z: number): number
			return WorldMap.heightAt(world, x, z)
		end
		for _, s in signs do
			check(s.w >= 10 and s.base < s.y, "sign " .. s.id .. " stands on its roof")
			check(
				SignDrop.hit(B.drop, signs, s.x, s.y - 6, s.z, 10, 2000) ~= nil,
				"a power at its posts breaks it"
			)
			check(SignDrop.hit(B.drop, { s }, s.x, s.y - 6, s.z, 10, 50) == nil, "a jab does not")
			check(SignDrop.hit(B.drop, { s }, s.x + 90, s.y, s.z, 10, 2000) == nil, "nor one down the street")
			local ok, x, z, y = pcall(SignDrop.landing, s, height)
			if ok then
				check((z - s.z) * s.nz > 0 and math.abs(x - s.x) < 0.01, "out the way it faces")
				check(y < s.base - 6, "down off the roof (" .. y .. " from " .. s.base .. ")")
			end
		end
		signs[1].down = true
		check(
			SignDrop.hit(B.drop, { signs[1] }, signs[1].x, signs[1].y, signs[1].z, 10, 2000) == nil,
			"only once"
		)
	end)

	test("Overhaul fight scale: throw a bus, through three buildings, level a skyscraper", function()
		local BuildingState = require("../src/shared/BuildingState")
		local Vehicles = require("../src/shared/Vehicles")
		local TT = Config.Throw
		local buses = 0
		for _, v in Vehicles.place(Config) do
			buses += if v.kind == "bus" then 1 else 0
		end
		check(buses >= 2, buses .. " buses to throw")
		check(ThrowMath.canLift(TT, "bus", "Powerhouse", false), "a strong hero lifts one")
		check(ThrowMath.canLift(TT, "bus", "Rogue", true), "and anyone Awakened")
		local W = TT.weights
		check(
			W.huge.coeff > W.heavy.coeff and W.huge.struct > W.heavy.struct and W.huge.radius > W.heavy.radius,
			"it hits harder than a car"
		)
		-- three buildings in a row, 30 wide, 20 apart: a hero's level says how many a throw goes through
		local function height(x: number): number
			return if x > 20 and x < 170 and (x - 20) % 50 < 30 then 60 else 0
		end
		local function through(level: number): (number, number)
			local broke = 0
			local sim = EnemySim.new(Config, {
				heightAt = height,
				wallHit = function(_, _, _, _, _, _, _, exit: boolean)
					broke += if exit then 0 else 1
					return true
				end,
				water = function()
					return false
				end,
			})
			local e = EnemySim.spawn(sim, "BruteBot", 0, 0, 0, 5) :: any
			local dist = 95 * GrowthRules.mult(B.growth, "knock", level)
			EnemySim.step(sim, 0.03, {})
			EnemySim.launch(sim, e.id, 1, 0, dist, 4, 110, 1, GrowthRules.buildings(B.growth, level, true))
			for i = 2, 400 do
				EnemySim.step(sim, i / 30, {})
			end
			check(e.launch == nil, "and it stops")
			return broke, e.x
		end
		local low, lowX = through(1)
		local top, topX = through(60)
		check(low <= 1, "a new hero: one at most (" .. low .. ")")
		check(top == 3 and topX > lowX, string.format("at the top: %d buildings, %d studs", top, topX))
		-- the tallest tower comes down to supers round its foot, and to nothing less than a proper fight
		local DS = Config.Destruction
		local world = WorldMap.build(Config, 1)
		local tall
		for _, b in world.buildings do
			if not tall or b.top - b.base > tall.top - tall.base then
				tall = b
			end
		end
		local b = table.clone(tall)
		b.id, b.district = 1, "A"
		local book = BuildingState.new(DS, { b })
		local hits = 0
		local state = 0
		while state ~= BuildingState.COLLAPSED and hits < 80 do
			hits += 1
			local a = hits * 2.4
			state = BuildingState.blast(
				DS,
				book,
				1,
				b.x + math.cos(a) * b.sx * 0.45,
				b.base + 5,
				b.z + math.sin(a) * b.sz * 0.45,
				18,
				DS.superStruct * DS.superStructMult,
				hits
			).state
		end
		check(
			state == BuildingState.COLLAPSED and hits >= 2 and hits <= 30,
			string.format("a %d stud tower falls to %d supers", b.top - b.base, hits)
		)
		print(string.format("  the tallest tower (%d studs) comes down to %d supers", b.top - b.base, hits))
	end)

	-- the device side run headless (tests/uisim): robots drawn torn, thrown and getting up, every look, every state and
	-- every prompt, with no error and nothing left behind
	test("Overhaul fight device: robots come apart, every look plays, the prompts offer and send", function()
		if not T.placePath then
			return
		end
		local roblox = require("@lune/roblox")
		local UiSim = require("./uisim")
		local V3, CF = roblox.Vector3, roblox.CFrame
		local sim = UiSim.new(UiSim.load(roblox.deserializePlace(fs.readFile(T.placePath))), {
			name = "Phone",
			w = 812,
			h = 375,
			top = 0,
			left = 44,
			right = 44,
			bottom = 21,
			touch = true,
		})
		sim.fakeClock = true
		sim.workspace.CurrentCamera.CFrame = CF.new(0, 8, 20)
		local char = UiSim.newInstance("Model")
		local root = UiSim.newInstance("Part")
		root.Name = "HumanoidRootPart"
		root.CFrame = CF.new(0, 3, 0)
		root.Parent = char
		local hum = UiSim.newInstance("Humanoid")
		hum.Health = 100
		hum.Parent = char
		char.Parent = sim.workspace
		sim.player.Character = char
		local function boot(name: string)
			local m = sim:require("Client." .. name)
			sim:run(name, m.init)
			return m
		end
		local C2 = sim:_requireInstance(sim.service("ReplicatedStorage"):WaitForChild("Config"))
		C2.Enemies.look.loco.on = false -- (the headless Animator has no tracks)
		boot("Ui.CinemaHud")
		boot("Fx.CombatFx")
		local ER = boot("Controllers.EnemyRenderer")
		boot("Controllers.HeroAnimator")
		local Combat = boot("Controllers.CombatClient")
		local Throw = boot("Controllers.ThrowClient")
		boot("Controllers.StealthClient")
		local Brawl = boot("Controllers.BrawlClient")
		local Fx = boot("Fx.BrawlFx")
		boot("Controllers.RagdollClient")
		local boots = #sim.errors
		for _, e in sim.errors do
			print("  boot: " .. string.sub(e, 1, 200))
		end
		local RS = sim.service("RunService")
		local function frame(n: number?)
			for _ = 1, n or 1 do
				sim:renderFrame(1 / 30)
				for _, sig in { "PreSimulation", "Heartbeat", "PostSimulation" } do
					for _, h in table.clone(RS[sig].handlers) do
						sim:run(sig, function()
							h(1 / 30)
						end)
					end
				end
			end
		end
		local remotes = sim.service("ReplicatedStorage"):WaitForChild("Remotes")
		local function fire(name: string, ...)
			local args = table.pack(...)
			sim:run(name, function()
				remotes:WaitForChild(name).OnClientEvent:Fire(table.unpack(args, 1, args.n))
			end)
		end
		local world = flat()
		local robots = {}
		for i, kind in { "BruteBot", "BurglarBot", "SneakBot", "NullSentinel" } do
			robots[i] = EnemySim.spawn(world, kind, i * 4 - 8, 0, -8, 5) :: any
		end
		local seq = 0
		local function packet()
			seq += 1
			fire(
				"EnemyDelta",
				EnemyBuffer.encodeFor(
					seq,
					sim.service("Workspace"):GetServerTimeNow(),
					world.enemies,
					0,
					0,
					0,
					400,
					60
				)
			)
			frame(3)
		end
		for _ = 1, 6 do
			packet()
		end
		local seen = 0
		for _ in ER.each() do
			seen += 1
		end
		check(seen == 4, seen .. " robots drawn")
		-- torn: the limb's parts go, a stump shows, and a pooled body is whole again
		local brute = robots[1]
		local model = ER.modelOf(brute.id)
		local function faded(name: string): boolean
			local p = model and model:FindFirstChild(name)
			return p ~= nil and p.LocalTransparencyModifier == 1
		end
		check(not faded("Head"), "whole at first")
		brute.limbs = LimbRules.HEAD + LimbRules.ARM_L
		robots[2].limbs = LimbRules.LEGS
		robots[3].limbs = LimbRules.LEG_L
		for _ = 1, 4 do
			packet()
		end
		check(ER.limbsOf(brute.id) == brute.limbs, "the device knows")
		check(faded("Head") and faded("LeftHand") and not faded("RightHand"), "its head and arm are off")
		check(model:FindFirstChild("Stump") ~= nil, "with stumps")
		-- every look, near enough to draw, twice over
		local at = { x = 0, y = 3, z = -6, tx = 6, ty = 1, tz = -12, dx = 0, dz = -1, u = sim.player.UserId }
		local extra: { [string]: { [string]: any } } = {
			clash = { v = 0, e = brute.id, gap = 9, t = 3 },
			clashEnd = { v = 0, e = brute.id, out = "a" },
			wthrow = {
				w = 1,
				f = "one",
				legs = { { 0, 3, -20, 0.2 }, { 4, 1, -26, 0.1 } },
				stuck = brute.id,
				kind = "stick",
			},
			wback = { t = 0.2 },
			follow = { e = brute.id },
			spike = { e = brute.id },
			spikeLand = { r = 12 },
			entrance = { r = 20, s = 0.8 },
			rip = { e = robots[4].id, px = 0, pz = 0 },
			armShot = { left = 3 },
			carSlam = { e = brute.id },
			drag = { e = brute.id, nx = 1, nz = 0, vx = 0, vy = 0, vz = -40 },
			mate = { v = 0, t = 0.4 },
			mateLand = { v = 0, r = 13 },
			sign = { w = 22, h = 9, nx = 0, nz = -1, t = 0.9 },
		}
		local kinds = 0
		for k in Fx.KINDS do
			kinds += 1
			if k == "finish" then
				for f in B.finish.kinds do
					local d = table.clone(at)
					d.k, d.f, d.e, d.t = k, f, brute.id, 1
					fire("BrawlFx", d)
					frame(45)
				end
			else
				local d = table.clone(at)
				d.k = k
				for key, v in extra[k] or {} do
					d[key] = v
				end
				fire("BrawlFx", d)
				frame(8)
			end
		end
		check(kinds == 17, kinds .. " looks")
		fire("BrawlState", { k = "clash", bar = 0.7, left = 1 })
		fire("BrawlState", { k = "clashEnd", won = true })
		fire("BrawlState", { k = "weapon", out = true, stay = 4 })
		fire("BrawlState", { k = "weapon", out = false, cd = 6, held = "weapon" })
		fire("BrawlState", { k = "follow", e = brute.id, x = 0, y = 20, z = -8, t = 0.3 })
		fire("BrawlState", { k = "hang", t = 0.5 })
		fire("BrawlState", { k = "refused", what = "rip", why = "awake" })
		fire("BrawlState", { k = "fly", x = 0, y = 4, z = -60, t = 0.4 })
		frame(60)
		-- beaten: the body is let go, the limbs flop, and it is up again when the server says so
		sim.player:SetAttribute("Ragdoll", true)
		fire("RagdollFx", { u = sim.player.UserId, vx = 40, vy = 20, vz = 0, at = 0 })
		frame(20)
		sim.player:SetAttribute("Ragdoll", nil)
		frame(10)
		-- a car rocks, a car jumps
		fire("VehicleRock", 1, 1, 0, 0)
		fire("VehicleRock", 1, 1, 0, 5)
		frame(30)
		-- a nearly beaten strong robot beside you: its finisher is offered, and one tap sends it
		brute.limbs = 0
		brute.health = brute.maxHealth * 0.1
		brute.x, brute.z = 0, -6
		for _ = 1, 8 do
			packet()
		end
		local p = Brawl.prompt()
		check(p ~= nil and p.what == "finish" and p.id == brute.id, "a finisher is offered")
		check(p ~= nil and #p.text > 3, "with its word")
		check(Throw.catchTaken(), "B is the prompt's now")
		check(not Combat.blocked(), "and the attack button is still yours")
		-- what the buttons send: BLOCK + ATTACK with the weapon out throws it; ATTACK in a clash pushes, and held it holds
		local Net2 = sim:_requireInstance(sim.service("ReplicatedStorage").Shared:WaitForChild("Net"))
		local Input = sim:require("Client.Controllers.InputController")
		local State = sim:require("Client.State")
		local sent = {}
		local real = Net2.send
		Net2.send = function(name: string, ...)
			table.insert(sent, { name, ... })
			return real(name, ...)
		end
		local function press(action: string, on: boolean)
			sim:run(action, function()
				Input.set(action, on)
			end)
		end
		local function last(name: string): any
			for i = #sent, 1, -1 do
				if sent[i][1] == name then
					return sent[i]
				end
			end
			return nil
		end
		press("Catch", true)
		press("Catch", false)
		local f = last("BrawlAct")
		check(f ~= nil and f[2] == "finish" and f[3] == brute.id, "one press finishes it")
		sim:advance(10) -- (past the last throw's cooldown)
		State.hero.held = "weapon"
		frame(2)
		press("Block", true)
		press("Basic", true)
		press("Basic", false)
		press("Block", false)
		local w = last("BrawlAct")
		check(w ~= nil and w[2] == "wthrow" and w[4] ~= nil, "BLOCK and ATTACK throw the weapon")
		sim.player:SetAttribute("Brawl", "clash")
		fire(
			"BrawlFx",
			{
				k = "clash",
				u = sim.player.UserId,
				v = 0,
				e = 1,
				x = 0,
				y = 3,
				z = -4,
				dx = 0,
				dz = -1,
				gap = 9,
				t = 3,
			}
		)
		press("Basic", true)
		check(last("ClashPush") ~= nil and last("ClashPush")[2] == 0, "a press pushes")
		frame(12)
		check(last("ClashPush")[2] == 1, "held, it counts by itself")
		press("Basic", false)
		check(last("ClashPush")[2] == 2, "and let go it stops")
		sim.player:SetAttribute("Brawl", nil)
		fire("BrawlState", { k = "clashEnd", won = false })
		frame(30)
		check(not Combat.blocked(), "the hands are free again")
		local late = {}
		for i = boots + 1, #sim.errors do
			table.insert(late, sim.errors[i])
		end
		local once = {}
		for _, e in late do
			local short = string.sub(e, 1, 700)
			if not once[short] then
				once[short] = true
				check(false, "error: " .. short)
			end
		end
		check(boots == 0, boots .. " errors starting up")
	end)

	test("Overhaul fight wires: every act and look the server sends has its other end", function()
		local acts = {}
		for _, a in Remotes.BrawlAct.schema[1].oneOf do
			acts[a] = true
		end
		local bs = fs.readFile("src/server/Services/BrawlService.luau")
		local block = string.match(bs, "local ACTS.-\n}") or ""
		for a in acts do
			check(string.find(block, "\n\t" .. a .. "[ ,]") ~= nil, a .. " has a handler")
		end
		local fx = fs.readFile("src/client/Fx/BrawlFx.luau")
		for _, name in
			{
				"BrawlService",
				"FinisherService",
				"ClashService",
				"WeaponThrowService",
				"ThrowService",
				"RideService",
				"SignService",
			}
		do
			local src = fs.readFile("src/server/Services/" .. name .. ".luau")
			for call in string.gmatch(src, "BrawlKit%.near(%b())") do
				local k = string.match(call, 'k = "(%w+)"')
				if k then
					check(
						string.find(fx, "function K." .. k .. "(", 1, true) ~= nil
							or string.find(fx, "\nK." .. k .. " = ", 1, true) ~= nil,
						name .. "'s " .. k .. " is drawn"
					)
				end
			end
		end
		-- and every clip it plays is one the heroes have
		for clip in string.gmatch(fx, "HeroAnimator%.play%b()") do
			for name in string.gmatch(clip, '"(%w+)"') do
				if name ~= "two" and name ~= "curve" and name ~= "draw" then
					check(HeroAnim.CLIPS[name] ~= nil, "clip " .. name)
				end
			end
		end
		-- a phone keeps its four buttons: this pass puts none on the HUD
		local bc = fs.readFile("src/client/Controllers/BrawlClient.luau")
		check(string.find(bc, "BillboardGui", 1, true) ~= nil, "a prompt over the thing itself")
		for _, p in Config.Presets.order do
			check((Config.Presets[p].ragdolls or 0) > 0, p .. " says how many bodies flop")
		end
		check(Config.Presets.low.ragdolls < Config.Presets.high.ragdolls, "fewer on a phone")
	end)
end
