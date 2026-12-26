-- Audio and the juice table (spec: Audio, VFX, juice and accessibility; Music). Pure data.
-- Every one of the 31 juice actions has a sound here and a visual somewhere in the client (tests check both).
-- The sounds pass (2026-11-19, nate's playtest: "need better sounds badly"): every row plays a recorded sound made
-- for it by art/audio/build.py (CC0 sources layered with our own synth: a low thump under every impact, cracks and
-- debris tails, whooshes, each path's element; licences in notes/Tools.md "Sounds") and music by art/audio/music.py
-- (our own, with the CC0 Meta piano). They live in five uploaded atlases (Config.AudioClips): a row's `clip` names its
-- region, or the stem of 2 to 4 variants picked at random (Shared.SoundPick); `vary` and `volVary` spread the pitch
-- and volume of each play. The `fallback` (one of Roblox's built-in client sounds, pitched by `pitch`) still plays
-- while an atlas has no id. `clip` defaults to the row's own key (see the end of this file).
-- Groups (AudioController, `mix` below): Music; Effects (the settings' sound slider) with Combat, World, Ui,
-- Ambience and Voice inside it. Music ducks 40% for the boss horn and voices; big booms duck the city bed and
-- the music for a moment (`mix.duck`).

local B = "rbxasset://sounds/"

local function s(fallback: string?, volume: number, pitch: number?, extra: { [string]: any }?)
	local t =
		{ asset = 0, fallback = if fallback then B .. fallback else nil, volume = volume, pitch = pitch or 1 }
	for k, v in extra or {} do
		t[k] = v
	end
	return t
end

local Audio = {
	-- the juice table, in spec order: action id, sound, and where its visual is drawn (tests read `visual`)
	juice = {
		{ id = "leap", visual = "MoveFx" }, -- charge hum then whoosh; dust ring; FOV widens 6%
		{ id = "land", visual = "MoveFx" }, -- heavy thud; dust ring and crack; 0.1 s shake, vibration
		{ id = "glide", visual = "MoveFx" }, -- soft air; faint trail
		{ id = "flyCruise", visual = "MoveFx" }, -- wind that rises with speed; speed lines at boost
		{ id = "boost", visual = "MoveFx" }, -- burst; trail in your colour
		{ id = "basic", visual = "CombatFx" }, -- zap, punch or crackle by set; hit flash; number pop
		{ id = "cast", visual = "CombatFx" }, -- charge and release by set; coloured shape
		{ id = "super", visual = "CombatFx" }, -- big charge-up and boom; shockwave ring; screen punch
		{ id = "crit", visual = "CombatFx" }, -- higher ping; gold number 1.5x
		{ id = "defeat", visual = "JuiceFx" }, -- pop and clatter; sparks; Credit coin burst
		{ id = "rescue", visual = "JuiceFx" }, -- cheer and chime; safe zone glow; Renown pop
		{ id = "incidentClear", visual = "JuiceFx" }, -- short fanfare; medal stamp
		{ id = "collapse", visual = "BuildingFx" }, -- rumble; dust plume; camera rumble under 80 studs
		{ id = "crater", visual = "BuildingFx" }, -- crunch; decal for 30 s
		{ id = "clash", visual = "CombatFx" }, -- impact boom; both freeze 0.3 s; shockwave ring
		{ id = "vehicleFlip", visual = "VehicleFx" }, -- metal whoomp; dust
		{ id = "downed", visual = "PvpHud" }, -- muffled heartbeat; grey edge, pulse ring
		{ id = "revive", visual = "JuiceFx" }, -- rising chime; gold ring
		{ id = "pvpFlag", visual = "PvpFx" }, -- short horn; ring grows
		{ id = "levelUp", visual = "JuiceFx" }, -- rising bell; level badge spins; next unlock lights
		{ id = "skillRank", visual = "LoadoutScreen" }, -- click and chime; node fills; UI bounce
		{ id = "gearDrop", visual = "JuiceFx" }, -- chime by tier; tier colour beam; Legendary chimes twice
		{ id = "bossWarning", visual = "WorldFx" }, -- deep brass swell and drum hit (no siren); red edge tint; banner
		{ id = "bossPhase", visual = "WorldFx" }, -- roar; phase pips flip; shake 0.4 s
		{ id = "bossDefeated", visual = "JuiceFx" }, -- fireworks; MVP card
		{ id = "combo", visual = "CombatFx" }, -- chord; combo ring; bonus Renown pop
		{ id = "purchase", visual = "JuiceFx" }, -- soft bell; NEW badge
		{ id = "photo", visual = "PhotoMode" }, -- shutter; flash only if reduce flashing is off
		{ id = "fastTravel", visual = "TravelClient" }, -- whoosh; streaks; skip button
		{ id = "respawn", visual = "JuiceFx" }, -- rising hum; protect shield ring for 5 s
		{ id = "contractDone", visual = "JuiceFx" }, -- chime; stamp; reward banner
		-- Hero MMO features (spec: "every new action gets a sound, a flash and a shake in the juice table")
		{ id = "block", visual = "GuardFx" }, -- dull clank; shield flash; BLOCKED word
		{ id = "perfectBlock", visual = "GuardFx" }, -- bright ting; gold flash; PERFECT! and a camera punch
		{ id = "shatter", visual = "GuardFx" }, -- glass crunch; orange shards; SHATTER! and a 0.12 s shake
		{ id = "interrupt", visual = "GuardFx" }, -- snip; green flash; CUT OFF!
		{ id = "chargeFull", visual = "ChargeFx" }, -- rising ping; white flash on the glowing hero (H2)
		{ id = "grab", visual = "ThrowFx" }, -- grunt thump; dust at the feet as it goes overhead (H3)
		{ id = "throwLand", visual = "ThrowFx" }, -- crash; dust ring and chips where it lands, a shake for heavy (H3)
		{ id = "nemesisArrive", visual = "NemesisFx" }, -- low horn sting; its name over its head (H5)
		{ id = "nemesisEscape", visual = "NemesisFx" }, -- teleport zap; a white flash where it stood (H5)
		{ id = "mentorPanel", visual = "MentorFx" }, -- page flip; the mentor's comic panel slides in (H6)
		{ id = "mentorReward", visual = "MentorFx" }, -- bright chime; the new look bursts on (H6)
		{ id = "badgeEarned", visual = "JuiceFx" }, -- stamp thunk and chime; the badge stamp and confetti (H7)
		{ id = "collectFind", visual = "JuiceFx" }, -- sparkle ping; a ring and the set count pop (H7)
		{ id = "lorePage", visual = "JuiceFx" }, -- side-content: page flip and a warm chime; the book bursts into gold pages, the caption card
		{ id = "moveTrain", visual = "JuiceFx" }, -- side-content: rising whoosh; a speed ring at your feet and the TRAINED! stamp
		{ id = "contestCall", visual = "JuiceFx" }, -- fanfare swoosh; the CONTEST! stamp (H7)
		{ id = "contestWin", visual = "JuiceFx" }, -- cheer ping; confetti, WINNER! on the winner's screen (H7)
		{ id = "roguePage", visual = "JuiceFx" }, -- page ping; the NEW PAGE! or GOLD PAGE! stamp (Rogues File)
		{ id = "passTier", visual = "PassHud" }, -- rising chime; the TIER UP card slides in (H8)
		{ id = "passClaim", visual = "PassHud" }, -- coin ping; the reward pops on its tier (H8)
		{ id = "episodeIntro", visual = "PassHud" }, -- page flip; the episode's 3 comic panels (H8)
		{ id = "styleBurst", visual = "TravelStyleFx" }, -- whoosh; the travel style's take-off burst (H8)
		{ id = "boardReward", visual = "BoardHud" }, -- fanfare ping; the TOP 10 card with the week's title (WP2)
		{ id = "dailyClaim", visual = "JuiceFx" }, -- coin chime; the DAY N! stamp and confetti, more on day 7 (WP1)
		{ id = "dailyQuest", visual = "JuiceFx" }, -- bright ping; the DAILY! stamp with the quest's line (WP1)
		{ id = "welcomeBack", visual = "ReturnHud" }, -- page flip; the WELCOME BACK card slides in, its rows tick in (alive-world)
		-- side quest chains (the juice pass, 2026-11-18): every moment of all 16 chains (sideQuest below)
		{ id = "questAccept", visual = "JuiceFx" }, -- page swoosh; the NEW QUEST! stamp with the chain's name
		{ id = "questStep", visual = "JuiceFx" }, -- bright chime; the step's word stamp (CAUGHT!, HELD!...), the pay pop
		{ id = "questVillain", visual = "CinemaHud" }, -- low sting; the finale villain's name card slams in
		{ id = "questEncore", visual = "JuiceFx" }, -- horn whoosh; the ENCORE! stamp with the second villain's name
		{ id = "questFinale", visual = "JuiceFx" }, -- boom and chime; fireworks over the villain, the VICTORY! stamp
		{ id = "questDone", visual = "StoryHud" }, -- fanfare and the victory sting; the result card and confetti
		{ id = "questRetry", visual = "JuiceFx" }, -- soft low ping; the TRY AGAIN! stamp (Downed in a finale)
		{ id = "wallSmash", visual = "ImpactFx" }, -- crunch and boom; chips off the wall, shake and punch (2026-11-19: rams and throws)
		-- stealth (2026-11-21, Config.Stealth): the takedown, the cloak, being spotted, the quiet route
		{ id = "takedown", visual = "StealthFx" }, -- a hushed swish then a dull metal thunk; ink swipe, LIGHTS OUT!, hit stop and a camera beat
		{ id = "cloak", visual = "StealthFx" }, -- a rising shimmer; a heat-haze ring and the hero fading to a silhouette
		{ id = "spotted", visual = "StealthFx" }, -- a sharp sting; the red "!" over the robot, the eye flies open
		{ id = "ghostRun", visual = "StealthFx" }, -- a soft chord; the GHOST RUN! stamp and the bonus pop
		-- the Rage perk (2026-11-21, Config.Gear.perks.Rage)
		{ id = "rageFull", visual = "RageFx" }, -- a roaring whoomp; a red-orange flare ring, the RAGE! stamp, a camera punch
	},
	-- Side quest juice (the juice pass, 2026-11-18; Shared.QuestJuice reads it, StoryHud fires it): which juice
	-- row each moment of a chain fires, and the stamp word for a step done by its kind (every kind in
	-- Shared.SideQuestPlan.KINDS; tests check every step of all 16 chains maps to a row). A finale's win is
	-- questFinale, then the chain's result card (questDone) after `doneDelay` seconds. Words are fixed UI words.
	sideQuest = {
		moments = {
			accept = "questAccept", -- a chain taken (from its giver or the Journal)
			step = "questStep", -- a step done (the whole group's)
			wait = "questStep", -- your side's part done, the other side still working (no stamp)
			villain = "questVillain", -- the finale's name card
			encore = "questEncore", -- the first villain down, the encore lands
			finale = "questFinale", -- the finale won (the villain beaten)
			done = "questDone", -- the chain done: the result card with its title and cosmetic
			retry = "questRetry", -- the finale lost (Downed while the villain stands)
		},
		kinds = {
			talk = { juice = "questStep", word = "HEARD" },
			fight = { juice = "questStep", word = "CLEARED" },
			incident = { juice = "questStep", word = "HANDLED" },
			chase = { juice = "questStep", word = "CAUGHT" },
			deliver = { juice = "questStep", word = "DELIVERED" },
			fetch = { juice = "questStep", word = "TAKEN" },
			hold = { juice = "questStep", word = "HELD" },
			escort = { juice = "questStep", word = "ARRIVED" },
			carry = { juice = "questStep", word = "CARRIED" },
			race = { juice = "questStep", word = "FINISHED" },
			reach = { juice = "questStep", word = "MADE IT" },
			find = { juice = "questStep", word = "FOUND" },
			photo = { juice = "questStep", word = "ON CAMERA" },
			beacon = { juice = "questStep", word = "LIT" },
			pocket = { juice = "questStep", word = "CLEARED" },
			finale = { juice = "questFinale", word = "VICTORY" },
		},
		doneDelay = 1.8,
	},
	-- the spec's own juice table is the first 31 rows above; the rest came with the Hero MMO features
	juiceSpec = 31,

	-- one sound per juice action (3D ones play at the action's spot, heard within `range` studs)
	-- the impact layer under every hit you land (Config.Combat.weight): a body thud and a metal clank, lower and
	-- louder on heavy and crit hits (recorded: a punch over a low thump with grit, 3 to 4 variants each).
	-- (nate's playtest 2026-11-23: "my attacks and powers arent making noise", "I want to FEEL like a superhero")
	-- every combat row about 1.6 times louder, with the Effects slider's 5 now full volume (SettingsClient)
	impact = {
		-- (gaps156, nate 2026-12-22: "our hits sounds need to feel more ferocious") louder, and every landed blow is
		-- layered: a hit over `sub` (the heavy punch pitched down, a body under it), a heavy over `crunch` (the wall
		-- crunch pitched up: something gives); the Combat group adds a low boost and a little grit (mix.combatFx)
		hit = s("action_jump_land.mp3", 1.2, 0.8, { range = 90, vary = 0.08 }),
		heavy = s("action_jump_land.mp3", 1.6, 0.55, { range = 140, vary = 0.06 }),
		clank = s("clickfast.wav", 0.6, 0.75, { range = 80, vary = 0.12 }),
		sub = s("action_jump_land.mp3", 0.7, 0.72, { clip = "heavy", range = 90, vary = 0.05 }),
		crunch = s("action_jump_land.mp3", 0.7, 1.3, { clip = "wallSmash", range = 140, vary = 0.08 }),
		-- (gaps156, nate: "i should hear impact noises" on "objects/buildings/etc"; misses into the air stay silent)
		-- a hit on a wall that breaks nothing yet, on the ground, or a street thing knocked loose (Fx.BuildingFx,
		-- Fx.GroundFx): the wall crunch pitched by size over a dull body thud
		object = s("action_jump_land.mp3", 0.75, 1.25, { clip = "wallSmash", range = 160, vary = 0.1 }),
		objectThud = s("action_jump_land.mp3", 0.75, 0.7, { clip = "heavy", range = 160, vary = 0.08 }),
		whoosh = s("swoosh.wav", 0.35, 0.9, { clip = "robotSwing", range = 70, vary = 0.1 }), -- a robot's melee blow (list-combat; own clip gaps51)
		-- your killing blow's fling (EnemyRenderer.fling; Everything Left 839): a metal whomp as the robot leaves, a
		-- heavy slam and scrap clattering out where it comes down
		launch = s("swoosh.wav", 0.8, 0.9, { clip = "robotLaunch", range = 120, vary = 0.08 }),
		crash = s("action_jump_land.mp3", 1.1, 0.7, { clip = "robotCrash", range = 160, vary = 0.08 }),
		-- the hit feel pass's reactions (EL 839, gaps75; Lane B's own clips 2026-11-23, Feel atlas): a robot slammed
		-- into a wall, bounced off the ground, knocked flat; a plain strike's wind-up aimed at you; the combo
		-- counter's tier word stamping on (yours only)
		splat = s("action_jump_land.mp3", 1.1, 0.7, { clip = "robotSplat", range = 160, vary = 0.06 }),
		bounce = s("clickfast.wav", 0.8, 0.75, { clip = "robotBounce", range = 110, vary = 0.1 }),
		down = s("action_jump_land.mp3", 0.9, 0.6, { clip = "robotDown", range = 120, vary = 0.06 }),
		tell = s("electronicpingshort.wav", 0.7, 1.6, { clip = "strikeTell", range = 60, vary = 0.05 }),
		stamp = s("electronicpingshort.wav", 0.8, 2.1, { clip = "comboStamp", vary = 0.03 }),
	},
	sounds = {
		leap = s("swoosh.wav", 0.6, 0.85, { range = 120 }),
		land = s("action_jump_land.mp3", 0.8, 0.7, { range = 140 }),
		glide = s("swoosh.wav", 0.25, 0.6),
		flyCruise = s("action_falling.mp3", 0.0, 1, { loop = true, speedPitch = { 0.85, 1.3 } }), -- volume follows speed (0 to 0.5), pitch too
		boost = s("swoosh.wav", 0.7, 1.25, { range = 120 }),
		basic = s("electronicpingshort.wav", 0.75, 1.6, { range = 90, vary = 0.12 }),
		cast = s("swoosh.wav", 0.9, 1.1, { range = 120, vary = 0.08 }),
		super = s("action_jump_land.mp3", 1.5, 0.45, { range = 260 }),
		crit = s("electronicpingshort.wav", 0.8, 2.1, { range = 90 }),
		defeat = s("action_jump_land.mp3", 0.9, 1.5, { range = 120, vary = 0.1 }),
		rescue = s("electronicpingshort.wav", 0.6, 1.2),
		incidentClear = s("electronicpingshort.wav", 0.8, 0.8),
		collapse = s("action_jump_land.mp3", 1, 0.3, { range = 400 }),
		crater = s("action_jump_land.mp3", 0.8, 0.55, { range = 200 }),
		wallSmash = s("action_jump_land.mp3", 1, 0.45, { range = 220 }),
		-- stealth (2026-11-21): the uploaded atlas clips nearest each moment (the Shadow path's hit for the blow, its
		-- cast for the cloak, the Sniper lock's ping for being spotted, the step chime for a ghost run)
		takedown = s("action_jump_land.mp3", 0.9, 1, { range = 90 }), -- own clip (gaps51)
		cloak = s("swoosh.wav", 0.55, 1, { range = 60 }), -- own clip (gaps51)
		spotted = s("electronicpingshort.wav", 0.6, 1.3, { clip = "aimLock", range = 120 }),
		ghostRun = s("electronicpingshort.wav", 0.7, 1), -- own clip (gaps51)
		-- Rage full (2026-11-21): the Fire path's super whoomp, pitched low (PLACEHOLDER SOUND until a roar is made)
		rageFull = s("action_jump_land.mp3", 0.9, 1, { range = 110 }), -- own clip (gaps51)
		clash = s("action_jump_land.mp3", 1, 0.6, { range = 220 }),
		-- moving (the sounds pass, Fx.MoveAudio): the ground pound slam, an awning's spring, a splash into water,
		-- the Acrobat's dash, the sonic boom when a hero passes `Config.Audio.move.boomSpeed`, and the held rush of
		-- a Super Speed run (a loop, volume and pitch from the run's speed)
		sonicBoom = s("action_jump_land.mp3", 1, 0.4, { range = 400 }),
		-- cinematic movement (EL 842, 2026-11-23, the missions lane calls them): a close pass by a building at speed
		-- (3 variants), the superhero landing from a big fall, and a skill's rising wind-up before the cast
		passWhoosh = s("swoosh.wav", 0.6, 1.2, { range = 80, vary = 0.06 }),
		superLand = s("action_jump_land.mp3", 1, 0.45, { range = 300 }),
		-- thunder (EL 858, 2026-11-23; was the collapse rumble pitched down): a storm's far roll after each flash
		-- (2 variants) and the near clap of a roof strike close by (2 variants)
		thunderFar = s("action_jump_land.mp3", 0.8, 0.42, { vary = 0.05 }),
		thunderNear = s("action_jump_land.mp3", 1, 0.55, { vary = 0.05 }),
		castCharge = s("swoosh.wav", 0.5, 0.7, { range = 60 }),
		pound = s("action_jump_land.mp3", 1, 0.5, { range = 260 }),
		bounce = s("action_jump_land.mp3", 0.6, 1.4, { range = 100 }),
		splash = s("impact_water.mp3", 0.7, 1, { range = 120 }),
		dash = s("swoosh.wav", 0.6, 1.3, { range = 100, vary = 0.06 }),
		-- the feel moves (2026-11-23, EL 879; Config.Move.feel, Fx.FeelFx): each row plays Lane B's own clips by its
		-- name from the World atlas (feelSlide_1.., 2026-11-23; the files below are the fallbacks): the slide's scrape, the roll's tumble, the
		-- wall kick's push-off, the vault's hand plant, the pound bounce's spring (and its PERFECT one), the dolphin
		-- leap's splash out, the pole catch's clang and the fling's whoosh
		feelSlide = s("swoosh.wav", 0.55, 0.7, { range = 90, vary = 0.06 }),
		feelRoll = s("action_get_up.mp3", 0.6, 1.25, { range = 80, vary = 0.08 }),
		feelKick = s("action_jump_land.mp3", 0.55, 1.5, { range = 90, vary = 0.08 }),
		feelVault = s("action_get_up.mp3", 0.5, 1.5, { range = 70, vary = 0.08 }),
		feelBounce = s("action_jump_land.mp3", 0.75, 1.2, { range = 140, vary = 0.05 }),
		feelBouncePerfect = s("electronicpingshort.wav", 0.7, 1.6, { range = 140 }),
		feelDolphin = s("impact_water.mp3", 0.6, 1.25, { range = 110, vary = 0.08 }),
		feelPoleCatch = s("clickfast.wav", 0.6, 0.6, { range = 70, vary = 0.1 }),
		feelPoleFling = s("swoosh.wav", 0.65, 1.1, { range = 110, vary = 0.06 }),
		speedRun = s(
			"action_falling.mp3",
			0,
			1.3,
			{ loop = true, speedPitch = { 0.8, 1.3 }, loopMax = 0.45 }
		),
		vehicleFlip = s("action_jump_land.mp3", 0.7, 0.9, { range = 160 }),
		downed = s("action_falling.mp3", 0.5, 0.4, { loop = true }), -- the muffled heartbeat while Downed
		revive = s("action_get_up.mp3", 0.8, 1.2, { range = 120 }),
		pvpFlag = s("electronicpingshort.wav", 0.7, 0.5),
		levelUp = s("electronicpingshort.wav", 0.9, 1.4),
		skillRank = s("button.wav", 0.6, 1.2),
		gearDrop = s("electronicpingshort.wav", 0.6, 1.8),
		-- (nate's playtest 2026-11-21: "I absolutely hate that alarm noise") no siren: a deep brass swell and drum hit
		bossWarning = s("action_falling.mp3", 1, 0.3, { duck = true, clip = "bossHorn", vary = 0 }),
		bossPhase = s("action_jump_land.mp3", 1, 0.35, { range = 500 }),
		bossDefeated = s("electronicpingshort.wav", 1, 1),
		-- a boss's entrance (its name card) and its stagger or armour break: orchestral stingers (EL 882, nate
		-- 2026-11-23: "these boss fights aren't hitting because they aren't cinematic at all")
		bossIntro = s("action_falling.mp3", 1, 1, { duck = true }),
		-- heat vision and frost breath (EL 884, recorded ahead for the missions lane's powers): the held beam and
		-- breath loop at the caster while channelling (stop them on release); starts, scorches, freezes and shatters
		barrelRoll = s("swoosh.wav", 0.9, 1, { range = 140, vary = 0.08 }), -- Flight's Barrel Roll (EL 874)
		-- car and tram surfing, the squadmate carry and the mobility time trials (EL 880, recorded ahead for the
		-- missions lane): play these where those moves and courses land
		surfLand = s("action_jump_land.mp3", 0.9, 1, { range = 140, vary = 0.08 }),
		surfJump = s("swoosh.wav", 0.8, 1, { range = 120, vary = 0.08 }),
		carryLift = s("swoosh.wav", 0.7, 1, { range = 90, vary = 0.06 }),
		carryDrop = s("action_jump_land.mp3", 0.7, 1, { range = 90 }),
		trialCount = s("electronicpingshort.wav", 0.7, 1),
		trialGo = s("electronicpingshort.wav", 0.9, 1),
		trialGate = s("electronicpingshort.wav", 0.8, 1, { vary = 0.04 }),
		trialFinish = s("electronicpingshort.wav", 1, 1, { duck = true }),
		trialRecord = s("electronicpingshort.wav", 1, 1, { duck = true }),
		heatBeam = s("action_falling.mp3", 0.7, 1, { loop = true, range = 150 }),
		heatBeamStart = s("swoosh.wav", 0.9, 1, { range = 160, vary = 0.06 }),
		heatScorch = s("action_jump_land.mp3", 0.6, 1, { range = 120, vary = 0.1 }),
		frostBreath = s("action_falling.mp3", 0.6, 1, { loop = true, range = 140 }),
		frostBreathStart = s("swoosh.wav", 0.8, 1, { range = 140, vary = 0.06 }),
		freezeSolid = s("electronicpingshort.wav", 0.8, 1, { range = 120, vary = 0.08 }),
		iceShatter = s("clickfast.wav", 1, 1, { range = 160, vary = 0.08 }),
		bossWindup = s("swoosh.wav", 0.9, 1, { range = 400, vary = 0.05 }), -- a boss's telegraph: a rising whine (~1.5 s)
		bossStagger = s("action_jump_land.mp3", 0.9, 1, { range = 500 }),
		combo = s("electronicpingshort.wav", 0.8, 1.05, { range = 200 }),
		purchase = s("electronicpingshort.wav", 0.7, 1.3),
		photo = s("clickfast.wav", 0.8, 1),
		fastTravel = s("swoosh.wav", 0.8, 0.7),
		respawn = s("action_get_up.mp3", 0.7, 0.8),
		contractDone = s("electronicpingshort.wav", 0.7, 0.95),
		block = s("action_jump_land.mp3", 0.5, 1.8, { range = 100, vary = 0.08 }),
		perfectBlock = s("electronicpingshort.wav", 0.8, 2.4, { range = 120 }),
		shatter = s("action_jump_land.mp3", 0.9, 1.25, { range = 160 }),
		interrupt = s("clickfast.wav", 0.8, 0.8, { range = 120 }),
		chargeFull = s("electronicpingshort.wav", 0.7, 2.7, { range = 110 }),
		grab = s("action_get_up.mp3", 0.6, 1.4, { range = 90, vary = 0.08 }),
		throwLand = s("action_jump_land.mp3", 1, 0.7, { range = 220, vary = 0.1 }),
		nemesisArrive = s("swoosh.wav", 1, 0.45, { range = 260 }),
		nemesisEscape = s("electronicpingshort.wav", 0.9, 0.5, { range = 220 }),
		mentorPanel = s("swoosh.wav", 0.4, 1.6),
		mentorReward = s("electronicpingshort.wav", 0.8, 1.9),
		badgeEarned = s("electronicpingshort.wav", 0.8, 1.5),
		collectFind = s("electronicpingshort.wav", 0.7, 2.2),
		collectNear = s("clickfast.wav", 0.25, 2.4, { range = 40 }), -- the soft chime near a find (not a juice row)
		-- side-content (2026-11-19): lore pages and mobility training
		lorePage = s("swoosh.wav", 0.7, 1.8),
		loreNear = s("electronicpingshort.wav", 0.2, 2.8, { range = 45 }), -- the soft chime near an unread page (not a juice row)
		moveTrain = s("swoosh.wav", 0.8, 0.85),
		contestCall = s("swoosh.wav", 0.6, 1.2),
		contestWin = s("electronicpingshort.wav", 0.8, 1.3),
		roguePage = s("electronicpingshort.wav", 0.75, 1.15), -- the Rogues File
		passTier = s("electronicpingshort.wav", 0.8, 1.7),
		passClaim = s("electronicpingshort.wav", 0.6, 2.1),
		episodeIntro = s("swoosh.wav", 0.5, 1.4),
		styleBurst = s("swoosh.wav", 0.5, 1.1, { range = 120, vary = 0.08 }),
		-- the Swing (2026-11-19, SwingFx): the line's thwip, the release whoosh (louder on a sweet one), the miss.
		swingShoot = s("swoosh.wav", 0.4, 2.1, { range = 90, vary = 0.1 }),
		swingRelease = s("swoosh.wav", 0.6, 0.9, { range = 110, vary = 0.06 }),
		swingMiss = s("clickfast.wav", 0.35, 0.7),
		-- (the mobility rework, 2026-12-25) the tick as a perfect release opens, a perfect release's own crack on top of
		-- the whoosh, the mid-swing line pull
		swingReady = s("clickfast.wav", 0.4, 1.5, { clip = "ui_1", clipPitch = 1.35 }),
		swingPerfect = s(
			"action_jump_land.mp3",
			0.45,
			1.7,
			{ range = 110, clip = "feelBouncePerfect", clipPitch = 1.1 }
		),
		swingPull = s(
			"swoosh.wav",
			0.6,
			1.6,
			{ range = 110, vary = 0.06, clip = "swingShoot", clipPitch = 0.8 }
		),
		boardReward = s("electronicpingshort.wav", 0.8, 1.3), -- WP2: a weekly board title
		dailyClaim = s("electronicpingshort.wav", 0.8, 1.6),
		dailyQuest = s("electronicpingshort.wav", 0.7, 1.15),
		welcomeBack = s("swoosh.wav", 0.6, 1.25, { clip = "episodeIntro" }), -- the WELCOME BACK card (alive-world 2026-11-20)
		-- side quest chains (the juice pass)
		questAccept = s("swoosh.wav", 0.6, 1.3),
		questStep = s("electronicpingshort.wav", 0.75, 1.25),
		questVillain = s("action_falling.mp3", 0.8, 0.4),
		questEncore = s("swoosh.wav", 0.9, 0.5),
		questFinale = s("action_jump_land.mp3", 0.9, 0.5),
		questDone = s("electronicpingshort.wav", 1, 1.1, { sting = true }), -- with the music's victory sting
		questRetry = s("electronicpingshort.wav", 0.5, 0.6),
		ui = s("button.wav", 0.35, 1), -- every button tap
		-- the newer robots (not juice actions; CombatClient plays them with their CombatFx visuals)
		aimLock = s("electronicpingshort.wav", 0.6, 2.6), -- a Sniper's laser locks on you
		grenadeBoom = s("action_jump_land.mp3", 0.9, 0.5, { range = 200, vary = 0.08 }), -- a Bomber's grenade
		rally = s("electronicpingshort.wav", 0.6, 0.6, { range = 160 }), -- a Captain's rally
		reveal = s("clickfast.wav", 0.7, 0.7, { range = 120 }), -- a Mimic shows itself
		-- WP6 robot combat depth: a Sneak Bot's rising whine as it coils for
		-- its lunge; the War-Frame's shield hum building before its block; a downed robot's wreck sparking and
		-- popping apart when its window ends
		lungeWind = s("swoosh.wav", 0.55, 1.9, { range = 110, vary = 0.06 }),
		braceWarn = s("electronicpingshort.wav", 0.7, 0.55, { range = 260 }),
		wreckSpark = s("clickfast.wav", 0.2, 2.4, { range = 50, vary = 0.2 }),
		wreckPop = s("action_jump_land.mp3", 0.45, 1.7, { range = 100, vary = 0.1 }),
		-- lore step 4: a famous fake's face cracks to show metal (with a white flash and a short hit-stop)
		unmask = s("clickfast.wav", 1, 0.45, { range = 200 }),
		-- lore step 3: Patch's radio blip as each of his lines starts
		-- (alive-world 2026-11-20: a walkie-talkie key-up: click, a squelch of static and a two-tone beep)
		radio = s("electronicpingshort.wav", 0.45, 3.4, { clip = "patchRadio" }),
		-- lore step 6: each guide's own blip as a line starts (Config.Story.guides.speakers[who].blip; Patch keeps
		-- radio above). Blips until real voice lines (nate: voices later)
		guideLodestar = s("clickfast.wav", 0.45, 0.75), -- a low, steady tap: in person
		guideCrane = s("button.wav", 0.5, 0.6), -- a mic thump: the stage and TV
		guideInsider = s("electronicpingshort.wav", 0.4, 2.2), -- a lower radio blip
		guideFake = s("clickfast.wav", 0.4, 1.6), -- the famous fakes and the copy
		-- alive-world (2026-11-20, the Ambient atlas: art/audio/build.py build_ambient; no built-in fallback, so a
		-- place without the atlas stays silent rather than looping a ping):
		-- the Ceremony crowd's applause and whistles while it cheers (Fx.PrologueFx), its gasp as the scan locks on
		-- the hero, the scanner drone's hum while it hovers, and the rain bed under the weather (Fx.WeatherFx: its
		-- volume follows the rain, up to Config.Weather.rain.sound)
		crowdCheer = s(nil, 0.42, 1, { loop = true }),
		crowdGasp = s(nil, 0.75, 1, { vary = 0.04 }),
		scanHum = s(nil, 0.3, 1, { loop = true }),
		rain = s(nil, 0, 1, { loop = true }),
	},

	-- every path's own sound layer (overhaul plan step 6), played with the slot's cast sound above (Juice.path):
	-- cast (skills), super, hit (your hits, once per use) and charge (a skill starts charging). Each is
	-- its element's own recording (clip "<Path>_<moment>"); the built-in fallbacks below play only without an atlas id.
	-- Weapon sounds by the weapon's look (list-combat 2026-11-20, checklist 202: "weapon sounds for each family (slash,
	-- clang, shot)"; Config.Fx.weaponLooks): the swing or shot on every move (basics too) and the hit, on top of
	-- the shared hit thud. Since 2026-11-22 every look has its own two recordings in the Weapons atlas
	-- (art/audio/build.py build_weapons, clips W_<look>_<moment>): blades cut, clubs clang, blasters zap, bows twang.
	weapons = {
		fists = {
			cast = s("swoosh.wav", 0.35, 1.25, { clip = "W_fists_cast", range = 70, vary = 0.1 }),
			hit = s("action_jump_land.mp3", 0.48, 1.1, { clip = "W_fists_hit", range = 80, vary = 0.1 }),
		},
		edge = {
			cast = s("swoosh.wav", 0.42, 1.3, { clip = "W_edge_cast", range = 80, vary = 0.1 }),
			hit = s("clickfast.wav", 0.51, 1.1, { clip = "W_edge_hit", range = 90, vary = 0.1 }),
		},
		heavy = {
			cast = s("swoosh.wav", 0.48, 0.75, { clip = "W_heavy_cast", range = 100, vary = 0.06 }),
			hit = s("action_jump_land.mp3", 0.64, 0.7, { clip = "W_heavy_hit", range = 120, vary = 0.08 }),
		},
		blunt = {
			cast = s("swoosh.wav", 0.42, 0.8, { clip = "W_blunt_cast", range = 90, vary = 0.08 }),
			hit = s("clickfast.wav", 0.61, 0.7, { clip = "W_blunt_hit", range = 110, vary = 0.1 }),
		},
		pole = {
			cast = s("swoosh.wav", 0.38, 1.0, { clip = "W_pole_cast", range = 80, vary = 0.1 }),
			hit = s("action_jump_land.mp3", 0.48, 1.0, { clip = "W_pole_hit", range = 90, vary = 0.1 }),
		},
		shield = {
			cast = s("swoosh.wav", 0.35, 0.85, { clip = "W_shield_cast", range = 80, vary = 0.08 }),
			hit = s("clickfast.wav", 0.64, 0.8, { clip = "W_shield_hit", range = 100, vary = 0.08 }),
		},
		shot = {
			cast = s("clickfast.wav", 0.51, 1.0, { clip = "W_shot_cast", range = 160, vary = 0.08 }),
			hit = s("clickfast.wav", 0.45, 1.2, { clip = "W_shot_hit", range = 90, vary = 0.1 }),
		},
		arrow = {
			cast = s("swoosh.wav", 0.38, 1.5, { clip = "W_arrow_cast", range = 110, vary = 0.1 }),
			hit = s("clickfast.wav", 0.45, 1.4, { clip = "W_arrow_hit", range = 80, vary = 0.1 }),
		},
		thrown = {
			cast = s("swoosh.wav", 0.38, 1.2, { clip = "W_thrown_cast", range = 100, vary = 0.1 }),
			hit = s("clickfast.wav", 0.51, 1.0, { clip = "W_thrown_hit", range = 90, vary = 0.1 }),
		},
		tether = {
			cast = s("swoosh.wav", 0.42, 1.6, { clip = "W_tether_cast", range = 90, vary = 0.12 }),
			hit = s("action_jump_land.mp3", 0.48, 1.3, { clip = "W_tether_hit", range = 80, vary = 0.1 }),
		},
		-- the arsenal 4 (2026-11-21): the Trident splashes, the scepter hums, the cards flick, Skyrend booms
		tide = {
			cast = s("swoosh.wav", 0.42, 0.95, { clip = "W_tide_cast", range = 90, vary = 0.1 }),
			hit = s("action_jump_land.mp3", 0.51, 1.0, { clip = "W_tide_hit", range = 100, vary = 0.1 }),
		},
		arcane = {
			cast = s("swoosh.wav", 0.38, 1.3, { clip = "W_arcane_cast", range = 110, vary = 0.1 }),
			hit = s("clickfast.wav", 0.45, 1.2, { clip = "W_arcane_hit", range = 90, vary = 0.1 }),
		},
		cards = {
			cast = s("swoosh.wav", 0.35, 1.7, { clip = "W_cards_cast", range = 90, vary = 0.14 }),
			hit = s("clickfast.wav", 0.45, 1.4, { clip = "W_cards_hit", range = 80, vary = 0.12 }),
		},
		colossal = {
			cast = s("swoosh.wav", 0.51, 0.6, { clip = "W_colossal_cast", range = 120, vary = 0.06 }),
			hit = s("action_jump_land.mp3", 0.67, 0.6, { clip = "W_colossal_hit", range = 140, vary = 0.08 }),
		},
		wind = {
			cast = s("swoosh.wav", 0.38, 0.9, { clip = "W_wind_cast", range = 90, vary = 0.1 }),
			hit = s("swoosh.wav", 0.42, 1.1, { clip = "W_wind_hit", range = 80, vary = 0.1 }),
		},
		-- the 36 originals each their own (the effects-distinctness pass, 2026-11-21): own clip and pitch per weapon
		kata = { -- Martial Arts
			cast = s("swoosh.wav", 0.4, 1.4, { clip = "W_kata_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.25, { clip = "W_kata_hit", range = 90, vary = 0.1 }),
		},
		gauntlet = { -- Power Gauntlets
			cast = s("swoosh.wav", 0.4, 0.85, { clip = "W_gauntlet_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.8, { clip = "W_gauntlet_hit", range = 90, vary = 0.1 }),
		},
		striker = { -- Strikers
			cast = s("swoosh.wav", 0.4, 1.2, { clip = "W_striker_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.95, { clip = "W_striker_hit", range = 90, vary = 0.1 }),
		},
		katana = { -- Katana
			cast = s("swoosh.wav", 0.4, 1.55, { clip = "W_katana_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.35, { clip = "W_katana_hit", range = 90, vary = 0.1 }),
		},
		hatchet = { -- Hand Axe
			cast = s("swoosh.wav", 0.4, 1.05, { clip = "W_hatchet_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.1, { clip = "W_hatchet_hit", range = 90, vary = 0.1 }),
		},
		baton = { -- Baton
			cast = s("swoosh.wav", 0.4, 1.2, { clip = "W_baton_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.15, { clip = "W_baton_hit", range = 90, vary = 0.1 }),
		},
		dagger = { -- Dagger
			cast = s("swoosh.wav", 0.4, 1.35, { clip = "W_dagger_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.3, { clip = "W_dagger_hit", range = 90, vary = 0.1 }),
		},
		greataxe = { -- Great Axe
			cast = s("swoosh.wav", 0.4, 0.8, { clip = "W_greataxe_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.75, { clip = "W_greataxe_hit", range = 90, vary = 0.1 }),
		},
		warhammer = { -- Warhammer
			cast = s("swoosh.wav", 0.4, 0.75, { clip = "W_warhammer_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.7, { clip = "W_warhammer_hit", range = 90, vary = 0.1 }),
		},
		scythe = { -- Scythe
			cast = s("swoosh.wav", 0.4, 0.85, { clip = "W_scythe_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.9, { clip = "W_scythe_hit", range = 90, vary = 0.1 }),
		},
		staff = { -- Bo Staff
			cast = s("swoosh.wav", 0.4, 1.1, { clip = "W_staff_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.2, { clip = "W_staff_hit", range = 90, vary = 0.1 }),
		},
		twin = { -- Twin Blades
			cast = s("swoosh.wav", 0.4, 1.45, { clip = "W_twin_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.5, { clip = "W_twin_hit", range = 90, vary = 0.1 }),
		},
		claws = { -- Claws
			cast = s("swoosh.wav", 0.4, 1.3, { clip = "W_claws_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.2, { clip = "W_claws_hit", range = 90, vary = 0.1 }),
		},
		sai = { -- Sai
			cast = s("swoosh.wav", 0.4, 1.25, { clip = "W_sai_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.4, { clip = "W_sai_hit", range = 90, vary = 0.1 }),
		},
		tonfa = { -- Tonfa
			cast = s("swoosh.wav", 0.4, 1.1, { clip = "W_tonfa_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.9, { clip = "W_tonfa_hit", range = 90, vary = 0.1 }),
		},
		chucks = { -- Nunchucks
			cast = s("swoosh.wav", 0.4, 1.6, { clip = "W_chucks_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.25, { clip = "W_chucks_hit", range = 90, vary = 0.1 }),
		},
		tower = { -- Tower Shield
			cast = s("swoosh.wav", 0.4, 0.9, { clip = "W_tower_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.65, { clip = "W_tower_hit", range = 90, vary = 0.1 }),
		},
		knight = { -- Sword and Shield
			cast = s("swoosh.wav", 0.4, 1.1, { clip = "W_knight_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.0, { clip = "W_knight_hit", range = 90, vary = 0.1 }),
		},
		twinGun = { -- Twin Blasters
			cast = s("swoosh.wav", 0.4, 1.25, { clip = "W_twinGun_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.2, { clip = "W_twinGun_hit", range = 90, vary = 0.1 }),
		},
		rifle = { -- Blaster Rifle
			cast = s("swoosh.wav", 0.4, 0.85, { clip = "W_rifle_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.9, { clip = "W_rifle_hit", range = 90, vary = 0.1 }),
		},
		crossbow = { -- Crossbow
			cast = s("swoosh.wav", 0.4, 0.9, { clip = "W_crossbow_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.05, { clip = "W_crossbow_hit", range = 90, vary = 0.1 }),
		},
		cannon = { -- Arm Cannon
			cast = s("swoosh.wav", 0.4, 0.7, { clip = "W_cannon_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 0.95, { clip = "W_cannon_hit", range = 90, vary = 0.1 }),
		},
		yoyo = { -- Yo-yo
			cast = s("swoosh.wav", 0.4, 1.8, { clip = "W_yoyo_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.1, { clip = "W_yoyo_hit", range = 90, vary = 0.1 }),
		},
		dart = { -- Rope Dart
			cast = s("swoosh.wav", 0.4, 1.4, { clip = "W_dart_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.3, { clip = "W_dart_hit", range = 90, vary = 0.1 }),
		},
		rang = { -- Boomerang
			cast = s("swoosh.wav", 0.4, 1.3, { clip = "W_rang_cast", range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.15, { clip = "W_rang_hit", range = 90, vary = 0.1 }),
		},
	},
	paths = {
		Volt = {
			cast = s("electronicpingshort.wav", 0.48, 2.4, { range = 100, vary = 0.08 }),
			super = s("electronicpingshort.wav", 0.96, 0.7, { range = 220 }),
			hit = s("electronicpingshort.wav", 0.4, 2.8, { range = 80, vary = 0.1 }),
			charge = s("electronicpingshort.wav", 0.48, 3, { range = 60 }),
		},
		Frost = {
			cast = s("clickfast.wav", 0.72, 1.6, { range = 100, vary = 0.08 }),
			super = s("swoosh.wav", 1.28, 0.5, { range = 220 }),
			hit = s("clickfast.wav", 0.64, 2.2, { range = 80, vary = 0.1 }),
			charge = s("clickfast.wav", 0.48, 2.6, { range = 60 }),
		},
		Fire = {
			cast = s("swoosh.wav", 0.8, 0.75, { range = 100, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.44, 0.4, { range = 240 }),
			hit = s("swoosh.wav", 0.64, 0.6, { range = 80, vary = 0.1 }),
			charge = s("action_falling.mp3", 0.48, 1.4, { range = 60 }),
		},
		Earth = {
			cast = s("action_jump_land.mp3", 0.8, 0.65, { range = 100, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.44, 0.35, { range = 240 }),
			hit = s("action_jump_land.mp3", 0.64, 0.9, { range = 80, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.48, 0.6, { range = 60 }),
		},
		Tide = {
			cast = s("action_swim.mp3", 0.8, 1.1, { range = 100, vary = 0.08 }),
			super = s("impact_water.mp3", 1.6, 0.55, { range = 240 }),
			hit = s("impact_water.mp3", 0.72, 1.4, { range = 80, vary = 0.1 }),
			charge = s("action_swim.mp3", 0.48, 1.5, { range = 60 }),
		},
		Blade = {
			cast = s("swoosh.wav", 0.8, 1.9, { range = 100, vary = 0.08 }),
			super = s("swoosh.wav", 1.44, 0.9, { range = 220 }),
			hit = s("clickfast.wav", 0.64, 1.7, { range = 80, vary = 0.1 }),
			charge = s("clickfast.wav", 0.48, 1.2, { range = 60 }),
		},
		-- the Rogue rework (2026-11-21): Marksman (id Gunslinger), Engineer (Gadgeteer), Trickster (Shadow). PLACEHOLDER
		-- SOUND: until their own recordings are mixed (a hum of light charging and a bright zap for the conjured rifle,
		-- panels clicking into place and a construct's drone, a magician's sting and breaking glass; art/audio/build.py,
		-- then a Hits upload; Tasks.md), each plays the old path's sounds at its own pitch: the Marksman's shots are
		-- higher and thinner (light, not powder), the railgun lower and longer; the Engineer's casts are clicky and the
		-- mech a deep electronic hum; the Trickster's casts a quick bright swish, the hall of mirrors a falling sting
		Gunslinger = {
			cast = s("electronicpingshort.wav", 0.72, 1.5, { range = 120, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.52, 0.55, { range = 260 }),
			hit = s("electronicpingshort.wav", 0.48, 2.2, { range = 80, vary = 0.12 }),
			charge = s("electronicpingshort.wav", 0.48, 0.7, { range = 60 }),
		},
		Gadgeteer = {
			cast = s("button.wav", 0.72, 1.25, { range = 100, vary = 0.08 }),
			super = s("electronicpingshort.wav", 1.28, 0.35, { range = 240 }),
			hit = s("button.wav", 0.56, 1.7, { range = 80, vary = 0.1 }),
			charge = s("electronicpingshort.wav", 0.4, 1.1, { range = 60 }),
		},
		Shadow = {
			cast = s("swoosh.wav", 0.72, 1.7, { range = 90, vary = 0.08 }),
			super = s("action_falling.mp3", 1.44, 0.5, { range = 240 }),
			hit = s("electronicpingshort.wav", 0.48, 2.4, { range = 70, vary = 0.1 }),
			charge = s("swoosh.wav", 0.4, 1.1, { range = 60 }),
		},
		Titan = {
			cast = s("action_jump_land.mp3", 0.88, 0.8, { range = 120, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.6, 0.3, { range = 260 }),
			hit = s("action_jump_land.mp3", 0.8, 1.1, { range = 90, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.48, 0.8, { range = 60 }),
		},
		Martial = {
			cast = s("swoosh.wav", 0.8, 1.3, { range = 100, vary = 0.08 }),
			super = s("action_falling.mp3", 1.44, 0.6, { range = 240 }),
			hit = s("action_jump_land.mp3", 0.64, 1.6, { range = 80, vary = 0.1 }),
			charge = s("action_falling.mp3", 0.48, 1.8, { range = 60 }),
		},
		Juggernaut = {
			cast = s("action_jump_land.mp3", 0.88, 0.55, { range = 120, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.6, 0.25, { range = 260 }),
			hit = s("clickfast.wav", 0.72, 0.7, { range = 90, vary = 0.1 }),
			charge = s("action_falling.mp3", 0.48, 0.5, { range = 60 }),
		},
		Colossus = {
			cast = s("action_jump_land.mp3", 0.96, 0.45, { range = 140, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.6, 0.2, { range = 300 }),
			hit = s("action_jump_land.mp3", 0.8, 0.75, { range = 100, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.56, 0.45, { range = 60 }),
		},
		-- Beast (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (art/audio/build.py P["Beast"],
		-- needs the downloads, then a Hits upload; Tasks.md), it plays other recordings at its own pitch, so it still
		-- sounds like itself: a low growled swoosh, the boss roar for the super, heavy punches pitched up, a deep rumble
		Beast = {
			cast = s("swoosh.wav", 0.88, 0.7, { range = 110, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.6, 0.3, { range = 280 }),
			hit = s("action_jump_land.mp3", 0.8, 1.3, { range = 90, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.56, 0.6, { range = 60 }),
		},
		-- Nature (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (art/audio/build.py P["Nature"],
		-- needs the downloads, then a Hits upload; Tasks.md), it plays other recordings at its own pitch, so it still
		-- sounds like itself: an airy rustle for casts, a deep groaning rumble for Elderwood Rising, a woody knock
		-- for hits, a soft rising hum for the charge
		Nature = {
			cast = s("swoosh.wav", 0.8, 1.2, { range = 100, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.6, 0.3, { range = 280 }),
			hit = s("action_jump_land.mp3", 0.72, 1.4, { range = 80, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.48, 0.9, { range = 60 }),
		},
		-- Time (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a clock's tick and tock, a great
		-- bell for Zero Hour, a winding spring for the charge; art/audio/build.py P["Time"], then a Hits upload;
		-- Tasks.md), it plays other recordings at its own pitch: a low bright ping for casts, a deep slow bell for Zero
		-- Hour, a high dry tick for hits, a low rising wind-up for the charge
		Time = {
			cast = s("electronicpingshort.wav", 0.56, 0.7, { range = 100, vary = 0.06 }),
			super = s("electronicpingshort.wav", 1.44, 0.4, { range = 280 }),
			hit = s("electronicpingshort.wav", 0.48, 1.9, { range = 80, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.48, 0.6, { range = 60 }),
		},
		-- Dark (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a wet ink splat, a deep hollow
		-- swallow for the casts, a vast low crunch for the Nightfall hand, a creaking pull for the charge;
		-- art/audio/build.py P["Dark"], then a Hits upload; Tasks.md), it plays other recordings at its own pitch: Shadow's
		-- cast and hit far lower and slower, Earth's super deep for the hand, Mind's charge lowest of all
		Dark = {
			cast = s("swoosh.wav", 0.64, 0.62, { range = 100, vary = 0.06 }),
			super = s("action_falling.mp3", 1.52, 0.35, { range = 300 }),
			hit = s("action_jump_land.mp3", 0.51, 0.72, { range = 80, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.48, 0.45, { range = 60 }),
		},
		-- Sound (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a hand clap's pop, a sub-bass
		-- drop, a sonic boom, a shriek with glass breaking, a tuning fork's hum, a sonar ping, a speaker's thump;
		-- art/audio/build.py P["Sound"], then a Hits upload; Tasks.md), it plays other recordings at its own pitch.
		-- Every Sound move also has its own row (Config.Audio.moves below), which plays in place of these; these stay
		-- for the evil twin's shots and anything with no move of its own.
		Sound = {
			cast = s("swoosh.wav", 0.64, 1.35, { range = 100, vary = 0.06 }),
			super = s("action_jump_land.mp3", 1.28, 0.5, { range = 280 }),
			hit = s("clickfast.wav", 0.48, 0.8, { range = 80, vary = 0.1 }),
			charge = s("electronicpingshort.wav", 0.4, 0.5, { range = 60 }),
		},
		-- Morph (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a rubbery stretch-and-pop for the
		-- morph burst, a wet sucker smack for the tendrils, a huge layered creature roar and hoof thunder for the
		-- Chimera, a creaking tendril pull for the charge; art/audio/build.py P["Morph"], then a Hits upload; Tasks.md),
		-- it plays other recordings at its own pitch: the Martial cast brighter (a pop), the boss roar lower (the
		-- Chimera), the Brawler's hit lower and the Size path's charge brighter
		Morph = {
			cast = s("swoosh.wav", 0.8, 1.18, { range = 100, vary = 0.08 }),
			super = s("action_jump_land.mp3", 1.6, 0.8, { range = 300 }),
			hit = s("action_jump_land.mp3", 0.72, 0.88, { range = 85, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.51, 1.2, { range = 60 }),
		},
		-- Reality (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a paper rip, a cartoon pop and
		-- boing, a rubber duck's squeak, a pencil scribble, a glitchy digital stutter, a giant page turning;
		-- art/audio/build.py P["Reality"], then a Hits upload; Tasks.md), it plays other recordings at its own pitch.
		-- Every Reality move also has its own row (Config.Audio.moves), which plays in place of these.
		Reality = {
			cast = s("swoosh.wav", 0.64, 1.55, { range = 100, vary = 0.06 }),
			super = s("action_falling.mp3", 1.28, 0.62, { range = 280 }),
			hit = s("clickfast.wav", 0.48, 1.15, { range = 80, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.48, 1.25, { range = 60 }),
		},
		-- Magnetism (id Magnet, 2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a deep magnetic
		-- hum, metal clanking and snapping together, filings hissing, scrap crumpling; art/audio/build.py P["Magnet"],
		-- then a Hits upload; Tasks.md), it plays other recordings at its own pitch: a low electric whirr for casts,
		-- the metal clank for hits, the deepest boom for the crush. Every Magnetism move also has its own row
		-- (Config.Audio.moves below).
		-- Energy (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a rising plasma whine, a deep
		-- kinetic thoom, a crackling release, a white-hot roar; art/audio/build.py P["Energy"], then a Hits upload;
		-- Tasks.md), it plays other recordings at its own pitch: a bright charge whine for casts, a block's thump for
		-- hits, a deep boom for the nova. Every Energy move also has its own row (Config.Audio.moves below).
		Energy = {
			cast = s("swoosh.wav", 0.72, 1.21, { range = 100, vary = 0.06 }),
			super = s("action_jump_land.mp3", 1.28, 0.43, { range = 300 }),
			hit = s("clickfast.wav", 0.56, 1.37, { range = 85, vary = 0.1 }),
			charge = s("electronicpingshort.wav", 0.4, 0.77, { range = 60 }),
		},
		-- Gale (2026-11-23). Own wind clips (Lane B, World atlas; AudioClips Gale*): the dart's flick for casts and hits,
		-- the tornado's howl for the super, the pressure wall's rush for the charge
		Gale = {
			cast = s("swoosh.wav", 0.72, 1.4, { range = 100, vary = 0.06, clip = "GaleGustDart_cast" }),
			super = s("action_falling.mp3", 1.28, 0.5, { range = 300, clip = "GaleTornado_super" }),
			hit = s("swoosh.wav", 0.56, 1.6, { range = 85, vary = 0.1, clip = "GaleHit" }),
			charge = s("swoosh.wav", 0.4, 1.1, { range = 60, clip = "GalePressureWall_cast" }),
		},
		Magnet = {
			cast = s("swoosh.wav", 0.72, 0.83, { range = 100, vary = 0.06 }),
			super = s("action_jump_land.mp3", 1.28, 0.37, { range = 300 }),
			hit = s("clickfast.wav", 0.56, 0.93, { range = 85, vary = 0.1 }),
			charge = s("electronicpingshort.wav", 0.4, 0.62, { range = 60 }),
		},
		-- Mimic (2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a liquid-metal gloop and shlink, a
		-- mirror's ring, a copy-scan's digital sweep, a giant chrome splash; art/audio/build.py P["Mimic"], then a Hits
		-- upload; Tasks.md), it plays other recordings at its own pitch. Every Mimic move also has its own row
		-- (Config.Audio.moves), which plays in place of these.
		Mimic = {
			cast = s("swoosh.wav", 0.64, 1.27, { range = 100, vary = 0.06 }),
			super = s("action_falling.mp3", 1.28, 0.71, { range = 280 }),
			hit = s("electronicpingshort.wav", 0.48, 0.83, { range = 80, vary = 0.1 }),
			charge = s("action_get_up.mp3", 0.48, 0.93, { range = 60 }),
		},
		-- Space (id Pulse, the rework 2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a portal's
		-- hum, a glassy crack of folding space, the rift's roar; art/audio/build.py, then a Hits upload; Tasks.md), it
		-- plays Gravity's at its own pitch: a low hollow whoom for casts, the deepest roar for Black Rift, a bright
		-- glassy ping for hits (star shards), a falling hum for the charge
		Pulse = {
			cast = s("action_falling.mp3", 0.72, 0.75, { range = 100, vary = 0.08, clip = "Space_cast" }),
			super = s("action_falling.mp3", 1.52, 0.2, { range = 260, clip = "Space_super" }),
			hit = s("electronicpingshort.wav", 0.48, 1.25, { range = 80, vary = 0.1, clip = "Space_hit" }),
			charge = s("action_falling.mp3", 0.48, 0.8, { range = 60, clip = "Space_charge" }),
		},
		Mind = {
			cast = s("electronicpingshort.wav", 0.56, 0.9, { range = 100, vary = 0.08 }),
			super = s("action_falling.mp3", 1.28, 0.45, { range = 220 }),
			hit = s("electronicpingshort.wav", 0.48, 1.15, { range = 80, vary = 0.1 }),
			charge = s("electronicpingshort.wav", 0.4, 0.75, { range = 60 }),
		},
		-- Soul (id Spirit, the rework 2026-11-21). Own clips since 2026-11-22 (build.py new_paths); was, until mixed (a ghostly
		-- moan, a core torn loose with a crackle, the colossus's slam; art/audio/build.py, then a Hits upload;
		-- Tasks.md), it plays the old Spirit sounds at its own pitch: a hollow rising wail for casts, a deep moan for
		-- Soul Colossus, a breathy whoosh for hits, a low ghostly rise for the charge
		Spirit = {
			cast = s("action_get_up.mp3", 0.72, 1.1, { range = 100, vary = 0.08, clip = "Soul_cast" }),
			super = s("action_get_up.mp3", 1.52, 0.45, { range = 260, clip = "Soul_super" }),
			hit = s("swoosh.wav", 0.56, 1.35, { range = 80, vary = 0.1, clip = "Soul_hit" }),
			charge = s("action_get_up.mp3", 0.48, 1.2, { range = 60, clip = "Soul_charge" }),
		},
		Light = {
			cast = s("electronicpingshort.wav", 0.56, 1.7, { range = 100, vary = 0.08 }),
			super = s("electronicpingshort.wav", 1.28, 1.2, { range = 260 }),
			hit = s("electronicpingshort.wav", 0.48, 2.4, { range = 80, vary = 0.1 }),
			charge = s("electronicpingshort.wav", 0.4, 2, { range = 60 }),
		},
	},

	-- every move's own sound row (the Sound path, 2026-11-21: "Sound is the one path where audio matters most"). A
	-- move listed here plays its own row for each moment in place of its path's (Juice.path): cast (a skill), super, hit
	-- (once per use), and the moments its own effects fire (Fx.SoundFx: Bassquake's ring on every beat, Resonance's
	-- shatter as it ends). Each is its own recording at its own pitch; `boom` rows duck the city bed and the music
	-- for a moment (AudioController, like the big booms in mix.duck). No row is louder than moveCap, and the Effects
	-- slider (default 5) and the bus compressor sit over them all. Own clips since 2026-11-22 (build.py build_moves); was, until the Sound path's own
	-- recordings are mixed (Tasks.md lists what to record), each plays another recording at its own pitch.
	moveCap = 1.2, -- (2026-11-23, nate: powers silent) was 0.8
	moves = {
		SonicClap = {
			cast = s("clickfast.wav", 0.56, 1.6, { range = 90, vary = 0.1 }),
			hit = s("electronicpingshort.wav", 0.48, 0.6, { range = 80, vary = 0.1 }),
		},
		Supersonic = {
			cast = s("swoosh.wav", 0.96, 1.7, { range = 160 }),
			hit = s("action_jump_land.mp3", 0.72, 1.4, { range = 100, vary = 0.08 }),
		},
		BassDrop = {
			cast = s("action_jump_land.mp3", 1.2, 1.3, { range = 180, boom = true }),
			hit = s("action_jump_land.mp3", 0.72, 0.55, { range = 90, vary = 0.08 }),
		},
		ShatterShriek = {
			cast = s("swoosh.wav", 0.88, 1.6, { range = 140 }),
			hit = s("clickfast.wav", 0.72, 1.3, { range = 100, vary = 0.1 }),
		},
		Resonance = {
			cast = s("electronicpingshort.wav", 0.64, 0.45, { range = 120 }),
			hit = s("electronicpingshort.wav", 0.4, 1.3, { range = 80, vary = 0.08 }),
			done = s("action_jump_land.mp3", 1.2, 1.2, { range = 220, boom = true }),
		},
		EchoPulse = {
			cast = s("electronicpingshort.wav", 0.72, 0.7, { range = 160 }),
			hit = s("clickfast.wav", 0.48, 1.5, { range = 90, vary = 0.08 }),
		},
		SonicShield = {
			cast = s("electronicpingshort.wav", 0.8, 1.5, { range = 120 }),
			hit = s("electronicpingshort.wav", 0.56, 0.8, { range = 90, vary = 0.08 }),
		},
		Bassquake = {
			super = s("action_jump_land.mp3", 1.2, 0.45, { range = 300, boom = true }),
			hit = s("action_jump_land.mp3", 0.8, 0.5, { range = 120, vary = 0.06 }),
			ring = s("action_jump_land.mp3", 1.12, 0.6, { range = 260, vary = 0.04, boom = true }),
			done = s("action_jump_land.mp3", 1.2, 0.4, { range = 300, boom = true }),
		},
		-- Reality (2026-11-21; own clips since 2026-11-22, build.py build_moves): a panel's pop, a pencil scribble,
		-- a squeak, a flip's boing, a crash of cartoon metal, a digital stutter, cardboard flapping, the page ripping
		PanelPop = {
			cast = s("clickfast.wav", 0.51, 1.85, { range = 90, vary = 0.1 }),
			hit = s("electronicpingshort.wav", 0.45, 1.45, { range = 80, vary = 0.1 }),
		},
		UnrealStep = {
			cast = s("swoosh.wav", 0.8, 1.95, { range = 140 }),
			hit = s("clickfast.wav", 0.48, 0.65, { range = 90, vary = 0.08 }),
		},
		RubberReality = {
			cast = s("electronicpingshort.wav", 0.72, 1.75, { range = 140 }),
			hit = s("electronicpingshort.wav", 0.56, 2.1, { range = 90, vary = 0.12 }),
		},
		FlipPanel = {
			cast = s("swoosh.wav", 0.8, 0.85, { range = 140 }),
			hit = s("action_jump_land.mp3", 0.64, 1.7, { range = 90, vary = 0.08 }),
			done = s("action_jump_land.mp3", 1.12, 0.75, { range = 200, boom = true }),
		},
		SketchDrop = {
			cast = s("clickfast.wav", 0.72, 0.55, { range = 140 }),
			hit = s("action_jump_land.mp3", 0.96, 0.85, { range = 160, vary = 0.06, boom = true }),
		},
		GlitchSlice = {
			cast = s("electronicpingshort.wav", 0.72, 2.3, { range = 140 }),
			hit = s("clickfast.wav", 0.64, 2.2, { range = 100, vary = 0.1 }),
		},
		WhatIfDouble = {
			cast = s("swoosh.wav", 0.72, 0.7, { range = 120 }),
			hit = s("action_jump_land.mp3", 0.8, 1.15, { range = 140, vary = 0.08 }),
		},
		PageTear = {
			super = s("action_falling.mp3", 1.2, 1.3, { range = 300, boom = true }),
			hit = s("clickfast.wav", 0.72, 0.45, { range = 120, vary = 0.06 }),
			done = s("action_jump_land.mp3", 1.2, 0.55, { range = 300, boom = true }),
		},
		-- Magnetism (2026-11-21; own clips since 2026-11-22, build.py build_moves). Was: each move played another recording until its own
		-- recordings are mixed (Tasks.md): a ringing slug, a plate tearing up, a hauling hum, a polarity snap and clang,
		-- grinding scrap, plates ripping, a push, the vortex and the crush
		LodestoneShot = {
			cast = s("clickfast.wav", 0.56, 1.45, { range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.12, { range = 80, vary = 0.1 }),
		},
		ScrapSurf = {
			cast = s("swoosh.wav", 0.88, 0.77, { range = 140 }),
			hit = s("action_jump_land.mp3", 0.72, 1.27, { range = 100, vary = 0.08 }),
		},
		Attract = {
			cast = s("electronicpingshort.wav", 0.72, 0.41, { range = 140 }),
			hit = s("clickfast.wav", 0.64, 0.71, { range = 90, vary = 0.08 }),
		},
		PolarityFlip = {
			cast = s("electronicpingshort.wav", 0.72, 1.63, { range = 120 }),
			hit = s("clickfast.wav", 0.64, 0.58, { range = 100, vary = 0.08 }),
			done = s("action_jump_land.mp3", 1.12, 0.79, { range = 200, boom = true }),
		},
		ScrapOrbit = {
			cast = s("swoosh.wav", 0.8, 0.67, { range = 120 }),
			hit = s("clickfast.wav", 0.48, 1.33, { range = 80, vary = 0.1 }),
		},
		PlateRipper = {
			cast = s("swoosh.wav", 0.8, 0.57, { range = 140 }),
			hit = s("clickfast.wav", 0.64, 0.84, { range = 100, vary = 0.1 }),
		},
		RepelWave = {
			cast = s("action_jump_land.mp3", 1.12, 0.69, { range = 180, boom = true }),
			hit = s("action_jump_land.mp3", 0.8, 0.61, { range = 110, vary = 0.08 }),
		},
		IronMaelstrom = {
			super = s("action_jump_land.mp3", 1.2, 0.33, { range = 300, boom = true }),
			hit = s("clickfast.wav", 0.72, 0.47, { range = 120, vary = 0.06 }),
			done = s("action_jump_land.mp3", 1.2, 0.31, { range = 300, boom = true }),
		},
		-- Mimic (2026-11-21; own clips since 2026-11-22, build.py build_moves): a stretchy metal boing, a liquid pour,
		-- a digital scan, a slap and a skin crackle, a blade's shlink and a hammer's clang, a mirror ringing up and
		-- shattering, a struck-mirror ring, the giant's chrome roar and splash
		QuicksilverJab = {
			cast = s("swoosh.wav", 0.51, 1.63, { range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.45, 1.33, { range = 80, vary = 0.1 }),
		},
		LiquidSlide = {
			cast = s("swoosh.wav", 0.8, 0.62, { range = 140 }),
			hit = s("action_jump_land.mp3", 0.64, 1.42, { range = 90, vary = 0.08 }),
		},
		RobotGuise = {
			cast = s("electronicpingshort.wav", 0.72, 0.77, { range = 120 }),
			hit = s("electronicpingshort.wav", 0.48, 1.17, { range = 80, vary = 0.1 }),
		},
		MaterialSkin = {
			cast = s("action_jump_land.mp3", 0.8, 1.21, { range = 140 }),
			hit = s("clickfast.wav", 0.64, 0.72, { range = 100, vary = 0.08 }),
			done = s("clickfast.wav", 0.8, 0.58, { range = 140 }),
		},
		BladeArms = {
			cast = s("swoosh.wav", 0.8, 1.12, { range = 140 }),
			hit = s("clickfast.wav", 0.72, 1.36, { range = 110, vary = 0.08 }),
		},
		MirrorDouble = {
			cast = s("electronicpingshort.wav", 0.8, 0.91, { range = 140 }),
			hit = s("clickfast.wav", 0.72, 1.52, { range = 110, vary = 0.1 }),
		},
		EchoShot = {
			cast = s("electronicpingshort.wav", 0.72, 1.44, { range = 140 }),
			hit = s("action_jump_land.mp3", 0.72, 1.08, { range = 110, vary = 0.08 }),
		},
		GrandMimicry = {
			super = s("action_falling.mp3", 1.2, 0.57, { range = 300, boom = true }),
			hit = s("clickfast.wav", 0.72, 0.51, { range = 120, vary = 0.06 }),
			done = s("action_jump_land.mp3", 1.2, 0.47, { range = 300, boom = true }),
		},
		-- Energy (2026-11-21; own clips since 2026-11-22, build.py build_moves). Was: each move played another recording until its own
		-- recordings are mixed (Tasks.md): a plasma flick, a kinetic thoom, a drinking hum and its release, a charged
		-- pitch and its detonation, a lance's whine, a hex shield's click, a flare, the nova's roar and collapse
		KineticBolt = {
			cast = s("clickfast.wav", 0.56, 1.57, { range = 90, vary = 0.1 }),
			hit = s("clickfast.wav", 0.48, 1.29, { range = 80, vary = 0.1 }),
		},
		PulseBound = {
			cast = s("swoosh.wav", 0.88, 0.91, { range = 140 }),
			hit = s("action_jump_land.mp3", 0.72, 1.07, { range = 100, vary = 0.08 }),
		},
		KineticSink = {
			cast = s("electronicpingshort.wav", 0.72, 0.53, { range = 140 }),
			hit = s("clickfast.wav", 0.64, 0.81, { range = 90, vary = 0.08 }),
			done = s("action_jump_land.mp3", 1.12, 0.87, { range = 200, boom = true }),
		},
		PrimedPitch = {
			cast = s("electronicpingshort.wav", 0.72, 1.17, { range = 120 }),
			hit = s("action_jump_land.mp3", 0.8, 0.73, { range = 110, vary = 0.08 }),
			done = s("action_jump_land.mp3", 1.12, 0.67, { range = 220, boom = true }),
		},
		EnergyLance = {
			cast = s("swoosh.wav", 0.8, 1.33, { range = 140 }),
			hit = s("clickfast.wav", 0.64, 1.19, { range = 100, vary = 0.1 }),
		},
		HexBarrier = {
			cast = s("swoosh.wav", 0.72, 1.11, { range = 120 }),
			hit = s("clickfast.wav", 0.56, 1.43, { range = 90, vary = 0.1 }),
		},
		BurnBright = {
			cast = s("swoosh.wav", 0.8, 1.23, { range = 120 }),
			hit = s("clickfast.wav", 0.56, 1.61, { range = 80, vary = 0.1 }),
		},
		GoNova = {
			super = s("action_jump_land.mp3", 1.2, 0.41, { range = 300, boom = true }),
			hit = s("clickfast.wav", 0.72, 0.83, { range = 120, vary = 0.06 }),
			done = s("action_jump_land.mp3", 1.2, 0.43, { range = 300, boom = true }),
		},
		-- Gale (2026-11-23). Own wind clips (Lane B, World atlas; AudioClips Gale*): a flicked dart of air, a jet's roar, a
		-- cyclone's whirl, a rising rush, a wall of air, the vacuum's suck and its thump, a breeze, the funnel's howl
		GustDart = {
			cast = s("swoosh.wav", 0.56, 1.6, { range = 90, vary = 0.1, clip = "GaleGustDart_cast" }),
			hit = s("swoosh.wav", 0.48, 1.5, { range = 80, vary = 0.1, clip = "GaleGustDart_hit" }),
		},
		JetStream = {
			cast = s("swoosh.wav", 0.88, 0.9, { range = 140, clip = "GaleJetStream_cast" }),
			hit = s("swoosh.wav", 0.64, 1.1, { range = 100, vary = 0.08, clip = "GaleJetStream_hit" }),
		},
		CalmEye = {
			cast = s("swoosh.wav", 0.8, 0.8, { range = 140, clip = "GaleCyclone_cast" }),
			hit = s("swoosh.wav", 0.56, 1.3, { range = 90, vary = 0.08, clip = "GaleCyclone_hit" }),
		},
		Updraft = {
			cast = s("swoosh.wav", 0.8, 1.2, { range = 140, clip = "GaleUpdraft_cast" }),
			hit = s("swoosh.wav", 0.64, 1, { range = 100, vary = 0.08, clip = "GaleUpdraft_hit" }),
		},
		PressureFront = {
			cast = s("swoosh.wav", 0.8, 1, { range = 140, clip = "GalePressureWall_cast" }),
			hit = s(
				"action_jump_land.mp3",
				0.72,
				1.2,
				{ range = 110, vary = 0.08, clip = "GalePressureWall_hit" }
			),
		},
		LowPressure = {
			cast = s("swoosh.wav", 0.72, 0.7, { range = 140, clip = "GaleVacuum_cast" }),
			hit = s("clickfast.wav", 0.56, 0.9, { range = 90, vary = 0.08, clip = "GaleVacuum_hit" }),
			done = s(
				"action_jump_land.mp3",
				1.12,
				0.8,
				{ range = 200, boom = true, clip = "GaleVacuum_hit", clipPitch = 0.82 }
			),
		},
		FairWind = {
			cast = s("swoosh.wav", 0.72, 1.3, { range = 120, clip = "GaleTailwind_cast" }),
			hit = s(
				"swoosh.wav",
				0.48,
				1.4,
				{ range = 80, vary = 0.1, clip = "GaleTailwind_cast", clipPitch = 0.82 }
			),
		},
		HowlingFunnel = {
			super = s(
				"action_falling.mp3",
				1.2,
				0.45,
				{ range = 300, boom = true, clip = "GaleTornado_super" }
			),
			hit = s("swoosh.wav", 0.72, 0.8, { range = 120, vary = 0.06, clip = "GaleTornado_hit" }),
			done = s(
				"action_jump_land.mp3",
				1.2,
				0.42,
				{ range = 300, boom = true, clip = "GaleTornado_hit", clipPitch = 0.82 }
			),
		},
		-- the original eleven paths' supers (the distinctness pass, 2026-11-21): each its own sound, a boom that
		-- ducks the city for its big beat; each its own recording since 2026-11-23 ("S_<super>", EL 888).
		ThunderDrop = { -- the thunderclap
			super = s(
				"action_jump_land.mp3",
				0.75,
				0.38,
				{ range = 260, clip = "S_ThunderDrop", boom = true }
			),
		},
		BlizzardDome = { -- the ice cracking shut
			super = s("clickfast.wav", 0.75, 0.42, { range = 260, clip = "S_BlizzardDome", boom = true }),
		},
		Sunfall = { -- the sun's roar
			super = s("action_jump_land.mp3", 0.75, 0.78, { range = 260, clip = "S_Sunfall", boom = true }),
		},
		Overgrowth = { -- the ground splitting
			super = s(
				"action_jump_land.mp3",
				0.75,
				0.62,
				{ range = 260, clip = "S_Overgrowth", boom = true }
			),
		},
		Tsunami = { -- the wave breaking
			super = s("impact_water.mp3", 0.75, 0.62, { range = 260, clip = "S_Tsunami", boom = true }),
		},
		MeteorLeap = { -- the meteor landing
			super = s("action_jump_land.mp3", 0.75, 0.4, { range = 260, clip = "S_MeteorLeap", boom = true }),
		},
		HeavenfallBeam = { -- the beam from the sky
			super = s("swoosh.wav", 0.75, 0.84, { range = 260, clip = "S_HeavenfallBeam", boom = true }),
		},
		SiegeMode = { -- the plates locking down
			super = s("action_jump_land.mp3", 0.75, 0.36, { range = 260, clip = "S_SiegeMode", boom = true }),
		},
		PsychicStorm = { -- the storm's hum
			super = s("swoosh.wav", 0.75, 0.7, { range = 260, clip = "S_PsychicStorm", boom = true }),
		},
		Dawnburst = { -- the dawn's swell
			super = s("swoosh.wav", 0.75, 0.8, { range = 260, clip = "S_Dawnburst", boom = true }),
		},
		HeavenSplitter = { -- the cut through the sky
			super = s("swoosh.wav", 0.75, 0.74, { range = 260, clip = "S_HeavenSplitter", boom = true }),
		},
	},

	-- per-tier gear chimes (pitch rises with the tier; Legendary and Mythic play a second chime 0.25 s later)
	tierPitch = { 1.15, 1.25, 1.35, 1.5, 1.65, 1.8 }, -- (tone pass: was 1.2 to 2.35, a toy glockenspiel at the top)

	-- the three loops (spec: city patrol day and night, boss theme, victory sting): our own music (art/audio/music.py,
	-- the CC0 Meta piano and synth), loops a whole number of bars long
	music = {
		patrolDay = { asset = 0, volume = 0.35, clip = "patrolDay" },
		patrolNight = { asset = 0, volume = 0.32, clip = "patrolNight" },
		boss = { asset = 0, volume = 0.45, clip = "boss" },
		victory = { asset = 0, volume = 0.5, sting = true, clip = "victory" },
		-- the context loops (first-30, nate 2026-11-20: "Music should change according to context"; our own, from
		-- art/audio/music.py in the Music atlas): Shared.MusicPlan picks one by what is going on
		combat = { asset = 0, volume = 0.4, clip = "combat" },
		mission = { asset = 0, volume = 0.34, clip = "mission" },
		chase = { asset = 0, volume = 0.42, clip = "chase" },
		ceremony = { asset = 0, volume = 0.36, clip = "ceremony" },
		deep = { asset = 0, volume = 0.36, clip = "deep" },
		hq = { asset = 0, volume = 0.3, clip = "hq" },
		-- (gaps125, launch completeness: calm background music) Roblox's licensed music library (creator APMOfficial,
		-- usable in every experience at no cost): calm, cinematic underscores for the open city by district and by
		-- night, fuller but still restrained ones for missions, street fights, bosses, the Deep and the HQ and menu.
		-- Each plays whole and loops (clip = false: no atlas region); Shared.MusicPlan.library picks them over our own
		-- loops while Config.Audio.musicContext.library is on. The prologue, its fanfare and the victory sting stay ours.
		-- Picked by title, length and style from the library's listing: nate to listen in Studio (Tasks 4239) and swap
		-- any id in one line. `name` is the track as the library lists it.
		cityDowntown = {
			asset = 90180179204518,
			volume = 0.3,
			clip = false,
			name = "Glimmer of Hope Underscore",
		},
		cityUptown = { asset = 131938745900279, volume = 0.3, clip = false, name = "Air of Peace Underscore" },
		cityOldTown = {
			asset = 77929278545072,
			volume = 0.3,
			clip = false,
			name = "Sentimental Warmth Underscore",
		},
		cityDocks = {
			asset = 70629643434537,
			volume = 0.3,
			clip = false,
			name = "A Hopeful Light - Underscore",
		},
		cityOutskirts = { asset = 1848017039, volume = 0.28, clip = false, name = "Morning Breeze Main" },
		cityPark = { asset = 9038197447, volume = 0.28, clip = false, name = "Peaceful Meadow" },
		cityNight = {
			asset = 104915103172874,
			volume = 0.28,
			clip = false,
			name = "Soft Tranquility Underscore",
		},
		libMission = {
			asset = 131160962200520,
			volume = 0.32,
			clip = false,
			name = "Heroic Moment Underscore Ambient + Melody",
		},
		libCombat = {
			asset = 104407356234835,
			volume = 0.34,
			clip = false,
			name = "Glowing Tension Underscore Ambient + Melody",
		},
		libBoss = { asset = 9038610285, volume = 0.38, clip = false, name = "A Heroic Legend Underscore" },
		libDeep = {
			asset = 130415207409346,
			volume = 0.3,
			clip = false,
			name = "Into The Unknown AMBIENT MIX",
		},
		libHq = { asset = 1837629600, volume = 0.28, clip = false, name = "Inspire Me" },
		fade = 1.5, -- seconds to crossfade
		duck = 0.6, -- music volume while the boss horn or a voice line plays (ducks 40%)
		bossRange = 600, -- the boss theme plays within this many studs of a live boss
	},

	-- which loop plays when (Shared.MusicPlan; first-30, nate 2026-11-20: "Music should change according to context")
	musicContext = {
		menu = "hq", -- the creator and the main menu
		-- the prologue's beats: the Ceremony's proud fanfare, then the chase from the Spark to the subway, the
		-- subway fight, the rescue's tension and the fanfare again under the title card
		opening = {
			ceremony = "ceremony",
			scan = "ceremony",
			run = "chase",
			spark = "chase",
			leap = "chase",
			chase = "chase",
			suit = "chase",
			descend = "chase",
			tunnel = "chase",
			fight = "combat",
			swarm = "combat",
			rescue = "mission",
			title = "ceremony",
		},
		scene = "mission", -- a cutscene in the city or a mission
		hq = "hq",
		deep = "deep",
		mission = "mission",
		combat = "combat",
		-- (gaps125) the library music (Config.Audio.music city*/lib* rows; Shared.MusicPlan.library): in the open city
		-- each district has its own calm piece by day and one quiet piece at night; these loops' places take the
		-- library's piece. Off: our own loops everywhere, as before.
		library = true,
		city = {
			Downtown = "cityDowntown",
			Uptown = "cityUptown",
			OldTown = "cityOldTown",
			Docks = "cityDocks",
			Outskirts = "cityOutskirts",
			Park = "cityPark",
		},
		cityNight = "cityNight",
		-- (gaps133, nate: "maybe the game should have music for different context. like ambient and battle"): the
		-- library's fight and boss pieces were calm underscores, so a fight sounded like the city. Fights and bosses
		-- play our own orchestral battle loops again (combat: driving strings and drums; boss: the villain motif in the
		-- low brass); the calm library pieces stay for the city, missions, the Deep and the HQ. libCombat and libBoss
		-- stay listed, one line each to bring back.
		libraryFor = {
			mission = "libMission",
			deep = "libDeep",
			hq = "libHq",
		},
		combatHold = 8, -- seconds the fight loop stays after the last hit dealt or taken
		combatNear = 20, -- or this long while a robot is within enemyRange
		enemyRange = 45,
	},

	-- voice packs: 6 lines each (Config.Shop.voiceSounds holds the ids); which event plays which line
	voice = {
		lines = { "super", "rescue", "incidentClear", "levelUp", "downed", "emote" },
		-- (gaps134, nate: "im not a fan of the medic voiceline when you get downed"): the Downed line never plays (the
		-- heartbeat and grey edge stay); kept in `lines` so each pack's ids keep their places
		off = { downed = true },
		gap = 2.5, -- at most one line every 2.5 s per hero
		range = 90, -- other heroes' lines are heard this close
	},

	haptics = {
		swingReady = 0.25, -- the perfect window (the mobility rework, 2026-12-25)
		swingPerfect = 0.45,
		takedown = 0.55,
		rageFull = 0.45,
		land = 0.35,
		super = 0.6,
		clash = 0.8,
		downed = 0.5,
		bossPhase = 0.5,
		collapse = 0.4,
		shatter = 0.6,
		perfectBlock = 0.4,
		throwLand = 0.45,
	},

	pool = 24, -- 3D sounds alive at once (the oldest is reused)

	-- the mix (AudioController): sub-groups inside Effects by row kind, a gentle bus compressor so big stacks never
	-- clip, the side-chain duck under big booms, how near a 3D sound is full volume, and a repeat guard
	mix = {
		groups = { "Combat", "World", "Ui", "Ambience" },
		compressor = { threshold = -14, ratio = 3, attack = 0.005, release = 0.15, makeup = 2 },
		-- (gaps156, "more ferocious") the Combat group's colour: a low shelf up (dB), mids a touch up, and light grit
		-- (tone pass, 2026-12-25) heavier again: more low end, the hiss off the top, a little more grit
		combatFx = { low = 7, mid = 1.5, high = -2, distortion = 0.16 },
		-- the split second of quiet before the biggest: a row with `hush` drops every other sound to `to` for that many
		-- seconds, then lands
		hush = { to = 0.12 },
		-- big moments lower the city bed and the music for `time` seconds (to `to` of their level)
		duck = {
			to = 0.45,
			time = 0.9,
			ids = {
				"super",
				"collapse",
				"clash",
				"bossPhase",
				"sonicBoom",
				"pound",
				"grenadeBoom",
				"wallSmash",
				"throwLand",
			},
		},
		near = { default = 10, big = 28, bigRange = 200 }, -- RollOffMinDistance: rows with range >= bigRange are big
		gap = 0.035, -- the same row starts at most once in this many seconds (a hail of hits stays a hail, not a buzz)
		-- which group a row plays in: juice ids listed here, else Combat for Hits clips, World for World, Ui for Ui
		ui = {
			"ui",
			"skillRank",
			"levelUp",
			"gearDrop",
			"purchase",
			"photo",
			"contractDone",
			"badgeEarned",
			"collectFind",
		},
	},
	-- the city's ambient bed (AudioController.beds): the district's loop where the camera is (Config.Life.sounds.bed),
	-- the rooftop wind mixed in by height, silent underwater; beds crossfade over `fade` seconds
	bed = { fade = 3, roofLow = 60, roofHigh = 260, every = 1, maxY = 1200 }, -- maxY: the pockets and HQs float above
	-- movement sounds (Fx.MoveAudio): the sonic boom when speed first passes boomSpeed (then not again for
	-- `boomGap` s or until below `boomReset`); the Super Speed rush from runFrom to runFull studs/s
	move = {
		boomSpeed = 95,
		boomReset = 70,
		boomGap = 4,
		runFrom = 40,
		runFull = 100,
		runVolume = 0.45,
		boomShake = { 0.25, 0.5 },
	},
}

-- the orchestral stingers (2026-11-22, Lane B; nate: "need better sounds badly", "MORE ORCHESTRA"): these reward and
-- story moments play the music's own orchestra (art/audio/music.py STINGS, regions "orch_<row>" in the Music atlas)
-- instead of the Ui atlas's piano phrases
Audio.orchestral = {
	"levelUp",
	"bossDefeated",
	"incidentClear",
	"rescue",
	"mentorReward",
	"badgeEarned",
	"boardReward",
	"contestWin",
	"passTier",
	"questVillain",
	"questEncore",
	"bossIntro",
	"bossStagger",
}
for _, key in Audio.orchestral do
	local row = Audio.sounds[key]
	if row and not row.clip then
		row.clip = "orch_" .. key
	end
end

-- The tone pass (nate 2026-12-24: "kiddish ... the sound effects"; 2026-12-25). No new recordings can be uploaded from
-- here, so the toy sounds are swapped for heavier recordings we already have, or played lower, with a low layer under
-- them (AudioController.playSpec: `layers`, each its own row). Bright chimes, sparkles, page flips, coin pings, springs,
-- squeaks and boings are gone; a reward is struck metal over a low hit, with the orchestra under the big ones.
--   clip    another recording; pitch    its playback speed (1 = as recorded); volume    in place of the row's own
--   under   the low layer's name in `low`; hush    seconds of quiet before it (mix.hush)
Audio.tone = {
	low = {
		clang = { clip = "clank", clipPitch = 0.55, volume = 0.5 },
		thud = { clip = "heavy", clipPitch = 0.6, volume = 0.6 },
		boom = { clip = "superLand", clipPitch = 0.7, volume = 0.55 },
		stone = { clip = "crater", clipPitch = 0.75, volume = 0.45 },
		rubble = { clip = "collapse", clipPitch = 0.85, volume = 0.5 },
	},
	rows = {
		-- rewards: the orchestra lower, over a struck plate and a low boom
		levelUp = { pitch = 0.84, under = { "boom", "clang" } },
		incidentClear = { pitch = 0.88, under = { "boom", "clang" } },
		bossDefeated = { pitch = 0.88, under = { "rubble", "boom" }, hush = 0.14 },
		rescue = { pitch = 0.88 },
		mentorReward = { pitch = 0.86, under = { "thud" } },
		badgeEarned = { pitch = 0.86, under = { "clang" } },
		boardReward = { pitch = 0.86, under = { "clang" } },
		contestWin = { pitch = 0.86, under = { "clang" } },
		passTier = { pitch = 0.86, under = { "clang" } },
		questVillain = { pitch = 0.86, under = { "boom" } },
		questEncore = { pitch = 0.86, under = { "boom" } },
		questFinale = { pitch = 0.8, under = { "rubble", "clang" }, hush = 0.1 },
		questDone = { pitch = 0.82, under = { "boom" } },
		questRetry = { pitch = 0.78 },
		-- struck metal and concrete where a chime, a coin ping, a page flip or a sparkle was
		contractDone = { clip = "feelPoleCatch", pitch = 0.55, volume = 0.6, under = { "thud" } },
		questStep = { clip = "clank", pitch = 0.5, volume = 0.6, under = { "thud" } },
		questAccept = { clip = "grab", pitch = 0.7, volume = 0.6, under = { "clang" } },
		dailyClaim = { clip = "W_tower_hit", pitch = 0.6, volume = 0.6, under = { "thud" } },
		dailyQuest = { clip = "W_shield_hit", pitch = 0.6, volume = 0.6 },
		passClaim = { clip = "clank", pitch = 0.6, volume = 0.45 },
		collectFind = { clip = "feelPoleCatch", pitch = 0.75, volume = 0.45 },
		roguePage = { clip = "block", pitch = 0.6, volume = 0.6 },
		purchase = { pitch = 0.72, under = { "clang" } },
		skillRank = { clip = "W_shield_hit", pitch = 0.8, volume = 0.45 },
		gearDrop = { pitch = 0.85, under = { "clang" } },
		combo = { pitch = 0.74, under = { "thud" } },
		welcomeBack = { pitch = 0.8 },
		contestCall = { pitch = 0.8 },
		lorePage = { pitch = 0.75 },
		collectNear = { pitch = 0.6 },
		loreNear = { pitch = 0.6 },
		pvpFlag = { pitch = 0.7, under = { "thud" } },
		moveTrain = { pitch = 0.8, under = { "thud" } },
		fastTravel = { pitch = 0.85 },
		-- the fight
		crit = { pitch = 0.7, under = { "stone" } },
		perfectBlock = { pitch = 0.62, under = { "thud" } },
		chargeFull = { pitch = 0.62 },
		clash = { pitch = 0.85, under = { "rubble" }, hush = 0.1 },
		rally = { pitch = 0.75 },
		aimLock = { pitch = 0.8 },
		spotted = { pitch = 0.7 },
		ghostRun = { pitch = 0.75 },
		defeat = { pitch = 0.8 },
		wreckPop = { pitch = 0.72 },
		throwLand = { pitch = 0.88 },
		wallSmash = { pitch = 0.88 },
		superLand = { pitch = 0.88 },
		-- moving: a landing hits the street, nothing springs or squeaks
		land = { pitch = 0.86 },
		bounce = { clip = "land", pitch = 0.75, volume = 0.6 },
		feelBounce = { clip = "crater", pitch = 0.9, volume = 0.7 },
		feelBouncePerfect = { clip = "pound", pitch = 1, volume = 0.75 },
		feelPoleCatch = { pitch = 0.8 },
		trialCount = { pitch = 0.65 },
		trialGo = { pitch = 0.65, under = { "thud" } },
		trialGate = { pitch = 0.65 },
		trialFinish = { pitch = 0.84 },
		trialRecord = { pitch = 0.84, under = { "boom" } },
		-- menus: low and short
		ui = { pitch = 0.62, volume = 0.26 },
		radio = { pitch = 0.85 },
		guideInsider = { pitch = 0.7 },
		guideFake = { pitch = 0.7 },
	},
	impact = {
		hit = { pitch = 0.86 },
		heavy = { pitch = 0.84 },
		clank = { pitch = 0.78 },
		stamp = { clip = "clank", pitch = 0.6, volume = 0.6 },
		tell = { pitch = 0.75 },
		bounce = { pitch = 0.8 },
	},
	-- power moves whose own recording was a cartoon (a squeak, a boing, a pop, a scribble, cardboard)
	moves = {
		PanelPop = {
			cast = { clip = "iceShatter", pitch = 0.7 },
			hit = { clip = "shatter", pitch = 0.72 },
		},
		UnrealStep = { cast = { clip = "cloak", pitch = 0.8 } },
		RubberReality = {
			cast = { clip = "freezeSolid", pitch = 0.5 },
			hit = { clip = "wallSmash", pitch = 1.15 },
		},
		FlipPanel = { cast = { clip = "castCharge", pitch = 0.6 }, hit = { clip = "crater", pitch = 0.85 } },
		SketchDrop = {
			cast = { clip = "carryLift", pitch = 0.6 },
			hit = { clip = "robotCrash", pitch = 0.75 },
		},
		WhatIfDouble = {
			cast = { clip = "cloak", pitch = 0.65 },
			hit = { clip = "grenadeBoom", pitch = 0.9 },
		},
		QuicksilverJab = {
			cast = { clip = "robotSwing", pitch = 0.9 },
			hit = { clip = "robotBounce", pitch = 0.75 },
		},
	},
	-- everything else that lands or swings, a shade lower than it was recorded: more body, no zing
	weaponPitch = { cast = 0.9, hit = 0.84 },
	pathPitch = { cast = 0.92, hit = 0.86, super = 0.86, charge = 0.85, done = 0.88 },
	superHush = 0.09, -- a super's own big sound waits in the quiet this long
}

-- each row's recorded clip is named after its key unless it says otherwise (the paths: "<Path>_<moment>")
for key, row in Audio.sounds do
	row.clip = row.clip or key
end
for key, row in Audio.impact do
	row.clip = row.clip or key
end
-- every other path move's own cast and hit (EL 888, Lane B 2026-11-23; art/audio/build.py build_path_moves, the Moves
-- atlas): its path's cast and hit rows (their volume, pitch and range) playing the move's own recordings
local MoveSounds = if script
	then require((script :: any).Parent.MoveSounds)
	else (require :: any)("./MoveSounds")
for id, path in MoveSounds.moves do
	local p = Audio.paths[path]
	if p and not Audio.moves[id] then
		local rows = {}
		for _, moment in { "cast", "hit" } do
			if p[moment] then
				local row = table.clone(p[moment])
				row.clip = nil
				rows[moment] = row
			end
		end
		Audio.moves[id] = rows
	end
end
for id, rows in Audio.moves do
	for moment, row in rows do
		row.clip = row.clip or (id .. "_" .. moment)
	end
end
for path, rows in Audio.paths do
	for moment, row in rows do
		row.clip = row.clip or (path .. "_" .. moment)
	end
end

-- the tone pass's rows (Audio.tone), last, over the names above
local function toned(row: any, t: any)
	if not row or not t then
		return
	end
	row.clip = t.clip or row.clip
	row.volume = t.volume or row.volume
	row.clipPitch = (row.clipPitch or 1) * (t.pitch or 1)
	row.hush = t.hush or row.hush
	if t.under then
		row.layers = {}
		for _, name in t.under do
			local low = table.clone(Audio.tone.low[name])
			low.range = row.range
			table.insert(row.layers, low)
		end
	end
end
for key, t in Audio.tone.rows do
	toned(Audio.sounds[key], t)
end
for key, t in Audio.tone.impact do
	toned(Audio.impact[key], t)
end
for _, rows in Audio.weapons do
	for moment, row in rows do
		row.clipPitch = (row.clipPitch or 1) * (Audio.tone.weaponPitch[moment] or 1)
	end
end
for _, list in { Audio.paths, Audio.moves } do
	for id, rows in list :: any do
		local own = if list == Audio.moves then Audio.tone.moves[id] else nil
		for moment, row in rows do
			if own and own[moment] then
				toned(row, own[moment])
			else
				row.clipPitch = (row.clipPitch or 1) * (Audio.tone.pathPitch[moment] or 1)
			end
			if moment == "super" and list == Audio.moves then
				row.hush = Audio.tone.superHush
			end
		end
	end
end

return Audio
