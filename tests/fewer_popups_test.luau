-- Fewer popups (EL 906, nate 2026-11-23: "there is just so many. We dont need this many. the player has eyes"):
-- headless (tests/uisim.luau, with a built place) a mission's end with everything it fires at once (the pay, a
-- level up, a step of this week's episode, a side quest step, a weapon mastery level that opens nothing, a new
-- week) and checks how many toasts ever show: the level up is one line, the mission's pay is on its card, the
-- steps are on their trackers. Plus the cut list's rules on their own. Called from tests/run.luau with placePath.
-- ONLY="Fewer popups" runs just these.

return function(ctx: { [string]: any })
	local test, check, Config = ctx.test, ctx.check, ctx.Config
	local placePath = ctx.placePath
	local CUT = Config.Ui.popups.cut
	test("Fewer popups: the cut list", function()
		check(CUT.lines == 1, "one line a moment")
		for _, id in { "sqStep", "episodeStep", "missionSkipped", "incident", "pvpOff", "respawnPick" } do
			check(CUT.quiet[id] == true, id .. " is left to the screen that shows it")
		end
		for _, id in { "levelUp", "loot", "secondWind", "saveDown", "revivedBy", "missionRefused", "pvpOn" } do
			check(not CUT.quiet[id], id .. " still shows (it is news or the answer to a tap)")
		end
		check(
			CUT.paidOn.mission and not CUT.paidOn.incident,
			"a mission's pay is on its card; an incident's is a line"
		)
		check(CUT.passXp == false, "no HERO PASS +XP card after a mission")
		check(Config.Ui.moveTutor.named == 1, "a move's name is stamped once a session")
		local fs = require("@lune/fs")
		local cc = fs.readFile("src/client/Controllers/CombatClient.luau")
		check(
			string.find(cc, "#opened > 0 or", 1, true) ~= nil,
			"a mastery level shows only when it opens something"
		)
		local jf = fs.readFile("src/client/Fx/JuiceFx.luau")
		check(
			string.find(jf, '"UNLOCKED: " .. unlock', 1, true) ~= nil,
			"the level badge says what it opened"
		)
		-- the cutscene lens: never seen from inside your own hero or a scene's stand-in (they fade only then)
		local cc2 = fs.readFile("src/client/Controllers/CamClear.luau")
		check(
			string.find(cc2, 'FindFirstChild("StoryFx")', 1, true) ~= nil,
			"a scene's stand-ins fade with the lens in them"
		)
		check(
			string.find(cc2, "C().inside", 1, true) ~= nil,
			"and your own hero, only when the lens is inside it"
		)
		check(
			Config.Cinema.camera.clear.inside < Config.Cinema.camera.clear.fade,
			"the subject's fade is tighter"
		)
	end)
	test("Fewer popups: news waits out a cutscene; the answer to a tap still shows", function()
		local PopupQueue = require("../src/shared/PopupQueue")
		local P = Config.Ui.popups
		local q = PopupQueue.new(P)
		PopupQueue.push(q, { kind = "toast", pri = P.pri.result, life = 3 }, 0)
		local busy =
			{ fighting = false, calmFor = 99, blocked = true, freeFor = 0, phone = false, crowded = false }
		check(#PopupQueue.step(q, 1, busy).show == 0, "a news toast waits while a cutscene plays")
		PopupQueue.push(q, { kind = "toast", pri = P.pri.story, urgent = true, life = 3 }, 1)
		local out = PopupQueue.step(q, 2, busy)
		check(#out.show == 1 and out.show[1].urgent, "the answer to a tap shows over it")
		local free =
			{ fighting = false, calmFor = 99, blocked = false, freeFor = 5, phone = false, crowded = false }
		PopupQueue.step(q, 6, free)
		local later = PopupQueue.step(q, 6.1, free)
		check(
			#q.showing == 1 and #q.waiting == 0,
			"the news shows once the scene ends (" .. #later.show .. ")"
		)
	end)
	test("Cutscene lens: no shot of any scene puts the camera inside the hero it films", function()
		local CinemaPlan = require("../src/shared/CinemaPlan")
		local n, bad = 0, {}
		for name, scene in Config.Cinema.scenes do
			for i, s in scene.shots or {} do
				for step = 0, 20 do
					local b = CinemaPlan.sample(s, step / 20, {})
					n += 1
					-- the hero stands at the scene's origin: a 2.5 stud column from the feet to above the head
					if math.sqrt(b[1] * b[1] + b[3] * b[3]) < 2.5 and b[2] > -1 and b[2] < 7 then
						table.insert(bad, name .. " shot " .. i)
						break
					end
				end
			end
		end
		check(n > 1000, "every scene's shots sampled (" .. n .. ")")
		check(#bad == 0, "no lens inside the hero: " .. table.concat(bad, ", "))
	end)
	test(
		"Fewer popups: a mission's end shows its card and one level up line, not a stack of toasts",
		function()
			if not placePath then
				return
			end
			local roblox = require("@lune/roblox")
			local fs = require("@lune/fs")
			local UiSim = require("./uisim")
			local trees = UiSim.load(roblox.deserializePlace(fs.readFile(placePath)))
			local sim = UiSim.new(
				trees,
				{ name = "PC", w = 1366, h = 768, top = 58, left = 0, right = 0, bottom = 0 }
			)
			sim:run("Input", sim:require("Client.Controllers.InputController").init)
			for _, m in { "Hud", "Toasts" } do
				sim:run(m, sim:require("Client.Ui." .. m).init)
			end
			local State = sim:require("Client.State")
			sim:run("burst", function()
				State.Toast:Fire({ id = "reward", credits = 400, renown = 120, action = "mission" })
				State.Toast:Fire({ id = "levelUp", level = 5 })
				State.Toast:Fire({ id = "episodeStep", text = "Clear a mission", renown = 50 })
				State.Toast:Fire({ id = "sqStep", bit = 1, step = 2 })
				State.Toast:Fire({ id = "weekNews", num = 1 })
			end)
			local stack = sim.playerGui:FindFirstChild("Toasts"):FindFirstChild("Stack")
			local seen: { [string]: boolean } = {}
			local most = 0
			for _ = 1, 200 do
				sim:advance(0.15)
				sim:run("tick", function()
					sim:require("Client.Ui.Popups").advance(0.15)
				end)
				sim:renderFrame(1 / 30)
				local n = 0
				for _, c in stack:GetChildren() do
					if c.ClassName == "TextLabel" and c.Name ~= "More" and c.Text ~= "" then
						seen[c.Text] = true
						n += 1
					end
				end
				most = math.max(most, n)
			end
			local texts = {}
			for t in seen do
				table.insert(texts, t)
			end
			table.sort(texts)
			local all = table.concat(texts, " | ")
			check(most <= Config.Ui.popups.maxToasts, "one toast on screen at a time (" .. most .. ")")
			check(#texts == 2, "two lines in all, the level up and the new week (" .. all .. ")")
			-- 2026-12-26: the tone pass took the "!" off the toasts
			check(string.find(all, "LEVEL 5 ", 1, true) ~= nil, "the level up shows: " .. all)
			check(string.find(all, "SKILL POINT", 1, true) ~= nil, "with its skill point on the same line")
			check(string.find(all, "CREDITS", 1, true) == nil, "the mission's pay is left to its result card")
			check(
				string.find(all, "Episode step", 1, true) == nil,
				"the episode step is left to the PASS panel"
			)
		end
	)
end
