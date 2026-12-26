--!strict
-- SideQuestPlan: the side quest framework's rules (nate's lore, build plan step 10). Pure, so Lune checks the
-- chains, the unlocks, the save, the pay and co-op; SideQuestService builds the steps in the world.
-- * Chains (Config.SideQuests.chains) run 5 to 10 steps; each step has a goal per side (one shared table is
--   one goal for both), the last is the mini villain finale. validate() checks every chain the way the
--   missions are checked: kinds, both sides' goals and texts, unlocks reachable, rewards in range, finale,
--   lines and scenes, no free text.
-- * The save (a character's `sq`): at[chain id] = the current step (absent: not started or finished), done =
--   a bitset by chain bit, retired / owed / settled for the arcs before step 10; story.pinned is the chain
--   bit tracked (0 the story). accept starts and pins, abandon unpins (the chain waits on hold at its step:
--   steps finished are kept and the half-done one restarts), resume pins it again, advance moves on.
-- * Co-op: a group is one step of one chain shared by squadmates. Each side present has its own goal (or one
--   "both" goal for a shared step) and the group moves on when every side present has finished.
-- * Pay: a step pays a share of a contract at the hero's level (Config.SideQuests.pay); the chain's end its
--   reward share and one cosmetic or title.
-- * Free event chains (layer "event", 2026-11-23, EL 873): `event = { path, lastSeason? }` opens a chain once the Hero
--   Pass season that held that power path's free tier is over (eventOpen; Config.SideQuests.events.early opens
--   it now), `replay` lets a finished one be played again; the finale gives the path (eventPrize, never twice:
--   profile.pass.paths, no save change), and a hero who already owns it (or finished it) plays for Credits only.

local ProfileSchema = if script
	then require(script.Parent.ProfileSchema)
	else (require :: any)("./ProfileSchema")
local GearMath = if script then require(script.Parent.GearMath) else (require :: any)("./GearMath")
local ContractPlan = if script
	then require(script.Parent.ContractPlan)
	else (require :: any)("./ContractPlan")
local StoryPlan = if script then require(script.Parent.StoryPlan) else (require :: any)("./StoryPlan")

local Bits = ProfileSchema.Bits

local SideQuestPlan = {}

local function Q(Config: any): any
	return Config.SideQuests
end

---------------------------------------------------------------------------
-- Steps and goals
---------------------------------------------------------------------------

-- The step kinds: the fields each needs and how much progress it takes
local function sum(rows: any): number
	local n = 0
	for _, r in rows or {} do
		n += r[2] or 0
	end
	return n
end

SideQuestPlan.KINDS = {
	talk = {
		fields = {},
		need = function(_g)
			return 1
		end,
	},
	fight = {
		fields = { "squads" },
		need = function(g)
			return sum(g.squads)
		end,
	},
	incident = {
		fields = { "count" },
		need = function(g)
			return g.count
		end,
	},
	chase = {
		fields = { "enemy", "hops", "speed" },
		need = function(_g)
			return 1
		end,
	},
	deliver = {
		fields = { "range" },
		need = function(_g)
			return 1
		end,
	},
	fetch = {
		fields = { "range" },
		need = function(g)
			return g.count or 1
		end,
	},
	hold = {
		fields = { "seconds", "radius" },
		need = function(g)
			return g.seconds
		end,
	},
	escort = {
		fields = { "goal", "speed", "near" },
		need = function(g)
			return g.goal
		end,
	},
	carry = {
		fields = { "range" },
		need = function(_g)
			return 1
		end,
	},
	race = {
		fields = { "checkpoints", "gap", "time" },
		need = function(g)
			return g.checkpoints
		end,
	},
	reach = {
		fields = { "high", "range" },
		need = function(_g)
			return 1
		end,
	},
	find = {
		fields = { "range" },
		need = function(_g)
			return 1
		end,
	},
	photo = {
		fields = { "count", "range" },
		need = function(g)
			return g.count
		end,
	},
	beacon = {
		fields = { "seconds" },
		need = function(g)
			return g.seconds
		end,
	},
	pocket = {
		fields = { "layout", "minutes", "steps" },
		need = function(_g)
			return 1
		end,
	},
	finale = {
		fields = { "enemy", "hpMult" },
		need = function(g)
			-- lore step 11, chain 2: an encore villain lands when the first falls (two to beat)
			return if g.encore then 2 else 1
		end,
	},
} :: { [string]: { fields: { string }, need: (any) -> number } }

-- The step kinds a pocket run may use (MissionService's own; no camera beats or fakes)
SideQuestPlan.POCKET_KINDS = { defeat = true, boss = true, hold = true, reach = true, ["break"] = true }

-- A side's goal on a step ("same" on the villain's side is the hero's goal, shared)
function SideQuestPlan.goal(step: any, side: string): any?
	local key = if side == "villain" then "villain" else "hero"
	local g = step[key]
	if g == "same" then
		g = step.hero
	end
	return if type(g) == "table" then g else nil
end

-- Is the step one goal for both sides?
function SideQuestPlan.shared(step: any): boolean
	return step.villain == "same" or (step.hero ~= nil and step.hero == step.villain)
end

-- The co-op key a side works under on a step: "both" for a shared goal, else the side
function SideQuestPlan.keyFor(step: any, side: string): string
	if SideQuestPlan.shared(step) then
		return "both"
	end
	return if side == "villain" then "villain" else "hero"
end

-- A goal's text for a side
function SideQuestPlan.text(goal: any, side: string): string
	if side == "villain" and type(goal.villainText) == "string" then
		return goal.villainText
	end
	return goal.text or ""
end

-- The mini villain's name card for a step (the finale's: the chain's villain name and title), or nil.
-- phase (lore step 11, chain 2): a finale with an encore shows its first villain's own `card` in phase 1 and
-- the chain's villain (the last one standing) in phase 2.
function SideQuestPlan.card(chain: any, idx: number, phase: number?): { name: string, title: string }?
	local step = chain.steps and chain.steps[idx]
	-- (a villain-only line keeps its finale on the villain's key: lore step 11, the character lines)
	local g = step and (SideQuestPlan.goal(step, "hero") or SideQuestPlan.goal(step, "villain"))
	if not g or g.kind ~= "finale" or type(chain.villain) ~= "table" then
		return nil
	end
	if g.encore and (phase or 1) < 2 and type(g.card) == "table" then
		return { name = g.card.name, title = g.card.title }
	end
	return { name = chain.villain.name, title = chain.villain.title }
end

-- The finale's villain for a phase (1 the first, 2 the encore): { enemy, hpMult, adds }
function SideQuestPlan.finaleFoe(goal: any, phase: number): any
	if phase >= 2 and goal.encore then
		return goal.encore
	end
	return goal
end

-- Every site a chain uses (its own and its steps' `at`), each once in step order, for the map's markers
function SideQuestPlan.sites(chain: any): { string }
	local out = {}
	local function put(id: any)
		if type(id) == "string" and not table.find(out, id) then
			table.insert(out, id)
		end
	end
	put(chain.site)
	for _, step in chain.steps or {} do
		put(step.at)
	end
	return out
end

function SideQuestPlan.need(goal: any): number
	local k = SideQuestPlan.KINDS[goal.kind]
	return if k then math.max(1, k.need(goal) or 1) else 1
end

---------------------------------------------------------------------------
-- Chains
---------------------------------------------------------------------------

function SideQuestPlan.chain(Config: any, id: string): any?
	for _, c in Q(Config).chains do
		if c.id == id then
			return c
		end
	end
	return nil
end

function SideQuestPlan.byBit(Config: any, bit: number): any?
	for _, c in Q(Config).chains do
		if c.bit == bit then
			return c
		end
	end
	return nil
end

-- Dev chains show only with the Dev flag on (devOn: Studio and Config.Dev.sideQuestSample)
function SideQuestPlan.visible(chain: any, devOn: boolean): boolean
	return not chain.dev or devOn
end

-- Is this chain benched (Config.SideQuests.bench): no longer offered, though a hero on it may finish it
function SideQuestPlan.benched(Config: any, chain: any): boolean
	local B = Q(Config).bench
	return B ~= nil and B[chain.id] == true
end

-- The locked reasons a hero is never told about: the chain is simply not there for them
local HIDDEN = { side = true, origin = true, season = true, bench = true }

---------------------------------------------------------------------------
-- After a giver is gone (missions lane 2026-11-22): a chain's `gone` overlay
---------------------------------------------------------------------------
-- A chain whose giver leaves the story (The Last Partner: Lodestar, from The Core on; Config.Story.guides
-- .lodestar.gone.from) carries `gone = { who, giver, blurb?, lines?, steps = { [i] = { lines?, scene?, hero?,
-- villain? } } }`. For a hero whose story is past that point, lens() is the chain as they play it: another giver,
-- its own offer/resume/done lines, each listed step's lines and scene replaced, and goal texts swapped (a step's
-- hero/villain there give only { text }). Everything else (id, bit, kinds, sites, rewards) is the chain's own.

-- Is this chain's `gone` overlay in force for this story?
function SideQuestPlan.isGone(Config: any, chain: any, story: any?): boolean
	local G = chain and chain.gone
	if not G or type(story) ~= "table" then
		return false
	end
	local guide = Config.Story.guides[G.who]
	local from = guide and guide.gone and guide.gone.from
	if not from then
		return false
	end
	local nxt = StoryPlan.nextMission(Config, story) or (#Config.Story.missions + 1)
	return nxt >= from
end

local lensCache: { [any]: any } = {}

local function overlayGoal(goal: any, over: any): any
	if type(over) ~= "table" or type(goal) ~= "table" then
		return goal
	end
	local g = table.clone(goal)
	for k, v in over do
		g[k] = v
	end
	return g
end

-- The chain as this story plays it (the chain itself unless its `gone` overlay is in force)
function SideQuestPlan.lens(Config: any, chain: any, story: any?): any
	if not SideQuestPlan.isGone(Config, chain, story) then
		return chain
	end
	local got = lensCache[chain]
	if got then
		return got
	end
	local G = chain.gone
	local out = table.clone(chain)
	out.giver = G.giver or chain.giver
	out.blurb = G.blurb or chain.blurb
	out.lines = G.lines or chain.lines
	out.steps = {}
	for i, step in chain.steps do
		local o = G.steps and G.steps[i]
		if o then
			local st = table.clone(step)
			st.lines = o.lines or step.lines
			st.scene = o.scene or step.scene
			local hero = SideQuestPlan.goal(step, "hero")
			if o.hero then
				st.hero = overlayGoal(hero, o.hero)
			end
			if o.villain then
				st.villain = overlayGoal(SideQuestPlan.goal(step, "villain"), o.villain)
			elseif step.villain == "same" then
				st.villain = "same"
			end
			out.steps[i] = st
		else
			out.steps[i] = step
		end
	end
	out.lensed = true
	lensCache[chain] = out
	return out
end

-- Who gives this chain to this story (the `gone` overlay's giver once its first giver is gone)
function SideQuestPlan.giverOf(Config: any, chain: any, story: any?): string
	return SideQuestPlan.lens(Config, chain, story).giver
end

-- The chains a giver offers (c: the character asking, so a chain whose giver is gone is offered by its new one)
function SideQuestPlan.byGiver(Config: any, giver: string, c: any?): { any }
	local out = {}
	for _, chain in Q(Config).chains do
		local who = if c then SideQuestPlan.giverOf(Config, chain, c.story) else chain.giver
		if who == giver then
			table.insert(out, chain)
		end
	end
	return out
end

-- A character's side quest save, made if missing (Lune tests and old shapes)
function SideQuestPlan.save(c: any): any
	local sq = c.sq
	if type(sq) ~= "table" then
		sq =
			{ at = {}, done = table.create(ProfileSchema.SMALL_WORDS, 0), retired = 0, owed = 0, settled = 0 }
		c.sq = sq
	end
	return sq
end

function SideQuestPlan.isDone(c: any, chain: any): boolean
	return Bits.get(SideQuestPlan.save(c).done, chain.bit)
end

-- The current step of a chain in progress, or nil
function SideQuestPlan.stepOf(c: any, chain: any): number?
	local s = SideQuestPlan.save(c).at[chain.id]
	return if type(s) == "number" and s >= 1 and s <= #chain.steps then s else nil
end

-- The tracked chain and its step, or nil
function SideQuestPlan.pinned(Config: any, c: any): (any?, number?)
	local p = (c.story and c.story.pinned) or 0
	if p <= 0 then
		return nil, nil
	end
	local chain = SideQuestPlan.byBit(Config, p)
	local s = chain and SideQuestPlan.stepOf(c, chain)
	if not chain or not s then
		return nil, nil
	end
	return chain, s
end

-- Unlock state of a chain for a hero: "done", "active" (in progress), "open" (may be accepted) or "locked",
-- with the reason a locked one is locked ("level", "story", "after", "origin", "side", "bench": no
-- longer offered, "season": an event chain before its season is over) and its number. now: os.time() unless given (tests)
function SideQuestPlan.state(
	Config: any,
	c: any,
	chain: any,
	level: number,
	side: string,
	now: number?
): (string, string?, any)
	if SideQuestPlan.isDone(c, chain) then
		return "done", nil, nil
	end
	if SideQuestPlan.stepOf(c, chain) then
		return "active", nil, nil
	end
	if SideQuestPlan.benched(Config, chain) then
		return "locked", "bench", nil
	end
	-- a free event chain waits for its season to end (2026-11-23): n is the season that has to be over
	if chain.event and not SideQuestPlan.eventOpen(Config, chain, now) then
		return "locked", "season", SideQuestPlan.eventSeason(Config, chain)
	end
	local u = chain.unlock or {}
	if u.side and u.side ~= side then
		return "locked", "side", u.side
	end
	if u.origin and (c.origin or 0) ~= u.origin then
		return "locked", "origin", u.origin
	end
	if u.after then
		local prev = SideQuestPlan.chain(Config, u.after)
		if not prev or not SideQuestPlan.isDone(c, prev) then
			return "locked", "after", u.after
		end
	end
	if (u.story or 0) > 0 and not StoryPlan.cleared(c.story, u.story) then
		return "locked", "story", u.story
	end
	if level < (u.level or 1) then
		return "locked", "level", u.level
	end
	return "open", nil, nil
end

-- gaps122 (nate 2026-12-18: "why do all side quests tell me to play further in the story first"): a story lock
-- names the mission it waits for. Act 1 reads "mission 3 (Framed)"; a later act names itself and counts its
-- missions from 1, as the Journal's pin does. Fixed text only.
function SideQuestPlan.missionRef(Config: any, n: number): string
	local m = Config.Story.missions[n]
	if not m then
		return "the next story mission"
	end
	local act = StoryPlan.actOf(Config, n)
	if act == 1 then
		return string.format("mission %d (%s)", n, m.name)
	end
	return string.format("Act %d, mission %d (%s)", act, StoryPlan.missionIndex(Config, n), m.name)
end

-- the toast when a locked chain is pressed or its giver has nothing yet
function SideQuestPlan.storyLockText(Config: any, n: number): string
	local ref = SideQuestPlan.missionRef(Config, n)
	return "Clear " .. ref .. " first to open that side quest"
end

-- Accept a chain (from its giver, or from the Journal unless it is an NPC-only line): it starts at step 1 and
-- is tracked. Returns ok, why not and (gaps122) state's number for that reason (the mission or level it waits for).
function SideQuestPlan.accept(
	Config: any,
	c: any,
	chain: any,
	level: number,
	side: string,
	fromJournal: boolean?
): (boolean, string?, any)
	local st, why, n = SideQuestPlan.state(Config, c, chain, level, side)
	if st == "done" and SideQuestPlan.canReplay(Config, chain) then
		st = "open" -- (2026-11-23) a finished event chain is played again, for Credits only
	end
	if st ~= "open" then
		return false, why or st, n
	end
	if fromJournal and chain.unlock and chain.unlock.npc then
		return false, "npc", nil
	end
	SideQuestPlan.save(c).at[chain.id] = 1
	c.story.pinned = chain.bit
	return true, nil
end

-- Track a chain in progress again (from its giver or the Journal)
function SideQuestPlan.resume(c: any, chain: any): boolean
	if not SideQuestPlan.stepOf(c, chain) then
		return false
	end
	c.story.pinned = chain.bit
	return true
end

-- Put a chain on hold: no longer tracked, its step kept (the half-done step restarts on resume)
function SideQuestPlan.abandon(c: any, chain: any): boolean
	if not SideQuestPlan.stepOf(c, chain) then
		return false
	end
	if c.story.pinned == chain.bit then
		c.story.pinned = 0
	end
	return true
end

-- Finish the current step: "next" (another step), "done" (the chain is finished: pay it) or nil
function SideQuestPlan.advance(c: any, chain: any): string?
	local s = SideQuestPlan.stepOf(c, chain)
	if not s then
		return nil
	end
	local sq = SideQuestPlan.save(c)
	if s < #chain.steps then
		sq.at[chain.id] = s + 1
		return "next"
	end
	sq.at[chain.id] = nil
	Bits.set(sq.done, chain.bit)
	if c.story.pinned == chain.bit then
		c.story.pinned = 0
	end
	return "done"
end

-- Dev: set a chain in progress to a step (1 to #steps), started if needed
function SideQuestPlan.jump(c: any, chain: any, step: number)
	local sq = SideQuestPlan.save(c)
	Bits.set(sq.done, chain.bit, false)
	sq.at[chain.id] = math.clamp(math.floor(step), 1, #chain.steps)
	c.story.pinned = chain.bit
end

-- Dev: forget a chain (not started)
function SideQuestPlan.reset(c: any, chain: any)
	local sq = SideQuestPlan.save(c)
	sq.at[chain.id] = nil
	Bits.set(sq.done, chain.bit, false)
	if c.story.pinned == chain.bit then
		c.story.pinned = 0
	end
end

-- The Journal's rows: every visible chain with its state, step, steps and lock reason
-- (2026-11-23) owned: the power paths the account owns (PassRules.ownedPaths), so an event chain whose path is
-- owned reads as a replay; an event chain before its season stays hidden
function SideQuestPlan.journal(
	Config: any,
	c: any,
	level: number,
	side: string,
	devOn: boolean,
	owned: { [string]: boolean }?
): { any }
	local rows = {}
	for _, chain in Q(Config).chains do
		if SideQuestPlan.visible(chain, devOn) then
			local st, why, n = SideQuestPlan.state(Config, c, chain, level, side)
			-- a line for another side or origin stays hidden, and so does an event that has not begun
			if not HIDDEN[why :: string] then
				table.insert(rows, {
					bit = chain.bit,
					state = st,
					step = SideQuestPlan.stepOf(c, chain) or 0,
					steps = #chain.steps,
					why = why,
					n = if type(n) == "number" then n else nil,
					after = if why == "after" then n else nil,
					-- (2026-11-22) who gives it to this hero now (The Last Partner after Lodestar is gone)
					giver = SideQuestPlan.giverOf(Config, chain, c.story),
					-- (2026-11-23) an event chain played again or with its path owned: Credits only
					replay = if chain.event and (st == "done" or st == "open" or st == "active")
						then SideQuestPlan.isReplay(Config, chain, c, owned) or nil
						else nil,
				})
			end
		end
	end
	return rows
end

-- What the giver does on Talk: the chain to resume, else the first to start, else a finished event chain to play
-- again, else nil. kind: "resume", "offer", "replay" (2026-11-23) or "none" (the giver has nothing for this hero now)
function SideQuestPlan.talkPick(
	Config: any,
	c: any,
	giver: string,
	level: number,
	side: string,
	devOn: boolean
): (any?, string)
	local open, again = nil, nil
	for _, chain in SideQuestPlan.byGiver(Config, giver, c) do
		if SideQuestPlan.visible(chain, devOn) then
			local st = SideQuestPlan.state(Config, c, chain, level, side)
			if st == "active" then
				return chain, "resume"
			elseif st == "open" and not open then
				open = chain
			elseif st == "done" and not again and SideQuestPlan.canReplay(Config, chain) then
				again = chain -- (2026-11-23) a finished event chain, offered again ("replay") when nothing is new
			end
		end
	end
	if open then
		return open, "offer"
	end
	if again then
		return again, "replay"
	end
	return nil, "none"
end

-- Why a giver has nothing to offer (fix-respawn, 2026-11-19: a Talk always answers): the first of the giver's
-- visible chains that is locked, as SideQuestPlan.state's reason and value ("level", 12), or "done" when every
-- chain is finished, or nil when the giver has no chain for this hero at all
function SideQuestPlan.giverWhy(
	Config: any,
	c: any,
	giver: string,
	level: number,
	side: string,
	devOn: boolean
): (string?, any)
	local done, any = true, false
	for _, chain in SideQuestPlan.byGiver(Config, giver, c) do
		if SideQuestPlan.visible(chain, devOn) then
			local st, why, n = SideQuestPlan.state(Config, c, chain, level, side)
			if st == "locked" and not HIDDEN[why :: string] then
				return why, n
			end
			if st ~= "locked" then
				any = true
			end
			if st ~= "done" then
				done = false
			end
		end
	end
	if any and done then
		return "done", nil
	end
	return nil, nil
end

---------------------------------------------------------------------------
-- Free event chains (missions lane 2026-11-23, Everything Left 873)
---------------------------------------------------------------------------
-- nate's pick: after Hero Pass season 2 (Riptide) ends, players who missed its free Gale tier earn the Gale path
-- in a later free event, never sold. An event chain names the path (`event.path`, one of Config.Abilities
-- .passPaths); it opens once the season that held that path is over (Config.Pass's schedule) and stays open unless
-- `event.lastSeason` names its last season. Config.SideQuests.events.early opens every event chain now (testing).

local function passRules(): any
	-- (required here, not at the top: PassRules requires CreatorRules, which requires this module)
	return if script then require((script :: any).Parent.PassRules) else (require :: any)("./PassRules")
end

-- The season whose end opens this event chain (the pass season that held its path), or nil
function SideQuestPlan.eventSeason(Config: any, chain: any): number?
	local ev = chain and chain.event
	local gate = Config.Abilities and Config.Abilities.passPaths
	return if type(ev) == "table" and gate then gate[ev.path] else nil
end

-- Is this chain open now? Every chain that is not an event chain is. now: os.time() unless given.
function SideQuestPlan.eventOpen(Config: any, chain: any, now: number?): boolean
	local ev = chain and chain.event
	if type(ev) ~= "table" then
		return true
	end
	local E = Q(Config).events
	if E and E.early then
		return true
	end
	local after = SideQuestPlan.eventSeason(Config, chain)
	if not after then
		return false
	end
	local season = passRules().season(Config.Pass, now or os.time())
	return season > after and (ev.lastSeason == nil or season <= ev.lastSeason)
end

-- Does this giver stand now? An event giver (`event = true`) only while one of its chains is open; every other
-- giver always
function SideQuestPlan.giverOpen(Config: any, giverId: string, now: number?): boolean
	local g = Q(Config).givers[giverId]
	if not g then
		return false
	end
	-- a giver whose every chain is benched does not stand either (one with no chain at all does)
	local had, left = false, false
	for _, chain in Q(Config).chains do
		if chain.giver == giverId then
			had = true
			if not SideQuestPlan.benched(Config, chain) then
				left = true
				if g.event and SideQuestPlan.eventOpen(Config, chain, now) then
					return true
				end
			end
		end
	end
	return not g.event and (left or not had)
end

-- May this finished chain be played again now?
function SideQuestPlan.canReplay(Config: any, chain: any, now: number?): boolean
	return chain.replay == true and SideQuestPlan.eventOpen(Config, chain, now)
end

-- Does the account own this event chain's power path? (owned: PassRules.ownedPaths, or the profile itself)
function SideQuestPlan.ownsPrize(Config: any, chain: any, owned: any): boolean
	local ev = chain and chain.event
	if type(ev) ~= "table" or type(owned) ~= "table" then
		return false
	end
	if owned.pass ~= nil then
		owned = passRules().ownedPaths(Config, owned) -- a profile
	end
	return owned[ev.path] == true
end

-- Is this hero's run of an event chain a replay (Credits only)? Finished on this hero, or its path already owned.
function SideQuestPlan.isReplay(Config: any, chain: any, c: any, owned: any): boolean
	if not (chain and chain.event) then
		return false
	end
	return SideQuestPlan.isDone(c, chain) or SideQuestPlan.ownsPrize(Config, chain, owned)
end

-- Give an event chain's power path to the profile, once ever. Returns the path given, or nil (owned already, or
-- not an event chain).
function SideQuestPlan.eventPrize(Config: any, chain: any, profile: any): string?
	local ev = chain and chain.event
	if type(ev) ~= "table" or type(profile) ~= "table" or type(profile.pass) ~= "table" then
		return nil
	end
	if SideQuestPlan.ownsPrize(Config, chain, profile) then
		return nil
	end
	if passRules().give(Config, profile, { kind = "path", v = ev.path }) then
		return ev.path
	end
	return nil
end

---------------------------------------------------------------------------
-- Pay
---------------------------------------------------------------------------

local function contractPay(Config: any, level: number, share: number): (number, number)
	local credits, renown = ContractPlan.pay(Config, Q(Config).pay.contract, level, math.huge, false)
	return math.floor(credits * share + 0.5), math.floor(renown * share + 0.5)
end

-- A step's pay at the hero's level (the finale more)
function SideQuestPlan.stepPay(Config: any, level: number, finale: boolean): (number, number)
	local P = Q(Config).pay
	return contractPay(Config, level, if finale then P.finale else P.step)
end

-- The chain's end: its reward share of contract pay at the hero's level (the cosmetic is paid on its own)
function SideQuestPlan.chainPay(Config: any, chain: any, level: number): (number, number)
	local share = math.clamp((chain.reward and chain.reward.share) or 0, 0, Q(Config).pay.maxShare)
	return contractPay(Config, level, share)
end

-- What a member is paid for a step (missions lane 2026-11-23, Config.SideQuests.failsafe): the step's Credits and
-- Renown, then the chain's end share (0, 0 unless `done`: the chain ends here). A finale moved past with SKIP AHEAD
-- (`skipped`) pays at the normal step rate and leaves the share out; the chain's cosmetic is paid on its own.
function SideQuestPlan.payFor(
	Config: any,
	chain: any,
	level: number,
	finale: boolean,
	done: boolean,
	skipped: boolean?
): (number, number, number, number)
	local credits, renown = SideQuestPlan.stepPay(Config, level, finale and not skipped)
	if not done or skipped then
		return credits, renown, 0, 0
	end
	local cc, cr = SideQuestPlan.chainPay(Config, chain, level)
	return credits, renown, cc, cr
end

-- The reward table StoryService.pay takes for the chain's cosmetic (style, emote, frame, prop, title)
function SideQuestPlan.cosmetic(chain: any): { [string]: string }
	local out = {}
	for _, k in { "style", "emote", "frame", "prop", "title" } do
		local v = chain.reward and chain.reward[k]
		if type(v) == "string" then
			out[k] = v
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Co-op groups
---------------------------------------------------------------------------

export type Side = { have: number, need: number, done: boolean }
export type Group = { chain: string, step: number, sides: { [string]: Side }, members: { [any]: string } }

function SideQuestPlan.newGroup(chain: string, step: number): Group
	return { chain = chain, step = step, sides = {}, members = {} }
end

-- May a hero on this chain and step share the group?
function SideQuestPlan.canJoin(g: Group, chain: string, step: number): boolean
	return g.chain == chain and g.step == step
end

-- A member joins under its side's key; returns the key and whether that key's goal is new (build it)
function SideQuestPlan.join(g: Group, step: any, id: any, side: string): (string, boolean)
	local key = SideQuestPlan.keyFor(step, side)
	g.members[id] = key
	if g.sides[key] then
		return key, false
	end
	local goal = SideQuestPlan.goal(step, side)
	g.sides[key] = { have = 0, need = if goal then SideQuestPlan.need(goal) else 1, done = false }
	return key, true
end

-- A member leaves; a side left with nobody drops its goal (nobody waits on it). Returns the dropped key (tear
-- its goal down), whether the group is empty, and whether the sides still there have all finished (2026-11-18
-- fix: a side waiting on the one that left is done now; complete the step).
function SideQuestPlan.leave(g: Group, id: any): (string?, boolean, boolean)
	local key = g.members[id]
	g.members[id] = nil
	local dropped = nil
	if key then
		local still = false
		for _, k in g.members do
			if k == key then
				still = true
				break
			end
		end
		if not still then
			g.sides[key] = nil
			dropped = key
		end
	end
	local empty = next(g.members) == nil
	return dropped, empty, not empty and SideQuestPlan.groupDone(g)
end

-- A side's progress (absolute); returns true the moment that side's goal is met
function SideQuestPlan.set(g: Group, key: string, have: number): boolean
	local s = g.sides[key]
	if not s or s.done then
		return false
	end
	s.have = math.clamp(have, 0, s.need)
	if s.have >= s.need then
		s.done = true
		return true
	end
	return false
end

function SideQuestPlan.add(g: Group, key: string, amount: number): boolean
	local s = g.sides[key]
	return s ~= nil and SideQuestPlan.set(g, key, s.have + amount)
end

-- Every side present has finished (and someone is there)
function SideQuestPlan.groupDone(g: Group): boolean
	local any = false
	for _, s in g.sides do
		if not s.done then
			return false
		end
		any = true
	end
	return any
end

-- A side that finished waits on another still working
function SideQuestPlan.waiting(g: Group, key: string): boolean
	local s = g.sides[key]
	return s ~= nil and s.done and not SideQuestPlan.groupDone(g)
end

---------------------------------------------------------------------------
-- A live goal's robots and rings (2026-11-18 fixes; SideQuestService runs them)
---------------------------------------------------------------------------

local function robotOn(Config: any, kind: string): boolean
	local cfg = Config.Enemies[kind]
	return type(cfg) == "table" and cfg.on ~= false
end

-- The robot type a goal spawns for `kind`: itself while its switch is on (Config.Enemies `on`), else the first
-- type in Config.Enemies.order that is on and no fake or twin, the same AI and medium first (a step never
-- waits on a type nate cut)
function SideQuestPlan.robotFor(Config: any, kind: string): string
	if robotOn(Config, kind) then
		return kind
	end
	local want = Config.Enemies[kind]
	local wantAi = if type(want) == "table" then want.ai or "flyer" else nil
	local wantSea = type(want) == "table" and want.sea == true
	for pass = 1, 3 do
		for _, k in Config.Enemies.order do
			local cfg = Config.Enemies[k]
			if robotOn(Config, k) and not cfg.fake and not cfg.twin then
				local sameSea = (cfg.sea == true) == wantSea
				if
					(pass == 1 and sameSea and (cfg.ai or "flyer") == wantAi)
					or (pass == 2 and sameSea)
					or pass == 3
				then
					return k
				end
			end
		end
	end
	return kind
end

-- Robots a goal still has to put out: `need` beaten in all, `have` beaten so far, `standing` out now (alive or
-- killed with the Killed signal still to come). A fight never needs more kills than it has robots.
function SideQuestPlan.shortfall(need: number, have: number, standing: number): number
	return math.max(0, math.ceil(need - have) - standing)
end

-- A photo step keeps one spare Sneak Bot over the shots it still needs (a beaten one is replaced)
function SideQuestPlan.photoSpawns(count: number, have: number, standing: number): number
	return SideQuestPlan.shortfall(count + 1, have, standing)
end

-- A ring that starts something (a pocket run's way in) fires only on a fresh step in: `inside` maps each hero
-- to whether it stood in the ring on the last check (a hero away in a scene keeps its mark, so one put back in
-- the ring after a run is not sent straight back). Updates `inside` and returns the heroes who just stepped in.
function SideQuestPlan.ringEntries(inside: { [any]: boolean }, near: { [any]: boolean? }): { any }
	local fresh = {}
	for who, isNear in near do
		if isNear and not inside[who] then
			table.insert(fresh, who)
		end
		inside[who] = isNear == true
	end
	return fresh
end

---------------------------------------------------------------------------
-- The arcs before step 10 (retired): settle once
---------------------------------------------------------------------------

local function popcount(n: number): number
	local c = 0
	n = math.floor(n)
	while n > 0 do
		c += n % 2
		n = n // 2
	end
	return c
end
SideQuestPlan.popcount = popcount

-- Pay what the retired arcs left on a profile, once per character: Credits owed for finished steps of arcs in
-- progress, and every finished arc's unlocks set (already owned ones stay as they are: nothing twice).
-- Returns { credits, unlocks = { { kind, name } } } of what was added.
function SideQuestPlan.settle(Config: any, profile: any): { credits: number, unlocks: { any } }
	local R = Q(Config).retired
	local out = { credits = 0, unlocks = {} }
	for _, c in profile.characters or {} do
		local sq = SideQuestPlan.save(c)
		if sq.settled ~= 1 then
			sq.settled = 1
			if sq.owed > 0 then
				profile.currency.credits += sq.owed
				out.credits += sq.owed
				sq.owed = 0
			end
			for arc = 1, R.arcs do
				local rw = R.rewards[arc]
				if rw and (sq.retired // 2 ^ (arc - 1)) % 2 == 1 then
					local words, bit = nil, nil
					if rw.style then
						words, bit = "styles", GearMath.questStyle(Config, rw.style)
					elseif rw.emote then
						words, bit = "emotes", Config.Story.unlocks.emotes[rw.emote]
					elseif rw.frame then
						words, bit = "frames", Config.Story.unlocks.frames[rw.frame]
					elseif rw.prop then
						words, bit = "props", Config.Story.unlocks.props[rw.prop]
					end
					if words and bit and profile[words] and not Bits.get(profile[words], bit) then
						Bits.set(profile[words], bit)
						table.insert(out.unlocks, { words, rw.style or rw.emote or rw.frame or rw.prop })
					end
				end
			end
		end
	end
	return out
end

-- Side quest chains finished on the account (the creator's chain pieces): the most on any one hero, live
-- chains (not Dev ones) plus the retired arcs that hero finished
function SideQuestPlan.chainsDone(Config: any, profile: any): number
	local best = 0
	for _, c in profile.characters or {} do
		local sq = c.sq
		if type(sq) == "table" then
			local n = popcount(sq.retired or 0)
			for _, chain in Q(Config).chains do
				if not chain.dev and type(sq.done) == "table" and Bits.get(sq.done, chain.bit) then
					n += 1
				end
			end
			best = math.max(best, n)
		end
	end
	return best
end

-- Every side quest done on this hero (the HQ trophy, the Odd Jobs badge): every retired arc, or every live
-- chain this hero's side and origin can take (at least one)
function SideQuestPlan.allDone(Config: any, c: any): boolean
	local sq = c.sq
	if type(sq) ~= "table" then
		return false
	end
	local R = Q(Config).retired
	if (sq.retired or 0) >= 2 ^ R.arcs - 1 then
		return true
	end
	local any = false
	for _, chain in Q(Config).chains do
		local u = chain.unlock or {}
		-- (an event chain is not needed: it may not be open yet, 2026-11-23)
		if
			not chain.dev
			and not chain.event
			and not SideQuestPlan.benched(Config, chain)
			and (not u.side or u.side == c.side)
			and (not u.origin or u.origin == c.origin)
		then
			if type(sq.done) ~= "table" or not Bits.get(sq.done, chain.bit) then
				return false
			end
			any = true
		end
	end
	return any
end

---------------------------------------------------------------------------
-- Validation
---------------------------------------------------------------------------

local FORBIDDEN_REWARD = { "credits", "renown", "skillPoints", "loot", "gadget", "dust", "xp" }

-- Fixed text: a non-empty string with no format holes, at most cap characters
local function fixedText(t: any, cap: number): string?
	if type(t) ~= "string" or #t == 0 then
		return "no text"
	elseif #t > cap then
		return string.format("%d characters (cap %d)", #t, cap)
	elseif string.find(t, "%", 1, true) or string.find(t, "{", 1, true) then
		return "a format hole"
	end
	return nil
end
SideQuestPlan.fixedText = fixedText

-- A line's speaker: a guide (Config.Story.guides.speakers) or a giver
local function speakerKnown(Config: any, who: any): boolean
	return type(who) == "string"
		and (Config.Story.guides.speakers[who] ~= nil or Q(Config).givers[who] ~= nil)
end

local function enemyKnown(Config: any, kind: any): boolean
	return type(kind) == "string" and Config.Enemies[kind] ~= nil and type(Config.Enemies[kind]) == "table"
end

local function checkGoal(
	Config: any,
	goal: any,
	side: string,
	where: string,
	bad: { string },
	finaleOk: boolean
)
	local function no(msg: string)
		table.insert(bad, where .. ": " .. msg)
	end
	local SQ = Q(Config)
	local kind = SideQuestPlan.KINDS[goal.kind]
	if not kind then
		no("unknown kind " .. tostring(goal.kind))
		return
	end
	for _, f in kind.fields do
		-- a race on a rooftop course takes its rings from the course, not a gap (lore step 11, chain 2)
		if goal[f] == nil and not (f == "gap" and goal.course) then
			no(goal.kind .. " needs " .. f)
		end
	end
	-- lore step 11, chain 2: a race or chase over a rooftop course (Config.SideQuests.courses)
	if goal.course ~= nil then
		local cs = SQ.courses and SQ.courses[goal.course]
		if goal.kind ~= "race" and goal.kind ~= "chase" then
			no("a course is for a race or a chase")
		elseif type(cs) ~= "table" or not (SQ.sites and SQ.sites[cs.from]) then
			no("unknown course " .. tostring(goal.course))
		elseif (if goal.kind == "race" then goal.checkpoints else goal.hops) ~= cs.count then
			no("course " .. goal.course .. " has " .. cs.count .. " roofs")
		end
	end
	-- lore step 11, chain 4: an escort down a real farm road (Shared.SideQuestSites.roadPath)
	if goal.road ~= nil and (goal.kind ~= "escort" or goal.road ~= true) then
		no("a road is for an escort (road = true)")
	end
	local bad1 = fixedText(SideQuestPlan.text(goal, side), SQ.maxText)
	if bad1 then
		no(side .. " text: " .. bad1)
	end
	if SideQuestPlan.need(goal) < 1 then
		no("needs nothing")
	end
	for _, row in goal.squads or {} do
		if not enemyKnown(Config, row[1]) or (row[2] or 0) < 1 then
			no("squad " .. tostring(row[1]))
		end
	end
	for _, row in goal.adds or {} do
		if not enemyKnown(Config, row[1]) or (row[2] or 0) < 1 then
			no("adds " .. tostring(row[1]))
		end
	end
	if goal.guards and not enemyKnown(Config, goal.guards[1]) then
		no("guards " .. tostring(goal.guards[1]))
	end
	if goal.kind == "chase" and not enemyKnown(Config, goal.enemy) then
		no("chase robot " .. tostring(goal.enemy))
	end
	if goal.kind == "talk" and goal.giver and not SQ.givers[goal.giver] then
		no("talk to an unknown giver " .. tostring(goal.giver))
	end
	if goal.kind == "incident" then
		if (goal.count or 0) < 1 then
			no("incident count")
		end
		local t = goal.template and Config.Incidents.templates[goal.template]
		if goal.template and not t then
			no("unknown incident " .. tostring(goal.template))
		elseif t and t.side ~= "both" and t.side ~= side then
			no("incident " .. goal.template .. " is not for " .. side)
		end
	end
	if goal.kind == "pocket" then
		local PocketLayout = if script
			then require((script :: any).Parent.PocketLayout)
			else (require :: any)("./PocketLayout")
		local layout = nil
		if not PocketLayout.known(goal.layout) then
			no("unknown pocket layout " .. tostring(goal.layout))
		else
			layout = PocketLayout.build(Config, 1, goal.layout)
		end
		local m = SQ.pocketMinutes
		if type(goal.minutes) ~= "number" or goal.minutes < m[1] or goal.minutes > m[2] then
			no("pocket minutes")
		end
		if type(goal.steps) ~= "table" or #goal.steps == 0 then
			no("a pocket needs steps")
		end
		for i, st in goal.steps or {} do
			local w = string.format("pocket step %d", i)
			if not SideQuestPlan.POCKET_KINDS[st.kind] then
				no(w .. " kind " .. tostring(st.kind))
			end
			local t = fixedText(st.text, SQ.maxText)
			if t then
				no(w .. " text: " .. t)
			end
			if st.villainText and fixedText(st.villainText, SQ.maxText) then
				no(w .. " villain text")
			end
			if st.kind == "boss" and not enemyKnown(Config, st.enemy) then
				no(w .. " boss " .. tostring(st.enemy))
			end
			for _, row in st.squads or {} do
				if not enemyKnown(Config, row[1]) then
					no(w .. " squad " .. tostring(row[1]))
				end
			end
			if st.adds and not enemyKnown(Config, st.adds[1]) then
				no(w .. " adds " .. tostring(st.adds[1]))
			end
			if st.kind == "defeat" and (type(st.squads) ~= "table" or #st.squads == 0) then
				no(w .. " defeat needs squads")
			end
			if st.kind == "hold" and (type(st.seconds) ~= "number" or type(st.radius) ~= "number") then
				no(w .. " hold needs seconds and radius")
			end
			if st.kind == "break" and type(st.hits) ~= "number" then
				no(w .. " break needs hits")
			end
			if st.kind == "reach" and not st.at then
				no(w .. " reach needs a point")
			end
			-- lore step 11: the step's places are in its pocket (a point, a room, or a list long enough)
			if layout then
				if st.at and not layout.points[st.at] then
					no(w .. " point " .. tostring(st.at) .. " is not in " .. goal.layout)
				end
				if st.room and not (layout.lists.rooms and layout.lists.rooms[st.room]) then
					no(w .. " room " .. tostring(st.room) .. " is not in " .. goal.layout)
				end
				local list = if st.list
					then st.list
					elseif st.kind == "hold" and not st.at then "stations"
					elseif st.kind == "break" and not st.at then "crates"
					else nil
				if list and #(layout.lists[list] or {}) < (st.points or 1) then
					no(w .. " " .. list .. " in " .. goal.layout .. " are too few")
				end
			end
		end
	end
	if goal.kind == "finale" then
		if not finaleOk then
			no("a finale only as the last step")
		end
		if not table.find(SQ.finale.enemies, goal.enemy) or not enemyKnown(Config, goal.enemy) then
			no("finale robot " .. tostring(goal.enemy) .. " (an elite or a famous fake)")
		end
		local h = SQ.finale.hpMult
		if type(goal.hpMult) ~= "number" or goal.hpMult < h[1] or goal.hpMult > h[2] then
			no("finale health")
		end
		-- lore step 11, chain 2: an encore villain after the first, each with a name card
		local en = goal.encore
		if en ~= nil then
			if
				type(en) ~= "table"
				or not table.find(SQ.finale.enemies, en.enemy)
				or not enemyKnown(Config, en.enemy)
			then
				no("encore robot " .. tostring(type(en) == "table" and en.enemy))
			elseif type(en.hpMult) ~= "number" or en.hpMult < h[1] or en.hpMult > h[2] then
				no("encore health")
			elseif en.enemy == goal.enemy then
				no("the encore is someone else")
			end
			for _, row in (type(en) == "table" and en.adds) or {} do
				if not enemyKnown(Config, row[1]) or (row[2] or 0) < 1 then
					no("encore adds " .. tostring(row[1]))
				end
			end
			local c = goal.card
			if type(c) ~= "table" or fixedText(c.name, 32) or fixedText(c.title, 32) then
				no("an encore finale names its first villain (card)")
			end
		elseif goal.card ~= nil then
			no("a finale card is for an encore finale (the chain's villain is the card)")
		end
		-- lore step 11, chain 6: a finale villain may wear a dress (Config.SideQuests.dress: a fixed look, name
		-- and title) over an existing costumed villain's suit, so a chain needs no robot type of its own
		for _, foe in { goal, goal.encore } do
			if type(foe) == "table" and foe.dress ~= nil then
				local d = SQ.dress and SQ.dress[foe.dress]
				local cfg = if enemyKnown(Config, foe.enemy) then Config.Enemies[foe.enemy] else nil
				if type(d) ~= "table" then
					no("dress " .. tostring(foe.dress))
				elseif
					not (
						cfg
						and (
							(cfg.fake and cfg.fake.costumed and d.famous ~= true)
							or (d.robot == true and cfg.fake == nil)
							or (d.famous == true and cfg.fake and not cfg.fake.costumed and not cfg.twin)
						)
					)
				then
					-- (lore step 11, the Underwater chain: or, with `robot`, over a plain robot; the character
					-- lines: or, with `famous`, over a famous fake, so it cracks and reads FAKE like one)
					no("a dress goes on a costumed villain's suit (" .. tostring(foe.enemy) .. ")")
				end
			end
		end
	end
	if goal.range and (type(goal.range) ~= "table" or goal.range[1] > goal.range[2]) then
		no("range")
	end
	-- (2026-11-23, Gale Warning) a goal may hold a weather on its members' devices while it runs (Fx.WeatherFx)
	if goal.weather ~= nil and not (Config.Weather and Config.Weather.kinds[goal.weather]) then
		no("weather " .. tostring(goal.weather))
	end
end

local function checkLine(Config: any, line: any, where: string, bad: { string }, sides: { string }?)
	if not speakerKnown(Config, line.who) then
		table.insert(bad, where .. ": unknown speaker " .. tostring(line.who))
	end
	for _, side in sides or Q(Config).sides do
		local t = line.text or line[side]
		local b = fixedText(t, Config.Story.guides.maxChars)
		if b then
			table.insert(bad, where .. " " .. side .. ": " .. b)
		end
	end
end

local function checkReward(Config: any, r: any, where: string, bad: { string })
	local function no(msg: string)
		table.insert(bad, where .. ": " .. msg)
	end
	if type(r) ~= "table" then
		no("no reward")
		return
	end
	if type(r.share) ~= "number" or r.share <= 0 or r.share > Q(Config).pay.maxShare then
		no("reward share out of range")
	end
	for _, k in FORBIDDEN_REWARD do
		if r[k] ~= nil then
			no("reward " .. k .. " (only the pay share and a cosmetic or title)")
		end
	end
	local U = Config.Story.unlocks
	local n, titles = 0, 0
	for k, v in SideQuestPlan.cosmetic({ reward = r }) do
		if k == "title" then
			titles += 1
		else
			n += 1
		end
		if k == "style" and not GearMath.questStyle(Config, v) then
			no("style " .. v)
		elseif k == "emote" then
			local bit = U.emotes[v]
			local row = bit and Config.Shop.emotes[bit]
			if not row or not row.earned then
				no("emote " .. v .. " (must exist and never be sold)")
			end
		elseif (k == "frame" or k == "prop" or k == "title") and not U[k .. "s"][v] then
			no(k .. " " .. v)
		end
	end
	-- lore step 11: a chain title and/or one cosmetic (never two cosmetics, never nothing)
	if n > 1 or n + titles == 0 then
		no("one cosmetic or title at the end, or one of each (has " .. n .. " cosmetics)")
	end
end

-- The sides a chain is for: its unlock.side alone (lore step 11: the Syndicate boss's line is villain only), or
-- both
function SideQuestPlan.sidesOf(Config: any, chain: any): { string }
	local u = chain.unlock or {}
	if u.side == "hero" or u.side == "villain" then
		return { u.side }
	end
	return Q(Config).sides
end

-- Problems with one chain (empty when it is fine); ids: chain id -> chain, for `after`
function SideQuestPlan.checkChain(Config: any, chain: any, ids: { [string]: any }): { string }
	local SQ = Q(Config)
	local bad = {}
	local where = "chain " .. tostring(chain.id)
	local function no(msg: string)
		table.insert(bad, where .. ": " .. msg)
	end
	if type(chain.id) ~= "string" or chain.id == "" then
		no("id")
	end
	if type(chain.bit) ~= "number" or chain.bit < 1 or chain.bit >= ProfileSchema.SMALL_WORDS * 32 then
		no("bit 1 to 127")
	end
	local nb = fixedText(chain.name, 40)
	if nb then
		no("name: " .. nb)
	end
	if not table.find(SQ.layers, chain.layer) then
		no("layer " .. tostring(chain.layer))
	end
	local giver = SQ.givers[chain.giver]
	if not giver then
		no("giver " .. tostring(chain.giver))
	elseif giver.dev and not chain.dev then
		no("a Dev giver on a real chain")
	end
	local u = chain.unlock or {}
	if chain.layer == "district" and not table.find(SQ.districts, chain.district) then
		no("district " .. tostring(chain.district))
	end
	if chain.layer == "origin" and not Config.Creator.origins[u.origin or 0] then
		no("an origin line needs its origin")
	end
	if u.origin and not Config.Creator.origins[u.origin] then
		no("origin " .. tostring(u.origin))
	end
	if u.level and (u.level < 1 or u.level > Config.Stats.levelCap) then
		no("level " .. u.level .. " is out of reach")
	end
	if u.story and (u.story < 0 or u.story > #Config.Story.missions) then
		no("story mission " .. u.story)
	end
	if u.side and u.side ~= "hero" and u.side ~= "villain" then
		no("side " .. tostring(u.side))
	end
	if u.after then
		local prev = ids[u.after]
		if not prev or prev == chain then
			no("after " .. tostring(u.after))
		else
			local pu = prev.unlock or {}
			if prev.dev and not chain.dev then
				no("after a Dev chain")
			end
			if pu.side and u.side ~= pu.side then
				no("after a chain another side cannot finish")
			end
			if pu.origin and u.origin ~= pu.origin then
				no("after a chain another origin cannot finish")
			end
			-- no loops: follow the after links
			local seen = { [chain] = true }
			local at = prev
			while at do
				if seen[at] then
					no("an after loop")
					break
				end
				seen[at] = true
				at = at.unlock and at.unlock.after and ids[at.unlock.after]
			end
		end
	end
	if chain.site ~= nil and not (SQ.sites and SQ.sites[chain.site]) then
		no("site " .. tostring(chain.site))
	end
	-- the Journal page's line (optional): fixed text per side
	-- lore step 11, the character lines: a line for one side only (unlock.side) has goals and text for that side
	local sides = SideQuestPlan.sidesOf(Config, chain)
	if chain.blurb ~= nil then
		for _, side in sides do
			local bb = fixedText(type(chain.blurb) == "table" and chain.blurb[side], 90)
			if bb then
				no(side .. " blurb: " .. bb)
			end
		end
	end
	local v = chain.villain
	if type(v) ~= "table" or fixedText(v.name, 32) or fixedText(v.title, 32) then
		no("villain name card (name and title)")
	end
	checkReward(Config, chain.reward, where, bad)
	-- (2026-11-23, EL 873) a free event chain: its layer, a Hero Pass power path as the prize, a giver that stands
	-- only while it is open, a replay line when it may be played again, and its closing scene
	if chain.layer == "event" or chain.event ~= nil then
		local ev = chain.event
		local gate = Config.Abilities and Config.Abilities.passPaths
		if chain.layer ~= "event" or type(ev) ~= "table" then
			no("an event chain has layer event and an event table")
		elseif not (gate and gate[ev.path]) then
			no("event path " .. tostring(ev.path) .. " is not a Hero Pass path")
		elseif
			ev.lastSeason ~= nil and (type(ev.lastSeason) ~= "number" or ev.lastSeason <= gate[ev.path])
		then
			no("event lastSeason comes after the path's season")
		end
		if giver and giver.event ~= true then
			no("an event chain's giver is an event giver")
		end
		if chain.replay ~= nil and chain.replay ~= true then
			no("replay")
		end
	elseif giver and giver.event then
		no("an event giver gives only event chains")
	end
	if chain.doneScene ~= nil then
		local sc = Config.Cinema.scenes[chain.doneScene]
		if not sc or not sc.client then
			no("doneScene " .. tostring(chain.doneScene) .. " (a device scene)")
		end
	end
	local keys = { "offer", "resume", "done" }
	if chain.replay then
		table.insert(keys, "replay")
	end
	for _, key in keys do
		local l = chain.lines and chain.lines[key]
		if not l then
			no("giver line " .. key)
		else
			checkLine(
				Config,
				{ who = chain.giver, text = l.text, hero = l.hero, villain = l.villain },
				where .. " " .. key,
				bad,
				sides
			)
		end
	end
	-- lore step 11, the Underwater chain: a chain at a deep site runs under the sea, every step at a deep site
	-- with goals of the kinds that work there (Config.SideQuests.deep.kinds), never a rooftop course or a road
	local deepChain = chain.site ~= nil
		and SQ.sites
		and SQ.sites[chain.site]
		and SQ.sites[chain.site].deep ~= nil
	if deepChain then
		for i, step in chain.steps or {} do
			local w = string.format("step %d", i)
			if step.at ~= nil and not (SQ.sites[step.at] and SQ.sites[step.at].deep ~= nil) then
				no(w .. " is at " .. tostring(step.at) .. ", not a deep site")
			end
			for _, side in SQ.sides do
				local g = SideQuestPlan.goal(step, side)
				if g then
					if not table.find(SQ.deep.kinds, g.kind) then
						no(w .. " " .. side .. ": " .. tostring(g.kind) .. " does not work under the sea")
					end
					if g.course ~= nil or g.road ~= nil then
						no(w .. " " .. side .. ": no course or road under the sea")
					end
				end
			end
		end
	end
	local steps = chain.steps or {}
	if #steps < SQ.minSteps or #steps > SQ.maxSteps then
		no(string.format("%d steps (%d to %d)", #steps, SQ.minSteps, SQ.maxSteps))
	end
	for i, step in steps do
		local w = string.format("%s step %d", where, i)
		local last = i == #steps
		for _, side in sides do
			local g = SideQuestPlan.goal(step, side)
			if not g then
				table.insert(bad, w .. ": no " .. side .. " goal")
			else
				checkGoal(Config, g, side, w .. " " .. side, bad, last)
			end
		end
		if last then
			for _, side in sides do
				local gl = SideQuestPlan.goal(step, side)
				if not gl or gl.kind ~= "finale" then
					table.insert(bad, w .. ": the last step is the finale")
				end
			end
		end
		for j, line in step.lines or {} do
			checkLine(Config, line, string.format("%s line %d", w, j), bad, sides)
		end
		if step.at ~= nil and not (SQ.sites and SQ.sites[step.at]) then
			table.insert(bad, w .. ": at an unknown site " .. tostring(step.at))
		end
		if step.scene then
			local sc = Config.Cinema.scenes[step.scene]
			if not sc or not sc.client then
				table.insert(bad, w .. ": scene " .. tostring(step.scene) .. " (a device scene)")
			end
		end
	end
	return bad
end

-- side-content (nate, 2026-11-19: "You should only see the ones for your side"): the one side a giver serves, or
-- nil when it gives to both. A giver serves the sides of the chains it opens (a chain's unlock.side, else both) and
-- of any goal that sends a hero back to it (a goal's own `giver`). The server tags a one-side giver (SideOnly) and
-- the other side's devices hide it (StoryClient); its `none` line stays for anyone who reaches it anyway.
function SideQuestPlan.giverSide(Config: any, giverId: string): string?
	local hero, villain = false, false
	for _, chain in Config.SideQuests.chains do
		local only = chain.unlock and chain.unlock.side
		if chain.giver == giverId then
			hero = hero or only ~= "villain"
			villain = villain or only ~= "hero"
		end
		for _, step in chain.steps or {} do
			for _, side in { "hero", "villain" } do
				local g = SideQuestPlan.goal(step, side)
				if g and g.giver == giverId and (only == nil or only == side) then
					if side == "hero" then
						hero = true
					else
						villain = true
					end
				end
			end
		end
	end
	if hero and not villain then
		return "hero"
	elseif villain and not hero then
		return "villain"
	end
	return nil
end

-- Problems with all the side quest data (empty when all is well)
function SideQuestPlan.validate(Config: any): { string }
	local SQ = Q(Config)
	local bad = {}
	local ids, bits = {}, {}
	for _, chain in SQ.chains do
		if ids[chain.id] then
			table.insert(bad, "chain id twice: " .. tostring(chain.id))
		end
		if bits[chain.bit] then
			table.insert(bad, "chain bit twice: " .. tostring(chain.bit))
		end
		ids[chain.id], bits[chain.bit] = chain, true
	end
	for _, chain in SQ.chains do
		for _, b in SideQuestPlan.checkChain(Config, chain, ids) do
			table.insert(bad, b)
		end
	end
	for id, g in SQ.givers do
		if fixedText(g.name, 24) or type(g.color) ~= "table" or type(g.portrait) ~= "table" then
			table.insert(bad, "giver " .. id .. ": name, colour and portrait")
		end
		if g.style ~= "person" and g.style ~= "radio" then
			table.insert(bad, "giver " .. id .. ": style")
		end
		-- lore step 11, the character lines: a `relay` giver is a radio voice heard through a relay box (Patch),
		-- so it is a radio giver and wears no look
		if g.relay ~= nil and (g.relay ~= true or g.style ~= "radio" or g.look ~= nil) then
			table.insert(bad, "giver " .. id .. ": a relay is a radio voice with no look")
		end
		-- (and a giver's own `none` line: fixed text, or one per side)
		if g.none ~= nil then
			local lines = if type(g.none) == "table" then { g.none.hero, g.none.villain } else { g.none }
			for _, t in lines do
				local b = fixedText(t, Config.Story.guides.maxChars)
				if b then
					table.insert(bad, "giver " .. id .. " none line: " .. b)
				end
			end
		end
		local siteOk = g.anchor == "site" and SQ.sites and SQ.sites[g.site] ~= nil
		if
			g.anchor ~= "plaza"
			and g.anchor ~= "hq"
			and not Config.City.districts[g.anchor]
			and not siteOk
		then
			table.insert(bad, "giver " .. id .. ": anchor " .. tostring(g.anchor))
		end
		if Config.Story.guides.speakers[id] then
			table.insert(bad, "giver " .. id .. ": a guide already has that id")
		end
	end
	-- lore step 11: the sites inside existing buildings (Shared.SideQuestSites picks the building)
	for id, st in SQ.sites or {} do
		local w = "site " .. id
		if fixedText(st.name, 24) then
			table.insert(bad, w .. ": name")
		end
		-- an outskirts site (a `lot` kind on the seeded Suburbs tiles, Shared.SideQuestSites.outskirts) or a
		-- Downtown building; lore step 11, chain 4: a Farmland site (`farm` or `road`) on the Farmland tiles
		-- (lore step 11, the Coast chain: or a coast tile's feature with `shore`, out on the coast's rings)
		local shore = st.shore ~= nil
		local outskirts = st.lot ~= nil or shore
		local farmSite = st.farm ~= nil or st.road ~= nil
		-- (lore step 11, chain 6: or a spot on the Old Quarry landmark, `quarry`)
		local quarrySite = st.quarry ~= nil
		local deepSite = st.deep ~= nil -- lore step 11, the Underwater chain: a spot on the sea floor
		local hillSite = st.hill ~= nil -- lore step 11, the origin lines: a spot on Radio Hill
		local parkSite = st.park ~= nil -- 2026-11-27: a spot by one of the city park's places
		if
			not table.find(SQ.districts, st.district)
			or (not outskirts and not farmSite and not quarrySite and not deepSite and not hillSite and not parkSite and not Config.City.districts[st.district])
			or (parkSite and st.district ~= "Park")
			or (st.district == "Park" and not parkSite)
			or (outskirts and st.district ~= (if shore then "Coast" else "Suburbs"))
			or (quarrySite and st.district ~= "OldQuarry")
			or (deepSite and st.district ~= "Underwater")
			or (hillSite and st.district ~= "RadioHill")
			or (st.district == "RadioHill" and not hillSite)
		then
			table.insert(bad, w .. ": district " .. tostring(st.district))
		end
		if hillSite then
			-- the first terrace of the fixed landmark (Shared.SideQuestSites.hill)
			local SideQuestSites = if script
				then require((script :: any).Parent.SideQuestSites)
				else (require :: any)("./SideQuestSites")
			if outskirts or farmSite or quarrySite or deepSite or st.square ~= nil then
				table.insert(bad, w .. ": a hill site is only a hill site")
			end
			if not SideQuestSites.HILL_KINDS[st.hill] then
				table.insert(bad, w .. ": hill " .. tostring(st.hill))
			elseif not SideQuestSites.hill(Config, nil, id) then
				table.insert(bad, w .. ": no spot on the hill fits")
			end
			if st.sign ~= nil and type(st.sign) ~= "boolean" then
				table.insert(bad, w .. ": sign")
			end
		elseif parkSite then
			-- 2026-11-27: a spot on the paving round a Config.Park place (SideQuestSites.park), inside the park
			local SideQuestSites = if script
				then require((script :: any).Parent.SideQuestSites)
				else (require :: any)("./SideQuestSites")
			if outskirts or farmSite or quarrySite or deepSite or hillSite or st.square ~= nil then
				table.insert(bad, w .. ": a park site is only a park site")
			end
			local pk = SideQuestSites.park(Config, nil, id)
			if not pk then
				table.insert(bad, w .. ": park " .. tostring(st.park) .. " is no park place")
			elseif not SideQuestSites.parkPaving(Config, pk.x, pk.z) then
				table.insert(bad, w .. ": its spot is off the park's paving")
			elseif not SideQuestSites.inPark(Config, pk.x, pk.z, 20) then
				table.insert(bad, w .. ": its spot is not inside the park")
			end
			if st.sign ~= nil and type(st.sign) ~= "boolean" then
				table.insert(bad, w .. ": sign")
			end
		elseif deepSite then
			-- a seabed spot picked from Shared.DeepLayout (SideQuestSites.deep): an area deep sites may use, a
			-- point to search round, a grid, the water's depth and every distance
			if not table.find(SQ.deep.areas, st.deep) then
				table.insert(bad, w .. ": deep " .. tostring(st.deep) .. " is no deep site area")
			end
			if type(st.near) ~= "table" or #st.near ~= 2 then
				table.insert(bad, w .. ": near")
			end
			if
				type(st.reach) ~= "number"
				or type(st.grid) ~= "number"
				or st.grid < 2
				or st.reach < st.grid
			then
				table.insert(bad, w .. ": reach and grid")
			end
			local dp = st.depth
			if type(dp) ~= "table" or type(dp[1]) ~= "number" or type(dp[2]) ~= "number" or dp[1] > dp[2] then
				table.insert(bad, w .. ": depth")
			end
			local a = st.away or {}
			for _, k in { "cache", "rescue", "arena", "reef", "edge", "site" } do
				if type(a[k]) ~= "number" or a[k] < 0 then
					table.insert(bad, w .. ": away." .. k)
				end
			end
			if st.lot or st.shore or st.farm or st.road or st.square then
				table.insert(bad, w .. ": a deep site is only on the sea floor")
			end
		elseif quarrySite then
			-- the gate or an open floor spot, read from the landmark's own boxes (Shared.SideQuestSites.quarry)
			local SideQuestSites = if script
				then require((script :: any).Parent.SideQuestSites)
				else (require :: any)("./SideQuestSites")
			if outskirts or farmSite or st.square ~= nil then
				table.insert(bad, w .. ": a quarry site is only a quarry site")
			end
			if not SideQuestSites.QUARRY_KINDS[st.quarry] then
				table.insert(bad, w .. ": quarry " .. tostring(st.quarry))
			elseif st.quarry == "floor" then
				local half = 0
				for _, lm in Config.World.landmarks do
					if lm.id == SideQuestSites.QUARRY then
						half = lm.size * Config.City.tile / 2
					end
				end
				local sp = st.spot
				if
					type(sp) ~= "table"
					or type(sp[1]) ~= "number"
					or type(sp[2]) ~= "number"
					or math.abs(sp[1]) > half
					or math.abs(sp[2]) > half
				then
					table.insert(bad, w .. ": spot on the quarry floor")
				end
				if type(st.clear) ~= "number" or st.clear < 0 then
					table.insert(bad, w .. ": clear")
				end
			end
			if st.sign ~= nil and type(st.sign) ~= "boolean" then
				table.insert(bad, w .. ": sign")
			end
			if SideQuestSites.QUARRY_KINDS[st.quarry] and not SideQuestSites.quarry(Config, nil, id) then
				table.insert(bad, w .. ": no spot on the quarry fits")
			end
		elseif farmSite then
			local SideQuestSites = if script
				then require((script :: any).Parent.SideQuestSites)
				else (require :: any)("./SideQuestSites")
			if st.district ~= "Farmland" then
				table.insert(bad, w .. ": a farm site is in Farmland")
			end
			if st.road ~= nil and (st.road ~= true or st.farm ~= nil) then
				table.insert(bad, w .. ": road is true, and a road site is no farm lot")
			elseif st.farm ~= nil and not SideQuestSites.FARM_KINDS[st.farm] then
				table.insert(bad, w .. ": farm " .. tostring(st.farm))
			end
			if st.from ~= nil then
				local parent = SQ.sites[st.from]
				if st.from == id or not parent or not (parent.farm or parent.road) then
					table.insert(bad, w .. ": from " .. tostring(st.from))
				end
				local r = st.range
				if type(r) ~= "table" or type(r[1]) ~= "number" or type(r[2]) ~= "number" or r[1] > r[2] then
					table.insert(bad, w .. ": range")
				end
			elseif type(st.near) ~= "table" or #st.near ~= 2 then
				table.insert(bad, w .. ": near or from")
			end
			for _, other in st.apart or {} do
				if
					other == id or not (SQ.sites[other] and (SQ.sites[other].farm or SQ.sites[other].road))
				then
					table.insert(bad, w .. ": apart " .. tostring(other))
				end
			end
			local a = st.away or {}
			for _, k in { "safehouse", "beacon", "landmark", "site" } do
				if type(a[k]) ~= "number" or a[k] < 0 then
					table.insert(bad, w .. ": away." .. k)
				end
			end
			if st.sign ~= nil and type(st.sign) ~= "boolean" then
				table.insert(bad, w .. ": sign")
			end
			if st.set ~= nil then
				-- a Farmland field set (2026-11-27): only on a crop field, and a known field set
				local SideQuestSets = if script
					then require((script :: any).Parent.SideQuestSets)
					else (require :: any)("./SideQuestSets")
				if st.farm ~= "field" or not SideQuestSets.FIELDS[st.set] then
					table.insert(bad, w .. ": field set " .. tostring(st.set))
				end
			end
		elseif st.square ~= nil then
			-- lore step 11, chain 2: a site in one of Downtown's open squares, with its set piece
			local found = nil
			for _, o in Config.City.downtown.open or {} do
				if o.id == st.square then
					found = o
				end
			end
			local SideQuestSets = if script
				then require((script :: any).Parent.SideQuestSets)
				else (require :: any)("./SideQuestSets")
			if not found or st.district ~= "Downtown" then
				table.insert(bad, w .. ": square " .. tostring(st.square))
			end
			if st.set ~= nil and not SideQuestSets.known(st.set) then
				table.insert(bad, w .. ": set " .. tostring(st.set))
			end
			local half = Config.City.downtown.block / 2
			local s = st.spot or { 0, 0 }
			if type(s) ~= "table" or math.abs(s[1]) > half or math.abs(s[2]) > half then
				table.insert(bad, w .. ": spot")
			end
		elseif shore then
			-- a pier (the only coast feature with a placing rule, Shared.SideQuestSites.shore) on the coast's rings
			local WorldGen = if script
				then require((script :: any).Parent.WorldGen)
				else (require :: any)("./WorldGen")
			if type(st.near) ~= "table" or #st.near ~= 2 then
				table.insert(bad, w .. ": near")
			end
			if st.shore ~= "pier" or not table.find(WorldGen.COAST, st.shore) then
				table.insert(bad, w .. ": shore " .. tostring(st.shore) .. " is not a coast pier")
			end
			local r = st.rings
			if
				type(r) ~= "table"
				or type(r[1]) ~= "number"
				or type(r[2]) ~= "number"
				or r[1] <= Config.World.rings.farmlandTo
				or r[1] > r[2]
				or r[2] > Config.World.hubFirst
			then
				table.insert(bad, w .. ": rings on the coast")
			end
			local a = st.away or {}
			for _, k in { "pad", "beacon", "landmark", "district", "site" } do
				if type(a[k]) ~= "number" or a[k] < 0 then
					table.insert(bad, w .. ": away." .. k)
				end
			end
		else
			if type(st.near) ~= "table" or type(st.height) ~= "table" or st.height[1] > st.height[2] then
				table.insert(bad, w .. ": near and height")
			end
			if outskirts then
				local WorldGen = if script
					then require((script :: any).Parent.WorldGen)
					else (require :: any)("./WorldGen")
				local known = false
				for _, kinds in WorldGen.VARIANTS.suburbs do
					if table.find(kinds, st.lot) then
						known = true
					end
				end
				if not known then
					table.insert(bad, w .. ": lot " .. tostring(st.lot) .. " is not a Suburbs lot")
				end
				local r = st.rings
				if
					type(r) ~= "table"
					or type(r[1]) ~= "number"
					or type(r[2]) ~= "number"
					or r[1] < 1
					or r[1] > r[2]
					or r[2] > Config.World.rings.farmlandTo
				then
					table.insert(bad, w .. ": rings inside the Suburbs")
				end
			end
			local a = st.away or {}
			-- (lore step 11, the character lines: a Docks or Old Town building keeps clear of the safehouse pads
			-- and both HQ doors; any city building may also keep away.site from the other city sites)
			local keys: { string } = if outskirts
				then { "pad", "beacon", "landmark", "district", "site" }
				elseif st.district == "Uptown" then { "landmark" }
				elseif st.district == "Docks" or st.district == "OldTown" then { "pad", "door" }
				else { "plaza", "row", "door", "open" }
			for _, k in keys do
				if type(a[k]) ~= "number" or a[k] < 0 then
					table.insert(bad, w .. ": away." .. k)
				end
			end
			if not outskirts and a.site ~= nil and (type(a.site) ~= "number" or a.site < 0) then
				table.insert(bad, w .. ": away.site")
			end
		end
	end
	-- lore step 11, chain 6: the finale dresses (a fixed look, name and title worn over a costumed villain's suit)
	for id, d in SQ.dress or {} do
		local w = "dress " .. id
		if type(d) ~= "table" or fixedText(d.name, 32) or fixedText(d.title, 32) then
			table.insert(bad, w .. ": name and title")
		elseif type(d.look) ~= "table" then
			table.insert(bad, w .. ": look")
		else
			local FakeRules = if script
				then require((script :: any).Parent.FakeRules)
				else (require :: any)("./FakeRules")
			local ok, err = pcall(FakeRules.lookFrom, Config, d.look, w)
			if not ok then
				table.insert(bad, w .. ": " .. tostring(err))
			end
			for k, c in d.body or {} do
				if
					not table.find(FakeRules.DRESS_BODY, k)
					or type(c) ~= "table"
					or #c ~= 3
					or type(c[1]) ~= "number"
				then
					table.insert(bad, w .. ": body " .. tostring(k))
				end
			end
			if d.creature ~= nil and type(d.creature) ~= "boolean" then
				table.insert(bad, w .. ": creature")
			end
			-- lore step 11, the Underwater chain: a dress over a plain robot, its path, height, prop and damage
			if d.robot ~= nil and type(d.robot) ~= "boolean" then
				table.insert(bad, w .. ": robot")
			end
			-- lore step 11, the character lines: a dress over a famous fake (`famous`) is a robot fake in a hero's
			-- face, never a creature or a plain robot
			if d.famous ~= nil and (d.famous ~= true or d.robot or d.creature) then
				table.insert(bad, w .. ": famous (a fake's dress, no robot or creature)")
			end
			if d.robot and not table.find(ProfileSchema.PATHS, d.path) then
				table.insert(bad, w .. ": path " .. tostring(d.path))
			end
			if d.height ~= nil and (type(d.height) ~= "number" or d.height < 4 or d.height > 12) then
				table.insert(bad, w .. ": height 4 to 12")
			end
			if d.trident ~= nil and type(d.trident) ~= "boolean" then
				table.insert(bad, w .. ": trident")
			end
			if d.dmgMult ~= nil and (type(d.dmgMult) ~= "number" or d.dmgMult < 1 or d.dmgMult > 2) then
				table.insert(bad, w .. ": dmgMult 1 to 2")
			end
		end
	end
	-- lore step 11, chain 2: the rooftop courses
	for id, cs in SQ.courses or {} do
		if type(cs) == "table" then
			if not (SQ.sites and SQ.sites[cs.from]) then
				table.insert(bad, "course " .. id .. ": from " .. tostring(cs.from))
			end
			local t = cs.toward
			if not ((type(t) == "string" and SQ.sites[t]) or (type(t) == "table" and #t == 2)) then
				table.insert(bad, "course " .. id .. ": toward")
			end
			if type(cs.count) ~= "number" or cs.count < 3 or cs.count > 12 then
				table.insert(bad, "course " .. id .. ": count")
			end
		end
	end
	for i, g in SQ.devKinds do
		checkGoal(Config, g, "hero", "devKinds " .. i, bad, true)
	end
	return bad
end

return SideQuestPlan
