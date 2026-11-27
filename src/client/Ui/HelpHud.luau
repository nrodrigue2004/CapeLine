-- HelpHud (Everything Left 86): HOW TO PLAY, a page for each deeper system (moving, fighting, block and break,
-- powers and borrowing, gear, the Hero Pass), opened from the MENU drawer. Fixed lines from Config.Ui.help (no
-- free text); the tabs down the left, the page on the right; fits a phone (Kit.fit) and closes with X.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Kit = require(script.Parent.Kit)
local InputController = require(script.Parent.Parent.Controllers.InputController)

local HelpHud = {}

local U = Config.Ui
local T = U.touchTarget
local PAGES = Config.Ui.help
local W, H = 520, 340
local panel: Frame
local tabs: { TextButton } = {}
local body: ScrollingFrame
local current = 1

local function show(i: number)
	current = i
	for k, b in tabs do
		b.BackgroundColor3 = if k == i then Kit.color.gold else Kit.color.paper
	end
	body.CanvasPosition = Vector2.zero
	for _, c in body:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local page = PAGES[i]
	local head = Kit.label({
		Text = page.title,
		Size = UDim2.new(1, -8, 0, 34),
		Position = UDim2.fromOffset(4, 0),
		TextColor3 = Kit.color.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 30,
	})
	head.Parent = body
	-- (Lane B polish 2026-11-23, mobile first) a phone reads its own buttons, not keys; menu keys in brackets go
	local touch = InputController.device == "touch"
	for n, line in page.lines do
		if touch then
			line = (page.touch and page.touch[n]) or string.gsub(line, " %(%u%)", "")
		end
		local l = Kit.label({
			Text = line,
			Size = UDim2.new(1, -8, 0, 56),
			Position = UDim2.fromOffset(4, 40 + (n - 1) * 60),
			TextColor3 = Kit.color.paper,
			Font = Kit.bodyFont,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			maxText = 18,
		})
		l.Parent = body
	end
end

function HelpHud.open(page: number?)
	Kit.opening("HelpHud", panel, HelpHud.close, true)
	show(page or current)
	panel.Visible = true
end

function HelpHud.close()
	panel.Visible = false
end

function HelpHud.init()
	local gui = Kit.screen("HelpHud", 6)
	panel = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(W, H + 50),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(panel, Kit.color.gold, 3)
	-- phone pass: draws smaller on a short screen; (Lane C, 2026-11-27) and shorter, down to minH: the tabs and the
	-- page scroll (at 0.8 a 20:9 phone still had the card off screen and its tabs 39 px tall)
	Kit.fit(panel, W, U.phone.helpMinH, W, H + 50)
	panel.Parent = gui
	local title = Kit.label({
		Text = "HOW TO PLAY",
		Size = UDim2.new(1, -2 * (T + 14), 0, 40),
		Position = UDim2.fromOffset(12, 6),
		TextColor3 = Kit.color.gold,
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 32,
	})
	title.Parent = panel
	local close = Kit.button({
		Text = "X",
		Size = UDim2.fromOffset(T, T - 6),
		Position = UDim2.new(1, -T - 8, 0, 6),
		BackgroundColor3 = Kit.color.paper,
	}, HelpHud.close)
	close.Parent = panel
	-- the page tabs: a column of thumb-sized buttons that scrolls when the card is short (Lane C)
	local column = Instance.new("ScrollingFrame")
	column.Name = "Tabs"
	column.BackgroundTransparency = 1
	column.BorderSizePixel = 0
	column.Position = UDim2.fromOffset(10, 50)
	column.Size = UDim2.new(0, 136, 1, -58)
	column.CanvasSize = UDim2.new()
	column.AutomaticCanvasSize = Enum.AutomaticSize.Y
	column.ScrollBarThickness = 4
	column.ScrollingDirection = Enum.ScrollingDirection.Y
	column.Parent = panel
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = column
	local tabH = math.max(U.phone.minTap, math.floor((H - 10) / #PAGES) - 6)
	for i, page in PAGES do
		local b = Kit.button({
			Text = page.title,
			Size = UDim2.new(0, 128, 0, tabH),
			LayoutOrder = i,
			BackgroundColor3 = Kit.color.paper,
		}, function()
			show(i)
		end)
		b.Parent = column
		tabs[i] = b
	end
	-- the page: its lines scroll when the card is short
	local page = Instance.new("ScrollingFrame")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.Position = UDim2.fromOffset(152, 50)
	page.Size = UDim2.new(1, -164, 1, -58)
	page.CanvasSize = UDim2.new()
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.ScrollBarThickness = 4
	page.ScrollingDirection = Enum.ScrollingDirection.Y
	page.Parent = panel
	body = page
	local open = Kit.button({
		Name = "HelpButton",
		Text = "HOW TO PLAY",
		Size = UDim2.fromOffset(T * 3, T - 10),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		if panel.Visible then
			HelpHud.close()
		else
			HelpHud.open()
		end
	end)
	Kit.dock(open, "Help", 19) -- the MENU drawer, after BOARDS
end

return HelpHud
