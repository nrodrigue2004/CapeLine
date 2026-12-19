-- gaps129 (nate 2026-12-19: "the problem with these new fights are that the superheroes dont share any mobility
-- powers ... you have to make them fight differently"): every rival and famous fake moves with a player's own
-- mobility pick (Config.Duel.mobility, Shared.DuelMoves) and its brain uses it to close, escape, flank, chase, attack
-- from the air and get back in after a knockback, inside its room and its duel's area, cheaply. ONLY="Gaps129 rivals"
local fs = require("@lune/fs")

return function(env: any)
	local test, check, Config = env.test, env.check, env.Config
	local EnemySim = require("../src/shared/EnemySim")
	local DuelBrain = require("../src/shared/DuelBrain")
	local DuelSim = require("../src/shared/DuelSim")
	local DuelMoves = require("../src/shared/DuelMoves")
	local World = require("./gaps129_world")
	local R = Config.Rivals
	local MB = Config.Duel.mobility
	local Mv = Config.Move

	-- one rival of each pick, as the roster has them
	local ONE = {
		flight = "Hexfrost",
		speed = "Gutterstorm",
		leap = "Cinderjaw",
		acrobat = "Razorwake",
		swing = "Undertow",
	}

	local function kitOf(id: string): any
		local row = R.roster[id]
		local suit = Config.Enemies[if row.fly then R.suits.fly else R.suits.ground]
		local pick, look = DuelMoves.pickFor(Config, suit, row.path, row.mob, suit.ai == "flyer")
		return DuelMoves.kit(Config, pick, look, suit.ai == "flyer"), pick
	end

	test(
		"Gaps129 rivals: every rival has a valid mobility kit that fits it, from the players' own numbers",
		function()
			local picks = {}
			for _, p in Mv.mobilityOrder do
				picks[p] = true
				check(MB.kits[p] ~= nil, p .. " has a duel kit")
			end
			local seen = {}
			for _, id in R.order do
				local row = R.roster[id]
				local k, pick = kitOf(id)
				check(picks[pick] == true, id .. " moves with a player's pick: " .. tostring(pick))
				check(pick == row.mob, id .. " keeps its own pick (" .. row.mob .. ")")
				check((pick == "flight") == row.fly, id .. " flies only with flight, on the flying suit")
				check(k.fly == row.fly, id .. " kit flies as its suit does")
				check(DuelSim.travelOf(Config, row.path) ~= nil, id .. " has its path's travel power too")
				check(
					k.every > 0 and k.run > 0 and k.reachUp > 0 and k.aerial and k.aerial.radius > 0,
					id .. " full kit"
				)
				seen[pick] = (seen[pick] or 0) + 1
			end
			for p in picks do
				check((seen[p] or 0) >= 4, "several rivals move with " .. p .. ": " .. tostring(seen[p]))
			end
			-- every path has a default pick (a fake, a nemesis or a dress without its own) and a travel power
			for _, path in Config.Abilities.sets do
				check(picks[MB.byPath[path]] == true, path .. " has a default pick")
				check(DuelSim.travelOf(Config, path) ~= nil, path .. " has a travel power")
			end
			-- the numbers are the players' own (times the pick's pace)
			local L = DuelMoves.kit(Config, "leap", "leap", false)
			check(
				L.aerial.radius == Mv.mobility.leap.pound.radius,
				"a leaper's pound is Leaping's ground pound"
			)
			check(
				L.apex == Mv.mobility.leap.apex and L.range == Mv.mobility.leap.range,
				"Leaping's apex and range"
			)
			local S = DuelMoves.kit(Config, "speed", "speed", false)
			check(S.run == Mv.mobility.speed.sprint * MB.kits.speed.pace, "Super-speed's sprint at its pace")
			check(
				S.wall == Mv.mobility.speed.wallRun * MB.kits.speed.pace,
				"Super-speed's wall run at its pace"
			)
			local F = DuelMoves.kit(Config, "flight", "swoop", true)
			check(
				F.run == Mv.flight.cruise * MB.kits.flight.pace
					and F.boost == Mv.flight.boost * MB.kits.flight.pace,
				"Flight's cruise and boost"
			)
			local W = DuelMoves.kit(Config, "swing", "swing", false)
			check(
				W.range == Mv.mobility.swing.range and W.zip == Mv.mobility.swing.zip * MB.kits.swing.pace,
				"Swing's range and zip"
			)
			local A = DuelMoves.kit(Config, "acrobat", "acrobat", false)
			check(
				A.climb == Mv.mobility.acrobat.climb and A.jumps == Mv.mobility.acrobat.jumps + 1,
				"Acrobat's climb and jumps"
			)
			-- the famous fakes: their own picks; a flyer always flies; a ground suit with a flying pick leaps (as swoops)
			local function fakePick(kind: string): string
				local cfg = Config.Enemies[kind]
				return (DuelMoves.pickFor(Config, cfg, cfg.fake.path, nil, cfg.ai == "flyer"))
			end
			check(fakePick("Redline") == "speed", "Redline the racer runs at super-speed")
			check(fakePick("Skylance") == "leap", "Skylance leaps")
			check(fakePick("Radiant") == "flight" and fakePick("MasqueARade") == "flight", "flying fakes fly")
			local p, look = DuelMoves.pickFor(Config, Config.Enemies.Redline, "Fire", "flight", false)
			check(p == "leap" and look == "swoop", "a flying pick on a ground suit swoops on its leaps")
			-- a second attach (a rival's after its spawn's) takes the rival's pick, not the first one's
			local sim = EnemySim.new(Config, {})
			local e = EnemySim.spawn(sim, "Redline", 0, 3, 0, 10) :: any
			EnemySim.makeDuelist(sim, e.id)
			EnemySim.makeDuelist(sim, e.id, { path = "Volt", mob = "swing" })
			check(
				e.duel.pick == "swing" and e.cfg.travel.kind == "swing",
				"the rival's own pick wins on a second attach"
			)
		end
	)

	-- a fresh brain state with a pick's kit, past its first seconds, and a View to change
	local function brain(id: string, seed: number): (any, any)
		local row = R.roster[id]
		local suit = Config.Enemies[if row.fly then R.suits.fly else R.suits.ground]
		local kit = DuelBrain.kit(Config, suit, row.path)
		local st = DuelBrain.new(Config, kit, 20, row.pers, seed, 0)
		st.mob = (kitOf(id))
		local v = {
			now = 20,
			d = 20,
			dy = 0,
			hp = 1,
			thp = 1,
			air = false,
			water = false,
			myWater = false,
			atk = nil,
			blk = false,
			allies = 1,
			canMove = true,
			stuck = false,
			los = true,
			flee = false,
			knocked = false,
			high = false,
		}
		return st, v
	end

	-- how often each choice comes in n fresh tries of a situation
	local function tally(id: string, n: number, set: (any, any) -> ()): { [string]: number }
		local out = {}
		for s = 1, n do
			local st, v = brain(id, s * 7919)
			set(st, v)
			st.nextThink = 0
			local a = DuelBrain.decide(Config, st, v)
			out[a] = (out[a] or 0) + 1
		end
		return out
	end

	test("Gaps129 rivals: the brain picks its mobility in the right situations", function()
		for pick, id in ONE do
			-- far off: in with its mobility; far and running off: after it
			local far = tally(id, 40, function(_, v)
				v.d = 95
			end)
			check(
				(far.mob_close or 0) >= 30,
				pick .. ": closes from far with its mobility (" .. (far.mob_close or 0) .. "/40)"
			)
			local run = tally(id, 40, function(_, v)
				v.d = 95
				v.flee = true
			end)
			check(
				(run.mob_chase or 0) >= 30,
				pick .. ": runs a fleeing hero down (" .. (run.mob_chase or 0) .. "/40)"
			)
			-- losing: gets away with it
			local lose = tally(id, 40, function(st, v)
				v.hp = 0.12
				st.retreatReady = 0
			end)
			check(
				(lose.mob_escape or 0) >= 30,
				pick .. ": escapes when losing (" .. (lose.mob_escape or 0) .. "/40)"
			)
			-- knocked back: back in
			local knock = tally(id, 20, function(_, v)
				v.knocked = true
			end)
			check((knock.mob_recover or 0) == 20, pick .. ": recovers from a knockback")
			-- mid range: attacks from the air, and (its air attack cooling) goes round to the side or back
			local mid = tally(id, 200, function(_, v)
				v.d = 22
			end)
			check(
				(mid.mob_aerial or 0) >= 6,
				pick .. ": attacks from the air at mid range (" .. (mid.mob_aerial or 0) .. "/200)"
			)
			local midCool = tally(id, 200, function(st, v)
				v.d = 22
				DuelBrain.spend(st, "aerial", 5, v.now)
			end)
			check(
				(midCool.mob_flank or 0) >= 20,
				pick .. ": flanks at mid range (" .. (midCool.mob_flank or 0) .. "/200)"
			)
			check((midCool.mob_aerial or 0) == 0, pick .. ": no air attack while it cools")
			-- its cooldown holds it back
			local cool = tally(id, 40, function(st, v)
				v.d = 95
				DuelBrain.spend(st, "mob", 5, v.now)
			end)
			check(
				(cool.mob_close or 0) == 0 and (cool.close or 0) >= 30,
				pick .. ": walks in while its mobility cools"
			)
			-- without a kit the brain is as it was: no mobility choices at all
			local none = tally(id, 200, function(st, v)
				st.mob = nil
				v.d = 22
			end)
			for a in none do
				check(string.sub(a, 1, 4) ~= "mob_", pick .. ": no mobility without a kit (" .. a .. ")")
			end
		end
		-- a ground fighter whose hero is up on a roof goes up after it; one whose hero flies jumps at it if it reaches
		for _, pick in { "speed", "leap", "acrobat", "swing" } do
			local id = ONE[pick]
			local roof = tally(id, 30, function(_, v)
				v.d = 18
				v.dy = 30
				v.high = true
			end)
			check((roof.mob_close or 0) == 30, pick .. ": goes up onto its hero's roof")
			local air = tally(id, 60, function(_, v)
				v.d = 12
				v.dy = 20
				v.air = true
			end)
			check(
				(air.mob_aerial or 0) >= 20,
				pick .. ": jumps at a hero in the air (" .. (air.mob_aerial or 0) .. "/60)"
			)
		end
		local fly = tally(ONE.flight, 30, function(_, v)
			v.d = 12
			v.dy = 30
			v.air = true
		end)
		check((fly.rise or 0) == 30, "a flyer goes up after a hero in the air")
	end)

	test("Gaps129 rivals: each pick's moves are made the way it moves, on the real city", function()
		local blocks = World.blocks()
		local heightAt = World.heightAt(blocks)
		local H = (DuelSim :: any)._H
		check(H ~= nil, "the sim's helpers")
		-- plan a move for rival `id` standing at (x, z) against a hero at (hx, hz) (hy: over its floor)
		local function plan(
			id: string,
			use: string,
			x: number,
			z: number,
			hx: number,
			hz: number,
			hy: number?
		): (any, any)
			local sim = EnemySim.new(Config, { heightAt = heightAt })
			local e = World.rival(Config, sim, id, x, z, { area = 240 })
			local h = {
				id = 1,
				x = hx,
				z = hz,
				y = heightAt(hx, hz, 0) + 2.5 + (hy or 0),
				alive = true,
				lx = 0,
				lz = 1,
			}
			local hop = DuelMoves.plan(Config, sim, H, e, e.duel, e.duel.st.mob, h, use, 0, 0, function()
				return 0.3
			end)
			return hop, e
		end
		local function ends(hop: any): (number, number, number)
			local l = hop.legs[#hop.legs]
			return l.x1, l.y1, l.z1
		end
		local function peak(hop: any): number
			local top = -math.huge
			for t = 0, hop.total, 0.05 do
				local _, y = DuelMoves.at(hop, t)
				top = math.max(top, y)
			end
			return top
		end
		-- a flyer climbs away when it escapes; dives on a hero from the air
		local hop, e = plan(ONE.flight, "escape", -37, -37, -37, -20)
		check(hop ~= nil and hop.kind == "swoop", "a flyer escapes on a swoop")
		if hop then
			local _, y, _ = ends(hop)
			check(y - e.y >= 25, "high up: " .. math.floor(y - e.y))
		end
		hop = plan(ONE.flight, "aerial", -37, -70, -37, -37)
		check(hop ~= nil and hop.strike ~= nil, "a flyer dives on its hero")
		if hop then
			local dive = hop.legs[#hop.legs - 1]
			check(
				dive.y1 < dive.y0 - 5
					and math.abs(hop.strike.at - (hop.total - hop.legs[#hop.legs].dur)) < 1e-6,
				"down onto it from above, then out"
			)
		end
		-- a leaper escapes onto a roof; pounds a hero from the air
		hop, e = plan(ONE.leap, "escape", -37, -37, -37, -25)
		check(hop ~= nil, "a leaper bounds away")
		if hop then
			local x, y, z = ends(hop)
			check(heightAt(x, z, y) >= 20, "onto a roof: " .. heightAt(x, z, y))
		end
		hop = plan(ONE.leap, "aerial", -37, -70, -37, -40)
		check(
			hop ~= nil and hop.strike.radius == Mv.mobility.leap.pound.radius and peak(hop) > 15,
			"a leaper pounds from on high"
		)
		-- a speedster blitzes along the street, and runs up a wall to a hero on a roof
		hop = plan(ONE.speed, "close", -37, -120, -37, -40)
		check(
			hop ~= nil and hop.kind == "rush" and hop.legs[1].ground == true,
			"a speedster blitzes in along the street"
		)
		if hop then
			check(hop.total < 80 / 40, "faster than a run: " .. string.format("%.2f s", hop.total))
		end
		hop = plan(ONE.speed, "close", -37, -64, -64, -64, 0)
		check(hop ~= nil and hop.kind == "wallrun", "a speedster runs up the wall to a hero on a roof")
		if hop then
			local x, y, z = ends(hop)
			check(
				math.abs((y - 2.7) - heightAt(x, z, y)) < 1 and heightAt(x, z, y) == 24,
				"it ends on that roof"
			)
		end
		-- an acrobat flips over its hero to land behind it
		hop = plan(ONE.acrobat, "flank", -37, -52, -37, -40)
		check(hop ~= nil and hop.kind == "flip", "an acrobat flips round")
		if hop then
			local x, _, z = ends(hop)
			-- the hero faces +z (lz 1): behind it is -z of it... from the south the far side is behind
			check((z - -40) * 1 < 0 or math.abs(x - -37) > 1, "it lands behind its hero")
			check(peak(hop) > (heightAt(-37, -40, 0) + 2.5) + 4, "over its head")
		end
		-- a swinger's line catches a real building; it zips up onto a roof to get away
		hop = plan(ONE.swing, "close", -37, -120, -37, -40)
		check(hop ~= nil and hop.kind == "swing" and hop.ax ~= nil, "a swinger swings in on a line")
		if hop then
			local onRoof = math.abs(heightAt(hop.ax, hop.az, 0) - hop.ay) < 0.01 and hop.ay > 0
			local sky = hop.ay > math.max(hop.legs[1].y0, hop.legs[#hop.legs].y1)
			check(onRoof or sky, "its line hangs from a real roof or the sky line")
			check(peak(hop) > hop.legs[#hop.legs].y1, "it comes in from above")
		end
		hop = plan(ONE.swing, "escape", -37, -37, -37, -25)
		check(hop ~= nil and (hop.kind == "zip" or hop.kind == "swing"), "a swinger gets away on its line")
		-- every strike from the air shows its ring long enough to step out of
		for pick, id in ONE do
			local h2 = plan(id, "aerial", -37, -70, -37, -45)
			if h2 then
				local need = MB.warn.react + h2.strike.radius / MB.warn.run
				check(
					h2.wind + h2.strike.at >= need - 1e-6,
					pick .. ": its ring stands " .. string.format("%.2f", h2.wind + h2.strike.at)
				)
			else
				check(false, pick .. ": an attack from the air")
			end
		end
		-- every planned leg is clear of the buildings (sampled finely)
		for pick, id in ONE do
			for _, use in { "close", "escape", "flank", "aerial" } do
				local h3, e3 = plan(id, use, -37, -70, -37, -40)
				if h3 then
					local hh = if e3.ai == "flyer" then 3.4 else EnemySim.halfHeight(e3.cfg) - 0.7
					for t = 0, h3.total, 0.02 do
						local x, y, z, i = DuelMoves.at(h3, t)
						if not h3.legs[i].ground then
							check(
								heightAt(x, z, y) <= y - hh + 0.7,
								pick .. " " .. use .. ": clear of the buildings"
							)
						end
					end
				end
			end
		end
	end)

	-- facts of one seeded fight
	local function facts(id: string, opts: any?): any
		local track, events, e = World.fight(Config, id, 64, opts)
		local hh = if e.ai == "flyer" then 0 else EnemySim.halfHeight(e.cfg)
		local f =
			{ air = 0, top = 0, close = math.huge, kinds = {}, uses = {}, anchors = 0, path = 0, n = #track }
		local px, pz = track[1].x, track[1].z
		for _, s in track do
			if s.y - hh - s.floor > 3 then
				f.air += 1
			end
			f.top = math.max(f.top, s.y - hh)
			f.path += math.sqrt((s.x - px) ^ 2 + (s.z - pz) ^ 2)
			px, pz = s.x, s.z
			if f.close == math.huge and math.sqrt((s.x - s.hx) ^ 2 + (s.z - s.hz) ^ 2) < 25 then
				f.close = s.t
			end
			if s.hop then
				f.uses[s.hop] = true
			end
		end
		for _, ev in events do
			if ev.k == "travel" and ev.stage == 2 then
				f.kinds[ev.kind] = (f.kinds[ev.kind] or 0) + 1
				if ev.ax then
					f.anchors += 1
				end
			end
		end
		f.air /= #track
		return f
	end

	test("Gaps129 rivals: different kits fight measurably differently in seeded duels", function()
		local K = DuelSim.KINDS
		local F = {}
		for pick, id in ONE do
			F[pick] = facts(id)
		end
		local slow = facts(ONE.acrobat, { noMob = true })
		for pick, f in F do
			print(
				string.format(
					"  info: %-8s in the air %3d%%, highest %3d, at its hero %.1f s, travelled %d studs, moves %s",
					pick,
					math.floor(f.air * 100),
					math.floor(f.top),
					f.close,
					math.floor(f.path),
					(function()
						local s = {}
						for k, n in f.kinds do
							table.insert(s, k .. "x" .. n)
						end
						table.sort(s)
						return table.concat(s, " ")
					end)()
				)
			)
		end
		print(
			string.format(
				"  info: no mobility: in the air %d%%, at its hero %.1f s",
				math.floor(slow.air * 100),
				slow.close
			)
		)
		-- each moves its own way: its own travel look most of the time
		check((F.flight.kinds[K.swoop] or 0) >= 5, "the flyer swoops and dives")
		check((F.speed.kinds[K.rush] or 0) >= 3, "the speedster blitzes")
		check((F.leap.kinds[K.leap] or 0) >= 5, "the leaper bounds")
		check((F.acrobat.kinds[K.flip] or 0) >= 5, "the acrobat flips")
		check(
			(F.swing.kinds[K.swing] or 0) + (F.swing.kinds[K.zip] or 0) >= 5 and F.swing.anchors >= 5,
			"the swinger swings on lines"
		)
		-- heights: the flyer lives in the air; leaper and swinger get high; the speedster stays on its feet
		check(F.flight.air > 0.8, "the flyer is in the air most of the fight")
		check(F.speed.air < F.leap.air and F.speed.air < F.swing.air, "the speedster stays low")
		check(F.leap.top >= 20 and F.swing.top >= 20, "the leaper and the swinger get up onto the roofs")
		-- closing: every pick reaches its hero sooner than walking in, the speedster soonest on the ground
		for pick, f in F do
			check(
				f.close < slow.close,
				pick .. " closes faster than walking in: " .. f.close .. " < " .. slow.close
			)
		end
		check(F.speed.close <= F.acrobat.close, "the speedster's blitz beats the acrobat's flips in")
		-- and every pick uses its mobility for more than closing
		for pick, f in F do
			local n = 0
			for _ in f.uses do
				n += 1
			end
			check(n >= 3, pick .. " uses its mobility three ways or more: " .. n)
		end
	end)

	test("Gaps129 rivals: it runs a fleeing hero down, flanks and gets back in after a knockback", function()
		-- chase: the hero runs off down a long street at a run (22 studs/s); with its mobility it keeps up
		local sumMob, sumFoot = 0, 0
		for pick, id in ONE do
			local function runner(t: number, hero: any)
				hero.x = -37 + t * 22
				hero.z = -37
				hero.y = 2.5
				hero.lx, hero.lz = 1, 0
			end
			local track = World.fight(Config, id, 10, { heroFn = runner, start = { -37, -60 } })
			local slowT = World.fight(Config, id, 10, { heroFn = runner, start = { -37, -60 }, noMob = true })
			-- the mean gap over the last 5 s of the run
			local function gap(tr: { any }): number
				local sum, n = 0, 0
				for _, s in tr do
					if s.t >= 5 then
						sum += math.sqrt((s.x - s.hx) ^ 2 + (s.z - s.hz) ^ 2)
						n += 1
					end
				end
				return sum / math.max(1, n)
			end
			print(
				string.format(
					"  info: %-8s behind a runner by %.0f studs (on foot %.0f)",
					pick,
					gap(track),
					gap(slowT)
				)
			)
			check(gap(track) < 40, pick .. " keeps up with a runner: " .. math.floor(gap(track)))
			sumMob += gap(track)
			sumFoot += gap(slowT)
		end
		check(
			sumMob < sumFoot,
			string.format("closer behind runners with mobility: %.0f < %.0f", sumMob, sumFoot)
		)
		-- flank: over a fight, time behind its hero (its back) with and without mobility
		local behind, behindSlow = 0, 0
		for _, id in { ONE.acrobat, ONE.leap, ONE.speed } do
			for pass = 1, 2 do
				local track = World.fight(Config, id, 22, {
					noMob = pass == 2,
					heroFn = function(t: number, hero: any)
						hero.x, hero.z, hero.y = -37, -37, 2.5
						hero.lx, hero.lz = 0, -1 -- facing the rival's side (it comes from -z)
						if math.floor(t * 10) % 25 == 0 then
							hero.atk = t
						end
					end,
				})
				for _, s in track do
					if s.z > -37 + 2 then
						if pass == 1 then
							behind += 1
						else
							behindSlow += 1
						end
					end
				end
			end
		end
		check(
			behind > behindSlow * 1.5 + 5,
			"it gets round to its hero's back: " .. behind .. " vs " .. behindSlow .. " on foot"
		)
		-- knockback: a flyer, an acrobat and a swinger right themselves in the air; a leaper and a speedster get back in
		for pick, id in ONE do
			local sim = EnemySim.new(Config, { heightAt = World.heightAt(World.blocks()) })
			local e = World.rival(Config, sim, id, -37, -55, {})
			local hero = { id = 1, x = -37, y = 2.5, z = -37, alive = true, lx = 0, lz = -1 }
			local t = 0
			for _ = 1, 30 do
				t += 1 / 30
				EnemySim.step(sim, t, { hero })
			end
			e.target = 1
			EnemySim.launch(sim, e.id, 0, -1, 40, 12, 45, 1)
			local recovered, airAt, landed = false, nil, nil
			for _ = 1, 150 do
				t += 1 / 30
				EnemySim.step(sim, t, { hero })
				for _, ev in EnemySim.drainEvents(sim) do
					if ev.k == "travel" and ev.e == e.id and ev.stage == 2 and not recovered then
						recovered = true
						airAt = e.launch
					end
				end
				if not e.launch and not landed then
					landed = t
				end
			end
			check(recovered, pick .. " gets back in after a knockback")
			check(e.duel.knockPending ~= true, pick .. " is no longer knocked back")
			if MB.kits[pick].recover.air then
				check(airAt == nil and landed ~= nil, pick .. " rights itself in the air")
			end
		end
	end)

	test(
		"Gaps129 rivals: every rival stays inside its room and its duel's area over a long seeded fight",
		function()
			local room = { -101, 7, -101, 7 } -- three streets and two blocks: walls and roofs inside
			local worst = 0
			for _, id in R.order do
				-- a rematch-like room (Enemy.bounds), the hero kept inside it
				local ok, okArea, clear = true, true, true
				World.fight(Config, id, 45, {
					start = { -37, -90 },
					bounds = room,
					keep = { room[1] + 4, room[2] - 4, room[3] + 4, room[4] - 4 },
					seed = #id,
					tick = function(_, _, e)
						if
							e.x < room[1] - 0.01
							or e.x > room[2] + 0.01
							or e.z < room[3] - 0.01
							or e.z > room[4] + 0.01
						then
							ok = false
						end
						if e.x ~= e.x or e.y ~= e.y or e.z ~= e.z then
							clear = false
						end
					end,
				})
				check(ok, id .. " never leaves its room")
				check(clear, id .. " never lost (NaN)")
				-- the open city: its area round where it challenged you, the hero running far off
				World.fight(Config, id, 45, {
					start = { -37, -60 },
					area = 120,
					seed = #id + 3,
					tick = function(_, _, e)
						local d = math.sqrt((e.x - -37) ^ 2 + (e.z - -60) ^ 2)
						worst = math.max(worst, d)
						if d > 120 + 0.01 then
							okArea = false
						end
					end,
				})
				check(okArea, id .. " never leaves its duel's area")
			end
			print(string.format("  info: farthest from its start with a 120-stud area: %.1f", worst))
			-- never inside a building: a ground rival's feet never under the roof it stands in (after each tick's safety)
			for pick, id in ONE do
				local inside = 0
				World.fight(Config, id, 64, {
					tick = function(_, sim, e)
						if e.ai ~= "flyer" then
							local feet = e.y - EnemySim.halfHeight(e.cfg)
							if sim.heightAt(e.x, e.z, e.y) > feet + Config.Duel.safe.stepUp + 0.5 then
								inside += 1
							end
						end
					end,
				})
				check(inside <= 2, pick .. " never inside a building: " .. inside)
			end
		end
	)

	test("Gaps129 rivals: its mobility stays cheap (the enemy budget)", function()
		local blocks = World.blocks()
		local heightAt = World.heightAt(blocks)
		local function run(noMob: boolean): (number, number)
			local sim = EnemySim.new(Config, { heightAt = heightAt })
			local heroes = {}
			for i, id in
				{
					"Hexfrost",
					"Gutterstorm",
					"Cinderjaw",
					"Razorwake",
					"Undertow",
					"Dawnstrike",
					"Arcline",
					"Riptide",
				}
			do
				local x, z = -37 + ((i - 1) % 4) * 54 - 54, -37 + ((i - 1) // 4) * 108 - 54
				World.rival(Config, sim, id, x, z - 30, { noMob = noMob, seed = i })
				table.insert(heroes, { id = i, x = x, y = 2.5, z = z, alive = true, lx = 0, lz = 1 })
			end
			local total, n, worst = 0, 0, 0
			for f = 1, 60 * 30 do
				local t = f / 30
				for i, h in heroes do
					local a = t * 0.4 + i
					h.x = -37 + ((i - 1) % 4) * 54 - 54 + math.cos(a) * 9
					h.z = -37 + ((i - 1) // 4) * 108 - 54 + math.sin(a) * 9
					h.y = heightAt(h.x, h.z, 0) + 2.5
				end
				local t0 = os.clock()
				EnemySim.step(sim, t, heroes)
				local ms = (os.clock() - t0) * 1000
				EnemySim.drainEvents(sim)
				if f > 30 then
					total += ms
					n += 1
					worst = math.max(worst, ms)
				end
			end
			return total / n, worst
		end
		local avg, worst = run(false)
		local avg0 = run(true)
		print(
			string.format(
				"  info: 8 rivals with mobility %.3f ms a step (worst %.2f), without %.3f ms",
				avg,
				worst,
				avg0
			)
		)
		check(
			avg < 0.5,
			string.format("8 rivals fight inside a fifth of the 2.5 ms enemy budget: %.3f ms", avg)
		)
		check(avg < avg0 * 2 + 0.05, "mobility costs at most about as much again as the brain itself")
		-- a plan is a handful of floor reads
		local sim = EnemySim.new(Config, { heightAt = heightAt })
		local e = World.rival(Config, sim, "Undertow", -37, -90, {})
		local h = { id = 1, x = -37, y = 2.5, z = -37, alive = true, lx = 0, lz = 1 }
		local H = (DuelSim :: any)._H
		local t0 = os.clock()
		for i = 1, 400 do
			local use = ({ "close", "escape", "flank", "aerial" })[i % 4 + 1]
			DuelMoves.plan(Config, sim, H, e, e.duel, e.duel.st.mob, h, use, 0, 0, function()
				return (i % 10) / 10
			end)
		end
		local per = (os.clock() - t0) * 1000 / 400
		print(string.format("  info: a swinger's plan %.4f ms", per))
		check(per < 0.2, string.format("a plan costs %.4f ms", per))
	end)

	test("Gaps129 rivals: the server sends the moves and every device draws them", function()
		check(
			EnemySim.TRAVEL_KINDS.wallrun == DuelSim.KINDS.wallrun
				and EnemySim.TRAVEL_KINDS.zip == DuelSim.KINDS.zip,
			"one list of travel kinds"
		)
		for name, k in DuelSim.KINDS do
			check(EnemySim.TRAVEL_KINDS[name] == k, name .. " the same on both")
		end
		local es = fs.readFile("src/server/Services/EnemyService.luau")
		check(string.find(es, "if ev.duel then", 1, true) ~= nil, "the anchor goes out with a duel move")
		local rs = fs.readFile("src/server/Services/RivalService.luau")
		check(
			string.find(rs, "area = if e.arena then nil else Config.Duel.mobility.area", 1, true) ~= nil,
			"a rival keeps to its area"
		)
		local cc = fs.readFile("src/client/Controllers/CombatClient.luau")
		check(
			string.find(cc, "duelTravel(ev)", 1, true) ~= nil
				and string.find(cc, '"wallrun", "zip"', 1, true) ~= nil,
			"devices read the moves"
		)
		check(string.find(cc, "SwingFx.robotLine", 1, true) ~= nil, "a swing's line to its anchor")
		local er = fs.readFile("src/client/Controllers/EnemyRenderer.luau")
		check(
			string.find(er, "function EnemyRenderer.travel(", 1, true) ~= nil,
			"the clip held over the move"
		)
		check(string.find(er, "twinWallRun", 1, true) ~= nil, "laid back on a wall run")
		local NpcAnim = require("../src/shared/NpcAnim")
		for _, name in { "swoop", "rush", "leap", "flip", "swing", "wallrun", "zip" } do
			local clip = NpcAnim.robotClip("flyer", "travel_" .. name)
			check(clip ~= nil and NpcAnim.CLIPS[clip] ~= nil, name .. " has its clip")
			check(
				NpcAnim.robotClip("sniper", "travel_" .. name) == clip,
				name .. " the same on a ground suit"
			)
		end
	end)
end
