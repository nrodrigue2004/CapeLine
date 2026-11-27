-- Stealth (nate, 2026-11-21: "Should we add any stealth mechanics?", picked Mix: "Light stealth for everyone
-- (robot sight cones, sneak takedowns) and Rogue gets extra cloak and decoy tools"). Rules in Shared.StealthRules,
-- robot awareness in Shared.EnemySim, the server in StealthService, the device in StealthClient, StealthHud and
-- StealthFx. Every number is a starting value to tune.
-- * A hero is "quiet" while sneaking or cloaked and not loud (no cast, throw or hit in the last loud.time s).
--   Robots never notice a quiet hero by distance: they have to SEE it (a cone in front, shortened by the dark, by
--   shade and by sneaking, blocked by buildings) or HEAR it (combat noise, landings, explosions). A loud hero is
--   noticed by distance as before (Config.Enemies aggro), so combat flow never slows down.
-- * Awareness per robot: unaware -> suspicious ("?" over its head, it turns and walks to look) -> alerted ("!",
--   it calls the robots near it). Suspicion fills while it sees a quiet hero and drains when it does not.
-- * Sneak takedown: an unaware robot from behind or from above, in reach: a prompt, then a short cinematic beat
--   that one-shots normal robots and takes a big chunk off elites; never mini-bosses or bosses.
-- * Rogue (class-wide perk "Shadowcraft", every Rogue path): a cloak (key 4) and lure decoys; the Opening passive
--   crits from stealth and a Rogue's takedown hits elites harder.
return {
	-- the keys (InputController; Settings binds Sneak and Cloak). Gamepad: hold the left stick click (padHold s) to
	-- sneak; hold it again while sneaking as a Rogue to cloak (a tap stays the power/weapon swap). Touch: SNEAK and
	-- CLOAK in the top row, the takedown prompt is a big button
	keys = { sneak = "CapsLock", cloak = "Four", takedown = "B", padHold = 0.35 },

	sneak = {
		speed = 0.55, -- of the run speed (MoveController scale "sneak", HeroService speed hook)
		sight = 0.55, -- robots see a sneaking hero this much less far
		hush = 0.35, -- noises a sneaking hero makes (landings) carry this much as far
		groundOnly = true, -- no sneaking while flying, gliding or swimming (cloaked fliers are still quiet)
		-- (polish pass 35) the server's own check (the client tells it "sneaking" and its move mode): a sneaking hero is
		-- quiet only while its flat speed over the last paceWindow s is at most pace x its own walk speed (the sneak's,
		-- with its buffs) + paceFlat. Faster (a hacked walk, flying low with the mode faked) it is noticed by distance
		-- like a loud hero; it is never stood up or pulled back. NATE TO TUNE
		pace = 1.4,
		paceFlat = 2,
		paceWindow = 0.5,
	},

	loud = {
		time = 2.5, -- after a cast, throw or hit, a hero is loud (noticed by distance) this long
	},

	sight = {
		range = 70, -- the cone's reach in daylight for a standing hero (a robot's own cfg.sight overrides it)
		halfAngle = 55, -- degrees either side of where the robot faces
		upAngle = 35, -- robots do not look up: a hero more than this far above the eye line is unseen (rooftops)
		eye = 2.6, -- eye height over the robot's centre
		chest = 2.5, -- where on the hero the robot looks (over the feet's centre)
		peripheral = 0.3, -- inside this share of the range, a hero beside or behind is still sensed, slowly
		peripheralRate = 0.25,
		touch = 4.5, -- this close, any robot notices a sneaking (not cloaked) hero at once
		rate = 0.7, -- suspicion a second from a hero at the cone's edge
		rateNear = 3.2, -- and from one right in front of it
		coverStep = 3, -- studs between cover samples along the sight line (height map, pocket boxes; walls are 4 thick)
		coverSlack = 0.6,
	},

	dark = {
		night = 0.4, -- at full night the cone is this much shorter (WorldClock: dusk and dawn half of it)
		shade = 0.6, -- a hero standing in shade (a building between it and the sun, a roof overhead, a quiet
		-- route's shadow pool) is seen this much less far
		sunSteps = { 3, 7, 12, 18 }, -- studs toward the sun the shade test looks
		sunElev = 40, -- degrees: the sun's height for the shade test when Lighting has none
	},

	awareness = {
		suspicious = 0.35, -- suspicion that shows "?" and turns the robot to look
		alerted = 1, -- suspicion that shows "!" and starts the fight
		decay = 0.3, -- suspicion lost a second while it sees nothing
		hold = 4, -- a suspicious robot looks round this long after it last saw something
		search = 0.6, -- a robot that lost its target is left this suspicious (searching)
		investigate = 0.5, -- of its speed while it walks to look
		reach = 5, -- it stops this close to the spot it is looking at
		turn = 220, -- degrees a second it turns to look
		call = 45, -- an alerted robot calls the robots this close (they are alerted to the same hero)
		lose = 1.6, -- of the aggro range: a robot chasing a cloaked hero this far loses it
		-- (polish pass 35) a "?" raised from unaware lasts at least this long before what the robot sees alerts it
		-- (pass 27's phone rule: 0.45 s to see it, the meter's ui.sendEvery 0.2 s, a step to cover). A noise inside
		-- noise.alert, a robot already searching and a lure skip it. NATE TO TUNE
		grace = 0.75,
	},

	noise = {
		cast = 60, -- studs a cast, a throw or a hit carries (a loud hero is noticed by distance anyway)
		landing = 35, -- a hard landing (a sneaking hero's carries hush as far)
		explosion = 90, -- a robot blown up, a slam
		takedown = 16, -- a takedown's thud: robots this close turn to look ("?"), never alerted by it
		alert = 0.45, -- inside this share of a noise's radius it alerts outright (not a takedown's)
	},

	takedown = {
		range = 7, -- studs from the hero to the robot
		behind = 75, -- degrees either side of straight behind the robot
		above = 5, -- a hero at least this high over the robot (dropping from a roof or a ledge) may take it down
		aboveRange = 14, -- the reach when from above
		eliteShare = 0.4, -- of an elite's max health
		rogueEliteShare = 0.55, -- a Rogue's takedown (the Opening passive)
		stun = 1.4, -- seconds an elite that lives through it reels
		beat = 0.52, -- seconds between the press and the blow (the camera beat; StealthAnim.blowAt)
		hitStop = 0.14,
		cooldown = 1.2,
		slack = 4, -- studs of lag the server allows over the reach
	},

	-- the Rogue's class-wide perk (Classes.Rogue; every Rogue path has it, the 8 abilities a path stay as they are)
	rogue = {
		perk = "Shadowcraft",
		cloak = {
			time = 6, -- seconds invisible (breaks on any attack, throw or takedown blow, and on taking a hit)
			pvpTime = 3, -- for a hero flagged for PvP
			cooldown = 28,
			sight = 0.08, -- robots see a cloaked hero this much as far (bump range only)
			bump = 5, -- this close a robot bumps into a cloaked hero (it turns, "?")
			shimmer = 40, -- a flagged hero sees a cloaked flagged enemy as a clear shimmer within this range
			alphaSelf = 0.55, -- how see-through the cloaked hero is drawn (LocalTransparencyModifier)
			alphaAlly = 0.5, -- to squadmates
			alphaNear = 0.6, -- to a flagged enemy inside shimmer
			alphaFar = 0.9, -- to a flagged enemy past it
			alphaOther = 0.82, -- to everyone else (they are not fighting it)
		},
		lure = 120, -- a Rogue's decoys draw robots this far (past every street robot's aggro; "?", they go to look)
	},

	-- the quiet routes (optional, never required): a mission step with `quiet = id` (Config.Story) has shadow pools
	-- along the route beside its list's points; finishing that step with nobody in the party spotted pays a bonus
	quiet = {
		bonus = { credits = 150, renown = 40 },
		routes = {
			-- Safehouse: past the old security line's four sentries, in the alcoves behind each one, wall side
			gauntlet = {
				list = "turrets",
				push = 8,
				back = -9,
				r = 11,
				text = "QUIET ROUTE: slip past the sentries unseen",
			},
			-- The Line: the plant's alarm boxes, in the wall shadow beside each box
			alarms = {
				list = "alarms",
				push = -9,
				back = 8,
				r = 12,
				text = "QUIET ROUTE: cut the alarms unseen",
			},
		},
	},

	hint = {
		range = 45, -- the first unaware robot this close (in view) shows the one-time hint (once a session)
		time = 7,
	},

	ui = {
		sendEvery = 0.2, -- StealthState to a sneaking or watched hero
		cones = 4, -- the nearest unaware robots whose sight cones show while sneaking
		coneRange = 60,
	},
}
