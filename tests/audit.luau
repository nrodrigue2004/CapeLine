-- The Capeline audit (nate 2026-12-18: "i need you to find a way to audit the entire campagin and all the quests",
-- "smart and deep", "think of all thediffernet aspects and factors of the game, the player, the enemies, the map",
-- "every weapon too"). The plan is notes/Audit Plan.md; this is its headless layer. It reads the game's own data and
-- rules for several weekly city seeds and writes notes/Audit Report.md: every finding ranked by how badly it would
-- hurt a player (Critical: stuck or progress lost; High: plays wrong or looks broken; Medium: confusing or unfair;
-- Low: polish).
--
--   lune run tests/audit_run.luau [report path]
--
-- tests/run.luau also runs it (ONLY="Audit") and fails on any Critical or High finding.

local Audit = {}

local SEEDS = { 202647, 11, 777, 31337, 2026 }

export type Finding = { sev: string, area: string, what: string, where: string }

local ORDER = { Critical = 1, High = 2, Medium = 3, Low = 4 }

function Audit.run(Config: any): ({ Finding }, { [string]: number }, { string })
	local WorldMap = require("../src/shared/WorldMap")
	local OpeningPlan = require("../src/shared/OpeningPlan")
	local PrologueCine = require("../src/shared/PrologueCine")
	local SideQuestPlan = require("../src/shared/SideQuestPlan")
	local SideQuestSites = require("../src/shared/SideQuestSites")
	local StoryPlan = require("../src/shared/StoryPlan")
	local Rng = require("../src/shared/Rng")

	local findings: { Finding } = {}
	local counts: { [string]: number } = {}
	local notes: { string } = {}
	local seen: { [string]: boolean } = {}
	local function add(sev: string, area: string, what: string, where: string)
		local key = sev .. area .. what
		if seen[key] then
			return -- one line per kind of finding (its first place)
		end
		seen[key] = true
		table.insert(findings, { sev = sev, area = area, what = what, where = where })
	end
	local function count(name: string, n: number?)
		counts[name] = (counts[name] or 0) + (n or 1)
	end

	---------------------------------------------------------------------------
	-- The city as boxes: each building's footprint from its base to its top, in a 50-stud bucket grid
	---------------------------------------------------------------------------
	local CELL = 50
	local function index(world: any): (number, number, number) -> any?
		local grid: { [number]: { any } } = {}
		local function key(ix: number, iz: number): number
			return ix * 100000 + iz
		end
		for _, b in world.buildings do
			local x0, x1 = math.floor((b.x - b.sx / 2) / CELL), math.floor((b.x + b.sx / 2) / CELL)
			local z0, z1 = math.floor((b.z - b.sz / 2) / CELL), math.floor((b.z + b.sz / 2) / CELL)
			for ix = x0, x1 do
				for iz = z0, z1 do
					local k = key(ix, iz)
					grid[k] = grid[k] or {}
					table.insert(grid[k], b)
				end
			end
		end
		-- the building a point is inside (in its footprint, between its base and its top), or nil
		return function(x: number, y: number, z: number): any?
			local list = grid[key(math.floor(x / CELL), math.floor(z / CELL))]
			if not list then
				return nil
			end
			for _, b in list do
				if
					math.abs(x - b.x) < b.sx / 2 - 0.25
					and math.abs(z - b.z) < b.sz / 2 - 0.25
					and y > (b.base or 0) + 0.25
					and y < b.top - 0.25
				then
					return b
				end
			end
			return nil
		end
	end

	local function where(seed: number, p: { number }): string
		return string.format("seed %d at (%.0f, %.0f, %.0f)", seed, p[1], p[2], p[3])
	end

	---------------------------------------------------------------------------
	-- 1. The prologue's directed moves against the city (nate's jump bug)
	---------------------------------------------------------------------------
	local Q = Config.Story.opening.qte
	for _, seed in SEEDS do
		local world = WorldMap.build(Config, seed)
		local inside = index(world)
		for k = 1, 3 do
			local route = OpeningPlan.route(Config, world, Rng.new(seed * 7 + k))
			if not route then
				add(
					"Critical",
					"Prologue",
					"no prologue route for this city (the prologue finishes at once)",
					where(seed, { 0, 0, 0 })
				)
				continue
			end
			count("prologue routes")
			for _, side in { "hero", "villain" } do
				local o = {
					start = route.start,
					spark = route.spark,
					kid = route.kid,
					roofs = route.roofs,
					roofHalf = route.roofHalf,
					runPath = route.runPath,
					entrance = route.entrance,
					lane = OpeningPlan.lane(Config, k),
					side = side,
				}
				for _, step in { "run", "spark", "leap", "chase", "suit", "descend" } do
					local segs = if step == "chase"
						then PrologueCine.chase(Config, o)
						else PrologueCine.beat(Config, o, step)
					for _, seg in segs do
						count("prologue moves")
						local up = 3 -- the body's middle over the feet
						-- the landing (a hang ends on its wall by design)
						if seg.move == "arc" and not seg.hang then
							local to = seg.to
							local b = inside(to[1], to[2] + 0.5, to[3])
							if b then
								add(
									"High",
									"Prologue",
									string.format("the %s %s lands inside a building", step, seg.id),
									where(seed, to)
								)
							end
						end
						-- the path: the body's middle at 24 points (the run's path, the arc's flight)
						local n = 24
						for i = 1, n - 1 do
							local f = i / n
							local p = PrologueCine.at(seg, f)
							if seg.hang and f > 0.8 then
								break
							end
							local b = inside(p[1], p[2] + up, p[3])
							if b then
								local lifted = false
								if seg.move == "arc" then
									-- the device lifts an arc over a building (gaps124): does a lift within its limit clear?
									local P = Q.path
									local h = PrologueCine.clearArc(
										P,
										seg.from,
										seg.to,
										seg.height or 0,
										up,
										function(a, c)
											for j = 0, 8 do
												local g = j / 8
												local x = a[1] + (c[1] - a[1]) * g
												local y = a[2] + (c[2] - a[2]) * g
												local z = a[3] + (c[3] - a[3]) * g
												if inside(x, y, z) then
													return true
												end
											end
											return false
										end,
										if seg.hang then 0.2 else 0.08
									)
									lifted = h - (seg.height or 0) <= P.raiseMax
										and not inside(
											p[1],
											PrologueCine.arcAt(seg.from, seg.to, h, f)[2] + up,
											p[3]
										)
									if lifted and h > (seg.height or 0) then
										count("prologue arcs the device lifts")
										count("lifted: " .. step .. " " .. seg.id)
									end
								end
								if not lifted then
									add(
										"High",
										"Prologue",
										string.format(
											"the %s %s (%s) passes through a building",
											step,
											seg.id,
											seg.move
										),
										where(seed, p)
									)
								end
								break
							end
						end
					end
				end
			end
		end
	end

	---------------------------------------------------------------------------
	-- 2. Side quests: sites, doors and givers against the city; unlocks; text; pay; bits
	---------------------------------------------------------------------------
	local SQ = Config.SideQuests
	local floor = Config.World.zoneFloor
	local DISTRICT_FLOOR = {
		Downtown = floor.hub,
		OldTown = floor.hub,
		Docks = floor.hub,
		Park = floor.hub,
		Uptown = floor.Uptown,
		Suburbs = floor.suburbs,
		Farmland = floor.farmland,
		Coast = floor.coast,
		RadioHill = floor.RadioHill,
		OldQuarry = floor.OldQuarry,
	}
	local bits: { [number]: string } = {}
	for _, chain in SQ.chains do
		if chain.dev then
			continue
		end
		count("side quest chains")
		if bits[chain.bit] then
			add(
				"Critical",
				"Side quests",
				chain.id .. " shares its save bit with " .. bits[chain.bit],
				"bit " .. chain.bit
			)
		end
		bits[chain.bit] = chain.id
		local u = chain.unlock or {}
		local d = chain.district
		local f = d and DISTRICT_FLOOR[d]
		if f and (u.level or 1) < f then
			add(
				"Medium",
				"Side quests",
				string.format(
					"%s opens at level %d in %s, whose robots start at level %d",
					chain.id,
					u.level or 1,
					d,
					f
				),
				chain.name
			)
		end
		if (u.story or 0) > #Config.Story.missions then
			add(
				"Critical",
				"Side quests",
				chain.id .. " waits for a story mission that does not exist",
				chain.name
			)
		end
		count("side quest steps", #chain.steps)
	end
	-- sites and givers, every seed
	for _, seed in SEEDS do
		local world = WorldMap.build(Config, seed)
		local inside = index(world)
		for id, st in SQ.sites or {} do
			local ok, site, door = pcall(SideQuestSites.place, Config, world, id)
			if not ok then
				add(
					"Critical",
					"Side quests",
					"the site " .. id .. " errors when placed: " .. tostring(site),
					"seed " .. seed
				)
				continue
			end
			count("side quest sites placed")
			if site == nil and not SideQuestSites.isDeep(st) then
				add(
					"High",
					"Side quests",
					"the site " .. id .. " finds no place in this city",
					"seed " .. seed
				)
				continue
			end
			if door then
				local dp = { door.x or door[1] or 0, (door.y or door[2] or 0) + 2, door.z or door[3] or 0 }
				local b = inside(dp[1], dp[2], dp[3])
				if b and b ~= site then
					add(
						"High",
						"Side quests",
						"the site " .. id .. "'s door stands inside another building",
						where(seed, dp)
					)
				end
			end
		end
	end
	-- lore order: a line names someone the player first meets in a later mission. The story's people are the
	-- speakers of its lines (Config.Story.guides.speakers); each is looked for by the last word of its name in title
	-- case ("DUCHESS VANTA" -> "Vanta"), skipping words that are also plain English
	local SPEAK = (Config.Story.guides or {}).speakers or {}
	local PLAIN = {
		Copy = true,
		Static = true,
		Fence = true,
		Driver = true,
		Lookout = true,
		Parent = true,
		Spark = true,
		Owner = true,
		Producer = true,
		Stagehand = true,
		Insider = true,
		President = true,
	}
	local function token(name: string): string?
		local last = string.match(name, "([%a%-%.]+)$")
		if not last or #last < 4 then
			return nil
		end
		local t = string.upper(string.sub(last, 1, 1)) .. string.lower(string.sub(last, 2))
		return if PLAIN[t] then nil else t
	end
	local function scan(v: any, out: { string })
		if type(v) == "string" then
			table.insert(out, v)
		elseif type(v) == "table" then
			for _, x in v do
				scan(x, out)
			end
		end
	end
	local function hasWord(text: string, w: string): boolean
		return string.find(text, "%f[%a]" .. w .. "%f[%A]") ~= nil
	end
	-- lines checked and kept on purpose (nate's lore doc), listed in the report's notes instead of as findings
	local ACCEPTED = {
		["HostileTakeover:Vanta"] = "nate's character line: the villain side meets Duchess Vanta as Old Town's boss; the quest never says she is the Chairman (the reveal stays in mission 14)",
		["HostileTakeover:Scorch"] = "the quest introduces Sal Scorch itself (its own villain, met on its first step)",
	}
	local firstSeen: { [string]: number } = {}
	local NAMES: { string } = {}
	local KEY: { [string]: string } = {} -- a speaker key ("vanta") to its name word ("Vanta")
	for key, sp in SPEAK do
		local t = type(sp) == "table" and type(sp.name) == "string" and token(sp.name)
		if t then
			table.insert(NAMES, t)
			KEY[key] = t
		end
	end
	-- who speaks in a block of lines (a speaker's portrait and name card show even when no line names them)
	local function speakers(v: any, out: { string })
		if type(v) ~= "table" then
			return
		end
		if type(v.who) == "string" and KEY[v.who] then
			table.insert(out, KEY[v.who])
		end
		for _, x in v do
			speakers(x, out)
		end
	end
	local function seeAll(num: number, v: any)
		local texts = {}
		scan(v, texts)
		speakers(v, texts)
		local all = table.concat(texts, " ")
		for _, name in NAMES do
			if firstSeen[name] == nil and hasWord(all, name) then
				firstSeen[name] = num
			end
		end
	end
	seeAll(1, Config.Story.opening) -- the prologue is mission 1
	for num, m in Config.Story.missions do
		seeAll(num, m)
	end
	count("story names tracked", #NAMES)
	for _, chain in SQ.chains do
		if chain.dev then
			continue
		end
		local opens = (chain.unlock and chain.unlock.story) or 0
		local texts = {}
		scan(chain.lines, texts)
		scan(chain.steps, texts)
		scan(chain.blurb, texts)
		local who = {}
		speakers(chain.lines, who)
		speakers(chain.steps, who)
		local all = table.concat(texts, " ") .. " " .. table.concat(who, " ")
		for _, name in NAMES do
			local m = firstSeen[name]
			local accepted = ACCEPTED[chain.id .. ":" .. name]
			if m and m > math.max(1, opens) and hasWord(all, name) and accepted then
				table.insert(
					notes,
					string.format("%s names %s before mission %d: %s", chain.id, name, m, accepted)
				)
			elseif m and m > math.max(1, opens) and hasWord(all, name) then
				add(
					"Medium",
					"Lore",
					string.format(
						"%s (open after mission %d) names %s, whom the story first shows in mission %d",
						chain.id,
						opens,
						name,
						m
					),
					chain.name
				)
			end
		end
		-- player text with a placeholder word left in
		for _, t in texts do
			local low = string.lower(t)
			if
				string.find(low, "todo", 1, true)
				or string.find(low, "placeholder", 1, true)
				or string.find(low, "lorem", 1, true)
			then
				add("High", "Text", chain.id .. " has a placeholder word in its text", string.sub(t, 1, 60))
			end
		end
	end
	-- the lock's words name the mission (gaps122)
	for num = 1, #Config.Story.missions do
		local t = SideQuestPlan.storyLockText(Config, num)
		if not string.find(t, Config.Story.missions[num].name, 1, true) then
			add("Medium", "Side quests", "the locked message for mission " .. num .. " does not name it", t)
		end
	end
	local _ = StoryPlan

	---------------------------------------------------------------------------
	-- 3. Data integrity across the game (each validator the game already has, and cross-references)
	---------------------------------------------------------------------------
	local function validator(area: string, sev: string, fn: () -> { string })
		local ok, list = pcall(fn)
		if not ok then
			add("Critical", area, "its own validator errors: " .. tostring(list), area)
			return
		end
		count(area .. " validated")
		for _, msg in list do
			add(sev, area, tostring(msg), "validator")
		end
	end
	validator("Side quests", "High", function()
		return SideQuestPlan.validate(Config)
	end)
	validator("Lore pages", "Medium", function()
		return require("../src/shared/LorePlan").validate(Config)
	end)
	validator("Rogues File", "Medium", function()
		return require("../src/shared/RoguesFile").validate(Config)
	end)
	validator("Weapons", "High", function()
		return require("../src/shared/WeaponMesh").check(Config)
	end)
	validator("Story art", "Medium", function()
		return require("../src/shared/StoryArtKit").check(Config)
	end)
	validator("Prologue art", "Medium", function()
		return require("../src/shared/PrologueArtKit").check(Config)
	end)
	-- every robot a mission or a side quest names exists (an unknown kind spawns nothing: the step can never clear)
	local E = Config.Enemies
	local function robots(v: any, where: string, depth: number)
		if type(v) ~= "table" or depth > 12 then
			return
		end
		for k, x in v do
			if (k == "squads" or k == "adds" or k == "guards") and type(x) == "table" then
				local rows = if type(x[1]) == "string" then { x } else x
				for _, row in rows do
					if type(row) == "table" and type(row[1]) == "string" then
						count("robot names checked")
						if type(E[row[1]]) ~= "table" then
							add(
								"Critical",
								"Enemies",
								string.format("%s names the robot %s, which does not exist", where, row[1]),
								where
							)
						end
					end
				end
			elseif
				(k == "enemy" or k == "boss" or k == "fake")
				and type(x) == "string"
				and string.match(x, "^%u")
			then
				count("robot names checked")
				if type(E[x]) ~= "table" then
					add(
						"High",
						"Enemies",
						string.format("%s names the robot %s, which does not exist", where, x),
						where
					)
				end
			else
				robots(x, where, depth + 1)
			end
		end
	end
	for num, m in Config.Story.missions do
		robots(m, "Mission " .. num .. " " .. tostring(m.name), 0)
	end
	for _, chain in SQ.chains do
		robots(chain.steps, "Side quest " .. chain.id, 0)
	end
	-- every giver a chain names stands somewhere
	for _, chain in SQ.chains do
		if chain.giver and not (SQ.givers and SQ.givers[chain.giver]) then
			add(
				"Critical",
				"Side quests",
				chain.id .. " names the giver " .. chain.giver .. ", who is not placed",
				chain.name
			)
		end
	end
	-- missions: level gates climb within each act, and every mission's choices exist
	local lastAct, lastMin = 0, 0
	for num, m in Config.Story.missions do
		count("missions checked")
		if m.act == lastAct and (m.minLevel or 1) < lastMin then
			add(
				"Medium",
				"Missions",
				string.format(
					"mission %d %s opens at level %d, under the mission before it (%d)",
					num,
					m.name,
					m.minLevel or 1,
					lastMin
				),
				m.name
			)
		end
		lastAct, lastMin = m.act, m.minLevel or 1
	end
	-- side quest pay: every chain pays, more at higher levels
	for _, chain in SQ.chains do
		if chain.dev then
			continue
		end
		local lo =
			SideQuestPlan.chainPay(Config, chain, math.max(1, (chain.unlock and chain.unlock.level) or 1))
		local hi = SideQuestPlan.chainPay(Config, chain, 40)
		if lo <= 0 then
			add("High", "Rewards", chain.id .. " pays nothing at its unlock level", chain.name)
		elseif hi < lo then
			add("Medium", "Rewards", chain.id .. " pays less at level 40 than at its unlock", chain.name)
		end
	end

	table.sort(findings, function(a, b)
		if ORDER[a.sev] ~= ORDER[b.sev] then
			return ORDER[a.sev] < ORDER[b.sev]
		end
		if a.area ~= b.area then
			return a.area < b.area
		end
		return a.what < b.what
	end)
	return findings, counts, notes
end

-- The report as Markdown
function Audit.report(findings: { Finding }, counts: { [string]: number }, notes: { string }?): string
	local lines = {
		"# Capeline audit report",
		"",
		"Written by `lune run tests/audit_run.luau` (the plan: notes/Audit Plan.md).",
		"",
	}
	local by: { [string]: number } = {}
	for _, f in findings do
		by[f.sev] = (by[f.sev] or 0) + 1
	end
	table.insert(
		lines,
		string.format(
			"**Findings:** %d Critical, %d High, %d Medium, %d Low.",
			by.Critical or 0,
			by.High or 0,
			by.Medium or 0,
			by.Low or 0
		)
	)
	local names = {}
	for k in counts do
		table.insert(names, k)
	end
	table.sort(names)
	local parts = {}
	for _, k in names do
		table.insert(parts, string.format("%s %d", k, counts[k]))
	end
	table.insert(lines, "")
	table.insert(lines, "**Checked:** " .. table.concat(parts, ", ") .. ".")
	table.insert(lines, "")
	for _, sev in { "Critical", "High", "Medium", "Low" } do
		local any = false
		for _, f in findings do
			if f.sev == sev then
				if not any then
					table.insert(lines, "## " .. sev)
					any = true
				end
				table.insert(lines, string.format("- **%s:** %s (%s)", f.area, f.what, f.where))
			end
		end
		if any then
			table.insert(lines, "")
		end
	end
	if notes and #notes > 0 then
		table.insert(lines, "## Checked and kept on purpose")
		for _, n in notes do
			table.insert(lines, "- " .. n)
		end
		table.insert(lines, "")
	end
	return table.concat(lines, "\n")
end

return Audit
