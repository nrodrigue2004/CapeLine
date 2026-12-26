-- GuideClient: when the guides speak outside the camera beats (nate's lore, build plan step 6). Lines go to
-- Ui.GuideHud's queue; the rules are Shared.GuidePlan's; every line is fixed text in Config.Story.guides.
-- * Missions: a stage's radio lines as it starts (Patch on the radio, Lodestar in person in the safehouse),
--   by side, branches too; a late join skips them.
-- * Patch on the open-world radio: the first incident and the first world boss of a session, a level-up that
--   opens a story mission, a hint when the hero stands still with a story mission pinned, and a line after
--   Act 1's ending broadcast, and the rare Your double event on this hero (lore step 9, it skips the gap);
--   side-flavoured, at most one a Config.Story.guides.radio.gap, never in a mission
--   or the prologue, all off with the "Guide radio" setting. Lore step 12: your own new reputation tier, and a
--   high-tier hero the news names on this server (their safe hero name, once a session each).
-- * Lodestar in person: in the Vigil's HQ (the hero's HQ cell) with a Talk prompt (a fixed rotation of lines
--   that change with the story); he keeps away from the Dread Syndicate's Foundry. The Dev panel can spawn him
--   beside you. His figure is PrologueFx.lodestarRig (his fixed look from earnable creator pieces).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local GuidePlan = require(Shared:WaitForChild("GuidePlan"))
local StoryPlan = require(Shared:WaitForChild("StoryPlan")) -- (polish pass 10) the `when` lines by your own picks
local NpcRig = require(Shared:WaitForChild("NpcRig"))
local Net = require(Shared:WaitForChild("Net"))
local NewsPlan = require(Shared:WaitForChild("NewsPlan"))
local CreatorRules = require(Shared:WaitForChild("CreatorRules"))
local RepTiers = require(Shared:WaitForChild("RepTiers")) -- lore step 12: Patch names high-tier heroes
local SideQuestPlan = require(Shared:WaitForChild("SideQuestPlan")) -- first-30: a new chain is a real chain

local State = require(script.Parent.Parent.State)
local StoryClient = require(script.Parent.StoryClient)
local WorldClient = require(script.Parent.WorldClient)
local SettingsClient = require(script.Parent.SettingsClient)
local HqClient = require(script.Parent.HqClient)
local GuideHud = require(script.Parent.Parent.Ui.GuideHud)
local PrologueFx = require(script.Parent.Parent.Fx.PrologueFx)
local StoryProps = require(script.Parent.Parent.Fx.StoryProps)

local GuideClient = {}

local G = Config.Story.guides
local player = Players.LocalPlayer
local radio = GuidePlan.radio()
GuideClient.radio = radio -- (first-30) the rate state, for tests that step past the gap

local function side(): string
	return if State.hero.side == "villain" then "villain" else "hero"
end

local function level(): number
	return State.hero.level or 1
end

local function story(): { [string]: any }?
	return StoryClient.journal
end

---------------------------------------------------------------------------
-- Patch on the open-world radio
---------------------------------------------------------------------------

local function busy(): boolean
	return StoryClient.inOpening() or StoryClient.inMission() or StoryClient.missionScene() ~= nil
end

-- Say an open-world line when the rate rules allow it. key is the rate key (once-a-session keys are unique);
-- lineKey and n pick the line.
local function say(key: string, lineKey: string, n: number?): boolean
	local now = os.clock()
	if
		not GuidePlan.radioOk(
			Config,
			radio,
			now,
			key,
			{ on = SettingsClient.on("guideRadio"), busy = busy() }
		)
	then
		return false
	end
	local l = GuidePlan.worldLine(Config, lineKey, side(), n)
	if l and GuideHud.say(l.who, l.text, { world = true, tag = "world" }) then
		GuidePlan.radioMark(radio, now, key)
		return true
	end
	return false
end

-- Lore step 12 (the city remembers): Patch names high-tier heroes (their safe hero names, Shared.RepTiers): you on
-- your own tier-up, and a high-tier hero the news names on this server (once a session each); same rate rules.
local aboutSaid: { [string]: boolean } = {}
local function sayText(key: string, text: string?): boolean
	local now = os.clock()
	if
		not text
		or not GuidePlan.radioOk(
			Config,
			radio,
			now,
			key,
			{ on = SettingsClient.on("guideRadio"), busy = busy() }
		)
	then
		return false
	end
	-- a fixed Config.Remembers line with a safe hero name in it (RepTiers), always Patch's
	local l = { who = "patch", text = text :: string }
	if GuideHud.say(l.who, l.text, { world = true, tag = "world" }) then
		GuidePlan.radioMark(radio, now, key)
		return true
	end
	return false
end

local function onRepFacts(data: any)
	if type(data) ~= "table" or data.join or type(data.list) ~= "table" then
		return
	end
	for _, f in data.list do
		local kind = type(f) == "table" and NewsPlan.KINDS[f.k]
		if (kind == "repVigil" or kind == "repSyndicate") and (tonumber(f.g) or 0) < 5 then
			local name = CreatorRules.heroName(Config, tonumber(f.t) or 0, tonumber(f.n) or 0)
			if name and name ~= player:GetAttribute("HeroName") and not aboutSaid[name] then
				local track = if kind == "repSyndicate" then "syndicate" else "vigil"
				if sayText("repAbout", RepTiers.radioAbout(Config, side(), track, name)) then
					aboutSaid[name] = true
				end
			end
		end
	end
end

-- first-30: a level-up's lines waiting for the radio (GuidePlan.powerAt's POWERS line, GuidePlan.boardAt's Contract
-- Board line), first come first said, each tried every tick until its `till`
-- (polish pass 25) a line with `cost` waits (past its till) until the hero has that many Credits: move training
-- that opened before the hero could pay for it (GuidePlan.powerAt's second value)
-- (polish pass 25) the level-up's mission unlock line waits here too (`lvl`, `from`: the level-up; the mission is
-- found when the line is said, from the Journal as it is then), and a line's till does not run while the radio is
-- busy (a mission pocket, its result card, the prologue): nearly every early level-up is paid at a mission's end
-- inside its pocket, so "Framed is in your Journal" was refused there and lost; the prologue's level 3 came before
-- its Journal, so "The Safehouse mission is open!" never played; a hero who went straight into the next mission lost
-- the POWERS line too
-- (Lane B, after polish pass 43) a line with `pts` waits the same way until the hero has that many free Skill Points:
-- the super's slot at 20 for a hero who spent every point (GuidePlan.powerAt's third value)
local pending: { { key: string, line: string, till: number, cost: number?, pts: number?, lvl: number?, from: number? } } =
	{}
local function credits(): number
	local c = State.profile.currency
	return (c.credits or 0) + (c.banked or 0)
end
local function freePoints(): number
	local h = State.hero
	return if h and type(h.points) == "number" then h.points else 0
end
local lastStep = os.clock()
local function powerStep(now: number)
	local dt = now - lastStep
	lastStep = now
	if busy() then
		for _, p in pending do
			p.till += dt
		end
		return
	end
	for i, p in pending do
		local key, n = p.key, nil
		if p.line == "unlock" then
			local st = story()
			n = st and p.lvl and GuidePlan.unlockAt(Config, st, p.lvl, p.from)
			if not n then
				table.remove(pending, i) -- nothing open (or already played): no line
				return
			end
			key = "unlock" .. n
		end
		if p.pts then
			-- (Lane B, after polish pass 43) the super's slot line once its points are there; dropped with the radio off
			if not SettingsClient.on("guideRadio") then
				table.remove(pending, i)
				return
			end
			if freePoints() < p.pts then
				continue
			end
			p.pts = nil
			p.till = now + G.radio.powerWait
		end
		if p.cost then
			-- (Lane B, after polish pass 31) the Credits-gated rank line: with the Guide radio off it is dropped (it
			-- waited forever, then played late once the radio came back on); once the hero can pay, it gets the usual
			-- powerWait window for a free radio, then expires like every other line
			if not SettingsClient.on("guideRadio") then
				table.remove(pending, i)
				return
			end
			if credits() < p.cost then
				continue
			end
			p.cost = nil
			p.till = now + G.radio.powerWait
		end
		if (not p.cost and not p.pts and now > p.till) or radio.once[key] or say(key, p.line, n) then
			table.remove(pending, i)
		end
		return
	end
end

-- Idle: standing still (under idleMove studs) for `idle` seconds with a story mission pinned
local still = { pos = Vector3.zero, since = os.clock() }
local function idleStep(now: number)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local s = story()
	-- (polish pass 16) and never while Downed or knocked out: lying still counted as idling, and Patch suggested a
	-- mission over the Downed count
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local down = player:GetAttribute("Downed") == true or not hum or hum.Health <= 0
	if not root or not s or busy() or HqClient.inside() or down then
		still.since = now
		return
	end
	if (root.Position - still.pos).Magnitude > G.radio.idleMove then
		still.pos, still.since = root.Position, now
		return
	end
	if now - still.since >= G.radio.idle then
		still.since = now
		local n = GuidePlan.idleMission(Config, s, level())
		if n then
			say("idle", "idle", n)
		end
	end
end

---------------------------------------------------------------------------
-- Mission stage lines
---------------------------------------------------------------------------

local stageKey: string? = nil
local inRun = false
local function onMission()
	local m = StoryClient.mission
	if (m.num or 0) == 0 then
		-- (polish pass 15) home from a run: its stage lines still queued go, whatever the last packet was (after the
		-- result's `done` or a side's `wait` the key was already cleared, so the lines played on in the city)
		if inRun then
			GuideHud.cancel("stage")
		end
		inRun, stageKey = false, nil
		return
	end
	inRun = true
	if m.done or m.kind == "wait" then
		stageKey = nil
		return
	end
	local key =
		string.format("%d:%d:%s:%s:%s", m.num, m.step or 0, m.side or "hero", m.kind or "", m.text or "")
	if key == stageKey then
		return
	end
	stageKey = key
	GuideHud.supersede("stage") -- EL 894: the last stage's leftover lines never play over this one's
	if os.clock() - StoryClient.missionAt > G.radio.stageLate then
		return -- joined late: the stage's lines already played
	end
	local st = GuidePlan.stageFor(Config, m)
	local j = StoryClient.journal -- (polish pass 10) this hero's own picks read the stage's `when` radio lines
	for _, l in GuidePlan.stageLines(st, m.side or "hero", j and j.choices or {}) do
		GuideHud.say(l.who, l.text, { tag = "stage" })
	end
end

-- missions lane (2026-11-20): a talk's lines (the person you walked up to) or a find spot's line, as the
-- server says each happened (MissionTalk); the words are Config.Story's, by the hero's side
local function onMissionTalk(t: any)
	local m = StoryClient.mission
	if type(t) ~= "table" or t.num ~= m.num or t.stage ~= m.step then
		return
	end
	local st = GuidePlan.stageFor(Config, m)
	if not st then
		return
	end
	local s = m.side or "hero"
	local key = if s == "villain" then "villain" else "hero"
	-- (Act 2, 2026-11-22: "shout", a scripted boss's voice at its phase break i, from the step's `shouts`)
	local list = if t.kind == "talk"
		then st.lines
		elseif t.kind == "shout" then { st.shouts and st.shouts[t.i] }
		else { st.clues and st.clues[t.i] }
	local first = t.kind == "talk" or t.kind == "shout" -- cuts in over the radio once, then its lines queue in order
	local j = StoryClient.journal
	local picks = j and j.choices or {}
	for _, line in list or {} do
		-- (polish pass 10) a talk line with `when` plays only for a hero whose own pick matches
		local text = StoryPlan.lineFor(line, key, picks) and GuidePlan.lineText(line, s)
		if text then
			local l = { who = line.who, text = text } -- fixed lines only (Config.Story)
			GuideHud.say(l.who, l.text, { tag = "stage", cut = first })
			first = false
		end
	end
end

---------------------------------------------------------------------------
-- Lodestar in person
---------------------------------------------------------------------------

local talks = 0
local function talk(sideOverride: string?)
	local s = story() or { missions = 0, pinned = 0 }
	talks += 1
	local l = GuidePlan.talk(Config, s, sideOverride or side(), talks)
	if l then
		GuideHud.say(l.who, l.text, { cut = true, tag = "talk" })
	end
end

-- gaps128 (nate: "npcs in capeline kinda just floating"): feet on what is really under them (the HQ's floor
-- slab sits a quarter stud over the cell's plan height; a hero's feet on a slope or a kerb differ more): a short
-- cast down from just over the feet, never water, never a player; small moves only
local settleRay = RaycastParams.new()
settleRay.FilterType = Enum.RaycastFilterType.Exclude
settleRay.RespectCanCollide = true
settleRay.IgnoreWater = true
local function onFloor(feet: CFrame, skip: Instance): CFrame
	local list = { skip }
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(list, pl.Character)
		end
	end
	settleRay.FilterDescendantsInstances = list
	local hit = Workspace:Raycast(feet.Position + Vector3.new(0, 1.2, 0), Vector3.new(0, -2.8, 0), settleRay)
	return if hit then feet + Vector3.new(0, hit.Position.Y - feet.Position.Y, 0) else feet
end

-- Lodestar's figure at feet with a Talk prompt; returns its model
local function figure(parent: Instance, feet: CFrame, sideOverride: string?): Model
	local rig = PrologueFx.lodestarRig(parent)
	feet = onFloor(feet, rig.model)
	NpcRig.place(rig, feet)
	-- gaps128: the same living idle as every quest giver (NpcGestures: breathing, weight shifts, a wave)
	rig.model:SetAttribute("Gesture", "giver")
	CollectionService:AddTag(rig.model, "NpcGesture")
	local post = Instance.new("Part")
	post.Name = "TalkPost"
	post.Anchored = true
	post.CanCollide = false
	post.CanQuery = false
	post.CanTouch = false
	post.Transparency = 1
	post.Size = Vector3.one
	post.CFrame = feet + Vector3.new(0, 3, 0)
	post.Parent = rig.model
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = G.lodestar.prompt
	prompt.ObjectText = "Lodestar"
	prompt:SetAttribute("PromptIcon", "giver") -- gaps129: the comic prompt card (Ui.PromptCard)
	prompt:SetAttribute("PromptTag", "YOUR GUIDE")
	prompt.KeyboardKeyCode = Enum.KeyCode.B -- E is Skill 2 (the HQ stations' key)
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = G.lodestar.range
	prompt.RequiresLineOfSight = false
	prompt.Parent = post
	prompt.Triggered:Connect(function()
		talk(sideOverride)
	end)
	return rig.model
end

-- Act 3 (lore "Lodestar's fate": after The Core he is gone from the HQ): his gold star on a plinth where he used to
-- stand, with a Remember prompt (Patch's lines there; GuidePlan.talk). Since the missions lane art pass (2026-11-23)
-- the Blender memorial (Art.Story2 StoryMemorial: a granite plinth with a gold band and plaque, his star upright
-- on top, glowing, flowers and a candle) stands there and the parts below are hidden (the star part keeps the
-- prompt and the light); before the import the parts show.
local function memorial(parent: Instance, feet: CFrame): Model
	local m = Instance.new("Model")
	m.Name = "LodestarMemorial"
	local function bit(size: Vector3, cf: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = mat
		p.Parent = m
		return p
	end
	bit(
		Vector3.new(2.4, 3.6, 2.4),
		feet * CFrame.new(0, 1.8, 0),
		Color3.fromRGB(70, 74, 90),
		Enum.Material.Slate
	)
	local star = bit(
		Vector3.new(1.8, 1.8, 0.3),
		feet * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, 0, math.rad(45)),
		Color3.fromRGB(225, 196, 110),
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Color = star.Color
	light.Range = 10
	light.Brightness = 1.2
	light.Parent = star
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = G.lodestar.gone.prompt
	prompt.ObjectText = "Lodestar"
	prompt.KeyboardKeyCode = Enum.KeyCode.B
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = G.lodestar.range
	prompt.RequiresLineOfSight = false
	prompt.Parent = star
	prompt.Triggered:Connect(function()
		talk()
	end)
	if StoryProps.place("StoryMemorial", feet, m) then
		for _, p in m:GetChildren() do
			if p:IsA("Part") then
				p.Transparency = 1
			end
		end
		star.CFrame = feet * CFrame.new(0, 5.3, 0)
	end
	m.Parent = parent
	return m
end

local hqModel: Model? = nil
local hqCell: string? = nil
local function onHq(state: { [string]: any })
	-- WP12: a visit copy of a friend's HQ has no Lodestar (she is the owner's guide, not a decoration)
	local inside = state.on == true
		and state.side ~= "villain"
		and type(state.cell) == "table"
		and not state.visit
	local gone = GuidePlan.lodestarGone(Config, story() or { missions = 0, pinned = 0 })
	local cellKey = if inside then table.concat(state.cell, ",") .. (if gone then ":gone" else "") else nil
	if hqModel and cellKey == hqCell then
		return
	end
	if hqModel then
		hqModel:Destroy()
		hqModel = nil
	end
	hqCell = cellKey
	if not inside then
		return
	end
	local c = Vector3.new(state.cell[1], state.cell[2], state.cell[3])
	local at = c + Vector3.new(G.lodestar.at[1], 0, G.lodestar.at[2])
	local face = Vector3.new(c.X, at.Y, c.Z)
	hqModel = if gone
		then memorial(Workspace, CFrame.lookAt(at, face))
		else figure(Workspace, CFrame.lookAt(at, face))
end

local devModel: Model? = nil
-- Dev panel: Lodestar beside you for a minute (his talk as the Vigil hears it)
function GuideClient.spawnLodestar()
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	if devModel then
		devModel:Destroy()
	end
	local fwd = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	fwd = if fwd.Magnitude > 0.1 then fwd.Unit else Vector3.new(0, 0, -1)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local feetY = root.Position.Y - (if hum then hum.HipHeight + root.Size.Y / 2 else 3)
	local at = Vector3.new(root.Position.X, feetY, root.Position.Z) + fwd * 8
	local model = figure(Workspace, CFrame.lookAt(at, at - fwd), "hero")
	devModel = model
	task.delay(G.lodestar.spawnFor, function()
		if devModel == model then
			model:Destroy()
			devModel = nil
		end
	end)
end

-- first-30: a side quest chain opened: Patch says so (a fixed line) and points at the MAP's gold mark (once a session per chain; waits
-- for the radio like the POWERS line)
local sqSeen: { [number]: boolean }? = nil
local sqLine: { key: string, text: string, till: number }? = nil
local function onJournal()
	local j = story()
	if not j or type(j.sq) ~= "table" then
		return
	end
	local bit
	bit, sqSeen = GuidePlan.newSideQuest(j.sq, sqSeen)
	local chain = bit and SideQuestPlan.byBit(Config, bit)
	local row = G.radio.lines.sqOpen
	local t = row and GuidePlan.lineText(row, side())
	if chain and t then
		sqLine = { key = "sq" .. bit, text = t, till = os.clock() + G.radio.powerWait }
	end
end
local function sqStep(now: number)
	local l = sqLine
	if not l then
		return
	end
	-- (polish pass 25) its wait does not run in a mission or the prologue (chains open with the Safehouse's pay)
	if busy() then
		l.till += 1
		return
	end
	if now > l.till or radio.once[l.key] or sayText(l.key, l.text) then
		sqLine = nil
	end
end

function GuideClient.init()
	Net.listen("MissionTalk", onMissionTalk)
	StoryClient.Changed:Connect(function(what)
		if what == "mission" then
			onMission()
		elseif what == "journal" then
			onJournal()
		end
	end)
	WorldClient.Changed:Connect(function(what)
		if what == "incidents" and next(WorldClient.incidents) ~= nil then
			say("firstIncident", "firstIncident")
		elseif what == "boss" and (WorldClient.boss.state == 2 or WorldClient.boss.state == 3) then
			-- a world boss arriving, or (polish pass 25) still up: its 5 s landing passed while a new hero was in a
			-- mission pocket or the radio's gap, and the once-a-session line was never said that session
			say("firstBoss", "firstBoss")
		end
	end)
	State.Toast:Connect(function(data)
		local s = story()
		-- lore step 9: Your double starts on this hero (its start toast carries mine)
		if data.id == "event" and data.mine and data.num == Config.Events.events.YourDouble.num then
			say("double", "double")
		end
		-- lore step 12: your own new reputation tier
		if data.id == "repUnlocks" and type(data.tier) == "number" then
			local name = player:GetAttribute("HeroName")
			sayText(
				"repTier" .. data.tier,
				RepTiers.radioSelf(Config, side(), data.tier, if type(name) == "string" then name else nil)
			)
		end
		if data.id == "levelUp" and s and type(data.level) == "number" then
			-- (polish pass 9) every level the jump passed (a level up from the rookie boost often skips one)
			local from = if type(data.from) == "number" then data.from else nil
			-- (polish pass 25) queued first in line and said once the radio is free (see `pending`)
			table.insert(pending, 1, {
				key = "unlock",
				line = "unlock",
				lvl = data.level,
				from = from,
				till = os.clock() + G.radio.powerWait,
			})
			-- first-30: the new power slot or move training, once the radio is free (after the unlock line)
			local power, later, superPts =
				GuidePlan.powerAt(Config, data.level, from, credits(), freePoints())
			if power then
				table.insert(
					pending,
					{ key = "power" .. data.level, line = power, till = os.clock() + G.radio.powerWait }
				)
			end
			if later then
				table.insert(
					pending,
					{ key = "powerRank" .. data.level, line = "powerRank", till = 0, cost = later }
				)
			end
			if superPts then
				table.insert(
					pending,
					{ key = "powerSuper" .. data.level, line = "powerSlot", till = 0, pts = superPts }
				)
			end
			local board = GuidePlan.boardAt(Config, data.level, from)
			if board then
				table.insert(
					pending,
					{ key = board, line = board, till = os.clock() + G.radio.powerWait * 2 }
				)
			end
		end
	end)
	StoryClient.Broadcast:Connect(function(id)
		local e = Config.Story.ending[id]
		if id == "act1" and e then
			task.delay(e.seconds + G.radio.afterAct, function()
				say("afterAct1", "afterAct1")
			end)
		end
	end)
	HqClient.Changed:Connect(onHq)
	Net.listen("NewsFact", onRepFacts) -- lore step 12
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("GuideClient", function(dt)
		acc += dt
		if acc >= 1 then
			acc = 0
			idleStep(os.clock())
			powerStep(os.clock())
			sqStep(os.clock())
		end
	end))
end

return GuideClient
