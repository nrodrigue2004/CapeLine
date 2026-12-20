-- SquadHud: squads on screen (spec: Squads "Up to 4 players, shared incident rewards, squad emblem, squad
-- ping"; Squad.Invite, Squad.Accept, Squad.Leave). PLACEHOLDER look until the art pass: Kit panels.
-- * The squad list under the radar: each member's name, level and class in their slot colour, with the
--   leader's emblem on top.
-- * SQUAD opens a panel: members (KICK for the leader), LEAVE, and INVITE next to everyone else in the
--   server who is not in a squad. Empty state when you are alone in the server.
-- * An invite card with JOIN and NO for 30 s (a countdown bar).
-- * WP12 (gap G15, spec Update 2): VISIT next to every other player (squadmates and the server list) asks to
--   visit their HQ; the owner's card says ACCEPT or NO for 30 s. VISITING YOUR HQ lists your visitors with
--   KICK; while you visit, a LEAVE HQ row tops the panel and LEAVE HQ sits in the top row. Fixed text only
--   (Config.Hq.visit.text).
-- * Everything Left 357: FRIENDS IN OTHER SERVERS under the server list: your Roblox friends in other Capeline
--   servers with how full each is; JOIN (open, with room) asks on JoinHud's confirm card, then hops there.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Kit = require(script.Parent.Kit)
local Popups = require(script.Parent.Popups) -- pt-ui: one line for every popup
local SquadClient = require(script.Parent.Parent.Controllers.SquadClient)
local HqClient = require(script.Parent.Parent.Controllers.HqClient) -- WP12: visits
local LinkClient = require(script.Parent.Parent.Controllers.LinkClient) -- Everything Left 357: friends elsewhere
local InputController = require(script.Parent.Parent.Controllers.InputController)

local SquadHud = {}

local Q = Config.Squad
local VT = Config.Hq.visit.text
local T = Config.Ui.touchTarget
local me = Players.LocalPlayer

local gui: ScreenGui
local list: Frame
local panel: Frame
local body: ScrollingFrame
local card: Frame
local cardText: TextLabel
local cardBar: Frame
local cardUntil = 0
local cardLife = 30
-- WP12: the visit card (someone asks to visit your HQ) and the top row's LEAVE HQ
local visitCard: Frame
local visitText: TextLabel
local visitBar: Frame
local visitFrom = 0
local visitUntil = 0
local visitLife = 30
local leaveButton: TextButton

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

function SquadHud.slotColor(slot: number?): Color3
	return rgb(Q.colors[slot or 1] or Q.colors[1])
end

local function drawList()
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local st = SquadClient.state
	list.Visible = SquadClient.inSquad() and list.Size.Y.Offset > 0 -- gaps151: off on the bare phone screen
	if not list.Visible then
		return
	end
	local e = st.emblem
	local head = Kit.label({
		Text = (if e then e.glyph .. "  " else "") .. "SQUAD",
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 0,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = if e then rgb(e.color) else Kit.color.gold,
		TextStrokeTransparency = 0.3,
		maxText = 16,
	})
	head.Parent = list
	-- gap-icons2: the leader's drawn emblem mark (Config.Creator.emblemArt, tinted in its colour) in place of the
	-- text glyph, once uploaded
	local EA = Config.Creator.emblemArt
	local markId = if e
			and EA
			and EA.on == true
			and type(e.shape) == "string"
		then EA.shapes[e.shape] or 0
		else 0
	if e and markId ~= 0 then
		head.Text = "SQUAD"
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 24)
		pad.Parent = head
		local mark = Instance.new("ImageLabel")
		mark.Name = "Emblem"
		mark.BackgroundTransparency = 1
		mark.Image = "rbxassetid://" .. markId
		mark.ImageColor3 = rgb(e.color)
		mark.AnchorPoint = Vector2.new(0, 0.5)
		mark.Position = UDim2.new(0, -24, 0.5, 0)
		mark.Size = UDim2.fromOffset(20, 20)
		mark.Parent = head
	end
	-- squads polish (EL 483, 2026-11-23): each mate's health bar, how far off they are, and DOWNED in red so you
	-- know to fly over and revive them
	local mine = SquadClient.positions[me.UserId]
	for _, m in st.members do
		if m.userId ~= me.UserId then
			local hl = SquadClient.health[m.userId] or {}
			local at = SquadClient.positions[m.userId]
			local far = if mine and at then math.floor((at - mine).Magnitude / 3.57 + 0.5) else nil -- metres
			local slot = SquadHud.slotColor(m.slot)
			local cell = Instance.new("Frame")
			cell.Name = "Mate" .. m.slot
			cell.BackgroundTransparency = 1
			cell.Size = UDim2.new(1, 0, 0, 24)
			cell.LayoutOrder = m.slot
			cell.Parent = list
			local l = Kit.label({
				Text = string.format(
					"%s%s  Lv %d%s",
					if m.userId == st.leader then "★ " else "",
					m.name,
					m.level,
					if hl.down then "  " .. Q.text.downed elseif far then string.format("  %dm", far) else ""
				),
				Size = UDim2.new(1, 0, 0, 18),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = if hl.down then Kit.color.red else slot,
				TextStrokeTransparency = 0.3,
				Font = Kit.bodyFont,
				maxText = 13,
			})
			l.Parent = cell
			local track = Instance.new("Frame")
			track.Name = "Health"
			track.BorderSizePixel = 0
			track.BackgroundColor3 = Color3.new(0, 0, 0)
			track.BackgroundTransparency = 0.45
			track.Position = UDim2.fromOffset(0, 19)
			track.Size = UDim2.new(0.8, 0, 0, 4)
			track.Parent = cell
			local fill = Instance.new("Frame")
			fill.BorderSizePixel = 0
			fill.BackgroundColor3 = if hl.down then Kit.color.red else slot
			fill.Size = UDim2.fromScale(if hl.down then 0 else (hl.hp or 100) / 100, 1)
			fill.Parent = track
		end
	end
end

local order = 0
local function row(
	text: string,
	button: string?,
	onClick: (() -> ())?,
	color: Color3?,
	button2: string?, -- WP12: a second button (VISIT beside INVITE or KICK)
	onClick2: (() -> ())?
)
	order += 1
	-- WP12: a row with two buttons puts its name on top and the buttons side by side under it, so a long name
	-- never shrinks on a phone
	local two = button2 ~= nil and onClick2 ~= nil
	local f = Kit.frame({
		Size = UDim2.new(1, -8, 0, if two then T + 24 else T),
		LayoutOrder = order,
		BackgroundColor3 = Kit.color.ink,
		BackgroundTransparency = 0.2,
	})
	local l = Kit.label({
		Text = text,
		Size = if two then UDim2.new(1, -20, 0, 22) else UDim2.new(0.62, -10, 1, 0),
		Position = UDim2.fromOffset(10, if two then 2 else 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = color or Kit.color.paper,
		Font = Kit.bodyFont,
		maxText = 15,
	})
	l.Parent = f
	if button and onClick then
		local b = Kit.button({
			Text = button,
			pending = true,
			AnchorPoint = if two then Vector2.new(0, 1) else Vector2.new(1, 0.5),
			Size = if two then UDim2.new(0.5, -9, 0, T - 10) else UDim2.new(0.36, 0, 0, T - 10),
			Position = if two then UDim2.new(0, 6, 1, -5) else UDim2.new(1, -6, 0.5, 0),
		}, onClick)
		b.Parent = f
	end
	if two then
		local b2 = Kit.button({
			Text = button2,
			pending = true,
			AnchorPoint = Vector2.new(1, 1),
			Size = UDim2.new(0.5, -9, 0, T - 10),
			Position = UDim2.new(1, -6, 1, -5),
			BackgroundColor3 = Kit.color.paper,
		}, onClick2)
		b2.Parent = f
	end
	f.Parent = body
end

local function note(text: string)
	order += 1
	local l = Kit.label({
		Text = text,
		Size = UDim2.new(1, -8, 0, 28),
		LayoutOrder = order,
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 14,
	})
	l.Parent = body
end

local function drawPanel()
	if not panel.Visible then
		return
	end
	for _, c in body:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	order = 0
	local st = SquadClient.state
	-- WP12: your own visit first (the way back), then your visitors
	local trip = HqClient.visiting()
	if trip then
		row(string.format(VT.visitingRow, trip.name or ""), VT.leave, function()
			HqClient.leaveVisit()
		end, Kit.color.gold)
	end
	local function visit(userId: number): () -> ()
		return function()
			HqClient.visit(userId)
		end
	end
	if SquadClient.inSquad() then
		for _, m in st.members do
			local leaderMark = if m.userId == st.leader then "★ " else ""
			local text = string.format("%s%s  Lv %d %s", leaderMark, m.name, m.level, m.classId)
			if m.userId == me.UserId then
				row(text, nil, nil, SquadHud.slotColor(m.slot))
			elseif SquadClient.isLeader() then
				row(text, "KICK", function()
					SquadClient.kick(m.userId)
				end, SquadHud.slotColor(m.slot), VT.visit, visit(m.userId))
			else
				row(text, VT.visit, visit(m.userId), SquadHud.slotColor(m.slot))
			end
		end
		row("Leave this squad", "LEAVE", function()
			SquadClient.leave()
		end)
		note(
			"Squadmates share incident rewards, can't hurt each other, see your pings anywhere and join your missions."
		)
	else
		note("You are not in a squad. Invite up to 3 players.")
		-- EL 483: LOOKING FOR A SQUAD puts a tag by your name on everyone's list (and you first in it)
		local on = SquadClient.looking()
		row(
			if on then Q.text.lookingOn else Q.text.lookingOff,
			if on then Q.text.stop else Q.text.look,
			function()
				SquadClient.setLooking(not on)
			end,
			if on then Kit.color.gold else nil
		)
	end
	if #HqClient.visitors > 0 then
		order += 1
		local vh = Kit.label({
			Text = VT.heading,
			Size = UDim2.new(1, -8, 0, 26),
			LayoutOrder = order,
			TextColor3 = Kit.color.gold,
			maxText = 20,
		})
		vh.Parent = body
		for _, v in HqClient.visitors do
			row(v.name, "KICK", function()
				HqClient.kickVisitor(v.userId)
			end)
		end
	end
	order += 1
	local h = Kit.label({
		Text = "IN THIS SERVER",
		Size = UDim2.new(1, -8, 0, 26),
		LayoutOrder = order,
		TextColor3 = Kit.color.gold,
		maxText = 20,
	})
	h.Parent = body
	local any = false
	local full = #(st.members or {}) >= Q.max
	-- EL 483: players looking for a squad come first, tagged
	local others = Players:GetPlayers()
	table.sort(others, function(a, b)
		local la, lb = a:GetAttribute("LookingForSquad") == true, b:GetAttribute("LookingForSquad") == true
		if la ~= lb then
			return la
		end
		return a.UserId < b.UserId
	end)
	for _, p in others do
		-- WP12: everyone not in your squad is listed (VISIT works across squads); INVITE needs them free
		if p ~= me and not SquadClient.isMate(p) then
			any = true
			local name = p:GetAttribute("HeroName")
			local text = (if p:GetAttribute("LookingForSquad") == true then Q.text.tag .. "  " else "")
				.. (if typeof(name) == "string" and name ~= "" then name .. "  @" else "@")
				.. p.DisplayName
			if full or p:GetAttribute("Squad") ~= nil then
				row(text, VT.visit, visit(p.UserId))
			else
				row(text, "INVITE", function()
					SquadClient.invite(p.UserId)
				end, nil, VT.visit, visit(p.UserId))
			end
		end
	end
	if not any then
		note("Nobody else is free to invite right now.")
	end
	note(VT.hint)
	-- Everything Left 357: friends in other Capeline servers, JOIN when their server is open with room (the confirm
	-- card asks first); a private, reserved or full server is listed without it
	local LT = Config.Servers.text
	order += 1
	local fh = Kit.label({
		Text = LT.heading,
		Size = UDim2.new(1, -8, 0, 26),
		LayoutOrder = order,
		TextColor3 = Kit.color.gold,
		maxText = 20,
	})
	fh.Parent = body
	if not LinkClient.loaded then
		note("Looking for your friends...")
	elseif not LinkClient.on then
		note(LT.off)
	elseif #LinkClient.friends == 0 then
		note(LT.none)
	else
		for _, f in LinkClient.friends do
			local text = string.format(LT.row, f.name or "?")
				.. "  "
				.. string.format(LT.count, f.count or 0, f.max or 0)
			if f.state == "open" then
				row(text, LT.join, function()
					LinkClient.askFriend(f)
				end)
			else
				row(
					string.format(LT.row, f.name or "?")
						.. "  "
						.. (if f.state == "full" then LT.fullRow else LT.privateRow),
					nil,
					nil,
					Kit.color.muted
				)
			end
		end
	end
end

function SquadHud.open()
	Kit.opening("SquadHud", panel, SquadHud.close) -- the pad's B closes it (console lane)
	panel.Visible = true
	LinkClient.refresh() -- Everything Left 357: the friends in other servers, fresh
	drawPanel()
end

function SquadHud.close()
	panel.Visible = false
end

function SquadHud.toggle()
	if panel.Visible then
		SquadHud.close()
	else
		SquadHud.open()
	end
end

local function showInvite(inv: { [string]: any })
	cardText.Text = string.format(
		"%s asks you to join their squad (%d/%d)",
		inv.name or "Someone",
		(inv.size or 1) + 1,
		Q.max
	)
	cardLife = inv.life or Q.inviteLife
	cardUntil = os.clock() + cardLife
	card.Visible = true
end

-- WP12: someone asks to visit your HQ
local function showVisit(ask: { [string]: any })
	visitFrom = tonumber(ask.from) or 0
	visitText.Text = string.format(VT.asked, ask.name or "Someone")
	visitLife = ask.life or Config.Hq.visit.askLife
	visitUntil = os.clock() + visitLife
	visitCard.Visible = true
	Kit.bounce(visitCard)
end

local function answerVisit(yes: boolean)
	visitCard.Visible = false
	if visitFrom > 0 then
		HqClient.answerVisit(visitFrom, yes)
	end
	visitFrom = 0
end

function SquadHud.init()
	-- the pad's VIEW + LT opens and shuts the squad panel (console lane; Config.Input.pad.quick)
	InputController.Pressed:Connect(function(action: string)
		if action == "Squad" and panel then
			SquadHud.toggle()
		end
	end)
	gui = Kit.screen("Squad", 9)
	list = Instance.new("Frame")
	list.Name = "SquadList"
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(Config.Ui.safe, Config.Ui.safe + 345)
	list.Size = UDim2.fromOffset(200, 100)
	list.Visible = false
	local ll = Instance.new("UIListLayout")
	ll.SortOrder = Enum.SortOrder.LayoutOrder
	ll.Parent = list
	list.Parent = gui
	-- phone pass: the list's place comes from the HUD plan (under the radar; clear of a left-handed cluster)
	local function place()
		local b = Kit.hudBoxes().squad
		list.Position = UDim2.fromOffset(b.x, b.y)
		list.Size = UDim2.fromOffset(b.w, b.h)
		if b.h <= 0 then
			list.Visible = false
		end
	end
	place()
	Kit.LayoutChanged:Connect(place)

	panel = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0.8, 0, 0.8, 0),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(panel, Kit.color.gold, 3)
	local lim = Instance.new("UISizeConstraint")
	lim.MaxSize = Vector2.new(520, 640)
	Kit.tvLimit(lim) -- a TV: bigger (console lane)
	lim.Parent = panel
	panel.Parent = gui
	local title = Kit.label({
		Text = "SQUAD",
		Size = UDim2.new(1, -150, 0, 38),
		Position = UDim2.fromOffset(12, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.gold,
		maxText = 32,
	})
	title.Parent = panel
	local close = Kit.button({
		Text = "CLOSE",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(120, T - 8),
		Position = UDim2.new(1, -10, 0, 8),
		BackgroundColor3 = Kit.color.paper,
	}, SquadHud.close)
	close.Parent = panel
	body = Instance.new("ScrollingFrame")
	body.BackgroundTransparency = 1
	body.Position = UDim2.fromOffset(10, 56)
	body.Size = UDim2.new(1, -20, 1, -64)
	body.AutomaticCanvasSize = Enum.AutomaticSize.Y
	body.CanvasSize = UDim2.new()
	body.ScrollBarThickness = 6
	body.Parent = panel
	local bl = Instance.new("UIListLayout")
	bl.Padding = UDim.new(0, 6)
	bl.SortOrder = Enum.SortOrder.LayoutOrder
	bl.Parent = body

	-- the invite card
	card = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(380, 130),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(card, Kit.color.gold, 3)
	card.Parent = gui
	cardText = Kit.label({
		Text = "",
		Size = UDim2.new(1, -20, 0, 50),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 17,
	})
	cardText.Parent = card
	local join = Kit.button({
		Text = "JOIN",
		Size = UDim2.new(0.5, -15, 0, T - 6),
		Position = UDim2.new(0, 10, 1, -T - 4),
	}, function()
		card.Visible = false
		SquadClient.answer(true)
	end)
	join.Parent = card
	local no = Kit.button({
		Text = "NO",
		Size = UDim2.new(0.5, -15, 0, T - 6),
		Position = UDim2.new(0.5, 5, 1, -T - 4),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		card.Visible = false
		SquadClient.answer(false)
	end)
	no.Parent = card
	cardBar = Kit.frame({
		Size = UDim2.new(1, -20, 0, 4),
		Position = UDim2.fromOffset(10, 60),
		BackgroundColor3 = Kit.color.gold,
		round = false,
	})
	cardBar.Parent = card

	-- WP12: the visit card, in the squad card's spot (drawn over it when both are up: answer it and the other
	-- shows again)
	visitCard = Kit.frame({
		Name = "VisitCard",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.fromOffset(380, 130),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(visitCard, Kit.color.gold, 3)
	visitCard.Parent = gui
	visitText = Kit.label({
		Text = "",
		Size = UDim2.new(1, -20, 0, 50),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 17,
	})
	visitText.Parent = visitCard
	local accept = Kit.button({
		Text = VT.card,
		Size = UDim2.new(0.5, -15, 0, T - 6),
		Position = UDim2.new(0, 10, 1, -T - 4),
	}, function()
		answerVisit(true)
	end)
	accept.Parent = visitCard
	local decline = Kit.button({
		Text = VT.no,
		Size = UDim2.new(0.5, -15, 0, T - 6),
		Position = UDim2.new(0.5, 5, 1, -T - 4),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		answerVisit(false)
	end)
	decline.Parent = visitCard
	visitBar = Kit.frame({
		Size = UDim2.new(1, -20, 0, 4),
		Position = UDim2.fromOffset(10, 60),
		BackgroundColor3 = Kit.color.gold,
		round = false,
	})
	visitBar.Parent = visitCard
	-- WP12: LEAVE HQ in the top row while you visit a friend's HQ (the most important button then)
	leaveButton = Kit.button({
		Name = "VisitLeave",
		Text = VT.leave,
		BackgroundColor3 = Kit.color.gold,
		Visible = false,
		maxText = 20,
	}, function()
		HqClient.leaveVisit()
	end)
	leaveButton.Parent = gui
	Kit.dock(leaveButton, "VisitLeave", 0)

	SquadClient.Changed:Connect(function()
		drawList()
		drawPanel()
	end)
	SquadClient.Moved:Connect(drawList) -- EL 483: health, Downed and distance every update
	me:GetAttributeChangedSignal("LookingForSquad"):Connect(drawPanel)
	local function watchLooking(p: Player)
		p:GetAttributeChangedSignal("LookingForSquad"):Connect(drawPanel)
	end
	for _, p in Players:GetPlayers() do
		if p ~= me then
			watchLooking(p)
		end
	end
	Players.PlayerAdded:Connect(watchLooking)
	-- pt-ui: both asks wait their turn in Ui.Popups (behind a card already up; they may come in a fight, as they
	-- run out); the countdown still runs from when the ask came
	SquadClient.Invited:Connect(function(inv)
		local at = os.clock()
		Popups.panel("squadInvite", function() -- fix-hud: its X, a tap and Backspace (Ui.Dismiss)
			return card
		end)
		Popups.show("squadInvite", function()
			local d = table.clone(inv)
			d.life = math.max(1, (inv.life or Q.inviteLife) - (os.clock() - at))
			showInvite(d)
		end, function()
			return card.Visible
		end, function()
			card.Visible = false
		end)
	end)
	HqClient.VisitAsked:Connect(function(ask)
		local at = os.clock()
		Popups.panel("visitAsk", function() -- fix-hud: its X, a tap and Backspace (Ui.Dismiss)
			return visitCard
		end)
		Popups.show("visitAsk", function()
			local d = table.clone(ask)
			d.life = math.max(1, (ask.life or Config.Hq.visit.askLife) - (os.clock() - at))
			showVisit(d)
		end, function()
			return visitCard.Visible
		end, function()
			answerVisit(false)
		end)
	end)
	LinkClient.Changed:Connect(drawPanel)
	HqClient.VisitorsChanged:Connect(function()
		leaveButton.Visible = HqClient.visiting() ~= nil
		drawPanel()
	end)
	Players.PlayerAdded:Connect(drawPanel)
	Players.PlayerRemoving:Connect(function()
		task.defer(drawPanel)
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("SquadHud", function()
		if card.Visible then
			local left = cardUntil - os.clock()
			if left <= 0 then
				card.Visible = false
			else
				cardBar.Size = UDim2.new((1 * left / cardLife), -20, 0, 4)
			end
		end
		if visitCard.Visible then
			local left = visitUntil - os.clock()
			if left <= 0 then
				visitCard.Visible = false
				visitFrom = 0
			else
				visitBar.Size = UDim2.new(left / visitLife, -20, 0, 4)
			end
		end
	end))
	drawList()
end

return SquadHud
