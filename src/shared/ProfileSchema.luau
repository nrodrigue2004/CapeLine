--!strict
-- ProfileSchema: the saved profile (spec: Data model and save rules > Profile, Character, Piece record).
-- Pure, so Lune tests defaults, migrations, repair of bad data and the size budget (60 KB target).
--   default() -> a new profile with one character
--   load(raw) -> migrate an old save to VERSION and repair it (never errors on bad data)
--   clientView(profile) -> what the owner's client sees (Profile.Sync)
-- Every save change bumps VERSION and adds a function to MIGRATIONS[newVersion].
-- Arrays never hold nil (DataStores store JSON): empty equipment and style slots are 0.

local Config = if script
	then require(script.Parent.Parent:WaitForChild("Config"))
	else (require :: any)("../config")
local PromoRules = if script
	then require(script.Parent:WaitForChild("PromoRules"))
	else (require :: any)("./PromoRules")
local RivalRules = if script -- the rivals met (2026-12-18: additive, no version bump; repair fills and cleans it)
	then require(script.Parent:WaitForChild("RivalRules"))
	else (require :: any)("./RivalRules")
local TrialMath = if script -- the mobility time trials' save (v22, 2026-11-23)
	then require(script.Parent:WaitForChild("TrialMath"))
	else (require :: any)("./TrialMath")
local JobRules = if script
	then require(script.Parent:WaitForChild("JobRules"))
	else (require :: any)("./JobRules")

local ProfileSchema = {}

-- The level cap a saved level is repaired to (Config.Stats.levelCap, 50 since 2026-11-17). A save from the
-- 40 cap is already in range, so raising the cap needs no migration.
ProfileSchema.LEVEL_CAP = Config.Stats.levelCap

ProfileSchema.VERSION = 23
ProfileSchema.BOSSES = 7 -- #Config.Boss.order (a test checks they match; 6 since bosses-3, 2026-11-20; 7 with Doctor Drizzle, 2026-11-22)
ProfileSchema.SLOTS = 8
ProfileSchema.STYLE_WORDS = 16 -- 512 bits
ProfileSchema.SMALL_WORDS = 4 -- 128 bits for emotes, titles
-- 2026-11-26 (Lane B): the Rogues File gets 8 words (256 bits) of its own: its 128 were full (the villains' 64 to
-- 119 and the milestones' 120 to 127). fill() pads an older save's 4 words to 8 and keeps every bit, so no
-- migration step is needed
ProfileSchema.ROGUE_WORDS = 8
-- the seen scenes (Config.Cinema bits): their own 8 words, 256 bits, since save v12 (2026-11-18: 0 to 127 were
-- full); a v11 save's 4 words keep every bit and pad with 0
ProfileSchema.SEEN_WORDS = 8
ProfileSchema.PIECE_WORDS = 48 -- 1,536 bits: creator pieces unlocked (M9; 32 since the 2026-11-16 creator plan, 40 since the
-- 2026-11-17 classic clothes and faces, 48 since the 2026-11-21 look-alike pieces; repair pads an older save with 0)
ProfileSchema.LOOK_WORDS = 32 -- a 128-byte look record (LookCodec v2; an 8-word v1 record pads with 0 and still reads)
ProfileSchema.WEAPON_WORDS = 2 -- 64 bits: weapons owned (Config.Weapons ids)
-- a weapon's saved state: mastery points, style, finish, main, trim and glow colour, glow strength, emblem, trail
ProfileSchema.WEAPON_FIELDS =
	{ "mastery", "style", "finish", "main", "trim", "glow", "glowLevel", "emblem", "trail" }

-- The archetypes, the 27 paths (Config.Classes, Config.Abilities.sets) and the mobilities (Config.Move.mobility).
-- The Shapeshifter is fifth and its Size path (id Colossus) last (2026-11-21), so every older index keeps its place.
ProfileSchema.ARCHETYPES = { "Elemental", "Rogue", "Powerhouse", "Mystic", "Shapeshifter" }
ProfileSchema.PATHS = {
	"Volt",
	"Frost",
	"Fire",
	"Earth",
	"Tide",
	"Blade",
	"Gunslinger",
	"Gadgeteer",
	"Shadow",
	"Titan",
	"Martial",
	"Juggernaut",
	"Beast",
	"Pulse",
	"Mind",
	"Spirit",
	"Light",
	"Colossus",
	"Nature", -- the Elemental's sixth path (2026-11-21), last so no saved index moves: no migration
	"Time", -- the Mystic's fifth path (2026-11-21), last for the same reason: no migration
	"Dark", -- the Mystic's sixth path (2026-11-21), last for the same reason: no migration
	"Sound", -- the Elemental's seventh path (2026-11-21), last for the same reason: no migration
	"Morph", -- the Shapeshifter's second path (2026-11-21), last for the same reason: no migration
	"Reality", -- the Mystic's seventh path (2026-11-21), last for the same reason: no migration
	"Magnet", -- Magnetism, the Elemental's eighth path (2026-11-21), last for the same reason: no migration
	"Mimic", -- the Shapeshifter's third path (2026-11-21), last for the same reason: no migration
	"Energy", -- the Elemental's ninth path (2026-11-21, the 27th after Mimic), last for the same reason: no migration
	"Gale", -- the Elemental's tenth path (2026-11-23, the 28th; Hero Pass season 2's free path), last too: no migration
}
-- each path's archetype, from Config.Classes (a Colossus hero is a Shapeshifter since save v17)
local PATH_ARCH = {}
for _, arch in ProfileSchema.ARCHETYPES do
	for _, path in Config.Classes[arch].paths do
		PATH_ARCH[path] = arch
	end
end
ProfileSchema.PATH_ARCH = PATH_ARCH
ProfileSchema.MOBILITIES = { "flight", "speed", "leap", "acrobat", "swing" }
local RENAMED = { Bruiser = "Powerhouse", Blaster = "Elemental", Speedster = "Rogue", Controller = "Mystic" }

local function words(n: number): { number }
	local t = table.create(n, 0)
	return t
end

-- Bitsets as arrays of 32-bit numbers
local Bits = {}
ProfileSchema.Bits = Bits

function Bits.get(w: { number }, i: number): boolean
	local word = w[i // 32 + 1]
	return word ~= nil and bit32.btest(word, bit32.lshift(1, i % 32))
end

function Bits.set(w: { number }, i: number, on: boolean?)
	local k = i // 32 + 1
	if w[k] == nil then
		return
	end
	local mask = bit32.lshift(1, i % 32)
	w[k] = if on == false then bit32.band(w[k], bit32.bnot(mask)) else bit32.bor(w[k], mask)
end

function Bits.list(w: { number }): { number }
	local out = {}
	for k, word in w do
		if word ~= 0 then
			for b = 0, 31 do
				if bit32.btest(word, bit32.lshift(1, b)) then
					table.insert(out, (k - 1) * 32 + b)
				end
			end
		end
	end
	return out
end

function ProfileSchema.deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value :: any do
		out[k] = ProfileSchema.deepCopy(v)
	end
	return out :: any
end

function ProfileSchema.newLoadout(): { [string]: any }
	return { set = "Volt", basic = "ZapBolt", skills = { "ChainLightning", "DashStrike" }, super = nil }
end

function ProfileSchema.newCharacter(side: string?, classId: string?): { [string]: any }
	return {
		side = side or "hero",
		classId = classId or "Elemental",
		-- the Scout and HQ Operator jobs (Everything Left 492, Shared.JobRules): pick, progress, ops slots, ops seed
		jobs = JobRules.default(Config),
		level = 1,
		xp = 0,
		bonusPoints = 0, -- story Skill Points from Act 1 choices (M7)
		ranks = { ZapBolt = 1, ChainLightning = 1, DashStrike = 1 },
		mods = {},
		loadouts = { ProfileSchema.newLoadout(), ProfileSchema.newLoadout() },
		loadoutIndex = 1,
		fxStyle = "Comic",
		-- eye beams (2026-11-21, Shared.EyeBeams; additive, no version bump: repair fills and cleans it): where the
		-- beam and ray powers fire from, 0 the hands, 1 the eyes (a look only)
		beamFrom = 0,
		equipment = words(ProfileSchema.SLOTS), -- piece ids, 0 = empty
		shown = words(ProfileSchema.SLOTS), -- style shown over the slot, 0 = the worn piece's own
		-- the creator (M9): look is a 32-byte LookCodec record (all 0 = the default look); looks are the saved
		-- looks on the HQ mannequins (up to 4); titleId and nounId name the hero ("Storm Falcon"); created is 1
		-- once the creator's Done was pressed; startSet is the creator's starting set (Volt or Blade)
		look = words(ProfileSchema.LOOK_WORDS),
		looks = {},
		titleId = 0,
		nounId = 0,
		created = 0,
		startSet = "Volt", -- the main path (nate 2026-11-16: archetype, path, mobility)
		mobility = "flight", -- swapped free at any safehouse
		-- side-content (save v14, 2026-11-19): each mobility's trained rank (Config.Move.mobilityOrder; 0 = none,
		-- up to #Config.Move.ranks.costs; Shared.MoveRanks): earned with level and Credits, kept when you swap
		mobRanks = { 0, 0, 0, 0, 0 },
		-- the mobility upgrade rework (save v16, nate 2026-11-20): the move picked at each pick's choice ranks (3 and 5:
		-- Config.Move.choices; 0 none, 1 or 2; Shared.MoveRanks.slotOf), kept when you swap picks
		mobMoves = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
		weapon = 0, -- the carried weapon (Config.Weapons id), 0 = Bare Fists
		pathChanged = 0, -- 1 once the free archetype or path change (before level 10) is used
		-- lore step 2: how the Spark woke (Config.Creator.origins index, 0 = not picked yet; picked in the
		-- creator, changed there free); a title and one look piece, never a stat
		origin = 0,
		tint = 0, -- an owned effect colour (Config.Shop.tints), 0 = the set's own
		landing = 0, -- an owned landing pose (emote bit 20 to 31), 0 = none
		fame = 0,
		rep = { 0, 0, 0 },
		hq = { level = 1, trophies = {}, droneAt = 0 }, -- droneAt: os.time() of the last leave (offline drones)
		legacy = 0,
		-- story (M7): act: the act the hero is on (WP11: StoryPlan.currentAct, 1 while Act 2 is coming soon);
		-- opening 1 once the playable disaster is done; missions: first clears across every act (bit n - 1,
		-- Config.Story.saveRoom.missions bits); choices: option picked per story choice (0 = not yet; one slot
		-- per Config.Story.choices entry, Act 1's 3 today); pinned: 0 the story, else the side quest chain
		-- tracked (its Config.SideQuests bit); perks: story perks (bit 1 the Echo Drone; key NullEcho)
		story = {
			act = 1,
			flags = words(ProfileSchema.SMALL_WORDS),
			choices = table.create(#Config.Story.choices, 0),
			opening = 0,
			missions = 0,
			pinned = 0,
			perks = 0,
			heroic = 0, -- Heroic replays cleared (save v20; bit n - 1 like missions; Shared.HeroicRules)
		},
		-- side quests (lore step 10, Shared.SideQuestPlan): at[chain id] = the current step of a chain in
		-- progress; done = chains finished (bit = the chain's Config.SideQuests bit); retired = the 8 arcs before
		-- step 10 this hero finished (bit n - 1); owed = Credits for finished steps of arcs left in progress,
		-- paid once with the retired arcs' unlocks (settled = 1 after)
		sq = { at = {}, done = words(ProfileSchema.SMALL_WORDS), retired = 0, owed = 0, settled = 1 },
		contracts = {},
		lastSafehouse = 0, -- 0 = none yet: the home safehouse (Config.World.safehouse.homeSafehouse)
		beacons = 0, -- fast-travel beacons discovered, a 24-bit mask (bit id - 1)
		safehouses = 0, -- safehouses visited, a 24-bit mask (respawn choices)
		respecAt = 0, -- os.time() when respec is free again
		secondWindAt = 0,
		-- Hero MMO features (H4 on): tfWeek = the week number (TaskForcePlan.week) of each task force's last
		-- clear, for the weekly double Renown
		mmo = {
			tfWeek = { 0, 0, 0, 0 },
			-- H5: the current nemesis (seed 0 = not made yet), banes = seeds of the ones you beat (titles,
			-- the newest 8), cores = Nemesis Cores (a collection item), heads = trophies for the HQ wall
			nemesis = { seed = 0, rank = 1, traits = 0, met = 0, intel = 0, readyAt = 0 },
			-- (2026-12-18) the rivals met: rivals[id] = { rank, met, wins } (Config.Rivals, Shared.RivalRules)
			rivals = {},
			banes = {},
			cores = 0,
			heads = 0,
			-- H6: mentor = index in Config.Mentors.list (0 = not picked), mentorSeen = panel moment bits,
			-- mentorParts = quest parts finished per mentor, mentorCount = the open part's goal counts,
			-- mentorLook = the mentor whose look you wear (0 = none)
			mentor = 0,
			mentorSeen = 0,
			mentorParts = { 0, 0, 0, 0 },
			mentorCount = { 0, 0 },
			mentorLook = 0,
			-- H7: the title shown under your name (0 = your origin's; Shared.BadgeRules ids)
			title = 0,
			aura = 0, -- the accolade aura and plate trim worn (Config.Badges.groups index; 0 = none)
			trim = 0, -- (H8: 100 + n a Hero Pass trim, Config.Pass.trims)
			-- H8: the travel style worn per mobility (Config.Move.mobilityOrder; slot 1 to 6, 0 = plain)
			travel = { 0, 0, 0, 0, 0 },
		},
	}
end

function ProfileSchema.default(): { [string]: any }
	return {
		version = ProfileSchema.VERSION,
		stash = {},
		nextPieceId = 1,
		styles = words(ProfileSchema.STYLE_WORDS),
		emotes = words(ProfileSchema.SMALL_WORDS),
		titles = words(ProfileSchema.SMALL_WORDS),
		rogues = words(ProfileSchema.ROGUE_WORDS),
		-- the Rogues File's pages (Shared.RoguesFile): [bit as text] = { first UTC day, times beaten, level
		-- first beaten at }; added 2026-11-18 without a version bump (repair fills and cleans it)
		roguesLog = {},
		frames = words(ProfileSchema.SMALL_WORDS), -- Photo Mode frames (M7 quest rewards, M11)
		props = words(ProfileSchema.SMALL_WORDS), -- HQ props (M7 quest rewards, M9)
		currency = { credits = 0, banked = 0, dust = 0 },
		pity = { epic = 0, legendary = 0, mythic = 0 }, -- mythic: defeated bosses in a row with no Mythic (v21)
		characters = { ProfileSchema.newCharacter() },
		active = 1,
		purchases = { passes = {}, receipts = {}, slots = 0, tints = 0 }, -- slots, tints: a bit per slot or tint
		pieces = words(ProfileSchema.PIECE_WORDS), -- creator pieces unlocked (CreatorRules ids)
		-- weapons (2026-11-16 creator plan): owned for the account (Rack, creator pick or Robux for the Exotic
		-- ones); weapons[id as text] = the WEAPON_FIELDS numbers (mastery and the weapon's look)
		weaponsOwned = words(ProfileSchema.WEAPON_WORDS),
		weapons = {},
		legends = {}, -- the Hall of Legends: retired heroes' statues (HqRules.retire)
		bosses = { 0, 0, 0, 0, 0, 0, 0 }, -- best world boss reward tier per boss (Config.Boss.order): 1 joined, 2, 3 MVP
		shop = { starterSeen = 0 }, -- the starter pack offer was shown (once)
		settings = {}, -- M10: { [key id] = number } (SettingsRules.clean fills and fixes it on load)
		mutes = {}, -- M10: muted user ids (the mute list), at most Config.Settings.maxMutes
		-- M12 analytics: the furthest Opening funnel step logged (the onboarding funnel counts once per
		-- account), the first join (os.time) and whether the day-1 return was logged; WP4: mmo, the Hero MMO
		-- firsts already logged (bits, AnalyticsSchema.FUNNELS.MMO), and fav, the favorite prompt was shown
		-- Audit 2026-11-18: onboardReach, the Opening steps reached (bits; a step reached early waits there
		-- until the steps before it are logged), and the Combat and Story lifetime funnels the same way
		-- (combat / story: steps logged in order, *Reach: reached bits; Shared.AnalyticsSchema gates)
		analytics = {
			onboard = 0,
			onboardReach = 0,
			firstSeen = 0,
			d1 = 0,
			mmo = 0,
			fav = 0,
			combat = 0,
			combatReach = 0,
			story = 0,
			storyReach = 0,
		},
		-- the studio-wide FunnelKit's numbers (FunnelKit.blank(): sessions, furthest stage, times, play time);
		-- server only, never in the client view
		funnel = { sessions = 0, stage = 0, firstAt = 0, lastAt = 0, sessionAt = 0, hopAt = 0, played = 0 },
		-- the UTC day's contract count (day, contractsDone: rollDay); since save v13 (WP1, Shared.DailyRules) the
		-- account's login streak (streak, best, last = the last UTC day counted, graceAt = the day the weekly
		-- grace was last used, owed = the streak number whose reward waits for CLAIM, titles = daily title bits)
		-- and today's daily quests (qday = their UTC day, quests = 3 Config.Daily ids, "" = none, have = counts,
		-- paid = slot bits paid, bonus = 1 once the all-done bonus paid)
		daily = {
			day = 0,
			contractsDone = 0,
			streak = 0,
			best = 0,
			last = 0,
			graceAt = 0,
			owed = 0,
			titles = 0,
			qday = 0,
			quests = { "", "", "" },
			have = { 0, 0, 0 },
			paid = 0,
			bonus = 0,
		},
		seen = words(ProfileSchema.SEEN_WORDS),
		stats = {
			playSeconds = 0,
			bossesJoined = 0,
			rescues = 0,
			wins = 0,
			kills = 0,
			drops = 0,
			contracts = 0,
			mvps = 0,
			doubleAt = 0, -- lore step 9: playSeconds at this account's last Your double event (0 never)
			bountyWeek = 0, -- list-combat: the weekly seed of the last boss bounty paid (Config.Boss.bounty)
			newsWeek = 0, -- list-combat: the weekly seed this account last heard "this week's city" for
		},
		guard = { kicks = 0, reviewed = 0 }, -- M8: safety kicks on this account (review queue after 2); never a ban
		-- Hero MMO features on the account (H7): badges = 256 badge bits, counts = the counters badges read
		-- (kills by kind, blocks, throws, ...), collect = 128 collection item bits, scanner = the HQ Scanner
		-- bought (1), contest = contest wins and the last win (os.time; a win at most once an hour)
		mmo = {
			badges = words(8),
			counts = {},
			collect = words(4),
			scanner = 0,
			contest = { wins = 0, lastWin = 0 },
			travel = words(2), -- H8: travel styles owned from the shop and the pass (Config.TravelStyles ids; 2 words since v19)
		},
		-- H8: the Hero Pass (Shared.PassRules): season, xp, paid = the season's paid track (from a receipt),
		-- claimed = tier bits per track, day = the last daily first-win bonus (UTC day), titles and trims =
		-- pass looks kept forever (Config.Pass.titles / trims); paths = the Hero Pass power paths claimed from a free
		-- tier (bit = the path's place in PATHS - 1; Gale, season 2, 2026-11-23), kept forever. Added without a version
		-- bump: repair fills and cleans it (like promo)
		pass = {
			season = 0,
			xp = 0,
			paid = false,
			claimed = { free = words(2), paid = words(2) },
			day = 0,
			titles = words(1),
			trims = words(1),
			paths = words(2),
		},
		-- H8: this week's episode: week (PassRules.week), steps = done bits, counts per step, intro = the week
		-- whose panels were shown
		episode = { week = 0, steps = 0, counts = { 0, 0, 0, 0 }, intro = 0 },
		-- WP10: the group-join piece (group = 1 once paid) and the creator codes claimed ([CODE] = UTC day),
		-- account-wide (Shared.PromoRules); added 2026-11-18 without a version bump (repair fills and cleans it)
		promo = { group = 0, codes = {} },
		-- Everything Left 487 (2026-11-22, no version bump: repair fills and cleans it): the weekly villain plot
		-- (Shared.PlotRules): week, your points on each side (v Vigil, s Syndicate), got = effort paid bits, the
		-- stages each side reached while you played (vSeen, sSeen) and the stages paid (vPaid, sPaid)
		plot = { week = 0, v = 0, s = 0, got = 0, vSeen = 0, sSeen = 0, vPaid = 0, sPaid = 0 },
		-- side-content (save v14, 2026-11-19): the lore pages read on this account (Config.Lore bits - 1, Shared.LorePlan)
		lore = words(2),
		-- the mobility time trials (save v22, 2026-11-23, EL 879; Shared.TrialMath, Config.Trials): per course id the
		-- all-time best and this week's best (ms), the best run's ghost (TrialMath.encode text), the medal paid today
		-- and its UTC day, and the week weekBest counts
		trials = TrialMath.blank(),
	}
end

-- MIGRATIONS[v] turns a version v - 1 save into version v. Version 0 is any save without a version.
-- Save v17 (the Shapeshifter, 2026-11-21): see MIGRATIONS[17]. Old Powerhouse paths and the moved Colossus path.
local OLD_POWERHOUSE = { Titan = true, Martial = true, Juggernaut = true, Colossus = true }
function ProfileSchema.migrateShift(p: any)
	local A = Config.Abilities
	local refund = 0
	for _, list in { p.characters, p.legends } do
		if type(list) ~= "table" then
			continue
		end
		for _, c in list do
			if type(c) ~= "table" or type(c.ranks) ~= "table" or not OLD_POWERHOUSE[c.startSet] then
				continue
			end
			local mainShift = c.startSet == "Colossus"
			local level = tonumber(c.level) or 1
			local home = if mainShift then "Shapeshifter" else "Powerhouse"
			-- skills of other archetypes this hero already had count first (they were allowed before)
			local cross = 0
			local moved = {}
			local ids = {}
			for id in c.ranks do
				table.insert(ids, id)
			end
			table.sort(ids) -- the same result every load
			for _, id in ids do
				local row = A.list[id]
				local r = tonumber(c.ranks[id]) or 0
				if row and r > 0 and row.set ~= "Weapon" and row.set ~= c.startSet then
					local arch = PATH_ARCH[row.set]
					if arch ~= home then
						if OLD_POWERHOUSE[row.set] then
							table.insert(moved, id) -- a same-class borrow before v17
						else
							cross += 1
						end
					end
				end
			end
			local dropped = {}
			for _, id in moved do
				if level >= (A.crossLevel or math.huge) and cross < (A.crossMax or 0) then
					cross += 1 -- still allowed as a cross-class skill
				else
					dropped[id] = true
				end
			end
			for id in dropped do
				local r = math.floor(tonumber(c.ranks[id]) or 0)
				for k = 1, r do
					refund += A.rankCredits[k] or 0
				end
				c.ranks[id] = nil
				if type(c.mods) == "table" then
					c.mods[id] = nil
				end
			end
			if type(c.loadouts) == "table" then
				for _, l in c.loadouts do
					if type(l) == "table" and type(l.skills) == "table" then
						local keep = {}
						for _, id in l.skills do
							if not dropped[id] then
								table.insert(keep, id)
							end
						end
						l.skills = keep
					end
				end
			end
			c.respecAt = 0 -- a free respec to rebuild around the new class
		end
	end
	if refund > 0 then
		if type(p.currency) ~= "table" then
			p.currency = { credits = 0, banked = 0, dust = 0 }
		end
		p.currency.credits = (tonumber(p.currency.credits) or 0) + refund
	end
	return refund
end

local MIGRATIONS: { [number]: (any) -> () } = {
	[1] = function(_p)
		-- the first saved version: nothing to convert; repair() fills every field
	end,
	[2] = function(p)
		-- M4: beacons and safehouses discovered start empty (repair() adds the fields); a hero who already
		-- had a last safehouse keeps it as visited
		if type(p.characters) == "table" then
			for _, c in p.characters do
				if type(c) == "table" then
					c.beacons = 0
					local last = tonumber(c.lastSafehouse) or 0
					c.safehouses = if last >= 1 and last <= 16 then 2 ^ (last - 1) else 0
				end
			end
		end
	end,
	[3] = function(p)
		-- M7: a hero who already played (level 2+ or any Renown) has done the opening and mission 1, so a
		-- returning player never replays the disaster (repair() adds the new story fields)
		if type(p.characters) == "table" then
			for _, c in p.characters do
				if type(c) == "table" and ((tonumber(c.level) or 1) >= 2 or (tonumber(c.xp) or 0) > 0) then
					if type(c.story) ~= "table" then
						c.story = {}
					end
					c.story.opening = 1
					c.story.missions = 1
				end
			end
		end
	end,
	[4] = function(_p)
		-- M9: the creator, HQ, shop and Legacy fields start empty (repair() adds them); a hero made before the
		-- creator keeps created = 0, so the creator opens once on its next join to pick a name and look
	end,
	[5] = function(_p)
		-- M10: settings become numbers per key and the mute list is saved; SettingsRules.clean turns an old
		-- settings table (textSize as a 1 to 1.6 scale, booleans) into the new one on load
	end,
	[6] = function(_p)
		-- M12: analytics (onboarding step, first join, day-1 return); repair() fills it
	end,
	[7] = function(p)
		-- archetypes (nate 2026-11-16): the 4 classes become archetypes; a Speedster keeps its speed as the
		-- Super-speed mobility, everyone else starts with Flight (repair() fills mobility and pathChanged)
		local function rename(t: any)
			if type(t) == "table" and type(t.classId) == "string" and RENAMED[t.classId] then
				if t.classId == "Speedster" and t.mobility == nil then
					t.mobility = "speed"
				end
				t.classId = RENAMED[t.classId]
			end
		end
		for _, list in { p.characters, p.legends } do
			if type(list) == "table" then
				for _, c in list do
					rename(c)
				end
			end
		end
	end,
	[8] = function(_p)
		-- the studio-wide funnels (FunnelKit): repair() fills the funnel numbers
	end,
	[9] = function(_p)
		-- the hero creator plan (2026-11-16): looks grow to 32 words (old 8-word looks still read), the piece
		-- bitset to 32 words, weapons owned and each weapon's mastery and look; repair() pads and fills them
	end,
	[10] = function(p)
		-- nate's lore, build plan step 2: every character has an origin; a hero saved before origins gets the
		-- default (Config.Creator.originDefault) and may pick another in the creator for free
		if type(p.characters) == "table" then
			for _, c in p.characters do
				if type(c) == "table" and (tonumber(c.origin) or 0) == 0 then
					c.origin = Config.Creator.originDefault
				end
			end
		end
	end,
	[11] = function(p)
		-- nate's lore, build plan step 10: the 8 side quest arcs are retired for the side quest chains. A
		-- finished arc becomes a retired bit (its unlocks are kept and set once by SideQuestPlan.settle); an
		-- arc in progress leaves Credits for its finished steps; the old quest list, pin and menu pick go.
		local R = Config.SideQuests.retired
		if type(p.characters) == "table" then
			for _, c in p.characters do
				if type(c) == "table" then
					local st = if type(c.story) == "table" then c.story else {}
					local retired, owed = 0, 0
					if type(st.quests) == "table" then
						for arc = 1, R.arcs do
							local s = tonumber(st.quests[arc]) or 0
							if s >= 4 then
								retired += 2 ^ (arc - 1)
							elseif s >= 2 then
								owed += (math.floor(s) - 1) * R.stepCredits
							end
						end
					end
					st.quests = nil
					st.menu = nil
					st.pinned = 0
					c.sq = { at = {}, retired = retired, owed = owed, settled = 0 }
				end
			end
		end
	end,
	[12] = function(p)
		-- 2026-11-18: the seen scene set gets its own 8 words (256 bits) instead of sharing SMALL_WORDS with
		-- titles and emotes: the old 4 words keep every bit (0 to 127), the new ones start at 0
		if type(p.seen) == "table" then
			local out = table.create(ProfileSchema.SEEN_WORDS, 0)
			for i = 1, ProfileSchema.SEEN_WORDS do
				local w = p.seen[i]
				if type(w) == "number" then
					out[i] = w
				end
			end
			p.seen = out
		end
	end,
	[13] = function(p)
		-- WP1 (2026-11-18): the daily login streak and daily quests join the daily block. The day's contract count
		-- is kept as it is; a returning account starts its streak at day 1 on this load (repair() fills the rest)
		local d = if type(p.daily) == "table" then p.daily else {}
		p.daily = {
			day = tonumber(d.day) or 0,
			contractsDone = tonumber(d.contractsDone) or 0,
			streak = 0,
			best = 0,
			last = 0,
			graceAt = 0,
			owed = 0,
			titles = 0,
			qday = 0,
			quests = { "", "", "" },
			have = { 0, 0, 0 },
			paid = 0,
			bonus = 0,
		}
	end,
	[14] = function(p)
		-- side-content (2026-11-19): the lore pages start unread and every mobility at rank 0 (repair() cleans both)
		p.lore = words(2)
		if type(p.characters) == "table" then
			for _, c in p.characters do
				if type(c) == "table" then
					c.mobRanks = { 0, 0, 0, 0, 0 }
				end
			end
		end
	end,
	[15] = function(p)
		-- list-combat (nate 2026-11-20: "a lot of noises going on plus the music. maybe start the music off at
		-- like a 2 and sound effects at like a 5"): saves still on the old defaults (music 7, effects 8) take the
		-- new ones; a volume a player picked is kept
		local st = p.settings
		if type(st) == "table" then
			if st.music == 7 then
				st.music = 2
			end
			if st.sfx == 8 then
				st.sfx = 5
			end
		end
	end,
	[16] = function(p)
		-- the mobility upgrade rework (nate 2026-11-20): no move picked yet at any choice rank (repair() cleans it)
		if type(p.characters) == "table" then
			for _, c in p.characters do
				if type(c) == "table" then
					c.mobMoves = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
				end
			end
		end
	end,
	[17] = function(p)
		-- the Shapeshifter (nate 2026-11-21): Colossus moves from Powerhouse to the new 5th archetype (shown as
		-- Size) and Powerhouse takes the new Beast path. A Colossus hero is a Shapeshifter now (repair() sets
		-- classId from the path). Skills borrowed between Colossus and the other Powerhouse paths were same-class
		-- borrows and now count as cross-class: those the cross-class rule no longer allows (under crossLevel, or
		-- past crossMax) are unlearned, their mods and loadout slots cleared and their Credits refunded; every
		-- hero on either side gets a free respec now (ProfileSchema.migrateShift).
		ProfileSchema.migrateShift(p)
	end,
	[18] = function(p)
		-- Act 3 (missions lane, 2026-11-22, Everything Left 304): the story's choice slots grow from 12 to 18 (the save's
		-- room from 12 to 24, Config.Story.saveRoom). Every hero's picks keep their slots; the new slots start at 0
		-- (not picked yet). repair() then clamps every slot inside the room.
		if type(p.characters) ~= "table" then
			return
		end
		for _, c in p.characters do
			local st = type(c) == "table" and c.story
			if type(st) == "table" then
				if type(st.choices) ~= "table" then
					st.choices = {}
				end
				for i = 1, #Config.Story.choices do
					if type(st.choices[i]) ~= "number" then
						st.choices[i] = 0
					end
				end
			end
		end
	end,
	[19] = function(p)
		-- Hero Pass season 2 (Lane B, 2026-11-23, Everything Left 453): travel styles past id 31 (Sea Spray and Riptide,
		-- ids 31 to 40, slots 7 and 8 a mobility). The account's owned bits grow to 2 words; repair() pads the new
		-- word with 0 and lets each hero wear slots up to the longest mobility list. Nothing owned changes.
		if type(p.mmo) == "table" and type(p.mmo.travel) == "table" and p.mmo.travel[2] == nil then
			p.mmo.travel[2] = 0
		end
	end,
	[20] = function(p)
		-- Heroic replays (missions lane, 2026-11-22; Config.Heroic.story): every hero's story gets its Heroic clear
		-- bits, none cleared yet. repair() clamps them inside the missions' room.
		if type(p.characters) ~= "table" then
			return
		end
		for _, c in p.characters do
			local st = type(c) == "table" and c.story
			if type(st) == "table" and type(st.heroic) ~= "number" then
				st.heroic = 0
			end
		end
	end,
	[21] = function(p)
		-- Mythic gear (lane-mythic, 2026-11-23, Everything Left 495): the Mythic pity counter starts at 0. Every
		-- piece already saved keeps its tier (no Mythic existed before this version).
		if type(p.pity) == "table" and type(p.pity.mythic) ~= "number" then
			p.pity.mythic = 0
		end
	end,
	[22] = function(p)
		-- the mobility time trials (missions lane, 2026-11-23, Everything Left 879; Config.Trials): every account starts
		-- with no times, no ghosts and nothing paid. repair() cleans it (TrialMath.clean).
		if type(p.trials) ~= "table" then
			p.trials = TrialMath.blank()
		end
	end,
	[23] = function(p)
		-- the Scout and HQ Operator jobs (Lane B, 2026-11-23, Everything Left 492; Config.Jobs): every hero starts with no
		-- job picked, no job XP and every ops slot empty. repair() cleans it (JobRules.repair).
		if type(p.characters) == "table" then
			for _, c in p.characters do
				if type(c) == "table" and type(c.jobs) ~= "table" then
					c.jobs = JobRules.default(Config)
				end
			end
		end
	end,
}
ProfileSchema.MIGRATIONS = MIGRATIONS

local function num(v: any, lo: number, hi: number, default: number): number
	if type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then
		return default
	end
	return math.clamp(math.floor(v), lo, hi)
end

-- Fill missing keys from a template, and replace wrong types with the template's value
local function fill(target: any, template: any)
	for k, v in template do
		local cur = target[k]
		if type(v) == "table" then
			if type(cur) ~= "table" then
				target[k] = ProfileSchema.deepCopy(v)
			elseif #v > 0 or next(v) ~= nil then
				-- arrays of numbers keep their length; maps fill recursively
				if #v > 0 and type(v[1]) == "number" then
					for i = 1, #v do
						if type(cur[i]) ~= "number" then
							cur[i] = v[i]
						end
					end
					for i = #cur, #v + 1, -1 do
						cur[i] = nil
					end
				elseif #v == 0 then
					fill(cur, v)
				end
			end
		elseif type(cur) ~= type(v) then
			target[k] = v
		end
	end
end

-- A list of whole numbers in [lo, hi], at most n long (pad: exactly n, missing ones 0)
-- the most travel style slots any mobility has (Config.TravelStyles; 8 since v19: season 2's two a mobility)
local TRAVEL_SLOTS = 6
for _, list in Config.TravelStyles.byMobility do
	TRAVEL_SLOTS = math.max(TRAVEL_SLOTS, #list)
end

local function cleanNumbers(list: any, n: number, lo: number, hi: number, pad: boolean?): { number }
	local out = {}
	if type(list) == "table" then
		for i = 1, n do
			local v = list[i]
			if type(v) == "number" and v == v and v >= lo and v <= hi then
				table.insert(out, math.floor(v))
			elseif pad then
				table.insert(out, 0)
			end
		end
	end
	if pad then
		for i = #out + 1, n do
			out[i] = 0
		end
	end
	return out
end

local function cleanPiece(p: any, maxId: number): any?
	if type(p) ~= "table" then
		return nil
	end
	local id = num(p.id, 0, 2 ^ 31, 0)
	if id <= 0 then
		return nil
	end
	local bonus = {}
	if type(p.bonus) == "table" then
		for _, b in p.bonus do
			if type(b) == "table" and #bonus < 3 then
				table.insert(bonus, { num(b[1], 1, 5, 1), num(b[2], 0, 65535, 0) })
			end
		end
	end
	return {
		id = id,
		slot = num(p.slot, 1, 8, 1),
		tier = num(p.tier, 1, 6, 1),
		ilvl = num(p.ilvl, 1, 255, 1),
		up = num(p.up, 0, 10, 0),
		main = num(p.main, 0, 65535, 0),
		bonus = bonus,
		set = num(p.set, 0, 255, 0),
		perk = num(p.perk, 0, 255, 0),
		gadget = num(p.gadget, 0, 255, 0),
		style = num(p.style, 0, 511, 0),
		retunes = num(p.retunes, 0, 255, 0),
		seed = num(p.seed, 0, 65535, 0),
	},
		math.max(maxId, id)
end

local function repair(p: any): any
	local d = ProfileSchema.default()
	-- characters are repaired one by one against a fresh character
	local chars = if type(p.characters) == "table" then p.characters else nil
	p.characters = nil
	fill(p, d)
	local cleanChars = {}
	if chars then
		for _, c in chars do
			if type(c) == "table" and #cleanChars < 4 then
				-- WP11: the choice slots as saved (fill cuts a number list to the template's length, and a
				-- newer build's later-act picks must survive)
				local savedChoices: { any } = if type(c.story) == "table"
						and type(c.story.choices) == "table"
					then table.clone(c.story.choices)
					else {}
				-- the learned ranks as saved: fill would add the template's Storm starters (ZapBolt, Chain
				-- Lightning, Dash Strike) to every hero's ranks, where on a hero of another path they counted as
				-- borrowed and cross-class skills (2026-11-21, found with the Shapeshifter's v17 checks)
				local savedRanks = if type(c.ranks) == "table" then table.clone(c.ranks) else nil
				fill(c, ProfileSchema.newCharacter())
				if savedRanks then
					c.ranks = savedRanks
				end
				c.level = num(c.level, 1, ProfileSchema.LEVEL_CAP, 1)
				c.xp = num(c.xp, 0, 2 ^ 31, 0)
				c.loadoutIndex = num(c.loadoutIndex, 1, 2, 1)
				c.lastSafehouse = num(c.lastSafehouse, 0, 24, 0)
				c.beacons = num(c.beacons, 0, 2 ^ 24 - 1, 0) -- (room for 24: 12 until the 3x map)
				c.safehouses = num(c.safehouses, 0, 2 ^ 24 - 1, 0) -- (room for 24: 16 until the 3x map)
				local st = c.story
				-- WP11: the act, mission bits and choice slots have room for later acts (additive: every older
				-- value is in range, and a newer build's later-act clears and picks are kept)
				local room = Config.Story.saveRoom
				st.act = num(st.act, 1, #Config.Story.acts, 1)
				st.opening = num(st.opening, 0, 1, 0)
				st.missions = num(st.missions, 0, 2 ^ room.missions - 1, 0)
				st.heroic = num(st.heroic, 0, 2 ^ room.missions - 1, 0)
				st.perks = num(st.perks, 0, 255, 0)
				local slots = math.max(#Config.Story.choices, math.min(#savedChoices, room.choices))
				local choices = table.create(slots, 0)
				for i = 1, slots do
					choices[i] = num(savedChoices[i], 0, 2, 0)
				end
				st.choices = choices
				st.quests, st.menu = nil, nil -- the retired arcs (lore step 10)
				-- side quests: only known chains in progress at a real step; the pin only on one of them
				local sq = c.sq
				sq.retired = num(sq.retired, 0, 2 ^ Config.SideQuests.retired.arcs - 1, 0)
				sq.owed = num(sq.owed, 0, 1e7, 0)
				sq.settled = num(sq.settled, 0, 1, 1)
				local at = {}
				for _, chain in Config.SideQuests.chains do
					local s = sq.at[chain.id]
					if
						type(s) == "number"
						and s >= 1
						and s <= #chain.steps
						and not Bits.get(sq.done, chain.bit)
					then
						at[chain.id] = math.floor(s)
					end
				end
				sq.at = at
				st.pinned = num(st.pinned, 0, ProfileSchema.SMALL_WORDS * 32 - 1, 0)
				if st.pinned > 0 then
					local tracked = false
					for _, chain in Config.SideQuests.chains do
						if chain.bit == st.pinned and at[chain.id] then
							tracked = true
						end
					end
					if not tracked then
						st.pinned = 0
					end
				end
				-- gaps129 (nate: "get rid of the anime option"): the Anime effect style is gone; a save that picked it
				-- draws in Comic
				if c.fxStyle ~= "Comic" then
					c.fxStyle = "Comic"
				end
				c.beamFrom = if c.beamFrom == 1 then 1 else 0 -- eye beams (2026-11-21): 0 hands, 1 eyes
				c.titleId = num(c.titleId, 0, 64, 0)
				c.nounId = num(c.nounId, 0, 64, 0)
				c.created = num(c.created, 0, 1, 0)
				c.legacy = num(c.legacy, 0, 255, 0)
				c.tint = num(c.tint, 0, 31, 0)
				c.landing = num(c.landing, 0, 31, 0)
				c.fame = num(c.fame, 0, 2 ^ 31, 0)
				if not table.find(ProfileSchema.PATHS, c.startSet) then
					c.startSet = "Volt"
				end
				-- the path decides the archetype (a pre-archetype Bruiser who started on Volt is an Elemental now)
				c.classId = PATH_ARCH[c.startSet]
				if not table.find(ProfileSchema.MOBILITIES, c.mobility) then
					c.mobility = "flight"
				end
				c.pathChanged = num(c.pathChanged, 0, 1, 0)
				c.mobRanks = cleanNumbers(c.mobRanks, 5, 0, #Config.Move.ranks.costs, true)
				c.mobMoves = cleanNumbers(c.mobMoves, 10, 0, 2, true)
				c.origin = num(c.origin, 0, 1e6, 0)
				if not Config.Creator.origins[c.origin] then
					c.origin = 0 -- not an origin: not picked yet
				end
				if c.origin == 0 and c.created == 1 then
					c.origin = Config.Creator.originDefault -- a made hero always has one
				end
				c.weapon = num(c.weapon, 0, 64, 0)
				c.hq.level = num(c.hq.level, 1, 6, 1)
				c.hq.droneAt = num(c.hq.droneAt, 0, 2 ^ 40, 0)
				c.hq.trophies = cleanNumbers(c.hq.trophies, 12, 1, 64)
				c.jobs = JobRules.repair(Config, c.jobs)
				c.mmo.tfWeek = cleanNumbers(c.mmo.tfWeek, 4, 0, 2 ^ 20, true)
				local nm = c.mmo.nemesis
				nm.seed = num(nm.seed, 0, 2 ^ 32, 0)
				nm.rank = num(nm.rank, 1, 5, 1)
				nm.traits = num(nm.traits, 0, 31, 0)
				nm.met = num(nm.met, 0, 255, 0)
				nm.intel = num(nm.intel, 0, 3, 0)
				nm.readyAt = num(nm.readyAt, 0, 2 ^ 40, 0)
				c.mmo.banes = cleanNumbers(c.mmo.banes, 8, 0, 2 ^ 32)
				c.mmo.rivals = RivalRules.clean(Config.Rivals, c.mmo.rivals)
				c.mmo.cores = num(c.mmo.cores, 0, 65535, 0)
				c.mmo.heads = num(c.mmo.heads, 0, 65535, 0)
				c.mmo.mentor = num(c.mmo.mentor, 0, 4, 0)
				c.mmo.mentorSeen = num(c.mmo.mentorSeen, 0, 2 ^ 16, 0)
				c.mmo.mentorParts = cleanNumbers(c.mmo.mentorParts, 4, 0, 4, true)
				c.mmo.mentorCount = cleanNumbers(c.mmo.mentorCount, 2, 0, 1000, true)
				c.mmo.mentorLook = num(c.mmo.mentorLook, 0, 4, 0)
				c.mmo.title = num(c.mmo.title, 0, 65535, 0)
				c.mmo.aura = num(c.mmo.aura, 0, 16, 0)
				c.mmo.trim = num(c.mmo.trim, 0, 131, 0)
				c.mmo.travel = cleanNumbers(c.mmo.travel, 5, 0, TRAVEL_SLOTS, true)
				local looks = {}
				for _, l in c.looks do
					if type(l) == "table" and #looks < 4 then
						table.insert(looks, cleanNumbers(l, ProfileSchema.LOOK_WORDS, 0, 2 ^ 32 - 1, true))
					end
				end
				c.looks = looks
				for id, r in c.ranks do
					if type(id) ~= "string" or type(r) ~= "number" then
						c.ranks[id] = nil
					else
						c.ranks[id] = num(r, 0, 5, 0)
					end
				end
				table.insert(cleanChars, c)
			end
		end
	end
	if #cleanChars == 0 then
		cleanChars = { ProfileSchema.newCharacter() }
	end
	p.characters = cleanChars
	p.active = num(p.active, 1, #cleanChars, 1)
	-- stash: drop malformed pieces and duplicates, cap the size
	local stash, seenIds, maxId = {}, {}, 0
	for _, raw in p.stash do
		local piece, newMax = cleanPiece(raw, maxId)
		if piece and not seenIds[piece.id] and #stash < 150 then
			seenIds[piece.id] = true
			maxId = newMax :: number
			table.insert(stash, piece)
		end
	end
	p.stash = stash
	p.nextPieceId = math.max(num(p.nextPieceId, 1, 2 ^ 31, 1), maxId + 1)
	-- equipment must point at pieces that exist, in the right slot, worn by one character only
	local worn = {}
	for _, c in p.characters do
		for slot = 1, 8 do
			local id = c.equipment[slot]
			local ok = false
			if id ~= 0 and not worn[id] then
				for _, piece in stash do
					if piece.id == id and piece.slot == slot then
						ok = true
					end
				end
			end
			if ok then
				worn[id] = true
			else
				c.equipment[slot] = 0
			end
		end
	end
	p.currency.credits = num(p.currency.credits, 0, 2 ^ 40, 0)
	p.currency.banked = num(p.currency.banked, 0, 2 ^ 40, 0)
	p.currency.dust = num(p.currency.dust, 0, 2 ^ 40, 0)
	p.pity.epic = num(p.pity.epic, 0, 1000, 0)
	p.pity.legendary = num(p.pity.legendary, 0, 1000, 0)
	p.pity.mythic = num(p.pity.mythic, 0, 1000, 0)
	p.purchases.slots = num(p.purchases.slots, 0, 2047, 0) -- bits 4 to 10: bought hero slots
	p.purchases.tints = num(p.purchases.tints, 0, 2 ^ 31, 0)
	for i = 1, ProfileSchema.BOSSES do -- an older save gets 0 for a boss added since (the Leviathan Engine)
		p.bosses[i] = num(p.bosses[i], 0, 3, 0)
	end
	p.shop.starterSeen = num(p.shop.starterSeen, 0, 1, 0)
	-- H7: badges, counters, collections
	p.mmo.badges = cleanNumbers(p.mmo.badges, 8, 0, 2 ^ 32 - 1, true)
	p.mmo.collect = cleanNumbers(p.mmo.collect, 4, 0, 2 ^ 32 - 1, true)
	local counts, nCounts = {}, 0
	for k, v in p.mmo.counts do
		if type(k) == "string" and #k <= 40 and type(v) == "number" and v == v and nCounts < 200 then
			counts[k] = math.clamp(math.floor(v), 0, 2 ^ 31)
			nCounts += 1
		end
	end
	p.mmo.counts = counts
	-- the Rogues File's log: only rows of real page bits, three whole numbers each
	local roguesLog = {}
	for k, row in p.roguesLog do
		local b = tonumber(k)
		if
			type(k) == "string"
			and b
			and b % 1 == 0
			and b >= 0
			and b < ProfileSchema.ROGUE_WORDS * 32
			and type(row) == "table"
		then
			roguesLog[tostring(b)] = {
				num(row[1], 0, 2 ^ 31, 0),
				num(row[2], 0, 65535, 0),
				num(row[3], 0, ProfileSchema.LEVEL_CAP, 0),
			}
		end
	end
	p.roguesLog = roguesLog
	p.mmo.scanner = num(p.mmo.scanner, 0, 1, 0)
	p.mmo.contest.wins = num(p.mmo.contest.wins, 0, 2 ^ 31, 0)
	p.mmo.contest.lastWin = num(p.mmo.contest.lastWin, 0, 2 ^ 40, 0)
	-- H8: travel styles, the Hero Pass, the episode
	p.mmo.travel = cleanNumbers(p.mmo.travel, 2, 0, 2 ^ 32 - 1, true)
	p.lore = cleanNumbers(p.lore, 2, 0, 2 ^ 32 - 1, true)
	local pass = p.pass
	pass.season = num(pass.season, 0, 65535, 0)
	pass.xp = num(pass.xp, 0, 2 ^ 31, 0)
	pass.paid = pass.paid == true
	pass.claimed.free = cleanNumbers(pass.claimed.free, 2, 0, 2 ^ 32 - 1, true)
	pass.claimed.paid = cleanNumbers(pass.claimed.paid, 2, 0, 2 ^ 32 - 1, true)
	pass.day = num(pass.day, 0, 2 ^ 31, 0)
	pass.titles = cleanNumbers(pass.titles, 1, 0, 2 ^ 32 - 1, true)
	pass.trims = cleanNumbers(pass.trims, 1, 0, 2 ^ 32 - 1, true)
	pass.paths = cleanNumbers(pass.paths, 2, 0, 2 ^ 32 - 1, true)
	local ep = p.episode
	ep.week = num(ep.week, 0, 2 ^ 31, 0)
	ep.steps = num(ep.steps, 0, 15, 0)
	ep.counts = cleanNumbers(ep.counts, 4, 0, 100000, true)
	ep.intro = num(ep.intro, 0, 2 ^ 31, 0)
	-- WP1: the daily streak and quests (an unknown quest id, from a config change, rolls the day's quests again)
	local dl = p.daily
	dl.day = num(dl.day, 0, 2 ^ 31, 0)
	dl.contractsDone = num(dl.contractsDone, 0, 1000, 0)
	dl.streak = num(dl.streak, 0, 1e6, 0)
	dl.best = math.max(num(dl.best, 0, 1e6, 0), dl.streak)
	dl.last = num(dl.last, 0, 2 ^ 31, 0)
	dl.graceAt = num(dl.graceAt, 0, 2 ^ 31, 0)
	dl.owed = num(dl.owed, 0, dl.streak, 0)
	dl.titles = num(dl.titles, 0, 2 ^ math.min(#Config.Daily.titles, 16) - 1, 0)
	dl.qday = num(dl.qday, 0, 2 ^ 31, 0)
	local known = {}
	for _, q in Config.Daily.quests do
		known[q.id] = q.n
	end
	local quests, have = {}, {}
	for i = 1, 3 do
		local id = dl.quests[i]
		if id ~= "" and (type(id) ~= "string" or not known[id]) then
			dl.qday = 0 -- a quest this build does not know: today's quests roll again
		end
		quests[i] = if type(id) == "string" and known[id] then id else ""
		have[i] = num(dl.have[i], 0, known[quests[i]] or 0, 0)
	end
	dl.quests, dl.have = quests, have
	dl.paid = num(dl.paid, 0, 7, 0)
	dl.bonus = num(dl.bonus, 0, 1, 0)
	p.stats.contracts = num(p.stats.contracts, 0, 2 ^ 31, 0)
	p.stats.mvps = num(p.stats.mvps, 0, 2 ^ 31, 0)
	p.stats.doubleAt = num(p.stats.doubleAt, 0, 2 ^ 40, 0)
	local receipts = {}
	for _, r in p.purchases.receipts do
		if type(r) == "string" and #r <= 64 then
			table.insert(receipts, r)
		end
	end
	p.purchases.receipts = receipts
	for k, v in p.purchases.passes do
		if type(k) ~= "string" or v ~= true then
			p.purchases.passes[k] = nil
		end
	end
	-- weapons: keys are weapon ids as text ("1" to "64"), each the WEAPON_FIELDS numbers
	local weapons = {}
	for k, v in p.weapons do
		local id = tonumber(k)
		if id and id % 1 == 0 and id >= 1 and id <= 64 and type(v) == "table" then
			local nums = cleanNumbers(v, #ProfileSchema.WEAPON_FIELDS, 0, 2 ^ 24, true)
			weapons[tostring(id)] = nums
		end
	end
	p.weapons = weapons
	local legends = {}
	for _, l in p.legends do
		if type(l) == "table" and #legends < 20 then
			table.insert(legends, {
				look = cleanNumbers(l.look, ProfileSchema.LOOK_WORDS, 0, 2 ^ 32 - 1, true),
				titleId = num(l.titleId, 0, 64, 0),
				nounId = num(l.nounId, 0, 64, 0),
				classId = if type(l.classId) == "string" then string.sub(l.classId, 1, 24) else "Elemental",
				side = if l.side == "villain" then "villain" else "hero",
				level = num(l.level, 1, ProfileSchema.LEVEL_CAP, ProfileSchema.LEVEL_CAP),
				rank = num(l.rank, 1, 255, 1),
				at = num(l.at, 0, 2 ^ 40, 0),
			})
		end
	end
	p.legends = legends
	if #p.purchases.receipts > 50 then
		local keep = {}
		for i = #p.purchases.receipts - 49, #p.purchases.receipts do
			table.insert(keep, p.purchases.receipts[i])
		end
		p.purchases.receipts = keep
	end
	p.mutes = cleanNumbers(p.mutes, 50, 1, 2 ^ 53)
	-- the seen scenes: exactly SEEN_WORDS 32-bit words (a short or broken list pads with 0, bits in place)
	p.seen = cleanNumbers(p.seen, ProfileSchema.SEEN_WORDS, 0, 2 ^ 32 - 1, true)
	local an = if type(p.analytics) == "table" then p.analytics else {}
	-- a funnel gate (Audit 2026-11-18, additive with no version bump): steps logged in order, and the reached
	-- bits, which always hold the steps logged (an older save had only the steps logged)
	local function gate(sentKey: string, reachKey: string, out: { [string]: number })
		local sent = num(an[sentKey], 0, 31, 0)
		local reach = num(an[reachKey], 0, 2 ^ 31 - 1, 0)
		out[sentKey] = sent
		out[reachKey] = bit32.bor(reach, bit32.lshift(1, sent) - 1)
	end
	p.analytics = {
		firstSeen = num(an.firstSeen, 0, 2 ^ 40, 0),
		d1 = num(an.d1, 0, 1, 0),
		mmo = num(an.mmo, 0, 2 ^ 16 - 1, 0), -- WP4 (no new save version: repair fills both)
		fav = num(an.fav, 0, 1, 0),
	}
	gate("onboard", "onboardReach", p.analytics)
	gate("combat", "combatReach", p.analytics)
	gate("story", "storyReach", p.analytics)
	local fu = if type(p.funnel) == "table" then p.funnel else {}
	p.funnel = {
		sessions = num(fu.sessions, 0, 2 ^ 31, 0),
		stage = num(fu.stage, 0, 255, 0),
		firstAt = num(fu.firstAt, 0, 2 ^ 40, 0),
		lastAt = num(fu.lastAt, 0, 2 ^ 40, 0),
		sessionAt = num(fu.sessionAt, 0, 2 ^ 40, 0),
		hopAt = num(fu.hopAt, 0, 2 ^ 40, 0),
		played = num(fu.played, 0, 2 ^ 40, 0),
	}
	p.promo = PromoRules.clean(p.promo) -- WP10 (server only, never in the client view)
	local pl = p.plot
	pl.week = num(pl.week, 0, 2 ^ 31, 0)
	pl.v = num(pl.v, 0, 2 ^ 31, 0)
	pl.s = num(pl.s, 0, 2 ^ 31, 0)
	pl.got = num(pl.got, 0, 3, 0)
	for _, k in { "vSeen", "sSeen", "vPaid", "sPaid" } do
		pl[k] = num(pl[k], 0, 9, 0)
	end
	p.trials = TrialMath.clean(Config.Trials, p.trials) -- v22: times, ghosts and the day's medal pay made safe
	p.version = ProfileSchema.VERSION
	return p
end

-- Migrate and repair. A save from a newer version (a rollback) is kept as it is, minus repairs.
function ProfileSchema.load(raw: any): { [string]: any }
	if type(raw) ~= "table" then
		return ProfileSchema.default()
	end
	local v = num(raw.version, 0, 1e6, 0)
	for step = v + 1, ProfileSchema.VERSION do
		local fn = MIGRATIONS[step]
		if fn then
			fn(raw)
		end
	end
	local p = repair(raw)
	if v > ProfileSchema.VERSION then
		p.version = v -- a newer save keeps its version, so the newer build never runs its migrations twice
	end
	return p
end

function ProfileSchema.active(profile: any): any
	return profile.characters[profile.active] or profile.characters[1]
end

-- Daily reset at 00:00 UTC
function ProfileSchema.rollDay(profile: any, now: number)
	local day = now // 86400
	if profile.daily.day ~= day then
		profile.daily.day = day
		profile.daily.contractsDone = 0
	end
end

-- Every character in short (the slot picker): side, class, level, name ids, Legacy rank
function ProfileSchema.roster(profile: any): { any }
	local out = {}
	for i, c in profile.characters do
		out[i] = {
			side = c.side,
			classId = c.classId,
			level = c.level,
			titleId = c.titleId,
			nounId = c.nounId,
			legacy = c.legacy,
			created = c.created,
			look = c.look,
			origin = c.origin,
		}
	end
	return out
end

-- The owner's client view (Profile.Sync): stash, styles, wallet, pity and the active character's gear.
-- walletOnly: just the wallet and level (most syncs: rewards and spending), merged into the last full view.
-- The piece ids the account's other heroes wear (not `char`)
function ProfileSchema.wornElsewhere(profile: any, char: any): { number }
	local out = {}
	for _, c in profile.characters do
		if c ~= char and type(c.equipment) == "table" then
			for _, id in c.equipment do
				if id ~= 0 and not table.find(out, id) then
					table.insert(out, id)
				end
			end
		end
	end
	return out
end

function ProfileSchema.clientView(profile: any, walletOnly: boolean?): { [string]: any }
	local c = ProfileSchema.active(profile)
	if walletOnly then
		return { currency = profile.currency, level = c.level, xp = c.xp }
	end
	return {
		stash = profile.stash,
		styles = Bits.list(profile.styles),
		currency = profile.currency,
		pity = profile.pity,
		equipment = c.equipment,
		-- (polish pass 7) pieces the account's other heroes wear: the stash marks them and its bulk salvage leaves them out
		wornElsewhere = ProfileSchema.wornElsewhere(profile, c),
		shown = c.shown,
		level = c.level,
		xp = c.xp,
		beacons = c.beacons,
		safehouses = c.safehouses,
		lastSafehouse = c.lastSafehouse,
		active = profile.active,
		characters = #profile.characters,
		-- M9: the creator, HQ and shops
		pieces = Bits.list(profile.pieces),
		weaponsOwned = Bits.list(profile.weaponsOwned),
		weapons = profile.weapons,
		weapon = c.weapon,
		emotes = Bits.list(profile.emotes),
		titles = Bits.list(profile.titles),
		props = Bits.list(profile.props),
		tints = profile.purchases.tints,
		slots = profile.purchases.slots,
		passes = profile.purchases.passes,
		look = c.look,
		looks = c.looks,
		titleId = c.titleId,
		nounId = c.nounId,
		created = c.created,
		opening = if type(c.story) == "table" then c.story.opening else 1, -- 0 while this hero's prologue is still to finish (MainMenu, onboarding check)
		startSet = c.startSet,
		mobility = c.mobility,
		mobRanks = c.mobRanks,
		mobMoves = c.mobMoves,
		pathChanged = c.pathChanged,
		origin = c.origin,
		tint = c.tint,
		landing = c.landing,
		legacy = c.legacy,
		hq = { level = c.hq.level, trophies = c.hq.trophies },
		legends = profile.legends,
		bosses = profile.bosses, -- list-combat: the best boss reward tiers (the Journal's GOALS)
		roster = ProfileSchema.roster(profile),
		stats = profile.stats,
		settings = profile.settings, -- M10
		mutes = profile.mutes,
		-- H8: travel styles, the Hero Pass, the episode (PassHud, TravelStyleFx, the shop)
		travelOwned = Bits.list(profile.mmo.travel),
		travel = c.mmo.travel,
		passSeason = profile.pass.season,
		passPaid = profile.pass.paid,
		-- lore step 7: the scenes seen on this save (CinemaPlan bits: a seen scene may be skipped)
		seen = Bits.list(profile.seen),
		-- v22: the time trials' best times (ms by course id; TrialHud shows them on the pads; ghosts come with a run)
		trialBest = profile.trials.best,
	}
end

return ProfileSchema
