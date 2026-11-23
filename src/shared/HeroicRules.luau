--!strict
-- HeroicRules: the Heroic tier for incidents, events and contracts (Config.Heroic), as plain rules so Lune
-- tests them. From level 40 an activity can roll Heroic: robots `levelBonus` levels higher through the usual
-- robot scaling, one more robot in each squad, `rewardMult` x the Credits and Renown, and a gear roll a
-- couple of item levels higher. Nothing here is sold, and the Heroic pay rides on the same earn maths.
-- * eligible(level), roll(kind, level, rng): may it roll, and did it
-- * robotLevel, squad, pay, gearLevel, time: what Heroic changes
-- * incomeBump(level): the expected Credits and Renown bump over Config.Economy.sim's play model (the
--   economy check in Decisions)
-- * Heroic story replays (Config.Heroic.story, 2026-11-22): storyOpen (Act 3 cleared), canStory (this mission,
--   on this save), storyFoes (the robots' level and health), storyPay, storyLoot, storyCleared / storyMark (the
--   save's heroic bits, mission n at bit n - 1 like story.missions), storyCount, storyAll (every mission of every
--   act that is out, the badge) and storyAct (one act's)

local Progress = if script then require(script.Parent.Progress) else (require :: any)("./Progress")

local HeroicRules = {}

export type Row = { kind: string, n: number }

function HeroicRules.eligible(Config: any, level: number): boolean
	local h = Config.Heroic
	return h ~= nil and h.on == true and level >= h.minLevel
end

-- rng: anything with :next() returning 0..1 (Rng). kind: "incident", "event" or "contract". The roll is
-- always taken, so a seeded rng gives the same rolls after it whatever the level.
function HeroicRules.roll(Config: any, kind: string, level: number, rng: any): boolean
	local r = rng:next()
	if not HeroicRules.eligible(Config, level) then
		return false
	end
	return r < (Config.Heroic.chance[kind] or 0)
end

-- The level its robots spawn at (objects' HP follows the same level)
function HeroicRules.robotLevel(Config: any, level: number, heroic: boolean?): number
	if heroic then
		return level + Config.Heroic.levelBonus
	end
	return level
end

-- One more robot in the squad: added to its first row (a copy; the template is never changed)
function HeroicRules.squad(Config: any, rows: { Row }, heroic: boolean?): { Row }
	local out: { Row } = {}
	for _, r in rows do
		table.insert(out, { kind = r.kind, n = r.n })
	end
	if heroic and out[1] then
		out[1].n += Config.Heroic.extraUnits
	end
	return out
end

-- Credits and Renown after Heroic (rounded); unchanged when not Heroic
function HeroicRules.pay(Config: any, credits: number, renown: number, heroic: boolean?): (number, number)
	if not heroic then
		return credits, renown
	end
	local m = Config.Heroic.rewardMult
	return math.floor(credits * m + 0.5), math.floor(renown * m + 0.5)
end

-- The zone level of the clear's gear roll
function HeroicRules.gearLevel(Config: any, level: number, heroic: boolean?): number
	if not heroic then
		return level
	end
	return math.min(Config.Stats.levelCap, level + Config.Heroic.gearLevels)
end

-- An incident's time limit
function HeroicRules.time(Config: any, seconds: number, heroic: boolean?): number
	if not heroic then
		return seconds
	end
	return math.floor(seconds * Config.Heroic.timeMult + 0.5)
end

-- The expected bump to a hero's Credits and Renown over 30 minutes of the play model (Economy.sim.per30)
-- at this level: incidents roll Heroic at their chance, contract offers at theirs and most are taken;
-- rescues and bosses are unchanged. Returns (credit share, renown share), e.g. 0.08 = +8%.
function HeroicRules.incomeBump(Config: any, level: number): (number, number)
	local sim = Config.Economy.sim.per30
	local h = Config.Heroic
	local function earn(action: string): (number, number)
		return Progress.earn(Config, action, level)
	end
	local ic, ir = earn("incident")
	local rc, rr = earn("rescue")
	local cc, cr = earn("contract")
	local bc, br = earn("bossParticipant")
	local baseC = sim.incident * ic + sim.rescue * rc + sim.contract * cc + sim.boss * bc
	local baseR = sim.incident * ir + sim.rescue * rr + sim.contract * cr + sim.boss * br
	if not HeroicRules.eligible(Config, level) then
		return 0, 0
	end
	local extra = h.rewardMult - 1
	local iShare = h.chance.incident
	local cShare = h.chance.contract * ((h.takeShare and h.takeShare.contract) or 1)
	local addC = sim.incident * ic * iShare * extra + sim.contract * cc * cShare * extra
	local addR = sim.incident * ir * iShare * extra + sim.contract * cr * cShare * extra
	return addC / math.max(baseC, 1), addR / math.max(baseR, 1)
end

---------------------------------------------------------------------------
-- Heroic story replays (Config.Heroic.story)
---------------------------------------------------------------------------

local function hbit(mask: number, n: number): boolean
	return (mask // 2 ^ (n - 1)) % 2 == 1
end

-- Is Heroic open on this save (the toggle shows): Act 3's last mission cleared
function HeroicRules.storyOpen(Config: any, story: any): boolean
	local H = Config.Heroic and Config.Heroic.story
	if not H or H.on ~= true or type(story) ~= "table" then
		return false
	end
	return hbit(story.missions or 0, H.after)
end

-- May this save start mission num on Heroic: Heroic is open, the mission is a story mission and cleared.
-- The prologue (mission 1) replays on Heroic through OpeningService; the rest through MissionService.
function HeroicRules.canStory(Config: any, story: any, num: number): (boolean, string?)
	local m = Config.Story.missions[num]
	if not m then
		return false, "mission"
	end
	if not HeroicRules.storyOpen(Config, story) then
		return false, "heroic"
	end
	if not hbit(story.missions or 0, num) then
		return false, "locked"
	end
	return true, nil
end

-- A Heroic run's robots: (level, health multiplier) from the mission level; unchanged when not Heroic
function HeroicRules.storyFoes(Config: any, level: number, heroic: boolean?): (number, number)
	if not heroic then
		return level, 1
	end
	local H = Config.Heroic.story
	return level + H.levelBonus, H.hpMult
end

-- A Heroic clear's Credits and Renown (rounded); unchanged when not Heroic
function HeroicRules.storyPay(
	Config: any,
	credits: number,
	renown: number,
	heroic: boolean?
): (number, number)
	if not heroic then
		return credits, renown
	end
	local m = Config.Heroic.story.rewardMult
	return math.floor(credits * m + 0.5), math.floor(renown * m + 0.5)
end

-- A mission's first Heroic clear: (loot source, zone level of the roll)
function HeroicRules.storyLoot(Config: any, num: number, level: number): (string, number)
	local H = Config.Heroic.story
	local m = Config.Story.missions[num]
	local source = if m and m.loot == "storyFinale" then H.finaleLoot else H.loot
	return source, math.min(Config.Stats.levelCap, level + H.gearLevels)
end

function HeroicRules.storyCleared(story: any, num: number): boolean
	return type(story) == "table" and hbit(story.heroic or 0, num)
end

-- Mark mission num cleared on Heroic; true the first time
function HeroicRules.storyMark(story: any, num: number): boolean
	if HeroicRules.storyCleared(story, num) then
		return false
	end
	story.heroic = (story.heroic or 0) + 2 ^ (num - 1)
	return true
end

-- How many story missions this save has cleared on Heroic
function HeroicRules.storyCount(Config: any, story: any): number
	local n = 0
	for num in Config.Story.missions do
		if HeroicRules.storyCleared(story, num) then
			n += 1
		end
	end
	return n
end

-- Every mission of one act cleared on Heroic (false for an act that is not out)
function HeroicRules.storyAct(Config: any, story: any, act: number): boolean
	local a = Config.Story.acts[act]
	if not a or a.soon then
		return false
	end
	local any = false
	for num, m in Config.Story.missions do
		if (m.act or 1) == act then
			any = true
			if not HeroicRules.storyCleared(story, num) then
				return false
			end
		end
	end
	return any
end

-- Every story mission of every act that is out (all 18 today) cleared on Heroic: the Heroic Legend badge
function HeroicRules.storyAll(Config: any, story: any): boolean
	local any = false
	for act, a in Config.Story.acts do
		if not a.soon then
			any = true
			if not HeroicRules.storyAct(Config, story, act) then
				return false
			end
		end
	end
	return any
end

return HeroicRules
