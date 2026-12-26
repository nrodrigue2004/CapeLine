-- CarryCard: the squadmate carry's ask card (Everything Left 879; Controllers.RideClient shows it from CarryAsked):
-- "<name> wants to carry you" with HANG ON and NO, no free text. The missions lane's phone pass (2026-11-23): on
-- touch it sits in Kit.cornerCard's box (over the radar and status card, beside the top row, above the move stick),
-- its buttons beside the words on a phone, so a thumb steering the hero never lands on it and it never covers the
-- action buttons; with a mouse or a pad it keeps its old spot under the top middle. PLACEHOLDER ART: Kit panels.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Kit = require(script.Parent.Kit)
local InputController = require(script.Parent.Parent.Controllers.InputController)

local CarryCard = {}

local C = Config.Ui.phone.card
local T = Config.Ui.touchTarget

CarryCard.card = nil :: Frame?
CarryCard.text = nil :: TextLabel?
CarryCard.yes = nil :: TextButton?
CarryCard.no = nil :: TextButton?

-- the card's words for a squadmate's display name (fixed text around the Roblox name)
function CarryCard.line(name: string?, corner: boolean?, throw: boolean?): string
	local who = name or "A squadmate"
	if throw then
		-- (2026-12-25, the team throw: Config.Brawl.team)
		return if corner
			then string.format("%s wants to throw you!", who)
			else string.format("%s wants to throw you at them. Ready?", who)
	end
	return if corner
		then string.format("%s wants to carry you", who)
		else string.format("%s wants to carry you. Hang on?", who)
end

local function arrange(card: GuiObject, corner: boolean, w: number, h: number)
	local text, yes, no = CarryCard.text, CarryCard.yes, CarryCard.no
	if not (text and yes and no) then
		return
	end
	local pad = C.pad
	if corner and h < C.stackBelow then
		-- a phone: the words on the left, HANG ON and NO side by side on the right, each the card's full height
		local bh = h - 2 * pad
		local bw = C.side
		no.Size = UDim2.fromOffset(bw, bh)
		no.Position = UDim2.new(1, -pad - bw, 0, pad)
		yes.Size = UDim2.fromOffset(bw + 10, bh)
		yes.Position = UDim2.new(1, -2 * pad - 2 * bw - 10, 0, pad)
		text.Size = UDim2.fromOffset(math.max(40, w - 4 * pad - 2 * bw - 10), bh)
		text.Position = UDim2.fromOffset(pad, pad)
	else
		-- room to stack: the words over the two buttons (a tablet's corner, or the PC spot)
		local bh = math.min(T - 6, h - 2 * pad - 24)
		text.Size = UDim2.new(1, -2 * pad - 8, 0, math.max(20, h - bh - 3 * pad))
		text.Position = UDim2.fromOffset(pad + 4, pad)
		yes.Size = UDim2.new(0.5, -pad - 5, 0, bh)
		yes.Position = UDim2.new(0, pad + 4, 1, -bh - pad)
		no.Size = UDim2.new(0.5, -pad - 5, 0, bh)
		no.Position = UDim2.new(0.5, 1, 1, -bh - pad)
	end
	card:SetAttribute("Stacked", not (corner and h < C.stackBelow))
end

-- Build the card (hidden). answer(1) for HANG ON, answer(0) for NO.
function CarryCard.init(answer: (number) -> ())
	local screen = Kit.screen("CarryCard", 9)
	local card = Kit.frame({
		Name = "CarryCard",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(360, 124),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(card, Kit.color.volt, 3)
	card.Parent = screen
	local text = Kit.label({
		Name = "Ask",
		Text = "",
		Size = UDim2.new(1, -20, 0, 48),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 18,
	})
	text.Parent = card
	local yes = Kit.button({
		Name = "HangOn",
		Text = "HANG ON",
		Size = UDim2.new(0.5, -15, 0, T - 6),
		Position = UDim2.new(0, 10, 1, -T - 4),
	}, function()
		card.Visible = false
		answer(1)
	end)
	yes.Parent = card
	local no = Kit.button({
		Name = "No",
		Text = "NO",
		Size = UDim2.new(0.5, -15, 0, T - 6),
		Position = UDim2.new(0.5, 5, 1, -T - 4),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		card.Visible = false
		answer(0)
	end)
	no.Parent = card
	CarryCard.card, CarryCard.text, CarryCard.yes, CarryCard.no = card, text, yes, no
	-- a pad: X (square) answers HANG ON from play (RideClient's Catch); VIEW goes into the card and B there says NO
	-- (console lane); the card never takes the stick from the hero as it pops
	Kit.padFocus(card, false, function()
		card.Visible = false
		answer(0)
	end)
	Kit.cornerCard(card, function(c: GuiObject)
		-- with a mouse or a pad: under the top middle, as before
		c.AnchorPoint = Vector2.new(0.5, 0)
		c.Position = UDim2.new(0.5, 0, 0, 150)
		c.Size = UDim2.fromOffset(360, 124)
	end, arrange)
end

-- Put the card up for a squadmate's ask (Popups owns when; RideClient calls this from its show)
function CarryCard.show(name: string?, throw: boolean?)
	local card, text = CarryCard.card, CarryCard.text
	if not (card and text) then
		return
	end
	text.Text = CarryCard.line(
		name,
		card:GetAttribute("Corner") == true and card:GetAttribute("Stacked") ~= true,
		throw
	)
	local yes = CarryCard.yes
	if yes then
		local k = if InputController.device == "gamepad" then InputController.padHints.Catch else nil
		local word = if throw then "THROW ME" else "HANG ON"
		yes.Text = if k then word .. " (" .. k .. ")" else word
	end
	card.Visible = true
	Kit.bounce(card)
end

return CarryCard
