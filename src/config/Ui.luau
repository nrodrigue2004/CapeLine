-- UI kit numbers (spec: Screens and UI). Phone first: 48 px tap targets, 16 px safe area, nothing important
-- in the bottom 80 px right (the flight pad).
return {
	touchTarget = 56, -- at least 48 px
	-- (polish pass 12) the crosshair's height on touch and gamepad as a share of the HUD's safe area (Hud draws it there,
	-- InputController.aimRay casts through it: Shared.TouchLayout.aimPoint)
	aimY = 0.45,
	-- Photo Mode's backdrop overlays (art/ui/photo_backdrops.py, list-combat 2026-11-20, Everything Left 354): a
	-- see-through picture over the whole screen per LOOK (0: the drawn frame or lines alone)
	-- the juice table's screen pictures (art/ui/juice_ui.py, Fx.JuiceFx; list-combat 2026-11-20): the stamp's worn
	-- double frame (white, tinted). The gold rosette and the confetti sheet are out (tone pass, nate 2026-12-24)
	-- the aim preview's drawn ground pictures (art/ui/aim_ui.py, Fx.AimPreview; 0 = the neon parts): the ring's
	-- Decal and the strips' chevron Texture, a chevron every `tile` studs scrolling `scroll` studs a second, cone
	-- rays `rayWidth` wide, the pictures `clearer` more solid than the neon parts were, `turn` flips the strips
	aimArt = {
		ring = 71184909685713,
		chevron = 76061579395131,
		tile = 3,
		scroll = 6,
		rayWidth = 1.1,
		clearer = 0.4,
		turn = false,
	},
	-- the gear STYLES tab's picture per style (art/ui/style_tiles.py, Ui.GearScreen; Everything Left 362): one sheet of
	-- 128 px cells, Config.StyleTiles names each look key's cell (0 = text-only buttons)
	styleTiles = 88920125636846,
	juiceArt = { stamp = 130467031750054 },
	photoBackdrops = {
		COMIC = 135372080682696,
		SPEED = 100206540963520,
		SUNSET = 138457076859038,
		NOIR = 71003852103076,
		NEON = 134182754669308,
	},
	safe = 16,
	-- a press that starts and ends on a kit button counts as a tap even if the engine sends no Activated
	-- (nate's playtest 2026-11-19, "buttons are extremely unreliable"): it may move this many pixels, and
	-- counts this many seconds after the release when no Activated came (Kit.tapGuard)
	-- the loading screen preloads the art the first minutes show (Everything Left 420), so it does not pop in: these
	-- ReplicatedStorage.Art sets (meshes and their texture maps) and the comic icon sheets (Config.Icons). It waits
	-- at most `grace` seconds past the hero being ready for them (the 12 s cap stays), then lets the rest stream.
	preload = {
		sets = { "Hero", "Bodies", "Trooper", "Robots", "Street", "Prologue", "Powers", "Capes", "Life" },
		icons = true,
		grace = 3,
		-- (2026-12-16, nate: "let the game load more with loading screen ... it cut to game and like nothing was
		-- loaded and was super slow") the card stays up, with a percentage, until the server has built the whole
		-- world and the side quest givers (up to `worldWait` s), the city round you has streamed in, and the art
		-- above has preloaded (up to `artWait` s)
		worldWait = 90,
		artWait = 20,
	},
	tap = { slop = 14, wait = 0.12 },
	-- gaps129 (nate: "customize the cursor on capeline. dont use default"): the comic arrow (art/ui/cursor.py) as the
	-- mouse icon everywhere the mouse shows, its hover look over anything you can press and its press look while the
	-- button is down (Controllers.CursorClient). Image ids from nate's upload (0: Roblox's own until then).
	cursor = { normal = 0, hover = 0, press = 0, every = 0.05 },
	-- gaps129 (nate on the Talk prompt: "the bland popup"): every "press to" prompt as a comic card (Ui.PromptCard):
	-- its size in pixels, how far over its part it floats, its tilt, the screen's draw order, and the role's symbol
	-- (a Config.Icons "marker" key) by a word in what it does, when the server named none (PromptIcon)
	promptCard = {
		w = 340, -- room for a full name ("DEX, ENGINE 9") at its full size
		h = 78,
		phone = 0.72, -- the card's size on a phone (a compact screen)
		lift = 0.5,
		tilt = 0,
		order = 6,
		defaultIcon = "here",
		icons = {
			{ "talk", "giver" },
			{ "rescue", "help" },
			{ "respawn", "safehouse" },
			{ "bank", "safehouse" },
			{ "loadout", "safehouse" },
			{ "weapon", "safehouse" },
			{ "contract", "quest" },
			{ "board", "quest" },
			{ "enter", "hqHero" },
		},
	},
	-- (Lane C) seconds a panel waits for its server's answer before it shows the error state and a retry
	picCaption = 32, -- (Lane C) a creator picture tile's name line under the picture: up to three lines (was 22)
	answerWait = 6,
	noAnswer = "No answer from the server yet. Close this and open it again.",
	displaySize = 1.14, -- (tone pass) the display face's text limits times this (Kit.label, Kit.button)
	corner = 2, -- (tone pass) near-square plates; round buttons stay round (the comic look, 2026-11-18, had 4)
	-- the comic ink (nate picked the bold comic mockup, 2026-11-18): Kit gives every drawn panel and button a
	-- thick ink outline and a hard ink drop shadow down-right; paper panels get faint halftone dots
	ink = {
		stroke = 2, -- outline (UIStroke, outside the box; 3 until the tone pass)
		thin = 1, -- the outline on a part under minShadow tall (a bar, a chip)
		shadow = 3, -- drop shadow offset, down and right
		minShadow = 22, -- parts shorter than this get no shadow (bars, chips)
		maxRound = 12, -- a corner rounder than this (a circle, a pill) gets its shadow from its owner instead
		showBelow = 0.6, -- the ink shows on a fill at most this transparent, and fades with it
		-- a Folder's GuiObjects lay out inside the owner's UIPadding, so the shadow undoes it (Studio check:
		-- if a padded button's shadow sits inside it, set false)
		padsFolder = true,
		tilt = 0, -- degrees the top row's tabs and the toasts lean (1.5 until the tone pass: they sit level)
		burst = false, -- the red starburst behind SUPER (off since the tone pass)
		-- halftone dots over paper panels (art/ui/halftone.py, uploaded 2026-11-18; "" draws none)
		halftone = {
			image = "rbxassetid://89303571654854",
			tile = 14,
			transparency = 0.95,
			darkTransparency = 0.97,
		},
	},
	textScale = { min = 1.0, max = 1.6 },
	-- overhaul plan step 8, the phone pass (Shared.TouchLayout): the HUD sizes itself to the screen
	-- the declutter pass (nate's playtest 2026-11-19: "wayyy too much on screen, especially the bar at the top
	-- with buttons"): the top row keeps the four screens players open most (and LEAVE while visiting); every
	-- other screen button (JOURNAL, SQUAD, EMOTE, PING, PASS, DAILY, BOARDS, SETTINGS ...) sits in the MENU
	-- drawer, a grid under the MENU button. A button with the DockPin attribute joins the row while it is set
	-- (PVP while flagged); a drawer button whose label ends in "!" (DAILY !) makes it "MENU !" in gold.
	dock = {
		row = { VisitLeave = true, Loadout = true, Gear = true, Map = true, Shop = true },
		rowCompact = { VisitLeave = true, Map = true, Shop = true }, -- gaps149: a phone's top row
		menu = "MENU",
		columns = 2, -- the drawer's grid
		text = 22, -- every tab's largest lettering (row and drawer alike)
		-- mouse and keyboard: the movement keys show as one key line under the action buttons instead of
		-- round buttons (touch and gamepad keep the buttons; the opening's verb buttons still show)
		keyLine = { "Leap", "Fly", "Boost", "Down" },
	},
	-- WHAT'S NEW (Everything Left 688, 2026-11-22): the update notes, opened from the MENU drawer (Ui.WhatsNewHud) and
	-- offered once on the WELCOME BACK card while the player has not opened this update (settings key newsSeen <
	-- update). Fixed text, DRAFT wording until nate reads it. Each release: raise `update` by 1 and rewrite the
	-- sections (Launch Checklist), newest first; at most 4 sections of at most 3 short lines.
	whatsNew = {
		update = 1,
		headline = "Anime looks, a big orchestra and smoother screens",
		sections = {
			{
				title = "NEW LOOKS",
				lines = {
					"16 anime pieces in the creator: masks, a shadow hood, headbands, a kasa, back swords, a scroll, wraps, a scarf and a collar.",
					"4 more beards and moustaches from the Roblox catalog.",
					"Every piece is earned by playing. Nothing sold changes your stats.",
				},
			},
			{
				title = "POWERS",
				lines = {
					"27 power paths across 5 archetypes, and every move has its own look.",
					"Supers open with a cinematic flash of their own.",
				},
			},
			{
				title = "MUSIC",
				lines = {
					"A big heroic orchestra plays the city, the fights, the chases and the missions.",
				},
			},
			{
				title = "FIXES",
				lines = {
					"Faces sit right on every head.",
					"The DAILY card and tracker keep out of the way of the action and your missions.",
				},
			},
		},
	},
	-- HOW TO PLAY (Everything Left 86): a page per deeper system, opened from the MENU drawer (Ui.HelpHud). Fixed
	-- text, DRAFT wording until nate reads it; each line true to today's controls and rules.
	help = {
		{
			title = "MOVE",
			lines = {
				"Space: Leap (hold it falling to glide). F: Fly or Swing. Left Shift: Boost. Left Ctrl: Down.",
				"Keep moving out of a fight and you get faster and faster. A fight slows you back down.",
				"Gamepad: A Leap, Y Fly or Swing, LT Boost, B Down.",
				"Touch a beacon to find it, then fly across the city from the MAP.",
			},
			-- (Lane B polish 2026-11-23, mobile first) a phone's own words for the lines above, by line number
			touch = {
				[1] = "MOVE: tap to leap, hold to go fast (fly, run, bound or swing). Swinging: let go as the line turns gold.",
				[3] = "Move with the stick on the left; drag the right side of the screen to look.",
			},
		},
		{
			title = "FIGHT",
			lines = {
				"Click: basic attack. Z X C V: skills. Hold a skill to aim it, let go to cast.",
				"1 holds your power, 2 your weapon. G: your Super.",
				"Fill the Awakening meter in a fight, then press Y to let it loose.",
				"Middle mouse locks on to a target; Tab moves the lock to the next one.",
			},
			touch = {
				[1] = "The big button: basic attack. The 4 buttons round it: skills. Hold one to aim, let go to cast.",
				[2] = "WEAPON swaps between your power and your weapon. SUPER: your Super.",
				[3] = "Fill the Awakening meter in a fight, then tap AWAKEN to let it loose.",
				[4] = "LOCK locks on to a target; tap it again to move the lock to the next one.",
			},
		},
		{
			title = "BLOCK",
			lines = {
				"Hold Q (LB on a gamepad) to block. You move at half speed and cannot cast.",
				"Block just as a hit lands for a PERFECT block.",
				"Heavy hits, full charges and grabs are breakers: they shatter a block.",
				"A light hit, a stun or a knock interrupts a heavy wind-up or a charge.",
			},
			touch = { [1] = "Hold BLOCK to block. You move at half speed and cannot cast." },
		},
		{
			title = "BRAWL", -- (2026-12-25, Config.Brawl: no new buttons, so the moves are told here)
			lines = {
				"Stagger a robot: tap B to grab it, hold B to tear its arm off.",
				"Weapon out: hold block and attack to throw it. The same again calls it back.",
				"A prompt over a robot is a big move (B, X on a gamepad): finish it, follow it, spike it.",
				"Two big blows that meet lock you both: mash or hold attack to win.",
			},
			touch = {
				[1] = "Stagger a robot, then tap GRAB, or tap RIP ITS ARM OFF.",
				[2] = "Weapon out: hold BLOCK, press ATTACK to throw it. The same again calls it back.",
				[3] = "A prompt over a robot is a big move: tap it to finish, follow or spike it.",
			},
		},
		{
			title = "POWERS",
			lines = {
				"POWERS (L): pick your skills and spend skill points on their ranks.",
				"Rank 3 unlocks a mod pick; the top rank unlocks a capstone.",
				"From level 15 you can borrow up to 5 skills from other paths of your archetype.",
				"Respec for free at your HQ or a safehouse (once every 10 minutes).",
			},
		},
		{
			title = "GEAR",
			lines = {
				"GEAR (I): gear drops from fights, bosses and rewards. It is never sold.",
				"Upgrade a piece up to +10 with Lumen Dust; salvage what you do not need for Dust.",
				"Styles change how gear looks, never its stats.",
				"Bank your Credits at a safehouse so a PvP defeat cannot take them.",
			},
		},
		{
			title = "HERO PASS",
			lines = {
				"PASS: a season of 40 tiers. Everything you do earns Pass XP.",
				"The free track has a reward on every tier.",
				"Every reward is shown before you buy, and nothing on it changes stats.",
				"A world boss wakes every 20 to 30 minutes: everyone who helps is rewarded.",
			},
		},
	},
	-- the drawn CAPELINE logo (art/ui/logo.py; DRAFT until nate OKs it), the main menu's title; LoadingCard.LOGO
	-- holds the same id (ReplicatedFirst cannot wait for Config). 0 keeps the typed title.
	-- (tone pass, nate 2026-12-24) 0: the title is set in the display face, bone and brass; the drawn draft logo (bright
	-- gold comic letters with a red cape, 138065040749947, never OKed) is out
	logo = 0,
	phone = {
		compactBelow = 500, -- a screen whose short side is under this many pixels is a phone (compact HUD)
		row = 46, -- the top row of screen buttons (POWERS, GEAR, MAP...), its height
		rowCompact = 40, -- the same on a phone
		gap = 8,
		glyph = 0.23, -- a top-row label's width per character, as a share of the row height
		padX = 18, -- and its side padding
		clusterWidth = 0.6, -- the action cluster keeps out of the move stick's 40% of the width
		desktopScale = 0.85, -- mouse and gamepad draw the cluster a little smaller (they show key hints)
		minScale = 0.6,
		maxScale = 1.4,
		minPrimary = 44, -- Basic, the skills, Super, Leap, Fly and Boost never draw smaller than this on a phone
		minTap = 40, -- any other button
		minText = 10, -- the smallest text on a phone (pixels, at 100% text size)
		radarCompact = 88, -- the radar on a phone (132 elsewhere)
		-- gaps149 (nate, live: "mobile is unplayable on capeline theres so much on my screen"): on a phone the
		-- action cluster draws at this share of its size (every primary button stays over minPrimary), the
		-- tracker shows one row, and the top row keeps only the screens in dock.rowCompact (the rest go in MENU)
		clusterPhone = 0.82,
		clusterPhoneFloor = 0.8, -- every button over 44 px (the smallest slots are 55 px)
		trackerRowsCompact = 1,
		toastW = 280, -- gaps149: a phone's toast line, not a full-width banner
		-- gaps150 (nate: "the after is still way too much, too many buttons"; picked 4 buttons, keep BLOCK): a
		-- phone's cluster is ATTACK, MOVE, POWER and BLOCK (Hud's phone controls), plus DOWN and LOCK only while
		-- they do something. Spots are design pixels from
		-- the Basic's centre (TouchLayout.SLOTS scale); the wheel's ring runs arcFrom to arcTo degrees (0 right,
		-- 90 down) at `ring` out, its buttons ringButton across
		-- gaps151 (nate: "the stuff on the left side of the screen are too much"; picked the bare screen): with the
		-- 4 buttons on, a phone's corner is a thin health bar with the level (barH tall, w wide), one goal chip
		-- (chipH) and the buffs; the radar, day and boss lines, credits and squad list are off, and the top row is
		-- MENU (plus the row ids below while they apply)
		bare = { on = true, w = 190, barH = 34, chipH = 28, rowW = 220, row = { VisitLeave = true } },
		merge = {
			on = true,
			basic = 100,
			move = { x = -128, y = 6, d = 76 },
			power = { x = -92, y = -104, d = 76 },
			block = { x = 4, y = -128, d = 56 },
			lock = { x = -214, y = -84, d = 58 },
			swap = { x = -196, y = -150, d = 58 }, -- gaps152: WEAPON, its own button while a weapon is carried
			down = { x = -218, y = 6, d = 56 }, -- a down move pops up left of MOVE (POUND, FLIP, DIVE, flight's DOWN)
			ring = 104,
			ringButton = 54,
			arcFrom = 150,
			arcTo = 345,
			tip = "2x TAP: FLY", -- gaps152: over MOVE until you fly with a double-tap
			tips = {
				swing = "HOLD: SWING",
				leap = "HOLD: BOUND",
				acrobat = "HOLD: FREE RUN",
				speed = "HOLD: SPRINT",
			}, -- (2026-12-25)
			tipW = 84,
			tapHold = 0.06, -- seconds a wheel cast or a MOVE tap holds its action down
			holdAfter = 0.22, -- seconds MOVE is held before it sprints
			flick = { px = 46, time = 0.12, gap = 0.4 }, -- (2026-12-25) the MOVE thumb flicked this far this fast pulls a swing's line
			doubleTap = 0.32, -- a second MOVE tap this soon after a leap turns flight on or off
		},
		statusCompactW = 210, -- the status card's width on a phone (250 elsewhere)
		giveUpHold = 0.5, -- (Lane C) seconds a touch holds GIVE UP while Downed (it lies over the cluster on a phone)
		statusMinW = 150, -- (Lane C) it narrows to this to keep clear of the cluster on a 640 px phone
		trackerNarrow = 220, -- (Lane C) a tracker narrower than this drops the rows' EVENT: / CONTRACT: words
		helpMinH = 270, -- (Lane C) HOW TO PLAY's card shortens to this on a short screen (its tabs and page scroll)
		comicCaption = { 0.94, 0.3 }, -- (Lane C) a comic panel's caption box on a phone, as panel scales (PC 0.7 x 0.2)
		tabLeadText = 15, -- (Lane C) a journal tab whose name (estimated) would be smaller than this beside its icon drops the icon (about 12 px drawn)
		lockLineH = 34, -- (Lane C) a locked picture tile's how-to-earn line: up to three lines at a readable size (was 18, one line)
		trackerRow = 52, -- an incident tracker row with its gap
		-- (Lane C) on a phone the toasts sit in the widest span clear of the action buttons at their height
		-- (TouchLayout.freeBand) when it is at least this wide; else centred as before
		toastMinW = 200,
		combo = { minStrip = 90, column = 0.8, backing = 0.35 }, -- (Lane C) the combo count on a phone: the strip beside the status card when it is minStrip px wide, else the tracker column at most `column` scale on a `backing` dark box
		stealthMinH = 36, -- (Lane C) its least height when the boss bar is up on a short phone
		stealthH = 60, -- (Lane C) the stealth eye meter's height at the top of a phone's tracker column (drawn 74, scaled)
		panelMargin = 8, -- a fitted panel keeps this far from the screen's edge
		minPanelScale = 0.8, -- a fitted panel never shrinks more than this (it scrolls instead)
		drawerW = 150, -- a MENU drawer column's width
		-- hold a skill button and drag to aim (the camera turns with the finger)
		aimDrag = { yaw = 0.011, pitch = 0.008, maxPitch = 70 }, -- radians per pixel; degrees
		-- the missions lane's phone pass (2026-11-23, Shared.TouchLayout.cornerCard): on touch, the small cards that
		-- come up while playing (the carry ask, a trial's pad card and its run bar) sit over the display-only corner
		-- (radar and status card), under Roblox's top bar, beside the top row and above the move stick, never over
		-- the action buttons or the stick. Height between minH and maxH (the room above the stick), `pad` inside;
		-- `side` is a side-by-side button's width (a card under `stackBelow` tall puts its buttons beside the words)
		card = { minH = 60, maxH = 132, pad = 5, side = 70, stackBelow = 120 },
		-- Roblox's top bar at its tallest (GUI px): the left-handed stick (InputController's own) reads the whole
		-- screen, so the corner card keeps above that zone as the whole screen sees it
		topBar = 58,
		-- the world prompts over a thing or a hero (GRAB, CARRY, LET GO: BillboardGuis): their pixel size on touch
		-- (at least Config.Ui.touchTarget tall) and with a mouse or pad
		prompt = { w = 200, h = 56, desktopW = 190, desktopH = 40, heldH = 64 },
	},
	-- first-30 (2026-11-20): teaching the mobility moves (Ui.MoveTutor): a NEW MOVE card when a move is picked, its
	-- name stamped the first `named` uses a session, and once a session `remind` s in, a move not used yet gets
	-- the card again (TRY THIS MOVE). How to do each move is the move's own `how` (Config.Move.moves).
	-- (Lane B polish 2026-11-23) catalog hair and beard tiles in the creator show Roblox's own item thumbnail
	-- (rbxthumb://type=Asset) at this many px, instead of a text tile of the item's long catalog name; nil: text
	catalogThumbs = 150,
	moveTutor = {
		named = 1, -- EL 906: once a session (was 2: every move stamped twice a session)
		remind = 240,
		tagNew = "NEW MOVE",
		tagTry = "TRY THIS MOVE",
		-- (the mobility rework, 2026-12-25) `travel` s in, a player whose travel speed never got past `travelK` gets one
		-- card a session saying how their pick goes fast (Config.Move.mobility.<pick>.travel.how / phone)
		travel = 60,
		travelK = 0.5,
		tagTravel = "GO FASTER",
		howPrefix = "HOW: ",
	},
	-- first-30 (2026-11-20): the next story mission on the HUD (StoryHud), so nobody has to find the Journal in the
	-- MENU drawer after the prologue: its name and blurb with START when it is open (StoryClient.enter, the
	-- Journal's own START), or the level it needs. Shown out in the city with no side quest tracked, no card up
	-- and nothing busy (Ui.Popups' rule); its X folds it until the next mission.
	-- EL 896 (nate 2026-11-23: "THE mission box should be higher on the screen"): the mission box's top when the
	-- button row leaves the top centre free (px under the safe edge), else `under` px below the row; gap: how
	-- far a row button must stay from the box's sides
	missionTop = { free = 6, under = 8, gap = 12 },
	-- the world boss bar (WorldHud, Lane B polish 2026-11-23): in the free span between the radar and the button
	-- row (minW..maxW px, `gap` from each), else under the row
	bossBar = { top = 6, h = 68, minW = 260, maxW = 560, gap = 10, hCompact = 68, wordsW = 420 }, -- hCompact: a phone's bar; under wordsW px wide the bar uses the short words (Lane C)
	nextMission = {
		y = 64, -- the mission tracker's slot (never both: it shows only out of a mission)
		pill = { x = 330, y = 56, w = 240, h = 40 }, -- a phone's pill: right of the status panel, under the top row
		title = "NEXT: MISSION %d: %s",
		pillTitle = "MISSION %d: %s", -- the phone's pill (narrower)
		pillLevel = "MISSION %d AT LEVEL %d", -- the phone's pill for a mission above the hero's level
		start = "START",
		-- (Lane B, after polish pass 29) names what to do while you wait: side quests and the Task Force board
		level = "Reach level %d to start. Try a side quest or the Task Force board!",
	},
	-- the Ceremony prologue's screen (onboarding check 2026-11-18; StoryClient and StoryHud read these)
	prologue = {
		-- the verb button(s) each beat shows and pulses (Hud.setFocus); the camera beats show none
		verbs = {
			ceremony = {},
			scan = {},
			-- prologue-cine (2026-11-20): every beat to the subway fight is a cinematic with its own prompts (Ui.QteHud:
			-- the prompt is the button on a phone), so none shows the HUD's buttons
			run = {},
			spark = {},
			-- the rooftop chase is a cinematic with its own prompts (Ui.QteHud: the prompt is the button on a phone)
			leap = {},
			chase = {},
			suit = {},
			descend = {},
			tunnel = {},
			fight = { "Basic", "Skill1", "Skill2", "Leap" },
			swarm = { "Basic", "Skill1", "Skill2", "Leap" },
			rescue = {},
			title = {},
		},
		-- one fixed word under the gold marker on a beat that has a place to reach, so the goal reads at once
		-- (the lines can come later or not at all for a quick player); the camera beats have no marker
		-- (prologue-cine, nate 2026-11-20: "dont have the player run to the gold marker": no beat before the
		-- subway fight has a marker now; the fight's foe is in plain sight)
		goals = {},
		-- kid-proof (nate's playtest 2026-11-18): one short instruction on screen for every beat the hero plays,
		-- big and always there until the beat is done; {Action} is that action's key or button on this device
		hints = {
			-- (the prompt beats show their prompt, not this line: the hint hides while a cinematic plays)
			run = "Press the button when it flashes!",
			spark = {
				hero = "The kid is in danger! Press the button to save them!",
				villain = "That guy shoved you! Press the button to fight back!",
			},
			leap = "Press the button when it flashes!",
			chase = "Skylance is coming! Press each button as it flashes!",
			suit = "Hold the button to suit up!",
			descend = "Press the button to drop to the subway!",
			tunnel = "The tunnel is falling down! Press each button as it flashes!",
			fight = "Fight Skylance! Press {Basic} to attack!",
			swarm = "Keep fighting! Help is coming!",
		},
		-- a player-paced beat that ends before its lines are heard hands at most `carry` of them to the next
		-- player-paced beat (a line is heard once it showed `heard` of its reading time); none into a camera beat
		carry = 2,
		heard = 0.7,
	},
	-- the cards the server pops by itself (daily claim, mentor picker, TOP 10): Ui.PopupGate holds each until the
	-- player is free (no loading screen, menu, creator, prologue, cutscene or other such card)
	-- pt-ui (2026-11-19, nate's playtest: "too many popups on the screen at once"): every transient popup waits in one
	-- line (Shared.PopupQueue, Ui.Popups): at most maxCards big cards and maxToasts toasts at once (phoneToasts on a
	-- phone), by pri; non-urgent cards wait while fighting (a hit given or taken in the last `calm` s) for at most
	-- combatHold s; offers wait offerCalm s of calm; toasts up are cut to `hurry` s while others wait; folded
	-- ones show "+N more" for moreLife s. settle: seconds of calm after a menu or scene before a card shows;
	-- giveUp: the longest Ui.PopupGate's join cards wait for that.
	-- the big centred banner words (CombatFx.banner: Awakened, combos, boss calls). hero-hall (nate 2026-11-21:
	-- "the big words on the screen in the yellow font are too big"): screen shares it grows from and to, and the
	-- largest its letters may get in px (it was 0.5 x 0.1 to 0.7 x 0.14 with no cap)
	banner = { from = { 0.3, 0.055 }, to = { 0.42, 0.075 }, maxText = 44 },
	popups = {
		settle = 1.2,
		giveUp = 600,
		tick = 0.1,
		maxCards = 1,
		maxToasts = 1, -- EL 895 (nate 2026-11-23: "popups overlap each other all the time"): one at a time (was 2)
		phoneToasts = 1,
		overCard = 0, -- EL 895: toasts over a big card on a PC or tablet (a phone always 0): none, they wait
		between = 0.5, -- EL 895: seconds of clear screen after a card before the next card or toast
		toastFloor = 0.55, -- EL 899: the lowest a toast may start, as a share of the screen's height (else it waits)
		calm = 4,
		offerCalm = 8,
		-- EL 906 (nate 2026-11-23: "there is just so many. We dont need this many. the player has eyes"): fewer
		-- popups, not just queued ones. quiet: toasts never shown because the screen already says it (the trackers
		-- count the step, the button shows PvP off, the stamp says the incident is cleared, the map shows the
		-- slot); their juice and sounds still play. lines: one line a moment (a level up was 4 toasts, a new week
		-- 3); the rest is on the screen it points to. paidOn: reward toasts left out because a card or a pop on
		-- the spot shows that pay. passXp: the HERO PASS +XP card after a mission (a tier up still pops).
		cut = {
			quiet = {
				sqStep = true,
				episodeStep = true,
				missionSkipped = true,
				sqSkipped = true,
				respawnPick = true,
				slotSwitched = true,
				lookWorn = true,
				pvpOff = true,
				photo = true,
				photoRecon = true,
				incident = true,
				sqTest = true,
			},
			lines = 1,
			paidOn = { mission = true, rescue = true },
			passXp = false,
			mastery = "unlocks", -- weapon mastery: only the level that opens something new says so
		},
		combatHold = 30,
		hurry = 2.2,
		moreLife = 3,
		pri = {
			story = 90,
			alert = 80,
			result = 70,
			social = 60,
			news = 50,
			join = 40,
			juice = 35,
			info = 30,
			offer = 20,
			minor = 10,
		},
		-- every big card that pops by itself: its priority and rules. life: the longest it stays up (nil: it waits
		-- for a tap and has a close button: tests "pt-ui" open and close each one); stale: dropped (counted in "+N
		-- more") when it could not show within that many seconds; fightOk: a timed ask that may show in a fight
		-- fix-hud (nate's playtest of gaps7, 2026-11-19): every popup can be sent away (Ui.Dismiss): an X (cardX px
		-- on a card, toastX on a tracker; a toast is all tap, too small for an X) and a tap anywhere on it (noTap: not on cards that scroll or hold a list or pages,
		-- their X only); `keys` clear every popup on screen and the line.
		-- Settings "Popups" (modes, the key's option order): All; Important only (a card marked important = "card"
		-- still shows as itself: the invites that need an answer; important = "toast": a result card shows as one
		-- small toast line with its pay; toasts marked important by Ui.Toasts: rewards, drops, level ups, alerts);
		-- Off (only the answer to your own tap). Nothing else shows, and the server still pays as before.
		dismiss = { cardX = 30, toastX = 22, keys = { "Backspace" } }, -- the X's face; its tap area is phone.minTap
		modes = { all = 0, important = 1, off = 2 },
		cards = {
			bossResult = { pri = "result", life = 8, important = "toast" }, -- WorldHud (closes itself after 5 s or a tap)
			missionResult = { pri = "result", life = 8, important = "toast" }, -- StoryHud: missions and side quest chains (5.5 s)
			-- choices pass (2026-11-23): StoryHud's consequence card right after a story pick (the answer to a tap: urgent)
			choiceResult = { pri = "story", life = 8, urgent = true, fightOk = true, important = "card" },
			pvpResult = { pri = "result", life = 7, fightOk = true, important = "toast" }, -- PvpHud (5 s)
			stamp = { pri = "juice", life = 2.4, stale = 3, fightOk = true }, -- JuiceFx stamps: medals, NEW, steps
			levelBadge = { pri = "juice", life = 3, stale = 6, fightOk = true }, -- JuiceFx: the spinning level badge
			nameCard = { pri = "news", life = 4, stale = 4, fightOk = true }, -- CinemaHud: boss, place, event cards
			squadInvite = { pri = "social", life = 31, fightOk = true, important = "card" }, -- SquadHud: JOIN / NO, Config.Squad.inviteLife
			-- EL 879 (2026-11-23): a flying squadmate asks to carry you (RideClient: HANG ON / NO, Config.Move.feel.carry.askLife)
			carryAsk = { pri = "social", life = 11, fightOk = true, important = "card" },
			visitAsk = { pri = "social", life = 31, fightOk = true, important = "card" }, -- SquadHud: ACCEPT / NO, Config.Hq.visit.askLife
			-- Everything Left 357: JoinHud's confirm card (JOIN / NO, Config.Servers.join.confirmLife; from your own tap, so
			-- it may show in a fight) and the world boss alert from another server (Config.Servers.alert.life; not in a fight)
			joinConfirm = { pri = "social", life = 21, fightOk = true, important = "card" },
			bossFar = { pri = "news", life = 21, stale = 30 },
			-- fix-hud (nate, gaps7: "need a way to get rid of popups"): every card has a short life now, and an X
			contestVote = { pri = "social", fightOk = true, important = "card", noTap = true }, -- ContestHud: the stars card (its X; closes when the vote does)
			drones = { pri = "info", life = 12 }, -- HqHud: COLLECT (going away by itself or its X collects too)
			passCard = { pri = "info", life = 6 }, -- PassHud: a tier or episode step with VIEW (5 s)
			taskForcePanel = { pri = "info", life = 5 }, -- TaskForceHud: the panel between legs (4 s)
			mentorPanel = { pri = "info", life = 5 }, -- MentorHud: the mentor's comic line (4 s)
			nemesisPanel = { pri = "info", life = 5 }, -- NemesisHud: the taunt panel (3.5 s)
			lorePage = { pri = "info", life = 9, stale = 30 }, -- LoreClient: a lore page's caption card (side-content)
			moveNew = { pri = "info", life = 12, stale = 60 }, -- MoveTutor: a mobility move's NEW MOVE card (first-30)
			-- Ui.PopupGate's join cards (they also wait out the loading screen, menu, creator and prologue)
			daily = { pri = "join", life = 20, noTap = true }, -- DailyHud: CLAIM, X
			mentorPick = { pri = "join", life = 25, noTap = true }, -- MentorHud: the picker
			episode = { pri = "join", life = 40, noTap = true }, -- PassHud: the episode's comic panels
			board = { pri = "join", life = 15 }, -- BoardHud: last week's TOP 10 title, WEAR / OK
			welcome = { pri = "join", life = 30, noTap = true }, -- ReturnHud: WELCOME BACK, its GO rows, X (alive-world)
			starter = { pri = "offer", life = 15, offer = true }, -- ShopHud: the starter pack offer (never in a fight)
		},
	},
	colors = {
		-- the comic palette (2026-11-18): flat print colours with one ink
		-- (tone pass, nate 2026-12-24: less toy-like) gunmetal, bone, brass and rust: was candy yellow, red, sky blue and
		-- cream on bright navy. Every pair the kit draws keeps at least 4.5 to 1 (tests/overhaul_tone_test.luau)
		ink = { 11, 12, 15 },
		paper = { 222, 217, 206 }, -- worn bone
		white = { 244, 244, 240 },
		night = { 24, 28, 36 }, -- the gunmetal of the big panels
		gold = { 219, 176, 88 }, -- brass
		red = { 214, 72, 60 },
		volt = { 134, 184, 210 },
		health = { 112, 190, 124 },
		healthLow = { 206, 66, 54 },
		stamina = { 214, 178, 96 },
		cooldown = { 0, 0, 0 },
		vigil = { 74, 124, 190 }, -- the Vigil (heroes)
		syndicate = { 200, 64, 56 },
		muted = { 140, 146, 156 },
	},
}
