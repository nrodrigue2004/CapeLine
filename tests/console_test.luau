-- Console support (Everything Left 890, 2026-11-23, the missions lane: nate asked "Should we add console support too").
-- The pure half checks the controller scheme (Config.Input through Shared.PadScheme): every action the game listens
-- for has a pad binding, no button means two things in one layer, InputController's pad lines and hints match the
-- config, the glyphs cover every prompt (HUD buttons, the prologue's QTEs and hints, the stealth prompts, every
-- mobility move's card) for Xbox and PlayStation, the 10-foot sizes, the aim assist (never more on heroes than a
-- mouse) and the camera speed, and the new settings. The source half checks every screen sets up the pad's
-- selection (a default button, B to close or a pick that must be answered) and the wiring. The headless half
-- (tests/uisim.luau, with a built place) lays out the HUD and the main screens at 1920 x 1080 on a ten-foot TV with
-- a pad and asserts no overlaps, nothing off screen, no tiny text or buttons, a first button to select, B closing.
-- Called from tests/run.luau: require("./console_test")({ test = test, check = check, Config = Config,
-- placePath = placePath }). ONLY="Console" runs just these.

local fs = require("@lune/fs")

local PadScheme = require("../src/shared/PadScheme")
local MoveActs = require("../src/shared/MoveActs")
local SettingsRules = require("../src/shared/SettingsRules")

-- the screens a pad must get around (the brief's list), and how each sets up selection
local SCREENS = {
	{ "src/client/Ui/Journal.luau", "opening" },
	{ "src/client/Ui/CreatorScreen.luau", "padFocus" },
	{ "src/client/Ui/LoadoutScreen.luau", "opening" },
	{ "src/client/Ui/GearScreen.luau", "opening" },
	{ "src/client/Ui/ShopHud.luau", "opening" },
	{ "src/client/Ui/MapScreen.luau", "opening" },
	{ "src/client/Ui/ContractBoard.luau", "opening" },
	{ "src/client/Ui/HqHud.luau", "opening" },
	{ "src/client/Ui/SettingsMenu.luau", "opening" },
	{ "src/client/Ui/SquadHud.luau", "opening" },
	{ "src/client/Ui/PhotoMode.luau", "padFocus" },
	{ "src/client/Ui/DevPanel.luau", "opening" },
	{ "src/client/Ui/StoryHud.luau", "padFocus" }, -- the choice card and the broadcast
	{ "src/client/Ui/CarryCard.luau", "padFocus" },
	{ "src/client/Ui/TrialHud.luau", "padFocus" },
	{ "src/client/Ui/MainMenu.luau", "padFocus" },
	{ "src/client/Ui/Popups.luau", "padFocus" }, -- every card that pops by itself
	{ "src/client/Ui/Radar.luau", "opening" }, -- the ping wheel
}
-- padFocus screens where B has nothing to go back to (a pick that must be answered): B keeps the selection in it
local NO_BACK = { ["src/client/Ui/MainMenu.luau"] = true }

return function(ctx: { [string]: any })
	local test, check, Config = ctx.test, ctx.check, ctx.Config
	local placePath = ctx.placePath
	local I = Config.Input

	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end

	test(
		"Console: every action has a pad binding, no two in one layer, the pad lines match Config.Input",
		function()
			check(
				#PadScheme.conflicts(Config) == 0,
				"no conflicts: " .. table.concat(PadScheme.conflicts(Config), "; ")
			)
			local ids = {}
			for _, a in I.actions do
				table.insert(ids, a.id)
			end
			local unbound = PadScheme.unbound(Config, ids)
			check(#unbound == 0, "every listed action has a pad binding: " .. table.concat(unbound, ", "))
			-- every keyboard action InputController knows is on the pad too, and the pad lines are Config.Input's
			local ic = src("src/client/Controllers/InputController.luau")
			local keys = string.match(ic, "local KEYS: [^\n]*\n(.-)\n}") or ""
			local padLines: { [string]: string } = {}
			local known: { [string]: boolean } = {}
			for _, id in ids do
				known[id] = true
			end
			for code, action in string.gmatch(keys, '%[Enum%.KeyCode%.(%w+)%] = "(%w+)"') do
				if string.sub(code, 1, 6) == "Button" or string.sub(code, 1, 4) == "DPad" then
					padLines[code] = action
				else
					check(known[action] == true, action .. " (key " .. code .. ") is in Config.Input.actions")
					check(
						#PadScheme.where(Config, action) > 0,
						action .. " (key " .. code .. ") is reachable on a pad"
					)
				end
			end
			for button, action in I.pad.play do
				check(padLines[button] == action, "InputController's " .. button .. " line is " .. action)
			end
			for button, action in padLines do
				local h = I.pad.holds[button]
				check(
					I.pad.play[button] ~= nil or (h ~= nil and h.tap == action),
					button .. " is in Config.Input.pad.play (or its tap in holds)"
				)
			end
			-- every action a module listens for is a known action (or its pad gets no way to it)
			local listened: { [string]: string } = {}
			local function scan(dir: string)
				for _, name in fs.readDir(dir) do
					local path = dir .. "/" .. name
					if fs.isDir(path) then
						scan(path)
					elseif string.sub(name, -5) == ".luau" then
						local s = src(path)
						if string.find(s, "InputController.Pressed:Connect", 1, true) then
							for a in string.gmatch(s, 'action == "(%u%w+)"') do
								listened[a] = path
							end
						end
					end
				end
			end
			scan("src/client")
			for a, path in listened do
				check(known[a] == true, a .. " (listened for in " .. path .. ") is in Config.Input.actions")
			end
			check(next(listened) ~= nil, "found the listeners")
			-- the tap and hold time matches the lock's and the stealth's
			check(I.pad.holdTime == Config.Combat.lock.padHold, "the R3 hold is the lock's padHold")
			check(I.pad.holdTime == Config.Stealth.keys.padHold, "the L3 hold is the stealth padHold")
			-- the quick layer: every button a real pad button and none the modifier
			for button in I.pad.quick do
				check(I.glyphs.xbox[button] ~= nil, button .. " is a pad button")
			end
			check(I.pad.quick[I.pad.mod] == nil and I.pad.play[I.pad.mod] == "Menu", "a tap of VIEW is Menu")
			-- the screens and rarer actions the quick layer reaches
			for _, a in
				{ "Map", "Journal", "Emote", "Photo", "Loadout", "Gear", "Shop", "Settings", "Squad", "Ping" }
			do
				local found = false
				for _, r in PadScheme.where(Config, a) do
					found = found or r.layer == "quick"
				end
				check(found, a .. " is on the quick layer")
			end
			-- the menu layer: A, B, the tabs and the D-pad
			check(I.pad.menu.ButtonB == "Back" and I.pad.menu.ButtonA == "Press", "A presses, B goes back")
			check(
				I.pad.menu.ButtonL1 == "TabLeft" and I.pad.menu.ButtonR1 == "TabRight",
				"LB / RB change tabs"
			)
		end
	)

	test("Console: the glyphs cover every prompt for Xbox and PlayStation, swapped live", function()
		-- platform from what UserInputService says
		check(PadScheme.platform("ButtonCross", nil) == "ps", "ButtonCross is a PlayStation pad")
		check(
			PadScheme.platform(
				"ButtonA",
				"rbxasset://textures/ui/Controls/PlayStationController/ButtonCross.png"
			) == "ps",
			"a PlayStation image path"
		)
		check(
			PadScheme.platform("ButtonA", "rbxasset://textures/ui/Controls/xboxA.png") == "xbox",
			"an Xbox pad"
		)
		check(PadScheme.platform(nil, nil) == "xbox", "nothing known: Xbox names")
		-- every button has both glyphs, and the face buttons differ
		for button, x in I.glyphs.xbox do
			local p = I.glyphs.ps[button]
			check(type(p) == "string" and #p > 0, button .. " has a PlayStation glyph")
			check(#x > 0, button .. " has an Xbox glyph")
		end
		for _, b in { "ButtonA", "ButtonB", "ButtonX", "ButtonY", "ButtonL1", "ButtonR2", "ButtonL3" } do
			check(I.glyphs.ps[b] ~= I.glyphs.xbox[b], b .. " reads its own way on a PlayStation pad")
		end
		-- InputController's hand-written Xbox hints are what the scheme gives (they swap to PS glyphs at run time)
		local ic = src("src/client/Controllers/InputController.luau")
		local block = string.match(ic, "InputController%.padHints = {\n(.-)\n}") or ""
		local xh = PadScheme.hints(Config, "xbox")
		local n = 0
		for action, hint in string.gmatch(block, '(%w+) = "([^"]+)"') do
			n += 1
			check(
				xh[action] == hint,
				action .. "'s hint " .. hint .. " is the scheme's (" .. tostring(xh[action]) .. ")"
			)
		end
		check(n >= 15, "the hand-written hints read")
		check(
			has("src/client/Controllers/InputController.luau", "PadScheme.translate(Config, hint, platform)"),
			"they swap to the pad's glyphs"
		)
		check(
			has("src/client/Controllers/InputController.luau", "UserInputService:GetStringForKeyCode"),
			"the pad's make from GetStringForKeyCode"
		)
		check(
			has("src/client/Controllers/InputController.luau", "UserInputService:GetImageForKeyCode"),
			"and GetImageForKeyCode"
		)
		check(
			has(
				"src/client/Controllers/InputController.luau",
				"UserInputService.GamepadConnected:Connect(refreshPad)"
			),
			"a pad plugged in swaps the glyphs live"
		)
		for _, f in { "src/client/Ui/Hud.luau", "src/client/Ui/QteHud.luau", "src/client/Ui/StealthHud.luau" } do
			check(
				has(f, "InputController.PadChanged:Connect"),
				f .. " redraws its prompts when the pad changes"
			)
		end
		-- every prompt's action has a hint on both pads: the HUD buttons, the QTEs, the prologue hints, stealth
		local prompts: { [string]: boolean } = {}
		for _, a in
			{ "Leap", "Fly", "Boost", "Down", "Basic", "Skill1", "Skill2", "Skill3", "Skill4", "Super" }
		do
			prompts[a] = true
		end
		for _, a in { "Awaken", "Swap", "Gadget", "Block", "Lock", "Catch", "Sneak", "Cloak", "Takedown" } do
			prompts[a] = true
		end
		for word in pairs(Config.Story.opening.qte.words) do
			if string.match(word, "^%u") then
				prompts[word] = true
			end
		end
		local function tokens(t: any, seen: { [any]: boolean })
			seen[t] = true
			for _, v in t do
				if type(v) == "string" then
					for tok in string.gmatch(v, "{(%u%a+)}") do
						if Config.Move.moveKeys.gamepad[tok] == nil then
							prompts[tok] = true
						end
					end
				elseif type(v) == "table" and not seen[v] then
					tokens(v, seen)
				end
			end
		end
		tokens(Config.Ui.prologue, {})
		for a in prompts do
			for _, pf in { "xbox", "ps" } do
				local h = PadScheme.hint(Config, a, pf)
				check(type(h) == "string" and #h > 0, a .. " has a " .. pf .. " hint")
			end
		end
		-- every mobility move's card on both pads: each {key} named, no Xbox word left on a PlayStation pad
		local XBOX_WORDS = { "LT", "RT", "LB", "RB", "LS", "RS", "VIEW" }
		local psKeys = PadScheme.moveKeys(Config, "ps")
		for id, mv in Config.Move.moves do
			if mv.how then
				for _, pf in { "xbox", "ps" } do
					local keys = if pf == "ps" then psKeys else nil
					local text = MoveActs.howTo(Config.Move, id, "gamepad", keys)
					check(
						not string.find(text, "{", 1, true),
						id .. " (" .. pf .. "): every button named: " .. text
					)
					if pf == "ps" then
						for _, w in XBOX_WORDS do
							check(
								not string.find(text, "%f[%w]" .. w .. "%f[%W]"),
								id .. ": no Xbox " .. w .. " on PS: " .. text
							)
						end
					end
				end
			end
		end
		check(psKeys.Leap == "✕" and psKeys.Boost == "L2", "PlayStation move words: Leap ✕, Boost L2")
		check(string.find(psKeys.Roll, "L2", 1, true) ~= nil, "the roll's words name L2")
		check(PadScheme.hint(Config, "Map", "xbox") == "VIEW+A", "a quick hint reads VIEW+A")
		check(PadScheme.hint(Config, "Map", "ps") == "CREATE+✕", "and CREATE+✕ on a PlayStation pad")
		check(PadScheme.hint(Config, "Gadget", "ps") == "R3 hold", "a hold reads R3 hold")
		-- the prompts that named keyboard keys now name the pad's
		check(
			has("src/client/Controllers/ThrowClient.luau", '"GRAB [" .. grabKey .. "]"'),
			"GRAB names the pad's button"
		)
		check(
			has("src/client/Controllers/HallClient.luau", "InputController.promptKey()"),
			"the Hall's signs too"
		)
		check(has("src/client/Ui/CinemaHud.luau", '"SKIP (B)"'), "SKIP (B) on Xbox")
		check(has("src/client/Ui/CinemaHud.luau", "InputController.padHints.Down"), "SKIP names circle on PS")
		check(has("src/client/Ui/MoveTutor.luau", "InputController.moveKeys(dev)"), "the move tutor's words")
		check(
			has("src/client/Ui/LoadoutScreen.luau", "InputController.moveKeys(InputController.device)"),
			"the MOBILITY cards' words"
		)
	end)

	test(
		"Console: 10-foot sizes, light aim assist (no edge on heroes), camera speed, the settings",
		function()
			local T = I.tenFoot
			check(
				T.text > 1 and T.text <= 1.6 and T.panel > 1 and T.panel <= 1.6,
				"TV text and panels grow, capped"
			)
			check(T.safe > 0 and T.safe <= 0.06, "a TV-safe margin")
			-- a fitted panel on a 1080p TV: bigger than on a PC, never past the safe area
			for _, d in { { 1920, 1080 }, { 1280, 720 }, { 3840, 2160 } } do
				local w, h = d[1], d[2]
				local pw, ph, k = PadScheme.tenFootFit(Config, w, h, 640, 420, 980, 700)
				local m = PadScheme.safeInset(Config, w, h)
				check(
					pw * k <= w - 2 * m + 1 and ph * k <= h - 2 * m + 1,
					w .. "x" .. h .. ": inside the TV-safe area"
				)
				check(
					k >= Config.Ui.phone.minPanelScale and k <= T.panel + 1e-6,
					w .. "x" .. h .. ": scale in range"
				)
				check(pw >= 640 and ph >= 420, w .. "x" .. h .. ": at least the design size")
			end
			local _, _, k1080 = PadScheme.tenFootFit(Config, 1920, 1080, 640, 420, 980, 700)
			check(k1080 > 1.2, "a 1080p TV draws panels at least 1.2x")
			-- aim assist: light and capped, heroes only the mouse's slack
			local A = I.assist
			check(A.angle > A.playerAngle and A.angle <= 15, "robots: a light cone (15 degrees at most)")
			check(PadScheme.assistAngle(Config, true, true) == 6, "heroes: the mouse's 6 degrees, assist on")
			check(PadScheme.assistAngle(Config, true, false) == 6, "and off")
			check(
				PadScheme.assistAngle(Config, false, false) == A.offAngle,
				"assist off: robots the mouse's slack"
			)
			check(A.range <= 120, "a capped reach")
			check(PadScheme.friction(Config, nil, true) == 1, "no robot near: full speed")
			check(PadScheme.friction(Config, 0, true) == A.friction, "on the crosshair: the friction")
			check(PadScheme.friction(Config, 0, false) == 1, "assist off: no friction")
			check(A.friction >= 0.5, "the friction is light")
			local cc = src("src/client/Controllers/CombatClient.luau")
			check(
				string.find(cc, "consider(t.id, t.pos, true)", 1, true) ~= nil,
				"PvP targets are marked heroes"
			)
			check(string.find(cc, "ang < playerSlack", 1, true) ~= nil, "and held to the player slack")
			check(
				not string.find(
					src("src/client/Controllers/CombatClient.luau"),
					"for _, t in PvpClient.targets() do\n\t\t\tlocal to",
					1,
					true
				),
				"the friction looks only at robots"
			)
			-- the camera speed: Roblox's own at 100%, faster above, slower below, nothing in the dead zone
			local y0 = PadScheme.camTurn(Config, 1, 0, 1, 1, 1 / 60)
			check(y0 == 0, "100%: Roblox's own speed")
			local yf = PadScheme.camTurn(Config, 1, 0, 1.5, 1, 1 / 60)
			local ys = PadScheme.camTurn(Config, 1, 0, 0.5, 1, 1 / 60)
			check(yf < 0 and ys > 0, "faster and slower turn opposite ways on top of Roblox's")
			check(PadScheme.camTurn(Config, 0.1, 0, 2, 1, 1) == 0, "the dead zone")
			local yfr = PadScheme.camTurn(Config, 1, 0, 1, A.friction, 1 / 60)
			check(yfr > 0, "friction slows the turn")
			-- the settings: appended, inside Settings.Set's range, defaults on and 100%
			local keys = Config.Settings.keys
			local idx = {}
			for i, k in keys do
				idx[k.id] = i
			end
			check(idx.padAssist and idx.padSens and idx.padAssist > idx.newsSeen, "appended after newsSeen")
			check(#keys <= 64, "inside Settings.Set's range")
			local d = SettingsRules.defaults(Config)
			check(d.padAssist == 1 and d.padSens == 100, "aim assist on, camera 100%")
			local s = SettingsRules.defaults(Config)
			check(
				SettingsRules.set(Config, s, idx.padSens, 250) and s.padSens == 200,
				"camera speed capped at 200%"
			)
			local sc = src("src/client/Controllers/SettingsClient.luau")
			check(string.find(sc, "InputController.padAssist = v == 1", 1, true) ~= nil, "aim assist applied")
			check(
				string.find(sc, "InputController.padSens = v / 100", 1, true) ~= nil,
				"camera speed applied"
			)
			check(
				has("src/client/Controllers/CameraController.luau", "PadScheme.camTurn("),
				"the camera turns by it"
			)
			check(has("src/client/Ui/Kit.luau", "GuiService:IsTenFootInterface()"), "Kit knows a TV")
			check(has("src/client/Ui/Kit.luau", "PadScheme.tenFootFit("), "fitted panels grow on a TV")
			check(
				has("src/first/LoadingCard.luau", "IsTenFootInterface"),
				"the loading screen reads from the couch"
			)
		end
	)

	test(
		"Console: every screen sets up the pad's selection (a first button, B to close, no dead ends)",
		function()
			for _, row in SCREENS do
				local path, how = row[1], row[2]
				local s = src(path)
				if how == "opening" then
					-- Kit.opening(id, root, close, ...): its close is what B calls
					check(
						string.find(s, 'Kit%.opening%("[%w_]+", [%w_.]+, [%w_.]+') ~= nil
							or string.find(s, 'Kit%.opening%("[%w_]+", [%w_.]+, function%(') ~= nil,
						path .. ": registered with Kit.opening and a close"
					)
				else
					check(string.find(s, "Kit.padFocus(", 1, true) ~= nil, path .. ": Kit.padFocus")
					if not NO_BACK[path] then
						check(
							string.find(s, "Kit%.padFocus%([%w_.]+, [%w_.]+, [%w_]") ~= nil
								or string.find(s, "Kit%.padFocus%([%w_.]+, [%w_.]+, function%(") ~= nil,
							path .. ": B has a back"
						)
					end
				end
			end
			-- the choice card is a pick that must be answered (B keeps the selection there)
			check(has("src/client/Ui/StoryHud.luau", "Kit.padFocus(choiceCard, true)"), "the choice card")
			-- Kit: the group, the back, the tabs, the trap
			local kit = src("src/client/Ui/Kit.luau")
			for _, needle in
				{
					"g.SelectionGroup = true",
					"Enum.SelectionBehavior.Stop",
					"function Kit.back(): boolean",
					"function Kit.tab(dir: number): boolean",
					"function Kit.padTabs(",
					"function Kit.padChain(",
					"function Kit.padTrap()",
					"NextSelectionLeft",
				}
			do
				check(string.find(kit, needle, 1, true) ~= nil, "Kit: " .. needle)
			end
			local hud = src("src/client/Ui/Hud.luau")
			check(string.find(hud, "InputController.menuBack = Kit.back", 1, true) ~= nil, "the Hud wires B")
			check(string.find(hud, "InputController.menuTab = Kit.tab", 1, true) ~= nil, "and LB / RB")
			check(string.find(hud, "Kit.padTrap()", 1, true) ~= nil, "and the trap")
			local ic = src("src/client/Controllers/InputController.luau")
			check(string.find(ic, "GuiService.AutoSelectGuiEnabled = false", 1, true) ~= nil, "VIEW is ours")
			check(string.find(ic, "function InputController.padBegan(", 1, true) ~= nil, "the pad's layers")
			check(
				string.find(ic, "return true -- A, the D-pad and the sticks are the screen's", 1, true) ~= nil,
				"no casting from a menu"
			)
			for _, f in { "Journal", "LoadoutScreen", "GearScreen", "ShopHud" } do
				check(has("src/client/Ui/" .. f .. ".luau", "Kit.padTabs("), f .. ": LB / RB change its tabs")
			end
			check(
				has("src/first/LoadingScreen.client.luau", 'GuiService").SelectedObject = box'),
				"the loading screen's Studio error box takes A"
			)
		end
	)

	if not placePath then
		return
	end

	test(
		"Console: the HUD and screens at 1920 x 1080 ten-foot with a pad: no overlaps, readable, B closes",
		function()
			local roblox = require("@lune/roblox")
			local UiSim = require("./uisim")
			local Enum, Vector3 = roblox.Enum, roblox.Vector3
			local trees = UiSim.load(roblox.deserializePlace(fs.readFile(placePath)))
			local d = {
				name = "TV 1080p",
				w = 1920,
				h = 1080,
				top = 36,
				left = 0,
				right = 0,
				bottom = 0,
				gamepad = true,
				tenFoot = true,
			}
			local sim = UiSim.new(trees, d)
			local Input = sim:require("Client.Controllers.InputController")
			sim:run("InputController", Input.init)
			local Kit = sim:require("Client.Ui.Kit")
			check(Kit.tenFoot == true, "Kit sees a TV")
			local M = {}
			local NAMES = {
				"Hud",
				"Toasts",
				"Journal",
				"LoadoutScreen",
				"GearScreen",
				"MapScreen",
				"ShopHud",
				"SettingsMenu",
				"SquadHud",
				"ContractBoard",
				"TrialHud",
				"CarryCard",
			}
			for _, m in NAMES do
				M[m] = sim:require("Client.Ui." .. m)
				if m == "CarryCard" then
					sim:run(m, function()
						M[m].init(function() end)
					end)
				else
					sim:run(m, M[m].init)
				end
			end
			-- the pad is the device: hints on the buttons, panels select their first button
			Input.device = "gamepad"
			sim:run("pad", function()
				Input.DeviceChanged:Fire("gamepad")
			end)
			check(Kit.padUi == true, "the HUD set the pad UI")
			local T = I.tenFoot
			local base = { minText = T.minText, minTap = T.minButton, safe = true, textOverlap = true }
			local function report(tag: string, opts: { [string]: any })
				local o = table.clone(base)
				for k, v in opts do
					o[k] = v
				end
				for _, issue in sim:issues(o) do
					check(false, d.name .. " " .. tag .. ": " .. issue)
				end
			end
			sim:renderFrame(1 / 60)
			report("HUD", {})
			local uis = sim.service("UserInputService")
			local gs = sim.service("GuiService")
			local function pad(key: any, down: boolean)
				sim:run("pad " .. tostring(key), function()
					local ev = if down then uis.InputBegan else uis.InputEnded
					ev:Fire({
						KeyCode = key,
						UserInputType = Enum.UserInputType.Gamepad1,
						UserInputState = if down then Enum.UserInputState.Begin else Enum.UserInputState.End,
						Position = Vector3.zero,
					}, false)
				end)
			end
			-- each main screen: opens, has a first button inside it, lays out clean on the TV, B closes it
			local OPEN = {
				{
					"Journal",
					function()
						M.Journal.open("story")
					end,
					"Journal",
				},
				{ "LoadoutScreen", M.LoadoutScreen.open, "Loadout" },
				{ "GearScreen", M.GearScreen.open, "Gear" },
				{
					"ShopHud",
					function()
						M.ShopHud.open()
					end,
					"Shop",
				},
				{ "SettingsMenu", M.SettingsMenu.open, "Settings" },
				{ "SquadHud", M.SquadHud.open, "Squad" },
			}
			for _, row in OPEN do
				local name, open, screen = row[1], row[2], row[3]
				check(sim:run("open " .. name, open), name .. " opens")
				sim:renderFrame(1 / 60)
				local root = Kit.topScreen()
				check(root ~= nil, name .. ": the top screen")
				if root then
					local first = Kit.firstButton(root)
					check(first ~= nil, name .. ": a first button to select")
					gs.SelectedObject = first
					report(name, { only = { [screen] = true } })
					-- B in the screen: InputController hands it to Kit.back, which closes it
					pad(Enum.KeyCode.ButtonB, true)
					pad(Enum.KeyCode.ButtonB, false)
					check(Kit.topScreen() ~= root, name .. ": B closed it")
					check(not Input.isDown("Down"), name .. ": B did not crouch")
					gs.SelectedObject = nil
				end
			end
			-- the quick layer: VIEW + B opens the Journal, VIEW alone is Menu
			local menus = 0
			local conn = Input.Pressed:Connect(function(a: string)
				if a == "Menu" then
					menus += 1
				end
			end)
			pad(Enum.KeyCode.ButtonSelect, true)
			pad(Enum.KeyCode.ButtonB, true)
			pad(Enum.KeyCode.ButtonB, false)
			pad(Enum.KeyCode.ButtonSelect, false)
			check(M.Journal.isOpen(), "VIEW + B opens the Journal")
			check(menus == 0, "a chord is not a Menu tap")
			-- LB / RB change its tab while the pad is in it
			local root = Kit.topScreen()
			if root then
				gs.SelectedObject = Kit.firstButton(root)
				local before = gs.SelectedObject
				pad(Enum.KeyCode.ButtonR1, true)
				pad(Enum.KeyCode.ButtonR1, false)
				check(gs.SelectedObject ~= nil and gs.SelectedObject ~= before, "RB moved to the next tab")
				check(not Input.isDown("Skill2"), "RB in a screen casts nothing")
			end
			sim:run("journal close", M.Journal.close)
			gs.SelectedObject = nil
			pad(Enum.KeyCode.ButtonSelect, true)
			pad(Enum.KeyCode.ButtonSelect, false)
			check(menus == 1, "a VIEW tap is Menu")
			conn:Disconnect()
			gs.SelectedObject = nil
			-- the in-play cards on a TV: the carry ask and a trial's pad card and result
			sim:run("carry", function()
				M.CarryCard.show(string.rep("W", 20))
			end)
			report("carry card", { only = { CarryCard = true } })
			local carry = sim.playerGui:FindFirstChild("CarryCard").CarryCard
			check(string.find(carry.HangOn.Text, "(X)", 1, true) ~= nil, "HANG ON names X on a pad")
			carry.Visible = false
			sim:run("trial pad", function()
				M.TrialHud.showPad(1, 42000, true)
			end)
			report("trial pad card", { only = { Trials = true } })
			sim:run("trial result", function()
				M.TrialHud.result(
					1,
					{ ms = 41200, medal = 3, newBest = true, credits = 150, best = 41200, weekBest = 39800 }
				)
			end)
			report("trial result", { only = { Trials = true } })
			local trials = sim.playerGui:FindFirstChild("Trials")
			gs.SelectedObject = Kit.firstButton(trials.TrialResult)
			pad(Enum.KeyCode.ButtonB, true)
			pad(Enum.KeyCode.ButtonB, false)
			check(trials.TrialResult.Visible == false, "B closes the trial result")
			for _, e in sim.errors do
				check(false, d.name .. ": " .. tostring(e))
			end
		end
	)
end
