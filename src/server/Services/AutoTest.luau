-- AutoTest (Studio only; nate 2026-12-18: "i need you to find a way to audit the entire campagin and all the quests
-- for capeline, because im not doign allat", "smart and deep"). The in-Studio layer of notes/Audit Plan.md: the Dev
-- panel's AUTO-TEST ALL runs it once in a play test and puts a report card on screen (and the same lines in the
-- Output and in ReplicatedStorage.AutoTestReport). It checks the city this server really built:
-- * the prologue: every directed move of three routes, both sides (the run, the Spark, the big leap, every chase hop,
--   the ledge and its climb, the drop): the body's line against the real buildings (big still parts only), with the
--   lift the device gives an arc (Shared.PrologueCine.clearArc), and each landing against the real roof;
-- * every side quest chain, both sides, step by step on the real SideQuestService (the Dev panel's jump, then the
--   step finished as the Dev panel does): the step comes up, each goal's spot stands on ground and in the open (not
--   inside a building, not floating), and no script error fires while it runs;
-- * every story mission after the prologue, both sides, stage by stage on the real MissionService: it starts, each
--   stage comes up, it ends, with no script error.
-- The tester's save is copied first and put back at the end (story, side quests, wallet, level): the run changes
-- nothing that lasts. How a step looks (a pose, a shot, an effect) is for nate's eyes; this finds what is broken.

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local OpeningPlan = require(Shared:WaitForChild("OpeningPlan"))
local PrologueCine = require(Shared:WaitForChild("PrologueCine"))
local SideQuestPlan = require(Shared:WaitForChild("SideQuestPlan"))
local StoryPlan = require(Shared:WaitForChild("StoryPlan"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))
local Rng = require(Shared:WaitForChild("Rng"))

local AutoTest = {}

local running = false
local AIR = { race = true, reach = true, beacon = true, chase = true, escort = true } -- spots meant to be off the ground

type Line = { sev: string, what: string }

local function deepCopy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = deepCopy(x)
	end
	return out
end

local function cityParts(): { Instance }
	local list: { Instance } = {}
	local city = Workspace:FindFirstChild("City")
	if city then
		table.insert(list, city)
	end
	table.insert(list, Workspace.Terrain)
	return list
end

-- the first big still part between a and b (buildings, roofs, walls; never cars, people or small props), or nil
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
local function blockCast(a: Vector3, b: Vector3): RaycastResult?
	params.FilterDescendantsInstances = cityParts()
	local origin, left = a, b - a
	for _ = 1, 6 do
		if left.Magnitude < 0.05 then
			return nil
		end
		local hit = Workspace:Raycast(origin, left, params)
		if not hit then
			return nil
		end
		local p = hit.Instance
		local big = p == Workspace.Terrain
			or (
				p:IsA("BasePart")
				and p.Anchored
				and p.CanCollide
				and p.Transparency < 0.9
				and math.max(p.Size.X, p.Size.Y, p.Size.Z) >= 8
			)
		if big then
			return hit
		end
		local went = (hit.Position - origin).Magnitude + 0.05
		origin = origin + left.Unit * went
		left = left.Unit * math.max(0, left.Magnitude - went)
	end
	return nil
end

-- is a body standing at feet point p inside a big still part?
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
local function insideAt(p: Vector3): boolean
	local city = Workspace:FindFirstChild("City")
	if not city then
		return false
	end
	overlap.FilterDescendantsInstances = { city }
	for _, part in
		Workspace:GetPartBoundsInBox(
			CFrame.new(p + Vector3.new(0, 2.6, 0)),
			Vector3.new(1.2, 3, 1.2),
			overlap
		)
	do
		if part.Anchored and part.CanCollide and math.max(part.Size.X, part.Size.Y, part.Size.Z) >= 8 then
			return true
		end
	end
	return false
end

local function fmt(p: Vector3): string
	return string.format("(%.0f, %.0f, %.0f)", p.X, p.Y, p.Z)
end

---------------------------------------------------------------------------
-- The prologue's directed moves against the real city
---------------------------------------------------------------------------
local function prologue(out: { Line }, tally: { [string]: number })
	local world = require(script.Parent.CityBuilder).world
	if not world then
		table.insert(out, { sev = "Critical", what = "Prologue: the city is not built yet" })
		return
	end
	local P = Config.Story.opening.qte.path
	local seenWhat: { [string]: boolean } = {}
	local function note(sev: string, what: string)
		if not seenWhat[what] then
			seenWhat[what] = true
			table.insert(out, { sev = sev, what = what })
		end
	end
	for k = 1, 3 do
		local route = OpeningPlan.route(Config, world, Rng.new(k * 101))
		if not route then
			note("Critical", "Prologue: no route in this city (the prologue would finish at once)")
			continue
		end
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
					tally.prologue = (tally.prologue or 0) + 1
					local up = 3
					if seg.move == "arc" then
						local h, clear = PrologueCine.clearArc(
							P,
							seg.from,
							seg.to,
							seg.height or 0,
							up,
							function(a, b)
								return blockCast(Vector3.new(a[1], a[2], a[3]), Vector3.new(b[1], b[2], b[3]))
									~= nil
							end,
							if seg.hang then 0.2 else 0.08
						)
						if not clear then
							note(
								"High",
								string.format(
									"Prologue: the %s %s goes through a building even lifted %d studs",
									step,
									seg.id,
									math.floor(h - (seg.height or 0))
								)
							)
						end
					elseif seg.move == "run" then
						for i = 1, 23 do
							local a, b = PrologueCine.at(seg, (i - 1) / 24), PrologueCine.at(seg, i / 24)
							if
								blockCast(
									Vector3.new(a[1], a[2] + up, a[3]),
									Vector3.new(b[1], b[2] + up, b[3])
								)
							then
								note(
									"High",
									string.format("Prologue: the %s %s runs through a building", step, seg.id)
								)
								break
							end
						end
					end
					if seg.move ~= "stand" and not seg.hang then
						local to = Vector3.new(seg.to[1], seg.to[2], seg.to[3])
						local hit = blockCast(to + Vector3.new(0, 14, 0), to - Vector3.new(0, 20, 0))
						if not hit then
							note(
								"High",
								string.format(
									"Prologue: the %s %s lands over nothing at %s",
									step,
									seg.id,
									fmt(to)
								)
							)
						elseif math.abs(hit.Position.Y - to.Y) > P.match then
							note(
								"Medium",
								string.format(
									"Prologue: the %s %s lands %.1f studs off the real roof (the device corrects it)",
									step,
									seg.id,
									hit.Position.Y - to.Y
								)
							)
						end
					end
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Side quests and missions, played step by step
---------------------------------------------------------------------------
local function waitFor(fn: () -> boolean, seconds: number): boolean
	local untilT = os.clock() + seconds
	while os.clock() < untilT do
		if fn() then
			return true
		end
		task.wait(0.1)
	end
	return fn()
end

local function sideQuests(
	player: Player,
	out: { Line },
	tally: { [string]: number },
	errors: { string },
	status: (string) -> ()
)
	local SideQuestService = require(script.Parent.SideQuestService)
	local StoryService = require(script.Parent.StoryService)
	local SQ = Config.SideQuests
	for _, side in { "hero", "villain" } do
		StoryService.setSide(player, side)
		for i, chain in SQ.chains do
			if
				chain.dev
				or (SQ.bench or {})[chain.id]
				or (chain.unlock and chain.unlock.side and chain.unlock.side ~= side)
			then
				continue -- (a chain for the other side only is walked on its own side)
			end
			status(string.format("Side quests (%s): %d/%d %s", side, i, #SQ.chains, chain.name))
			local errAt = #errors
			local okRun, why = pcall(function()
				SideQuestService.dev(player, 300 + i)
				for idx = 1, #chain.steps do
					local up = waitFor(function()
						local g = SideQuestService._groupOf(player)
						return g ~= nil and g.chain.id == chain.id and g.idx == idx
					end, 12)
					if not up then
						table.insert(out, {
							sev = "Critical",
							what = string.format("%s (%s): step %d never came up", chain.name, side, idx),
						})
						return
					end
					local g = SideQuestService._groupOf(player)
					for _, goal in g.goals do
						local t = goal.target
						local kind = goal.st and goal.st.kind or "?"
						if typeof(t) == "Vector3" and not g.deep then
							tally.spots = (tally.spots or 0) + 1
							if insideAt(t) then
								table.insert(out, {
									sev = "High",
									what = string.format(
										"%s (%s) step %d (%s): its spot %s is inside a building",
										chain.name,
										side,
										idx,
										kind,
										fmt(t)
									),
								})
							elseif not AIR[kind] then
								local hit = blockCast(t + Vector3.new(0, 3, 0), t - Vector3.new(0, 30, 0))
								if not hit then
									table.insert(out, {
										sev = "High",
										what = string.format(
											"%s (%s) step %d (%s): nothing to stand on under %s",
											chain.name,
											side,
											idx,
											kind,
											fmt(t)
										),
									})
								elseif t.Y - hit.Position.Y > 8 then
									table.insert(out, {
										sev = "Medium",
										what = string.format(
											"%s (%s) step %d (%s): its spot floats %.0f studs up",
											chain.name,
											side,
											idx,
											kind,
											t.Y - hit.Position.Y
										),
									})
								end
							end
						end
					end
					tally.steps = (tally.steps or 0) + 1
					SideQuestService.skipStep(player)
					task.wait(0.3)
				end
			end)
			if not okRun then
				table.insert(out, {
					sev = "Critical",
					what = string.format("%s (%s): the run errored: %s", chain.name, side, tostring(why)),
				})
			end
			for e = errAt + 1, #errors do
				table.insert(out, {
					sev = "Critical",
					what = string.format("%s (%s): script error: %s", chain.name, side, errors[e]),
				})
			end
			tally.chains = (tally.chains or 0) + 1
			SideQuestService.dev(player, 2) -- leave the group
		end
	end
end

local function missions(
	player: Player,
	out: { Line },
	tally: { [string]: number },
	errors: { string },
	status: (string) -> ()
)
	local MissionService = require(script.Parent.MissionService)
	local StoryService = require(script.Parent.StoryService)
	local HeroService = require(script.Parent.HeroService)
	for num, m in Config.Story.missions do
		if m.opening or m.soon then
			continue
		end
		for _, side in { "hero", "villain" } do
			status(string.format("Missions: %d/%d %s (%s)", num, #Config.Story.missions, m.name, side))
			local errAt = #errors
			local okRun, why = pcall(function()
				MissionService.leave(player)
				task.wait(0.5)
				local story = StoryService.story(player)
				local hero = HeroService.get(player)
				StoryService.setSide(player, side)
				story.opening = 1
				for n = 1, num - 1 do
					StoryPlan.clear(story, n)
				end
				if hero.level < (m.minLevel or 1) then
					HeroService.setLevel(hero, m.minLevel)
				end
				StoryService.changed(player)
				task.wait(0.3)
				local ok, why2 = MissionService.enter(player, num)
				if not ok then
					table.insert(out, {
						sev = "Critical",
						what = string.format(
							"Mission %d %s (%s): would not start (%s)",
							num,
							m.name,
							side,
							tostring(why2)
						),
					})
					return
				end
				if not waitFor(function()
					return MissionService.runOf(player) ~= nil
				end, 15) then
					table.insert(out, {
						sev = "Critical",
						what = string.format("Mission %d %s (%s): no run after starting", num, m.name, side),
					})
					return
				end
				local _, stages = MissionService.stageOf(player)
				for s = 1, stages + 2 do
					local run = MissionService.runOf(player)
					if not run or run.done then
						break
					end
					local before = MissionService.stageOf(player)
					MissionService.skipStep(player)
					tally.stages = (tally.stages or 0) + 1
					local moved = waitFor(function()
						local r = MissionService.runOf(player)
						return r == nil or r.done or MissionService.stageOf(player) ~= before
					end, 12)
					if not moved then
						table.insert(out, {
							sev = "Critical",
							what = string.format(
								"Mission %d %s (%s): stuck at stage %d",
								num,
								m.name,
								side,
								s
							),
						})
						break
					end
				end
				tally.missions = (tally.missions or 0) + 1
			end)
			if not okRun then
				table.insert(out, {
					sev = "Critical",
					what = string.format("Mission %d (%s): the run errored: %s", num, side, tostring(why)),
				})
			end
			for e = errAt + 1, #errors do
				table.insert(out, {
					sev = "Critical",
					what = string.format(
						"Mission %d %s (%s): script error: %s",
						num,
						m.name,
						side,
						errors[e]
					),
				})
			end
			pcall(MissionService.leave, player)
		end
	end
end

---------------------------------------------------------------------------
-- The report card
---------------------------------------------------------------------------
local function card(player: Player): (TextLabel, ScrollingFrame)
	local pg = player:FindFirstChildOfClass("PlayerGui")
	local old = pg and pg:FindFirstChild("AutoTestReport")
	if old then
		old:Destroy()
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "AutoTestReport"
	gui.DisplayOrder = 500
	gui.ResetOnSpawn = false
	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromScale(0.8, 0.8)
	panel.BackgroundColor3 = Color3.fromRGB(255, 247, 224)
	panel.Parent = gui
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Parent = panel
	local head = Instance.new("TextLabel")
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, -20, 0, 60)
	head.Position = UDim2.fromOffset(10, 6)
	head.Font = Enum.Font.GothamBold
	head.TextScaled = true
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.TextColor3 = Color3.fromRGB(17, 17, 17)
	head.Text = "AUTO-TEST ALL: starting"
	head.Parent = panel
	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(10, 72)
	list.Size = UDim2.new(1, -20, 1, -82)
	list.BackgroundTransparency = 1
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.ScrollBarThickness = 8
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.Parent = list
	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 8)
	close.Size = UDim2.fromOffset(90, 40)
	close.Text = "CLOSE"
	close.Font = Enum.Font.GothamBold
	close.TextScaled = true
	close.Parent = panel
	close.Activated:Connect(function()
		gui:Destroy()
	end)
	gui.Parent = pg
	return head, list
end

-- The report card's lines, worst first, the counts on its head line, the same text in the Output and in
-- ReplicatedStorage.AutoTestReport (both AUTO-TEST ALL and LIVE CHECK)
local function report(head: TextLabel, list: ScrollingFrame, out: { Line }, title: string, facts: string)
	local order = { Critical = 1, High = 2, Medium = 3, Low = 4, Pass = 5 }
	table.sort(out, function(a, b)
		return (order[a.sev] or 9) < (order[b.sev] or 9)
	end)
	local n = { Critical = 0, High = 0, Medium = 0, Low = 0 }
	for _, l in out do
		n[l.sev] = (n[l.sev] or 0) + 1
	end
	local summary = string.format("%d Critical, %d High, %d Medium | %s", n.Critical, n.High, n.Medium, facts)
	head.Text = title .. ": done. " .. summary
	local lines = { title .. " " .. Config.Version.build, summary }
	local problems = 0
	for i, l in out do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -10, 0, 24)
		t.Font = Enum.Font.Gotham
		t.TextSize = 16
		t.TextWrapped = true
		t.AutomaticSize = Enum.AutomaticSize.Y
		t.TextXAlignment = Enum.TextXAlignment.Left
		t.TextColor3 = if l.sev == "Critical"
			then Color3.fromRGB(190, 30, 30)
			elseif l.sev == "High" then Color3.fromRGB(170, 90, 0)
			elseif l.sev == "Pass" then Color3.fromRGB(20, 120, 40)
			else Color3.fromRGB(40, 40, 40)
		t.Text = (if l.sev == "Pass" then "OK" else l.sev) .. ": " .. l.what
		t.LayoutOrder = i
		t.Parent = list
		table.insert(lines, t.Text)
		if l.sev ~= "Pass" then
			problems += 1
		end
	end
	if problems == 0 then
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, -10, 0, 30)
		t.Font = Enum.Font.GothamBold
		t.TextSize = 20
		t.TextColor3 = Color3.fromRGB(20, 120, 40)
		t.Text = "Everything passed."
		t.LayoutOrder = -1
		t.Parent = list
	end
	local text = table.concat(lines, "\n")
	local v = ReplicatedStorage:FindFirstChild("AutoTestReport") :: StringValue?
	if not v then
		v = Instance.new("StringValue")
		v.Name = "AutoTestReport"
		v.Parent = ReplicatedStorage
	end
	(v :: StringValue).Value = text
	print("[AutoTest]\n" .. text)
end

function AutoTest.run(player: Player)
	if running or not RunService:IsStudio() then
		return
	end
	running = true
	local DataService = require(script.Parent.DataService)
	local HeroService = require(script.Parent.HeroService)
	local head, list = card(player)
	local function status(s: string)
		head.Text = "AUTO-TEST ALL: " .. s
	end
	-- the tester's save, kept to put back
	local profile = DataService.get(player)
	local saved = profile and deepCopy(profile)
	local errors: { string } = {}
	local conn = LogService.MessageOut:Connect(function(msg: string, kind: Enum.MessageType)
		if kind == Enum.MessageType.MessageError and not string.find(msg, "AutoTest", 1, true) then
			table.insert(errors, string.sub(msg, 1, 160))
		end
	end)
	local out: { Line } = {}
	local tally: { [string]: number } = {}
	local t0 = os.clock()
	status("the prologue's moves against the real city")
	local ok1, e1 = pcall(prologue, out, tally)
	if not ok1 then
		table.insert(out, { sev = "Critical", what = "Prologue check errored: " .. tostring(e1) })
	end
	local ok2, e2 = pcall(sideQuests, player, out, tally, errors, status)
	if not ok2 then
		table.insert(out, { sev = "Critical", what = "Side quest walk errored: " .. tostring(e2) })
	end
	local ok3, e3 = pcall(missions, player, out, tally, errors, status)
	if not ok3 then
		table.insert(out, { sev = "Critical", what = "Mission walk errored: " .. tostring(e3) })
	end
	conn:Disconnect()
	-- put the save back
	if profile and saved then
		for k in profile do
			profile[k] = nil
		end
		for k, v in saved do
			profile[k] = v
		end
		local hero = HeroService.get(player)
		if hero then
			pcall(HeroService.applyProfile, hero, ProfileSchema.active(profile), profile.currency)
		end
		pcall(DataService.changed, player)
	end
	local summary = string.format(
		"%d chains, %d quest steps, %d spots, %d missions, %d stages, %d prologue moves | %.0f s",
		tally.chains or 0,
		tally.steps or 0,
		tally.spots or 0,
		tally.missions or 0,
		tally.stages or 0,
		tally.prologue or 0,
		os.clock() - t0
	)
	report(head, list, out, "AUTO-TEST ALL", summary)
	running = false
end

-- LIVE CHECK (nate 2026-12-18, via the coordinator: publish privately first, "Ok yeah great idea"): what only a real
-- Roblox server can show, run once by the place's owner in the privately published game (a small LIVE CHECK button
-- only the owner sees; any Studio test too). Nothing is bought and nothing of the tester's changes:
-- * saves: DataStores are on (not the memory fallback), the tester's own save writes, and a test key on its own
--   store is written, read back the same and removed;
-- * Robux: every developer product and game pass in Config.Shop has its id, Roblox knows it, its price matches the
--   shop's and a pass is for sale;
-- * load: bots fill the server to 30 heroes for a while (LoadBots), then go: the server's frame time, its worst
--   frame, memory and send rate against the limits below, and any script error while it ran.
local LIVE = {
	probeStore = "Capeline_LiveCheck_v1",
	loadHeroes = 30, -- the spec's server size
	loadSeconds = 45,
	frameMs = 22, -- a server frame slower than this on average (under about 45 a second) is High
	worstMs = 250, -- one frame this long is a hitch players feel (Medium)
	memoryMb = 3500, -- Roblox servers start to struggle well before their ceiling (Medium past this)
}
AutoTest.LIVE = LIVE

function AutoTest.isOwner(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	if game.CreatorType == Enum.CreatorType.User then
		return player.UserId == game.CreatorId
	end
	local ok, rank = pcall(player.GetRankInGroup, player, game.CreatorId)
	return ok and rank == 255
end

local function liveSaves(player: Player, out: { Line })
	local DataService = require(script.Parent.DataService)
	if DataService.isMemoryMode() then
		table.insert(out, {
			sev = "Critical",
			what = "Saves are off on this server (DataStores could not be reached): turn on Studio access to API services"
				.. " in Game Settings, Security, then publish again",
		})
		return
	end
	table.insert(out, { sev = "Pass", what = "DataStores are on" })
	if DataService.save(player) then
		table.insert(out, { sev = "Pass", what = "Your own save wrote" })
	else
		table.insert(out, { sev = "High", what = "Your own save did not write (DataService.save failed)" })
	end
	local DataStoreService = game:GetService("DataStoreService")
	local store = DataStoreService:GetDataStore(LIVE.probeStore)
	local key = "probe_" .. string.sub(game.JobId ~= "" and game.JobId or "studio", 1, 36)
	local value = { n = math.random(1, 1e6), t = os.time() }
	local t0 = os.clock()
	local okSet, eSet = pcall(store.SetAsync, store, key, value)
	if not okSet then
		table.insert(out, { sev = "Critical", what = "A test save would not write: " .. tostring(eSet) })
		return
	end
	local okGet, got = pcall(store.GetAsync, store, key)
	local ms = (os.clock() - t0) * 1000
	if not okGet then
		table.insert(out, { sev = "Critical", what = "A test save would not read back: " .. tostring(got) })
	elseif type(got) ~= "table" or got.n ~= value.n then
		table.insert(
			out,
			{ sev = "Critical", what = "A test save read back different from what was written" }
		)
	else
		table.insert(
			out,
			{ sev = "Pass", what = string.format("A test save wrote and read back the same (%.0f ms)", ms) }
		)
	end
	pcall(store.RemoveAsync, store, key)
end

local function liveRobux(out: { Line }, tally: { [string]: number })
	local MarketplaceService = game:GetService("MarketplaceService")
	local missing: { string } = {}
	local good = 0
	local function check(key: string, row: any, info: Enum.InfoType, pass: boolean)
		tally.robux = (tally.robux or 0) + 1
		if (row.id or 0) == 0 then
			table.insert(missing, key)
			return
		end
		local ok, p = pcall(MarketplaceService.GetProductInfo, MarketplaceService, row.id, info)
		if not ok or type(p) ~= "table" then
			table.insert(out, {
				sev = "High",
				what = string.format(
					"%s (id %d): Roblox does not know this %s",
					key,
					row.id,
					if pass then "pass" else "product"
				),
			})
			return
		end
		if row.robux and p.PriceInRobux ~= row.robux then
			table.insert(out, {
				sev = "Medium",
				what = string.format(
					"%s: Roblox sells it for %s Robux, the shop shows %d",
					key,
					tostring(p.PriceInRobux),
					row.robux
				),
			})
		elseif pass and p.IsForSale == false then
			table.insert(out, { sev = "High", what = key .. ": the pass is not for sale" })
		else
			good += 1
		end
		task.wait(0.15) -- Roblox limits how fast these are asked
	end
	for key, row in Config.Shop.products do
		check(key, row, Enum.InfoType.Product, false)
	end
	for key, row in Config.Shop.passes do
		check(
			key,
			row,
			if row.product then Enum.InfoType.Product else Enum.InfoType.GamePass,
			not row.product
		)
	end
	if #missing > 0 then
		table.sort(missing)
		table.insert(out, {
			sev = "High",
			what = string.format(
				"%d Robux items are not created yet (their id is 0 in Config.Shop): %s",
				#missing,
				table.concat(missing, ", ")
			),
		})
	end
	if good > 0 then
		table.insert(out, { sev = "Pass", what = string.format("%d Robux items are set up right", good) })
	end
end

local function liveLoad(out: { Line }, tally: { [string]: number }, status: (string) -> ())
	local Players = game:GetService("Players")
	local Stats = game:GetService("Stats")
	local LoadBots = require(script.Parent.LoadBots)
	local add = math.max(0, LIVE.loadHeroes - #Players:GetPlayers() - LoadBots.count())
	LoadBots.spawn(add)
	tally.bots = LoadBots.count()
	status(string.format("%d bots fighting for %d s", tally.bots, LIVE.loadSeconds))
	local frames, total, worst = 0, 0, 0
	local memPeak, sendPeak = 0, 0
	local conn = RunService.Heartbeat:Connect(function(dt)
		frames += 1
		total += dt * 1000
		worst = math.max(worst, dt * 1000)
	end)
	task.wait(3) -- the bots' first spawn hitch is not the server's steady state
	frames, total, worst = 0, 0, 0
	local t0 = os.clock()
	while os.clock() - t0 < LIVE.loadSeconds do
		memPeak = math.max(memPeak, Stats:GetTotalMemoryUsageMb())
		sendPeak = math.max(sendPeak, Stats.DataSendKbps)
		task.wait(1)
	end
	conn:Disconnect()
	LoadBots.clear()
	local avg = if frames > 0 then total / frames else 0
	local facts = string.format(
		"%d heroes: frame %.1f ms average, worst %.0f ms, memory %.0f MB, sending %.0f kbps",
		#Players:GetPlayers() + tally.bots,
		avg,
		worst,
		memPeak,
		sendPeak
	)
	if avg > LIVE.frameMs then
		table.insert(out, { sev = "High", what = "The server slows under a full load: " .. facts })
	elseif worst > LIVE.worstMs then
		table.insert(out, { sev = "Medium", what = "The server hitches under a full load: " .. facts })
	elseif memPeak > LIVE.memoryMb then
		table.insert(out, { sev = "Medium", what = "Memory runs high under a full load: " .. facts })
	else
		table.insert(out, { sev = "Pass", what = "Full server holds up: " .. facts })
	end
end

function AutoTest.live(player: Player)
	if running or not AutoTest.isOwner(player) then
		return
	end
	running = true
	local head, list = card(player)
	local function status(s: string)
		head.Text = "LIVE CHECK: " .. s
	end
	local errors: { string } = {}
	local conn = LogService.MessageOut:Connect(function(msg: string, kind: Enum.MessageType)
		if kind == Enum.MessageType.MessageError and not string.find(msg, "AutoTest", 1, true) then
			table.insert(errors, string.sub(msg, 1, 160))
		end
	end)
	local out: { Line } = {}
	local tally: { [string]: number } = {}
	local t0 = os.clock()
	status("saves")
	local ok1, e1 = pcall(liveSaves, player, out)
	if not ok1 then
		table.insert(out, { sev = "Critical", what = "The save check errored: " .. tostring(e1) })
	end
	status("Robux products and passes")
	local ok2, e2 = pcall(liveRobux, out, tally)
	if not ok2 then
		table.insert(out, { sev = "Critical", what = "The Robux check errored: " .. tostring(e2) })
	end
	local ok3, e3 = pcall(liveLoad, out, tally, status)
	if not ok3 then
		table.insert(out, { sev = "Critical", what = "The load check errored: " .. tostring(e3) })
		pcall(require(script.Parent.LoadBots).clear)
	end
	conn:Disconnect()
	local seen: { [string]: boolean } = {}
	for _, e in errors do
		if not seen[e] then
			seen[e] = true
			table.insert(out, { sev = "High", what = "Script error during the check: " .. e })
		end
	end
	local where = if RunService:IsStudio() then "Studio" else "live server " .. string.sub(game.JobId, 1, 8)
	report(
		head,
		list,
		out,
		"LIVE CHECK",
		string.format("%s | %d Robux items | %.0f s", where, tally.robux or 0, os.clock() - t0)
	)
	running = false
end

function AutoTest.init()
	local Players = game:GetService("Players")
	-- (gaps145, nate publishing: "live check button is showing") the LIVE CHECK is off in every published build
	-- unless Config.Dev.liveCheck is turned on for a private test
	if not Config.Dev.liveCheck then
		return
	end
	local function mark(player: Player)
		if AutoTest.isOwner(player) then
			player:SetAttribute("LiveCheck", true)
		end
	end
	Players.PlayerAdded:Connect(mark)
	for _, p in Players:GetPlayers() do
		task.spawn(mark, p)
	end
	local Net = require(Shared:WaitForChild("Net"))
	Net.on("LiveCheck", function(player)
		task.spawn(AutoTest.live, player)
	end)
end

return AutoTest
