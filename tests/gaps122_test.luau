-- gaps122 (nate 2026-12-18): side quests name the story mission they wait for, a handful open right after the
-- prologue, and the duel camera's robustness pass. ONLY="Gaps122"
local fs = require("@lune/fs")

return function(env: any)
	local test, check, Config = env.test, env.check, env.Config
	local SideQuestPlan = require("../src/shared/SideQuestPlan")
	local StoryPlan = require("../src/shared/StoryPlan")
	local ProfileSchema = require("../src/shared/ProfileSchema")

	-- (2026-12-25) the bench took The Big Parade and The Carousel out of the early set; the district chains bring it
	-- back over 3 and 5
	local NEAR = { at3 = 2, at5 = 3 }
	local EARLY = { "CurfewBell", "LastTrain", "BigParade" }
	local LATER = { Carousel = 4, PerfectStreet = 5 } -- the park (hub floor) and the suburbs (floor 5)
	local ORIGIN = { "AshgroveTest", "StarbloodCalling", "LastOwner", "SuitRecall", "TakenMaster" }

	local function afterPrologue(origin: number): any
		local c = ProfileSchema.newCharacter()
		c.origin = origin
		c.story.missions = StoryPlan.setBit(0, 1)
		return c
	end

	test("Gaps122 side quests: a handful open right after the prologue for every origin and side", function()
		local origins = #Config.Creator.origins
		for o = 1, origins do
			for _, side in { "hero", "villain" } do
				local c = afterPrologue(o)
				local open3, open5 = 0, 0
				for _, chain in Config.SideQuests.chains do
					if not chain.dev and not chain.event then
						if SideQuestPlan.state(Config, c, chain, 3, side) == "open" then
							open3 += 1
						end
						if SideQuestPlan.state(Config, c, chain, 5, side) == "open" then
							open5 += 1
						end
					end
				end
				check(
					open3 >= NEAR.at3,
					string.format("origin %d %s: %d open at level 3 (the prologue's end)", o, side, open3)
				)
				check(open5 >= NEAR.at5, string.format("origin %d %s: %d open at level 5", o, side, open5))
			end
		end
		for _, id in EARLY do
			local chain = SideQuestPlan.chain(Config, id)
			check(
				chain ~= nil and chain.unlock.story == 1 and chain.unlock.level == 3,
				id .. ": story 1, level 3"
			)
		end
		for id, lv in LATER do
			local chain = SideQuestPlan.chain(Config, id)
			check(
				chain ~= nil and chain.unlock.story == 1 and chain.unlock.level == lv,
				id .. ": story 1, level " .. lv
			)
		end
		for _, id in ORIGIN do
			local chain = SideQuestPlan.chain(Config, id)
			check(
				chain ~= nil and chain.unlock.story == 1 and chain.unlock.level == 5,
				id .. ": story 1, level 5"
			)
		end
		-- before the prologue nothing opens, and the reason names mission 1
		local fresh = ProfileSchema.newCharacter()
		fresh.origin = 1
		local st, why, n =
			SideQuestPlan.state(Config, fresh, SideQuestPlan.chain(Config, "LastTrain"), 3, "hero")
		check(st == "locked" and why == "story" and n == 1, "a fresh hero waits for the prologue")
	end)

	test("Gaps122 side quests: the locked message names the mission", function()
		local m3 = Config.Story.missions[3].name
		check(
			SideQuestPlan.storyLockText(Config, 3)
				== "Clear mission 3 (" .. m3 .. ") first to open that side quest",
			"Act 1 names the mission: " .. SideQuestPlan.storyLockText(Config, 3)
		)
		-- a later act counts its missions from 1
		for num, m in Config.Story.missions do
			local act = StoryPlan.actOf(Config, num)
			if act > 1 then
				local ref = SideQuestPlan.missionRef(Config, num)
				check(string.find(ref, "Act " .. act .. ", mission ", 1, true) == 1, ref)
				check(string.find(ref, m.name, 1, true) ~= nil, ref .. " has the name")
				break
			end
		end
		check(
			SideQuestPlan.missionRef(Config, 999) == "the next story mission",
			"an unknown number never errors"
		)
		check(
			SideQuestPlan.fixedText(SideQuestPlan.storyLockText(Config, 3), 90) == nil,
			"fixed text that fits"
		)
		-- accept passes the number through (the Journal press's toast)
		local c = afterPrologue(1)
		local chain = SideQuestPlan.chain(Config, "IronTide")
		local ok, why, n = SideQuestPlan.accept(Config, c, chain, 30, "hero", true)
		check(not ok and why == "story" and n == chain.unlock.story, "accept says which mission")
		-- the wiring: the server sends n, the toast and the Journal use the names
		local svc = fs.readFile("src/server/Services/SideQuestService.luau")
		check(
			string.find(svc, "why = why, bit = chain.bit, n = n", 1, true) ~= nil,
			"the Journal press's refusal carries the number"
		)
		local toasts = fs.readFile("src/client/Ui/Toasts.luau")
		check(string.find(toasts, "SideQuestPlan.storyLockText(Config, data.n)", 1, true) ~= nil, "the toast")
		local journal = fs.readFile("src/client/Ui/Journal.luau")
		check(
			string.find(journal, "SideQuestPlan.missionRef(Config, r.n or 0)", 1, true) ~= nil,
			"the Journal row"
		)
	end)
	test("Gaps122 camera: a deliberate turn lets go of the lock, small aim nudges never do", function()
		local LockRules = require("../src/shared/LockRules")
		local D = Config.Combat.lock.duel
		-- a mouse or thumb nudging aim: 1.5 degrees a frame at 60 FPS for 3 s never breaks
		local t, broke = 0, false
		for _ = 1, 180 do
			local b
			t, b = LockRules.dragBreak(D, t, 1.5 * (if math.random() < 0.5 then 1 else -1), 1 / 60)
			broke = broke or b
		end
		check(not broke, string.format("nudges hold the lock (tally %.1f)", t))
		-- one swipe: 60 degrees over 0.25 s breaks, at 30 and at 60 FPS
		for _, fps in { 30, 60 } do
			t, broke = 0, false
			local frames = math.ceil(0.25 * fps)
			for _ = 1, frames do
				local b
				t, b = LockRules.dragBreak(D, t, 60 / frames, 1 / fps)
				broke = broke or b
			end
			check(broke, fps .. " FPS: a 60 degree swipe lets go")
		end
		-- a slow drift of 10 degrees a second never breaks (the tally fades)
		t, broke = 0, false
		for _ = 1, 600 do
			local b
			t, b = LockRules.dragBreak(D, t, 10 / 60, 1 / 60)
			broke = broke or b
		end
		check(not broke, "a slow drift holds")
		-- NaN in, nothing breaks and the tally resets
		local t2, b2 = LockRules.dragBreak(D, 5, 0 / 0, 1 / 60)
		check(t2 == 0 and not b2, "NaN turn")
		check(D.breakTurn >= 30 and D.breakTurn <= 60, "breakTurn in a sane band")
	end)

	test("Gaps122 camera: running or flying off lets go; a dash out and the boss keep it", function()
		local LockRules = require("../src/shared/LockRules")
		local D = Config.Combat.lock.duel
		check(not LockRules.leave(D, 40, 60, 0.5, false), "mid-fight (just attacked): kept")
		check(not LockRules.leave(D, 18, 80, 3, false), "a dash out inside leaveNear: kept")
		check(LockRules.leave(D, 30, 60, 3, false), "flying away past leaveNear: let go")
		check(not LockRules.leave(D, 30, 5, 3, false), "circling at 30 studs: kept")
		check(LockRules.leave(D, D.leaveDist + 1, 0, 3, false), "past leaveDist: let go")
		check(not LockRules.leave(D, 150, 80, 9, true), "the boss: kept")
		check(not LockRules.leave(D, 0 / 0, 0, 9, false), "NaN distance: kept")
		check(D.leaveNear > D.lunge.max, "a lunge never lands past leaveNear")
	end)

	test("Gaps122 camera: the hidden timer, long frames and the wiring", function()
		local LockRules = require("../src/shared/LockRules")
		check(LockRules.hiddenStep(0, 30, false, 0.25) == 0.25, "a stale sight check adds at most the cap")
		check(LockRules.hiddenStep(1, 0.2, true, 0.25) == 0, "seen resets")
		check(LockRules.hiddenStep(0, 0 / 0, false, 0.25) == 0, "NaN elapsed")
		check(LockRules.camDt(0.5) == 1 / 20 and LockRules.camDt(0 / 0) == 0, "camDt caps and NaN")
		check(LockRules.camDt(1 / 60) == 1 / 60, "a normal frame unchanged")
		-- the duel still keeps the at-least-6-studs rule
		local D = Config.Combat.lock.duel
		local _, _, pull = LockRules.duel(D, 0, 0.2, 1, 0, 0)
		check(pull >= 6, "pullMin 6 kept: " .. pull)
		local src = fs.readFile("src/client/Controllers/LockClient.luau")
		for _, needle in
			{
				"LockRules.dragBreak(",
				"LockRules.leave(",
				"LockRules.hiddenStep(",
				"lastSight = os.clock()",
				"CameraController.shotActive()",
				"CamClear.cast(look, at)",
				"not isPvp(softId)",
				"flickAt = os.clock()",
				"D.pause",
				"dist >= 0.5",
			}
		do
			check(string.find(src, needle, 1, true) ~= nil, "LockClient: " .. needle)
		end
		local cc = fs.readFile("src/client/Controllers/CameraController.luau")
		check(
			string.find(cc, "function CameraController.shotActive", 1, true) ~= nil,
			"CameraController.shotActive"
		)
	end)
end
