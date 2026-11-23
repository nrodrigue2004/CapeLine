-- Fun fights (nate 2026-11-22: "that first boss fight with skylance is not satisfying to play. Get a few hits in,
-- teleports behind you ... Make sure other enemies and bosses are fun and satisfying to fight"): every world boss's
-- signature heavy move leaves a real opening (it stops, takes more), and the robots' big lunges (dives, charges) end
-- dazed. Called from tests/run.luau. ONLY="Fun fights" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local BossSim = require("../src/shared/BossSim")
	local EnemySim = require("../src/shared/EnemySim")
	local Status = require("../src/shared/Status")
	local Rng = require("../src/shared/Rng")

	test("Fun fights: every world boss has a signature move that leaves an opening", function()
		local O = Config.Boss.opening
		check(O.time >= 2 and O.mult > 1, "a long enough, worthwhile opening")
		local all = table.clone(Config.Boss.order)
		table.insert(all, "NullWarFrame")
		for _, id in all do
			local cfg = Config.Boss.bosses[id]
			if cfg and cfg.attacks then
				local has = false
				for _, a in cfg.attacks do
					has = has or (O.attacks[a.id] == true and not a.react)
				end
				check(has, id .. " has a signature move with an opening")
			end
		end
	end)

	test("Fun fights: Rustjaw's stomp spends it (still, no attack, hits land harder)", function()
		local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 1e9, 20, 0, Rng.new(4))
		BossSim.step(sim, 6, {})
		local heroes = { { id = 1, x = 10, y = 0, z = 0, alive = true } }
		local openAt: number? = nil
		local t = 6
		while t < 120 and not openAt do
			t += 0.1
			BossSim.step(sim, t, heroes)
			for _, ev in BossSim.drain(sim) do
				if ev.k == "strike" and ev.open then
					openAt = t
				end
			end
		end
		check(openAt ~= nil, "the stomp opened it up")
		local x, z = sim.x, sim.z
		local normal = 1000 * 1
		local dealt = BossSim.damage(sim, "body", normal)
		check(dealt >= normal * Config.Boss.opening.mult - 1e-6, "hits in the opening deal more: " .. dealt)
		local attacked = false
		local stop = (openAt :: number) + Config.Boss.opening.time - 0.2
		while t < stop do
			t += 0.1
			BossSim.step(sim, t, heroes)
			for _, ev in BossSim.drain(sim) do
				if ev.k == "warn" and ev.a ~= "Cannon" then
					attacked = true
				end
			end
		end
		check(not attacked, "no new attack while it is spent")
		check(math.abs(sim.x - x) < 0.01 and math.abs(sim.z - z) < 0.01, "it stands still")
	end)

	test("Fun fights: dives and charges end dazed; Skylance plants and rarely sidesteps", function()
		for _, kind in { "Radiant", "Bulwark" } do
			local c = Config.Enemies[kind]
			local big = c.dive or c.charge
			check(big ~= nil and (big.recover or 0) >= 1, kind .. "'s big move ends dazed")
		end
		local sim = EnemySim.new(Config, {})
		local s = EnemySim.spawn(sim, "Skylance", 0, 0, 0, 10) :: any
		local target = { id = 1, x = 0, y = 3, z = -40, alive = true }
		local shots, dashes, planted = 0, 0, false
		local t = 0
		while t < 20 do
			t += 0.1
			EnemySim.step(sim, t, { target })
			for _, ev in EnemySim.drainEvents(sim) do
				if ev.k == "shot" and ev.e == s.id then
					shots += 1
				elseif ev.k == "dash" and ev.e == s.id then
					dashes += 1
				end
			end
			planted = planted or (s.plantUntil ~= nil and t < s.plantUntil)
		end
		check(shots >= 4, "it keeps throwing: " .. shots)
		check(dashes <= math.ceil(shots / 2), "sidesteps are rare: " .. dashes .. " in " .. shots)
		check(planted, "planted after a throw")
		local _ = Status
	end)

	test(
		"Fun fights: a story boss is hurtable again after every phase break (Skylance and the mission bosses)",
		function()
			local FakeBoss = require("../src/shared/FakeBoss")
			local st = FakeBoss.new(Config, 0)
			local untouchable = false
			local frac, now, hurtTicks, afterBreak = 1, 0, 0, 0
			local broke = 0
			while now < 90 and frac > 0.5 do
				now += 0.1
				for _, ev in FakeBoss.step(Config, st, now, frac, 0, 0, 10, 0, 0.5) do
					if ev.kind == "break" then
						untouchable, broke = true, broke + 1
					end
				end
				-- the servers' tick (OpeningService.bossTick, MissionService)
				if FakeBoss.reopen(st, now, untouchable) then
					untouchable = false
				end
				if not untouchable then
					frac -= 0.004 -- the hero's hits land
					hurtTicks += 1
					if broke > 0 then
						afterBreak += 1
					end
				end
			end
			check(broke == 2, "both phase breaks happened: " .. broke)
			check(frac <= 0.5, "Skylance's face cracks (health " .. frac .. ")")
			check(afterBreak > 0, "hits land after a break")
			check(not FakeBoss.reopen(st, now, true, 2), "a standing Act 3 cell keeps the body untouchable")
		end
	)

	test(
		'Fun fights: the Ctrl flip turns the whole body once (nate 2026-11-23: "the ctrl flip isnt even a flip")',
		function()
			local HeroAnim = require("../src/shared/HeroAnim")
			local F = Config.Move.mobility.acrobat.flip
			check(math.abs(HeroAnim.CLIPS.flip.dur - F.time) < 1e-6, "the clip lasts as long as the flip")
			check(F.time >= 0.4, "long enough to read")
			-- a one-shot mode clip plays from its own start, whatever the clock says
			local clock = 1234.5
			local mid = HeroAnim.sample("flip", HeroAnim.modeTime("flip", clock, F.time / 2))
			check(
				math.abs(mid.Root[1] + 180) < 1,
				"half way through the body is upside down: " .. mid.Root[1]
			)
			local q = HeroAnim.sample("flip", HeroAnim.modeTime("flip", clock, F.time / 4))
			check(q.Root[1] < -45 and q.Root[1] > -135, "a quarter turn a quarter of the way")
			check(
				HeroAnim.modeTime("fly", clock, 0.1) == clock,
				"a looping mode clip still runs on the clock"
			)
			local src = require("@lune/fs").readFile("src/client/Controllers/HeroAnimator.luau")
			check(
				string.find(src, "HeroAnim.modeTime(r.modeTo", 1, true) ~= nil,
				"the animator samples the mode clip from its start"
			)
		end
	)

	test('Fun fights: a superhero melts regular robots (nate 2026-11-23: "one bot can kill me")', function()
		local Formulas = require("../src/shared/Formulas")
		local L = 5
		local hp = Formulas.health(Config, L, 0, Config.Classes.default)
		-- the hero's power basic (Zap Bolt 0.6 every 0.5 s) with the superhero power bonus
		local basic = Config.Abilities.list.ZapBolt
		local heroDps = Formulas.power(Config, L, 0) * basic.coeff * Config.Combat.powerDamage.basic / 0.5
		local skillHit = Formulas.power(Config, L, 0) * 1.0 * Config.Combat.powerDamage.skill
		check(skillHit >= 2 * Formulas.power(Config, L, 0), "a 1.0 power skill hits for twice the power")
		local worst, worstKind = 0, ""
		for kind, c in Config.Enemies do
			if
				type(c) == "table"
				and c.hp
				and c.ai
				and c.on ~= false
				and not c.elite
				and not c.miniBoss
				and not c.twin
				and not c.boss
			then
				local sim = EnemySim.new(Config, {})
				local ok, e = pcall(EnemySim.spawn, sim, kind, 0, 3, 0, L)
				if ok and e then
					local hero = { id = 1, x = 0, y = 3, z = -14, alive = true }
					local dmg, t = 0, 0
					while t < 12 do
						t += 0.1
						EnemySim.step(sim, t, { hero })
						for _, ev in EnemySim.drainEvents(sim) do
							if ev.k == "hit" and ev.hero == 1 then
								dmg += ev.damage
							end
						end
					end
					local ttk = (e :: any).maxHealth / heroDps
					local share = dmg / 12 * ttk / hp
					if share > worst then
						worst, worstKind = share, kind
					end
				end
			end
		end
		print(string.format("    worst trade: %s takes %.0f%% of the hero's health", worstKind, worst * 100))
		check(
			worst < 0.2,
			"standing and trading basics, no regular robot takes 20% of a hero's health: " .. worstKind
		)
	end)
end
