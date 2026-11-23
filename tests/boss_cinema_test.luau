-- Boss cinema (2026-11-23, Everything Left 884; nate: "these boss fights aren't hitting because they aren't cinematic at
-- all and aren't fun or satisfying"): every boss fight (the world bosses, the War-Frame, the mission bosses, the famous
-- fakes, the evil twin) gets an entrance (name card, slam, camera push in), readable wind-ups (glow, rising whine),
-- punish windows (dazed stars, bigger numbers), staggers at its phase lines, hit feel on it and a finisher (orbit,
-- victory sting); Act 1's fakes and bosses now fight on boss scripts too, and no mission boss is a damage sponge solo.
-- Shared.BossCinema, Config.Cinema.boss, Fx.BossFightFx. Called from tests/run.luau. ONLY="Boss cinema" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local BossCinema = require("../src/shared/BossCinema")
	local FakeBoss = require("../src/shared/FakeBoss")
	local CB = Config.Cinema.boss
	local S = Config.Story

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end

	-- every fight step of every story mission (both sides, branches included), with its mission
	local function fights(): { { step: any, m: any } }
		local out, seen = {}, {}
		local function scan(t: any, m: any)
			if type(t) ~= "table" or seen[t] then
				return
			end
			seen[t] = true
			if t.kind == "boss" or t.kind == "fake" or t.kind == "twin" or t.kind == "warframe" then
				table.insert(out, { step = t, m = m })
			end
			for _, v in t do
				scan(v, m)
			end
		end
		for _, m in S.missions do
			scan(m.hero, m)
			scan(m.villain, m)
		end
		return out
	end

	test("Boss cinema: every mission fight has its name card (name and title)", function()
		local list = fights()
		check(#list >= 15, "the story's fights are found (" .. #list .. ")")
		for _, f in list do
			local name, title = BossCinema.introCard(Config, f.step)
			local what = (f.step.enemy or f.step.kind) .. " in " .. tostring(f.m.id)
			check(type(name) == "string" and name ~= "", what .. " has a card name")
			check(type(title) == "string" and title ~= "", what .. " has a card title")
		end
		local n, t = BossCinema.introCard(Config, { kind = "fake", enemy = "Radiant" })
		check(n == "RADIANT" and t == "THE GOLDEN DAWN", "a fake's own title")
		local n2, t2 =
			BossCinema.introCard(Config, { kind = "boss", enemy = "Radiant", dress = "RadiantMk2" })
		check(n2 == "RADIANT MK II" and t2 == "GATEKEEPER OF HERO HALL", "a dress's name and title")
		local n3 = BossCinema.introCard(Config, { kind = "warframe" })
		check(n3 == string.upper(Config.Boss.bosses.NullWarFrame.name), "the battle form's card")
	end)

	test(
		"Boss cinema: every mission boss and fake fights on a boss script (telegraphs, openings, breaks)",
		function()
			for _, f in fights() do
				local st = f.step
				if st.kind == "boss" or st.kind == "fake" then
					local K = st.script and S.bossScripts[st.script]
					check(K ~= nil, st.enemy .. " in " .. tostring(f.m.id) .. " has a boss script")
					if K and st.kind == "fake" then
						check(
							K.phases[#K.phases] > Config.Enemies.fakes.crack,
							st.script .. ": its phase lines sit above the face crack"
						)
					end
				end
			end
			-- Act 1's new scripts: slower to read, gentle hits, an opening in every phase, both breaks before a crack
			for _, name in { "radiant", "bulwark", "skylance", "warden", "hunter" } do
				local K = S.bossScripts[name]
				check(
					K ~= nil and K.moves ~= nil and #K.moves == #K.phases + 1,
					name .. ": a move list per phase"
				)
				for p, list in K.moves do
					local opens = false
					for _, mv in list do
						local a = K.attacks[mv]
						check(a ~= nil, name .. " phase " .. p .. ": " .. mv)
						opens = opens or (a ~= nil and (a.open or 0) > 0)
					end
					check(opens, name .. " phase " .. p .. " leaves an opening")
				end
				for mv, a in K.attacks do
					check(
						math.min(a.warn, a.warnFast or a.warn) >= 1.1,
						name .. " " .. mv .. ": telegraphed 1.1 s+ (Act 1)"
					)
					check(a.hurt <= 0.12, name .. " " .. mv .. ": an Act 1 hit is gentle")
					if a.open then
						check(S.openWords[a.id] ~= nil, a.id .. " has its open word")
					end
				end
				local st = FakeBoss.new(Config, 0, K)
				local seen = { breaks = 0, opens = 0, warns = 0 }
				local floor = if K.phases[2] > 0.5 then 0.51 else 0.05
				for t = 0, 120, 0.1 do
					local hp = math.max(floor, 1 - t / 100)
					for _, ev in FakeBoss.step(Config, st, t, hp, 0, 0, 20, 5, 0.3) do
						if ev.kind == "break" then
							seen.breaks += 1
						elseif ev.kind == "warn" then
							seen.warns += 1
						elseif ev.kind == "strike" and (ev.attack.open or 0) > 0 then
							seen.opens += 1
						end
					end
				end
				check(seen.breaks == 2, name .. " staggers at both phase lines (" .. seen.breaks .. ")")
				check(seen.warns > 8 and seen.opens > 3, name .. " attacks and opens up through the fight")
			end
		end
	)

	test("Boss cinema: no mission boss is a damage sponge for one hero at its mission's level", function()
		local done = {}
		for _, f in fights() do
			local st = f.step
			if (st.kind == "boss" or st.kind == "fake") and st.enemy then
				local key = st.enemy .. ":" .. tostring(st.hpMult) .. ":" .. f.m.minLevel
				if not done[key] then
					done[key] = true
					local s = BossCinema.soloSeconds(
						Config,
						st.enemy,
						f.m.minLevel,
						st.hpMult or 1,
						st.kind == "fake"
					)
					check(
						s >= CB.solo.min and s <= CB.solo.max,
						string.format(
							"%s (mission %s, level %d): %.0f s solo",
							st.enemy,
							f.m.id,
							f.m.minLevel,
							s
						)
					)
				end
			end
		end
	end)

	test("Boss cinema: the rules (push in, eye, whine, glow, numbers, hit stop, lines, orbit)", function()
		local I = CB.intro
		check(
			BossCinema.introK(Config, 0) == 0 and BossCinema.introK(Config, I.seconds) == 0,
			"eases from and back"
		)
		check(BossCinema.introK(Config, I.seconds / 2) == 1, "held in the middle")
		check(I.seconds <= 3, "short: the fight starts at once")
		for _, d in { 5, 20, 80 } do
			local eye = BossCinema.introEye(Config, 0, 0, 0, d, 0, 0, 10)
			local gap = math.sqrt((eye[1] - d) ^ 2 + eye[3] ^ 2)
			check(gap >= I.near - 1e-6, "the eye never runs into the boss (" .. d .. ")")
			check(eye[2] > 0, "the eye stands up over the hero")
		end
		check(
			(CB.windup.whine.n == 1 and CB.windup.whine.row == "bossWindup")
				or BossCinema.whinePitch(Config, 1) < BossCinema.whinePitch(Config, CB.windup.whine.n),
			"the whine rises (Lane B's rising bossWindup clip, or rising pitches)"
		)
		check(BossCinema.whineAt(Config, CB.windup.whine.n, 1) < 1, "every whine plays before the hit")
		check(BossCinema.glowAt(Config, 1) < BossCinema.glowAt(Config, 0), "the glow grows to the hit")
		check(BossCinema.numberScale(Config, false, true) == 1, "a robot's numbers stay as they are")
		check(
			BossCinema.numberScale(Config, true, true) > BossCinema.numberScale(Config, true, false)
				and BossCinema.numberScale(Config, true, false) > 1,
			"a boss's numbers read bigger, more in its opening"
		)
		check(
			BossCinema.hitStop(Config, true, false, 10, 0, false) == CB.hit.stop,
			"a big hit on a boss stops"
		)
		check(BossCinema.hitStop(Config, false, true, 10, 0, false) > 0, "any hit in its opening stops")
		check(BossCinema.hitStop(Config, false, false, 10, 0, false) == 0, "a small hit outside it does not")
		check(BossCinema.hitStop(Config, true, false, 10, 9.95, false) == 0, "at most one every gap")
		check(BossCinema.hitStop(Config, true, true, 10, 0, true) == 0, "Reduce flashing: none")
		check(CB.hit.stop >= 0.08 and CB.hit.stop <= 0.12, "a brief freeze")
		check(BossCinema.crossed({ 0.66, 0.33 }, 0.7, 0.6) == 1, "the first line")
		check(BossCinema.crossed({ 0.66, 0.33 }, 0.7, 0.3) == 2, "a big drop names the lowest line")
		check(BossCinema.crossed({ 0.66, 0.33 }, 0.6, 0.5) == nil, "no line crossed")
		local a0 = BossCinema.orbitAt(Config, 0)
		local a1 = BossCinema.orbitAt(Config, CB.finish.seconds)
		check(a0 == 0 and math.abs(a1 - CB.finish.turn) < 1e-6, "the orbit turns its whole way")
		for _, row in { CB.opening.stars, CB.stagger.chunks } do
			check(
				BossCinema.count(row, "low") <= BossCinema.count(row, "medium")
					and BossCinema.count(row, "medium") <= BossCinema.count(row, "high"),
				"counts by preset (phones get fewer)"
			)
		end
		check(
			BossCinema.count(CB.opening.stars, "nope") == CB.opening.stars.medium,
			"an unknown preset reads medium"
		)
	end)

	test(
		"Boss cinema: the server names every fight's start and end; the device plays all six beats",
		function()
			local ms = src("src/server/Services/MissionService.luau")
			local n = 0
			for _ in string.gmatch(ms, "bossIntro%(run, track,") do
				n += 1
			end
			check(n >= 4, "boss, fake, twin and War-Frame steps send their entrance (" .. n .. ")")
			check(
				has(ms, "bossDown(run, enemyId, by, p, nil, t)"),
				"every mission boss's last hit sends the finisher"
			)
			check(has(ms, "bossDown(run, enemyId, by, p, member)"), "your evil twin's too, to you")
			check(has(ms, "bossDown(run, track.fakeId"), "a fake's face crack too")
			check(has(ms, "track.bossId or track.fakeId"), "the fakes run the boss script")
			check(has(ms, "id = id, -- (EL 884) the device glows"), "wind-ups name their boss")
			local os_ = src("src/server/Services/OpeningService.luau")
			check(has(os_, 'k = "intro"') and has(os_, 'k = "dead"'), "the prologue's Skylance fight too")
			local fx = src("src/client/Fx/BossFightFx.luau")
			for _, k in { '"intro"', '"warn"', '"strike"', '"open"', '"phase"', '"dead"', '"land"' } do
				check(has(fx, "k == " .. k), "BossFightFx plays " .. k)
			end
			check(has(fx, 'AudioController.play("bossIntro")'), "the entrance sting")
			check(has(fx, 'AudioController.play("bossStagger"'), "Lane B's stagger sting")
			check(has(fx, "CB.finish.sting") and CB.finish.sting == "bossDefeated", "the victory sting")
			check(has(fx, "CinemaHud.nameCard("), "the name card")
			check(has(fx, "CameraController.bossShot("), "the camera shots")
			check(has(fx, "CombatClient.bossOf = bossOf"), "the hit feel hook")
			check(has(fx, "QualityController.name"), "counts by preset")
			check(Config.Audio.sounds.bossIntro and Config.Audio.sounds.bossStagger, "Lane B's rows exist")
			check(Config.Audio.sounds[CB.windup.whine.row] ~= nil, "the whine's row exists")
			check(has(src("src/client/init.client.luau"), "BossFightFx.init()"), "started on the device")
			local cam = src("src/client/Controllers/CameraController.luau")
			check(has(cam, "bossShot = nil -- and a boss's entrance"), "any key or tap skips a boss shot")
			check(has(cam, "CamClear.spot(aim, eye"), "a boss shot never goes through a wall")
			check(has(cam, "CameraController.reduceMotion"), "Reduce flashing and Camera motion respected")
			local cc = src("src/client/Controllers/CombatClient.luau")
			check(
				has(cc, "BossCinema.numberScale(Config, bossHit, bossOpen)"),
				"a boss's damage numbers read bigger"
			)
			check(has(cc, "BossCinema.hitStop("), "a hit stop on big hits on a boss")
		end
	)
	test(
		"Boss cinema: the world boss push-in waits for the landing (no live Boss.schedule on devices)",
		function()
			local C = T.Config
			check(
				math.abs(C.Cinema.boss.landShot - (C.Boss.schedule.landing * 0.8 + 0.2)) < 1e-6,
				"Cinema.boss.landShot follows Boss.schedule.landing"
			)
		end
	)
end
