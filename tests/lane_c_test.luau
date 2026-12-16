-- Lane C (the mobile and performance lane, 2026-11-26): phone layout and performance checks for what the other lanes
-- don't own. Every finding came from drawing the real UI headless at phone sizes (tests/uishot.luau at 667x375,
-- 844x390 and 800x360) and reading the pictures. The list is notes/Polish Pass.md ("Lane C"); the Studio checks are
-- notes/Tasks.md 3500+. Called from tests/run.luau:
--   require("./lane_c_test")({ test = test, check = check, Config = Config })
-- ONLY="Lane C" runs just these.

local TouchLayout = require("../src/shared/TouchLayout")

-- the safe areas tests/phone_test.luau uses (Roblox's top bar at its tallest, the notch insets)
local PHONES = {
	{ name = "iPhone SE", w = 667, h = 375 - 58 },
	{ name = "iPhone 14", w = 844 - 94, h = 390 - 58 },
	{ name = "Android 20:9", w = 800 - 64, h = 360 - 58 },
	-- the same screens with a short top bar (tests/uishot.luau's 36 px)
	{ name = "iPhone SE (36 px bar)", w = 667, h = 375 - 36 },
	{ name = "iPhone 14 (36 px bar)", w = 844, h = 390 - 36 },
}

local function overlaps(a: any, b: any): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

local function circleHitsBox(p: any, b: any): boolean
	local cx = math.clamp(p.x, b.x, b.x + b.w)
	local cy = math.clamp(p.y, b.y, b.y + b.h)
	local dx, dy = p.x - cx, p.y - cy
	return dx * dx + dy * dy < (p.size / 2) ^ 2 - 0.5
end

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local P = Config.Ui.phone

	test(
		"Lane C 1: a phone's world boss bar heads the tracker column, clear of every HUD part and button",
		function()
			for _, d in PHONES do
				for _, left in { false, true } do
					for _, user in { 0.8, 1, 1.3 } do
						local o = { touch = true, leftHanded = left, user = user, boss = true }
						local tag = string.format(
							"%s%s at %d%%",
							d.name,
							if left then " left-handed" else "",
							user * 100
						)
						local hb = TouchLayout.hud(Config, d.w, d.h, o)
						check(hb.compact, tag .. ": a phone")
						local b = hb.boss
						check(b ~= nil, tag .. ": the boss bar has a phone box")
						if not b then
							continue
						end
						check(b.h == Config.Ui.bossBar.hCompact, tag .. ": the phone bar's height")
						check(b.w >= 150, tag .. ": the bar is wide enough to read (" .. b.w .. ")")
						check(
							b.x >= 0 and b.x + b.w <= d.w and b.y >= 0 and b.y + b.h <= d.h,
							tag .. ": on screen"
						)
						check(b.y >= Config.Ui.safe + P.rowCompact, tag .. ": under the top row")
						for _, key in { "status", "wallet", "buffs", "radar", "squad" } do
							check(not overlaps(b, (hb :: any)[key]), tag .. ": clear of the " .. key)
						end
						-- the radar's three text lines (clock, boss timer, boost)
						local t = hb.radarText
						check(
							not overlaps(b, { x = t.x, y = t.y, w = t.w, h = 3 * t.h }),
							tag .. ": clear of the radar lines"
						)
						check(hb.tracker.y >= b.y + b.h, tag .. ": the tracker's rows start under the bar")
						check(hb.tracker.y + hb.tracker.h <= d.h, tag .. ": the tracker stays on screen")
						local placed = TouchLayout.cluster(Config, d.w, d.h, o)
						for id, p in placed do
							if not TouchLayout.SLOTS[id].optional then
								check(not circleHitsBox(p, b), tag .. ": clear of the " .. id .. " button")
							end
						end
						-- without a boss the tracker keeps its old place
						local plain = TouchLayout.hud(
							Config,
							d.w,
							d.h,
							{ touch = true, leftHanded = left, user = user }
						)
						check(plain.boss == nil, tag .. ": no box without a boss")
						check(plain.tracker.y == b.y, tag .. ": the bar takes the tracker's first slot")
					end
				end
			end
			-- a tablet and a PC keep the bar in the top's free span (WorldHud.placeBoss)
			for _, s in { { 1024, 710 }, { 1920, 1022 } } do
				local hb = TouchLayout.hud(Config, s[1], s[2], { touch = true, boss = true })
				check(hb.boss == nil, s[1] .. " px: the bar keeps the top span")
			end
		end
	)

	test("Lane C 2: the boss bar's text lines are tall enough for 10 px text", function()
		local fs = require("@lune/fs")
		local src = fs.readFile("src/client/Ui/WorldHud.luau")
		check(Config.Ui.bossBar.h >= 66, "the bar is tall enough for two 15 px lines under the track")
		local n = 0
		for _ in string.gmatch(src, "Size = UDim2.new%(1, %-12, 0, 15%)") do
			n += 1
		end
		check(n >= 2, "both lines are 15 px boxes (were 12: their text drew at 8 px)")
		check(string.find(src, "bossCompact", 1, true) ~= nil, "a phone's bar uses its shorter words")
	end)

	test(
		"Lane C 3: the art sets that never collide carry no collision hulls (art/upload/hull_sets.txt)",
		function()
			-- Open Cloud's import keeps every MeshPart's convex hulls (PhysicalConfigData): 10.3 MB of the place, sent to
			-- every device. These sets are only ever cloned with CanCollide, CanQuery and CanTouch off, so
			-- art/upload/strip_hulls.py drops them; a re-pulled set (pull_models.py runs it) must stay stripped. Without hulls
			-- a set's file averages a few hundred bytes a MeshPart; with them about 3,700.
			local fs = require("@lune/fs")
			local roblox = require("@lune/roblox")
			local n = 0
			for set in string.gmatch(fs.readFile("art/upload/hull_sets.txt"), "[%w_]+") do
				n += 1
				local path = "art/models/" .. set .. ".rbxm"
				local bytes = fs.readFile(path)
				local parts = 0
				for _, root in roblox.deserializeModel(bytes) do
					for _, d in root:GetDescendants() do
						if d:IsA("MeshPart") then
							parts += 1
						end
					end
				end
				check(parts > 0, set .. ": has meshes")
				-- the hulls live in the shared strings (SSTR chunk): walk the chunk headers and read its raw size
				local buf = buffer.fromstring(bytes)
				local at, sstr = 32, 0
				while at + 16 <= buffer.len(buf) do
					local name = buffer.readstring(buf, at, 4)
					local packed, raw = buffer.readu32(buf, at + 4), buffer.readu32(buf, at + 8)
					if name == "SSTR" then
						sstr = raw
					end
					if name == "END\0" then
						break
					end
					at += 16 + (if packed == 0 then raw else packed)
				end
				check(sstr < 256, string.format("%s: %d bytes of shared strings (hulls kept?)", set, sstr))
			end
			check(n >= 54, "every never-colliding set is listed (" .. n .. ")")
		end
	)
	-- the contest's stars card on a phone (Lane C, 2026-11-26): it went out to every hero at once and lay over
	-- SUPER, the skills and BASIC on the right middle; the VOTE NOW banner lay over SPRINT
	test("Lane C 4: the contest's stars card is a corner card on touch", function()
		local fs = require("@lune/fs")
		local src = fs.readFile("src/client/Ui/ContestHud.luau")
		check(
			string.find(src, "Kit.cornerCard(card,", 1, true) ~= nil,
			"the stars card goes through Kit.cornerCard"
		)
		check(
			string.find(src, "and not otherCard and not cornerUp", 1, true) ~= nil,
			"the banner steps aside while the corner card is up"
		)
		check(
			string.find(src, 'GetPropertyChangedSignal("Visible"):Connect(render)', 1, true) ~= nil,
			"follows the card"
		)
		local row = Config.Ui.phone.card
		check(
			row.minH - 38 - 8 >= 0 and math.clamp(row.minH - 46, 32, Config.Ui.touchTarget) >= 30,
			"stars stay tappable"
		)
	end)
	-- the incident tracker on a phone (Lane C, 2026-11-26): ~170 px wide, its row texts shrank to 9 px
	test("Lane C 5: a phone's tracker rows keep 10 px text", function()
		local fs = require("@lune/fs")
		local src = fs.readFile("src/client/Ui/WorldHud.luau")
		check(
			string.find(src, "tracker.Size.X.Offset < U.phone.trackerNarrow", 1, true) ~= nil,
			"narrow rows shorten"
		)
		-- every phone's tracker is narrow; tablets and PCs keep the full words
		for _, size in { { 667, 317 }, { 750, 332 }, { 736, 302 }, { 844, 390 } } do
			local b = TouchLayout.hud(Config, size[1], size[2], { touch = true })
			check(
				b.tracker.w < Config.Ui.phone.trackerNarrow,
				string.format("%dx%d tracker %d", size[1], size[2], b.tracker.w)
			)
		end
	end)
	-- the status card on a 640 to 700 px phone (Lane C, 2026-11-26): GADGET, the cluster's top-left button, reached
	-- into it; the card narrows (never under statusMinW) and its renown line drops the RENOWN and NEXT words
	test("Lane C 6: a phone's status card, wallet and buffs stay clear of the cluster", function()
		for _, size in
			{
				{ 640, 360 },
				{ 640, 375 },
				{ 667, 339 },
				{ 667, 353 },
				{ 667, 375 },
				{ 700, 375 },
				{ 720, 375 },
				{ 750, 332 },
				{ 844, 390 },
			}
		do
			for _, left in { false, true } do
				for _, user in { 0.8, 1, 1.3 } do
					local o = { touch = true, leftHanded = left, user = user }
					local hb = TouchLayout.hud(Config, size[1], size[2], o)
					local placed = TouchLayout.cluster(Config, size[1], size[2], o)
					local tag =
						string.format("%dx%d%s x%.1f", size[1], size[2], if left then " left" else "", user)
					check(hb.status.w >= Config.Ui.phone.statusMinW, tag .. ": status width " .. hb.status.w)
					for id, p in placed do
						if not TouchLayout.SLOTS[id].optional then
							for _, key in { "status", "wallet", "buffs" } do
								check(
									not circleHitsBox(p, (hb :: any)[key]),
									tag .. ": " .. id .. " clear of " .. key
								)
							end
						end
					end
				end
			end
		end
		local src = require("@lune/fs").readFile("src/client/Ui/Hud.luau")
		check(
			string.find(src, "statusCard.Size.X.Offset < U.phone.statusCompactW", 1, true) ~= nil,
			"renown line shortens"
		)
	end)
	-- tablets and PCs (Lane C, 2026-11-26): on a 1024 px tablet the boss bar fell back to the centre under the top
	-- row, over the radar beside the status card, with 8 px numbers; incident rows' lines were 8 px everywhere
	test(
		"Lane C 7: a narrow boss bar keeps clear of the radar and uses short words; long tracker lines fit",
		function()
			local src = require("@lune/fs").readFile("src/client/Ui/WorldHud.luau")
			check(
				string.find(src, "right = math.min(right, t.x - B.gap)", 1, true) ~= nil,
				"bar keeps left of the tracker"
			)
			check(
				string.find(src, "bossCompact = bossPanel.Size.X.Offset < B.wordsW", 1, true) ~= nil,
				"short words when narrow"
			)
			check(string.find(src, "#sub > fits", 1, true) ~= nil, "long sub lines shorten")
			check(Config.Ui.bossBar.wordsW > Config.Ui.bossBar.minW, "wordsW above the bar's least width")
			-- a 1024 x 768 tablet: between the radar (beside the status card) and the tracker there is room for the bar
			local hb = TouchLayout.hud(Config, 1024, 768, { touch = true })
			local lo = hb.radar.x + hb.radar.w + Config.Ui.bossBar.gap
			check(
				hb.tracker.x - Config.Ui.bossBar.gap - lo >= Config.Ui.bossBar.minW,
				"room beside the radar"
			)
		end
	)
	-- (Lane C, 2026-11-26) no panel spins "Loading..." for ever: Kit's loading note turns into an on-screen error
	-- after Config.Ui.answerWait, and the Hero Pass gets its own error with a retry
	test("Lane C 8: a loading note that gets no answer says so on screen", function()
		local fs = require("@lune/fs")
		local kit = fs.readFile("src/client/Ui/Kit.luau")
		check(
			string.find(kit, "task.delay(Config.Ui.answerWait", 1, true) ~= nil,
			"Kit.stateNote's loading note times out"
		)
		check(
			type(Config.Ui.answerWait) == "number"
				and Config.Ui.answerWait >= 3
				and Config.Ui.answerWait <= 15,
			"answerWait"
		)
		check(type(Config.Ui.noAnswer) == "string" and #Config.Ui.noAnswer <= 90, "noAnswer line")
		local pass = fs.readFile("src/client/Ui/PassHud.luau")
		check(
			string.find(pass, '"The Hero Pass did not load."', 1, true) ~= nil,
			"the pass has an error state"
		)
		check(string.find(pass, "asked = 0", 1, true) ~= nil, "the pass's answer clears the wait")
	end)
	-- GIVE UP while Downed (Lane C, 2026-11-27, from the missions lane's pass 38: a 4 s solo Downed window): on a
	-- phone it lies over FLY, SUPER and DOWN, so on touch it must be a hold, not a tap
	test("Lane C 9: GIVE UP over the cluster is a hold on touch", function()
		local s = Config.Ui.touchTarget
		local over = 0
		for _, size in { { 640, 360 }, { 667, 317 }, { 667, 375 }, { 736, 302 }, { 750, 332 }, { 844, 390 } } do
			local W, H = size[1], size[2]
			local stackH = 116 + 2 * s + (s - 8)
			local margin = Config.Ui.phone.panelMargin
			local top = if H * 0.22 + stackH > H - margin then H - margin - stackH else H * 0.22
			local box = { x = W / 2 + s * 1.6 - s * 1.5, y = top + 96, w = s * 3, h = s }
			for id, p in TouchLayout.cluster(Config, W, H, { touch = true }) do
				if not TouchLayout.SLOTS[id].optional and circleHitsBox(p, box) then
					over += 1
				end
			end
		end
		local src = require("@lune/fs").readFile("src/client/Ui/PvpHud.luau")
		local hold = string.find(src, "U.phone.giveUpHold", 1, true) ~= nil
			and string.find(src, "if not holdToGiveUp() then", 1, true) ~= nil
		check(
			over == 0 or hold,
			"GIVE UP overlaps " .. over .. " cluster buttons on phones, so it must be a hold"
		)
		local h = Config.Ui.phone.giveUpHold
		check(type(h) == "number" and h >= 0.3 and h <= 1, "hold length (short next to a 4 s Downed window)")
		check(
			string.find(src, "stack.Size = UDim2.fromOffset(600, stackH)", 1, true) ~= nil,
			"the stack this test mirrors"
		)
	end)
	-- the creator's picture tiles on a phone (Lane C, 2026-11-27): an 84 px tile's one-line name shrank long names
	-- ("High Collar Jacket") to 6 px and a locked tile's how-to-earn line ("Finish 3 side quest chains") to 4 px
	test("Lane C 10: the creator's picture tiles keep readable names on a phone", function()
		local fs = require("@lune/fs")
		local CreatorRules = require("../src/shared/CreatorRules")
		local thumb = fs.readFile("src/client/Ui/Thumb.luau")
		check(select(2, string.gsub(thumb, "TextWrapped = true", "")) >= 2, "name and lock line wrap")
		check(string.find(thumb, "Config.Ui.phone.lockLineH", 1, true) ~= nil, "the lock line's height")
		local cs = fs.readFile("src/client/Ui/CreatorScreen.luau")
		check(string.find(cs, "w + picCaption() - 4", 1, true) ~= nil, "the cell grows with the caption")
		check(
			string.find(cs, "Thumb.fill(b, pic, text, sub, locked, picCaption())", 1, true) ~= nil,
			"tiles use it"
		)
		check(P.lockLineH >= 30 and Config.Ui.picCaption >= 30, "three lines' room")
		-- tests/uisim.luau's wrapped TextScaled estimate (GothamBold 0.62 a character) on an 84 px phone tile
		local w, h, gw = 84 - 6, Config.Ui.picCaption, 0.62
		local worst, at = 99, ""
		for _, list in CreatorRules.index(Config).byTab do
			for _, piece in list do
				if CreatorRules.offered(Config, piece) then
					local n = utf8.len(piece.name) or #piece.name
					local s = 12
					while s > 1 do
						local per = math.max(1, math.floor(w / (gw * s)))
						if math.ceil(n / per) * s * 1.1 <= h + 0.5 then
							break
						end
						s -= 0.5
					end
					if s < worst then
						worst, at = s, piece.name
					end
				end
			end
		end
		check(worst >= 9, string.format("the smallest tile name is %.1f px (%s)", worst, at))
	end)
	-- the journal's tabs on a small phone (Lane C, 2026-11-27): at 568 x 320 a 70 px tab with its icon left 24 px for
	-- "QUESTS" (7 px); a tab drops its icon when the name would shrink, and takes it back when wide enough
	test("Lane C 11: a journal tab too narrow for its icon shows just its name", function()
		local src = require("@lune/fs").readFile("src/client/Ui/Journal.luau")
		check(
			string.find(src, "if text >= U.phone.tabLeadText then", 1, true) ~= nil,
			"the icon only with room"
		)
		check(
			string.find(src, 'b:GetPropertyChangedSignal("AbsoluteSize"):Connect(lead)', 1, true) ~= nil,
			"follows the screen turning"
		)
		check(
			string.find(src, "pad.PaddingLeft = UDim.new(0, base)", 1, true) ~= nil,
			"gives the icon's room back"
		)
		local t = Config.Ui.phone.tabLeadText
		check(type(t) == "number" and t >= 12 and t <= 20, "tabLeadText")
	end)
	-- the comic pages on a phone (Lane C, 2026-11-27): the very first thing a new hero reads (the intro page) had
	-- 7 to 9 px captions in a 0.7 x 0.2 box; on a phone the box is wider and taller
	test("Lane C 12: a comic page's captions get a bigger box on a phone", function()
		local src = require("@lune/fs").readFile("src/client/Ui/CinemaHud.luau")
		check(
			string.find(src, "U.phone.comicCaption[1], U.phone.comicCaption[2]", 1, true) ~= nil,
			"phone box"
		)
		local c = Config.Ui.phone.comicCaption
		check(
			c[1] > 0.7 and c[1] <= 0.95 and c[2] > 0.2 and c[2] <= 0.4,
			"wider and taller, inside the panel"
		)
		-- every caption fits the phone box at 10 px in tests/uisim.luau's estimate (GothamBold 0.62) on a 667 x 375
		-- screen's smallest panel
		local worst, at = 99, ""
		for id, page in Config.Cinema.comic.pages do
			for i, p in page.panels do
				local w, h = 667 * p.rect[3] * c[1], (375 - 36) * p.rect[4] * c[2]
				local n = utf8.len(p.caption or "") or 0
				local s = 18
				while s > 1 do
					local per = math.max(1, math.floor(w / (0.62 * s)))
					if math.ceil(n / per) * s * 1.1 <= h + 0.5 then
						break
					end
					s -= 0.5
				end
				if s < worst then
					worst, at = s, id .. " " .. i
				end
			end
		end
		check(worst >= 8.5, string.format("smallest caption %.1f px (%s)", worst, at))
	end)
	-- HOW TO PLAY on a phone (Lane C, 2026-11-27; tests/phone_test.luau now opens it, with WELCOME BACK and WHAT'S
	-- NEW): at the 0.8 scale floor its card ran off a 20:9 phone and its six tabs were 39 px tall
	test("Lane C 13: HOW TO PLAY shortens on a phone, its tabs and page scroll", function()
		local src = require("@lune/fs").readFile("src/client/Ui/HelpHud.luau")
		check(string.find(src, "Kit.fit(panel, W, U.phone.helpMinH, W, H + 50)", 1, true) ~= nil, "shortens")
		check(
			select(2, string.gsub(src, 'Instance.new%("ScrollingFrame"%)', "")) == 2,
			"tabs and page scroll"
		)
		check(string.find(src, "math.max(U.phone.minTap,", 1, true) ~= nil, "tabs stay tap-sized")
		local P = Config.Ui.phone
		check(
			P.helpMinH >= 200 and P.helpMinH * P.minPanelScale <= 302 - 2 * P.panelMargin,
			"fits a 20:9 phone"
		)
		local phone = require("@lune/fs").readFile("tests/phone_test.luau")
		for _, m in
			{
				'require("../src/shared/ReturnPlan").card(Config',
				'"WhatsNewHud", "WhatsNewHud"',
				'"HelpHud", "HelpHud"',
			}
		do
			check(string.find(phone, m, 1, true) ~= nil, "the phone check opens " .. m)
		end
	end)
	-- the HQ's boss sim on a phone (Lane C, 2026-11-27, the missions lane's pass 40 finding): the station panel
	-- (0.42 of the screen, at least 300 wide) covered the training room while the sim ran
	test("Lane C 14: a phone's HQ station panel steps aside while the boss sim runs", function()
		local src = require("@lune/fs").readFile("src/client/Ui/HqHud.luau")
		check(string.find(src, "panel.Visible = not simHides()", 1, true) ~= nil, "a redraw keeps it aside")
		check(string.find(src, "return simOn and Kit.compact()", 1, true) ~= nil, "phones only")
		check(
			string.find(src, "panel.Visible = true -- the station's panel comes back", 1, true) ~= nil,
			"back after"
		)
		check(string.find(src, 'simText.Text ..= "\\nDPS "', 1, true) ~= nil, "the DPS on the sim's bar")
		-- the bar itself sat over a phone's status card (top middle, y 90): on touch it takes the corner card's spot
		check(string.find(src, "Kit.cornerCard(simBar,", 1, true) ~= nil, "the sim's bar in the corner spot")
	end)
	-- the top-middle bars and cards over a phone's status card and tracker (Lane C, 2026-11-27, the missions lane
	-- asked): the prologue's Skylance bar takes the boss spot on touch, the join ask and the nemesis taunt the
	-- corner card's
	test("Lane C 15: the Skylance bar, the join ask and the nemesis taunt clear a phone's HUD", function()
		local fs = require("@lune/fs")
		local fake = fs.readFile("src/client/Ui/FakeBossHud.luau")
		check(
			string.find(fake, "Kit.setHudOpts({ fakeBoss = on })", 1, true) ~= nil,
			"the bar asks for the spot"
		)
		check(string.find(fake, "local box = Kit.hudBoxes().boss", 1, true) ~= nil, "and takes it")
		for _, f in { "src/client/Ui/JoinHud.luau", "src/client/Ui/NemesisHud.luau" } do
			check(string.find(fs.readFile(f), "Kit.cornerCard(", 1, true) ~= nil, f .. " in the corner spot")
		end
		for _, size in { { 640, 302 }, { 667, 317 }, { 750, 332 }, { 844, 354 } } do
			local plain = TouchLayout.hud(Config, size[1], size[2], { touch = true })
			local b = TouchLayout.hud(Config, size[1], size[2], { touch = true, fakeBoss = true })
			check(b.boss ~= nil, "a boss box with fakeBoss")
			if b.boss then
				check(not overlaps(b.boss, plain.status), "clear of the status card")
				check(b.tracker.y >= b.boss.y + b.boss.h, "the tracker under it")
			end
		end
	end)

	test(
		"Lane C 16: a phone's stealth meter heads the tracker column; the combo count clears the action buttons",
		function()
			local fs = require("@lune/fs")
			local stealth = fs.readFile("src/client/Ui/StealthHud.luau")
			check(
				string.find(stealth, "Kit.setHudOpts({ stealth = on })", 1, true) ~= nil,
				"the meter asks for its spot"
			)
			check(string.find(stealth, "Kit.hudBoxes().stealth", 1, true) ~= nil, "and takes it")
			local combo = fs.readFile("src/client/Ui/ComboHud.luau")
			check(
				string.find(combo, "TouchLayout.freeTop(", 1, true) ~= nil,
				"the count looks for the open strip"
			)
			check(string.find(combo, "maxText = 12,", 1, true) == nil, "the count is not capped at 12 px")
			for _, size in
				{ { 640, 288 }, { 640, 302 }, { 667, 317 }, { 750, 332 }, { 844, 318 }, { 844, 354 } }
			do
				local w, h = size[1], size[2]
				for _, boss in { false, true } do
					local o = { touch = true, boss = boss, stealth = true }
					local plain = TouchLayout.hud(Config, w, h, { touch = true, boss = boss })
					local b = TouchLayout.hud(Config, w, h, o)
					local st = b.stealth
					check(st ~= nil, "a stealth box")
					if st then
						local at = string.format("%dx%d%s", w, h, if boss then " +boss" else "")
						check(
							not overlaps(st, b.status) and not overlaps(st, b.buffs),
							at .. ": clear of the card and buffs"
						)
						check(
							st.y >= (if b.boss then b.boss.y + b.boss.h else plain.tracker.y),
							at .. ": at the tracker's old top (or under the boss bar)"
						)
						check(b.tracker.y >= st.y + st.h, at .. ": the tracker under it")
						if b.boss then
							check(not overlaps(st, b.boss), at .. ": clear of the boss bar")
						end
						check(st.y + st.h <= h, at .. ": on screen")
					end
				end
				-- the strip, when wide enough for the count, touches no button and not the status card
				local strip = TouchLayout.freeTop(Config, w, h, { touch = true }, 74)
				check(strip ~= nil, "a strip on a phone")
				if strip and strip.w >= P.combo.minStrip then
					local hud = TouchLayout.hud(Config, w, h, { touch = true })
					check(not overlaps(strip, hud.status), "the strip clear of the status card")
					local placed = TouchLayout.cluster(Config, w, h, { touch = true })
					for id, p in placed do
						if not TouchLayout.SLOTS[id].optional then
							check(
								not circleHitsBox(p, strip),
								string.format("%dx%d: the strip clear of %s", w, h, id)
							)
						end
					end
				end
			end
			check(TouchLayout.freeTop(Config, 1280, 684, { touch = true }, 74) == nil, "no strip off a phone")
		end
	)
	-- Lane C mobile7: the toasts (level up, loot, unlocks) came up centred over BLOCK, GADGET and SUPER on a phone, and
	-- their tap-to-dismiss took the tap meant for the button under them
	test("Lane C 17: on a phone the toasts sit clear of the action buttons", function()
		local fs = require("@lune/fs")
		local toasts = fs.readFile("src/client/Ui/Toasts.luau")
		check(
			string.find(toasts, "TouchLayout.freeBand(", 1, true) ~= nil,
			"the stack looks for the free band"
		)
		check(string.find(toasts, "Config.Ui.phone.toastMinW", 1, true) ~= nil, "and needs it wide enough")
		check(string.find(toasts, "Kit.cornerBoxes()", 1, true) ~= nil, "and keeps off the corner cards")
		local kit = fs.readFile("src/client/Ui/Kit.luau")
		check(
			string.find(kit, "table.insert(corners, card)", 1, true) ~= nil,
			"the kit knows its corner cards"
		)
		for _, size in { { 640, 288 }, { 640, 324 }, { 667, 339 }, { 736, 266 }, { 750, 332 }, { 844, 354 } } do
			local w, h = size[1], size[2]
			for _, left in { false, true } do
				for _, y in { 60, 90, 120 } do
					for _, tall in { 40, 80, 120 } do
						local o = { touch = true, leftHanded = left }
						local band = TouchLayout.freeBand(Config, w, h, o, y, tall)
						local at =
							string.format("%dx%d y%d h%d%s", w, h, y, tall, if left then " left" else "")
						check(band ~= nil, at .. ": a band on a phone")
						if band then
							check(band.x >= Config.Ui.safe - 0.5, at .. ": inside the left edge")
							check(
								band.x + band.w <= w - Config.Ui.safe + 0.5,
								at .. ": inside the right edge"
							)
							local placed = TouchLayout.cluster(Config, w, h, o)
							for id, p in placed do
								if not TouchLayout.SLOTS[id].optional then
									check(not circleHitsBox(p, band), at .. ": clear of " .. id)
								end
							end
							if y <= 90 and tall <= 80 then
								check(band.w >= P.toastMinW, at .. ": wide enough for a toast")
							end
						end
					end
				end
			end
		end
		check(TouchLayout.freeBand(Config, 1280, 684, { touch = true }, 70, 80) == nil, "no band off a phone")
	end)
	-- Lane C mobile8: the Highlight outlines a device draws at once (Roblox draws at most 31, each one a GPU pass)
	test(
		"Lane C 18: a phone draws its preset's share of Highlight outlines, your own hero's first",
		function()
			local fs = require("@lune/fs")
			local HighlightRules = require("../src/shared/HighlightRules")
			local last = 0
			for _, name in Config.Presets.order do
				local n = Config.Presets[name].highlights
				check(type(n) == "number" and n >= 4 and n <= 31, name .. ": a share inside Roblox's 31")
				check(n >= last, name .. ": no fewer than the preset below")
				last = n
			end
			check(Config.Presets.low.highlights <= 10, "phones (low) draw few")
			local list = {}
			for i = 1, 40 do
				table.insert(list, { id = i, pri = 0, dist = 100 - i })
			end
			table.insert(list, { id = "mine", pri = 1000, dist = 500 })
			table.insert(list, { id = "boss", pri = 5, dist = 400 })
			local on = HighlightRules.pick(list, 8)
			local count = 0
			for _ in on do
				count += 1
			end
			check(count == 8, "exactly the cap drawn")
			check(on.mine == true, "your own hero's outline first, however far the camera")
			check(on.boss == true, "then a higher priority")
			for i = 35, 40 do
				check(on[i] == true, "then the nearest: " .. i)
			end
			check(on[1] == nil, "the farthest left out")
			local few = HighlightRules.pick({ { id = 1, pri = 0, dist = 5 } }, 8)
			check(few[1] == true, "under the cap all drawn")
			check(next(HighlightRules.pick(list, 0)) == nil, "a cap of 0 draws none")
			local src = fs.readFile("src/client/Fx/HighlightBudget.luau")
			check(
				string.find(src, "QualityController.preset.highlights", 1, true) ~= nil,
				"the budget reads the preset"
			)
			check(string.find(src, "BudgetOff", 1, true) ~= nil, "and marks what it turns off")
			local init = fs.readFile("src/client/init.client.luau")
			check(string.find(init, "HighlightBudget.init()", 1, true) ~= nil, "the client starts it")
			-- in the client sim: 20 outlines on a low phone, 8 drawn (the nearest); an owner putting one out is obeyed
			if T.placePath then
				local roblox = require("@lune/roblox")
				local UiSim = require("./uisim")
				local trees = UiSim.load(roblox.deserializePlace(fs.readFile(T.placePath)))
				local sim = UiSim.new(trees, {
					name = "Phone",
					w = 812,
					h = 375,
					top = 0,
					left = 44,
					right = 44,
					bottom = 21,
					touch = true,
				})
				sim:require("Client.Controllers.QualityController").preset = sim:require("Config").Presets.low
				local hs = {}
				sim:run("make", function()
					for i = 1, 20 do
						local p = UiSim.newInstance("Part")
						p.Position = roblox.Vector3.new(i * 10, 0, 0)
						p.Parent = sim.workspace
						local h = UiSim.newInstance("Highlight")
						h.Enabled = true
						h.Parent = p
						table.insert(hs, h)
					end
				end)
				sim:run("HighlightBudget", sim:require("Client.Fx.HighlightBudget").init)
				local RS = sim.game:GetService("RunService")
				local function beat()
					for _, f in table.clone(RS.Heartbeat.handlers) do
						sim:run("Heartbeat", function()
							f(0.3)
						end)
					end
				end
				beat()
				local function drawn(): number
					local n = 0
					for _, h in hs do
						if h.Enabled then
							n += 1
						end
					end
					return n
				end
				check(#sim.errors == 0, "the budget runs without errors: " .. tostring(sim.errors[1]))
				check(drawn() == Config.Presets.low.highlights, "a low phone draws its share")
				check(hs[1].Enabled and not hs[20].Enabled, "the nearest drawn, the farthest out")
				hs[1].Enabled = false -- its owner puts the nearest out
				beat()
				check(not hs[1].Enabled, "an outline its owner put out stays out")
				check(drawn() == Config.Presets.low.highlights, "and the next nearest takes its place")
				for i = 2, 20 do
					hs[i].Parent = nil
				end
				hs[1].Enabled = true -- its owner lights it again, now alone
				beat()
				check(hs[1].Enabled, "with room again an owner's outline draws")
			end
		end
	)
end
