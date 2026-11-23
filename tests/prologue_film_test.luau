-- The prologue as a pre-rendered film (EL 831, nate 2026-11-23: "Pre-rendered video"; art/blender/prologue_film.py,
-- Config.PrologueFilm, Shared.FilmCues, Fx.PrologueVideo, OpeningService's OpeningAct 11-13). What this proves
-- headless: the cues fit the film (branches back to back, taps and the choice inside their branch, in order), each
-- side hears its own lines in time order from known speakers, the other side's branch is jumped over, the server
-- holds the beats for the film and ends it on the descent, and nothing plays until a video id is set.
-- ONLY="Prologue film" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local FilmCues = require("../src/shared/FilmCues")
	local F = Config.PrologueFilm

	test("Prologue film: the branches and cues fit the film", function()
		local S = F.segs
		check(S.A[1] == 0 and S.A[2] == S.BH[1] and S.BH[2] == S.BV[1] and S.BV[2] == S.C[1], "back to back")
		check(S.C[2] == F.length, "the film ends with the last part")
		for _, side in { "hero", "villain" } do
			local branch = if side == "villain" then "BV" else "BH"
			local last = -1
			for _, tap in FilmCues.taps(F, side) do
				local seg = S[tap.seg]
				check(
					tap.t > seg[1] and tap.t < seg[2],
					side .. ": the " .. tap.kind .. " tap is inside its part"
				)
				check(tap.t > last, side .. ": taps in order")
				last = tap.t
				check(type(tap.word) == "string" and tap.word ~= "", "a word on the prompt")
			end
			check(#FilmCues.taps(F, side) == 3, side .. ": its Spark, the jump and the suit")
			local c = F.choice[branch]
			check(c and c > S[branch][1] and c < S[branch][2], side .. ": the choice inside its branch")
			local lines = FilmCues.lines(F, side)
			check(#lines >= 12, side .. ": the story told")
			local prev = -1
			for _, l in lines do
				check(l.at >= prev, side .. ": lines in time order")
				prev = l.at
				check(
					Config.Story.guides.speakers[l.who] ~= nil,
					side .. ": a known speaker (" .. l.who .. ")"
				)
				check(type(l.text) == "string" and #l.text > 3, "words")
				check(
					not (l.at > S.A[2] and l.at < S.C[1]) or (l.at >= S[branch][1] and l.at < S[branch][2]),
					side .. ": no line from the other side's branch"
				)
			end
		end
		check(
			FilmCues.seekFrom(F, "hero", F.segs.BH[2] + 0.01) == F.segs.C[1],
			"the hero jumps the villain's part"
		)
		check(
			FilmCues.seekFrom(F, "villain", F.segs.A[2] + 0.01) == F.segs.BV[1],
			"the villain jumps the hero's"
		)
		check(
			FilmCues.seekFrom(F, "hero", 10) == nil and FilmCues.seekFrom(F, "villain", 50) == nil,
			"else plays on"
		)
	end)

	test("Prologue film: the server holds its beats for the film and ends on the descent", function()
		local V = Config.Story.opening.video
		check(V.id == 0, "no video until nate's upload (the in-engine prologue plays)")
		check(V.maxSeconds > F.length + V.pickWait, "the cap leaves room for the card and the taps")
		local src = fs.readFile("src/server/Services/OpeningService.luau")
		check(
			string.find(src, 'r.step == "ceremony" and not r.hold and not r.film', 1, true) ~= nil,
			"only from the ceremony"
		)
		check(string.find(src, "if now - r.film > O.video.maxSeconds then", 1, true) ~= nil, "capped")
		check(string.find(src, 'setStep(r, "descend")', 1, true) ~= nil, "on to the descent")
		check(
			string.find(src, "GearService.setStreet(r.player, false)", 1, true) ~= nil,
			"in the designed look"
		)
		local rem = fs.readFile("src/shared/Remotes.luau")
		check(
			string.find(rem, 'OpeningAct = { dir = "C2S", schema = { n(1, 13) }', 1, true) ~= nil,
			"acts 11 to 13"
		)
		local hud = fs.readFile("src/client/Ui/StoryHud.luau")
		check(
			string.find(hud, "if not StoryClient.filmOn then", 1, true) ~= nil,
			"the beat's lines wait for the film"
		)
		local init = fs.readFile("src/client/init.client.luau")
		check(string.find(init, "PrologueVideo.init()", 1, true) ~= nil, "the player runs")
	end)
end
