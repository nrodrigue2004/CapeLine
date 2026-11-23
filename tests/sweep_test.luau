-- Held beams and breaths (nate 2026-11-23, Everything Left 886: "add a heat ray vision ... and a frost breath ...
-- abilities"): two original moves added as a 9th on their paths (never replacing one of nate's):
--   * Searing Gaze (Fire, number 225): a beam from the eyes, swept with the camera while held; burns robots, cuts walls
--     and scorches the ground (capped a second), builds heat and overheats into a lockout
--   * Rime Breath (Frost, number 226): a cone of frost from the mouth; slows, freezes robots solid after enough of it
--     (a hard hit shatters them), ices the ground (slippery, capped, timed) and freezes water to walk on (put back)
-- Checked: the rows and their numbers, Shared.SweepRules, the caps, the remote, the server and device wiring, the
-- looks, clips, icons and sounds. ONLY="Sweep" runs just these. Called from tests/run.luau.

local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local AbilityRules = require("../src/shared/AbilityRules")
	local ChargeRules = require("../src/shared/ChargeRules")
	local EyeBeams = require("../src/shared/EyeBeams")
	local BuildingState = require("../src/shared/BuildingState")
	local FxPlan = require("../src/shared/FxPlan")
	local HeroAnim = require("../src/shared/HeroAnim")
	local Remotes = require("../src/shared/Remotes")
	local SweepRules = require("../src/shared/SweepRules")
	local A = Config.Abilities
	local SW = Config.Combat.sweep
	local H = SW.heat

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local function near(a: number, b: number, eps: number?): boolean
		return math.abs(a - b) <= (eps or 1e-6)
	end

	test(
		"Sweep: Searing Gaze and Rime Breath are a 9th move on Fire and Frost, numbers 225 and 226",
		function()
			local gaze, breath = A.list.SearingGaze, A.list.RimeBreath
			check(
				gaze ~= nil and gaze.num == 225 and gaze.set == "Fire",
				"Searing Gaze is Fire's, number 225"
			)
			check(
				breath ~= nil and breath.num == 226 and breath.set == "Frost",
				"Rime Breath is Frost's, number 226"
			)
			check(A.byNum[225] == gaze and A.byNum[226] == breath, "the numbers name them")
			check(
				A.order[#A.order - 1] == "SearingGaze" and A.order[#A.order] == "RimeBreath",
				"appended last"
			)
			-- nothing of nate's was replaced: the old moves keep their numbers
			for id, num in
				{
					FreezeBeam = 10,
					Shatter = 15,
					BlizzardDome = 16,
					FlareShot = 41,
					Sunfall = 48,
					HowlingFunnel = 224,
				}
			do
				check(A.list[id] and A.list[id].num == num, id .. " keeps number " .. num)
			end
			for _, set in { "Fire", "Frost" } do
				local n, basics, supers = 0, 0, 0
				for _, row in A.list do
					if row.set == set then
						n += 1
						basics += if row.slot == "basic" then 1 else 0
						supers += if row.slot == "super" then 1 else 0
					end
				end
				check(
					n == 9 and basics == 1 and supers == 1,
					set .. ": 9 moves, still one basic and one super"
				)
			end
			check(Remotes.HeroLoadout.schema[3].max >= 226, "loadouts carry the new numbers")
			for _, row in { gaze, breath } do
				check(row.slot == "skill", row.id .. " is a skill")
				check(SweepRules.kind(row) == row.sweep, row.id .. " is a held " .. tostring(row.sweep))
				check(row.mods and #row.mods == 2 and row.cap ~= nil, row.id .. " has 2 mods and a capstone")
				for r = 1, 5 do
					for m = 1, 2 do
						local e = AbilityRules.effective(Config, row.id, r, m)
						check(
							e ~= nil and (e.hold or 0) > 0 and (e.tick or 0) > 0,
							row.id .. " rank " .. r .. " mod " .. m
						)
					end
				end
				check(
					row.coeff > 0 and BuildingState.abilityStruct(Config.Destruction, row) > 0,
					row.id .. " breaks things"
				)
				check(
					not ChargeRules.aimable(row) and not ChargeRules.chargeable(row),
					row.id .. ": goes off on the press"
				)
				check(row.pts >= 10 and row.pts <= 14, row.id .. " costs like a skill")
				-- original names only: never a real character's or a real power's name
				local name = string.lower(row.name)
				for _, bad in
					{
						"cyclops",
						"superman",
						"optic",
						"heat vision",
						"super breath",
						"freeze breath",
						"laser",
					}
				do
					check(string.find(name, bad, 1, true) == nil, row.id .. " is original (" .. bad .. ")")
				end
			end
			check(gaze.eyes == true and EyeBeams.uses(Config, 0, gaze), "the gaze always leaves the eyes")
			check(
				not EyeBeams.uses(Config, 0, A.list.FreezeBeam),
				"the BEAMS pick still decides for the others"
			)
			check(EyeBeams.clip(gaze) == "eyeChannel", "a held beam stares")
			check(
				breath.freezeAt > 0 and breath.freezeDur > 0 and breath.shatter > 0,
				"the breath freezes and shatters"
			)
			check(breath.pvpCC ~= nil and breath.pvpCC <= 1, "a player is only slowed a short while")
			check(gaze.burn > 0 and gaze.burnCoeff > 0, "the beam sets robots alight")
			-- a full hold is a fair skill's worth, not a super's
			local full = gaze.coeff * (gaze.hold / gaze.tick) + gaze.burn * gaze.burnCoeff
			check(full > 2 and full < 8, string.format("Searing Gaze's full hold %.1f", full))
			local fullB = breath.coeff * (breath.hold / breath.tick)
			check(fullB > 1 and fullB < 6, string.format("Rime Breath's full hold %.1f", fullB))
		end
	)

	test("Sweep: SweepRules heat meter, overheat and lockout", function()
		check(near(SweepRules.heatStep(H, 0, 1, true, 0), H.rise), "rises while on")
		check(SweepRules.heatStep(H, 50, 0.3, false, 0.3) == 50, "waits coolDelay before it cools")
		check(
			near(SweepRules.heatStep(H, 50, 1, false, H.coolDelay + 1), 50 - H.cool),
			"then cools at `cool`"
		)
		check(
			near(SweepRules.heatStep(H, 50, 1, false, H.coolDelay + 0.5), 50 - H.cool * 0.5),
			"only the part past the delay cools"
		)
		check(SweepRules.heatStep(H, 99, 5, true, 0) == H.max, "never past the top")
		check(SweepRules.heatStep(H, 1, 5, false, 9) == 0, "never under 0")
		local h = SweepRules.newHeat(0)
		check(SweepRules.canStart(H, h, 0), "cold: it starts")
		SweepRules.setOn(H, h, true, 0)
		local t = SweepRules.timeLeft(H, 0)
		check(near(t, H.max / H.rise), "a cold beam lasts max / rise")
		check(not SweepRules.overheated(H, SweepRules.heatAt(H, h, t - 0.1)), "not yet")
		check(SweepRules.overheated(H, SweepRules.heatAt(H, h, t)), "overheats at the top")
		SweepRules.overheat(H, h, t)
		local v, locked = SweepRules.meter(H, h, t + 0.01)
		check(locked and v > 0.9, "locked out with the meter full")
		check(not SweepRules.canStart(H, h, t + H.lockout - 0.01), "no beam during the lockout")
		local after = t + H.lockout + 0.01
		check(SweepRules.heatAt(H, h, after) < H.max, "the meter fell during the lockout")
		-- a beam let go early keeps its heat; past `start` it will not start again until it cools
		local w = SweepRules.newHeat(0)
		SweepRules.setOn(H, w, true, 0)
		SweepRules.setOn(H, w, false, H.start / H.rise + 0.05)
		check(not SweepRules.canStart(H, w, H.start / H.rise + 0.1), "too hot to start again at once")
		check(SweepRules.canStart(H, w, H.start / H.rise + H.coolDelay + 2), "and it starts once cooler")
		check(H.lockout >= 2 and H.lockout <= 8 and H.start < H.max, "the lockout and start are sane")
	end)

	test("Sweep: SweepRules steering, caps, chill, shatter, mouth and the water slab", function()
		-- a swing is capped at maxDeg, and a small one lands at once
		local x, y, z = SweepRules.turn(0, 0, -1, 1, 0, 0, 30)
		check(
			near(math.deg(math.acos(-z)), 30, 1e-4) and near(x * x + y * y + z * z, 1),
			"turns 30 degrees, unit"
		)
		local x2, _, z2 = SweepRules.turn(0, 0, -1, 0.1, 0, -1, 30)
		local wx, _, wz = SweepRules.unit(0.1, 0, -1)
		check(near(x2, wx) and near(z2, wz), "a small swing lands on the aim")
		local bx, by, bz = SweepRules.turn(0, 0, -1, 0, 0, 1, 45)
		check(near(bx * bx + by * by + bz * bz, 1) and bz < 0, "straight back still turns 45 only")
		check(SW.turnRate >= 180 and SW.aimRate <= 12, "turn and aim rates are sane")
		-- a token bucket a second
		local b = SweepRules.newBucket(0, 3)
		local n = 0
		for _ = 1, 10 do
			if SweepRules.budget(b, 0, 3) then
				n += 1
			end
		end
		check(n == 3, "3 at once (" .. n .. ")")
		check(not SweepRules.budget(b, 0.2, 3) and SweepRules.budget(b, 0.34, 3), "then 3 a second")
		check(SweepRules.room(5, 10, 6, 24) and not SweepRules.room(6, 10, 6, 24), "per hero")
		check(not SweepRules.room(0, 24, 6, 24), "and on the server")
		local spots = { { x = 0, z = 0 } }
		check(
			not SweepRules.spotFree(spots, 3, 0, 5) and SweepRules.spotFree(spots, 6, 0, 5),
			"spots keep a gap"
		)
		-- chill: builds in the breath, freezes once, fades out of it
		local book = {}
		local _, f1 = SweepRules.chill(book, 7, 0.5, 1.25)
		local _, f2 = SweepRules.chill(book, 7, 0.5, 1.25)
		local _, f3 = SweepRules.chill(book, 7, 0.25, 1.25)
		check(not f1 and not f2 and f3 and book[7] == nil, "freezes at freezeAt, then starts over")
		SweepRules.chill(book, 8, 0.5, 1.25)
		SweepRules.fade(book, { [9] = true }, 0.25, 1.5)
		check(near(book[8], 0.125), "out of the breath it fades")
		SweepRules.fade(book, {}, 1, 1.5)
		check(book[8] == nil, "and is gone")
		-- shatter: a hard hit on a frozen robot, never a tick
		check(SweepRules.shatters(5, 1, 1.2, SW.chill.shatterMin, false), "a hard hit shatters")
		check(not SweepRules.shatters(5, 1, 1.2, SW.chill.shatterMin, true), "a tick never does")
		check(not SweepRules.shatters(5, 1, 0.2, SW.chill.shatterMin, false), "a light hit never does")
		check(not SweepRules.shatters(5, 6, 1.2, SW.chill.shatterMin, false), "thawed: no shatter")
		check(not SweepRules.shatters(nil, 1, 1.2, SW.chill.shatterMin, false), "not frozen: no shatter")
		check(
			SweepRules.shatterBonus(100, 1.5) == 150 and SweepRules.shatterBonus(100, nil) == 0,
			"the bonus"
		)
		local _, my = SweepRules.mouth(0, 10, 0, SW.mouthDrop, 1)
		local _, gy = SweepRules.mouth(0, 10, 0, SW.mouthDrop, 2.4)
		check(near(my, 10 - SW.mouthDrop) and gy < my, "the mouth sits under the eyes, lower on a giant")
		-- the water slab: on the 4-stud voxel grid, covering the sheet, never two that overlap
		local W = SW.water
		local x0, y0, z0, x1, y1, z1 = SweepRules.sheetRegion(5, -1, 7, W.size, W.depth)
		for _, v in { x0, y0, z0, x1, y1, z1 } do
			check(v % 4 == 0, "on the voxel grid")
		end
		check(
			x0 <= 5 - W.size / 2 and x1 >= 5 + W.size / 2 and y1 >= -1 and y0 <= -1 - W.depth,
			"covers the sheet"
		)
		check(W.gap > (W.size + 8) * math.sqrt(2), "two sheets never share a voxel (restores stay exact)")
		check(
			has("src/server/Services/CraterService.luau", "Enum.Material.Ice then"),
			"craters never dig the ice"
		)
	end)

	test("Sweep: caps stay small, phones draw fewer, remotes are rate limited", function()
		local I = SW.ice
		check(I.perHero <= 8 and I.max <= 32 and I.life <= 12, "ice patches are capped and timed")
		check(SW.water.perHero <= 6 and SW.water.max <= 20 and SW.water.life <= 15, "frozen water too")
		check(SW.struct.perSecond <= 4 and SW.struct.serverPerSecond <= 20, "beam cuts a second are capped")
		check(SW.burn.max <= 10 and SW.chill.frozenMax <= 16, "burning and frozen robots per hero are capped")
		for _, t in { SW.sparks, SW.mist } do
			check(t.low <= t.medium and t.medium <= t.high and t.low <= 4, "fewer on a phone")
		end
		local aim = Remotes.CombatAim
		check(
			aim ~= nil and aim.dir == "C2S" and aim.rate <= 12 and aim.schema[2].t == "Vector3",
			"CombatAim: a seq and the aim, rate limited"
		)
		check(aim.rate >= SW.aimRate, "the device's aim rate fits under the limit")
	end)

	test("Sweep: the server owns every hit, burn, freeze, cut and ice patch", function()
		local cs = src("src/server/Services/CombatService.luau")
		for _, needle in
			{
				'require(Shared:WaitForChild("SweepRules"))',
				"return CombatService.startSweep(hero, eff, num, seq, root, dir, sweepKind)",
				"SweepRules.canStart(SW.heat, hero.heat, now)",
				"stepSweeps(t0)",
				"SweepRules.turn(s.dir.X, s.dir.Y, s.dir.Z, s.want.X, s.want.Y, s.want.Z, SW.turnRate * dt)",
				"SweepRules.budget(sweepBucket, now, SW.struct.serverPerSecond)",
				"BuildingService.hit(back, SW.struct.radius",
				"SweepRules.chill(s.chill, c.id, eff.tick, eff.freezeAt or 1.25)",
				"SweepRules.shatters(ice.untilT, os.clock(), coeff, SW.chill.shatterMin, r.k == K.TICK)",
				"ReplaceMaterial(region, 4, Enum.Material.Water, Enum.Material.Ice)",
				"ReplaceMaterial(region, 4, Enum.Material.Ice, Enum.Material.Water)",
				"SweepRules.room(countOf(icePatches, hero), #icePatches, I.perHero, I.max)",
				'Net.on("CombatAim"',
				"CombatService.endSweep(hero, false) -- a held beam or breath: the key came up",
				"and not r.sw then",
				"not FlagService.safe(hero)",
			}
		do
			check(string.find(cs, needle, 1, true) ~= nil, "CombatService: " .. needle)
		end
	end)

	test("Sweep: devices draw it, hold it on touch, show the meter and play the sounds", function()
		local cc = src("src/client/Controllers/CombatClient.luau")
		for _, needle in
			{
				'Net.send("CombatAim", s.seq, want.Unit)',
				"if row.sweep then",
				"stopSweep(false)",
				"SweepRules.overheat(SW.heat, myHeat, now)",
				"function CombatClient.heatState()",
				"SweepFx.start(r.a, row, color, r.d",
				"SweepFx.freeze(r.fz, r.c",
				"SweepFx.shatter(r.fz, r.c, mine)",
			}
		do
			check(string.find(cc, needle, 1, true) ~= nil, "CombatClient: " .. needle)
		end
		-- touch buttons press and release through InputController.set, which fires Pressed and Released
		check(
			has("src/client/Controllers/InputController.luau", "InputController.Released:Fire(action)"),
			"touch"
		)
		check(
			has("src/client/Ui/Hud.luau", '"HeatBar"')
				and has("src/client/Ui/Hud.luau", "CombatClient.heatState()"),
			"HUD meter"
		)
		local fx = src("src/client/Fx/SweepFx.luau")
		for _, needle in
			{
				'AudioController.loop("heatBeam", true)',
				'AudioController.loop("frostBreath", true)',
				'AudioController.play("heatBeamStart"',
				'AudioController.play("frostBreathStart"',
				'AudioController.play("heatScorch"',
				'AudioController.play("freezeSolid"',
				'AudioController.play("iceShatter"',
				"CameraController.push(SW.screen.push)",
				"EyeBeamFx.mergePoint(",
				"QualityController.name",
				"FxLib.emit(",
				"PLACEHOLDER ART",
			}
		do
			check(string.find(fx, needle, 1, true) ~= nil, "SweepFx: " .. needle)
		end
		for _, id in
			{
				"heatBeam",
				"heatBeamStart",
				"heatScorch",
				"frostBreath",
				"frostBreathStart",
				"freezeSolid",
				"iceShatter",
			}
		do
			check(Config.Audio.sounds[id] ~= nil, "sound row " .. id)
		end
		check(
			Config.Audio.sounds.heatBeam.loop and Config.Audio.sounds.frostBreath.loop,
			"the held ones loop"
		)
		check(
			has("src/client/Fx/IceFx.luau", "patch = patch, sheet = sheet"),
			"the ice patches and sheets are dressed"
		)
		-- looks, clips and icons
		local M = Config.FxMoves
		for _, id in { "SearingGaze", "RimeBreath" } do
			check(FxPlan.recipeOf(M, id) ~= nil, id .. " has its recipe")
			local clip = HeroAnim.ABILITY_CLIPS[id]
			check(
				clip ~= nil and HeroAnim.CLIPS[clip] ~= nil and HeroAnim.CLIPS[clip].loop,
				id .. " loops its own clip"
			)
			check(Config.Icons.ability[id] ~= nil, id .. " has an icon cell")
		end
	end)
end
