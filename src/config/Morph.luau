-- The Morph path's forms (Shapeshifter, 2026-11-21; nate: "kinda like ant man + beast boy", the beast-boy half).
-- Pure data: Shared.MorphRules does the sums on the server (CombatService) and the device (CombatClient) alike, and
-- Fx.MorphFx draws the shells. A form is a timed shift started by a Morph move (`move`); the server keeps it
-- (HeroService.setForm: hero.form, the Form attribute every device reads, one string a player), its speed,
-- flight or swim comes from buffs the server's MoveGuard already budgets, and while it lasts the hero's basic is
-- the creature's own attack (`basic`: fields laid over the Tendril Lash row; `power` is the basic's coefficient
-- when it has no combo list; false clears a field). Every change of form, in or out, is an Adapt.
-- Shells: original stylised cartoon creatures made of a few parts each (PLACEHOLDER ART until the Blender pass),
-- at the hero's own scale. A part: { shape, size, at, rot (degrees), tone, anim }:
--   shape  Block, Ball, Cylinder or Wedge; size and at in studs at body scale 1, at from the HumanoidRootPart (its
--          centre is 3 studs over the ground; -Z is the front)
--   tone   main (the hero's Morph colour), dark (its stripes), belly (its pale underside), accent (the path's pink),
--          eye (a glowing cartoon eye), horn (old ivory)
--   anim   leg1..leg4 (a walk cycle by speed, diagonal pairs), wingL / wingR (a flap), tail (a sway), seg1..seg5 (a
--          serpent's wave down the body), arm1..arm6 (an extra arm's jab), or nil (still)
-- The hero's own body is hidden under a shell (LocalTransparencyModifier on that device only). Devices draw your own
-- form always and other players' nearest `draw[preset]` forms; the rest show the hero unchanged. No shadows, no
-- collision, no queries: a shell is welded on and costs only its parts.
return {
	-- the most parts any shell may have (tests); a phone with 8 shifters round it draws at most draw.low of them
	maxParts = 16,
	draw = { low = 4, medium = 8, high = 14 },
	-- the morph burst every device draws when a hero's form changes (Fx.MorphFx): puffs of cartoon smoke in the
	-- Morph colours, a spiral twist and a pop, seen this far away
	burst = { puffs = 6, radius = 3.2, time = 0.35, range = 220 },
	-- Many Arms: each extra arm adds one punch at `punch` to the basic combo, and a held car or robot is swung with
	-- `swing` more per arm (the world swing, CombatService.swung: hold and punch at once)
	arms = { punch = 0.35, swing = 0.18 },
	-- Prowler Shift's Claw Flurry capstone: the claw combo ends with a pouncing swipe
	flurry = 1.2,
	tones = {
		dark = 0.45, -- the main colour this far to black
		belly = 0.55, -- this far to white
		eye = { 255, 255, 235 },
		horn = { 245, 228, 190 },
	},
	forms = {
		-- the Skyhawk (Wild Wings): a round-bellied cartoon raptor with broad striped wings; flies, its basic a dive
		-- bomb onto the street below (the hero plunges and blasts: CastPlan's slam nova, the server grants the drop)
		hawk = {
			name = "Skyhawk",
			move = "WildWings",
			basic = {
				shape = "nova",
				slam = true,
				hits = false,
				cone = false,
				power = 0.9,
				radius = 8,
				cd = 1.1,
				status = "knockup",
				statusDur = 0.5,
				structDmg = 500,
			},
			shell = {
				{ "Ball", { 1.8, 1.6, 3.2 }, { 0, 0, 0 }, nil, "main" },
				{ "Ball", { 1.4, 1.2, 2.4 }, { 0, -0.35, 0.1 }, nil, "belly" },
				{ "Ball", { 1.4, 1.4, 1.4 }, { 0, 0.5, -1.9 }, nil, "main" },
				{ "Wedge", { 0.5, 0.5, 0.9 }, { 0, 0.3, -2.75 }, { 0, 180, 0 }, "horn" },
				{ "Ball", { 0.3, 0.3, 0.12 }, { -0.42, 0.72, -2.5 }, nil, "eye" },
				{ "Ball", { 0.3, 0.3, 0.12 }, { 0.42, 0.72, -2.5 }, nil, "eye" },
				{ "Block", { 4, 0.25, 1.8 }, { -2.8, 0.3, 0 }, nil, "main", "wingL" },
				{ "Block", { 4, 0.25, 1.8 }, { 2.8, 0.3, 0 }, nil, "main", "wingR" },
				{ "Block", { 1.6, 0.28, 1.5 }, { -4.9, 0.3, 0.2 }, nil, "dark", "wingL" },
				{ "Block", { 1.6, 0.28, 1.5 }, { 4.9, 0.3, 0.2 }, nil, "dark", "wingR" },
				{ "Wedge", { 1.4, 0.2, 1.6 }, { 0, 0, 2.3 }, nil, "accent", "tail" },
			},
		},
		-- the Coilfin (Wild Wings in the water): a long finned cartoon sea serpent; swims fast, its basic a coiling
		-- bite that slows
		coil = {
			name = "Coilfin",
			move = "WildWings",
			basic = {
				hits = { 0.7, 0.7, 0.9 },
				range = 15,
				cone = 100,
				status = "slow",
				slow = 0.6,
				statusDur = 1.2,
			},
			shell = {
				{ "Ball", { 1.6, 1.2, 2 }, { 0, -0.6, -2.6 }, nil, "main", "seg1" },
				{ "Wedge", { 0.2, 1, 1.6 }, { 0, 0.2, -1.8 }, nil, "accent", "seg1" },
				{ "Ball", { 0.3, 0.3, 0.12 }, { -0.5, -0.35, -3.5 }, nil, "eye", "seg1" },
				{ "Ball", { 0.3, 0.3, 0.12 }, { 0.5, -0.35, -3.5 }, nil, "eye", "seg1" },
				{ "Ball", { 1.4, 1.2, 1.6 }, { 0, -0.7, -1.2 }, nil, "main", "seg2" },
				{ "Ball", { 1.2, 1.05, 1.6 }, { 0, -0.75, 0.2 }, nil, "dark", "seg3" },
				{ "Ball", { 1.0, 0.9, 1.5 }, { 0, -0.8, 1.5 }, nil, "main", "seg4" },
				{ "Ball", { 0.8, 0.7, 1.4 }, { 0, -0.85, 2.7 }, nil, "dark", "seg5" },
				{ "Wedge", { 0.2, 1.2, 1.2 }, { 0, -0.85, 3.7 }, nil, "accent", "seg5" },
			},
		},
		-- the Prowler (Prowler Shift): a striped cartoon big cat with a long tail; faster, its basic a four-hit claw
		-- combo
		prowler = {
			name = "Prowler",
			move = "ProwlerShift",
			basic = { hits = { 0.5, 0.5, 0.5, 0.95 }, range = 10, cone = 110, cd = 0.4 },
			shell = {
				{ "Block", { 2.4, 1.8, 4.6 }, { 0, -0.9, 0 }, nil, "main" },
				{ "Block", { 2.46, 0.2, 0.4 }, { 0, 0.02, -0.7 }, nil, "dark" },
				{ "Block", { 2.46, 0.2, 0.4 }, { 0, 0.02, 0.9 }, nil, "dark" },
				{ "Ball", { 2, 1.8, 1.9 }, { 0, -0.1, -2.7 }, nil, "main" },
				{ "Ball", { 1.1, 0.7, 0.8 }, { 0, -0.5, -3.45 }, nil, "belly" },
				{ "Wedge", { 0.45, 0.75, 0.5 }, { -0.62, 0.9, -2.55 }, nil, "dark" },
				{ "Wedge", { 0.45, 0.75, 0.5 }, { 0.62, 0.9, -2.55 }, nil, "dark" },
				{ "Ball", { 0.36, 0.24, 0.12 }, { -0.45, 0.05, -3.62 }, nil, "eye" },
				{ "Ball", { 0.36, 0.24, 0.12 }, { 0.45, 0.05, -3.62 }, nil, "eye" },
				{ "Block", { 0.6, 1.6, 0.6 }, { -0.8, -2.2, -1.6 }, nil, "main", "leg1" },
				{ "Block", { 0.6, 1.6, 0.6 }, { 0.8, -2.2, -1.6 }, nil, "main", "leg2" },
				{ "Block", { 0.6, 1.6, 0.6 }, { -0.8, -2.2, 1.6 }, nil, "main", "leg3" },
				{ "Block", { 0.6, 1.6, 0.6 }, { 0.8, -2.2, 1.6 }, nil, "main", "leg4" },
				{ "Block", { 0.4, 0.4, 2.6 }, { 0, -0.1, 3.3 }, { -30, 0, 0 }, "accent", "tail" },
			},
		},
		-- the Ramhorn (Ramhorn Charge): a heavy humped cartoon beast with curled ivory horns; tougher, its basic a horn
		-- gore that throws robots and smashes walls
		ramhorn = {
			name = "Ramhorn",
			move = "RamhornCharge",
			basic = {
				hits = { 1.4 },
				range = 11,
				cone = 90,
				cd = 0.75,
				status = "knockback",
				knock = 14,
				structDmg = 400,
			},
			shell = {
				{ "Block", { 3, 2.6, 4.2 }, { 0, -0.5, 0.3 }, nil, "main" },
				{ "Ball", { 3.3, 2.5, 2.6 }, { 0, 0.3, -1.1 }, nil, "dark" },
				{ "Block", { 1.8, 1.6, 1.8 }, { 0, -0.3, -2.6 }, nil, "main" },
				{ "Block", { 1.4, 0.9, 0.8 }, { 0, -0.7, -3.5 }, nil, "belly" },
				{ "Block", { 0.55, 0.55, 2 }, { -1.15, 0.45, -2.5 }, { 0, -40, 30 }, "horn" },
				{ "Block", { 0.55, 0.55, 2 }, { 1.15, 0.45, -2.5 }, { 0, 40, -30 }, "horn" },
				{ "Block", { 0.45, 0.45, 1.3 }, { -1.85, -0.2, -2 }, { 60, 0, 0 }, "horn" },
				{ "Block", { 0.45, 0.45, 1.3 }, { 1.85, -0.2, -2 }, { 60, 0, 0 }, "horn" },
				{ "Ball", { 0.34, 0.24, 0.12 }, { -0.5, -0.05, -3.52 }, nil, "eye" },
				{ "Ball", { 0.34, 0.24, 0.12 }, { 0.5, -0.05, -3.52 }, nil, "eye" },
				{ "Block", { 0.9, 1.4, 0.9 }, { -1, -2.3, -1.3 }, nil, "dark", "leg1" },
				{ "Block", { 0.9, 1.4, 0.9 }, { 1, -2.3, -1.3 }, nil, "dark", "leg2" },
				{ "Block", { 0.9, 1.4, 0.9 }, { -1, -2.3, 1.6 }, nil, "dark", "leg3" },
				{ "Block", { 0.9, 1.4, 0.9 }, { 1, -2.3, 1.6 }, nil, "dark", "leg4" },
			},
		},
		-- the Chimera (Chimera Stampede): a giant of every form at once, the prowler's striped body and legs, the
		-- ramhorn's horns, the skyhawk's wings, the coilfin's finned tail; its basic a trampling sweep that breaks
		-- walls (the body is already scaled 3x by the server)
		chimera = {
			name = "Chimera",
			move = "ChimeraStampede",
			basic = {
				hits = { 0.9, 0.9, 1.5 },
				range = 20,
				cone = 200,
				cd = 0.55,
				status = "knockback",
				knock = 12,
				structDmg = 700,
			},
			shell = {
				{ "Block", { 2.6, 2, 4.8 }, { 0, -0.8, 0 }, nil, "main" },
				{ "Block", { 2.66, 0.22, 0.45 }, { 0, 0.22, 0.4 }, nil, "dark" },
				{ "Ball", { 2.2, 2, 2.1 }, { 0, 0, -2.8 }, nil, "main" },
				{ "Ball", { 1.2, 0.8, 0.9 }, { 0, -0.45, -3.65 }, nil, "belly" },
				{ "Block", { 0.5, 0.5, 1.8 }, { -1, 0.9, -2.6 }, { 0, -35, 30 }, "horn" },
				{ "Block", { 0.5, 0.5, 1.8 }, { 1, 0.9, -2.6 }, { 0, 35, -30 }, "horn" },
				{ "Ball", { 0.4, 0.28, 0.12 }, { -0.5, 0.1, -3.82 }, nil, "eye" },
				{ "Ball", { 0.4, 0.28, 0.12 }, { 0.5, 0.1, -3.82 }, nil, "eye" },
				{ "Block", { 3.4, 0.25, 1.6 }, { -2.8, 0.6, -0.6 }, nil, "accent", "wingL" },
				{ "Block", { 3.4, 0.25, 1.6 }, { 2.8, 0.6, -0.6 }, nil, "accent", "wingR" },
				{ "Block", { 0.7, 1.6, 0.7 }, { -0.85, -2.2, -1.7 }, nil, "main", "leg1" },
				{ "Block", { 0.7, 1.6, 0.7 }, { 0.85, -2.2, -1.7 }, nil, "main", "leg2" },
				{ "Block", { 0.7, 1.6, 0.7 }, { -0.85, -2.2, 1.7 }, nil, "main", "leg3" },
				{ "Block", { 0.7, 1.6, 0.7 }, { 0.85, -2.2, 1.7 }, nil, "main", "leg4" },
				{ "Ball", { 0.7, 0.6, 2.4 }, { 0, -0.4, 3.4 }, nil, "dark", "tail" },
				{ "Wedge", { 0.2, 1.1, 1.1 }, { 0, -0.4, 4.9 }, nil, "accent", "tail" },
			},
		},
	},
	-- Many Arms: the extra tendril arms out of the back (drawn while the arms buff is on; on top of the hero, never
	-- hiding it): one upper piece and a fist each, from the UpperTorso
	armShell = {
		{ "Block", { 0.45, 0.45, 1.8 }, { -0.9, 0.5, 0.6 }, { 0, 30, 40 }, "main", "arm1" },
		{ "Ball", { 0.75, 0.75, 0.75 }, { -1.8, 1.1, 0.1 }, nil, "accent", "arm1" },
		{ "Block", { 0.45, 0.45, 1.8 }, { 0.9, 0.5, 0.6 }, { 0, -30, -40 }, "main", "arm2" },
		{ "Ball", { 0.75, 0.75, 0.75 }, { 1.8, 1.1, 0.1 }, nil, "accent", "arm2" },
		{ "Block", { 0.45, 0.45, 1.8 }, { -0.9, -0.3, 0.6 }, { 0, 30, -30 }, "main", "arm3" },
		{ "Ball", { 0.75, 0.75, 0.75 }, { -1.8, -0.8, 0.1 }, nil, "accent", "arm3" },
		{ "Block", { 0.45, 0.45, 1.8 }, { 0.9, -0.3, 0.6 }, { 0, -30, 30 }, "main", "arm4" },
		{ "Ball", { 0.75, 0.75, 0.75 }, { 1.8, -0.8, 0.1 }, nil, "accent", "arm4" },
		{ "Block", { 0.45, 0.45, 1.6 }, { -0.5, 1.2, 0.7 }, { -30, 20, 60 }, "main", "arm5" },
		{ "Ball", { 0.7, 0.7, 0.7 }, { -1.2, 2, 0.4 }, nil, "accent", "arm5" },
		{ "Block", { 0.45, 0.45, 1.6 }, { 0.5, 1.2, 0.7 }, { -30, -20, -60 }, "main", "arm6" },
		{ "Ball", { 0.7, 0.7, 0.7 }, { 1.2, 2, 0.4 }, nil, "accent", "arm6" },
	},
}
