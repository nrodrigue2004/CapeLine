-- TrialHud: the mobility time trials' screens (nate, 2026-11-23, Everything Left 879; Config.Trials, Shared.TrialMath,
-- Controllers.TrialClient drives it). Phones first: every button is at least Config.Ui.touchTarget tall, nothing
-- sits under the thumbs (the panels hang from the top middle), and text is fixed words (no free text).
-- * the pad card: standing on a start pad, the course's name, your best, the medal times and START / BOARD (or
--   "FOR <PICK> HEROES" when it is another pick's course)
-- * the countdown: 3, 2, 1, GO! big in the middle
-- * the run bar: the clock, the rings passed, your best to beat, and QUIT
-- * the result card: the time, the medal stamp, NEW BEST!, the Credits, and AGAIN / BOARD / CLOSE
-- * the board: the week's top 10 with Roblox display names, your own row pinned under them
-- PLACEHOLDER ART: Kit panels until the art pass.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local TrialMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrialMath"))

local Kit = require(script.Parent.Kit)

local TrialHud = {}

local T = Config.Trials
local L = T.lines
local TOUCH = Config.Ui.touchTarget

-- what the buttons do (TrialClient sets them)
TrialHud.onStart = nil :: ((index: number) -> ())?
TrialHud.onQuit = nil :: (() -> ())?
TrialHud.onBoard = nil :: ((index: number) -> ())?

local gui: ScreenGui
local pad: Frame
local padTitle: TextLabel
local padInfo: TextLabel
local padStart: TextButton
local padBoard: TextButton
local count: TextLabel
local bar: Frame
local barClock: TextLabel
local barInfo: TextLabel
local result: Frame
local resTitle: TextLabel
local resTime: TextLabel
local resInfo: TextLabel
local board: Frame
local boardTitle: TextLabel
local boardList: Frame
local padIndex = 0
local resultIndex = 0

local MEDAL_COLORS = {
	Color3.fromRGB(214, 140, 80),
	Color3.fromRGB(210, 214, 226),
	Color3.fromRGB(255, 210, 60),
}

local function pickName(pick: string): string
	local m = Config.Move.mobility[pick]
	return string.upper(m and m.name or pick)
end

local function medalLine(c: any): string
	local m = c.medals
	return string.format(
		"GOLD %s   SILVER %s   BRONZE %s",
		TrialMath.clock(m[1]),
		TrialMath.clock(m[2]),
		TrialMath.clock(m[3])
	)
end

local function panel(name: string, size: UDim2, y: number): Frame
	local f = Kit.frame({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, y),
		Size = size,
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(f, Kit.color.gold, 3)
	f.Parent = gui
	return f
end

local function text(parent: Instance, props: { [string]: any }): TextLabel
	local l = Kit.label(props)
	l.Parent = parent
	return l
end

function TrialHud.init()
	gui = Kit.screen("Trials", 8)

	-- the pad card
	pad = panel("TrialPad", UDim2.new(0, 360, 0, 150), 96)
	padTitle = text(pad, {
		Text = "",
		Size = UDim2.new(1, -20, 0, 34),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Kit.color.gold,
		maxText = 30,
	})
	padInfo = text(pad, {
		Text = "",
		Size = UDim2.new(1, -20, 0, 40),
		Position = UDim2.fromOffset(10, 40),
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 15,
	})
	padStart = Kit.button({
		Text = L.start,
		Size = UDim2.new(0.6, -15, 0, TOUCH),
		Position = UDim2.new(0, 10, 1, -TOUCH - 8),
		BackgroundColor3 = Kit.color.gold,
	}, function()
		if TrialHud.onStart and padIndex > 0 then
			TrialHud.onStart(padIndex)
		end
	end)
	padStart.Parent = pad
	padBoard = Kit.button({
		Text = L.board,
		Size = UDim2.new(0.4, -5, 0, TOUCH),
		Position = UDim2.new(0.6, -5, 1, -TOUCH - 8),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		if TrialHud.onBoard and padIndex > 0 then
			TrialHud.onBoard(padIndex)
		end
	end)
	padBoard.Parent = pad

	-- the countdown
	count = text(gui, {
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.38),
		Size = UDim2.fromOffset(260, 130),
		TextColor3 = Kit.color.gold,
		maxText = 120,
		Visible = false,
	})

	-- the run bar
	bar = panel("TrialBar", UDim2.new(0, 300, 0, 70), 70)
	barClock = text(bar, {
		Text = "",
		Size = UDim2.new(0.6, -10, 0, 40),
		Position = UDim2.fromOffset(10, 4),
		TextColor3 = Kit.color.paper,
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 36,
	})
	barInfo = text(bar, {
		Text = "",
		Size = UDim2.new(0.6, -10, 0, 20),
		Position = UDim2.fromOffset(10, 44),
		TextColor3 = Kit.color.volt,
		Font = Kit.bodyFont,
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 14,
	})
	local quit = Kit.button({
		Text = L.quit,
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.new(0.4, -14, 0, TOUCH - 4),
		Position = UDim2.new(1, -8, 0.5, 0),
		BackgroundColor3 = Kit.color.red,
	}, function()
		if TrialHud.onQuit then
			TrialHud.onQuit()
		end
	end)
	quit.Parent = bar

	-- the result card
	result = panel("TrialResult", UDim2.new(0, 360, 0, 210), 90)
	resTitle = text(result, {
		Text = "",
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Kit.color.gold,
		maxText = 28,
	})
	resTime = text(result, {
		Text = "",
		Size = UDim2.new(1, -20, 0, 50),
		Position = UDim2.fromOffset(10, 36),
		TextColor3 = Kit.color.paper,
		maxText = 48,
	})
	resInfo = text(result, {
		Text = "",
		Size = UDim2.new(1, -20, 0, 52),
		Position = UDim2.fromOffset(10, 88),
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 15,
	})
	local again = Kit.button({
		Text = L.retry,
		Size = UDim2.new(1 / 3, -10, 0, TOUCH),
		Position = UDim2.new(0, 8, 1, -TOUCH - 8),
		BackgroundColor3 = Kit.color.gold,
	}, function()
		result.Visible = false
		if TrialHud.onStart and resultIndex > 0 then
			TrialHud.onStart(resultIndex)
		end
	end)
	again.Parent = result
	local rb = Kit.button({
		Text = L.board,
		Size = UDim2.new(1 / 3, -10, 0, TOUCH),
		Position = UDim2.new(1 / 3, 4, 1, -TOUCH - 8),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		result.Visible = false
		if TrialHud.onBoard and resultIndex > 0 then
			TrialHud.onBoard(resultIndex)
		end
	end)
	rb.Parent = result
	local close = Kit.button({
		Text = L.close,
		Size = UDim2.new(1 / 3, -10, 0, TOUCH),
		Position = UDim2.new(2 / 3, 2, 1, -TOUCH - 8),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		result.Visible = false
	end)
	close.Parent = result

	-- the board
	board = panel("TrialBoard", UDim2.new(0, 360, 0, 380), 70)
	boardTitle = text(board, {
		Text = "",
		Size = UDim2.new(1, -20, 0, 30),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Kit.color.gold,
		maxText = 26,
	})
	boardList = Instance.new("Frame")
	boardList.BackgroundTransparency = 1
	boardList.Size = UDim2.new(1, -20, 1, -TOUCH - 54)
	boardList.Position = UDim2.fromOffset(10, 40)
	boardList.Parent = board
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 2)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = boardList
	local bclose = Kit.button({
		Text = L.close,
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.new(0.5, 0, 0, TOUCH),
		Position = UDim2.new(0.5, 0, 1, -8),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		board.Visible = false
	end)
	bclose.Parent = board
end

-- the pad card for a course (nil hides it). best: your best ms; mine: this course is your pick's
function TrialHud.showPad(index: number?, best: number?, mine: boolean?)
	if not index then
		pad.Visible = false
		padIndex = 0
		return
	end
	local c = T.courses[index]
	padIndex = index
	padTitle.Text = string.format("%s  (%s)", c.name, pickName(c.pick))
	if mine then
		padInfo.Text = string.format(
			"%s %s\n%s",
			L.best,
			if best then TrialMath.clock(best / 1000) else L.noTime,
			medalLine(c)
		)
	else
		padInfo.Text = string.format(L.forPick, pickName(c.pick)) .. "\n" .. medalLine(c)
	end
	padStart.Visible = mine == true
	pad.Visible = true
end

function TrialHud.padShown(): boolean
	return pad.Visible
end

-- the countdown's number (0: GO!, nil: hidden)
function TrialHud.countdown(n: number?)
	if n == nil then
		count.Visible = false
		return
	end
	count.Text = if n <= 0 then L.go else tostring(n)
	count.Visible = true
	Kit.bounce(count)
end

-- the run bar (nil hides it): seconds so far, rings passed of total, the best to beat (ms)
function TrialHud.run(seconds: number?, passed: number?, total: number?, best: number?)
	if seconds == nil then
		bar.Visible = false
		return
	end
	pad.Visible = false
	result.Visible = false
	bar.Visible = true
	barClock.Text = TrialMath.clock(seconds)
	barInfo.Text = string.format(
		"RINGS %d/%d   %s %s",
		passed or 0,
		total or 0,
		L.best,
		if best then TrialMath.clock(best / 1000) else L.noTime
	)
end

function TrialHud.ringPop()
	Kit.bounce(barInfo)
end

-- the result card
function TrialHud.result(index: number, d: { [string]: any })
	local c = T.courses[index]
	resultIndex = index
	bar.Visible = false
	local medal = tonumber(d.medal) or 0
	resTitle.Text = c.name
	resTime.Text = TrialMath.clock((tonumber(d.ms) or 0) / 1000)
	local bits = {}
	if medal > 0 then
		table.insert(bits, T.medalNames[medal] .. "!")
		resTitle.TextColor3 = MEDAL_COLORS[medal]
	else
		resTitle.TextColor3 = Kit.color.gold
	end
	if d.newBest then
		table.insert(bits, L.newBest)
	end
	if (tonumber(d.credits) or 0) > 0 then
		table.insert(bits, string.format("+%d CREDITS", d.credits))
	end
	table.insert(
		bits,
		string.format(
			"%s %s   %s %s",
			L.best,
			if d.best then TrialMath.clock(d.best / 1000) else L.noTime,
			L.week,
			if d.weekBest then TrialMath.clock(d.weekBest / 1000) else L.noTime
		)
	)
	resInfo.Text = table.concat(bits, "   ")
	result.Visible = true
	Kit.bounce(result)
end

function TrialHud.hideAll()
	bar.Visible = false
	count.Visible = false
end

-- the week's board for a course
function TrialHud.board(index: number, d: { [string]: any }?)
	local c = T.courses[index]
	boardTitle.Text = string.format("%s: %s", c.name, L.week)
	for _, ch in boardList:GetChildren() do
		if ch:IsA("GuiObject") then
			ch:Destroy()
		end
	end
	local function row(order: number, rank: string, name: string, ms: number?, me: boolean?)
		local r = Kit.label({
			Text = string.format(
				"%s  %s  %s",
				rank,
				name,
				if ms then TrialMath.clock(ms / 1000) else L.noTime
			),
			Size = UDim2.new(1, 0, 0, 24),
			TextColor3 = if me then Kit.color.gold else Kit.color.paper,
			Font = Kit.bodyFont,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = order,
			maxText = 16,
		})
		r.Parent = boardList
	end
	if not d then
		row(1, "", "...", nil)
	elseif d.error then
		row(1, "", "The board could not load. Try again soon.", nil)
	else
		local rows = d.rows or {}
		for i, r in rows do
			row(i, string.format("#%s", tostring(r.rank or "-")), tostring(r.name or "Hero"), r.ms, r.me)
		end
		if #rows == 0 then
			row(1, "", "No times yet this week", nil)
		end
		local mine = d.mine
		if mine and mine.ms then
			row(99, if mine.rank then "#" .. tostring(mine.rank) else "YOU", "YOU", mine.ms, true)
		end
	end
	board.Visible = true
	Kit.opening("TrialBoard", board, function()
		board.Visible = false
	end, true)
end

return TrialHud
