-- Trials: the mobility time trials (nate, 2026-11-23, Everything Left 879, the rest of his movement list;
-- Shared.TrialMath holds the rules, TrialService runs them, Controllers.TrialClient and Ui.TrialHud show them).
-- One course a mobility pick, handcrafted over the city's own layout: every ring hangs over a street's middle (the
-- Downtown streets every 140 studs, Old Town's every 74), so none is ever inside a building (tests "Trials" check
-- each ring against the hub's boxes). A course is run by its own pick only, from its start pad: stand on it, tap
-- START, a countdown, then the rings in order; the last ring is the finish. The server times the run from its own
-- position samples (never the device's clock), checks the time is possible for the hero's caps, saves the best
-- run's ghost (positions at `ghost.rate` Hz) and writes the week's best to the weekly board. Medals pay a few
-- Credits, once a UTC day a course (a better medal later the same day pays the difference). Earned only: nothing
-- here is sold, and no reward is a stat. Studs and seconds. (tune)
return {
	countdown = 3, -- seconds of 3, 2, 1 before GO (stepping off the pad in it cancels the run)
	padRadius = 8, -- stand within this of a pad's middle (flat) and `padHeight` over it to START
	padHeight = 7,
	timeout = 180, -- a run still going after this many seconds ends (no time)
	sample = 10, -- the server samples the runner this often a second (ring checks and the ghost)
	cooldown = 2, -- seconds between a run ending and the next START
	-- the time is possible: the straight path through the rings at the hero's own top speed (its pick's cap with
	-- every move it has, x Config.Move.tolerance), plus `floor` seconds, never beaten; anything faster is thrown out
	plausible = { floor = 0.5 },
	-- a ghost: positions at `rate` Hz, a quarter stud apart, at most `max` samples (a longer run keeps no ghost)
	ghost = { rate = 10, quant = 0.25, max = 1800 },
	-- the weekly boards (Config.Boards' stores: Weekly_<week>, one scope a course, `prefix` .. id): a board's value is
	-- `base` minus the week's best time in milliseconds, so the highest value is the fastest (OrderedDataStore keeps
	-- the biggest first); the screen shows the top `top`
	board = { prefix = "Trial_", base = 3600000, top = 10 },
	-- Credits for a medal (bronze, silver, gold), once a UTC day a course
	reward = { 40, 80, 150 },
	medalNames = { "BRONZE", "SILVER", "GOLD" },
	-- the look: ring colours (next, later, passed), the pad, the ghost (PLACEHOLDER ART: plain neon parts)
	look = {
		next = { 255, 210, 60 },
		later = { 120, 210, 255 },
		passed = { 75, 227, 122 },
		pad = { 255, 210, 60 },
		ghost = { 140, 220, 255 },
		ringThick = 1.2,
		showAhead = 3, -- rings drawn past the next one
		padRange = 260, -- pads drawn within this of the camera
	},
	-- the courses, in board order (ids are saved: profile.trials keys, board scopes; only ever add at the end).
	-- pad { x, y, z }: the start pad's middle on the street. rings { x, y, z, r }: in order. medals: the gold, silver
	-- and bronze times in seconds (each slower than the plausible floor).
	courses = {
		{
			id = "flight",
			pick = "flight",
			name = "SKYLINE SPRINT",
			pad = { -330, 0.2, 70 },
			rings = {
				{ -330, 50, -20, 9 },
				{ -330, 110, -140, 9 },
				{ -330, 160, -280, 9 },
				{ -470, 140, -350, 9 },
				{ -610, 90, -350, 9 },
				{ -750, 50, -350, 9 },
				{ -750, 120, -210, 9 },
				{ -750, 190, -70, 9 },
				{ -610, 130, -70, 9 },
				{ -470, 40, -70, 9 },
				{ -470, 25, 20, 10 },
			},
			medals = { 17, 23, 31 },
		},
		{
			id = "speed",
			pick = "speed",
			name = "STREET DASH",
			pad = { -190, 0.2, 350 },
			rings = {
				{ -190, 9, 260, 8 },
				{ -190, 9, 120, 8 },
				{ -190, 9, -20, 8 },
				{ -190, 9, -210, 8 },
				{ -330, 9, -210, 8 },
				{ -470, 9, -210, 8 },
				{ -610, 9, -210, 8 },
				{ -610, 9, -70, 8 },
				{ -610, 9, 70, 8 },
				{ -610, 9, 210, 8 },
				{ -610, 9, 350, 8 },
				{ -470, 9, 350, 8 },
				{ -330, 10, 350, 9 },
			},
			medals = { 27, 35, 46 },
		},
		{
			id = "leap",
			pick = "leap",
			name = "ROOFTOP BOUNDS",
			pad = { -890, 0.2, 490 },
			rings = {
				{ -890, 45, 380, 10 },
				{ -890, 70, 230, 10 },
				{ -890, 55, 70, 10 },
				{ -890, 80, -80, 10 },
				{ -890, 50, -210, 10 },
				{ -750, 75, -210, 10 },
				{ -610, 55, -210, 10 },
				{ -470, 80, -210, 10 },
				{ -330, 45, -210, 11 },
			},
			medals = { 24, 32, 42 },
		},
		{
			id = "swing",
			pick = "swing",
			name = "WEB LINE",
			pad = { -750, 0.2, 490 },
			rings = {
				{ -750, 40, 420, 9 },
				{ -750, 60, 300, 9 },
				{ -750, 45, 190, 9 },
				{ -750, 65, 80, 9 },
				{ -750, 75, -30, 9 },
				{ -750, 50, -140, 9 },
				{ -750, 65, -280, 9 },
				{ -610, 55, -350, 9 },
				{ -470, 65, -350, 9 },
				{ -330, 40, -350, 10 },
			},
			medals = { 20, 27, 36 },
		},
		{
			id = "acrobat",
			pick = "acrobat",
			name = "OLD TOWN RUN",
			pad = { 174, 0.2, -660 },
			rings = {
				{ 174, 7, -590, 6 },
				{ 174, 14, -515, 6 },
				{ 174, 8, -440, 6 },
				{ 174, 16, -370, 6 },
				{ 174, 7, -300, 6 },
				{ 174, 12, -220, 6 },
				{ 248, 8, -182, 6 },
				{ 322, 16, -182, 6 },
				{ 396, 8, -182, 6 },
				{ 470, 8, -182, 7 },
			},
			medals = { 18, 24, 32 },
		},
	},
	-- the HUD's words and the server's reasons (UI words, no free text)
	lines = {
		start = "START",
		quit = "QUIT",
		retry = "AGAIN",
		board = "BOARD",
		close = "CLOSE",
		go = "GO!",
		best = "BEST",
		newBest = "NEW BEST!",
		week = "THIS WEEK",
		noTime = "--:--.-",
		forPick = "FOR %s HEROES",
		reasons = {
			pick = "This course is for another mobility pick",
			busy = "Finish what you are doing first",
			pad = "Stand on the start pad",
			wait = "Catch your breath first",
			left = "You left the pad: run cancelled",
			timeout = "Out of time: run over",
			cheat = "That run did not count",
			downed = "Run over",
			quit = "Run cancelled",
		},
	},
}
