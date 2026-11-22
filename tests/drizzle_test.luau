-- Doctor Drizzle (Everything Left 250, 2026-11-22): the spec's Update 1 boss, a cartoon mad weather scientist in a
-- rain-cloud machine over Brightwood Park's Great Lawn. DRAFT name and look until nate OKs them. What this proves
-- headless (BossSim is the fight's rules): he is in the rotation with his arena, rewards and pages; he drifts after the
-- crowd low over the lawn and sags at each phase and after his Cloudburst; his umbrella turns hits on the cockpit and
-- barometer into plinks from phase 2 except in the Cloudburst's opening, while the tank under him always takes them;
-- his flood wave rolls out and hits each grounded hero once (a jump or a flight clears it) and pushes them; his
-- puddles slow who wades in and never the air; each phase plays its own mix of attacks; the client draws it all.
-- The fair-fight sims (every mobility, melee and the mixed squad, 30 heroes) are in bosses3_test.luau.
-- Called from tests/run.luau. ONLY="Drizzle" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local BossSim = require("../src/shared/BossSim")
	local WorldMap = require("../src/shared/WorldMap")
	local GearMath = require("../src/shared/GearMath")
	local Rng = require("../src/shared/Rng")

	local B = Config.Boss
	local D = B.bosses.DoctorDrizzle
	local ID = "DoctorDrizzle"
	local world = T.world or WorldMap.build(Config, 202647)

	local function hero(id: number, x: number, y: number, z: number): BossSim.Hero
		return { id = id, x = x, y = y, z = z, alive = true }
	end

	local function run(
		sim: any,
		from: number,
		secs: number,
		heroes: { any },
		on: ((any, number) -> ())?
	): number
		local t = from
		while t < from + secs do
			t += 0.1
			BossSim.step(sim, t, heroes)
			for _, ev in BossSim.drain(sim) do
				if on then
					on(ev, t)
				end
			end
		end
		return t
	end

	-- a sim that only ever uses one attack (no counters, no objectives)
	local function only(id: string, seed: number, phase: number?): any
		local sim = BossSim.new(Config, ID, 0, 0, 0, 1e6, 20, 0, Rng.new(seed))
		BossSim.step(sim, B.schedule.landing + 1, {})
		if phase and phase > 1 then
			BossSim.damage(sim, "body", 1e6 * (if phase == 2 then 0.4 else 0.7))
		end
		BossSim.drain(sim)
		sim.cfg = table.clone(sim.cfg)
		sim.cfg.attacks = { BossSim.attackRow(sim, id) }
		sim.cfg.attacks[1] = table.clone(sim.cfg.attacks[1])
		sim.cfg.attacks[1].phases = { 1, 2, 3 }
		sim.cfg.attacks[1].hazard = nil
		sim.cfg.counters = nil
		sim.cfg.speed = 0
		sim.cfg.objectives = { kind = "rod", hits = 1, list = {} }
		return sim
	end

	test("Drizzle: the seventh world boss, a DRAFT with his arena, rewards, pages and card", function()
		check(table.find(B.order, ID) == #B.order, "he joins the rotation last")
		check(D.draft == true and D.name == "Doctor Drizzle", "named, marked DRAFT")
		local nums, pages = {}, {}
		for id, b in B.bosses do
			check(not nums[b.num], id .. " has its own number")
			nums[b.num] = true
			if b.rogues then
				check(not pages[b.rogues], id .. " has its own Rogues page")
				pages[b.rogues] = true
			end
		end
		local x, y, z = WorldMap.bossArena(Config, world, ID)
		check(x ~= nil and y ~= nil and z ~= nil, "an arena in the world")
		local lawn
		for _, m in Config.Park.meadows do
			if m.id == "GreatLawn" then
				lawn = m
			end
		end
		check(lawn ~= nil and x == lawn.x and z == lawn.z, "over Brightwood Park's Great Lawn")
		local bd = Config.Park.bounds
		check(
			x - D.arenaRadius * 0.75 > bd.minX and x + D.arenaRadius * 0.75 < bd.maxX,
			"his rods stand inside the park"
		)
		check(
			z - D.arenaRadius * 0.75 > bd.minZ and z + D.arenaRadius * 0.75 < bd.maxZ,
			"inside the park north to south"
		)
		check(Config.BossArt[ID] and Config.BossArt[ID].set == "Bosses3", "his art is in Art.Bosses3")
		check(GearMath.bossStyle(Config, ID, false) ~= nil, "his look drops")
		check(GearMath.bossStyle(Config, ID, true) ~= GearMath.bossStyle(Config, ID, false), "and a shiny")
		local badge = false
		for _, g in Config.Badges.groups do
			for _, row in g.badges do
				badge = badge or row.key == "boss:" .. ID
			end
		end
		check(badge, "a defeat badge")
		check(Config.Cinema.nameCard.titles[ID] ~= nil, "a name card title")
		check(Config.NewsArt.cards.at[ID] ~= nil, "a name card portrait")
		check(Config.Icons.marker[ID] ~= nil, "a radar marker")
		local page = false
		for _, row in Config.Rogues.bosses or {} do
			page = page or row.boss == ID
		end
		check(page or Config.Rogues.portraits.bosses[ID] ~= nil, "a Rogues File page")
		check(B.opening.attacks.Cloudburst == true, "his signature move leaves an opening")
	end)

	test(
		"Drizzle: the cloud drifts after the crowd low over the lawn, sags at a phase and after its Cloudburst",
		function()
			local sim = BossSim.new(Config, ID, 0, 0, 0, 1e6, 20, 0, Rng.new(3))
			check(sim.alt == D.hover.high, "it floats at treetop height")
			local crowd = { hero(1, 90, 0, 40), hero(2, 100, 0, 20) }
			local maxR = 0
			run(sim, 0, 40, crowd, function()
				maxR = math.max(maxR, math.sqrt(sim.x * sim.x + sim.z * sim.z))
			end)
			local d = math.sqrt((sim.x - 95) ^ 2 + (sim.z - 30) ^ 2)
			check(d < 60, string.format("it drifted to the crowd (%.0f studs off)", d))
			check(maxR <= D.arenaRadius + 1e-6, "never off its lawn")
			-- a phase brings it down
			BossSim.damage(sim, "body", 1e6 * 0.4)
			local low = false
			for _, ev in BossSim.drain(sim) do
				low = low or (ev.k == "lower" and ev.on)
			end
			check(low and sim.isLow, "phase 2: it sags")
			local minAlt = math.huge
			run(sim, 40, 3, crowd, function()
				minAlt = math.min(minAlt, sim.alt)
			end)
			check(minAlt < D.hover.high - 10, string.format("down toward the grass (%.0f)", minAlt))
			-- its belly, tank and body are in a jump's reach when it floats high
			for _, tg in D.targets do
				if tg.id == "tank" or tg.id == "body" then
					check(
						D.hover.high + tg.at[2] - tg.r <= 22,
						tg.id .. ": a speedster's jump and swing reach it"
					)
				end
			end
		end
	)

	test(
		"Drizzle: the umbrella plinks hits on the cockpit from phase 2, except in the Cloudburst's opening",
		function()
			local sim = BossSim.new(Config, ID, 0, 0, 0, 1e6, 20, 0, Rng.new(5))
			BossSim.step(sim, B.schedule.landing + 1, {})
			check(not BossSim.umbrellaUp(sim), "phase 1: folded")
			check(BossSim.damage(sim, "gauge", 100) == 100 * B.weakMult, "phase 1: the barometer takes x2")
			BossSim.damage(sim, "body", 1e6 * 0.4)
			BossSim.drain(sim)
			check(BossSim.umbrellaUp(sim), "phase 2: open")
			for _, key in D.umbrella.keys do
				check(BossSim.damage(sim, key, 100) == 0, key .. ": the hit bounces off")
			end
			local plinks = 0
			for _, ev in BossSim.drain(sim) do
				if ev.k == "plink" then
					plinks += 1
				end
			end
			check(plinks == 1, "one plink word, not a spam of them")
			check(BossSim.damage(sim, "tank", 100) == 100 * B.weakMult, "the tank under it always takes x2")
			local covered, open = 0, 0
			for _, tg in BossSim.targets(sim) do
				if tg.covered then
					covered += 1
				else
					open += 1
				end
			end
			check(covered == #D.umbrella.keys and open >= 3, "targets say which are under the umbrella")
			-- the Cloudburst: it sags, folds the umbrella, and the top takes the opening's bonus
			local s2 = only("Cloudburst", 6, 2)
			check(BossSim.umbrellaUp(s2), "open before it")
			local opened = false
			local t = run(s2, B.schedule.landing + 1, 8, { hero(1, 10, 0, 0) }, function(ev)
				if ev.k == "strike" and ev.a == "Cloudburst" and ev.open and not opened then
					opened = true
				end
			end)
			local _ = t
			-- step to just after a Cloudburst lands, then hit the barometer
			local s3 = only("Cloudburst", 7, 2)
			local hitAt
			local tt = B.schedule.landing + 1
			while not hitAt and tt < B.schedule.landing + 20 do
				tt += 0.1
				BossSim.step(s3, tt, { hero(1, 10, 0, 0) })
				for _, ev in BossSim.drain(s3) do
					if ev.k == "strike" and ev.open then
						hitAt = tt
					end
				end
			end
			check(opened and hitAt ~= nil, "the Cloudburst opens it up")
			check(not BossSim.umbrellaUp(s3), "the umbrella folds in the opening")
			check(s3.isLow, "the cloud sags in the opening")
			local dealt = BossSim.damage(s3, "gauge", 100)
			check(
				math.abs(dealt - 100 * B.weakMult * B.opening.mult) < 1e-6,
				"the barometer takes x2 and the opening's bonus: " .. dealt
			)
			BossSim.step(s3, (hitAt :: number) + B.opening.time + 0.2, {})
			check(BossSim.umbrellaUp(s3), "after the opening it opens again")
		end
	)

	test(
		"Drizzle: the flood wave rolls out, hits each grounded hero once and pushes; a jump or a flight clears it",
		function()
			local sim = only("FloodWave", 9, 3)
			local row = BossSim.attackRow(sim, "FloodWave")
			local near = hero(1, 40, 3, 0) -- standing (its root 3 up)
			local far = hero(2, 0, 3, -120)
			local hop = hero(3, -60, 3, 0) -- it jumps as the crest passes
			local flier = hero(4, 0, 50, 60)
			local outside = hero(5, row.r + 30, 3, 0)
			local heroes = { near, far, hop, flier, outside }
			local hits, pushes, struck = {}, 0, nil
			local t = B.schedule.landing + 1
			local warnAt
			local first
			-- one wave: until the first one has rolled past its reach (the next one lands seconds after)
			while t < B.schedule.landing + 14 and not (first and not table.find(sim.waves, first)) do
				t += 0.05
				if struck then
					-- the crest's front now: the hopper is up while it passes
					local front = row.from + (t - struck) * row.speed
					hop.y = if math.abs(front - 60) <= row.width then 12 else 3
				end
				BossSim.step(sim, t, heroes)
				for _, ev in BossSim.drain(sim) do
					if ev.k == "warn" and ev.a == "FloodWave" and not warnAt then
						warnAt = t
						check(
							ev.shape == "wave" and ev.speed == row.speed and ev.from == row.from,
							"the warn carries it"
						)
					elseif ev.k == "strike" and ev.a == "FloodWave" and not struck then
						struck = t
						first = sim.waves[#sim.waves]
						check(#ev.hits == 0, "nothing is hit where it lands: the crest rolls out from there")
						check(
							ev.speed == row.speed and ev.r == row.r,
							"the strike carries the wave for the devices"
						)
					elseif ev.k == "tick" and ev.a == "FloodWave" and struck then
						check(ev.push == row.push and ev.wave == true, "a crest hit pushes")
						for _, h in ev.hits do
							hits[h[1]] = (hits[h[1]] or 0) + 1
							pushes += 1
							-- the hit comes when the crest reaches them
							local who = heroes[h[1]]
							local d = math.sqrt(who.x * who.x + who.z * who.z)
							local front = row.from + (t - struck) * row.speed
							check(
								math.abs(front - d) <= row.width + row.speed * 0.1,
								"the crest reached them"
							)
						end
					end
				end
			end
			check(warnAt ~= nil and struck ~= nil, "it warned and rolled")
			check(hits[1] == 1 and hits[2] == 1, "each grounded hero in its reach is hit, once")
			check(hits[3] == nil, "the hero who jumped it is clear")
			check(hits[4] == nil, "the flier is clear")
			check(hits[5] == nil, "past its reach is clear")
			check(pushes == 2, "and each hit pushes")
			check(#sim.waves == 0, "the wave ends")
		end
	)

	test("Drizzle: puddle slicks slow who wades in, never the air", function()
		local sim = only("PuddleSlick", 11, 2)
		local wade, air = hero(1, 30, 3, 0), hero(2, 30, 30, 0)
		local slowed, airHit = 0, 0
		run(sim, B.schedule.landing + 1, 20, { wade, air }, function(ev)
			if ev.k == "tick" and ev.a == "PuddleSlick" then
				check(ev.slow ~= nil and ev.slow[1] < 1 and ev.slow[2] > 0, "a puddle tick slows")
				for _, h in ev.hits do
					if h[1] == 1 then
						slowed += 1
					else
						airHit += 1
					end
				end
			end
		end)
		check(slowed > 0, string.format("the wader is slowed (%d ticks)", slowed))
		check(airHit == 0, "the flier above is not")
	end)

	test("Drizzle: each phase plays its own mix; the waves and zones stay small", function()
		local mixes = {}
		for phase = 1, 3 do
			local sim = BossSim.new(Config, ID, 0, 0, 0, 1e7, 20, 0, Rng.new(20 + phase))
			BossSim.step(sim, B.schedule.landing + 1, {})
			if phase > 1 then
				BossSim.damage(sim, "body", 1e7 * (if phase == 2 then 0.4 else 0.7))
			end
			BossSim.drain(sim)
			local crowd = {}
			for i = 1, 6 do
				crowd[i] = hero(i, math.cos(i) * 30, 3, math.sin(i) * 30)
			end
			local seen, n = {}, 0
			run(sim, B.schedule.landing + 1, 90, crowd, function(ev)
				if ev.k == "warn" and ev.src == "boss" and not seen[ev.a] then
					seen[ev.a] = true
					n += 1
				end
				check(#sim.waves <= 3 and #sim.zones <= 6, "a few waves and puddles at once")
			end)
			check(n >= 3, string.format("phase %d: %d kinds of attack", phase, n))
			mixes[phase] = seen
		end
		check(
			mixes[1].Cloudburst and mixes[2].Cloudburst and mixes[3].Cloudburst,
			"the Cloudburst in every phase"
		)
		check(mixes[2].PuddleSlick and not mixes[1].PuddleSlick, "phase 2 brings the puddles")
		check(mixes[3].FloodWave and not mixes[2].FloodWave, "phase 3 brings the flood")
		check(mixes[3].Hailstones and not mixes[1].Hailstones, "and the hail")
	end)

	test(
		"Drizzle: the devices draw the wave, the puddles, the umbrella and the rain; the server applies them",
		function()
			local function has(path: string, needle: string): boolean
				return string.find(fs.readFile(path), needle, 1, true) ~= nil
			end
			check(has("src/client/Fx/BossTelegraph.luau", 'shape == "wave"'), "the wave has a telegraph")
			local wf = "src/client/Fx/WorldFx.luau"
			check(has(wf, 'ev.shape == "wave"'), "the wave rolls out on screen")
			check(has(wf, 'ev.a == "PuddleSlick"'), "the puddles lie blue on the grass")
			check(has(wf, 'ev.k == "plink"'), "a plink says to hit the tank")
			check(has(wf, 'BossAnim.hold(sh.anim, "shut"'), "the umbrella folds on screen")
			check(has(wf, 'fx.kind == "rain"'), "it rains from its belly")
			check(has(wf, '"JUMP THE WAVE!"'), "the hero is told to jump")
			local bs = "src/server/Services/BossService.luau"
			check(
				has(bs, 'HeroService.cc(hero, "slow", ev.slow[2], ev.slow[1])'),
				"the server slows the wader"
			)
			check(has(bs, "brolly = if BossSim.umbrellaUp(s)"), "Boss.State carries the umbrella")
			check(
				Config.BossArt[ID].fx and Config.BossArt[ID].fx.kind == "rain",
				"its look's effect is the rain"
			)
		end
	)
end
