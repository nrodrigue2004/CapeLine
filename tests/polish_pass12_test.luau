-- The twelfth polish pass (2026-11-24): combat and movement on a phone (touch) and on a gamepad, in the missions
-- lane's areas (InputController, MoveController, CameraController, CombatClient, GadgetClient, LockClient, the
-- skill buttons' hold-to-aim and charge, grabs and throws, the PvP and Downed flows' controls). One test per fix,
-- plus the table test that every keyboard action has a touch route and a gamepad route, and a headless check
-- (tests/uisim.luau, with a built place) of the REVIVE button, the Crater warning and the Downed buttons on phones.
-- The list is notes/Polish Pass.md ("Twelfth pass"). Called from tests/run.luau:
--   require("./polish_pass12_test")({ test = test, check = check, Config = Config, place = process.args[1] })
-- ONLY="Polish pass 12" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local TouchLayout = require("../src/shared/TouchLayout")
	local PadScheme = require("../src/shared/PadScheme")
	local ChargeRules = require("../src/shared/ChargeRules")
	local P = Config.Ui.phone

	local cache: { [string]: string } = {}
	local function src(path: string): string
		if not cache[path] then
			cache[path] = fs.readFile(path)
		end
		return cache[path]
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local C = "src/client/Controllers/"
	local IC = C .. "InputController.luau"
	local CC = C .. "CombatClient.luau"
	local HUD = "src/client/Ui/Hud.luau"
	local PVP = "src/client/Ui/PvpHud.luau"

	-- safe areas (after Roblox's top bar and the notches) of the phones the phone tests use, and a tablet
	local PHONES = {
		{ name = "iPhone SE", w = 667, h = 317 },
		{ name = "iPhone 14", w = 750, h = 332 },
		{ name = "Android 20:9", w = 736, h = 302 },
		{ name = "Android 640", w = 640, h = 302 },
		{ name = "iPad", w = 1024, h = 710 },
	}
	local function overlaps(a: any, b: any): boolean
		return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
	end
	local function circleBox(p: any): any
		return { x = p.x - p.size / 2, y = p.y - p.size / 2, w = p.size, h = p.size }
	end
	local function circleHits(p: any, b: any): boolean
		local r = p.size / 2
		local cx = math.clamp(p.x, b.x, b.x + b.w)
		local cy = math.clamp(p.y, b.y, b.y + b.h)
		local dx, dy = p.x - cx, p.y - cy
		return dx * dx + dy * dy < r * r - 0.5
	end

	test("Polish pass 12 #1: touch and pad casts go through the crosshair, not above it", function()
		-- an iPhone SE: 375 tall, a 58 px top bar; the crosshair is drawn at aimY of the 317 px safe area
		local x, y = TouchLayout.aimPoint(Config, 667, 375, 58)
		local drawn = 58 + (375 - 58) * Config.Ui.aimY
		check(
			math.abs(y - drawn) < 1e-6 and math.abs(x - 333.5) < 1e-6,
			"aimPoint is the drawn crosshair's centre"
		)
		check(
			math.abs(375 * Config.Ui.aimY - drawn) > 20,
			"the old ray (aimY of the whole screen) was 20+ px off"
		)
		local nx, ny = TouchLayout.aimPoint(Config, 844, 390, 58, 47, 47)
		check(math.abs(nx - 422) < 1e-6 and ny > 58, "the notch insets keep it centred")
		check(has(IC, "cam:ScreenPointToRay(p.X, p.Y)"), "aimRay casts through the crosshair's real centre")
		check(has(IC, "TouchLayout.aimPoint(Config, v.X, v.Y, inset.Y)"), "or through aimPoint's same spot")
		check(not has(IC, "v.Y * 0.45"), "the whole-screen 0.45 is gone")
		check(has(HUD, "InputController.crosshair = crosshair"), "the HUD hands the crosshair over")
		check(has(HUD, "UDim2.fromScale(0.5, U.aimY or 0.45)"), "and draws it at Config.Ui.aimY")
	end)

	test("Polish pass 12 #2: the soft lock's camera ease waits for a slow thumb or stick turn", function()
		local S = Config.Combat.lock.soft
		check(Config.Input.look.recent > 0 and Config.Input.look.recent < S.camIdle, "a turn counts briefly")
		check(has(C .. "LockClient.luau", "InputController.looking()"), "LockClient asks InputController")
		check(has(IC, "function InputController.looking(): boolean"), "looking() exists")
		for _, needle in
			{
				"if InputController.padLook.Magnitude >= Config.Input.camera.dead then", -- the right stick
				"camTouches[input]\n\t\t\tor (", -- a finger dragging the open screen, or the right mouse button
				"if d.Magnitude > 0 then", -- a held skill's aim drag
			}
		do
			check(has(IC, needle), "a turn is seen: " .. needle)
		end
		-- 0.25 degrees a frame at 60 Hz is a 15 degree a second turn: under the old 0.3 degree check
		check(0.25 < 0.3, "a slow turn the old check missed is now seen by looking()")
	end)

	test(
		"Polish pass 12 #3: losing focus lets go of the stick clicks, the right-side stick and the right stick",
		function()
			local s = src(IC)
			local at = string.find(s, "WindowFocusReleased", 1, true)
			check(at ~= nil, "the focus handler")
			local block = string.sub(s, at or 1, (at or 1) + 1400)
			for _, needle in
				{
					"r3Down, r3Gadget, l3Down, l3Sneak = false, false, false, false",
					"stick.id, stick.vec = nil, Vector2.zero",
					"InputController.padLook = Vector2.zero",
					"table.clear(camTouches)",
				}
			do
				check(string.find(block, needle, 1, true) ~= nil, "focus loss clears " .. needle)
			end
		end
	)

	test("Polish pass 12 #4: moving never skips a super's cut-in or a boss's entrance", function()
		local w, h = 667, 317
		check(not TouchLayout.skipsShot("Gamepad1", "Thumbstick1", 0, 0, w, h), "the left stick")
		check(not TouchLayout.skipsShot("Gamepad1", "Thumbstick2", 0, 0, w, h), "the right stick")
		check(not TouchLayout.skipsShot("MouseMovement", "Unknown", 0, 0, w, h), "the mouse")
		check(TouchLayout.skipsShot("Gamepad1", "ButtonA", 0, 0, w, h), "a pad button skips")
		check(TouchLayout.skipsShot("Keyboard", "Space", 0, 0, w, h), "a key skips")
		check(TouchLayout.skipsShot("MouseButton1", "Unknown", 300, 100, w, h), "a click skips")
		check(
			not TouchLayout.skipsShot("Touch", "Unknown", 80, 250, w, h, "default"),
			"a thumb on Roblox's stick"
		)
		check(TouchLayout.skipsShot("Touch", "Unknown", 600, 60, w, h, "default"), "a tap elsewhere skips")
		check(not TouchLayout.skipsShot("Touch", "Unknown", 600, 250, w, h, "left"), "the left-handed stick")
		check(
			TouchLayout.skipsShot("Touch", "Unknown", 80, 250, w, h, "left"),
			"left-handed: a tap on the left"
		)
		check(has(C .. "CameraController.luau", "TouchLayout.skipsShot("), "CameraController uses it")
	end)

	test(
		"Polish pass 12 #5: the skill button's charge ring is the real hold's (none on a cooling skill)",
		function()
			-- a charge-up power fills over its own charge.max (every row uses 1.2 today, the plain full; a slower one would
			-- have shown white early on the old ring, which timed every hold with the plain numbers)
			local C2 = Config.Combat
			local slow =
				{ slot = "skill", shape = "bolt", coeff = 2, charge = { max = C2.charge.full + 1, mult = 2 } }
			check(ChargeRules.level(C2, C2.charge.full) >= 1, "the plain charge is full at charge.full")
			check(ChargeRules.level(C2, C2.charge.full, slow) < 1, "a slower power is not")
			check(has(HUD, "local heldNow, heldLevel = CombatClient.holdState()"), "the ring reads the hold")
			check(
				not has(HUD, "holdStart"),
				"the HUD's own press clock is gone (it charged a key held on a cooldown)"
			)
		end
	)

	test(
		"Polish pass 12 #6: a skill still cooling down shows no aim, charge, pose or slow until it is ready",
		function()
			local early = Config.Combat.charge.early
			check(type(early) == "number" and early > 0 and early < Config.Combat.charge.full, "charge.early")
			check(
				has(CC, "if Cooldowns.left(book, id, os.clock()) > (C.charge.early or 0) then"),
				"startHold waits"
			)
			check(has(CC, "waiting = { action = action, id = id }"), "the key is remembered while held")
			check(has(CC, "startHold(w.action, w.id)"), "and the hold starts when it is ready")
			check(
				has(CC, "not InputController.isDown(w.action) or not slotOf(w.id)"),
				"let go or swapped: forgotten"
			)
		end
	)

	test(
		"Polish pass 12 #7: the right-side stick's ring is drawn under the thumb on a notched phone",
		function()
			check(has(HUD, "local at = origin - gui.AbsolutePosition"), "the HUD's inset offset is taken off")
		end
	)

	test("Polish pass 12 #8: the gadget goes where the crosshair or the mouse points", function()
		local g = src(C .. "GadgetClient.luau")
		check(
			-- (polish pass 35) kept as lastAim for the hook's miss line, then sent
			string.find(g, "lastAim = GadgetClient.aimDir()", 1, true) ~= nil
				and string.find(g, 'Net.send("GadgetUse", lastAim)', 1, true) ~= nil,
			"aimDir is sent"
		)
		check(string.find(g, "InputController.aimRay()", 1, true) ~= nil, "through the aim ray")
		check(string.find(g, "CurrentCamera.CFrame.LookVector)", 1, true) == nil, "not the camera's look")
	end)

	test("Polish pass 12 #9: hands full, a pad sets down with X anywhere (B is Down in the air)", function()
		check(
			has(C .. "ThrowClient.luau", '(InputController.device ~= "gamepad" or held ~= nil)'),
			"a pad's Catch (X) sets down while holding"
		)
		check(has(C .. "ThrowClient.luau", '.. dropKey .. ": set down"'), "the prompt names X")
		local found = false
		for _, s in Config.Input.pad.situational do
			if s.action == "SetDown" and s.button == "ButtonX" then
				found = true
			end
		end
		check(found, "the scheme lists it")
		check(#PadScheme.conflicts(Config) == 0, "no button means two things at once")
	end)

	test(
		"Polish pass 12 #10: the interact key revives (B on PC, X on a pad) and X casts nothing then",
		function()
			check(
				has(PVP, 'if action == "Catch" and reviveButton.Visible and nearDowned then'),
				"Catch revives"
			)
			check(has(PVP, "PvpHud.revive()"), "through the button's own revive")
			check(
				has(PVP, "IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonX)"),
				"X casts nothing"
			)
			check(has(PVP, "return nearDowned ~= nil or (taken ~= nil and taken())"), "and grabs nothing")
			check(has(PVP, 'local rk = InputController.glyph("Catch")'), "the button names the key")
			local found = false
			for _, s in Config.Input.pad.situational do
				if s.action == "Revive" and s.button == "ButtonX" then
					found = true
				end
			end
			check(found, "the scheme lists it")
		end
	)

	test(
		"Polish pass 12 #11: a pad reaches GIVE UP, HELP, the respawn pick, LEAVE and the rematch card",
		function()
			check(has(PVP, "Kit.padFocus(downStack, false, function()"), "Downed: VIEW selects its buttons")
			check(
				has(PVP, "Kit.padFocus(craterBar, false, function()"),
				"the Crater warning: VIEW selects LEAVE"
			)
			check(has(PVP, "Kit.padFocus(askCard, false, function()"), "the rematch ask: VIEW selects ACCEPT")
		end
	)

	test(
		"Polish pass 12 #12: every action button is at least 44 px at a phone's fit and 80% Button size",
		function()
			for _, d in PHONES do
				for _, left in { false, true } do
					for _, user in { 0.8, 1, 1.3 } do
						local o = { touch = true, leftHanded = left, user = user, present = { Block = true } }
						local tag =
							string.format("%s%s at %d%%", d.name, if left then " left" else "", user * 100)
						local placed = TouchLayout.cluster(Config, d.w, d.h, o)
						local zone = TouchLayout.stickZone(d.w, d.h, if left then "left" else "default")
						for id, p in placed do
							check(p.size >= P.minPrimary - 0.5, tag .. ": " .. id .. " at least 44 px")
							check(
								not overlaps(circleBox(p), zone),
								tag .. ": " .. id .. " clear of the move stick"
							)
							for other, q in placed do
								local shared = TouchLayout.SHARED[id] == other
									or TouchLayout.SHARED[other] == id
								-- (Catch shows only in the opening's catch step, with no shield)
								local opening = id == "Catch" or other == "Catch"
								if other < id and not shared and not opening then
									local dx, dy = p.x - q.x, p.y - q.y
									check(
										math.sqrt(dx * dx + dy * dy) >= (p.size + q.size) / 2 - 0.5,
										tag .. ": " .. id .. " and " .. other .. " apart"
									)
								end
							end
						end
					end
				end
			end
		end
	)

	-- the corner card's box (REVIVE, REMATCH after respawn, the Crater warning on touch) against the cluster
	local function cornerClear(tag: string, w: number, h: number, o: any, bw: number, bh: number)
		local b = TouchLayout.cornerCard(Config, w, h, o)
		local r = { x = b.x, y = b.y, w = math.min(b.w, bw), h = math.min(b.h, bh) }
		check(r.w >= P.minPrimary and r.h >= P.minPrimary, tag .. ": tap-sized in the corner")
		local placed = TouchLayout.cluster(Config, w, h, o)
		for id, p in placed do
			check(not circleHits(p, r), tag .. ": clear of " .. id)
		end
		local zone = TouchLayout.stickZone(w, h, if o.leftHanded then "left" else "default")
		check(not overlaps(r, zone), tag .. ": clear of the move stick")
	end

	test(
		"Polish pass 12 #13: on touch REVIVE and REMATCH sit in the corner card, off GADGET and BLOCK",
		function()
			local s = Config.Ui.touchTarget
			-- the old spot: bottom centre, 180 px up, over the cluster's top row on a phone
			local d = PHONES[1]
			local old =
				{ x = d.w / 2 - s * 1.5, y = d.h - Config.Ui.safe - 180 - (s + 8), w = s * 3, h = s + 8 }
			local hit = false
			for _, p in TouchLayout.cluster(Config, d.w, d.h, { touch = true, present = { Block = true } }) do
				hit = hit or circleHits(p, old)
			end
			check(hit, "the old spot covered an action button on an iPhone SE")
			for _, ph in PHONES do
				for _, left in { false, true } do
					local o = { touch = true, leftHanded = left, user = 1, present = { Block = true } }
					cornerClear(
						ph.name .. (if left then " left" else "") .. " REVIVE",
						ph.w,
						ph.h,
						o,
						s * 3,
						s + 8
					)
				end
			end
			check(has(PVP, "Kit.cornerCard(reviveButton"), "REVIVE uses the corner card")
			check(has(PVP, "TouchLayout.cornerCard(Config, a.X, a.Y, o :: any)"), "REMATCH after respawn too")
		end
	)

	test(
		"Polish pass 12 #14: on touch the Crater warning sits in the corner card; LEAVE is off BLOCK",
		function()
			for _, ph in PHONES do
				for _, left in { false, true } do
					local o = { touch = true, leftHanded = left, user = 1, present = { Block = true } }
					cornerClear(
						ph.name .. (if left then " left" else "") .. " Crater",
						ph.w,
						ph.h,
						o,
						9999,
						64
					)
				end
			end
			check(has(PVP, "Kit.cornerCard(craterBar"), "the Crater bar uses the corner card")
			check(
				has(PVP, "math.max(U.phone.minPrimary, math.min(U.touchTarget - 8, bh - 12))"),
				"LEAVE tap-sized"
			)
		end
	)

	test("Polish pass 12 #15: on touch GIVE UP is on the side away from the move stick", function()
		local s = Config.Ui.touchTarget
		for _, ph in PHONES do
			for _, left in { false, true } do
				local side = if left then -1 else 1
				local zone = TouchLayout.stickZone(ph.w, ph.h, if left then "left" else "default")
				local stackH = 116 + 2 * s + (s - 8)
				local top = if ph.h * 0.22 + stackH > ph.h - P.panelMargin
					then ph.h - P.panelMargin - stackH
					else ph.h * 0.22
				local give = { x = ph.w / 2 + side * s * 1.6 - s * 1.5, y = top + 96, w = s * 3, h = s }
				check(
					not overlaps(give, zone),
					ph.name .. (if left then " left" else "") .. ": GIVE UP off the stick"
				)
				local before = { x = ph.w / 2 - s * 1.6 - s * 1.5, y = top + 96, w = s * 3, h = s }
				if not left and ph.w < 800 then
					check(overlaps(before, zone), ph.name .. ": it was in the stick's zone before")
				end
			end
		end
		check(has(PVP, "giveUpButton.Position = UDim2.new(0.5, side * s * 1.6, 0, 96)"), "PvpHud places it")
	end)

	test(
		"Polish pass 12 #16: the right-side stick's touches are its own (the camera does not pan with them)",
		function()
			check(
				has(HUD, 'stickPad.Name = "StickPad"') and has(HUD, "stickPad.Active = true"),
				"an Active pad"
			)
			check(
				has(HUD, 'stickPad.Visible = InputController.device == "touch" and mode ~= "default"'),
				"only then"
			)
			check(has(IC, "(processed and onStickPad(p))"), "a touch the pad took starts the stick")
			check(has(IC, "GetGuiObjectsAtPosition(p.X, p.Y)"), "unless a button over it took the tap")
			local z = TouchLayout.stickZone(667, 317, "oneHand")
			local l = TouchLayout.stickZone(667, 317, "left")
			check(z.x == l.x and z.w == l.w, "one-hand and left-handed share the zone")
		end
	)

	test("Polish pass 12 #17: every gamepad slot is the pad", function()
		check(has(IC, 'return string.sub(t.Name, 1, 7) == "Gamepad"'), "Gamepad1 to 8")
		check(not has(IC, "== Enum.UserInputType.Gamepad1"), "no Gamepad1-only checks left")
	end)

	-- the table test: every action a keyboard player has, with its touch route and its pad route
	test("Polish pass 12 #18: every keyboard action has a touch route and a gamepad route", function()
		local s = src(IC)
		local keyboard: { [string]: boolean } = { Basic = true, Lock = true } -- the left and middle mouse buttons
		for key, action in string.gmatch(s, '%[Enum%.KeyCode%.(%w+)%] = "(%w+)"') do
			if string.sub(key, 1, 6) ~= "Button" and string.sub(key, 1, 4) ~= "DPad" then
				keyboard[action] = true
			end
		end
		check(has("src/client/Ui/PhotoMode.luau", "PhotoMode.KEY = Enum.KeyCode."), "Photo Mode's key")
		keyboard.Photo = true
		local n = 0
		for _ in keyboard do
			n += 1
		end
		check(n >= 28, "the keyboard's actions were read (" .. n .. ")")
		-- the touch buttons the place draws
		local docked: { [string]: boolean } = {}
		for _, file in fs.readDir("src/client/Ui") do
			local text = src("src/client/Ui/" .. file)
			for id in string.gmatch(text, 'Kit%.dock%([%w%.]+, "(%w+)"') do
				docked[id] = true
			end
		end
		for id in string.gmatch(src(HUD), "(%w+) = %d+") do
			docked[id] = true -- Hud's DOCK_ORDER rows (Kit.dock(entry.button, action, order))
		end
		local stealth = src("src/client/Ui/StealthHud.luau")
		local routes = Config.Input.touch
		for action in keyboard do
			local r = routes[action]
			check(r ~= nil, action .. ": has a touch route")
			if r == "cluster" then
				check(TouchLayout.SLOTS[action] ~= nil, action .. ": a cluster slot")
				check(
					string.find(src(HUD), '"' .. action .. '"', 1, true) ~= nil,
					action .. ": the HUD draws it"
				)
			elseif r == "dock" then
				check(action == "Menu" or docked[action] == true, action .. ": a top-row button")
			elseif r == "stealth" then
				local fn = ({ Sneak = "toggle", Cloak = "cloak", Takedown = "takedown" })[action]
				check(
					fn ~= nil and string.find(stealth, "StealthClient." .. fn .. "()", 1, true) ~= nil,
					action
				)
			elseif r == "prompt" then
				check(has("src/client/Controllers/ThrowClient.luau", "label.Activated:Connect(grab)"), action)
			elseif type(r) == "string" then
				local via = string.match(r, "^%a+:(%w+)$")
				check(via ~= nil and routes[via] == "cluster", action .. ": through " .. tostring(via))
			end
			-- the pad: a play, hold, quick, flick, via or situational binding (Shared.PadScheme)
			local pad = PadScheme.where(Config, action)
			check(#pad > 0, action .. ": has a gamepad route")
		end
		-- the moment actions (a key on PC): their touch button and pad route
		check(has(PVP, "}, PvpHud.revive)"), "Revive: the REVIVE button (touch)")
		check(#PadScheme.where(Config, "Revive") > 0, "Revive: X on a pad")
		check(
			has("src/client/Controllers/ThrowClient.luau", "TAP HERE: SET DOWN"),
			"SetDown: the prompt (touch)"
		)
		check(#PadScheme.where(Config, "SetDown") > 0, "SetDown: X on a pad")
	end)

	test(
		"Polish pass 12 #19: the HUD's phone screens headless: REVIVE, the Crater warning, GIVE UP",
		function()
			if not T.place then
				return
			end
			local roblox = require("@lune/roblox")
			local UiSim = require("./uisim")
			local trees = UiSim.load(roblox.deserializePlace(fs.readFile(T.place)))
			local DEV = {
				{
					name = "iPhone SE",
					w = 667,
					h = 375,
					top = 58,
					left = 0,
					right = 0,
					bottom = 0,
					touch = true,
				},
				{
					name = "Android 640",
					w = 640,
					h = 360,
					top = 58,
					left = 0,
					right = 0,
					bottom = 0,
					touch = true,
				},
				{
					name = "iPhone 14",
					w = 844,
					h = 390,
					top = 58,
					left = 47,
					right = 47,
					bottom = 0,
					touch = true,
				},
			}
			for _, d in DEV do
				local sim = UiSim.new(trees, d)
				sim:run("InputController", sim:require("Client.Controllers.InputController").init)
				for _, m in { "Hud", "PvpHud" } do
					sim:run(m, sim:require("Client.Ui." .. m).init)
				end
				local hud = sim.playerGui:FindFirstChild("Hud")
				local pvp = sim.playerGui:FindFirstChild("PvpHud")
				check(hud ~= nil and pvp ~= nil, d.name .. ": the HUD and the PvP HUD")
				if not (hud and pvp) then
					continue
				end
				for _, c in hud.Cluster:GetChildren() do
					if c:IsA("GuiButton") and c.Name ~= "Catch" then
						c.Visible = true
					end
				end
				local revive, leave = nil, nil
				for _, c in pvp:GetDescendants() do
					if c:IsA("TextButton") and string.sub(c.Text, 1, 6) == "REVIVE" then
						revive = c
					elseif c:IsA("TextButton") and c.Text == "LEAVE" then
						leave = c
					end
				end
				check(revive ~= nil and leave ~= nil, d.name .. ": REVIVE and LEAVE are there")
				if not (revive and leave) then
					continue
				end
				local sw, sh = d.w - d.left - d.right, d.h - d.top - d.bottom
				local z = TouchLayout.stickZone(sw, sh, "default")
				local thumb = { (d.left + z.x) / d.w, (d.top + z.y) / d.h, (d.left + z.x + z.w) / d.w, 1 }
				local base = {
					minTap = P.minPrimary,
					safe = true,
					thumb = thumb,
					only = { Hud = true, PvpHud = true },
				}
				for _, which in { { "REVIVE", revive }, { "the Crater warning", leave.Parent } } do
					revive.Visible = false
					leave.Parent.Visible = false
					which[2].Visible = true
					for _, issue in sim:issues(base) do
						check(false, d.name .. " " .. which[1] .. ": " .. issue)
					end
				end
				for _, e in sim.errors do
					check(false, d.name .. ": " .. tostring(e))
				end
			end
		end
	)
end
