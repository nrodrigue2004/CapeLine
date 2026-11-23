-- PrologueVideo: the Ceremony prologue as a pre-rendered film (EL 831, nate 2026-11-23: "Pre-rendered video" after
-- "the camera just goes inside the characters... The animations are shit... the dialogue isnt synced"). The film
-- (art/blender/prologue_film.py: the game's set, the game's looks, full-body motion capture, authored and checked
-- cameras) plays full screen from the ceremony to the suit's flash, then the hero stands on the last roof in the
-- designed look and the descent is the player's (OpeningService.filmDone).
-- * Config.Story.opening.video.id: 0 until the upload is allowed (nate's ID check); the in-engine prologue plays then,
--   and whenever the video has not loaded within `load` s.
-- * Config.PrologueFilm (generated with the film, so nothing can drift): the side's branch (the hero's SHIELD or the
--   villain's SMASH; the other side's is skipped by a seek), the taps (the video holds on the frame until the press:
--   QteHud's prompt, its key, a tap or a click), the Ceremony's choice card over its frame (OpeningAct 12; the
--   server's card, StoryHud draws it), and every line cued to the video's own time (GuideHud.timeline).
-- * SKIP (a prologue seen before) ends the film at once; the film's end (or SKIP) is OpeningAct 13.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContentProvider = game:GetService("ContentProvider")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local OpeningPlan = require(Shared:WaitForChild("OpeningPlan"))
local FilmCues = require(Shared:WaitForChild("FilmCues"))

local Controllers = script.Parent.Parent.Controllers
local Ui = script.Parent.Parent.Ui
local StoryClient = require(Controllers.StoryClient)
local InputController = require(Controllers.InputController)
local AudioController = require(Controllers.AudioController)
local Kit = require(Ui.Kit)
local QteHud = require(Ui.QteHud)
local GuideHud = require(Ui.GuideHud)

local PrologueVideo = {}

local V = Config.Story.opening.video
local F = Config.PrologueFilm
local ACTION = { shield = "Block", smash = "Basic", jump = "Leap", suit = "Block" }
local HOLD = 0.6 -- the suit's hold, seconds

local player = Players.LocalPlayer
local gui: ScreenGui? = nil
local frame: VideoFrame? = nil
local white: Frame? = nil
local skipBtn: TextButton? = nil
local tried = false -- one try a run (a failed load leaves the in-engine prologue)

type Run = {
	side: string,
	branch: string, -- "BH" or "BV"
	tapIdx: number,
	tap: any?, -- the tap up now
	heldAt: number?,
	asked: boolean,
	askedAt: number?,
	sawCard: boolean,
	ended: boolean,
	lines: { any },
	key: {},
}
local run: Run? = nil

function PrologueVideo.playing(): boolean
	return run ~= nil
end

local finishFwd: () -> ()

local function build()
	if gui then
		return
	end
	local g = Kit.screen("PrologueVideo", 6) -- over the world and the HUD, under the guide lines (8) and the choice card (7)
	g.IgnoreGuiInset = true
	g.ScreenInsets = Enum.ScreenInsets.None
	g.Enabled = false
	local back = Instance.new("Frame")
	back.Name = "Black"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BorderSizePixel = 0
	back.Parent = g
	local vf = Instance.new("VideoFrame")
	vf.Name = "Prologue"
	vf.AnchorPoint = Vector2.new(0.5, 0.5)
	vf.Position = UDim2.fromScale(0.5, 0.5)
	vf.Size = UDim2.fromScale(1, 1)
	vf.BackgroundTransparency = 1
	vf.Looped = false
	vf.Volume = V.volume or 1
	vf.Video = "rbxassetid://" .. tostring(V.id)
	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 16 / 9
	ar.AspectType = Enum.AspectType.ScaleWithParentSize
	ar.Parent = vf
	vf.Parent = back
	local function fit()
		local size = g.AbsoluteSize
		if size.X > 0 and size.Y > 0 then
			-- cover on any screen: the wider side fills, the other crops (a phone's tall or wide screen alike)
			ar.DominantAxis = if size.X / size.Y >= 16 / 9
				then Enum.DominantAxis.Width
				else Enum.DominantAxis.Height
		end
	end
	g:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local w = Instance.new("Frame")
	w.Name = "Flash"
	w.Size = UDim2.fromScale(1, 1)
	w.BackgroundColor3 = Color3.new(1, 1, 1)
	w.BackgroundTransparency = 1
	w.BorderSizePixel = 0
	w.ZIndex = 5
	w.Parent = g
	local b = Instance.new("TextButton")
	b.Text = "SKIP"
	b.Font = Enum.Font.GothamBlack
	b.TextScaled = true
	b.BackgroundColor3 = Kit.color.ink
	b.BackgroundTransparency = 0.2
	b.TextColor3 = Kit.color.paper
	b.Parent = g
	b.Activated:Connect(function()
		finishFwd()
	end)
	b.Name = "Skip"
	b.AnchorPoint = Vector2.new(1, 0)
	b.Position = UDim2.new(1, -16, 0, 16)
	b.Size = UDim2.fromOffset(110, 44) -- a thumb's size on a phone
	b.ZIndex = 6
	b.Visible = false
	gui, frame, white, skipBtn = g, vf, w, b
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ vf })
		end)
	end)
end

local function cinemaBars(on: boolean)
	local bars = player:FindFirstChildOfClass("PlayerGui")
	local g = bars and bars:FindFirstChild("CinemaBars")
	if g and g:IsA("ScreenGui") then
		g.Enabled = on
	end
end

local function finish()
	local r = run
	if not r or r.ended then
		return
	end
	r.ended = true
	QteHud.hide()
	Net.send("OpeningAct", 13)
	-- out of the film's white flash into the world
	local g, w, vf = gui, white, frame
	if w then
		w.BackgroundTransparency = 0
	end
	if vf then
		pcall(function()
			vf:Pause()
		end)
		vf.Visible = false
	end
	task.delay(0.35, function()
		if w then
			TweenService:Create(w, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		end
		task.wait(0.65)
		if run == r then
			run = nil
			StoryClient.filmOn = false
			GuideHud.timeline(nil, nil, 0)
			if g then
				g.Enabled = false
			end
			if vf then
				vf.Visible = true
			end
			cinemaBars(true)
		end
	end)
end

finishFwd = finish

local function start(side: string, seen: boolean)
	local vf, g = frame, gui
	if not vf or not g then
		return false
	end
	local ok = pcall(function()
		vf.TimePosition = 0
		vf:Play()
	end)
	if not ok then
		return false
	end
	run = {
		side = side,
		branch = if side == "villain" then "BV" else "BH",
		tapIdx = 1,
		tap = nil,
		heldAt = nil,
		asked = false,
		askedAt = nil,
		sawCard = false,
		ended = false,
		lines = FilmCues.lines(F, side),
		key = {},
	}
	StoryClient.filmOn = true
	g.Enabled = true
	if skipBtn then
		skipBtn.Visible = seen
	end
	cinemaBars(false)
	Net.send("OpeningAct", 11)
	return true
end

local function resume()
	local vf = frame
	if vf then
		pcall(function()
			vf:Play()
		end)
	end
end

local function hold()
	local vf = frame
	if vf then
		pcall(function()
			vf:Pause()
		end)
	end
end

-- a tap answered: the video plays on
local function answered()
	local r = run
	if not r or not r.tap then
		return
	end
	local kind = r.tap.kind
	r.tap = nil
	r.heldAt = nil
	r.tapIdx += 1
	QteHud.result("hit")
	AudioController.play(if kind == "smash" or kind == "suit" then "super" else "cast", nil)
	resume()
end

local function pressed(act: string?)
	local r = run
	local tap = r and r.tap
	if not r or not tap or (act and act ~= ACTION[tap.kind]) then
		return
	end
	if tap.kind == "suit" then
		r.heldAt = r.heldAt or os.clock()
	else
		answered()
	end
end

local function released()
	local r = run
	if r and r.tap and r.tap.kind == "suit" then
		r.heldAt = nil
		QteHud.progress(0)
	end
end

local function tick()
	local r = run
	local vf = frame
	if not r or r.ended or not vf then
		return
	end
	QteHud.frame()
	local t = vf.TimePosition
	-- the other side's branch: jumped over
	local to = FilmCues.seekFrom(F, r.side, t)
	if to then
		vf.TimePosition = to
		return
	end
	-- the lines, on the video's own clock
	GuideHud.timeline(r.key, r.lines, t)
	-- a tap up: hold on its frame until the press (the suit fills while held)
	if r.tap then
		if r.heldAt then
			local f = (os.clock() - r.heldAt) / HOLD
			QteHud.progress(f)
			if f >= 1 then
				answered()
			end
		end
		return
	end
	-- the Ceremony's choice over its frame: the server's card (StoryHud), the video held until it is answered
	local at = F.choice[r.branch]
	if at and t >= at and not r.asked then
		r.asked = true
		r.askedAt = os.clock()
		hold()
		Net.send("OpeningAct", 12)
		return
	end
	if r.asked and r.askedAt then
		local up = StoryClient.choice ~= nil
		r.sawCard = r.sawCard or up
		local o = StoryClient.opening
		local waiting = (o and o.choosing) or up
		if waiting and os.clock() - r.askedAt < V.pickWait then
			return
		end
		if not waiting and not r.sawCard and os.clock() - r.askedAt < 1.5 then
			return -- the card is on its way
		end
		r.askedAt = nil
		resume()
	end
	local taps = FilmCues.taps(F, r.side)
	local nxt = taps[r.tapIdx]
	if nxt and t >= nxt.t then
		r.tap = nxt
		hold()
		QteHud.show(nxt.word, ACTION[nxt.kind], math.huge, if nxt.kind == "suit" then "hold" else "press")
		return
	end
	if t >= F.length - 0.05 or (vf.TimeLength > 0 and t >= vf.TimeLength - 0.05) then
		finish()
	end
end

local function onState()
	local o = StoryClient.opening
	if run then
		-- the server moved on (a time out, a jump, the end): the film ends with it
		if not o or (o.step ~= OpeningPlan.CODE.ceremony and not o.film) then
			finish()
		end
		return
	end
	if tried or not o or o.hold or o.step ~= OpeningPlan.CODE.ceremony or (tonumber(V.id) or 0) <= 0 then
		return
	end
	tried = true
	build()
	local side = o.side or "hero"
	local seen = o.seen == true
	task.spawn(function()
		local t0 = os.clock()
		while frame and not frame.IsLoaded and os.clock() - t0 < V.load do
			task.wait(0.1)
		end
		local now = StoryClient.opening
		if frame and frame.IsLoaded and now and now.step == OpeningPlan.CODE.ceremony and not now.hold then
			start(side, seen)
		end
	end)
end

function PrologueVideo.init()
	StoryClient.Changed:Connect(function(what)
		if what == "opening" then
			onState()
		end
	end)
	if (tonumber(V.id) or 0) > 0 then
		build()
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if not run or not run.tap then
			return
		end
		if processed and input.UserInputType == Enum.UserInputType.Keyboard then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			pressed(if run.tap.kind == "smash" then "Basic" else nil)
			return
		end
		pressed(InputController.actionOf(input.KeyCode))
	end)
	UserInputService.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if
			t == Enum.UserInputType.Keyboard
			or t == Enum.UserInputType.MouseButton1
			or t == Enum.UserInputType.Touch
			or t == Enum.UserInputType.Gamepad1
		then
			released()
		end
	end)
	QteHud.Pressed:Connect(function()
		if run and run.tap and run.tap.kind ~= "suit" then
			answered()
		end
	end)
	QteHud.Held:Connect(function(down: boolean)
		if run and run.tap and run.tap.kind == "suit" then
			if down then
				pressed(nil)
			else
				released()
			end
		end
	end)
	RunService.RenderStepped:Connect(tick)
end

return PrologueVideo
