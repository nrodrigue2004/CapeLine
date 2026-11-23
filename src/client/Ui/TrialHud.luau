-- TrialHud: the mobility time trials' screens (nate, 2026-11-23, Everything Left 879; Config.Trials, Shared.TrialMath,
-- Controllers.TrialClient drives it). Phones first: every button is at least Config.Ui.touchTarget tall, nothing
-- sits under the thumbs (the panels hang from the top middle), and text is fixed words (no free text).
-- * the pad card: standing on a start pad, the course's name, your best, the medal times and START / BOARD (or
--   "FOR <PICK> HEROES" when it is another pick's course)
-- * the countdown: 3, 2, 1, GO! big in the middle
-- * the run bar: the clock, the rings passed, your best to beat, and QUIT
-- * the result card: the time, the medal stamp, NEW BEST!, the Credits, and AGAIN / BOARD / CLOSE
-- * the board: the week's top 10 with Roblox display names, your own row pinned under them
-- The missions lane's phone pass (2026-11-23): on touch the pad card and the run bar take Kit.cornerCard's box (over
-- the radar and status card, beside the top row, above the move stick: never over the action buttons, so QUIT is
-- never a thumb's slip from a skill), their buttons beside the words on a phone and the medal line shortened to the
-- next medal to beat; the result card sits under the top row (TouchLayout.cardBelowRow) and the board is fitted to
-- the screen (Kit.fit) with its rows in a scrolling list.
-- PLACEHOLDER ART: Kit panels until the art pass.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local TrialMath = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrialMath"))
local TouchLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TouchLayout"))

local Kit = require(script.Parent.Kit)

local TrialHud = {}

local T = Config.Trials
local L = T.lines
local TOUCH = Config.Ui.touchTarget
local CARD = Config.Ui.phone.card

-- what the buttons do (TrialClient sets them)
TrialHud.onStart = nil :: ((index: number) -> ())?
TrialHud.onQuit = nil :: (() -> ())?
TrialHud.onBoard = nil :: ((index: number) -> ())?
TrialHud.padBest = nil :: number?
TrialHud.padMine = nil :: boolean?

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
local barQuit: TextButton
local result: Frame
local resTitle: TextLabel
local resTime: TextLabel
local resInfo: TextLabel
local board: Frame
local boardTitle: TextLabel
local boardList: ScrollingFrame
local padCompact = false -- the pad card in the phone corner: the short medal line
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

-- the phone corner's short line: the next medal to beat (the gold once it is yours)
function TrialHud.nextMedal(c: any, best: number?): string
	local m = c.medals
	-- the times run gold (1) to bronze (3); medal numbers run bronze (1) to gold (3)
	for i = 3, 1, -1 do
		if not best or best / 1000 > m[i] then
			return string.format("NEXT %s %s", T.medalNames[4 - i], TrialMath.clock(m[i]))
		end
	end
	return string.format("%s %s", T.medalNames[3], TrialMath.clock(m[1]))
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
		-- the middle of the screen, under the phone corner's run bar (the missions lane's phone pass)
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromOffset(220, 110),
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
	barQuit = Kit.button({
		Name = "Quit",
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
	barQuit.Parent = bar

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
	boardList = Instance.new("ScrollingFrame")
	boardList.Name = "Rows"
	boardList.BackgroundTransparency = 1
	boardList.BorderSizePixel = 0
	boardList.ScrollBarThickness = 6
	boardList.ScrollingDirection = Enum.ScrollingDirection.Y
	boardList.CanvasSize = UDim2.new()
	boardList.AutomaticCanvasSize = Enum.AutomaticSize.Y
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
	TrialHud.layout()
end

-- The phone pass: where the cards go for this screen and device (see the header)
local function stackedText(
	card: GuiObject,
	title: TextLabel,
	info: TextLabel,
	w: number,
	h: number,
	buttons: number
)
	local pad = CARD.pad
	local avail = h - buttons - 3 * pad
	local th = math.min(34, math.floor(avail * 0.45))
	title.Size = UDim2.fromOffset(w - 2 * pad - 8, th)
	title.Position = UDim2.fromOffset(pad + 4, pad)
	info.Size = UDim2.fromOffset(w - 2 * pad - 8, avail - th)
	info.Position = UDim2.fromOffset(pad + 4, pad + th)
	card:SetAttribute("Stacked", true)
end

local function arrangePad(card: GuiObject, corner: boolean, w: number, h: number)
	local pad = CARD.pad
	padCompact = corner and h < CARD.stackBelow
	if padCompact then
		-- a phone: the words on the left, START and BOARD beside them at the card's full height
		local bh, bw = h - 2 * pad, CARD.side
		padBoard.Size = UDim2.fromOffset(bw, bh)
		padBoard.Position = UDim2.new(1, -pad - bw, 0, pad)
		padStart.Size = UDim2.fromOffset(bw, bh)
		padStart.Position = UDim2.new(1, -2 * pad - 2 * bw, 0, pad)
		local tw = w - 4 * pad - 2 * bw
		local th = math.floor(bh * 0.42)
		padTitle.Size = UDim2.fromOffset(tw, th)
		padTitle.Position = UDim2.fromOffset(pad, pad)
		padInfo.Size = UDim2.fromOffset(tw, bh - th)
		padInfo.Position = UDim2.fromOffset(pad, pad + th)
		card:SetAttribute("Stacked", false)
	else
		local bh = math.min(TOUCH, h - 2 * pad - 40)
		stackedText(card, padTitle, padInfo, w, h, bh)
		padStart.Size = UDim2.new(0.6, -15, 0, bh)
		padStart.Position = UDim2.new(0, 10, 1, -bh - pad)
		padBoard.Size = UDim2.new(0.4, -5, 0, bh)
		padBoard.Position = UDim2.new(0.6, -5, 1, -bh - pad)
	end
	if padIndex > 0 and pad.Visible then
		TrialHud.showPad(padIndex, TrialHud.padBest, TrialHud.padMine)
	end
end

local function arrangeBar(card: GuiObject, corner: boolean, w: number, h: number)
	local pad = CARD.pad
	if corner then
		-- the clock and rings on the left, QUIT on the right: never beside a skill button
		h = math.min(h, CARD.minH + 16)
		card.Size = UDim2.fromOffset(w, h)
	end
	local bh = math.min(TOUCH - 4, h - 2 * pad)
	local bw = if corner then CARD.side else math.floor(w * 0.4) - 14
	barQuit.AnchorPoint = Vector2.new(1, 0.5)
	barQuit.Size = UDim2.fromOffset(bw, bh)
	barQuit.Position = UDim2.new(1, -pad - 2, 0.5, 0)
	local tw = w - 3 * pad - bw - 4
	local ch = math.floor((h - 2 * pad) * 0.62)
	barClock.Size = UDim2.fromOffset(tw, ch)
	barClock.Position = UDim2.fromOffset(pad + 4, pad)
	barInfo.Size = UDim2.fromOffset(tw, h - 2 * pad - ch)
	barInfo.Position = UDim2.fromOffset(pad + 4, pad + ch)
end

local laidOut = false
function TrialHud.layout()
	if laidOut then
		return
	end
	laidOut = true
	Kit.cornerCard(pad, function(c: GuiObject)
		c.AnchorPoint = Vector2.new(0.5, 0)
		c.Position = UDim2.new(0.5, 0, 0, 96)
		c.Size = UDim2.fromOffset(360, 150)
	end, arrangePad)
	Kit.cornerCard(bar, function(c: GuiObject)
		c.AnchorPoint = Vector2.new(0.5, 0)
		c.Position = UDim2.new(0.5, 0, 0, 70)
		c.Size = UDim2.fromOffset(300, 70)
	end, arrangeBar)
	-- the result card under the top row (as the boss result card), shrunk to fit
	local fit = Instance.new("UIScale")
	fit.Name = "Fit"
	fit.Parent = result
	local function placeResult()
		local a = Kit.area()
		local k, top = TouchLayout.cardBelowRow(Config, a.X, a.Y, 360, 210)
		fit.Scale = k
		result.AnchorPoint = Vector2.new(0.5, 0)
		result.Position = UDim2.new(0.5, 0, 0, math.floor(top))
	end
	placeResult()
	Kit.LayoutChanged:Connect(placeResult)
	-- the board fitted to the screen (its rows scroll)
	Kit.fit(board, 360, 380, 360, 380)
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
	TrialHud.padBest, TrialHud.padMine = best, mine
	-- the phone corner leaves the pick out of the title (another pick's course says it on the next line)
	padTitle.Text = if padCompact then c.name else string.format("%s  (%s)", c.name, pickName(c.pick))
	local medals = if padCompact then TrialHud.nextMedal(c, best) else medalLine(c)
	if mine then
		padInfo.Text = string.format(
			"%s %s\n%s",
			L.best,
			if best then TrialMath.clock(best / 1000) else L.noTime,
			medals
		)
	else
		padInfo.Text = string.format(L.forPick, pickName(c.pick)) .. "\n" .. medals
	end
	padStart.Visible = mine == true
	if padCompact then
		-- no START on another pick's course: its words take that room
		local bw, p = CARD.side, CARD.pad
		local w = pad.Size.X.Offset
		local tw = w - (if mine then 4 * p + 2 * bw else 3 * p + bw)
		padTitle.Size = UDim2.fromOffset(tw, padTitle.Size.Y.Offset)
		padInfo.Size = UDim2.fromOffset(tw, padInfo.Size.Y.Offset)
	end
	-- a pad: the card pops as the hero steps on it, so it never takes the stick; VIEW goes into it (console lane)
	Kit.padFocus(pad, false)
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
	if not bar.Visible then
		-- a pad: VIEW goes onto QUIT and B there quits (console lane); the run keeps the stick
		Kit.padFocus(bar, false, function()
			if TrialHud.onQuit then
				TrialHud.onQuit()
			end
		end)
	end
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
	-- a pad starts on AGAIN; B closes it as CLOSE (console lane)
	Kit.padFocus(result, true, function()
		result.Visible = false
	end)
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
