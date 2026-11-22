-- Motion comic pages (EL 826, nate 2026-11-22: "I do like animated comic panels"): Shared.ComicMotion's picture
-- drift and push-in, the typed caption and the sound word's pop. Called from tests/run.luau; ONLY="Comic motion".
return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local ComicMotion = require("../src/shared/ComicMotion")
	local M = Config.Cinema.comic.motion

	test("Comic motion: every page's panels drift inside the picture, type on and pop their words", function()
		check(M and M.on, "on")
		check(M.zoom[1] > 1 and M.zoom[2] >= M.zoom[1], "the picture is bigger than its panel")
		for id, def in Config.Cinema.comic.pages do
			for i, p in def.panels do
				local nextAt = def.panels[i + 1] and def.panels[i + 1].at or nil
				local prevZoom = 0
				for step = 0, 40 do
					local t = (p.at or 0) + step * 0.25
					local m = ComicMotion.at(M, p, i, t, nextAt)
					local room = (m.zoom - 1) / 2 + 1e-6
					check(
						math.abs(m.x) <= room and math.abs(m.y) <= room,
						id .. " panel " .. i .. " shows its edge"
					)
					check(m.zoom >= prevZoom - 1e-9, id .. " pushes in, never out")
					prevZoom = m.zoom
					if not p.word then
						check(m.word == 0, "no word, no pop")
					end
				end
				local start = ComicMotion.at(M, p, i, p.at or 0, nextAt)
				local cap = utf8.len(p.caption or "") or 0
				check(cap == 0 or start.chars == 0, id .. " types on from nothing")
				local later = ComicMotion.at(M, p, i, (p.at or 0) + cap / M.type + 0.1, nextAt)
				check(later.chars == -1, id .. " shows the whole caption once typed")
				if p.word then
					local before = ComicMotion.at(M, p, i, (p.at or 0) + M.wordAt - 0.05, nextAt)
					local after = ComicMotion.at(M, p, i, (p.at or 0) + M.wordAt + M.wordPop + 0.5, nextAt)
					check(before.word == 0 and after.word == 1, id .. " word pops then holds")
				end
			end
		end
		local hud = fs.readFile("src/client/Ui/CinemaHud.luau")
		check(string.find(hud, "motionFrame(on.def, panels, t)", 1, true) ~= nil, "the page runs the motion")
		check(string.find(hud, "cap.MaxVisibleGraphemes = m.chars", 1, true) ~= nil, "captions type on")
	end)
	test("Comic motion: the five one-side chains play their twist as a story page (gaps52)", function()
		local SQ = Config.SideQuests
		local want = {
			NightShift = "nightShiftStory",
			DoubleCross = "doubleCrossStory",
			FanMail = "fanMailStory",
			GhostFerry = "ghostFerryStory",
			Showstopper = "showstopperStory",
		}
		local seen = 0
		for _, chain in SQ.chains do
			local page = want[chain.id]
			if page then
				seen += 1
				local n = 0
				for _, step in chain.steps do
					if step.scene == page then
						n += 1
					end
				end
				check(n == 1, chain.id .. ": its twist step plays " .. page)
				local sc = Config.Cinema.scenes[page]
				check(sc and sc.client and sc.comic == page, page .. ": a device comic scene")
				check(sc.bit >= 240 and sc.bit <= 244, page .. ": Lane B's bits 240 to 244")
				local pg = Config.Cinema.comic.pages[page]
				check(pg and #pg.panels == 4, page .. ": four panels")
				for i = 1, 4 do
					check(
						Config.ComicArt.panels[page .. "." .. i] ~= nil,
						page .. " panel " .. i .. " has its art"
					)
				end
			end
		end
		check(seen == 5, "all five chains: " .. seen)
	end)
end
