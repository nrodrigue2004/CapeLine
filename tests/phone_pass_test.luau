-- The missions lane's phone pass (2026-11-23): today's new moves and screens on a phone. The pure half checks the
-- touch corner card (Shared.TouchLayout.cornerCard: the carry ask, a trial's pad card and run bar) against the move
-- stick, the action cluster, the top row and the safe area at three phone sizes and a tablet, both hands and every
-- Button size, the world prompts' sizes, and the low-end caps (held beams drawn, animation tracks, boss springs).
-- The headless half (tests/uisim.luau, with a built place) lays out the real touch HUD with each new word on its
-- button (SLIDE, ROLL, KICK, BOUNCE, SWING, JUMP OFF, HOLD ON, LET GO), the trial pad card, countdown, run bar,
-- result card and board, the carry card and the Journal's FREE EVENTS row (REPLAY), and asserts nothing is off
-- screen, under the notch or the top bar, overlapping another button or the move stick, too small to tap or to read.
-- Called from tests/run.luau: require("./phone_pass_test")({ test = test, check = check, Config = Config,
-- placePath = placePath }). ONLY="Phone pass" runs just these.

local TouchLayout = require("../src/shared/TouchLayout")

local DEVICES = {
	{ name = "iPhone SE", w = 667, h = 375, top = 58, left = 0, right = 0, bottom = 0, touch = true },
	{ name = "iPhone 14", w = 844, h = 390, top = 58, left = 47, right = 47, bottom = 0, touch = true },
	{ name = "iPhone Pro Max", w = 932, h = 430, top = 58, left = 59, right = 59, bottom = 0, touch = true },
	{ name = "iPad", w = 1024, h = 768, top = 58, left = 0, right = 0, bottom = 0, touch = true },
	{ name = "Android 640", w = 640, h = 360, top = 58, left = 0, right = 0, bottom = 0, touch = true },
}

local function overlaps(a: any, b: any): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

-- a circle (centre, diameter) against a box
local function circleHits(p: any, b: any): boolean
	local r = p.size / 2
	local cx = math.clamp(p.x, b.x, b.x + b.w)
	local cy = math.clamp(p.y, b.y, b.y + b.h)
	local dx, dy = p.x - cx, p.y - cy
	return dx * dx + dy * dy < r * r - 0.5
end

return function(ctx: { [string]: any })
	local test, check, Config = ctx.test, ctx.check, ctx.Config
	local placePath = ctx.placePath
	local P = Config.Ui.phone
	local C = P.card

	test(
		"Phone pass: the touch corner card clears the stick, the buttons, the top row and the safe area",
		function()
			check(
				C.minH >= 48 + 2 * C.pad,
				"a side-by-side button is at least 48 px tall (Config.Ui touchTarget's floor)"
			)
			check(C.side >= Config.Ui.touchTarget, "and a full touch target wide")
			for _, d in DEVICES do
				local w, h = d.w - d.left - d.right, d.h - d.top - d.bottom
				for _, left in { false, true } do
					for _, user in { 0.8, 1, 1.3 } do
						local o = { touch = true, leftHanded = left, user = user }
						local tag = string.format(
							"%s%s at %d%%",
							d.name,
							if left then " left-handed" else "",
							user * 100
						)
						local b = TouchLayout.cornerCard(Config, w, h, o)
						check(
							b.x >= 0 and b.y >= 0 and b.x + b.w <= w + 0.5 and b.y + b.h <= h + 0.5,
							tag .. ": on screen"
						)
						check(b.h >= C.minH - 0.5 and b.h <= C.maxH + 0.5, tag .. ": its height in range")
						-- room for the words and two side buttons (a short card), or the words over them (a tall one)
						local need = if b.h < C.stackBelow then 4 * C.pad + 2 * C.side + 120 else 200
						check(b.w >= need, tag .. ": wide enough for words and two buttons")
						local zone = TouchLayout.stickZone(w, h, if left then "left" else "default")
						if left then
							-- InputController's own stick reads the whole screen's lower 60% (with the tallest top bar)
							local y = 0.4 * (h + P.topBar) - P.topBar
							zone = { x = zone.x, y = y, w = zone.w, h = h - y }
						end
						check(not overlaps(b, zone), tag .. ": clear of the move stick")
						local placed = TouchLayout.cluster(Config, w, h, o)
						for id, p in placed do
							local slot = TouchLayout.SLOTS[id]
							if not slot.optional or id == "Block" then
								local rad = if id == "Boost" then TouchLayout.RING else 0
								local q = { x = p.x, y = p.y, size = p.size + 2 * rad }
								check(not circleHits(q, b), tag .. ": clear of " .. id)
							end
						end
						local hb = TouchLayout.hud(Config, w, h, o)
						local row =
							{ x = hb.dockLo, y = Config.Ui.safe, w = hb.dockHi - hb.dockLo, h = P.row }
						check(not overlaps(b, row), tag .. ": clear of the top row")
					end
				end
			end
		end
	)

	test("Phone pass: world prompts are thumb-sized on touch; low-end caps hold", function()
		local pw, ph = TouchLayout.prompt(Config, true)
		local hw, hh = TouchLayout.prompt(Config, true, true)
		check(
			ph >= Config.Ui.touchTarget and pw >= 2 * Config.Ui.touchTarget,
			"GRAB / CARRY / LET GO tap size"
		)
		check(hh >= ph and hw == pw, "the hands-full prompt has room for its two lines")
		local dw, dh = TouchLayout.prompt(Config, false)
		check(dw > 0 and dh > 0, "a desktop size")
		-- held beams and breaths drawn at once, per preset
		local drawn = Config.Combat.sweep.drawn
		check(
			drawn.low >= 1 and drawn.low <= drawn.medium and drawn.medium <= drawn.high,
			"sweeps drawn by preset"
		)
		-- the animation tracks
		local AT = Config.Fx.animTracks
		check(AT.maxLoaded >= 32 and AT.maxLoaded < 256, "own tracks capped under Roblox's 256 an Animator")
		check(
			AT.scanGap > 0 and AT.scanGap <= 0.25,
			"others' tracks looked up a few times a second, not each frame"
		)
		check(AT.preloadAll.low == false and AT.preloadAll.high == true, "low preloads only the travel poses")
		-- the boss springs
		local RIG = Config.Cinema.boss.rig
		check(RIG.low.subs <= RIG.medium.subs and RIG.medium.subs <= RIG.high.subs, "sub-steps by preset")
		check(RIG.low.links <= RIG.high.links and RIG.low.springs <= RIG.high.springs, "springs by preset")
		local BossRig = require("../src/shared/BossRig")
		check(type(BossRig.new) == "function", "BossRig loads")
		-- the slide's touch grace (one thumb from BOOST to SLIDE)
		check(
			Config.Move.feel.slide.grace > 0 and Config.Move.feel.slide.grace < 0.6,
			"the slide's BOOST grace"
		)
		local fs = require("@lune/fs")
		local move = fs.readFile("src/client/Controllers/MoveController.luau")
		check(
			string.find(move, "InputController.turnRate()", 1, true) ~= nil,
			"one-hand flight's roll reads the stick"
		)
		check(
			string.find(move, "GetInstanceAddedSignal(tag)", 1, true) ~= nil,
			"poles kept by the tag's signals"
		)
		local anim = fs.readFile("src/client/Controllers/HeroAnimator.luau")
		check(string.find(anim, "AT.maxLoaded", 1, true) ~= nil, "HeroAnimator caps its tracks")
		check(string.find(anim, "animTracks.scanGap", 1, true) ~= nil, "HeroAnimator throttles the scan")
		local sweep = fs.readFile("src/client/Fx/SweepFx.luau")
		check(string.find(sweep, "cap(SW.drawn)", 1, true) ~= nil, "SweepFx caps others' beams")
	end)

	if not placePath then
		return
	end

	test(
		"Phone pass: the new touch buttons, cards and screens laid out headless at phone and tablet sizes",
		function()
			local fs = require("@lune/fs")
			local roblox = require("@lune/roblox")
			local UiSim = require("./uisim")
			local trees = UiSim.load(roblox.deserializePlace(fs.readFile(placePath)))
			-- the words the new moves put on the movement buttons (MoveController.labels)
			local WORDS = {
				{ "surf", { leap = "JUMP OFF", down = "HOLD ON" } },
				{ "carried", { leap = "LET GO" } },
				{ "barrel roll", { leap = "UP", fly = "LAND", boost = "ROLL", down = "DOWN" } },
				{ "slide", { leap = "LEAP", fly = "FLY", boost = "SPRINT", down = "SLIDE" } },
				{ "kick", { leap = "KICK", fly = "FLY", down = "FLIP" } },
				{ "bounce", { leap = "BOUNCE", down = "POUND" } },
				{ "pole", { leap = "SWING", fly = "SWING", down = "FLIP" } },
				{ "dolphin", { leap = "LEAP", boost = "SPRINT" } },
				{ "roll", { leap = "ROLL", fly = "FLY" } },
			}
			local runs = table.clone(DEVICES)
			table.insert(runs, {
				name = "iPhone 14 left-handed",
				w = 844,
				h = 390,
				top = 58,
				left = 47,
				right = 47,
				bottom = 0,
				touch = true,
				leftHanded = true,
			})
			for _, d in runs do
				local sim = UiSim.new(trees, d)
				sim:run("InputController", sim:require("Client.Controllers.InputController").init)
				local M = {}
				for _, m in { "Hud", "TrialHud", "CarryCard", "Journal", "Toasts" } do
					M[m] = sim:require("Client.Ui." .. m)
					if m == "CarryCard" then
						sim:run(m, function()
							M[m].init(function() end)
						end)
					else
						sim:run(m, M[m].init)
					end
				end
				if d.leftHanded then
					sim:run("leftHanded", function()
						M.Hud.setLeftHanded(true)
					end)
				end
				-- the move stick's zone as the device sees it: Roblox's dynamic thumbstick is the left 40% and lower two
				-- thirds of its TouchGui, which sits in the safe area under the top bar (TouchLayout.stickZone); the
				-- left-handed stick is InputController's own, the lower 60% of the right 45% of the whole screen
				local sw, sh = d.w - d.left - d.right, d.h - d.top - d.bottom
				local z = TouchLayout.stickZone(sw, sh, "default")
				local thumb = if d.leftHanded
					then { 0.55, 0.4, 1, 1 }
					else { (d.left + z.x) / d.w, (d.top + z.y) / d.h, (d.left + z.x + z.w) / d.w, 1 }
				local base = { minTap = P.minTap, minText = P.minText, safe = true, textOverlap = true }
				local function report(tag: string, opts: { [string]: any })
					local o = table.clone(base)
					for k, v in opts do
						o[k] = v
					end
					for _, issue in sim:issues(o) do
						check(false, d.name .. " " .. tag .. ": " .. issue)
					end
				end
				-- the movement buttons with each new word, every other action button shown too (the crowded HUD)
				local Move = sim:require("Client.Controllers.MoveController")
				local cluster = sim.playerGui:FindFirstChild("Hud").Cluster
				for _, wset in WORDS do
					Move.labels = function()
						return table.clone(wset[2])
					end
					sim:renderFrame(1 / 60)
					for _, c in cluster:GetChildren() do
						if c:IsA("GuiButton") and c.Name ~= "Catch" then
							local mv = c.Name == "Leap"
								or c.Name == "Fly"
								or c.Name == "Boost"
								or c.Name == "Down"
							c.Visible = if mv then (wset[2] :: any)[string.lower(c.Name)] ~= nil else true
						end
					end
					-- gaps150: on a phone FLY (double-tap) and the sprint (hold) are MOVE's, so MOVE shows for them
					local power = cluster:FindFirstChild("Power")
					local folded = power ~= nil and power.Visible
					for action, word in wset[2] do
						local name = string.upper(string.sub(action, 1, 1)) .. string.sub(action, 2)
						if folded and (name == "Fly" or name == "Boost") then
							name = "Leap"
						end
						local b = cluster:FindFirstChild(name)
						check(b ~= nil and b.Visible, d.name .. " " .. wset[1] .. ": " .. word .. " shows")
					end
					report("HUD " .. wset[1], { thumb = thumb })
				end
				-- the trials: the pad card (yours, and another pick's), the countdown, the run bar over the whole HUD
				check(
					sim:run("pad", function()
						M.TrialHud.showPad(1, 42000, true)
					end),
					d.name .. ": the pad card draws"
				)
				report("trial pad card", { thumb = thumb })
				sim:run("pad other", function()
					M.TrialHud.showPad(2, nil, false)
				end)
				report("trial pad card (another pick's)", { thumb = thumb })
				sim:run("count", function()
					M.TrialHud.countdown(3)
				end)
				sim:run("run", function()
					M.TrialHud.run(83.4, 7, 12, 61000)
				end)
				report("trial run bar", { thumb = thumb })
				sim:run("hide", M.TrialHud.hideAll)
				sim:run("result", function()
					M.TrialHud.result(1, {
						ms = 41200,
						medal = 3,
						newBest = true,
						credits = 150,
						best = 41200,
						weekBest = 39800,
					})
				end)
				report("trial result card", { only = { Trials = true } })
				local trials = sim.playerGui:FindFirstChild("Trials")
				trials.TrialResult.Visible = false
				local rows = {}
				for i = 1, 10 do
					table.insert(
						rows,
						{ rank = i, name = string.rep("W", 20), ms = 40000 + i * 900, me = i == 4 }
					)
				end
				sim:run("board", function()
					M.TrialHud.board(1, { rows = rows, mine = { rank = 4, ms = 43600 } })
				end)
				report("trial board", { only = { Trials = true }, minList = 60 })
				trials.TrialBoard.Visible = false
				-- the carry ask over the whole HUD, with the longest display name
				sim:run("carry", function()
					M.CarryCard.show(string.rep("W", 20))
				end)
				report("carry card", { thumb = thumb })
				sim.playerGui:FindFirstChild("CarryCard").CarryCard.Visible = false
				-- the Journal's FREE EVENTS row: Gale Warning done with REPLAY, and open
				local Story = sim:require("Client.Controllers.StoryClient")
				local SideQuestPlan = require("../src/shared/SideQuestPlan")
				local gale
				for _, chain in Config.SideQuests.chains do
					if chain.layer == "event" then
						gale = chain
					end
				end
				check(gale ~= nil, "a free event chain")
				if gale then
					for _, st in { { state = "done", replay = true }, { state = "open", replay = true } } do
						Story.journal = {
							sq = {
								{
									bit = gale.bit,
									state = st.state,
									replay = st.replay,
									step = 1,
									steps = #gale.steps,
								},
							},
							missions = 0,
							side = "hero",
							rep = {},
						}
						check(
							sim:run("journal " .. st.state, function()
								M.Journal.open("quests")
							end),
							d.name .. ": the Journal draws the event row " .. st.state
						)
						report("Journal FREE EVENTS " .. st.state, { minOrder = 6 })
						sim:run("journal close", M.Journal.close)
					end
					check(SideQuestPlan.byBit(Config, gale.bit) ~= nil, "the event chain by its bit")
				end
				for _, e in sim.errors do
					check(false, d.name .. ": " .. tostring(e))
				end
			end
		end
	)
end
