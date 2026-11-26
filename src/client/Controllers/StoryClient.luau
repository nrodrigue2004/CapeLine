-- StoryClient: the client's view of the story (spec: Opening; Act 1; Side quests; Story.State, Mission.State
-- 2 Hz, Choice.Pick). Screens and effects read these tables and listen to Changed; nothing is trusted.
-- * journal: the latest StoryState (missions, choices, pin, perks, reputation, mission states, side quest rows)
-- * opening: the Ceremony prologue's beat, its clock and the scene's points (lore step 3); while it runs the HUD
--   shows only the beat's verb buttons and the sky holds at a bright afternoon
-- * choice: the open choice prompt (its id and verb labels)
-- * mission: the latest MissionState; result: the last MissionResult
-- * quest: the tracked side quest chain's step (SideQuestState, lore step 10); Talk: a giver's or a step's
--   fixed lines (SideQuestTalk)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local OpeningPlan = require(Shared:WaitForChild("OpeningPlan"))

local WorldClient = require(script.Parent.WorldClient)
local CinemaClient = require(script.Parent.CinemaClient)

local StoryClient = {}

StoryClient.Changed = Signal.new() -- (what) "journal", "opening", "choice", "mission", "quest"
StoryClient.Result = Signal.new() -- (result) a mission's result card
StoryClient.Talk = Signal.new() -- ({ bit, kind, step, giver }) a side quest giver or step speaks
StoryClient.Fade = Signal.new() -- () a mission trip: fade out and back in
StoryClient.Broadcast = Signal.new() -- (id) an act's ending broadcast (lore step 5)
StoryClient.Picked = Signal.new() -- (id, option) this hero answered a choice card (act1-choices: its lines play)

StoryClient.missionAt = 0 -- os.clock() when the mission's current step began on the server (from its `t`)
StoryClient.MISSION_DRIFT = 0.25 -- (polish pass 5) seconds off before the step's clock is moved to a packet's

StoryClient.journal = nil :: { [string]: any }?
StoryClient.opening = { step = 0 } :: { [string]: any }
-- the prologue film plays (Fx.PrologueVideo, EL 831): its lines run on the video's clock, not the beat's
StoryClient.filmOn = false
StoryClient.openingAt = 0 -- os.clock() when the current beat began on the server (from its `t`)
StoryClient.choice = nil :: { id: number, labels: { string } }?
StoryClient.mission = { num = 0 } :: { [string]: any }
StoryClient.quest = nil :: { [string]: any }?

-- The verb button(s) each prologue beat pulses (Hud.setFocus); the camera beats show none (Config.Ui.prologue)
StoryClient.VERBS = Config.Ui.prologue.verbs

-- The prologue's beat, or nil. A returning account's held ceremony (waiting for the main menu's CREATE FIRST or
-- PLAY THE PROLOGUE) is not playing yet: no scene, camera or letterbox behind the menu (fix-flow, 2026-11-19)
function StoryClient.openingStep(): string?
	if StoryClient.opening.hold then
		return nil
	end
	return OpeningPlan.STEPS[StoryClient.opening.step or 0]
end

-- A held ceremony waiting for the main menu's pick
function StoryClient.held(): boolean
	return StoryClient.opening.hold == true and (StoryClient.opening.step or 0) > 0
end

function StoryClient.inOpening(): boolean
	return StoryClient.openingStep() ~= nil
end

-- Seconds into the current beat
function StoryClient.beatTime(): number
	return os.clock() - StoryClient.openingAt
end

function StoryClient.inMission(): boolean
	return (StoryClient.mission.num or 0) > 0
end

-- The mission's camera beat right now (lore step 5): its step from Config and seconds into it, or nil
function StoryClient.missionScene(): (any?, number)
	local m = StoryClient.mission
	local def = Config.Story.missions[m.num or 0]
	if m.kind ~= "scene" or m.done or not def or not def.hero then
		return nil, 0
	end
	local list = if m.side == "villain" then def.villain else def.hero
	local st = list and list[m.step or 0]
	if not st or st.kind ~= "scene" then
		return nil, 0
	end
	return st, os.clock() - StoryClient.missionAt
end

function StoryClient.pick(option: number)
	local c = StoryClient.choice
	if c then
		Net.send("ChoicePick", c.id, option)
		StoryClient.choice = nil
		StoryClient.Changed:Fire("choice")
		StoryClient.Picked:Fire(c.id, option)
	end
end

-- The prologue's acts: the Spark fires, skip a camera beat (replays), Create First, play the prologue
function StoryClient.spark()
	Net.send("OpeningAct", 1)
end

function StoryClient.skipBeat()
	Net.send("OpeningAct", 2)
end

function StoryClient.createFirst()
	Net.send("OpeningAct", 3)
end

function StoryClient.playPrologue()
	Net.send("OpeningAct", 4)
end

-- The exposition before the creator (fix-flow, 2026-11-19; Config.Story.opening.intro): over, watched or skipped
local introOn = false
function StoryClient.introDone()
	if introOn then
		introOn = false
		Net.send("OpeningAct", 5)
	end
end

function StoryClient.introPlaying(): boolean
	return introOn
end

-- The intro film's scene builder (Fx.IntroFilm sets it at boot): the stage the server sent, the scene's base
-- fields; nil when there is no film to play (the comic page plays instead)
StoryClient.filmScene = nil :: ((stage: any, base: { [string]: any }) -> any?)?

-- Play the exposition (the server's OpeningIntro): the intro film on the stage the server sent (list-combat
-- 2026-11-20), else the comic page. SKIP shows after a moment, even the first time.
function StoryClient.playIntro(data: any?)
	local I = Config.Story.opening.intro
	local def = Config.Cinema.scenes[I.scene]
	introOn = true
	local base = {
		owner = "client",
		key = "intro",
		id = I.scene,
		bit = def.bit,
		shots = {},
		seconds = def.seconds,
		comic = def.comic,
		beat = true, -- the hero waits in the quiet creator scene: no safe-moment wait
		canSkip = function()
			return CinemaClient.time() >= I.skipAfter
		end,
	}
	local stage = type(data) == "table" and data.stage or nil
	local film = if stage and StoryClient.filmScene then StoryClient.filmScene(stage, base) else nil
	CinemaClient.play(film or base)
	StoryClient.Changed:Fire("intro")
end

-- The Journal's REPLAY of the prologue: the exposition, then the prologue (the server checks it may)
-- (heroic: the Heroic replay, Config.Heroic.story, 2026-11-22)
function StoryClient.replayPrologue(heroic: boolean?)
	Net.send("OpeningAct", if heroic then 10 else 6)
end

-- (heroic: a Heroic replay of a cleared mission once Act 3 is done; the server checks it may)
function StoryClient.enter(num: number, heroic: boolean?)
	if heroic then
		Net.send("MissionEnter", num, 0, 1)
	else
		Net.send("MissionEnter", num)
	end
end

function StoryClient.leave()
	Net.send("MissionLeave")
end

-- missions QA (2026-11-23): SKIP AHEAD on a stuck step (the server checks it is stalled)
function StoryClient.skipAhead()
	Net.send("MissionSkipAhead")
end

-- missions lane (2026-11-23): SKIP AHEAD on a stuck side quest step (the server checks it is stuck)
function StoryClient.questSkipAhead()
	Net.send("SideQuestSkipAhead")
end

function StoryClient.pin(num: number)
	Net.send("StoryPin", num)
end

-- lore step 10: 1 accept or resume a side quest chain (by its bit), 2 abandon it (on hold at its step)
function StoryClient.sideQuest(act: number, bit: number)
	Net.send("SideQuestAct", act, bit)
end

function StoryClient.init()
	Net.listen("StoryState", function(s)
		StoryClient.journal = s
		StoryClient.Changed:Fire("journal")
	end)
	Net.listen("OpeningState", function(s)
		StoryClient.opening = s
		StoryClient.openingAt = os.clock() - (tonumber(s.t) or 0)
		WorldClient.clockOverride = if StoryClient.inOpening() then Config.Story.opening.clockTime else nil
		StoryClient.Changed:Fire("opening")
	end)
	Net.listen("OpeningIntro", function(data)
		StoryClient.playIntro(data)
	end)
	-- the page ends (or SKIP): the server opens the creator (or, for a replay, starts the prologue)
	CinemaClient.Changed:Connect(function(scene)
		if introOn and (scene == nil or scene.key ~= "intro") then
			StoryClient.introDone()
			StoryClient.Changed:Fire("intro")
		end
	end)
	Net.listen("ChoicePrompt", function(c)
		StoryClient.choice = if c.id >= 0 then c else nil
		StoryClient.Changed:Fire("choice")
	end)
	Net.listen("MissionState", function(m)
		if m.fade then
			StoryClient.Fade:Fire()
			return
		end
		local was = StoryClient.mission
		StoryClient.mission = m
		if m.t then
			-- (polish pass 5) the step's clock is set when the step (or the run) is new, and otherwise moved only when it
			-- drifts by more than `MISSION_DRIFT`: every packet's arrival jitter used to nudge it twice a second, so a
			-- camera beat's dolly stuttered back and forth and its timed lines could flicker past a cue
			local at = os.clock() - (tonumber(m.t) or 0)
			local fresh = was.num ~= m.num or was.step ~= m.step or was.kind ~= m.kind or was.side ~= m.side
			if fresh or math.abs(at - StoryClient.missionAt) > StoryClient.MISSION_DRIFT then
				StoryClient.missionAt = at
			end
		end
		-- (polish pass 16) home from a run: a choice card still open from it goes (its run's vote is over; a card
		-- whose take-down packet was missed in the trip home stayed on screen in the city, its taps going nowhere)
		if (was.num or 0) ~= 0 and (m.num or 0) == 0 and StoryClient.choice then
			StoryClient.choice = nil
			StoryClient.Changed:Fire("choice")
		end
		StoryClient.Changed:Fire("mission")
	end)
	Net.listen("MissionResult", function(r)
		StoryClient.Result:Fire(r)
	end)
	Net.listen("StoryBroadcast", function(b)
		if type(b) == "table" and type(b.id) == "string" and Config.Story.ending[b.id] then
			StoryClient.Broadcast:Fire(b.id)
		end
	end)
	Net.listen("SideQuestState", function(q)
		q.received = os.clock()
		StoryClient.quest = if (q.bit or 0) > 0 or q.test then q else nil
		StoryClient.Changed:Fire("quest")
	end)
	Net.listen("SideQuestTalk", function(t)
		if type(t) == "table" then
			StoryClient.Talk:Fire(t)
		end
	end)
end

return StoryClient
