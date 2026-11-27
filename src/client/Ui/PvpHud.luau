-- PvpHud: PvP and death on screen (spec: The PvP flag; the Crater; Defeat and death; juice rows Downed and
-- PvP flag on). Buttons carry verbs only.
-- * PVP button (level 10+): OFF or ON in the side colour; while it may not turn off it shows the seconds
--   left; a protection badge shows the 5 s spawn shield.
-- * The Crater: a red border warning with a 5 s count and a LEAVE button, then "PVP ZONE" while
--   inside (with the +50% Renown note).
-- * Downed: a grey edge with a heartbeat pulse, the seconds left, GIVE UP, a HELP ping button and who is
--   reviving you. Defeated: the respawn picker (nearest, or any visited safehouse) and the count.
-- * REVIVE: a big button when a Downed player is next to you; hold your spot until the ring fills.
-- * The PvP card: "You beat X" with the Credits and Fame (or why it paid less), or "X beat you" and the
--   Credits lost. Gear is never lost, and the card says so.
-- * WP4 REMATCH (spec: Social > Rivalry): after a PvP defeat a REMATCH button pings that winner once (45 s);
--   the winner gets a fixed "X WANTS A REMATCH" card with ACCEPT and NO for 15 s. Fixed text only.
-- PLACEHOLDER look until the UI pass (M10).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local PvpRules = require(Shared:WaitForChild("PvpRules"))
local TouchLayout = require(Shared:WaitForChild("TouchLayout"))

local Kit = require(script.Parent.Kit)
local Popups = require(script.Parent.Popups) -- pt-ui: one line for every popup
local State = require(script.Parent.Parent.State)
local PvpClient = require(script.Parent.Parent.Controllers.PvpClient)
local Juice = require(script.Parent.Parent.Fx.Juice)
local LoadoutScreen = require(script.Parent.LoadoutScreen)
local StoryClient = require(script.Parent.Parent.Controllers.StoryClient)
local PhaseClient = require(script.Parent.Parent.Controllers.PhaseClient) -- "Hide you fully" (nate, 2026-11-20)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local CombatClient = require(script.Parent.Parent.Controllers.CombatClient)
local ThrowClient = require(script.Parent.Parent.Controllers.ThrowClient)
local UserInputService = game:GetService("UserInputService")

local PvpHud = {}

local U = Config.Ui
local D = Config.Pvp.downed
local player = Players.LocalPlayer

local gui: ScreenGui
local flagButton: TextButton
local flagNote: TextLabel
local protectBadge: TextLabel
local craterBar: Frame
local craterText: TextLabel
local craterLeave: TextButton
local downGui: ScreenGui
local downLayer: Frame
local downText: TextLabel
local downSub: TextLabel
local giveUpButton: TextButton
local helpButton: TextButton
local pickRow: Frame
local reviveButton: TextButton
local reviveFill: Frame
local resultCard: Frame
local resultTitle: TextLabel
local resultText: TextLabel
local rematchButton: TextButton
local downStack: Frame -- the Downed and Defeated words and buttons (REMATCH joins it while Defeated)
local askCard: Frame
local askText: TextLabel
local askBar: Frame
local ask: { from: number, untilT: number, life: number }? = nil

local reviving: { userId: number, startT: number, doneT: number, seen: boolean? }? = nil
local pickCount = 0 -- (Lane B, after pass 38) safehouses the last Downed or Defeated packet offered
local nearDowned: Player? = nil
local loadoutButton: TextButton
local loadoutAfter = false -- CHOOSE LOADOUT tapped: the POWERS screen opens when you are back

local CUT_TEXT = {
	["repeat"] = "You beat them twice already: no pay for 30 minutes",
	gap = "They are 10+ levels below you: no pay",
	trade = "Trading wins pays nothing",
	side = "Same side: half pay",
	boss = "During a boss fight: half pay",
	cap = "Hourly PvP pay limit reached: no pay until it resets", -- Config.Pvp.farm.perHour (2026-11-26)
}

local function sideColor(): Color3
	return PvpClient.ringColor(State.hero.side)
end

local function build()
	gui = Kit.screen("PvpHud", 6)
	local s = U.touchTarget
	-- the PVP switch, under the wallet (top right)
	flagButton = Kit.button({
		Name = "Pvp",
		Text = "PVP OFF",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(s * 2, s - 8),
		Position = UDim2.new(1, -U.safe - 70, 0, U.safe + s + 28),
		BackgroundColor3 = Kit.color.paper,
		Visible = false,
		maxText = 20,
	}, function()
		if PvpClient.askIn() <= 0 then
			PvpClient.setFlag(not PvpClient.flag.on)
		end
	end)
	Kit.stroke(flagButton, Kit.color.ink, 2)
	flagButton.Parent = gui
	flagNote = Kit.label({
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(240, 16),
		Position = UDim2.new(1, -U.safe - 70, 0, U.safe + s * 2 + 24),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.3,
		Font = Kit.bodyFont,
		maxText = 12,
	})
	flagNote.Parent = gui
	-- phone pass: the switch joins the top row; its note sits under the row's middle
	Kit.dock(flagButton, "Pvp", 6)
	flagNote.AnchorPoint = Vector2.new(0.5, 0)
	flagNote.Position = UDim2.new(0.5, 0, 0, U.safe + s + 2)
	flagNote.TextXAlignment = Enum.TextXAlignment.Center
	protectBadge = Kit.label({
		Text = "SHIELDED",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(200, 26),
		Position = UDim2.new(0.5, 0, 0, U.safe + 64),
		TextColor3 = Color3.fromRGB(150, 220, 255),
		TextStrokeTransparency = 0.2,
		Visible = false,
		maxText = 22,
	})
	protectBadge.Parent = gui

	-- the Crater warning: a red bar across the top with the count and LEAVE
	craterBar = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(420, 64),
		Position = UDim2.new(0.5, 0, 0, U.safe + 96),
		BackgroundColor3 = Color3.fromRGB(200, 40, 40),
		Visible = false,
	})
	Kit.stroke(craterBar, Kit.color.ink, 3)
	craterBar.Parent = gui
	craterText = Kit.label({
		Text = "",
		Size = UDim2.new(1, -150, 1, 0),
		Position = UDim2.fromOffset(12, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.paper,
		maxText = 24,
	})
	craterText.Parent = craterBar
	craterLeave = Kit.button({
		Text = "LEAVE",
		AnchorPoint = Vector2.new(1, 0.5),
		Size = UDim2.fromOffset(120, s - 8),
		Position = UDim2.new(1, -8, 0.5, 0),
	}, function()
		PvpClient.leaveCrater()
	end)
	craterLeave.Parent = craterBar
	-- (polish pass 12) a pad: while the warning shows a tap of VIEW goes to LEAVE (only a tap or a click reached it)
	craterBar:GetPropertyChangedSignal("Visible"):Connect(function()
		if craterBar.Visible then
			Kit.padFocus(craterBar, false, function()
				game:GetService("GuiService").SelectedObject = nil -- B: back to the game
			end)
		end
	end)
	-- (polish pass 12) on touch the warning takes the corner card's box (Kit.cornerCard): 420 px across the top centre it
	-- lay over BLOCK and AWAKEN on a phone, and LEAVE took taps meant for BLOCK
	Kit.cornerCard(craterBar, function(card)
		card.AnchorPoint = Vector2.new(0.5, 0)
		card.Position = UDim2.new(0.5, 0, 0, U.safe + 96)
		card.Size = UDim2.fromOffset(420, 64)
	end, function(card, corner, w, h)
		local bh = if corner then math.min(h, 64) else 64
		if corner then
			card.Size = UDim2.fromOffset(w, bh)
		end
		local lw = if corner then math.clamp(math.floor(w * 0.36), U.phone.minTap, 120) else 120
		craterLeave.Size =
			UDim2.fromOffset(lw, math.max(U.phone.minPrimary, math.min(U.touchTarget - 8, bh - 12)))
		craterText.Size = UDim2.new(1, -(lw + 30), 1, 0)
	end)

	-- Downed and Defeated: their own screen over every panel (the shop at 18, the creator at 20, settings
	-- at 22 drew over it), and going Downed closes the open panels (Kit.closePanels)
	downGui = Kit.screen("Downed", 25)
	downLayer = Kit.frame({
		Name = "Downed",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		round = false,
		Visible = false,
	})
	downLayer.Parent = downGui
	local edge = Instance.new("UIStroke")
	edge.Thickness = 40
	edge.Color = Color3.fromRGB(120, 120, 130)
	edge.Transparency = 0.35
	edge.Name = "Edge"
	local edgeFrame = Kit.frame({
		Size = UDim2.new(1, -40, 1, -40),
		Position = UDim2.fromOffset(20, 20),
		BackgroundTransparency = 1,
		round = false,
	})
	edge.Parent = edgeFrame
	edgeFrame.Parent = downLayer
	-- the words and buttons in one stack: 22% down the screen, or up from the bottom on a short phone
	-- (CHOOSE LOADOUT, its last row, was off a 375 px phone's screen)
	local stackH = 116 + 2 * s + (s - 8)
	local stack = Instance.new("Frame")
	stack.Name = "Stack"
	stack.BackgroundTransparency = 1
	stack.Size = UDim2.fromOffset(600, stackH)
	stack.Parent = downLayer
	downStack = stack
	local function placeStack()
		local a = Kit.area()
		local margin = Config.Ui.phone.panelMargin
		if a.Y * 0.22 + stackH > a.Y - margin then
			stack.AnchorPoint = Vector2.new(0.5, 1)
			stack.Position = UDim2.new(0.5, 0, 1, -margin)
		else
			stack.AnchorPoint = Vector2.new(0.5, 0)
			stack.Position = UDim2.fromScale(0.5, 0.22)
		end
	end
	placeStack()
	Kit.LayoutChanged:Connect(placeStack)
	downText = Kit.label({
		Text = "DOWNED",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(420, 52),
		Position = UDim2.new(0.5, 0, 0, 0),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.1,
		maxText = 48,
	})
	downText.Parent = stack
	downSub = Kit.label({
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(460, 26),
		Position = UDim2.new(0.5, 0, 0, 56),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.2,
		Font = Kit.bodyFont,
		maxText = 18,
	})
	downSub.Parent = stack
	-- (Lane C, 2026-11-27) on touch GIVE UP is a short hold (Config.Ui.phone.giveUpHold, a fill shows it): it lies
	-- over FLY, SUPER and DOWN on every phone, so a thumb pressing SUPER out of habit in the first moments of being
	-- Downed (a 4 s solo window since pass 38) gave up at once. Mouse, keys and pad: a tap, as before.
	local function holdToGiveUp(): boolean
		return Kit.hudOptions().touch ~= false
	end
	giveUpButton = Kit.button({
		Text = "GIVE UP",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(s * 3, s),
		Position = UDim2.new(0.5, -s * 1.6, 0, 96),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		if not holdToGiveUp() then
			PvpClient.giveUp()
		end
	end)
	giveUpButton.ClipsDescendants = true
	giveUpButton.Parent = stack
	local holdFill = Instance.new("Frame")
	holdFill.Name = "HoldFill"
	holdFill.BorderSizePixel = 0
	holdFill.BackgroundColor3 = Color3.fromRGB(255, 150, 120)
	holdFill.BackgroundTransparency = 0.35
	holdFill.Size = UDim2.fromScale(0, 1)
	holdFill.ZIndex = giveUpButton.ZIndex
	holdFill.Parent = giveUpButton
	local holding: InputObject? = nil
	local holdConn: RBXScriptConnection? = nil
	local function stopHold()
		holding = nil
		holdFill.Size = UDim2.fromScale(0, 1)
		if holdConn then
			holdConn:Disconnect()
			holdConn = nil
		end
	end
	giveUpButton.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or not holdToGiveUp() or holding then
			return
		end
		holding = input
		local start = os.clock()
		holdConn = RunService.Heartbeat:Connect(function()
			local t = (os.clock() - start) / U.phone.giveUpHold
			if not giveUpButton.Visible or not downLayer.Visible then
				stopHold()
			elseif t >= 1 then
				stopHold()
				PvpClient.giveUp()
			else
				holdFill.Size = UDim2.fromScale(t, 1)
			end
		end)
	end)
	giveUpButton.InputEnded:Connect(function(input)
		if input == holding then
			stopHold()
		end
	end)
	giveUpButton.MouseLeave:Connect(stopHold)
	helpButton = Kit.button({
		Text = "HELP",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(s * 3, s),
		Position = UDim2.new(0.5, s * 1.6, 0, 96),
	}, function()
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			PvpClient.ping(1, root.Position)
		end
	end)
	helpButton.Parent = stack
	-- (polish pass 12) on touch GIVE UP sits on the side away from the move stick (HELP takes the stick's side): on a
	-- phone it lay in the stick's zone, so a thumb going down to crawl could give up the revive
	local function placeDownButtons()
		local o = Kit.hudOptions()
		local side = if o.touch ~= false then (if o.leftHanded then -1 else 1) else -1
		giveUpButton.Position = UDim2.new(0.5, side * s * 1.6, 0, 96)
		giveUpButton.Text = if holdToGiveUp() then "HOLD: GIVE UP" else "GIVE UP"
		helpButton.Position = UDim2.new(0.5, -side * s * 1.6, 0, 96)
	end
	placeDownButtons()
	Kit.LayoutChanged:Connect(placeDownButtons)
	pickRow = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(600, s),
		Position = UDim2.new(0.5, 0, 0, 104 + s),
		BackgroundTransparency = 1,
		round = false,
		Visible = false,
	})
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = pickRow
	-- spec: Wait table "Defeated | Respawn 5 s at a safehouse with a Choose Loadout button on screen"
	loadoutButton = Kit.button({
		Text = "CHOOSE LOADOUT",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(240, s - 8),
		Position = UDim2.new(0.5, 0, 0, 116 + 2 * s),
		Visible = false,
		maxText = 20,
	}, function()
		loadoutAfter = true
		loadoutButton.Text = "OPENS WHEN YOU ARE BACK"
	end)
	loadoutButton.Parent = stack
	player.CharacterAdded:Connect(function()
		loadoutButton.Text = "CHOOSE LOADOUT"
		if loadoutAfter then
			loadoutAfter = false
			task.delay(0.6, LoadoutScreen.open)
		end
	end)
	pickRow.Parent = stack

	-- REVIVE next to a Downed player
	reviveButton = Kit.button({
		Text = "REVIVE",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(s * 3, s + 8),
		Position = UDim2.new(0.5, 0, 1, -U.safe - 180),
		Visible = false,
	}, PvpHud.revive)
	reviveButton.Parent = gui
	reviveFill = Kit.frame({
		AnchorPoint = Vector2.new(0, 1),
		Size = UDim2.new(0, 0, 0, 6),
		Position = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = Color3.fromRGB(255, 240, 150),
		round = false,
	})
	reviveFill.Parent = reviveButton
	-- (polish pass 12) on touch REVIVE takes the corner card's box (over the display-only radar and status card, above
	-- the move stick: Kit.cornerCard): bottom centre, 180 px up, it lay over the GADGET and BLOCK buttons on a phone
	Kit.cornerCard(reviveButton, function(card)
		card.AnchorPoint = Vector2.new(0.5, 1)
		card.Position = UDim2.new(0.5, 0, 1, -U.safe - 180)
		card.Size = UDim2.fromOffset(s * 3, s + 8)
	end, function(card, corner, w, h)
		if corner then
			card.Size = UDim2.fromOffset(math.min(w, s * 3), math.min(h, s + 8))
		end
	end)

	-- the PvP result card
	resultCard = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(380, 96),
		Position = UDim2.new(0.5, 0, 0, U.safe + 170),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(resultCard, Kit.color.gold, 3)
	resultCard.Parent = gui
	resultTitle = Kit.label({
		Size = UDim2.new(1, -16, 0, 40),
		Position = UDim2.fromOffset(8, 6),
		TextColor3 = Kit.color.gold,
		maxText = 32,
	})
	resultTitle.Parent = resultCard
	resultText = Kit.label({
		Size = UDim2.new(1, -16, 0, 40),
		Position = UDim2.fromOffset(8, 48),
		TextColor3 = Kit.color.paper,
		Font = Kit.bodyFont,
		TextWrapped = true,
		maxText = 15,
	})
	resultText.Parent = resultCard
end

-- WP4: the REMATCH ping (the loser's button) and the winner's "X wants a rematch" card
local function buildRematch()
	local s = U.touchTarget
	-- on the Downed screen's gui (25), so it shows over the Defeated screen and after respawn: while Defeated
	-- it sits in the stack's GIVE UP and HELP row (hidden then), after respawn where REVIVE goes (frameRematch)
	rematchButton = Kit.button({
		Name = "Rematch",
		Text = "REMATCH",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(s * 3, s),
		Position = UDim2.new(0.5, 0, 1, -U.safe - 180),
		BackgroundColor3 = Color3.fromRGB(255, 120, 110),
		Visible = false,
	}, function()
		PvpClient.askRematch()
		rematchButton.Visible = false
	end)
	Kit.stroke(rematchButton, Kit.color.ink, 3)
	rematchButton.Parent = downGui
	-- the winner's card takes the PvP result card's place (it fits a 360 px phone there)
	askCard = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(380, 118),
		Position = UDim2.new(0.5, 0, 0, U.safe + 170),
		BackgroundColor3 = Kit.color.night,
		Visible = false,
	})
	Kit.stroke(askCard, Color3.fromRGB(255, 120, 110), 3)
	askCard.Parent = gui
	askText = Kit.label({
		Size = UDim2.new(1, -20, 0, 40),
		Position = UDim2.fromOffset(10, 6),
		TextColor3 = Kit.color.paper,
		maxText = 26,
	})
	askText.Parent = askCard
	askBar = Kit.frame({
		Size = UDim2.new(1, -20, 0, 4),
		Position = UDim2.fromOffset(10, 50),
		BackgroundColor3 = Color3.fromRGB(255, 120, 110),
		round = false,
	})
	askBar.Parent = askCard
	local function answer(yes: boolean)
		local a = ask
		ask = nil
		askCard.Visible = false
		if a then
			PvpClient.answerRematch(a.from, yes)
		end
	end
	local accept = Kit.button({
		Text = "ACCEPT",
		Size = UDim2.new(0.5, -15, 0, s - 10),
		Position = UDim2.new(0, 10, 1, -s + 2),
	}, function()
		answer(true)
	end)
	accept.Parent = askCard
	local no = Kit.button({
		Text = "NO",
		Size = UDim2.new(0.5, -15, 0, s - 10),
		Position = UDim2.new(0.5, 5, 1, -s + 2),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		answer(false)
	end)
	no.Parent = askCard
	PvpClient.RematchAsked:Connect(function(a)
		local life = tonumber(a.life) or Config.Pvp.rematch.answer
		ask = { from = tonumber(a.from) or 0, untilT = os.clock() + life, life = life }
		askText.Text = string.upper(tostring(a.name or "A HERO")) .. " WANTS A REMATCH"
		resultCard.Visible = false
		askCard.Visible = true
		Kit.bounce(askCard)
		-- (polish pass 12) a pad: a tap of VIEW goes to ACCEPT and NO (only a tap or a click reached them), B says no
		Kit.padFocus(askCard, false, function()
			answer(false)
		end)
		Juice.fire("rally")
	end)
end

local rematchDirty = true -- (polish pass 12) the screen or the HUD's options changed: place REMATCH again
local function frameRematch(now: number)
	local defeated = downLayer.Visible and not giveUpButton.Visible and not helpButton.Visible
	local parent: Instance = if defeated then downStack else downGui
	if rematchButton.Parent ~= parent or rematchDirty then
		rematchDirty = false
		rematchButton.Parent = parent
		local s = U.touchTarget
		local o = Kit.hudOptions()
		if defeated then
			rematchButton.AnchorPoint = Vector2.new(0.5, 0)
			rematchButton.Position = UDim2.new(0.5, 0, 0, 96)
			rematchButton.Size = UDim2.fromOffset(s * 3, s)
		elseif o.touch ~= false then
			-- after respawn on touch: where REVIVE goes now, the corner card's box (bottom centre, 180 px up, it lay
			-- over the GADGET and BLOCK buttons on a phone)
			local a = Kit.area()
			local b = TouchLayout.cornerCard(Config, a.X, a.Y, o :: any)
			rematchButton.AnchorPoint = Vector2.zero
			rematchButton.Position = UDim2.fromOffset(math.floor(b.x), math.floor(b.y))
			rematchButton.Size =
				UDim2.fromOffset(math.floor(math.min(b.w, s * 3)), math.floor(math.min(b.h, s)))
		else
			rematchButton.AnchorPoint = Vector2.new(0.5, 1)
			rematchButton.Position = UDim2.new(0.5, 0, 1, -U.safe - 180)
			rematchButton.Size = UDim2.fromOffset(s * 3, s)
		end
	end
	rematchButton.Visible = PvpClient.canRematch(now)
		and not StoryClient.inOpening()
		and (defeated or not reviveButton.Visible)
	local a = ask
	if a then
		local left = a.untilT - now
		if left <= 0 then
			ask = nil
			askCard.Visible = false
		else
			askBar.Size = UDim2.new(math.clamp(left / a.life, 0, 1), -20, 0, 4)
			askCard.Visible = not resultCard.Visible -- the two cards share one place
		end
	end
end

-- The respawn picker: the nearest safehouse, or any one visited (names from the world map)
local function fillPicker(list: { number })
	pickCount = #list
	for _, c in pickRow:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	local names = {}
	for _, s in Config.World.safehouses or {} do
		names[s.id] = s.name
	end
	local function add(id: number, label: string)
		local b = Kit.button({
			Text = label,
			Size = UDim2.fromOffset(140, U.touchTarget - 8),
			BackgroundColor3 = Kit.color.paper,
			maxText = 16,
		}, function()
			PvpClient.chooseRespawn(id)
			for _, c in pickRow:GetChildren() do
				if c:IsA("TextButton") then
					c.BackgroundColor3 = Kit.color.paper
				end
			end
		end)
		b.Parent = pickRow
		b.Activated:Connect(function()
			b.BackgroundColor3 = Kit.color.gold
		end)
	end
	add(0, "NEAREST")
	for i, id in list do
		if i > 3 then
			break -- the phone row holds 4; the nearest covers the rest
		end
		add(id, string.upper(names[id] or ("SAFEHOUSE " .. id)))
	end
end

local function showResultNow(r: any)
	if r.won then
		resultTitle.Text = "YOU BEAT " .. string.upper(r.other or "")
		local parts = {}
		if (r.credits or 0) > 0 then
			table.insert(parts, "+" .. Kit.comma(r.credits) .. " Credits")
		end
		if (r.fame or 0) > 0 then
			table.insert(
				parts,
				"+" .. r.fame .. (if State.hero.side == "villain" then " Infamy" else " Fame")
			)
		end
		if (r.bounty or 0) > 0 then
			table.insert(parts, 1, "BOUNTY +" .. Kit.comma(r.bounty)) -- Everything Left 358: collected
		end
		local cut = r.cut and CUT_TEXT[r.cut]
		resultText.Text = table.concat(parts, "   ") .. (if cut then ("\n" .. cut) else "")
	else
		resultTitle.Text = string.upper(r.other or "") .. " BEAT YOU"
		resultText.Text = if (r.credits or 0) > 0
			then ("-" .. Kit.comma(r.credits) .. " unbanked Credits. Gear is never lost.")
			else "Nothing lost. Bank Credits at a safehouse to keep them safe."
	end
	resultCard.Visible = true -- a newer fight's card covers a rematch ask; the ask comes back when it closes
	Kit.bounce(resultCard)
	local token = os.clock()
	resultCard:SetAttribute("Shown", token)
	task.delay(5, function()
		if resultCard:GetAttribute("Shown") == token then
			resultCard.Visible = false
		end
	end)
end

-- pt-ui: the PvP card waits its turn in Ui.Popups ("pvpResult")
local function showResult(r: any)
	-- fix-hud: Settings "Popups: Important only" shows this one line instead
	local c = tonumber(r.credits) or 0
	local brief = string.format(
		"%s  %s%s CREDITS",
		if r.won then "PVP WIN" else "PVP DEFEAT",
		if c < 0 then "-" else "+",
		Kit.comma(math.abs(c))
	)
	Popups.show("pvpResult", function()
		showResultNow(r)
		return resultCard
	end, function()
		return resultCard.Visible
	end, function()
		resultCard.Visible = false
	end, brief)
end

local wasDowned = false
local function refreshDown()
	local d = PvpClient.down
	local now = os.clock()
	local since = now - PvpClient.downAt
	-- the muffled heartbeat while Downed (juice row Downed)
	if d.downed and not wasDowned then
		Juice.fire("downed", nil, { mine = true })
		Kit.closePanels() -- nothing covers the Downed screen
	end
	wasDowned = d.downed == true
	Juice.hold("downed", wasDowned)
	if d.downed then
		downLayer.Visible = true
		local left = math.max(0, (d.left or 0) - since)
		downText.Text = "DOWNED " .. math.ceil(left)
		if d.by then
			downSub.Text = d.by .. " is reviving you"
		elseif d.giveUp then
			downSub.Text = "Respawning..."
		elseif d.alone then
			-- (Lane B, after polish pass 38) the solo count (Pvp.downed.soloTime): why it runs short
			downSub.Text = "No one near to help: crawl to safety"
		else
			downSub.Text = "Crawl to safety or wait for help"
		end
		giveUpButton.Visible = d.giveUp == nil
		helpButton.Visible = true
		-- (Lane B, after polish pass 36) no safehouse picker inside a mission pocket: the mission puts you back itself,
		-- so a pick there did nothing
		-- (after pass 38) and none when the server offers no safehouse (a pocket's own respawn sends an empty list)
		pickRow.Visible = not StoryClient.inMission() and pickCount > 0
		local edge = downLayer:FindFirstChild("Edge", true) :: UIStroke?
		if edge then
			edge.Transparency = 0.35 + math.sin(now * 6) * 0.15 -- the heartbeat
		end
	elseif d.defeated and since < (d.respawnIn or 5) + 0.5 then
		downLayer.Visible = true
		downText.Text = if d.pvp then "OVERLOADED" else "DEFEATED"
		downSub.Text = "Back in " .. math.max(0, math.ceil((d.respawnIn or 5) - since))
		giveUpButton.Visible = false
		helpButton.Visible = false
		pickRow.Visible = (d.respawnIn or 0) > 0 and not StoryClient.inMission() and pickCount > 0 -- (Lane B, after pass 36, 38)
		loadoutButton.Visible = true
	else
		downLayer.Visible = false
	end
	if not d.defeated then
		loadoutButton.Visible = false
	end
end

local function findDowned(): Player?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or PvpClient.downed() then
		return nil
	end
	local best, bestD = nil, D.reviveRange
	for _, p in Players:GetPlayers() do
		if p ~= player and p:GetAttribute("Downed") and PhaseClient.seesPlayer(p) then
			local c = p.Character
			local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			local dist = r and (r.Position - root.Position).Magnitude
			if dist and dist <= bestD then
				best, bestD = p, dist
			end
		end
	end
	return best
end

-- REVIVE: the button, and (polish pass 12) the interact key: B on PC, X on a pad (Config.Input.pad.situational), so a
-- pad can revive a squadmate at all (the button took only a tap or a click) and PC need not reach for the mouse
function PvpHud.revive()
	local target = nearDowned
	if target and not (reviving and reviving.userId == target.UserId) then
		local now = os.clock()
		reviving = {
			userId = target.UserId,
			startT = now,
			doneT = now + PvpRules.reviveTime(Config, State.hero.classId),
		}
		PvpClient.revive(target.UserId)
	end
end

-- (polish pass 12) Downed or Defeated on a pad: a tap of VIEW goes into GIVE UP, HELP, the respawn pick and CHOOSE
-- LOADOUT (Kit.padFocus; the stick still crawls), which only a tap or a click could reach
local downFocused = false
local function padDown()
	local up = downLayer.Visible
	if up and not downFocused then
		Kit.padFocus(downStack, false, function()
			game:GetService("GuiService").SelectedObject = nil -- B: back to crawling
		end)
	end
	downFocused = up
end

local function frame()
	local now = os.clock()
	local f = PvpClient.flag
	local since = now - PvpClient.flagAt
	local hidden = StoryClient.inOpening()
	flagButton.Visible = PvpClient.canFlag() and not hidden
	-- flagged: the switch stands in the top row (off, it waits in the MENU drawer; Config.Ui.dock)
	local pin = flagButton.Visible and PvpClient.flag.flagged == true
	if flagButton:GetAttribute("DockPin") ~= pin then
		flagButton:SetAttribute("DockPin", pin)
	end
	if flagButton.Visible then
		local offIn = math.max(0, (f.offIn or 0) - since)
		if f.flagged then
			flagButton.Text = if f.crater == "in" then "PVP ZONE" else "PVP ON"
			flagButton.BackgroundColor3 = sideColor()
			flagNote.Text = if f.crater ~= "out"
				then (if f.zone == "control"
					then "Leave the control point to switch off"
					else "Leave the Crater to switch off")
				elseif f.on and offIn > 0 then ("Can switch off in " .. math.ceil(offIn) .. "s")
				else ""
		else
			flagButton.Text = "PVP OFF"
			flagButton.BackgroundColor3 = Kit.color.paper
			flagNote.Text = ""
		end
		flagButton.AutoButtonColor = PvpClient.askIn() <= 0
	else
		flagNote.Text = ""
	end
	protectBadge.Visible = (f.protectLeft or 0) - since > 0 and f.flagged == true
	-- the Crater
	if f.crater == "warn" then
		craterBar.Visible = true
		local left = math.max(0, (f.warnLeft or 0) - since)
		local high = (State.hero.level or 1) >= Config.Pvp.minLevel
		if f.zone == "control" then -- Everything Left 490: a control point's ring
			craterText.Text = if high
				then string.format(Config.Control.text.warn, math.ceil(left))
				else Config.Control.text.warnLow
		else
			craterText.Text = if high then ("PVP ZONE IN " .. math.ceil(left)) else "THE CRATER: PVP ZONE"
		end
		craterLeave.Visible = true
	elseif f.crater == "in" then
		craterBar.Visible = true
		craterText.Text = if f.zone == "control" then Config.Control.text.inside else "PVP ZONE  +50% RENOWN"
		craterLeave.Visible = false
	else
		craterBar.Visible = false
	end
	refreshDown()
	padDown()
	frameRematch(now)
	-- revive: the button near a Downed player, and its fill while holding the spot
	nearDowned = findDowned()
	local r = reviving
	if r then
		local target = Players:GetPlayerByUserId(r.userId)
		-- (Lane B, after polish pass 38) the fill follows the server's hold: it clears once this helper's own Reviving
		-- attribute goes (the server broke the hold), or when it never came (the server refused the revive)
		local kneeling = player:GetAttribute("Reviving") == true
		if kneeling then
			r.seen = true
		end
		if
			not target
			or not target:GetAttribute("Downed")
			or nearDowned ~= target
			or now > r.doneT + 1
			or (r.seen and not kneeling)
			or (not r.seen and now > r.startT + 1)
		then
			reviving = nil
		end
	end
	reviveButton.Visible = nearDowned ~= nil
	-- (polish pass 12) the key that revives on this device (the interact key: B, the pad's X or square; none on touch)
	local rk = InputController.glyph("Catch")
	local rt = if rk then "REVIVE [" .. rk .. "]" else "REVIVE"
	if reviveButton.Text ~= rt then
		reviveButton.Text = rt
	end
	local rv = reviving
	if rv then
		reviveFill.Size = UDim2.new(math.clamp((now - rv.startT) / (rv.doneT - rv.startT), 0, 1), 0, 0, 6)
	else
		reviveFill.Size = UDim2.new(0, 0, 0, 6)
	end
end

function PvpHud.init()
	build()
	buildRematch()
	PvpClient.Changed:Connect(function(what)
		local d = PvpClient.down
		if what == "down" and d.safehouses then
			fillPicker(d.safehouses) -- sent once per Downed or Defeated, so a pick stays lit
		end
	end)
	PvpClient.Result:Connect(showResult)
	Kit.LayoutChanged:Connect(function()
		rematchDirty = true
	end)
	-- (polish pass 12) the interact key revives beside a Downed hero; it takes the key from a grab, and on a pad X casts
	-- nothing while REVIVE shows (X is also Skill 1)
	InputController.Pressed:Connect(function(action: string)
		if action == "Catch" and reviveButton.Visible and nearDowned then
			PvpHud.revive()
		end
	end)
	local taken = ThrowClient.catchTaken
	ThrowClient.catchTaken = function(): boolean
		return nearDowned ~= nil or (taken ~= nil and taken())
	end
	local before = CombatClient.blocked
	CombatClient.blocked = function(): boolean
		if
			InputController.device == "gamepad"
			and nearDowned ~= nil
			and UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonX)
		then
			return true
		end
		return before ~= nil and before()
	end
	RunService.RenderStepped:Connect(FrameProf.wrap("PvpHud", frame))
end

return PvpHud
