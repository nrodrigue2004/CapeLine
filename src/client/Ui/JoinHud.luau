-- JoinHud: joining another server on screen (Everything Left 356, 357; LinkClient, Config.Servers.text).
-- * The confirm card: a JOIN tap on a friend's row (the squad panel) asks first, "Join <name> in their server? You
--   will leave this one." (a mission is named when you are in one), JOIN / NO for Config.Servers.join.confirmLife s.
-- * The world boss alert: a boss landed in another open server with room; JOIN THE FIGHT / X. It never shows over a
--   fight, a mission, the prologue or a scene, and at most once per Config.Servers.alert.gap on this device; the
--   ticket works for the server's ticketLife.
-- * The cover: from "going" the comic loading card (ReplicatedFirst's LoadingCard) covers the screen with what is
--   happening (JOINING YOUR FRIEND, TRYING AGAIN 2/3); a stop takes it down with the reason as a toast (Roblox
--   then shows its own copy of the card between the servers, set by the LoadingScreen).
-- Phone first: both cards are 380 wide at most, scale down to the screen, and their buttons are Config.Ui.touchTarget.

local ReplicatedFirst = game:GetService("ReplicatedFirst")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))

local Kit = require(script.Parent.Kit)
local Popups = require(script.Parent.Popups)
local Toasts = require(script.Parent.Toasts)
local LinkClient = require(script.Parent.Parent.Controllers.LinkClient)
local StoryClient = require(script.Parent.Parent.Controllers.StoryClient)

local JoinHud = {}

local S = Config.Servers
local ST = S.text
local T = Config.Ui.touchTarget

local gui: ScreenGui
local card: Frame
local cardText: TextLabel
local cardBar: Frame
local cardYes: TextButton
local cardNo: TextButton
local cardUntil, cardLife = 0, 20
local pick: { kind: number, id: number }? = nil
local coverGui: ScreenGui? = nil
local coverStatus: TextLabel? = nil
local lastAlert = -math.huge
local coverAt = 0
local COVER_MAX = 45 -- s: a hop that never leaves (no answer from Roblox) gives the screen back

local function bossName(num: number): string
	for _, b in Config.Boss.bosses do
		if b.num == num then
			return b.name
		end
	end
	return "A world boss"
end

local function hideCard()
	card.Visible = false
	pick = nil
end

local function showCard(text: string, yes: string, kind: number, id: number, life: number)
	cardText.Text = text
	cardYes.Text = yes
	pick = { kind = kind, id = id }
	cardLife = life
	cardUntil = os.clock() + life
	card.Visible = true
	Kit.bounce(card)
end

local function queue(name: string, text: string, yes: string, kind: number, id: number, life: number)
	local at = os.clock()
	Popups.panel(name, function()
		return card
	end)
	local function show()
		showCard(text, yes, kind, id, math.max(1, life - (os.clock() - at)))
	end
	local function isOpen(): boolean
		return card.Visible
	end
	-- each card by name in the popup line (Config.Ui.popups.cards)
	if name == "bossFar" then
		Popups.show("bossFar", show, isOpen, hideCard)
	else
		Popups.show("joinConfirm", show, isOpen, hideCard)
	end
end

-- The comic loading card over everything while a hop is on its way
local function cover(status: string)
	if not coverGui then
		local ok, LoadingCard = pcall(function()
			return require(ReplicatedFirst:WaitForChild("LoadingCard", 2) :: ModuleScript) :: any
		end)
		local g = Kit.screen("JoinCover", 120)
		g.IgnoreGuiInset = true
		g.ScreenInsets = Enum.ScreenInsets.None -- the whole screen, like the loading card
		if ok and LoadingCard then
			local c = LoadingCard.build(g)
			c.setTip(math.random(1, #LoadingCard.TIPS))
			coverStatus = c.status
			c.root.GroupTransparency = 1
			TweenService:Create(c.root, TweenInfo.new(0.3), { GroupTransparency = 0 }):Play()
		else
			-- no card module: a plain night page with the status line
			local f = Kit.frame({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Kit.color.night })
			f.Parent = g
			local l = Kit.label({
				Size = UDim2.new(1, -32, 0, 60),
				Position = UDim2.new(0, 16, 0.5, -30),
				TextColor3 = Kit.color.gold,
				maxText = 40,
			})
			l.Parent = f
			coverStatus = l
		end
		coverGui = g
	end
	if coverStatus then
		coverStatus.Text = status
	end
	coverAt = os.clock()
end

local function uncover()
	if coverGui then
		coverGui:Destroy()
	end
	coverGui, coverStatus = nil, nil
end

local function onTeleport(d: { [string]: any })
	if d.state == "going" then
		hideCard()
		cover(if d.kind == "boss" then ST.goingBoss else ST.going)
	elseif d.state == "retry" then
		cover(string.format(ST.retry, tonumber(d.n) or 1, tonumber(d.of) or 1))
	elseif d.state == "failed" then
		uncover()
		local why = type(d.why) == "string" and ST.why[d.why] or ST.why.failed
		Toasts.show({ id = "linkFailed", text = why })
	elseif d.state == "arrived" and type(d.name) == "string" then
		Toasts.show({ id = "linkArrived", name = d.name })
	elseif d.state == "friendArrived" and type(d.name) == "string" then
		Toasts.show({ id = "linkFriendArrived", name = d.name })
	end
end

-- May the boss alert show now? (never over a fight's story, a scene or the prologue; the gap on this device)
local function alertOk(): boolean
	if os.clock() - lastAlert < S.alert.gap then
		return false
	end
	if StoryClient.inOpening() or StoryClient.inMission() then
		return false
	end
	return true
end

function JoinHud.init()
	gui = Kit.screen("Join", 11)
	card = Kit.frame({
		Name = "JoinCard",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 150),
		Size = UDim2.new(0.92, 0, 0, 140),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	local lim = Instance.new("UISizeConstraint")
	lim.MaxSize = Vector2.new(380, 140)
	lim.Parent = card
	Kit.stroke(card, Kit.color.gold, 3)
	card.Parent = gui
	cardText = Kit.label({
		Text = "",
		Size = UDim2.new(1, -20, 0, 56),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 17,
	})
	cardText.Parent = card
	cardYes = Kit.button({
		Text = ST.yes,
		Size = UDim2.new(0.5, -15, 0, T - 6),
		Position = UDim2.new(0, 10, 1, -T - 4),
	}, function()
		local p = pick
		hideCard()
		if p then
			LinkClient.join(p.kind, p.id)
		end
	end)
	cardYes.Parent = card
	cardNo = Kit.button({
		Text = ST.no,
		Size = UDim2.new(0.5, -15, 0, T - 6),
		Position = UDim2.new(0.5, 5, 1, -T - 4),
		BackgroundColor3 = Kit.color.paper,
	}, hideCard)
	cardNo.Parent = card
	cardBar = Kit.frame({
		Size = UDim2.new(1, -20, 0, 4),
		Position = UDim2.fromOffset(10, 64),
		BackgroundColor3 = Kit.color.gold,
		round = false,
	})
	cardBar.Parent = card
	-- (Lane C, 2026-11-27) on touch the card takes the corner card's spot as the carry ask does (top middle at y 150
	-- it covered a phone's tracker); a phone's short corner puts the words left and YES and NO side by side right
	local PC = Config.Ui.phone.card
	Kit.cornerCard(card, function(c: GuiObject)
		c.AnchorPoint = Vector2.new(0.5, 0)
		c.Position = UDim2.new(0.5, 0, 0, 150)
		c.Size = UDim2.new(0.92, 0, 0, 140)
	end, function(_c: GuiObject, corner: boolean, w: number, h: number)
		lim.MaxSize = if corner then Vector2.new(math.huge, math.huge) else Vector2.new(380, 140)
		local pad = PC.pad
		if corner and h < PC.stackBelow then
			local bh = h - 2 * pad - 6
			local bw = PC.side
			cardNo.Size = UDim2.fromOffset(bw, bh)
			cardNo.Position = UDim2.new(1, -pad - bw, 0, pad)
			cardYes.Size = UDim2.fromOffset(bw + 10, bh)
			cardYes.Position = UDim2.new(1, -2 * pad - 2 * bw - 10, 0, pad)
			cardText.Size = UDim2.fromOffset(math.max(40, w - 4 * pad - 2 * bw - 10), bh)
			cardText.Position = UDim2.fromOffset(pad, pad)
			cardBar.Position = UDim2.new(0, pad, 1, -pad - 4)
		else
			local bh = math.min(T - 6, h - 2 * pad - 30)
			cardText.Size = UDim2.new(1, -20, 0, math.max(20, h - bh - 3 * pad - 8))
			cardText.Position = UDim2.fromOffset(10, 6)
			cardYes.Size = UDim2.new(0.5, -15, 0, bh)
			cardYes.Position = UDim2.new(0, 10, 1, -bh - 4)
			cardNo.Size = UDim2.new(0.5, -15, 0, bh)
			cardNo.Position = UDim2.new(0.5, 5, 1, -bh - 4)
			cardBar.Position = UDim2.new(0, 10, 1, -bh - 12)
		end
	end)

	LinkClient.Ask:Connect(function(a)
		local tpl = if StoryClient.inMission() then ST.confirmMission else ST.confirm
		queue("joinConfirm", string.format(tpl, a.name or "?"), ST.yes, a.kind, a.id, S.join.confirmLife)
	end)
	LinkClient.Alert:Connect(function(a)
		if not alertOk() then
			return
		end
		lastAlert = os.clock()
		queue(
			"bossFar",
			string.format(ST.alert, bossName(a.boss)),
			ST.alertJoin,
			2,
			a.ticket,
			a.life or S.alert.life
		)
	end)
	LinkClient.Teleport:Connect(onTeleport)
	RunService.Heartbeat:Connect(FrameProf.wrap("JoinHud", function()
		if coverGui and os.clock() - coverAt > COVER_MAX then
			uncover()
			Toasts.show({ id = "linkFailed", text = ST.why.failed })
		end
		if card.Visible then
			local left = cardUntil - os.clock()
			if left <= 0 then
				hideCard()
			else
				cardBar.Size = UDim2.new(left / cardLife, -20, 0, 4)
			end
		end
	end))
end

return JoinHud
