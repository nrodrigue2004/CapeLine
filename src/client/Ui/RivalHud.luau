--!strict
-- RivalHud: rivals on screen (2026-12-18; Config.Rivals, RivalService). A rival's challenge shows its name card (the
-- same card a boss gets) and its intro line; its escape, its win over you and its defeat show its line. The Duel
-- Board (the Hall's training floor screen) lists every rival you have met, with its archetype, power, rank and your
-- wins over it, and a REMATCH for a one-on-one in the arena. Calm and readable on a phone: one column of rows,
-- full-size taps, the X and Back close it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local Kit = require(script.Parent.Kit)
local CinemaHud = require(script.Parent.CinemaHud)
local Toasts = require(script.Parent.Toasts)

local RivalHud = {}

local T = Config.Ui.touchTarget
local gui: ScreenGui
local board: Frame
local list: ScrollingFrame
local empty: TextLabel

local function close()
	board.Visible = false
end
RivalHud.close = close

local function row(i: number, r: any)
	local f = Kit.frame({
		Name = "Rival" .. i,
		Size = UDim2.new(1, -8, 0, T + 26),
		BackgroundColor3 = Kit.color.paper,
		LayoutOrder = i,
	})
	Kit.stroke(f, Kit.color.ink, 2)
	local name = Kit.label({
		Text = string.upper(r.name),
		Size = UDim2.new(1, -(T * 3 + 24), 0, 24),
		Position = UDim2.fromOffset(10, 4),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if r.side == "hero" then Color3.fromRGB(40, 110, 220) else Color3.fromRGB(170, 40, 50),
		maxText = 22,
	})
	name.Parent = f
	local sub = Kit.label({
		Text = string.format(
			"%s  ·  %s %s  ·  Rank %d  ·  Wins %d",
			r.title,
			Config.Abilities.setName[r.path] or r.path,
			r.archetype,
			r.rank,
			r.wins
		),
		Size = UDim2.new(1, -(T * 3 + 24), 0, T - 6),
		Position = UDim2.fromOffset(10, 28),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Font = Kit.bodyFont,
		TextColor3 = Kit.color.ink,
		maxText = 14,
	})
	sub.Parent = f
	local go = Kit.button({
		pending = true,
		Text = "REMATCH",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(T * 3, T),
		BackgroundColor3 = Kit.color.gold,
	}, function()
		Net.send("RivalRematch", r.n)
		close()
	end)
	go.Parent = f
	f.Parent = list
end

local function fill(d: any)
	for _, c in list:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local rows = d.list or {}
	for i, r in rows do
		row(i, r)
	end
	empty.Visible = #rows == 0
	empty.Text = string.format(
		"No rivals met yet. They find you out in the city: %d heroes and villains to meet.",
		d.total or #Config.Rivals.order
	)
	list.CanvasSize = UDim2.fromOffset(0, #rows * (T + 32))
	Kit.opening("RivalHud", board, close, true)
	board.Visible = true
end

function RivalHud.init()
	gui = Kit.screen("RivalHud", 6)
	board = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(460, 440),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(board, Kit.color.ink, 4)
	Kit.fit(board, 360, 400, 460, 440)
	board.Parent = gui
	local title = Kit.label({
		Text = "DUEL BOARD",
		Size = UDim2.new(1, -2 * (T + 14), 0, 44),
		Position = UDim2.fromOffset(T + 14, 8),
		TextColor3 = Kit.color.gold,
		maxText = 34,
	})
	title.Parent = board
	local x = Kit.button({
		Text = "X",
		Size = UDim2.fromOffset(T, T - 6),
		Position = UDim2.new(1, -T - 8, 0, 6),
		BackgroundColor3 = Kit.color.paper,
	}, close)
	x.Parent = board
	list = Instance.new("ScrollingFrame")
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(10, 60)
	list.Size = UDim2.new(1, -20, 1, -70)
	list.ScrollBarThickness = 6
	list.Parent = board
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	empty = Kit.label({
		Text = "",
		Size = UDim2.new(1, -20, 0, 80),
		Position = UDim2.fromOffset(10, 70),
		TextWrapped = true,
		Font = Kit.bodyFont,
		TextColor3 = Kit.color.paper,
		maxText = 18,
		Visible = false,
	})
	empty.Parent = board
	Net.listen("RivalState", function(d: any)
		if d.k == "board" then
			fill(d)
		elseif d.k == "challenge" then
			CinemaHud.card(d.name, d.title)
			if d.line then
				Toasts.show({ id = "note", text = string.format('%s: "%s"', d.name, d.line) })
			end
		elseif (d.k == "escape" or d.k == "win" or d.k == "loss") and d.line then
			Toasts.show({ id = "note", text = string.format('%s: "%s"', d.name, d.line) })
		end
	end)
end

return RivalHud
