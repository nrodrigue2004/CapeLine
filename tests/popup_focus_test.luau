-- One thing at a time (EL 894-897, nate 2026-11-23: "popups overlap each other all the time", "5 different popups
-- on my screen at once when i finish a mission", "dialogue isnt synced. and it keeps getting in the way of other
-- popups", "THE mission box should be higher", "get the daily box out of my hud"). Pure rules run here; the
-- device wiring is checked in the sources. Called from tests/run.luau.
local fs = require("@lune/fs")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	test(
		"EL 894: a new stage drops the old stage's leftover lines; a big card holds all but a cut line",
		function()
			local GuidePlan = require("../src/shared/GuidePlan")
			local Q = GuidePlan.queue()
			GuidePlan.push(Q, { who = "patch", text = "Stage one, line one.", tag = "stage" }, 0)
			GuidePlan.push(Q, { who = "patch", text = "Stage one, line two.", tag = "stage" }, 0)
			GuidePlan.push(Q, { who = "patch", text = "Stage one, line three.", tag = "stage" }, 0)
			check(GuidePlan.tick(Config, Q, 0, false) ~= nil, "line one shows")
			GuidePlan.supersede(Q, "stage", 1, Config.Story.guides.queue.handover)
			check(#Q.pending == 0, "the old stage's waiting lines are dropped")
			check(Q.untilT <= 1 + Config.Story.guides.queue.handover, "the line showing ends soon")
			GuidePlan.push(Q, { who = "patch", text = "Stage two.", tag = "stage" }, 1)
			local nxt = GuidePlan.tick(Config, Q, 1 + Config.Story.guides.queue.handover, false)
			check(nxt ~= nil and nxt.text == "Stage two.", "the new stage's line comes straight after")
			local H = GuidePlan.queue()
			GuidePlan.push(H, { who = "patch", text = "A radio line.", tag = "stage" }, 0)
			check(
				GuidePlan.tick(Config, H, 0, false, true) == nil,
				"a story line waits while a big card is up"
			)
			GuidePlan.push(H, { who = "patch", text = "You walked up to me.", tag = "talk", cut = true }, 0)
			check(GuidePlan.tick(Config, H, 0, false, true) ~= nil, "a cut line still starts")
		end
	)
	test(
		"EL 894-897: the device wiring (supersede, toasts under the top boxes, mission box, daily box)",
		function()
			local gc = fs.readFile("src/client/Controllers/GuideClient.luau")
			local gh = fs.readFile("src/client/Ui/GuideHud.luau")
			local sh = fs.readFile("src/client/Ui/StoryHud.luau")
			local to = fs.readFile("src/client/Ui/Toasts.luau")
			local dh = fs.readFile("src/client/Ui/DailyHud.luau")
			local ch = fs.readFile("src/client/Ui/ComboHud.luau")
			check(
				string.find(gc, 'GuideHud.supersede("stage")', 1, true) ~= nil,
				"a mission stage supersedes"
			)
			check(
				string.find(sh, 'GuideHud.supersede("sideQuest")', 1, true) ~= nil,
				"a side quest step supersedes"
			)
			check(string.find(gh, "Popups.bigUp()", 1, true) ~= nil, "the line box waits for a big card")
			check(string.find(gh, "Kit.keepClearOf(box)", 1, true) ~= nil, "the line box is a top box")
			check(
				string.find(to, "Kit.ClearChanged:Connect(restack)", 1, true) ~= nil,
				"toasts step under the top boxes"
			)
			check(
				string.find(ch, "Popups.cardUp()", 1, true) ~= nil,
				"the combo count steps aside for a card"
			)
			check(
				string.find(sh, "Kit.DockLaid:Connect(placeTop)", 1, true) ~= nil,
				"the mission box follows the row"
			)
			check(Config.Ui.missionTop.free < 64, "the mission box goes higher where the row leaves room")
			check(Config.Daily.ui.tracker == false, "the daily box is off the HUD")
			check(string.find(dh, "not D.ui.tracker", 1, true) ~= nil, "and folds into the DAILY button")
			-- EL 898: the scenes that frame Radiant, Bulwark or your copy before the fight draw a stand-in there
			local sf = fs.readFile("src/client/Fx/StoryFx.luau")
			check(string.find(sf, "castStep(st, m.focus, r, t)", 1, true) ~= nil, "scenes draw their cast")
			local n = 0
			for _, m in Config.Story.missions do
				for _, side in { "hero", "villain" } do
					for _, st in m[side] or {} do
						if st.kind == "scene" and st.cast then
							local kind = if type(st.cast) == "table" then st.cast.kind else st.cast
							check(
								kind == "twin" or Config.Enemies[kind] ~= nil,
								"a cast is a twin or a real kind"
							)
							n += 1
						end
					end
				end
			end
			check(n >= 5, "Framed, The Copy and Live's scenes have their cast")
			local cc = fs.readFile("src/client/Controllers/CinemaClient.luau")
			check(
				string.find(cc, "if opts and opts.quiet then nil else def.lines", 1, true) ~= nil
					and string.find(sh, "quiet = step.lines ~= nil and #step.lines > 0,", 1, true) ~= nil,
				"a side quest step's scene keeps its stock lines out of the step's own (EL 894)"
			)
			local P = Config.Ui.popups
			check(P.maxToasts == 1 and P.overCard == 0 and P.between > 0, "one popup at a time")
		end
	)
end
