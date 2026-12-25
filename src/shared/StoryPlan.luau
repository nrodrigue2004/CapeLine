--!strict
-- StoryPlan: the story's rules on the saved story table (spec: Act 1; Act 1 choices; Faction reputation; nate's
-- lore, build plan step 5). Pure, so Lune checks the gates, the stages, the choices, the flags, the Skill
-- Point total and the step counts. MissionService and StoryService do the world side (side quests:
-- Shared.SideQuestPlan, lore step 10).
-- * Acts (WP11, gap G14; Config.Story.acts): every mission and choice names its act (Act 1 is everything
--   built). An act marked soon is a locked "Act N: coming soon" row: none of its missions can be entered,
--   pinned or counted, so a future act is data only (its missions, choices and ending, then drop soon).
-- * Missions open in play order (a mission needs the one before it cleared, across acts too) at their minimum
--   level; cleared ones can be replayed, and only the first clear pays.
-- * Every mission is co-op in stages: stage() is a side's step with its branch in place; shared() says the whole
--   party plays one step (a boss, a camera beat), else each side does its own job at the same time.
-- * A choice is picked once (later replays keep the first pick) and grants its Skill Points once; each side
--   has its own two options, and flags() reads the story flags the picks set.
-- * Objective progress: need() says how much each step takes; a run tracks { have } per side.

local StoryPlan = {}

local function bit(mask: number, n: number): boolean
	return (mask // 2 ^ (n - 1)) % 2 == 1
end

local function setBit(mask: number, n: number): number
	if bit(mask, n) then
		return mask
	end
	return mask + 2 ^ (n - 1)
end
StoryPlan.bit = bit
StoryPlan.setBit = setBit

function StoryPlan.mission(Config: any, num: number): any?
	return Config.Story.missions[num]
end

function StoryPlan.cleared(story: any, num: number): boolean
	return bit(story.missions, num)
end

---------------------------------------------------------------------------
-- Acts (WP11)
---------------------------------------------------------------------------

-- The act a mission belongs to (a mission without one is Act 1's)
function StoryPlan.actOf(Config: any, num: number): number
	local m = Config.Story.missions[num]
	return m and m.act or 1
end

-- Is the act a locked "coming soon" row (marked soon, or not in the list)?
function StoryPlan.soon(Config: any, act: number): boolean
	local a = Config.Story.acts[act]
	return a == nil or a.soon == true
end

-- The act's missions in play order (mission numbers)
function StoryPlan.actMissions(Config: any, act: number): { number }
	local out = {}
	for num, m in Config.Story.missions do
		if (m.act or 1) == act then
			table.insert(out, num)
		end
	end
	return out
end

-- The act's choices (save slots), in their missions' order
function StoryPlan.actChoices(Config: any, act: number): { number }
	local out = {}
	for n, c in Config.Story.choices do
		if (c.act or 1) == act then
			table.insert(out, n)
		end
	end
	table.sort(out, function(a, b)
		local ma, mb = Config.Story.choices[a].mission, Config.Story.choices[b].mission
		return if ma == mb then a < b else ma < mb
	end)
	return out
end

-- A mission's place in its own act (1 for its act's first): the number players read
function StoryPlan.missionIndex(Config: any, num: number): number
	return table.find(StoryPlan.actMissions(Config, StoryPlan.actOf(Config, num)), num) or num
end

-- The mission played just before this one (the last of the act before, for an act's first), or nil
function StoryPlan.prevMission(Config: any, num: number): number?
	local act = StoryPlan.actOf(Config, num)
	local list = StoryPlan.actMissions(Config, act)
	local i = table.find(list, num)
	if i and i > 1 then
		return list[i - 1]
	end
	for a = act - 1, 1, -1 do
		local before = StoryPlan.actMissions(Config, a)
		if #before > 0 then
			return before[#before]
		end
	end
	return nil
end

-- Has every mission of the act a first clear? (a coming-soon or empty act is never done)
function StoryPlan.actDone(Config: any, story: any, act: number): boolean
	if StoryPlan.soon(Config, act) then
		return false
	end
	local list = StoryPlan.actMissions(Config, act)
	for _, num in list do
		if not StoryPlan.cleared(story, num) then
			return false
		end
	end
	return #list > 0
end

-- Is this the last mission of its act (the one whose first clear finishes the act)?
function StoryPlan.actLast(Config: any, num: number): boolean
	local list = StoryPlan.actMissions(Config, StoryPlan.actOf(Config, num))
	return list[#list] == num
end

-- "soon" (a locked coming-soon row), "locked" (an act before it is not done), "open" or "done"
function StoryPlan.actState(Config: any, story: any, act: number): string
	if StoryPlan.soon(Config, act) or #StoryPlan.actMissions(Config, act) == 0 then
		return "soon"
	end
	if StoryPlan.actDone(Config, story, act) then
		return "done"
	end
	for a = 1, act - 1 do
		if not StoryPlan.actDone(Config, story, a) then
			return "locked"
		end
	end
	return "open"
end

-- The act the hero is on (saved as story.act): the first act not done yet, else the last one out. While
-- Act 2 is coming soon this is always 1.
function StoryPlan.currentAct(Config: any, story: any): number
	local cur = 1
	for a in Config.Story.acts do
		local st = StoryPlan.actState(Config, story, a)
		if st == "open" or st == "locked" then
			return a
		elseif st == "done" then
			cur = a
		else
			break -- a coming-soon act: nothing after it is out
		end
	end
	return cur
end

-- Problems with the act data (an empty list is good): every mission and choice in a listed act, missions
-- grouped in act order, nothing in a coming-soon act and no act out after one, a choice in its mission's
-- act, and the save's room
function StoryPlan.validate(Config: any): { string }
	local S = Config.Story
	local out = {}
	local function no(msg: string)
		table.insert(out, msg)
	end
	local soonSeen = false
	for a, def in S.acts do
		if def.num ~= a then
			no("act " .. a .. " has num " .. tostring(def.num))
		end
		if def.soon then
			soonSeen = true
		elseif soonSeen then
			no("act " .. a .. " is out after a coming-soon act")
		end
	end
	local last = 1
	for num, m in S.missions do
		local a = m.act
		if type(a) ~= "number" or not S.acts[a] then
			no("mission " .. num .. " names no listed act")
		else
			if a < last then
				no("mission " .. num .. " (act " .. a .. ") comes after act " .. last .. "'s missions")
			end
			last = math.max(last, a)
			if S.acts[a].soon then
				no("mission " .. num .. " is in coming-soon act " .. a)
			end
		end
		if m.num ~= num then
			no("mission " .. num .. " has num " .. tostring(m.num))
		end
	end
	for n, c in S.choices do
		if type(c.act) ~= "number" or not S.acts[c.act] then
			no("choice " .. n .. " names no listed act")
		elseif S.acts[c.act].soon then
			no("choice " .. n .. " is in coming-soon act " .. c.act)
		elseif StoryPlan.actOf(Config, c.mission) ~= c.act then
			no("choice " .. n .. " is in act " .. c.act .. " but its mission is not")
		end
	end
	-- act1-choices: an option's reward is a title (a Config.Story.unlocks title) or Credits only, its scene lines
	-- with `when` name a real choice and option on their own side
	for n, c in S.choices do
		for _, key in { "hero", "villain" } do
			for o, opt in c[key] or {} do
				for k, v in opt.reward or {} do
					if k == "title" then
						if not (S.unlocks.titles[v] and S.unlocks.titles[v] < 100) then
							no(
								string.format(
									"choice %d %s %d: title %s is not a story title",
									n,
									key,
									o,
									tostring(v)
								)
							)
						end
					elseif k ~= "credits" or type(v) ~= "number" or v <= 0 then
						no(
							string.format(
								"choice %d %s %d: reward %s (a title or Credits only)",
								n,
								key,
								o,
								k
							)
						)
					end
				end
			end
		end
	end
	for num, m in S.missions do
		for _, key in { "hero", "villain" } do
			for i, st in m[key] or {} do
				for j, l in st.lines or {} do
					local w = l.when
					if w ~= nil then
						local c = S.choices[w[1]]
						local side = l.side
						if
							not c
							or (side ~= "hero" and side ~= "villain")
							or not (c[side] and c[side][w[2]])
						then
							no(
								string.format(
									"mission %d %s[%d] line %d: `when` needs its side's real option",
									num,
									key,
									i,
									j
								)
							)
						end
					end
				end
			end
		end
	end
	for a in S.acts do
		if not StoryPlan.soon(Config, a) and #StoryPlan.actMissions(Config, a) == 0 then
			no("act " .. a .. " is out with no missions")
		end
	end
	if #S.missions > S.saveRoom.missions then
		no("more missions than the save's " .. S.saveRoom.missions .. " bits")
	end
	if #S.choices > S.saveRoom.choices then
		no("more choices than the save's " .. S.saveRoom.choices .. " slots")
	end
	-- choices pass (2026-11-23): every pick shows its consequence and pays off later
	for _, msg in StoryPlan.validateConsequences(Config) do
		no(msg)
	end
	return out
end

-- "done", "open", "level" (open but the hero is too low) or "locked" (the one before is not cleared)
function StoryPlan.state(Config: any, story: any, level: number, num: number): string
	local m = Config.Story.missions[num]
	if not m then
		return "locked"
	end
	if StoryPlan.soon(Config, m.act or 1) then
		return "locked" -- a coming-soon act's (WP11): never entered
	end
	if StoryPlan.cleared(story, num) then
		return "done"
	end
	local prev = StoryPlan.prevMission(Config, num)
	if prev and not StoryPlan.cleared(story, prev) then
		return "locked"
	end
	if level < m.minLevel then
		return "level"
	end
	return "open"
end

-- Can this hero enter mission num now? Missions 2 to 6 only (1 is the opening). Replays allowed.
function StoryPlan.canEnter(Config: any, story: any, level: number, num: number): (boolean, string?)
	local m = Config.Story.missions[num]
	if not m or m.opening then
		return false, "mission"
	end
	local st = StoryPlan.state(Config, story, level, num)
	if st == "done" or st == "open" then
		return true, nil
	end
	return false, st
end

-- The next mission to play (the pinned story step), or nil when every act that is out is done (a
-- coming-soon act's missions are never next)
function StoryPlan.nextMission(Config: any, story: any): number?
	for num, m in Config.Story.missions do
		if not StoryPlan.soon(Config, m.act or 1) and not StoryPlan.cleared(story, num) then
			return num
		end
	end
	return nil
end

local function sideKey(side: string): string
	return if side == "villain" then "villain" else "hero"
end
StoryPlan.sideKey = sideKey

-- How many stages a mission has (both sides' lists are the same length)
function StoryPlan.stages(Config: any, num: number): number
	local m = Config.Story.missions[num]
	return if m and m.hero then #m.hero else 0
end

-- Is stage i one goal for the whole party (the same table in both lists: one boss, one camera beat)?
function StoryPlan.shared(Config: any, num: number, i: number): boolean
	local m = Config.Story.missions[num]
	return m ~= nil and m.hero ~= nil and m.hero[i] ~= nil and rawequal(m.hero[i], m.villain[i])
end

-- The stages that open on a fight (tone pass: the scene before one cuts to it mid-punch, Fx.StoryFx)
StoryPlan.FIGHTS = { boss = true, defeat = true, fake = true, twin = true, warframe = true, hold = true }

-- A side's step at stage i with its branch put in place: nil when the side has nothing to do there (a branch
-- whose pick is "none", or one still waiting on its choice). choices: the deciding player's story picks.
function StoryPlan.stage(Config: any, num: number, i: number, side: string, choices: { number }): any?
	local m = Config.Story.missions[num]
	local key = sideKey(side)
	local step = m and m[key] and m[key][i]
	if not step then
		return nil
	end
	if step.kind == "branch" then
		local pick = choices[step.choice]
		local list = m.branches and m.branches[key]
		local b = list and pick and pick > 0 and list[pick]
		if b and b.kind ~= "none" then
			return b
		end
		return nil
	end
	return step
end

-- What a party plays at stage i: { both = step } on a shared stage, else one entry per side present
-- ({ hero = step or false, villain = ... }: false when that side has nothing to do there). present maps each
-- side in the party to the picks of the member who decides for it.
function StoryPlan.tracks(
	Config: any,
	num: number,
	i: number,
	present: { [string]: { number } }
): { [string]: any }
	local out = {}
	if StoryPlan.shared(Config, num, i) then
		out.both = Config.Story.missions[num].hero[i]
		return out
	end
	for _, key in { "hero", "villain" } do
		local choices = present[key]
		if choices then
			out[key] = StoryPlan.stage(Config, num, i, key, choices) or false
		end
	end
	return out
end

-- A mission's steps for a side, stage by stage, with chosen branches in place (empty ones left out)
function StoryPlan.steps(Config: any, num: number, side: string, choices: { number }): { any }
	local out = {}
	for i = 1, StoryPlan.stages(Config, num) do
		local s = StoryPlan.stage(Config, num, i, side, choices)
		if s then
			table.insert(out, s)
		end
	end
	return out
end

-- Is stage idx a branch still waiting on its choice? (the branch is resolved once the choice is in)
function StoryPlan.pendingBranch(Config: any, num: number, side: string, idx: number): number?
	local m = Config.Story.missions[num]
	local list = m and m[sideKey(side)]
	local step = list and list[idx]
	return if step and step.kind == "branch" then step.choice else nil
end

-- The objective text a side reads for a step (a shared step can word it per side)
function StoryPlan.text(step: any, side: string): string
	if side == "villain" and step.villainText then
		return step.villainText
	end
	return step.text or ""
end

-- Does a scene line read for this side and these picks? (act1-choices) A line with `side` is that side's only;
-- one with `when = { choice, option }` only for a hero whose own pick in that slot is that option.
function StoryPlan.lineFor(line: any, side: string, choices: { number }?): boolean
	if line.side ~= nil and line.side ~= sideKey(side) then
		return false
	end
	local w = line.when
	if w ~= nil then
		return choices ~= nil and (choices[w[1]] or 0) == w[2]
	end
	return true
end

-- Scene actors (missions lane 2026-11-23, Config.Story.sceneActors): the later step whose fake, boss or evil twin
-- stands where camera beat i looks. Walks on past the side's other steps (a hold, a fight, a carry) and stops at
-- the next camera beat or choice, or at a spawning step somewhere else. Returns its stage and step, or nil.
local ACTOR = { fake = true, boss = true, twin = true }
StoryPlan.ACTOR = ACTOR
function StoryPlan.sceneActor(
	Config: any,
	num: number,
	i: number,
	side: string,
	choices: { number }
): (number?, any?)
	local st = StoryPlan.stage(Config, num, i, side, choices)
	if not st or st.kind ~= "scene" or st.focus == nil or st.focus == "fake" then
		return nil, nil
	end
	for j = i + 1, StoryPlan.stages(Config, num) do
		local s = StoryPlan.stage(Config, num, j, side, choices)
		if s then
			if s.kind == "scene" or s.kind == "choice" then
				return nil, nil
			elseif ACTOR[s.kind] then
				if (s.at or "boss") == st.focus then
					return j, s
				end
				return nil, nil
			end
		end
	end
	return nil, nil
end

-- The people a camera beat shows in person that nothing else draws: each speaker of the side's lines whose card
-- style is "person", not one of the `foes` (their robot is the scene actor or the kept fake), not a radio call
-- (`comms`), and Lodestar only when the beat does not already stand him somewhere (`lodestar`). Sorted.
function StoryPlan.sceneBodies(
	Config: any,
	num: number,
	i: number,
	step: any,
	side: string,
	choices: { number }?
): { string }
	local A = Config.Story.sceneActors
	local comms = A.comms[num] and A.comms[num][i] or {}
	local seen, out = {}, {}
	for _, l in StoryPlan.sceneLines(step, side, choices) do
		local who = l.who
		local sp = Config.Story.guides.speakers[who]
		if
			not seen[who]
			and sp
			and sp.style == "person"
			and not A.foes[who]
			and not comms[who]
			and not (who == "lodestar" and step.lodestar ~= nil)
		then
			seen[who] = true
			table.insert(out, who)
		end
	end
	table.sort(out)
	return out
end

-- A camera beat's subtitled lines for a side (and the hero's picks, for the `when` lines), by time:
-- { at, who, text }
function StoryPlan.sceneLines(
	step: any,
	side: string,
	choices: { number }?
): { { at: number, who: string, text: string } }
	local out = {}
	local key = sideKey(side)
	for _, l in step.lines or {} do
		local text = l.text or l[key]
		if type(text) == "string" and StoryPlan.lineFor(l, side, choices) then
			table.insert(out, { at = l.at, who = l.who, text = text })
		end
	end
	table.sort(out, function(a, b)
		return a.at < b.at
	end)
	return out
end

-- (polish pass 5, nate 2026-11-23: "dialogue isnt synced") a camera beat's lines on its clock, each given its
-- reading time: a line starts at its own `at`, or once the line before it has been up its reading time
-- (Config.Story.guides.queue: the guide box's own timing, at most `hold`), whichever is later. 189 lines across the
-- acts were cut by the next line (or the beat's end) before they could be read, and each device's guide box then
-- caught up on its own, out of step with the camera and with the other members. Returns the lines and the beat's
-- length (its `seconds`, or the last line's end when that is later).
local function readTime(Config: any, text: string): number
	local q = Config.Story.guides.queue
	return math.min(math.clamp(q.base + #text * q.perChar, q.min, q.max), q.hold)
end
StoryPlan.readTime = readTime

function StoryPlan.sceneTimed(
	Config: any,
	step: any,
	side: string,
	choices: { number }?
): ({ { at: number, who: string, text: string } }, number)
	local out = StoryPlan.sceneLines(step, side, choices)
	local free = 0
	for _, l in out do
		l.at = math.max(l.at, free)
		free = l.at + readTime(Config, l.text)
	end
	return out, math.max(step.seconds or 0, free)
end

-- The beat's length on the server (every member's lines fit): the longest of both sides with no picks, every first
-- option and every second option. (polish pass 36) present: the members watching it ({ { side, choices } }, each
-- member's own side and saved picks, as their device times the lines, StoryHud): the longest of theirs only. The
-- longest of every side and pick held a solo hero's letterbox up to 2.4 s past their last line (Safehouse's offer)
-- with nothing on screen. Empty or nil: as before.
function StoryPlan.sceneSeconds(Config: any, step: any, present: { { any } }?): number
	local n = (Config.Story.saveRoom and Config.Story.saveRoom.choices) or 24
	local best = step.seconds or 0
	if present and #present > 0 then
		for _, p in present do
			local _, len = StoryPlan.sceneTimed(Config, step, p[1], p[2] or table.create(n, 0))
			best = math.max(best, len)
		end
		return best
	end
	for o = 0, 2 do
		local picks = table.create(n, o)
		for _, side in { "hero", "villain" } do
			local _, len = StoryPlan.sceneTimed(Config, step, side, picks)
			best = math.max(best, len)
		end
	end
	return best
end

-- The ending broadcast that plays after clearing mission num (nil for every mission but the act's last). Act 3's
-- finale has one per side (`ending = { hero = ..., villain = ... }`): side picks it (the Vigil's when left out)
function StoryPlan.ending(Config: any, num: number, side: string?): string?
	local m = Config.Story.missions[num]
	local id = m and m.ending
	if type(id) == "table" then
		id = id[sideKey(side or "hero")]
	end
	return if type(id) == "string" and Config.Story.ending[id] then id else nil
end

-- How much progress a step takes
function StoryPlan.need(step: any): number
	local k = step.kind
	if k == "hold" then
		return (step.points or 1) * step.seconds
	elseif k == "break" then
		return step.points or 1
	elseif k == "defeat" then
		local n = 0
		for _, s in step.squads do
			n += s[2]
		end
		return n
	elseif k == "fetch" or k == "photo" or k == "spot" then
		return step.count or 1
	elseif k == "race" then
		return step.checkpoints
	elseif k == "escort" then
		return step.goal
	elseif k == "find" or k == "carry" then
		return step.points or 1 -- missions lane: spots to search, people to carry
	elseif k == "beacon" or k == "scene" then
		return step.seconds
	end
	return 1 -- reach, choice, chase, boss, fake, twin (one per hero, set when they spawn), warframe, talk, deliver
end

-- The mission tracker's lines (stability pass, nate 2026-11-23: "the scanner count in safehouse mission is
-- incorrect"): the text line used to end "(2/9)", the step of the mission, which read as 2 of 9 robots. A step
-- whose goal is a count of things (robots, relays, crates, spots, people, twins) now shows that count, have of
-- need, and the step of the mission moves to the title as STEP n/m.
local COUNTED = { defeat = true, ["break"] = true, find = true, carry = true, twin = true }
StoryPlan.COUNTED = COUNTED

-- "have/need" for a counted step whose goal is more than one thing, else nil (a bar only)
function StoryPlan.countText(kind: string?, have: number?, need: number?): string?
	local n = math.floor(need or 0)
	if not kind or not COUNTED[kind] or n < 2 then
		return nil
	end
	return string.format("%d/%d", math.clamp(math.floor(have or 0), 0, n), n)
end

-- The tracker's text line: the goal, then its count when it has one
function StoryPlan.trackerText(text: string?, kind: string?, have: number?, need: number?): string
	local count = StoryPlan.countText(kind, have, need)
	return if count then string.format("%s  %s", text or "", count) else text or ""
end

-- A choice's option as a side sees it (its label, flag, reputation and cosmetic), or nil
function StoryPlan.option(Config: any, choiceNum: number, side: string, option: number): any?
	local c = Config.Story.choices[choiceNum]
	local list = c and c[sideKey(side)]
	return list and list[option]
end

-- A choice: returns ok and the effects to pay ({ skillPoints, rep = { track, amount }, flag, perk, arena, reward })
-- the first time; a replay pick changes nothing. The pick is saved as 1 or 2 (the side's own options).
function StoryPlan.pick(
	Config: any,
	story: any,
	choiceNum: number,
	option: number,
	side: string
): (boolean, any?)
	local c = Config.Story.choices[choiceNum]
	local o = StoryPlan.option(Config, choiceNum, side, option)
	if not c or not o then
		return false, nil
	end
	if (story.choices[choiceNum] or 0) ~= 0 then
		return false, nil -- already picked (a slot a later act added reads as not yet)
	end
	if StoryPlan.soon(Config, c.act or 1) then
		return false, nil
	end
	story.choices[choiceNum] = option
	local fx: { [string]: any } = {
		skillPoints = c.skillPoints,
		flag = o.flag,
		perk = o.perk,
		arena = o.arena,
		reward = o.reward, -- act1-choices: a title or Credits (StoryService.pay), nothing that changes stats
	}
	if o.rep then
		local track = o.rep[1]
		if track == "side" then
			track = if side == "villain" then "syndicate" else "vigil"
		end
		fx.rep = { track, o.rep[2] }
	end
	if o.perk then
		story.perks = setBit(story.perks, Config.Story.perks[o.perk].bit)
	end
	return true, fx
end

-- The button labels for a choice on a side
function StoryPlan.labels(Config: any, choiceNum: number, side: string): { string }
	local out = {}
	for _, o in Config.Story.choices[choiceNum][sideKey(side)] do
		table.insert(out, o.label)
	end
	return out
end

-- The story flags a character's picks have set ({ [flag] = true }); the side reads the options
function StoryPlan.flags(Config: any, story: any, side: string): { [string]: boolean }
	local out = {}
	for n in Config.Story.choices do
		local o = StoryPlan.option(Config, n, side, story.choices[n] or 0)
		if o and o.flag then
			out[o.flag] = true
		end
	end
	return out
end

function StoryPlan.flag(Config: any, story: any, side: string, name: string): boolean
	return StoryPlan.flags(Config, story, side)[name] == true
end

---------------------------------------------------------------------------
-- Consequences (choices pass, nate's playtest 2026-11-23: "the choices dont even matter either")
---------------------------------------------------------------------------
-- Every option names its `result` (the consequence card right after the pick) and its `later` payoffs
-- ({ mission, ending?, text }). A payoff is real when the data plays it: a `when` line for that pick (and side)
-- in that mission's steps or branches (or the named ending broadcast), or a branch of this choice there whose
-- step for this option differs from the other option's.

-- Does a list of lines hold one for this pick and side?
local function hasWhen(lines: any, choiceNum: number, side: string, option: number): boolean
	for _, l in lines or {} do
		local w = l.when
		if w and w[1] == choiceNum and w[2] == option and l.side == side then
			return true
		end
	end
	return false
end

local function branchStep(m: any, key: string, option: number): any
	local list = m.branches and m.branches[key]
	local b = list and list[option]
	return if b and b.kind ~= "none" then b else nil
end

-- How a `later` payoff plays: "line" (a `when` line), "branch" (a branch that differs by option), "ending" (the
-- ending broadcast's `when` line), or nil when the data does not back it
function StoryPlan.payoff(Config: any, choiceNum: number, side: string, option: number, entry: any): string?
	local S = Config.Story
	local key = sideKey(side)
	if type(entry) ~= "table" then
		return nil
	end
	if entry.ending ~= nil then
		local e = S.ending[entry.ending]
		return if e and hasWhen(e.lines, choiceNum, key, option) then "ending" else nil
	end
	local m = S.missions[entry.mission or 0]
	if not m then
		return nil
	end
	-- (polish pass 10) a stage's radio `when` line counts too: Patch on the radio mid-fight (GuidePlan.stageLines)
	for _, st in m[key] or {} do
		if hasWhen(st.lines, choiceNum, key, option) or hasWhen(st.radio, choiceNum, key, option) then
			return "line"
		end
	end
	for _, st in (m.branches and m.branches[key]) or {} do
		if hasWhen(st.lines, choiceNum, key, option) or hasWhen(st.radio, choiceNum, key, option) then
			return "line"
		end
	end
	for _, st in m[key] or {} do
		if st.kind == "branch" and st.choice == choiceNum then
			local mine, other = branchStep(m, key, option), branchStep(m, key, 3 - option)
			if mine ~= other then
				return "branch"
			end
		end
	end
	return nil
end

-- Problems with the consequences (part of validate): every option of every choice has a result, payoffs that
-- the data really plays, and at least one outside the pick's own mission (or on its act's ending)
function StoryPlan.validateConsequences(Config: any): { string }
	local S = Config.Story
	local out = {}
	for n, c in S.choices do
		local home = S.missions[c.mission]
		if not (home and home.hero) then
			continue -- a choice in a mission with no steps yet (an act that is data only) has nothing to play
		end
		for _, key in { "hero", "villain" } do
			for o, opt in c[key] or {} do
				local where = string.format("choice %d %s %d", n, key, o)
				if type(opt.result) ~= "string" or #opt.result == 0 or #opt.result > 80 then
					table.insert(out, where .. ": a result of 1 to 80 characters")
				end
				local outside = false
				for i, e in opt.later or {} do
					local at = type(e) == "table" and S.missions[e.mission or 0]
					if type(e) == "table" and not (at and (at.hero or e.ending)) then
						continue -- a payoff in a mission this Config leaves out or has no steps for yet (data only)
					end
					local kind = StoryPlan.payoff(Config, n, key, o, e)
					if not kind then
						table.insert(
							out,
							string.format(
								"%s: later[%d] is not played in mission %s",
								where,
								i,
								tostring(e.mission)
							)
						)
					end
					if type(e.text) ~= "string" or #e.text == 0 or #e.text > 80 then
						table.insert(out, string.format("%s: later[%d] text of 1 to 80 characters", where, i))
					end
					if e.ending ~= nil and StoryPlan.ending(Config, e.mission or 0, key) ~= e.ending then
						table.insert(
							out,
							string.format(
								"%s: later[%d] ending %s is not mission %s's",
								where,
								i,
								tostring(e.ending),
								tostring(e.mission)
							)
						)
					end
					if kind and (e.ending ~= nil or (e.mission or 0) ~= c.mission) then
						outside = true
					end
				end
				if not outside then
					table.insert(out, where .. ": no payoff after its own mission")
				end
			end
		end
	end
	local played = {} -- the endings some mission here ends with (a cut-away act's are left out)
	for _, m in S.missions do
		local id = m.ending
		for _, v in (if type(id) == "table" then id else { id }) :: any do
			played[v] = true
		end
	end
	for id, e in S.ending do
		if not played[id] then
			continue
		end
		for i, l in e.lines or {} do
			local w = l.when
			if w ~= nil then
				local c = S.choices[w[1]]
				if
					not c
					or (l.side ~= "hero" and l.side ~= "villain")
					or not (c[l.side] and c[l.side][w[2]])
				then
					table.insert(
						out,
						string.format("ending %s line %d: `when` needs its side's real option", id, i)
					)
				end
			end
		end
	end
	return out
end

-- The consequence card for a pick: { label, result, gains } (gains: the pay as words: Skill Points the first
-- time, reputation, a title, Credits)
function StoryPlan.consequence(Config: any, choiceNum: number, side: string, option: number): any?
	local c = Config.Story.choices[choiceNum]
	local o = StoryPlan.option(Config, choiceNum, side, option)
	if not c or not o then
		return nil
	end
	local W = Config.Story.choiceCard
	local gains = {}
	if (c.skillPoints or 0) > 0 then
		table.insert(gains, string.format(W.points, c.skillPoints))
	end
	if o.rep then
		local track = o.rep[1]
		if track == "side" then
			track = if sideKey(side) == "villain" then "syndicate" else "vigil"
		end
		table.insert(
			gains,
			string.format(W.rep, o.rep[2], string.upper(Config.Story.rep.labels[track] or track))
		)
	end
	local r = o.reward or {}
	if r.title then
		table.insert(gains, string.format(W.titleWord, string.upper(r.title)))
	end
	if r.credits then
		table.insert(gains, string.format(W.credits, r.credits))
	end
	return { label = o.label, result = o.result or "", gains = gains }
end

-- Is a payoff in view yet? (its mission cleared: the ending plays after that same mission)
local function seen(story: any, e: any): boolean
	return StoryPlan.cleared(story, e.mission or 0)
end

-- The Journal's YOUR CHOICES rows for an act, in mission order: { mission, label (nil: not picked yet), result,
-- later = { texts of the payoffs seen so far }, more (payoffs still to come) }
function StoryPlan.choiceLog(Config: any, story: any, side: string, act: number): { any }
	local out = {}
	for _, n in StoryPlan.actChoices(Config, act) do
		local c = Config.Story.choices[n]
		local pick = story.choices[n] or 0
		local o = StoryPlan.option(Config, n, side, pick)
		local row = {
			choice = n,
			mission = c.mission,
			label = o and o.label,
			result = o and o.result,
			later = {},
			more = 0,
		}
		for _, e in (o and o.later) or {} do
			if seen(story, e) then
				table.insert(row.later, e.text)
			else
				row.more += 1
			end
		end
		table.insert(out, row)
	end
	return out
end

-- The payoffs a mission's clear shows on its result card: this hero's earlier picks that pay off in mission
-- num (its own pick's same-mission branch left out: the card names what came back from before)
function StoryPlan.remembered(Config: any, story: any, side: string, num: number): { string }
	local out = {}
	for n, c in Config.Story.choices do
		local o = StoryPlan.option(Config, n, side, story.choices[n] or 0)
		if o and c.mission ~= num then
			for _, e in o.later or {} do
				if e.mission == num and e.ending == nil then
					table.insert(out, e.text)
				end
			end
		end
	end
	return out
end

-- An ending broadcast's lines for a side and its picks, by time (`when` lines read by the hero's own pick)
function StoryPlan.endingLines(Config: any, id: string, side: string, choices: { number }?): { any }
	local e = Config.Story.ending[id]
	local out = {}
	for _, l in (e and e.lines) or {} do
		if StoryPlan.lineFor(l, side, choices) then
			table.insert(out, l)
		end
	end
	table.sort(out, function(a, b)
		return a.at < b.at
	end)
	return out
end
-- Skill Points an act grants in all (Act 1 when act is left out): its choices plus its missions that give
-- one (spec: 8 for Act 1)
function StoryPlan.actSkillPoints(Config: any, act: number?): number
	local a = act or 1
	local n = 0
	for _, c in Config.Story.choices do
		if (c.act or 1) == a then
			n += c.skillPoints
		end
	end
	for _, m in Config.Story.missions do
		if (m.act or 1) == a then
			n += m.skillPoints or 0
		end
	end
	return n
end

-- Mark a first clear; returns true if this was the first
function StoryPlan.clear(story: any, num: number): boolean
	if bit(story.missions, num) then
		return false
	end
	story.missions = setBit(story.missions, num)
	return true
end

-- Reputation: rank 0 to 5 from points
function StoryPlan.repRank(Config: any, points: number): number
	local r = 0
	for i, need in Config.Story.rep.ranks do
		if points >= need then
			r = i
		end
	end
	return r
end

function StoryPlan.repIndex(Config: any, track: string): number
	return table.find(Config.Story.rep.order, track) or 3
end

-- What the journal pins when no side quest chain is tracked: the next story mission (nil once every act that
-- is out is done: a coming-soon act is never pinned). Act 1 reads "Mission 3: Framed"; a later act names
-- itself and counts its missions from 1.
function StoryPlan.pinnedText(Config: any, story: any, _side: string): string?
	local next = StoryPlan.nextMission(Config, story)
	if not next then
		return nil
	end
	local num = next :: number
	local name = Config.Story.missions[num].name
	local act = StoryPlan.actOf(Config, num)
	if act == 1 then
		return string.format("Mission %d: %s", num, name)
	end
	return string.format("Act %d, Mission %d: %s", act, StoryPlan.missionIndex(Config, num), name)
end

-- The city's news screens remember your picks (2026-11-23, EL 840: "the choices dont even matter"): this device's
-- ticker adds a line for each of your `most` latest picks, newest first, from every act (the pick's result line)
function StoryPlan.newsLines(Config: any, story: any, side: string, most: number, prefix: string): { string }
	local out = {}
	if type(story) ~= "table" or type(story.choices) ~= "table" then
		return out
	end
	local all = {}
	for act = 1, 9 do
		if #StoryPlan.actChoices(Config, act) == 0 then
			break
		end
		for _, e in StoryPlan.choiceLog(Config, story, side, act) do
			if e.result and (story.choices[e.choice] or 0) > 0 then
				table.insert(all, e.result)
			end
		end
	end
	for k = #all, math.max(1, #all - most + 1), -1 do
		table.insert(out, prefix .. string.upper(all[k]))
	end
	return out
end

return StoryPlan
