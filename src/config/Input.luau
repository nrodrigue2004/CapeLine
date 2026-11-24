--!strict
-- Input: the controller scheme for Xbox and PlayStation (console lane, Everything Left 890, 2026-11-23: nate asked
-- "Should we add console support too"). Pure data, tuned here; Shared.PadScheme reads it (hints, glyphs, the
-- conflict check, the 10-foot sizes, aim assist and the camera speed) and Controllers.InputController binds it.
-- Buttons are Roblox KeyCode names. One scheme for both pads: Roblox reports a PlayStation pad's Cross as ButtonA,
-- so only the glyphs differ (glyphs.ps).
--
-- Layers (a button has one action in each layer; `situational` lists the few that change with what is on screen):
-- * play: on foot, flying, swimming, in a fight. The same buttons the HUD hints show.
-- * holds: a tap and a hold on one button (the stick clicks): `holdTime` s tells them apart.
-- * quick: hold VIEW (Select) and press: the screens and the rarer actions (a tap of VIEW alone is Menu, the top
--   row for the D-pad). More actions than buttons, so this is the modifier layer.
-- * menu: while a screen has the pad's selection (GuiService.SelectedObject): A presses, B goes back (closes the
--   screen), LB / RB change its tab, the D-pad and left stick move; play buttons rest so nothing casts.

local Input = {
	-- every action the game listens for, with its name on the SETTINGS > CONTROLLER page; each must be reachable
	-- on a pad (tests/console_test: a play, hold, quick, via or situational binding)
	actions = {
		{ id = "Leap", name = "Leap, jump, glide" },
		{ id = "Fly", name = "Fly (mobility)" },
		{ id = "Boost", name = "Boost, sprint, roll" },
		{ id = "Down", name = "Down, crouch, slide, dive" },
		{ id = "Basic", name = "Attack, combo, charge, throw" },
		{ id = "Skill1", name = "Skill 1" },
		{ id = "Skill2", name = "Skill 2" },
		{ id = "Skill3", name = "Skill 3" },
		{ id = "Skill4", name = "Skill 4" },
		{ id = "Super", name = "Super" },
		{ id = "Awaken", name = "Awaken" },
		{ id = "Block", name = "Block" },
		{ id = "Swap", name = "Swap power and weapon" },
		{ id = "HoldPower", name = "Hold the power" },
		{ id = "HoldWeapon", name = "Hold the weapon" },
		{ id = "Gadget", name = "Gadget" },
		{ id = "Lock", name = "Lock on" },
		{ id = "LockCycle", name = "Next target" },
		{ id = "Sneak", name = "Sneak" },
		{ id = "Cloak", name = "Cloak (Rogue)" },
		{ id = "Catch", name = "Grab, catch, interact" },
		{ id = "Takedown", name = "Takedown" },
		{ id = "Menu", name = "Top row" },
		{ id = "Map", name = "Map" },
		{ id = "Journal", name = "Journal" },
		{ id = "Emote", name = "Emotes" },
		{ id = "Photo", name = "Photo mode" },
		{ id = "Loadout", name = "Powers" },
		{ id = "Gear", name = "Gear" },
		{ id = "Shop", name = "Shop" },
		{ id = "TaskForce", name = "Task Force board" },
		{ id = "Ping", name = "Ping wheel" },
		{ id = "Squad", name = "Squad" },
		{ id = "Settings", name = "Settings" },
	},
	pad = {
		-- the play layer (InputController's KEYS gamepad lines say the same; tests/console_test keeps them equal)
		play = {
			ButtonA = "Leap",
			ButtonY = "Fly",
			ButtonL2 = "Boost",
			ButtonB = "Down",
			ButtonR2 = "Basic",
			ButtonX = "Skill1",
			ButtonR1 = "Skill2",
			ButtonL1 = "Block",
			DPadLeft = "Skill3",
			DPadDown = "Skill4",
			DPadUp = "Super",
			DPadRight = "Awaken",
			ButtonSelect = "Menu", -- a tap; held it is the quick layer's modifier
		},
		-- a button that also fires a second action, which only listens in its moment (X: the opening's catch, the
		-- carry ask; a ProximityPrompt's X takes the press first)
		also = { ButtonX = "Catch" },
		-- a tap and a hold on one button (Config.Combat.lock.padHold, Config.Stealth.keys.padHold)
		holds = {
			ButtonL3 = { tap = "Swap", hold = "Sneak" },
			ButtonR3 = { tap = "Lock", hold = "Gadget" },
		},
		-- the right stick flicked sideways while locked moves the lock (Config.Combat.lock.hard.flick)
		flick = { Thumbstick2 = "LockCycle" },
		holdTime = 0.35,
		-- the quick layer: hold `mod` and press
		mod = "ButtonSelect",
		quick = {
			ButtonA = "Map",
			ButtonB = "Journal",
			ButtonX = "Emote",
			ButtonY = "Photo",
			ButtonL1 = "Loadout",
			ButtonR1 = "Gear",
			ButtonL2 = "Squad",
			ButtonR2 = "Settings",
			DPadUp = "Shop",
			DPadDown = "TaskForce",
			DPadLeft = "Ping",
			DPadRight = "Cloak",
		},
		-- actions reached through another: Swap flips between holding the power and the weapon
		via = { HoldPower = "Swap", HoldWeapon = "Swap" },
		-- the menu layer (GuiService selection; Roblox's own A press and D-pad moves, Kit.back and Kit.tab for B and LB / RB)
		menu = {
			ButtonA = "Press",
			ButtonB = "Back",
			ButtonL1 = "TabLeft",
			ButtonR1 = "TabRight",
			DPadUp = "Move",
			DPadDown = "Move",
			DPadLeft = "Move",
			DPadRight = "Move",
			ButtonSelect = "TopRow",
		},
		-- the same button meaning something else while its moment shows (documented, never two at once)
		situational = {
			{ context = "on the ground near a throwable", button = "ButtonB", action = "Grab" },
			{ context = "hands full", button = "ButtonR2", action = "Throw" },
			-- (polish pass 12) X casts nothing with the hands full, so it sets down anywhere (B only on the ground)
			{ context = "hands full", button = "ButtonX", action = "SetDown" },
			-- (polish pass 12) beside a Downed hero: X revives (B on PC, the REVIVE button on touch)
			{ context = "beside a Downed hero", button = "ButtonX", action = "Revive" },
			-- (a Rogue sneaking: L3 held cloaks when ready; the hint the stealth HUD shows)
			{
				context = "sneaking as a Rogue",
				button = "ButtonL3",
				action = "Cloak",
				hold = true,
				prefer = true,
			},
			{ context = "a takedown prompt", button = "ButtonX", action = "Takedown" },
			{
				context = "a world prompt (talk, terminals, rescues, trials)",
				button = "ButtonX",
				action = "Interact",
			},
			{ context = "the carry ask", button = "ButtonX", action = "Catch" },
			{ context = "surfing a car", button = "ButtonB", action = "HoldOn" },
			{ context = "surfing or carried", button = "ButtonA", action = "JumpOff" },
			{ context = "a cutscene", button = "ButtonB", action = "Skip" },
			{ context = "photo mode", button = "ButtonB", action = "ClosePhoto" },
			{ context = "photo mode", button = "ButtonR2", action = "ZoomIn" },
			{ context = "photo mode", button = "ButtonL2", action = "ZoomOut" },
			{ context = "the creator", button = "ButtonL1", action = "TurnLeft" },
			{ context = "the creator", button = "ButtonR1", action = "TurnRight" },
		} :: { { [string]: any } },
	},
	-- (polish pass 12) every action's touch route, so nothing is keyboard-only (nate 2026-11-21: "we need to keep mobile
	-- players in mind"; tests/polish_pass12_test checks each against the place's code): "cluster" a round HUD button
	-- (Shared.TouchLayout.SLOTS), "dock" a top-row or MENU drawer button (Kit.dock), "stealth" StealthHud's SNEAK, CLOAK
	-- and TAKEDOWN buttons, "hold:X" holding button X, "via:X" through action X, "prompt" a world prompt or card's button
	touch = {
		Leap = "cluster",
		Fly = "cluster",
		Boost = "cluster",
		Down = "cluster",
		Basic = "cluster",
		Skill1 = "cluster",
		Skill2 = "cluster",
		Skill3 = "cluster",
		Skill4 = "cluster",
		Super = "cluster",
		Awaken = "cluster",
		Block = "cluster",
		Swap = "cluster",
		Gadget = "cluster",
		Lock = "cluster",
		LockCycle = "hold:Lock",
		HoldPower = "via:Swap",
		HoldWeapon = "via:Swap",
		Catch = "prompt",
		Sneak = "stealth",
		Cloak = "stealth",
		Takedown = "stealth",
		Menu = "dock",
		Map = "dock",
		Journal = "dock",
		Emote = "dock",
		Photo = "dock",
		Loadout = "dock",
		Gear = "dock",
		Shop = "dock",
		TaskForce = "dock",
		Ping = "dock",
		Squad = "dock",
		Settings = "dock",
	},
	-- what each button shows as (HUD hints, QTE prompts, tutorials, the move cards); `ps` when the pad is a
	-- PlayStation one (InputController.platform, from UserInputService:GetStringForKeyCode / GetImageForKeyCode)
	glyphs = {
		xbox = {
			ButtonA = "A",
			ButtonB = "B",
			ButtonX = "X",
			ButtonY = "Y",
			ButtonL1 = "LB",
			ButtonR1 = "RB",
			ButtonL2 = "LT",
			ButtonR2 = "RT",
			ButtonL3 = "LS",
			ButtonR3 = "RS",
			ButtonSelect = "VIEW",
			ButtonStart = "MENU",
			DPadUp = "▲",
			DPadDown = "▼",
			DPadLeft = "◀",
			DPadRight = "▶",
			Thumbstick1 = "L-STICK",
			Thumbstick2 = "R-STICK",
		},
		ps = {
			ButtonA = "✕",
			ButtonB = "○",
			ButtonX = "□",
			ButtonY = "△",
			ButtonL1 = "L1",
			ButtonR1 = "R1",
			ButtonL2 = "L2",
			ButtonR2 = "R2",
			ButtonL3 = "L3",
			ButtonR3 = "R3",
			ButtonSelect = "CREATE",
			ButtonStart = "OPTIONS",
			DPadUp = "▲",
			DPadDown = "▼",
			DPadLeft = "◀",
			DPadRight = "▶",
			Thumbstick1 = "L-STICK",
			Thumbstick2 = "R-STICK",
		},
		hold = " hold", -- a hold's hint ("RS hold")
		join = "+", -- a quick layer hint ("VIEW+A")
	},
	-- couch-readable UI (GuiService:IsTenFootInterface()): text limits grow by `text`, fitted panels draw at up to
	-- `panel` (never past the screen), the HUD's buttons by `hud`, `safe` of the short side stays clear at the edges (TV overscan), and the
	-- HUD's hint and caption lines are `line` px tall; the headless check wants no text under `minText` px (the phone
	-- floor, 10, times the TV's text scale) and no button under `minButton` px at 1920 x 1080
	tenFoot = { text = 1.3, panel = 1.3, hud = 1.3, line = 20, safe = 0.04, minText = 13, minButton = 40 },
	-- controller aim assist on combat targeting (light and capped): a cast picks the robot nearest the crosshair
	-- inside `angle` degrees and `range` studs; heroes (PvP) only inside `playerAngle`, the same as a mouse's slack,
	-- so a pad gets no edge on players. Off (Settings "padAssist"): robots inside `offAngle` too. The camera slows
	-- to `friction` of its speed while a robot is within `frictionAngle` of the crosshair (never for heroes).
	assist = {
		angle = 14,
		range = 90,
		playerAngle = 6,
		offAngle = 6,
		friction = 0.6,
		frictionAngle = 4,
		frictionRange = 120,
	},
	-- the right stick's camera speed on top of Roblox's own (Settings "padSens", 50 to 200%): the extra turn is
	-- (speed x friction - 1) x these radians a second at full push; under `dead` the stick does nothing
	camera = { yaw = 4.2, pitch = 2.6, dead = 0.15, maxPitch = 80 },
	-- (polish pass 12) the player counts as turning the camera for `recent` s after a finger drags the open screen, a
	-- held skill's aim drag moves, the right stick moves past `camera.dead` or the right mouse button drags
	-- (InputController.looking): the soft lock's camera ease waits for it (Config.Combat.lock.soft.camIdle after)
	look = { recent = 0.15 },
}

return Input
