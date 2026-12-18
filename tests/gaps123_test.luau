-- gaps123 (nate 2026-12-18: the prologue "looks unifinished and unpolished. the cutscenes, the quick time events,
-- evevrything"): the comic QTE plate, the prologue's jump cover and the cutscene moves that land. ONLY="Gaps123"
local fs = require("@lune/fs")

return function(env: any)
	local test, check, Config = env.test, env.check, env.Config
	local CinemaPlan = require("../src/shared/CinemaPlan")

	test("Gaps123 cutscenes: a move eases out and lands; linear drifts through the cut", function()
		check(CinemaPlan.ease(0, "out") == 0 and CinemaPlan.ease(1, "out") == 1, "out runs 0 to 1")
		check(CinemaPlan.ease(0.25, "out") > 0.5, "out is quick at first")
		check(CinemaPlan.ease(0.5, "linear") == 0.5, "linear unchanged")
		check(CinemaPlan.ease(0.5) == 0.5 and CinemaPlan.ease(0.25) < 0.25, "the default smooth unchanged")
		local shots =
			{ { kind = "dolly", t0 = 0, t1 = 4, from = { 0, 0, 0 }, to = { 4, 0, 0 }, ease = "out" } }
		local _, k = CinemaPlan.at(shots, 1)
		check(math.abs(k - (1 - 0.75 ^ 3)) < 1e-6, "at() applies the shot's ease")
		local src = fs.readFile("src/client/Fx/PrologueFx.luau")
		check(string.find(src, "ease = s.ease", 1, true) ~= nil, "the prologue's shots pass their ease on")
		local _, n = string.gsub(src, 'ease = "out"', "")
		local _, l = string.gsub(src, 'ease = "linear"', "")
		check(
			n >= 4 and l >= 3,
			string.format("ceremony, scan and rescue moves eased (%d out, %d linear)", n, l)
		)
	end)

	test("Gaps123 prologue: a jump between places is covered, not popped", function()
		local C = Config.Story.opening.cover
		check(
			C and C.jump >= 40 and C.hold > 0 and C.hold < 0.5 and C.fade > 0 and C.fade < 1,
			"cover numbers"
		)
		local hud = fs.readFile("src/client/Ui/StoryHud.luau")
		for _, needle in
			{
				'Kit.screen("PrologueCover"',
				"ScreenInsets.None",
				"Config.Story.opening.cover.jump",
				"coverJump()",
			}
		do
			check(string.find(hud, needle, 1, true) ~= nil, "StoryHud: " .. needle)
		end
	end)
end
