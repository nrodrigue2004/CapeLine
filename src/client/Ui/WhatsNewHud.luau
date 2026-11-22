-- WhatsNewHud (Everything Left 688, 2026-11-22): WHAT'S NEW, the update notes. A page from Config.Ui.whatsNew
-- (fixed text, no free text): the headline, then each section's title and short lines, scrolling on a small screen.
-- Opened from the MENU drawer, or by GO on the WELCOME BACK card's "NEW UPDATE" row while the player has not read
-- this update. Opening it saves the update as read (the hidden settings key newsSeen), so the row goes away; the
-- MENU button reads WHAT'S NEW! until then. Fits a phone (Kit.fit) and closes with X.
-- PLACEHOLDER ART: Kit frames and text until the UI pass.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Kit = require(script.Parent.Kit)
local SettingsClient = require(script.Parent.Parent.Controllers.SettingsClient)

local WhatsNewHud = {}

local T = Config.Ui.touchTarget
local NEWS = Config.Ui.whatsNew
local W, H = 520, 380
local panel: Frame
local openButton: TextButton

-- Has the player opened this update's notes?
function WhatsNewHud.unread(): boolean
	return SettingsClient.get("newsSeen") < NEWS.update
end

local function mark()
	if openButton then
		openButton.Text = if WhatsNewHud.unread() then "WHAT'S NEW!" else "WHAT'S NEW"
	end
end

function WhatsNewHud.open()
	Kit.opening("WhatsNewHud", panel, WhatsNewHud.close, true)
	panel.Visible = true
	if WhatsNewHud.unread() then
		SettingsClient.set("newsSeen", NEWS.update)
	end
	mark()
end

function WhatsNewHud.close()
	panel.Visible = false
end

function WhatsNewHud.isOpen(): boolean
	return panel ~= nil and panel.Visible
end

function WhatsNewHud.init()
	local gui = Kit.screen("WhatsNewHud", 6)
	panel = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(W, H),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(panel, Kit.color.gold, 3)
	Kit.fit(panel, W, H, W, H) -- phone pass: draws smaller on a short screen
	panel.Parent = gui
	local title = Kit.label({
		Text = "WHAT'S NEW",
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
	}, WhatsNewHud.close)
	close.Parent = panel
	local body = Instance.new("ScrollingFrame")
	body.Name = "Page"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.Position = UDim2.fromOffset(12, 50)
	body.Size = UDim2.new(1, -24, 1, -60)
	body.ScrollBarThickness = 6
	body.CanvasSize = UDim2.new()
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.Parent = panel
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = body
	local order = 0
	local function add(text: string, color: Color3, height: number, max: number, body2: boolean)
		order += 1
		local l = Kit.label({
			Text = text,
			Size = UDim2.new(1, -10, 0, height),
			TextColor3 = color,
			Font = if body2 then Kit.bodyFont else nil,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = order,
			maxText = max,
		})
		l.Parent = body
	end
	add(NEWS.headline, Kit.color.paper, 34, 22, false)
	for _, sec in NEWS.sections do
		add(sec.title, Kit.color.gold, 28, 20, false)
		for _, line in sec.lines do
			add(line, Kit.color.paper, 44, 17, true)
		end
	end
	openButton = Kit.button({
		Name = "WhatsNewButton",
		Text = "WHAT'S NEW",
		Size = UDim2.fromOffset(T * 3, T - 10),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		if panel.Visible then
			WhatsNewHud.close()
		else
			WhatsNewHud.open()
		end
	end)
	Kit.dock(openButton, "WhatsNew", 19.5) -- the MENU drawer, after HOW TO PLAY
	mark()
	SettingsClient.Changed:Connect(function(id: string)
		if id == "newsSeen" then
			mark()
		end
	end)
end

return WhatsNewHud
