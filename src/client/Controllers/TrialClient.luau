-- TrialClient: the mobility time trials on this device (nate, 2026-11-23, Everything Left 879; Config.Trials,
-- Shared.TrialMath, TrialService on the server, Ui.TrialHud the screens).
-- * The start pads: a glowing disc and a name board on each course's pad (PLACEHOLDER ART: neon parts), drawn near
--   the camera. Standing on one shows its card (START for the course's own pick, else whose course it is).
-- * A run: START asks the server (TrialStart); the countdown ("count") beeps 3, 2, 1, then GO ("go"); the next ring
--   glows gold and the few after it blue, each passed one flashes green ("ring"); the clock runs on this device
--   from GO (the server's time is the one that counts, shown on the result card, "done"). QUIT or the server ("over")
--   ends it.
-- * The ghost: your best run (its text from the server, TrialMath.decode) flies beside you as a pale figure from GO.
-- Sounds: Config.Audio trialCount, trialGo, trialGate, trialFinish, trialRecord (PLACEHOLDER SOUND).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TrialMath = require(Shared:WaitForChild("TrialMath"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local AudioController = require(script.Parent.AudioController)
local State = require(script.Parent.Parent.State)
local TrialHud = require(script.Parent.Parent.Ui.TrialHud)
local Toasts = require(script.Parent.Parent.Ui.Toasts)

local TrialClient = {}
TrialClient.Changed = Signal.new() -- (phase)

local T = Config.Trials
local LK = T.look
local player = Players.LocalPlayer

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

type Run = {
	index: number,
	course: any,
	phase: string, -- "count" or "go"
	goAt: number, -- os.clock of GO on this device
	countEnd: number,
	shown: number, -- the countdown number last shown
	passed: number,
	best: number?,
	ghost: { number }?,
	rate: number,
}
local run: Run? = nil
local folder: Folder
local pads: { { part: BasePart, board: BillboardGui } } = {}
local rings: { { BasePart } } = {} -- one ring's segments, reused for the rings shown
local ghostBody: { BasePart } = {}
local ghosts: { [string]: { text: string, rate: number } } = {} -- the best run's ghost by course (as the server sent it)

local SEGMENTS = 12

local function part(name: string, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.Parent = folder
	return p
end

-- PLACEHOLDER ART: a ring is 12 neon bars round a circle; a pad a flat neon disc; the ghost three pale shapes
local function buildArt()
	local f = Instance.new("Folder")
	f.Name = "Trials"
	f.Parent = Workspace
	folder = f
	for _, c in T.courses do
		local p = part(
			"TrialPad",
			Vector3.new(0.4, T.padRadius * 2, T.padRadius * 2),
			rgb(LK.pad),
			Enum.PartType.Cylinder
		)
		p.Transparency = 0.35
		p.CFrame = CFrame.new(c.pad[1], c.pad[2], c.pad[3]) * CFrame.Angles(0, 0, math.rad(90))
		local b = Instance.new("BillboardGui")
		b.Size = UDim2.fromOffset(220, 60)
		b.StudsOffset = Vector3.new(0, 7, 0)
		b.MaxDistance = LK.padRange
		b.Adornee = p
		b.Parent = p
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.Font = Enum.Font.Bangers
		l.TextScaled = true
		l.TextColor3 = rgb(LK.pad)
		l.TextStrokeTransparency = 0
		local m = Config.Move.mobility[c.pick]
		l.Text = string.format("%s\n%s TRIAL", c.name, string.upper(m and m.name or c.pick))
		l.Parent = b
		table.insert(pads, { part = p, board = b })
	end
	for k = 1, LK.showAhead + 1 do
		local segs = {}
		for _ = 1, SEGMENTS do
			local s = part("TrialRing", Vector3.new(LK.ringThick, LK.ringThick, 1), rgb(LK.later))
			s.Transparency = 1
			table.insert(segs, s)
		end
		rings[k] = segs
	end
	local glow = rgb(LK.ghost)
	ghostBody = {
		part("TrialGhost", Vector3.new(2, 2, 2), glow, Enum.PartType.Ball),
		part("TrialGhost", Vector3.new(2, 2.6, 1.2), glow),
		part("TrialGhost", Vector3.new(1.8, 2, 1), glow),
	}
	for _, g in ghostBody do
		g.Transparency = 1
		g.Material = Enum.Material.ForceField
	end
end

-- one ring (k: which slot) at ring data r, facing along `face`, in a colour (hidden when r is nil)
local function drawRing(k: number, r: { number }?, face: Vector3, color: Color3)
	local segs = rings[k]
	if not segs then
		return
	end
	if not r then
		for _, s in segs do
			s.Transparency = 1
		end
		return
	end
	local center = Vector3.new(r[1], r[2], r[3])
	local f = if face.Magnitude > 1e-3 then face.Unit else Vector3.new(0, 0, -1)
	local frame = CFrame.lookAt(center, center + f)
	local rad = r[4]
	local segLen = 2 * math.pi * rad / SEGMENTS + 0.3
	for i, s in segs do
		local a = (i - 1) / SEGMENTS * 2 * math.pi
		s.Size = Vector3.new(LK.ringThick, LK.ringThick, segLen)
		s.Color = color
		s.Transparency = 0.1
		-- each bar lies along the circle's tangent in the ring's plane
		s.CFrame = frame * CFrame.Angles(0, 0, a) * CFrame.new(0, rad, 0) * CFrame.Angles(0, math.rad(90), 0)
	end
end

local function hideRings()
	for k = 1, #rings do
		drawRing(k, nil, Vector3.zero, Color3.new())
	end
	for _, g in ghostBody do
		g.Transparency = 1
	end
end

local function drawRun(r: Run)
	local c = r.course
	local nextI = r.passed + 1
	for k = 1, #rings do
		local i = nextI + k - 1
		local ring = c.rings[i]
		local prev = if i > 1 then c.rings[i - 1] else { c.pad[1], c.pad[2], c.pad[3] }
		local face = if ring
			then Vector3.new(ring[1] - prev[1], ring[2] - prev[2], ring[3] - prev[3])
			else Vector3.zero
		drawRing(k, ring, face, if k == 1 then rgb(LK.next) else rgb(LK.later))
	end
end

local function ghostStep(r: Run, now: number)
	local g = r.ghost
	if not g or r.phase ~= "go" then
		for _, b in ghostBody do
			b.Transparency = 1
		end
		return
	end
	local t = now - r.goAt
	local x, y, z = TrialMath.ghostAt(g, r.rate, t)
	local x2, _, z2 = TrialMath.ghostAt(g, r.rate, t + 0.1)
	if not x then
		for _, b in ghostBody do
			b.Transparency = 1
		end
		return
	end
	local at = Vector3.new(x, y, z)
	local way = if x2 then Vector3.new(x2 - x, 0, z2 - z) else Vector3.zero
	local cf = if way.Magnitude > 0.05 then CFrame.lookAt(at, at + way) else CFrame.new(at)
	ghostBody[1].CFrame = cf * CFrame.new(0, 1.6, 0)
	ghostBody[2].CFrame = cf * CFrame.new(0, -0.6, 0)
	ghostBody[3].CFrame = cf * CFrame.new(0, -2.8, 0)
	for _, b in ghostBody do
		b.Transparency = 0.45
	end
end

local function rootPos(): Vector3?
	local ch = player.Character
	local r = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
	return r and r.Position
end

local function bestOf(id: string): number?
	local b = State.profile.trialBest
	return if type(b) == "table" then b[id] else nil
end

local function endRun()
	run = nil
	hideRings()
	TrialHud.hideAll()
	TrialClient.Changed:Fire("off")
end

local function onState(d: any)
	if type(d) ~= "table" or type(d.course) ~= "string" then
		return
	end
	local index = TrialMath.index(T, d.course)
	if not index then
		return
	end
	local c = T.courses[index]
	local now = os.clock()
	if d.phase == "count" then
		local ghost = nil
		local text = if type(d.ghost) == "string" then d.ghost else (ghosts[c.id] and ghosts[c.id].text)
		if text then
			ghost = TrialMath.decode(T, text)
		end
		run = {
			index = index,
			course = c,
			phase = "count",
			goAt = now + (tonumber(d.count) or T.countdown),
			countEnd = now + (tonumber(d.count) or T.countdown),
			shown = -1,
			passed = 0,
			best = tonumber(d.best) or bestOf(c.id),
			ghost = ghost,
			rate = tonumber(d.rate) or T.ghost.rate,
		}
		TrialHud.showPad(nil)
		TrialClient.Changed:Fire("count")
	elseif d.phase == "go" and run and run.index == index then
		run.phase = "go"
		run.goAt = now
		TrialHud.countdown(0)
		AudioController.play("trialGo")
		task.delay(0.8, function()
			if run and run.phase == "go" then
				TrialHud.countdown(nil)
			end
		end)
		TrialClient.Changed:Fire("go")
	elseif d.phase == "ring" and run and run.index == index then
		run.passed = math.max(run.passed, tonumber(d.ring) or 0)
		local r = c.rings[run.passed]
		AudioController.play("trialGate", if r then Vector3.new(r[1], r[2], r[3]) else nil)
		TrialHud.ringPop()
	elseif d.phase == "done" then
		endRun()
		if type(d.ghost) == "string" then
			ghosts[c.id] = { text = d.ghost, rate = tonumber(d.rate) or T.ghost.rate }
		end
		if type(State.profile.trialBest) ~= "table" then
			State.profile.trialBest = {}
		end
		if type(d.best) == "number" then
			State.profile.trialBest[c.id] = d.best
		end
		AudioController.play(if d.newBest then "trialRecord" else "trialFinish")
		TrialHud.result(index, d)
	elseif d.phase == "over" or d.phase == "refused" then
		if d.phase == "over" then
			endRun()
		end
		local why = T.lines.reasons[tostring(d.why)]
		if why then
			Toasts.show({ id = "note", text = why })
		end
	end
end

local function step()
	local now = os.clock()
	local r = run
	if r then
		if r.phase == "count" then
			local left = math.ceil(r.countEnd - now)
			if left >= 1 and left ~= r.shown then
				r.shown = left
				TrialHud.countdown(left)
				AudioController.play("trialCount")
			end
			TrialHud.run(0, 0, #r.course.rings, r.best)
		else
			TrialHud.run(now - r.goAt, r.passed, #r.course.rings, r.best)
		end
		drawRun(r)
		ghostStep(r, now)
		return
	end
	-- not running: the pad card for the pad you stand on
	local pos = rootPos()
	local onIndex: number? = nil
	if pos then
		for i, c in T.courses do
			if TrialMath.onPad(T, c, pos.X, pos.Y, pos.Z) then
				onIndex = i
				break
			end
		end
	end
	if onIndex then
		local c = T.courses[onIndex]
		TrialHud.showPad(onIndex, bestOf(c.id), State.hero.mobility == c.pick)
	elseif TrialHud.padShown() then
		TrialHud.showPad(nil)
	end
end

function TrialClient.running(): boolean
	return run ~= nil
end

function TrialClient.init()
	buildArt()
	TrialHud.init()
	TrialHud.onStart = function(index: number)
		Net.send("TrialStart", index)
	end
	TrialHud.onQuit = function()
		Net.send("TrialQuit")
	end
	TrialHud.onBoard = function(index: number)
		TrialHud.board(index, nil)
		Net.send("TrialBoard", index)
	end
	Net.listen("TrialState", onState)
	Net.listen("TrialBoardData", function(d)
		if type(d) == "table" and type(d.course) == "string" then
			local index = TrialMath.index(T, d.course)
			if index then
				TrialHud.board(index, d)
			end
		end
	end)
	player.CharacterAdded:Connect(function()
		if run then
			endRun()
		end
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("TrialClient", step))
	local _ = pads
end

return TrialClient
