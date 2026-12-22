-- Prologue fixes from nate's 2026-11-21 03:03Z note: the CAPELINE title off the exposition film, QTE jumps that
-- always land, the prologue private like a mission, and the Skylance fight as a real boss fight (Shared.FakeBoss).
-- Called from tests/run.luau; ONLY="Prologue fix" runs just these. What only Studio can prove is on the Studio
-- list (Tasks.md 318 on).

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local FakeBoss = require("../src/shared/FakeBoss")
	local PrologueCine = require("../src/shared/PrologueCine")

	test("Prologue fix: the film's CAPELINE title is gone before the world's shots", function()
		local film = fs.readFile("src/client/Fx/IntroFilm.luau")
		check(string.find(film, "TweenService:Create(stroke", 1, true) ~= nil, "its ink outline fades too")
		check(string.find(film, "t.Visible = false", 1, true) ~= nil, "hidden once out")
		check(string.find(film, "fl.coldOpen + 0.5", 1, true) ~= nil, "never past the cold open")
		local H = Config.Story.opening.film.titleHold
		check(11 + H.hold + H.out < 13, "out before the cold open ends (title at 11 s, world at 13 s)")
	end)

	test(
		"Prologue fix: the cold open video takes the first coldOpen seconds, the in-engine film stays the fallback",
		function()
			local F = Config.Story.opening.film
			check(type(F.video) == "number" and F.video >= 0, "video id (0 until nate's upload is approved)")
			check(
				type(F.videoVolume) == "number" and F.videoVolume > 0 and F.videoVolume <= 10,
				"a real volume"
			)
			local film = fs.readFile("src/client/Fx/IntroFilm.luau")
			check(
				string.find(film, "vf.IsLoaded", 1, true) ~= nil,
				"never waits on a video that has not loaded"
			)
			check(
				string.find(film, "t >= fl.coldOpen then\n\t\tvideoOff()", 1, false) ~= nil,
				"off at the cold open's end"
			)
			check(
				string.find(film, "fl.events[nextEvent].t < fl.coldOpen", 1, true) ~= nil,
				"its events are in the video"
			)
			check(
				string.find(film, "not (videoOn and t < fl.coldOpen)", 1, true) ~= nil,
				"no actors over the video"
			)
			check(
				string.find(film, "videoOff%(%)\n\tlocal f = folder", 1, false) ~= nil,
				"SKIP and stop end the video"
			)
			local audio = fs.readFile("src/client/Controllers/AudioController.luau")
			check(
				string.find(audio, "if AudioController.musicHush then", 1, true) ~= nil,
				"the music hushes under it"
			)
			-- the renderer's frame data is the game's own film
			local src = fs.readFile("art/intro/film.luau")
			check(string.find(src, "IntroFilm.camera(film, t)", 1, true) ~= nil, "the game's camera")
			check(string.find(src, "HeroAnim.sample", 1, true) ~= nil, "the game's clips")
		end
	)

	test("Prologue fix: the long hop's ledge holds, and landings are set on the roof", function()
		-- the ledge jump ends in the air and holds there; every other arc lands on its spot
		local o = {
			roofs = {
				{ 0, 60, 0 },
				{ 30, 62, 0 },
				{ 60, 64, 0 },
				{ 90, 60, 0 },
				{ 120, 66, 0 },
				{ 150, 62, 0 },
			},
			roofHalf = { { 8, 8 }, { 8, 8 }, { 8, 8 }, { 8, 8 }, { 8, 8 }, { 8, 8 } },
		}
		local Q = Config.Story.opening.qte
		local segs = PrologueCine.beat(Config, o, "chase", Q.grab)
		local hangs = 0
		for _, s in segs do
			if s.hang then
				hangs += 1
				check(s.land == "wallGrab", "the hang is the ledge grab")
			end
		end
		-- (gaps155, nate: "he jumps inside the building ... double jumps back on top") no hop falls short now (grab 0)
		check(Q.grab == 0 and hangs == 0, "no ledge hang in the chase: " .. hangs)
		for hop = 2, 6 do
			for _, s in PrologueCine.beat(Config, o, "chase", hop) do
				check(not s.hang, "hop " .. hop .. " lands on the roof")
			end
		end
		local qte = fs.readFile("src/client/Fx/PrologueQte.luau")
		check(
			string.find(qte, "MoveController.holdTravel(true)", 1, true) ~= nil,
			"the hang holds the flight"
		)
		check(string.find(qte, "settle(m.seg", 1, true) ~= nil, "landings settle on the surface")
		local L = Q.land
		check(L.flat > 0 and L.high > 0 and L.above > L.high and L.below > L.high, "landing tolerances")
	end)

	test("Prologue fix: the prologue is a private phase, like a mission run", function()
		local svc = fs.readFile("src/server/Services/OpeningService.luau")
		check(string.find(svc, "r.phase = PhaseService.open()", 1, true) ~= nil, "a phase per run")
		local _, closes = string.gsub(svc, "PhaseService.close%(r.phase%)", "")
		check(closes >= 3, "closed on finish, stop and leaving: " .. closes)
		local fx = fs.readFile("src/client/Fx/PrologueFx.luau")
		check(
			not string.find(fx, "for _, d in char:GetDescendants() do", 1, true),
			"bodies are PhaseClient's to hide (no second veil)"
		)
	end)

	test("Prologue fix: Skylance's boss fight has phases, telegraphs and a way through", function()
		local K = Config.Story.opening.boss
		local crack = Config.Enemies.fakes.crack
		check(FakeBoss.phaseOf(Config, 1) == 1, "phase 1 at full health")
		check(FakeBoss.phaseOf(Config, K.phases[1] - 0.01) == 2, "phase 2")
		check(FakeBoss.phaseOf(Config, K.phases[2] - 0.01) == 3, "phase 3")
		check(K.phases[2] > crack, "every phase plays before the face cracks")
		-- a whole fight on the clock: Skylance loses health steadily; every phase breaks once, attacks alternate,
		-- each strike comes its warning after its telegraph
		local st = FakeBoss.new(Config, 0)
		local breaks, warns, strikes = {}, {}, 0
		local pendingAt: number? = nil
		local kinds = {}
		local t = 0
		while t < 90 do
			local frac = math.max(crack, 1 - t / 90 * (1 - crack))
			for _, ev in FakeBoss.step(Config, st, t, frac, 0, 0, 20, 5, 0.3) do
				if ev.kind == "break" then
					table.insert(breaks, ev.phase)
					check(not FakeBoss.open(st, t), "untouchable as it breaks")
				elseif ev.kind == "warn" then
					warns[ev.attack.id] = (warns[ev.attack.id] or 0) + 1
					kinds[st.phase .. ev.attack.id] = true
					pendingAt = t + ev.attack.warn
				elseif ev.kind == "strike" then
					strikes += 1
					check(pendingAt ~= nil and t >= (pendingAt :: number) - 1e-6, "struck after its warning")
				end
			end
			t += 0.2
		end
		check(#breaks == 2 and breaks[1] == 2 and breaks[2] == 3, "two phase breaks in order")
		check(
			kinds["1LanceDash"] and kinds["2SpearRain"] and kinds["3Cyclone"],
			"each phase has its own attack"
		)
		check(strikes >= 15, "a real fight, not a few blows: " .. strikes)
		-- hit shapes: a dash lane through the hero hits it, beside it misses
		local a = FakeBoss.attack(Config, 1, 1, 0, 0, 20, 0, 0)
		check(
			FakeBoss.hits(a, 20, 0) and not FakeBoss.hits(a, 20, 12) and not FakeBoss.hits(a, -5, 0),
			"dash lane"
		)
		local rain = FakeBoss.attack(Config, 2, 1, 0, 0, 20, 0, 0)
		check(
			rain.shape == "circles" and FakeBoss.hits(rain, 20, 0),
			"the rain always has a ring on the hero"
		)
		local cyc = FakeBoss.attack(Config, 3, 1, 0, 0, 20, 0, 0)
		check(cyc.shape == "ring" and FakeBoss.hits(cyc, 3, 3) and not FakeBoss.hits(cyc, 30, 0), "cyclone")
		-- the hero can never be beaten by it: each hit is small and the prologue's floor holds
		for _, A in { K.attacks.dash, K.attacks.rain, K.attacks.cyclone } do
			check(A.hurt <= 0.15 and A.warn >= 0.7, "fair: small hits with a readable warning")
		end
		check(Config.Story.opening.fight.lowHealth <= 0.2, "the fight is not cut short by its own hits")
		-- wiring: the server drives it, the device draws the bar and lines
		local svc = fs.readFile("src/server/Services/OpeningService.luau")
		check(string.find(svc, "bossTick(r, pos, now)", 1, true) ~= nil, "ticked in the fight beat")
		check(
			string.find(svc, 'Net.fire("BossAttack", r.player', 1, true) ~= nil,
			"telegraphs to the hero only"
		)
		local boot = fs.readFile("src/client/init.client.luau")
		check(string.find(boot, "FakeBossHud.init()", 1, true) ~= nil, "the boss bar")
		check(
			Config.Story.opening.boss.lines[2] ~= nil and Config.Story.opening.boss.lines[3] ~= nil,
			"its phase lines"
		)
		check(FakeBoss.phaseOf(Config, crack) == 3, "the crack ends phase 3")
	end)

	test("Skylance fun pass: openings after its big moves, no blinking away (nate 2026-11-22)", function()
		local K = Config.Story.opening.boss
		-- the dash stops just past the hero, not 56 studs behind them, and sticks there open
		local a = FakeBoss.attack(Config, 1, 1, 0, 0, 20, 0, 0)
		check(
			a.dash ~= nil and a.dash[1] > 20 and a.dash[1] <= 20 + K.attacks.dash.past + 0.01,
			"lands just past"
		)
		check((a.open or 0) >= 2, "stuck long enough to punish")
		local cyc = FakeBoss.attack(Config, 3, 1, 0, 0, 20, 0, 0)
		check((cyc.open or 0) >= 1.2, "dizzy after its cyclone")
		check(K.exposed > 1, "hits in an opening land harder")
		-- the next attack waits out the opening
		local st = FakeBoss.new(Config, 0)
		local warnAt: number? = nil
		local t = 0
		while t < 12 do
			for _, ev in FakeBoss.step(Config, st, t, 1, 0, 0, 20, 0, 0.3) do
				if ev.kind == "warn" then
					if warnAt then
						check(t - warnAt >= a.warn + (a.open or 0) - 1e-6, "no attack during the opening")
					end
					warnAt = t
				end
			end
			t += 0.1
		end
		-- its own AI: plants after a throw, sidesteps only every few throws, lets a hero close in
		local S = Config.Enemies.Skylance
		if S then
			check(
				(S.dash.every or 1) >= 2 and (S.dash.plant or 0) > 0,
				"rare sidesteps, planted after throws"
			)
			check(S.keep.min <= 14, "a melee hero can reach it")
		end
		local svc = fs.readFile("src/server/Services/OpeningService.luau")
		check(string.find(svc, "EnemyService.holdDash(id, true)", 1, true) ~= nil, "no sidestep in the fight")
		check(
			string.find(svc, "EnemyService.expose(fid", 1, true) ~= nil,
			"the opening is real on the server"
		)
		local fin = fs.readFile("src/client/Fx/FinisherFx.luau")
		check(string.find(fin, 'ev.k == "open"', 1, true) ~= nil, "the device calls the opening")
	end)
end
