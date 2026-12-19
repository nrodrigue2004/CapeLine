-- WorldClient: the client's view of the city's activity (spec: Incident.Spawn/Update, Contract.Update,
-- Event.State, Boss.State/Contribution/Result, World.Clock). Screens and effects read these tables and
-- listen to Changed; nothing here is trusted by the server.
-- * incidents: id -> the spawn packet plus its latest update (deadline in local clock seconds), heroic
-- * contracts: the hero's accepted contracts { num, got, goal, dist, dx, dz, heroic, pick, clock }
-- * events: num -> { num, x, z, ends, have, need, state, heroic }
-- * boss: the latest Boss.State, plus `mine` (Boss.Contribution)
-- * The day and night: Lighting follows WorldClock from the server's cycle start (Workspace attribute
--   ClockStart, refreshed by World.Clock), eased so a jump never snaps.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local WorldClock = require(Shared:WaitForChild("WorldClock"))
local IncidentPlan = require(Shared:WaitForChild("IncidentPlan"))

local WorldClient = {}

WorldClient.Changed = Signal.new() -- (what) "incidents", "contracts", "events", "boss", "contribution"
WorldClient.BossAttack = Signal.new() -- (event) telegraphs, strikes, phases, landing, defeat, retreat
WorldClient.BossResult = Signal.new() -- (result)
WorldClient.Board = Signal.new() -- (board) the Contract Board opened or changed
WorldClient.IncidentEnded = Signal.new() -- (incident) cleared, failed or gone

WorldClient.incidents = {} :: { [number]: { [string]: any } }
WorldClient.contracts = {} :: { { number } }
WorldClient.events = {} :: { [number]: { [string]: any } }
WorldClient.boss = { state = 0 } :: { [string]: any }
WorldClient.mine = { score = 0, tier = "", rank = 0, heroes = 0 }
WorldClient.clockStart = 0
WorldClient.cycle = Config.World.clock.cycle

local IC = Config.Incidents
local templateByNum: { [number]: string } = {}
for id, t in IC.templates do
	templateByNum[t.num] = id
end
local contractByNum: { [number]: string } = {}
for id, t in Config.Contracts.types do
	contractByNum[t.num] = id
end
local eventByNum: { [number]: string } = {}
for id, t in Config.Events.events do
	eventByNum[t.num] = id
end
local bossByNum: { [number]: string } = {}
for id, b in Config.Boss.bosses do
	bossByNum[b.num] = id
end
WorldClient.templateByNum = templateByNum
WorldClient.contractByNum = contractByNum
WorldClient.eventByNum = eventByNum
WorldClient.bossByNum = bossByNum

-- Incident states on the wire
WorldClient.ACTIVE = 0
WorldClient.DONE = 1
WorldClient.FAILED = 2
WorldClient.GONE = 3
WorldClient.MEDALS = { "gold", "silver", "bronze" }

function WorldClient.now(): number
	return Workspace:GetServerTimeNow()
end

-- Seconds into the day and night cycle
function WorldClient.clockT(): number
	return WorldClient.now() - WorldClient.clockStart
end

function WorldClient.isNight(): boolean
	return WorldClock.isNight(Config.World.clock, WorldClient.clockT())
end

local function onSpawn(p: { [string]: any })
	local now = os.clock()
	WorldClient.incidents[p.id] = {
		id = p.id,
		num = p.num,
		tid = templateByNum[p.num],
		pos = Vector3.new(p.x, p.y, p.z),
		side = if p.side == 2 then "villain" else "hero",
		level = p.level,
		deadline = now + p.left,
		own = p.own == 1,
		steps = p.steps,
		kind = p.kind,
		frac = 0,
		step = 1,
		have = 0,
		need = 1,
		state = WorldClient.ACTIVE,
		medal = 0,
		heroic = p.heroic == 1,
		seenAt = now, -- (polish pass 16) the last row from the server (IncidentPlan.stale)
	}
	WorldClient.Changed:Fire("incidents")
end

local function onUpdate(rows: { { number } })
	local now = os.clock()
	for _, r in rows do
		local inc = WorldClient.incidents[r[1]]
		if inc then
			inc.seenAt = now
			inc.frac = r[2] / 1000
			inc.step = r[3]
			inc.have = r[4]
			inc.need = r[5]
			inc.deadline = now + r[6]
			local was = inc.state
			inc.state = r[7]
			inc.medal = r[8]
			-- (polish pass 34) the marker follows the step's goal (the runner, the convoy, the towed car, the step's spot)
			if r[9] and r[11] then
				inc.pos = Vector3.new(r[9], r[10] or inc.pos.Y, r[11])
			end
			if r[7] ~= WorldClient.ACTIVE and was == WorldClient.ACTIVE then
				WorldClient.IncidentEnded:Fire(inc)
			end
			if r[7] == WorldClient.GONE then
				WorldClient.incidents[r[1]] = nil
			end
		end
	end
	WorldClient.Changed:Fire("incidents")
end

local function onEvents(data: { [string]: any })
	local now = os.clock()
	local seen = {}
	for _, r in data.list or {} do
		local num = r[1]
		seen[num] = true
		local ev = WorldClient.events[num]
		if not ev then
			ev = { num = num, id = eventByNum[num], started = now }
			WorldClient.events[num] = ev
		end
		ev.x, ev.z = r[2], r[3]
		ev.ends = now + r[4]
		ev.have, ev.need, ev.state = r[5], r[6], r[7]
		ev.heroic = r[8] == 1
		-- lore step 12: a side event's defending side (1 the Vigil, 2 the Syndicate) and each side's score
		ev.defend = if r[9] == 2 then "villain" elseif r[9] == 1 then "hero" else nil
		ev.vigil, ev.syndicate = r[10] or 0, r[11] or 0
		ev.pct = r[12] == 1 -- (Lane B, after polish pass 34) have/need is a one-target event's health percent
		-- gaps128: the pieces still to do ("x,z,x,z"), marked by WorldHud
		local pts = {}
		if type(r[13]) == "string" then
			for v in string.gmatch(r[13], "-?%d+") do
				table.insert(pts, tonumber(v))
			end
		end
		ev.points = pts
	end
	for num in WorldClient.events do
		if not seen[num] then
			WorldClient.events[num] = nil
		end
	end
	WorldClient.Changed:Fire("events")
end

-- Lighting: ClockTime from the cycle and the time-of-day light (a cool ambient at night so the city stays readable)
local function rgb3(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end
-- A story scene can hold the sky at one time (the opening's dusk); nil follows the world clock
WorldClient.clockOverride = nil :: number?
-- the time-of-day light now (WorldClock.lightKey): Fx.WeatherLook adds its `rays` to the SunRays, Fx.WeatherFx its
-- `haze` to the Atmosphere
WorldClient.lightNow = nil :: { [string]: any }?
-- a lightning flash now (0..1, Fx.WeatherFx): the sunlit faces flash a cool white over the time-of-day tint
WorldClient.flashLight = 0
local shiftBase: Color3? = nil
local flashing = false
local function lightStep()
	if WorldClient.clockStart == 0 and not WorldClient.clockOverride then
		return
	end
	local cfg = Config.World.clock
	local want = WorldClient.clockOverride or WorldClock.clockTime(cfg, WorldClient.clockT())
	local cur = Lighting.ClockTime
	local d = (want - cur + 12) % 24 - 12
	-- ease toward the target (a Dev clock jump glides over a couple of seconds)
	Lighting.ClockTime = (cur + d * (if math.abs(d) > 0.5 then 0.08 else 1)) % 24
	-- the time-of-day light (Config.World.light, EL 854): pink dawn, golden hour, sunset, blue hour, by the sky's
	-- own clock so a story's held dusk gets its colours too
	local L = Config.World.light
	local key = WorldClock.lightKey(L.keys, Lighting.ClockTime)
	WorldClient.lightNow = key
	Lighting.OutdoorAmbient = Lighting.OutdoorAmbient:Lerp(rgb3(key.ambient), L.ease)
	local shift = (shiftBase or Lighting.ColorShift_Top):Lerp(rgb3(key.shift), L.ease)
	shiftBase = shift
	Lighting.ColorShift_Top = shift
	local grade = Lighting:FindFirstChild("Grade")
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.TintColor = grade.TintColor:Lerp(rgb3(key.tint), L.ease)
	end
	WorldClient.skyFor(Lighting.ClockTime)
end

-- The skybox (EL 842, 2026-11-23: Config.Sky, art/blender/skybox.py): the day faces (or the grey cloudy set in rain,
-- storms, snow and fog) from dawn to dusk, the night
-- faces (navy, a warm city glow, dim clouds under Roblox's stars) the rest, by the sky's own clock so a story's held
-- dusk gets the right one too. Swapped only when the set changes (a Sky costs nothing per frame).
local skySet: string? = nil
-- the weather drawn now (Fx.WeatherFx sets it each frame; "clear" before it runs): rain, storms, snow and fog take
-- the grey cloudy set by day (Config.Sky.cloudyFor)
WorldClient.weatherKind = "clear"
function WorldClient.skyKind(clockTime: number, weather: string?): string
	if not (clockTime >= 6.2 and clockTime < 18.2) then
		return "night"
	end
	return if weather and (Config.Sky :: any).cloudyFor[weather] then "cloudy" else "day"
end

function WorldClient.skyFor(clockTime: number)
	local kind = WorldClient.skyKind(clockTime, WorldClient.weatherKind)
	if kind == skySet then
		return
	end
	local faces = (Config.Sky :: any)[kind]
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky or not faces or (faces.Bk or 0) == 0 then
		return
	end
	skySet = kind
	local s = sky :: any
	for _, f in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
		s["Skybox" .. f] = "rbxassetid://" .. tostring(faces[f])
	end
end

function WorldClient.init()
	-- (polish pass 16) an incident the server stopped sending (its GONE row missed) leaves the screen
	task.spawn(function()
		while true do
			task.wait(5)
			local now, dropped = os.clock(), false
			for id, inc in WorldClient.incidents do
				if IncidentPlan.stale(Config, inc.seenAt or 0, now) then
					WorldClient.incidents[id] = nil
					dropped = true
				end
			end
			if dropped then
				WorldClient.Changed:Fire("incidents")
			end
		end
	end)
	Net.listen("IncidentSpawn", onSpawn)
	Net.listen("IncidentUpdate", onUpdate)
	Net.listen("ContractUpdate", function(data)
		WorldClient.contracts = data.list or {}
		WorldClient.Changed:Fire("contracts", data)
	end)
	Net.listen("ContractBoard", function(board)
		WorldClient.Board:Fire(board)
	end)
	Net.listen("EventState", onEvents)
	Net.listen("BossState", function(s)
		local prev = WorldClient.boss.state
		s.received = os.clock()
		s.id = s.num and bossByNum[s.num]
		WorldClient.boss = s
		if s.state ~= 3 and prev == 3 then
			WorldClient.mine = { score = 0, tier = "", rank = 0, heroes = 0 }
		end
		WorldClient.Changed:Fire("boss")
	end)
	Net.listen("BossContribution", function(c)
		WorldClient.mine = c
		WorldClient.Changed:Fire("contribution")
	end)
	Net.listen("BossAttack", function(ev)
		WorldClient.BossAttack:Fire(ev)
	end)
	Net.listen("BossResult", function(r)
		WorldClient.BossResult:Fire(r)
	end)
	Net.listen("WorldClock", function(c)
		WorldClient.clockStart = c.start
		WorldClient.cycle = c.cycle
	end)
	local start = Workspace:GetAttribute("ClockStart")
	if type(start) == "number" then
		WorldClient.clockStart = start
	end
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("WorldClient", function(dt)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			lightStep()
		end
		-- a lightning flash: the sunlit faces flash a cool white, every frame while it lasts (EL 858)
		local fl = WorldClient.flashLight
		if (fl > 0 or flashing) and shiftBase then
			flashing = fl > 0
			Lighting.ColorShift_Top = shiftBase:Lerp(rgb3(Config.Weather.lightning.color), math.min(1, fl))
		end
	end))
end

return WorldClient
