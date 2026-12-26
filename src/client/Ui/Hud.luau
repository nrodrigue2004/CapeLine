-- Hud: the main HUD (spec: Screens and UI > Main HUD): health bar with the shield on top, stamina ring, the
-- basic, 4 skill buttons and the super with cooldown sweeps (coloured by power set), the Awakening meter and
-- its button, active buffs, the movement buttons (Leap, Fly, Boost, Down), the shield button with its Guard
-- ring (H1, hold to block), a crosshair that pops on a
-- confirmed hit, the level, class, power set and gear score, the Renown bar with the next unlock, the
-- wallet, a GADGET button when one is worn, and POWERS, GEAR, MAP, JOURNAL, SHOP and EMOTE buttons for those screens. Phone first: 56 px buttons, a 16 px safe area, and the
-- bottom 80 px on the right left clear for the flight pad. Buttons carry only verbs (spec: first 30 seconds).
-- On PC and gamepad the same buttons show their key; they are drawn smaller.
-- PLACEHOLDER look until the UI pass (M10): the radar, world clock and boss countdown arrive with their
-- systems (M4, M6).
-- Phone pass (overhaul step 8): every button's place and size comes from Shared.TouchLayout for the screen
-- (sized to fit under the top row, out of the move stick's zone, the Button size setting on top); the
-- screen buttons go in Kit's top row (MORE holds what does not fit on a phone); held skill buttons aim by
-- dragging and show their charge; cooldowns show the seconds left; controllers see their button names.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local TweenService = game:GetService("TweenService")

local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Progress = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progress"))
local TouchLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TouchLayout"))
local ChargeRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ChargeRules"))
local WeaponRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("WeaponRules"))
local Signal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Signal"))
local RageRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("RageRules"))

local Kit = require(script.Parent.Kit)
local State = require(script.Parent.Parent.State)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local MoveController = require(script.Parent.Parent.Controllers.MoveController)
local CombatClient = require(script.Parent.Parent.Controllers.CombatClient)
local GadgetClient = require(script.Parent.Parent.Controllers.GadgetClient)
local BlockClient = require(script.Parent.Parent.Controllers.BlockClient)
local LockClient = require(script.Parent.Parent.Controllers.LockClient)
-- (polish pass 25 #1) the Journal: NEXT LV names a story mission only once it is open to play
local StoryClient = require(script.Parent.Parent.Controllers.StoryClient)
local EnemyRenderer = require(script.Parent.Parent.Controllers.EnemyRenderer) -- (after pass 41) the combo hint's foes
local WorldFx = require(script.Parent.Parent.Fx.WorldFx)
local Awakening = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Awakening"))

local Hud = {}

local player = Players.LocalPlayer
local U = Config.Ui
local A = Config.Abilities.list

local gui: ScreenGui
local healthFill: Frame
local healthText: TextLabel
local staminaDots: { Frame } = {}
local guardDots: { Frame } = {} -- H1: the Guard ring round the shield button
local infoText: TextLabel
local crosshair: Frame
type Entry = {
	button: TextButton,
	sweep: Frame?,
	hint: TextLabel,
	pad: UIPadding,
	corner: UICorner,
	cooldown: TextLabel,
	charge: UIStroke,
	caption: TextLabel, -- the short name under an icon (gap-icons: the icon replaces the button's text)
}
local buttons: { [string]: Entry } = {}
local statusCard: Frame
-- the buttons a held touch aims with (drag to turn the camera)
local AIMS = { Basic = true, Skill1 = true, Skill2 = true, Skill3 = true, Skill4 = true, Super = true }
local shieldFill: Frame
local meterFill: Frame
local meterText: TextLabel
local meterBar: Frame -- the Awakening meter's track (shown once it holds any charge)
local renownBar: Frame
local rageBar: Frame -- the Rage perk's row (2026-11-21): shown while the hero has any rage
local rageFill: Frame
local rageText: TextLabel
local keyLine: TextLabel -- mouse and keyboard: the movement keys as one line (Config.Ui.dock.keyLine)
local keyMode = false -- the device is mouse and keyboard
local bareCard = false -- gaps151: the bare phone screen's health bar (TouchLayout.hud's bare boxes)
local buffRow: Frame
local renownFill: Frame
local renownText: TextLabel
local walletText: TextLabel
local cluster: Frame
local stickRing: Frame
local stickKnob: Frame
local stickPad: Frame -- (polish pass 12) the right-side stick's zone: takes its touches so the camera does not pan
local mirrored = false
local SLOT_ACTIONS = { "Skill1", "Skill2", "Skill3", "Skill4" }
local fitCard: () -> ()
local layout: () -> ()
local applyDevice: (device: string) -> ()
local ShortName: { [string]: string } = {}
for id, row in A do
	-- the verb on the button: the ability's first word, or its second for "Ice", "Arc" and the like
	local words = string.split(row.name, " ")
	local w = words[1]
	if #words > 1 and #w <= 3 then
		w = words[2]
	end
	ShortName[id] = string.upper(w)
end
-- nate 2026-11-21 ("all the abilities start with shield so they all say shield on the hud"): when two moves of
-- one path or weapon would show the same word, each shows its own last word instead (SHIELD BASH -> BASH)
do
	local seen: { [string]: { string } } = {}
	for id, row in A do
		local key = tostring(row.weapon or row.set) .. ":" .. ShortName[id]
		seen[key] = seen[key] or {}
		table.insert(seen[key], id)
	end
	for _, ids in seen do
		if #ids > 1 then
			for _, id in ids do
				local words = string.split(A[id].name, " ")
				ShortName[id] = string.upper(words[#words])
			end
		end
	end
end

-- console lane (EL 890): on a TV (Kit.tenFoot) the buttons' hint and caption lines and the status card read bigger
local TV = if Kit.tenFoot then Config.Input.tenFoot.text else 1

-- gaps150: a button whose press the phone controls take over (true when taken) and the touches they follow
local pressHooks: { [string]: (InputObject) -> boolean } = {}
local ownedTouches: { [InputObject]: boolean } = {}
local powerBtn: TextButton? = nil -- the phone's POWER button (gaps150)
local wheelOpen = false
local powerWord = "POWER" -- MOVES while the weapon is out (gaps152)
local powerEntry: Entry? = nil

-- A hold button feeding an input action. Touch and mouse both press it.
local function actionButton(
	parent: Instance,
	action: string,
	text: string,
	size: number,
	pos: UDim2,
	color: Color3
): TextButton
	local b = Instance.new("TextButton")
	b.Name = action
	b.AutoButtonColor = false
	b.Text = text
	b.Font = Kit.font
	b.TextScaled = true
	b.TextColor3 = Kit.color.ink
	b.BackgroundColor3 = color
	b.Size = UDim2.fromOffset(size, size)
	b.AnchorPoint = Vector2.new(0.5, 0.5)
	b.Position = pos
	Kit.round(b, size // 2)
	-- the comic ink: a heavy outline; a cluster button also gets its round drop shadow (below)
	Kit.ink(b)
	Kit.stroke(b, Kit.color.ink, if parent == cluster then 4 else 3)
	local corner = b:FindFirstChildOfClass("UICorner") :: UICorner
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 10)
	pad.PaddingBottom = UDim.new(0, 10)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = b
	-- the charge ring: thickens while a chargeable skill is held (Shared.ChargeRules)
	local charge = Instance.new("UIStroke")
	charge.Name = "Charge"
	charge.Color = Kit.color.gold
	charge.Thickness = 0
	charge.Enabled = false
	charge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	charge.Parent = b
	-- seconds left on the cooldown, big and outlined so it reads over the sweep
	local cooldown = Kit.label({
		Name = "Cooldown",
		Text = "",
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0,
		ZIndex = 4,
		maxText = 40,
	})
	cooldown.Parent = b
	local sweep = Instance.new("Frame")
	sweep.Name = "Sweep"
	sweep.BackgroundColor3 = Color3.new(0, 0, 0)
	sweep.BackgroundTransparency = 0.45
	sweep.BorderSizePixel = 0
	sweep.AnchorPoint = Vector2.new(0, 1)
	sweep.Position = UDim2.new(0, -6, 1, 10)
	sweep.Size = UDim2.new(1, 12, 0, 0)
	sweep.ZIndex = 2
	sweep.Parent = b
	Kit.round(sweep, size // 2)
	local hint = Kit.label({
		Name = "Hint",
		Text = InputController.hints[action] or "",
		-- (console lane: a TV's taller and wider line, so a small button's "RS" reads from the couch)
		Size = if Kit.tenFoot then UDim2.new(1, 24, 0, Config.Input.tenFoot.line) else UDim2.new(1, 0, 0, 14),
		Position = UDim2.new(0, if Kit.tenFoot then -12 else 0, 1, 12),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.3,
		Font = Kit.bodyFont,
		maxText = 13,
	})
	hint.Parent = b
	-- the short name as a small caption across the icon's foot (shown only while an icon is shown)
	local caption = Kit.label({
		Name = "Caption",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.new(1, 16, 0, if Kit.tenFoot then Config.Input.tenFoot.line else 13),
		Position = UDim2.new(0.5, 0, 1, 12),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0,
		Visible = false,
		ZIndex = 5,
		maxText = 12,
	})
	caption.Parent = b
	b.InputBegan:Connect(function(input)
		local t = input.UserInputType
		local own = pressHooks[action] -- gaps150: the phone's MOVE and POWER buttons press their own way
		if own and t == Enum.UserInputType.Touch and own(input) then
			Kit.bounce(b)
			return
		end
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			InputController.set(action, true)
			if t == Enum.UserInputType.Touch then
				-- let go wherever the finger lifts; a held skill aims by dragging its button
				InputController.holdTouch(input, action, AIMS[action] == true)
			else
				InputController.holdMouse(action) -- let go wherever the mouse button comes up
			end
			Kit.bounce(b)
		end
	end)
	b.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if pressHooks[action] and t == Enum.UserInputType.Touch and ownedTouches[input] then
			return -- that press is followed to its lift by the phone controls
		end
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			InputController.set(action, false)
		end
	end)
	b.Parent = parent
	if parent == cluster then
		Kit.discInk(b, action == "Super") -- its round shadow (Super: its starburst)
	end
	buttons[action] = {
		button = b,
		sweep = sweep,
		hint = hint,
		pad = pad,
		corner = corner,
		cooldown = cooldown,
		charge = charge,
		caption = caption,
	}
	return b
end

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function buildTopLeft()
	-- the comic status card (2026-11-18): cream paper with halftone, ink lettering, leaning a little
	local card = Kit.frame({
		Name = "Status",
		Size = UDim2.fromOffset(250, 104),
		Position = UDim2.fromOffset(U.safe, U.safe),
		BackgroundColor3 = Kit.color.paper,
		Rotation = -U.ink.tilt * 0.7,
	})
	infoText = Kit.label({
		Text = "",
		Size = UDim2.new(1, -16, 0, 20),
		Position = UDim2.fromOffset(8, 4),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.ink,
		maxText = 20,
	})
	infoText.Parent = card
	local BAR = Color3.fromRGB(43, 43, 43) -- a bar's empty track
	local back = Kit.frame({
		Size = UDim2.new(1, -16, 0, 16),
		Position = UDim2.fromOffset(8, 28),
		BackgroundColor3 = BAR,
	})
	back.Parent = card
	healthFill = Kit.frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rgb(U.colors.health),
		ClipsDescendants = true,
	})
	healthFill.Parent = back
	-- chunky comic stripes along the health fill (cut off where the fill ends)
	for i = 0, 15 do
		local stripe = Instance.new("Frame")
		stripe.Name = "Stripe"
		stripe.BackgroundColor3 = Color3.new(0, 0, 0)
		stripe.BackgroundTransparency = 0.82 -- a darker band of whatever the fill's colour is (low health too)
		stripe.BorderSizePixel = 0
		stripe.Position = UDim2.fromOffset(i * 20 + 10, 0)
		stripe.Size = UDim2.new(0, 10, 1, 0)
		stripe.Parent = healthFill
	end
	shieldFill = Kit.frame({
		Name = "Shield",
		Size = UDim2.fromScale(0, 0.4),
		Position = UDim2.fromScale(0, 0),
		BackgroundColor3 = Color3.fromRGB(165, 199, 217),
		ZIndex = 2,
		ink = false,
	})
	shieldFill.Parent = back
	healthText = Kit.label({
		Text = "",
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.4,
		Font = Kit.bodyFont,
		ZIndex = 3,
		maxText = 14,
	})
	healthText.Parent = back
	local stam = Kit.frame({
		Name = "StaminaBar",
		Size = UDim2.new(1, -16, 0, 8),
		Position = UDim2.fromOffset(8, 50),
		BackgroundColor3 = BAR,
	})
	stam.Parent = card
	local fill =
		Kit.frame({ Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = rgb(U.colors.stamina) })
	fill.Parent = stam
	-- the Awakening meter
	local meter = Kit.frame({
		Name = "Awakening",
		Size = UDim2.new(1, -16, 0, 14),
		Position = UDim2.fromOffset(8, 64),
		BackgroundColor3 = BAR,
	})
	meter.Parent = card
	meterBar = meter
	meterFill = Kit.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(218, 197, 117) })
	meterFill.Parent = meter
	meterText = Kit.label({
		Text = "AWAKENING",
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.3,
		Font = Kit.bodyFont,
		ZIndex = 3,
		maxText = 11,
	})
	meterText.Parent = meter
	-- the Rage perk's row (2026-11-21, Config.Gear.perks.Rage): a red-orange fill and RAGE +n% in big bold
	-- letters (phone-readable), FULL RAGE when it is full; only while the Rage attribute is above 0
	local rageRow = Kit.frame({
		Name = "Rage",
		Size = UDim2.new(1, -16, 0, 14),
		Position = UDim2.fromOffset(8, 82),
		BackgroundColor3 = BAR,
		Visible = false,
	})
	rageRow.Parent = card
	rageBar = rageRow
	rageFill = Kit.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(195, 94, 63) })
	rageFill.Parent = rageRow
	rageText = Kit.label({
		Text = "RAGE",
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.3,
		Font = Kit.bodyFont,
		ZIndex = 3,
		maxText = 11,
	})
	rageText.Parent = rageRow
	-- the Renown bar: progress to the next level and what it unlocks
	local renown = Kit.frame({
		Name = "Renown",
		Size = UDim2.new(1, -16, 0, 16),
		Position = UDim2.fromOffset(8, 82),
		BackgroundColor3 = BAR,
	})
	renown.Parent = card
	renownBar = renown
	renownFill = Kit.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(133, 115, 198) })
	renownFill.Parent = renown
	renownText = Kit.label({
		Text = "",
		Size = UDim2.fromScale(1, 1),
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.3,
		Font = Kit.bodyFont,
		ZIndex = 3,
		maxText = 11,
	})
	renownText.Parent = renown
	card.Parent = gui
	statusCard = card
	if Kit.tenFoot then
		local tv = Instance.new("UIScale")
		tv.Name = "TV"
		tv.Scale = TV
		tv.Parent = card
	end
	buffRow = Instance.new("Frame")
	buffRow.Name = "Buffs"
	buffRow.BackgroundTransparency = 1
	buffRow.Size = UDim2.fromOffset(250, 22)
	buffRow.Position = UDim2.fromOffset(U.safe, U.safe + 110)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 4)
	layout.Parent = buffRow
	buffRow.Parent = gui
	return fill
end

local function buildCrosshair()
	crosshair = Instance.new("Frame")
	crosshair.Name = "Crosshair"
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, U.aimY or 0.45)
	crosshair.Size = UDim2.fromOffset(14, 14)
	crosshair.BackgroundTransparency = 1
	local ring = Instance.new("UIStroke")
	ring.Color = Color3.new(1, 1, 1)
	ring.Thickness = 2
	ring.Transparency = 0.2
	ring.Parent = crosshair
	Kit.round(crosshair, 7)
	local scale = Instance.new("UIScale")
	scale.Parent = crosshair
	crosshair.Parent = gui
	InputController.crosshair = crosshair -- (polish pass 12) touch and pad casts go through its real centre
end

-- Stamina ring: 24 dots around the Boost button
local function buildStaminaRing(around: GuiObject)
	local n = 24
	local r = around.Size.X.Offset / 2 + 8
	for i = 1, n do
		local ang = (i - 1) / n * math.pi * 2 - math.pi / 2
		local d = Instance.new("Frame")
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Size = UDim2.fromOffset(5, 5)
		d.Position = UDim2.new(0.5, math.cos(ang) * r, 0.5, math.sin(ang) * r)
		d.BackgroundColor3 = rgb(U.colors.stamina)
		d.BorderSizePixel = 0
		Kit.round(d, 3)
		d.Parent = around
		table.insert(staminaDots, d)
	end
end

-- H1: the Guard ring, 16 dots round the shield button (blue; orange while staggered)
local function buildGuardRing(around: GuiObject)
	local n = 16
	local r = around.Size.X.Offset / 2 + 7
	for i = 1, n do
		local ang = (i - 1) / n * math.pi * 2 - math.pi / 2
		local d = Instance.new("Frame")
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Size = UDim2.fromOffset(5, 5)
		d.Position = UDim2.new(0.5, math.cos(ang) * r, 0.5, math.sin(ang) * r)
		d.BackgroundColor3 = Color3.fromRGB(148, 181, 212)
		d.BorderSizePixel = 0
		Kit.round(d, 3)
		d.Parent = around
		table.insert(guardDots, d)
	end
end

-- (polish pass 18) the team-up combo hint and the form timer ride on the SUPER button, so they follow it on every
-- layout (touch, pad, mouse and keyboard; TouchLayout moves and sizes the button):
-- * ComboRing: a thin gold ring just outside the button, pulsing calmly while a nearby hero's super is open and yours
--   is ready (CombatClient.comboHint); ComboChip: a one-line "COMBO!" chip above it (after a combo, "COMBO +25%"
--   while the pay window runs). Never a popup or a toast.
-- * FormTimer: a thin bar under the button for a timed form (a skill's form: the FormEnds and FormDur attributes;
--   the Awakening's power-up form: its time left), emptying as it runs.
local comboRing: Frame
local comboStroke: UIStroke
local comboChip: TextLabel
local formTimer: Frame
local formFill: Frame
local function buildSuperExtras(around: GuiObject)
	comboRing = Instance.new("Frame")
	comboRing.Name = "ComboRing"
	comboRing.AnchorPoint = Vector2.new(0.5, 0.5)
	comboRing.Position = UDim2.fromScale(0.5, 0.5)
	comboRing.Size = UDim2.new(1, 12, 1, 12)
	comboRing.BackgroundTransparency = 1
	comboRing.Active = false
	comboRing.Visible = false
	comboRing.ZIndex = 4
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = comboRing
	comboStroke = Instance.new("UIStroke")
	comboStroke.Color = Kit.color.gold
	comboStroke.Thickness = 3
	comboStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	comboStroke.Parent = comboRing
	comboRing.Parent = around
	comboChip = Kit.label({
		Name = "ComboChip",
		Text = "COMBO",
		AnchorPoint = Vector2.new(0.5, 1),
		Size = UDim2.fromOffset(if Kit.tenFoot then 104 else 78, if Kit.tenFoot then 26 else 20),
		Position = UDim2.new(0.5, 0, 0, -10),
		BackgroundTransparency = 0,
		BackgroundColor3 = Kit.color.gold,
		TextColor3 = Kit.color.ink,
		Visible = false,
		ZIndex = 6,
		maxText = 16,
	})
	Kit.round(comboChip, 10)
	comboChip.Parent = around
	formTimer = Kit.frame({
		Name = "FormTimer",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.new(1, 0, 0, 5),
		Position = UDim2.new(0.5, 0, 1, 4),
		BackgroundColor3 = Color3.fromRGB(43, 43, 43),
		Visible = false,
		ZIndex = 6,
		ink = false,
	})
	formFill = Kit.frame({
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(218, 197, 117),
		ZIndex = 7,
		ink = false,
	})
	formFill.Parent = formTimer
	formTimer.Parent = around
end

-- (polish pass 18) each frame: the hint's ring and chip, the form timer
local function updateSuperExtras()
	if not comboRing then
		return
	end
	local now = os.clock()
	local hint = CombatClient.comboHint()
	if hint then
		-- (after polish pass 41) only where a combo would pay: a foe near the spot, never at the HQ
		local foes = {}
		for _, at in EnemyRenderer.each() do
			table.insert(foes, { x = at.X, y = at.Y, z = at.Z })
		end
		local boss = WorldFx.bossFocus()
		if boss then
			table.insert(foes, { x = boss.X, y = boss.Y, z = boss.Z })
		end
		hint = Awakening.hintPays(
			Config,
			CombatClient.comboSpot(),
			foes,
			player:GetAttribute("InHq") == true,
			player:GetAttribute("Pvp") == true
		)
	end
	comboRing.Visible = hint
	if hint then
		local k = (math.sin(now * math.pi * 2 * Config.Abilities.combos.hint.pulse) + 1) * 0.5
		comboStroke.Transparency = 0.15 + 0.45 * k
		comboStroke.Thickness = 2 + 2 * (1 - k)
	end
	local serverNow = Workspace:GetServerTimeNow()
	local bonus = player:GetAttribute("ComboBonus")
	local paying = typeof(bonus) == "number" and bonus > serverNow
	comboChip.Visible = hint or paying
	if hint then
		comboChip.Text = "COMBO"
	elseif paying then
		comboChip.Text =
			string.format("COMBO +%d%%", math.floor((Config.Abilities.combos.reward.mult - 1) * 100 + 0.5))
	end
	local share: number? = nil
	local ends, dur = player:GetAttribute("FormEnds"), player:GetAttribute("FormDur")
	if typeof(ends) == "number" and typeof(dur) == "number" and dur > 0 and ends > serverNow then
		share = (ends - serverNow) / dur
		formFill.BackgroundColor3 = Color3.fromRGB(148, 197, 142)
	elseif State.awakened() then
		share = (State.status.awakeUntil - now) / Config.Abilities.awakening.duration
		formFill.BackgroundColor3 = Color3.fromRGB(218, 197, 117)
	end
	formTimer.Visible = share ~= nil and buttons.Super.button.Visible
	if share then
		formFill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	end
end

-- The top row's order (lower stays in the row longest; Radar docks PING 5 and SQUAD 8, PvpHud PVP 6,
-- PhotoMode PHOTO 10)
local DOCK_ORDER = { Loadout = 1, Gear = 2, Map = 3, Shop = 4, Journal = 7, Emote = 9 }

local function buildCluster()
	cluster = Instance.new("Frame")
	cluster.Name = "Cluster"
	cluster.BackgroundTransparency = 1
	cluster.AnchorPoint = Vector2.new(1, 1)
	cluster.Size = UDim2.fromOffset(300, 300)
	cluster.Position = UDim2.new(1, -U.safe, 1, -96) -- the bottom 80 px stay clear for the flight pad
	cluster.Parent = gui
	local big = U.touchTarget + 24
	local s = U.touchTarget
	cluster.Size = UDim2.fromOffset(320, 320)
	local volt = rgb(U.colors.volt)
	local gold = Kit.color.gold
	-- powers around the big basic button; movement in a column to their left
	actionButton(cluster, "Basic", "ZAP", big, UDim2.new(1, -big / 2 - 4, 1, -big / 2 - 4), volt)
	actionButton(cluster, "Skill1", "", s, UDim2.new(1, -big - s / 2 - 20, 1, -s / 2 - 4), volt)
	actionButton(cluster, "Skill2", "", s, UDim2.new(1, -big / 2 - 4, 1, -big - s / 2 - 22), volt)
	actionButton(cluster, "Skill3", "", s, UDim2.new(1, -big - s / 2 - 14, 1, -big - s / 2 - 12), volt)
	actionButton(cluster, "Skill4", "", s, UDim2.new(1, -big / 2 - 4, 1, -big - s * 1.5 - 40), volt)
	local super = actionButton(
		cluster,
		"Super",
		"SUPER",
		s + 8,
		UDim2.new(1, -big - s / 2 - 14, 1, -big - s * 1.5 - 34),
		gold
	)
	buildSuperExtras(super) -- (polish pass 18) the combo hint and the form timer
	actionButton(
		cluster,
		"Awaken",
		"AWAKEN",
		s,
		UDim2.new(1, -big - s * 1.5 - 48, 1, -big - s * 2 - 70), -- raised for the shield button (H1)
		Color3.fromRGB(218, 197, 117)
	)
	-- power or weapon (hero creator plan: keys 1 and 2 on PC, the left stick click on gamepads)
	actionButton(
		cluster,
		"Swap",
		"WEAPON",
		s - 8,
		UDim2.new(1, -big - s * 2.5 - 64, 1, -big - s * 1.5 - 34),
		Kit.color.paper
	)
	actionButton(cluster, "Leap", "LEAP", s, UDim2.new(1, -big - s * 1.5 - 48, 1, -s / 2 - 4), gold)
	actionButton(cluster, "Fly", "FLY", s, UDim2.new(1, -big - s * 1.5 - 48, 1, -s * 1.5 - 22), gold)
	local boost =
		actionButton(cluster, "Boost", "BOOST", s, UDim2.new(1, -big - s * 2.5 - 64, 1, -s * 1.5 - 22), gold)
	actionButton(cluster, "Down", "DOWN", s - 8, UDim2.new(1, -big - s * 2.5 - 64, 1, -s / 2 - 4), gold)
	buildStaminaRing(boost)
	-- H1 (spec: "a new shield button above the jump button"): hold to block, above LEAP and FLY
	local block = actionButton(
		cluster,
		"Block",
		"BLOCK",
		s - 6,
		UDim2.new(1, -big - s * 1.5 - 48, 1, -s * 2.5 - 44),
		Color3.fromRGB(116, 158, 204)
	)
	buildGuardRing(block)
	-- gaps150: the phone's POWER button (the wheel of folded powers); shown only while the phone layout is on
	local power = actionButton(cluster, "Power", "POWER", s, UDim2.fromOffset(0, 0), gold)
	powerEntry = buttons.Power
	buttons.Power = nil -- not a verb: the focus, device and sweep passes leave it to the phone controls
	powerBtn = power
	power.Visible = false
	power.TextColor3 = Kit.color.ink
	-- lock-on (nate's playtest 2026-11-19): tap LOCK to lock the target in front or let go, hold it for the next
	-- (LockClient); placed by TouchLayout between FLY and the skills
	actionButton(
		cluster,
		"Lock",
		"LOCK",
		s - 10,
		UDim2.new(1, -big - s * 1.5 - 48, 1, -s - 12),
		Color3.fromRGB(202, 119, 107)
	)
	-- gap-icons: the shield and Awakening buttons wear their comic icons (their text stays without one)
	for action, key in { Block = "Block", Awaken = "Awaken" } do
		local entry = buttons[action]
		if Kit.showIcon(entry.button, "action", key, nil) then
			entry.button.Text = ""
		end
	end
	-- the loadout screen
	local powers = actionButton(
		gui,
		"Loadout",
		"POWERS",
		s,
		UDim2.new(1, -U.safe - s / 2 - 70, 0, U.safe + s / 2),
		Kit.color.paper
	)
	powers.Size = UDim2.fromOffset(s + 30, s - 10)
	local gear = actionButton(
		gui,
		"Gear",
		"GEAR",
		s,
		UDim2.new(1, -U.safe - s * 1.5 - 116, 0, U.safe + s / 2),
		Kit.color.paper
	)
	gear.Size = UDim2.fromOffset(s + 20, s - 10)
	local map = actionButton(
		gui,
		"Map",
		"MAP",
		s,
		UDim2.new(1, -U.safe - s * 2.5 - 152, 0, U.safe + s / 2),
		Kit.color.paper
	)
	map.Size = UDim2.fromOffset(s + 10, s - 10)
	-- the Journal (story, side quests, reputation, story perks)
	local journal = actionButton(
		gui,
		"Journal",
		"JOURNAL",
		s,
		UDim2.new(1, -U.safe - s * 3.5 - 186, 0, U.safe + s / 2),
		Kit.color.paper
	)
	journal.Size = UDim2.fromOffset(s + 40, s - 10)
	-- M10: Settings (also on the main menu)
	local settings = Kit.button({
		Name = "SettingsButton",
		Text = "SETTINGS", -- in the MENU drawer (the declutter pass): a word reads better than a glyph there
		Size = UDim2.fromOffset(s - 10, s - 10),
		Position = UDim2.fromOffset(U.safe + 258, U.safe),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		Hud.OpenSettings:Fire()
	end)
	settings.Parent = gui
	-- M9: the Robux shop (looks only) and the emote picker
	local shop = actionButton(
		gui,
		"Shop",
		"SHOP",
		s,
		UDim2.new(1, -U.safe - s * 4.5 - 232, 0, U.safe + s / 2),
		Kit.color.gold
	)
	shop.Size = UDim2.fromOffset(s + 10, s - 10)
	local emote = actionButton(
		gui,
		"Emote",
		"EMOTE",
		s,
		UDim2.new(1, -U.safe - s * 5.5 - 262, 0, U.safe + s / 2),
		Kit.color.paper
	)
	emote.Size = UDim2.fromOffset(s + 20, s - 10)
	-- the opening's Catch verb (only shown while a story step asks for it)
	local catch = actionButton(
		cluster,
		"Catch",
		"CATCH",
		big,
		UDim2.new(1, -big * 1.5 - 30, 1, -big * 2 - 40),
		Kit.color.gold
	)
	catch.Visible = false
	walletText = Kit.label({
		Text = "",
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(260, 18),
		Position = UDim2.new(1, -U.safe - 70, 0, U.safe + s + 4),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.3,
		Font = Kit.bodyFont,
		maxText = 13,
	})
	walletText.Parent = gui
	-- the gadget slot's active (shown when one is worn)
	actionButton(
		cluster,
		"Gadget",
		"GADGET",
		s - 8,
		UDim2.new(1, -big - s * 2.5 - 64, 1, -big - s * 1.5 - 34),
		Color3.fromRGB(161, 179, 213)
	)
	-- phone pass: the screen buttons join Kit's top row (other modules add PING, SQUAD, PVP and PHOTO)
	for action, order in DOCK_ORDER do
		local entry = buttons[action]
		if entry then
			-- in the MENU drawer its key hint hides (Kit sets InDrawer)
			entry.button:GetAttributeChangedSignal("InDrawer"):Connect(function()
				applyDevice(InputController.device)
			end)
			Kit.dock(entry.button, action, order)
		end
	end
	Kit.dock(settings, "Settings", 11)
end

-- gap-icons (2026-11-19): a button shows its comic icon (Config.Icons) instead of its text; with no uploaded
-- icon it keeps the text. caption: the short name under the icon (nil hides it).
local function showIcon(entry: Entry?, group: string?, key: any, text: string, caption: string?)
	if not entry then
		return
	end
	local on = Kit.showIcon(entry.button, group, key, nil)
	entry.button.Text = if on then "" else text
	entry.caption.Text = caption or ""
	entry.caption.Visible = on and caption ~= nil
end

-- gap-icons2 (2026-11-19): the movement buttons wear their comic icons (FLY the hero's mobility pick; LEAP,
-- BOOST and DOWN their own) with the changing word (LEAP, GLIDE, BOUNCE, LAND, SPRINT, POUND...) as the small
-- caption; text only while the sheets are not uploaded. Set only when something changed (it runs every frame).
local moveShown: { [string]: string } = {}
local function moveButton(action: string, group: string, key: any, text: string)
	local sig = group .. ":" .. tostring(key) .. ":" .. text
	if moveShown[action] == sig then
		return
	end
	moveShown[action] = sig
	showIcon(buttons[action], group, key, text, text)
end

local function refreshInfo()
	local h = State.hero
	if bareCard then
		infoText.Text = string.format("LV %d", h.level) -- gaps151: the bare phone screen's one line
		return
	end
	-- (Lane C) a narrowed status card (a phone beside the cluster) keeps single gaps so the line stays 10 px
	infoText.Text = string.format(
		if statusCard and statusCard.Size.X.Offset < U.phone.statusCompactW
			then "LV %d %s %s GS %d"
			else "LV %d  %s  %s  GS %d",
		h.level,
		string.upper(h.classId),
		string.upper(h.setId),
		h.gearScore or 0
	)
	-- Renown to the next level and what it unlocks
	if h.level >= Config.Stats.levelCap then
		renownFill.Size = UDim2.fromScale(1, 1)
		renownText.Text = "MAX LEVEL"
	else
		local need = Progress.xpToNext(Config, h.level)
		renownFill.Size = UDim2.fromScale(math.clamp((h.xp or 0) / need, 0, 1), 1)
		local at, what = Progress.nextUnlock(Config, h.level, StoryClient.journal)
		what = what and string.split(what, ", ")[1] -- (first-30) the first of a level's unlocks fits the bar
		-- (Lane C) a status card narrowed beside the cluster (a 640 px phone) drops the RENOWN and NEXT words
		local narrow = statusCard.Size.X.Offset < U.phone.statusCompactW
		renownText.Text = string.format(if narrow then "%d/%d" else "RENOWN %d/%d", h.xp or 0, need) -- (first-30: room for a mission name)
			.. (
				if at and what
					then string.format(if narrow then "  LV %d: %s" else "  NEXT LV %d: %s", at, what)
					else ""
			)
	end
	local gadget = buttons.Gadget
	if gadget then
		gadget.button.Visible = h.gadget ~= nil
		if h.gadget then
			showIcon(
				gadget,
				"gadget",
				h.gadget,
				string.upper(string.split(Config.Gear.gadgets[h.gadget].name, " ")[1])
			)
		end
	end
	-- what is held (key 1 the power, key 2 the weapon) decides what M1 and the four skills cast
	local kit = State.kit()
	local weaponColor = rgb(Config.Fx.weaponColor)
	local function paint(action: string, id: string?, locked: boolean?)
		local entry = buttons[action]
		if not entry then
			return
		end
		-- the declutter pass (2026-11-19): a slot that is empty or still locked draws nothing (the status card
		-- says what the next level unlocks)
		entry.button.Visible = id ~= nil and not locked
		local shown = id ~= nil and A[id] ~= nil and not locked and Kit.showAbility(entry.button, id)
		if not shown then
			Kit.showAbility(entry.button, nil)
		end
		entry.caption.Visible = shown
		entry.caption.Text = if shown and id then ShortName[id] else ""
		if id and A[id] then
			entry.button.Text = if locked then "LOCKED" elseif shown then "" else ShortName[id]
			local c = Config.Abilities.setColor[A[id].set]
			if action ~= "Super" then
				local col = if c then rgb(c) else weaponColor
				entry.button.BackgroundColor3 = if locked then Kit.color.muted else col
			end
		end
	end
	paint("Basic", kit.basic)
	for i, action in SLOT_ACTIONS do
		paint(action, kit.skills[i], kit.locked[i])
	end
	paint("Super", kit.super)
	local swap = buttons.Swap
	if swap then
		local w = WeaponRules.get(Config, h.weapon or 0)
		local swapText = if kit.weapon
			then "POWER"
			else string.upper(string.split(if w then w.name else "WEAPON", " ")[1])
		-- the swap shows what a tap takes up: the power's fist, or the carried weapon's silhouette
		-- (gaps152, nate: "i dont see how to switch to weapon on mobile") the icon wears its word as a caption
		if kit.weapon then
			showIcon(swap, "action", "Power", swapText, "POWERS")
		else
			showIcon(swap, "weapon", h.weapon or 0, swapText, "WEAPON")
		end
		swap.button.Visible = WeaponRules.skillId(Config, h.weapon or 0, "M1") ~= nil
		powerWord = if kit.weapon then "MOVES" else "POWER"
		if powerBtn and not wheelOpen then
			powerBtn.Text = powerWord
		end
	end
end

local BUFF_NAMES = {
	shield = "SHIELD",
	mitigation = "BRACE",
	attackSpeed = "FAST",
	power = "MIGHT",
	speed = "SPEED",
	parry = "PARRY",
	resist = "RESIST",
}
local function refreshBuffs()
	for _, c in buffRow:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	for kind, label in BUFF_NAMES do
		if State.buff(kind) > 0 then
			local t = Kit.label({
				Text = label,
				Size = UDim2.fromOffset(56, 20),
				BackgroundTransparency = 0.2,
				BackgroundColor3 = Kit.color.night,
				TextColor3 = Kit.color.gold,
				Font = Kit.bodyFont,
				maxText = 12,
			})
			Kit.round(t, 6)
			t.Parent = buffRow
		end
	end
end

applyDevice = function(device: string)
	local touch = device == "touch"
	local pad = device == "gamepad"
	for action, entry in buttons do
		-- key names for keyboards, button names for controllers (none for touch)
		local hint = if pad then InputController.padHints[action] else InputController.hints[action]
		if pad and DOCK_ORDER[action] then
			hint = nil -- the top row is reached with VIEW; its VIEW+ hints are on SETTINGS > CONTROLLER (console lane)
		end
		entry.hint.Text = hint or ""
		entry.hint.Visible = not touch and hint ~= nil and entry.button:GetAttribute("InDrawer") ~= true
		entry.button.BackgroundTransparency = if touch then 0 else 0.15 -- comic: solid ink-lined buttons
	end
	-- the mouse aims, so the crosshair only shows for touch and gamepad aiming
	crosshair.Visible = device ~= "mouse"
	if keyMode ~= (device == "mouse") then
		keyMode = device == "mouse"
		layout()
	end
	Kit.setHudOpts({ touch = touch })
	Kit.padUi = pad -- an opened panel selects its first button for the D-pad (Kit.opening)
end

-- Story focus (the opening's first 3 minutes): only these verb buttons show and pulse, nothing else on the
-- HUD (spec: "The only words on screen are verb buttons"). nil shows the full HUD again.
local focus: { [string]: boolean }? = nil
local focusPulse = 0
function Hud.setFocus(actions: { string }?)
	if actions then
		local f = {}
		for _, a in actions do
			f[a] = true
		end
		focus = f
	else
		focus = nil
		for action, entry in buttons do
			entry.button.Visible = action ~= "Catch" -- Catch shows only when a story step asks for it
		end
	end
	for _, child in gui:GetChildren() do
		if child:IsA("GuiObject") and child.Name ~= "Cluster" and not buttons[child.Name] then
			child.Visible = focus == nil
		end
	end
	Kit.dockShown(focus == nil) -- the top row too
	if not focus then
		refreshInfo()
		applyDevice(InputController.device)
	end
end

function Hud.focused(): boolean
	return focus ~= nil
end

local function applyFocus()
	local f = focus
	if not f then
		return
	end
	local now = os.clock()
	local beat = now - focusPulse > 0.9
	if beat then
		focusPulse = now
	end
	for action, entry in buttons do
		local on = f[action] == true
		entry.button.Visible = on
		if on and beat then
			Kit.pulse(entry.button, 0.25)
		end
	end
end

Hud.OpenSettings = Signal.new() -- the gear button (SettingsMenu listens)

-- A button's cooldown sweep at f (0 to 1): a dark fill rising over the whole button, padding included
local function setSweep(entry: Entry, f: number)
	local sweep = entry.sweep
	if not sweep then
		return
	end
	local p = entry.pad
	local px = p.PaddingLeft.Offset + p.PaddingRight.Offset
	local py = p.PaddingTop.Offset + p.PaddingBottom.Offset
	sweep.Position = UDim2.new(0, -p.PaddingLeft.Offset, 1, p.PaddingBottom.Offset)
	sweep.Size = UDim2.new(1, px, f, if f > 0 then py * f else 0)
end

-- The status card's height: the Awakening meter's row only while it holds a charge
local cardFull = Vector2.new(250, 104)
local meterShown = false
local rageShown = false -- the Rage row (2026-11-21) adds one more row under the Awakening meter
local METER_ROW = 18
fitCard = function()
	local back = healthFill.Parent :: Frame
	local stam = statusCard:FindFirstChild("StaminaBar") :: Frame?
	for _, g in { meterBar, rageBar, renownBar, statusCard:FindFirstChild("StaminaBar"), walletText } do
		(g :: Instance):SetAttribute("BareOff", if bareCard then true else nil) -- (tests: kept off while bare)
	end
	if bareCard then
		-- gaps151: the bare phone screen: the health bar and LV under it, no paper card, no other rows
		statusCard.BackgroundTransparency = 1
		statusCard.Rotation = 0
		meterBar.Visible = false
		rageBar.Visible = false
		renownBar.Visible = false
		if stam then
			stam.Visible = false
		end
		back.Position = UDim2.fromOffset(0, 0)
		back.Size = UDim2.new(1, 0, 0, 14)
		infoText.Position = UDim2.fromOffset(2, 16)
		infoText.Size = UDim2.new(1, -4, 0, 14)
		infoText.TextColor3 = Kit.color.paper
		infoText.TextStrokeTransparency = 0
		statusCard.Size = UDim2.fromOffset(cardFull.X, cardFull.Y)
		return
	end
	statusCard.BackgroundTransparency = 0
	statusCard.Rotation = -U.ink.tilt * 0.7
	renownBar.Visible = true
	if stam then
		stam.Visible = true
	end
	back.Position = UDim2.fromOffset(8, 28)
	back.Size = UDim2.new(1, -16, 0, 16)
	infoText.Position = UDim2.fromOffset(8, 4)
	infoText.Size = UDim2.new(1, -16, 0, 20)
	infoText.TextColor3 = Kit.color.ink
	infoText.TextStrokeTransparency = 1
	meterBar.Visible = meterShown
	rageBar.Visible = rageShown
	local y = if meterShown then 82 else 82 - METER_ROW
	rageBar.Position = UDim2.fromOffset(8, y - 18 + METER_ROW)
	if rageShown then
		y += METER_ROW
	end
	renownBar.Position = UDim2.fromOffset(8, y)
	statusCard.Size = UDim2.fromOffset(cardFull.X, cardFull.Y + (y - 82))
end

---------------------------------------------------------------------------
-- gaps150, the phone's 4 buttons (nate, live 2026-12-20: "mobile is unplayable ... so much on my screen", then
-- "the after is still way too much, too many buttons"; picked "4 buttons, keep BLOCK"): on a phone the cluster is
-- ATTACK (Basic: tap to hit, hold to charge), MOVE (the Leap button: tap to leap, hold to sprint, double-tap to
-- fly), POWER (a wheel of the skills, Super, Awakening, gadget and weapon swap: slide and let go to cast, or tap
-- it open and tap a power) and BLOCK. The folded buttons keep working as they are: the wheel's ring is the real
-- buttons (cooldowns, icons, holds), moved into a hidden frame while it is shut. Off during the opening's verb
-- focus, on a tablet, a TV and with mouse or gamepad. Config.Ui.phone.merge.
---------------------------------------------------------------------------
local PM = U.phone.merge
-- (gaps152, nate: "i dont see how to switch to weapon on mobile") WEAPON (Swap) stays its own button, not in the wheel
local WHEEL = { "Skill1", "Skill2", "Skill3", "Skill4", "Super", "Awaken", "Gadget" }
local FOLD = { "Fly", "Boost" } -- DOWN stays: its moves (POUND, FLIP, DIVE, LET GO, flight's DOWN) pop up beside MOVE
local merged = false
local wheel: Frame? = nil -- the open wheel's ring (the folded powers)
local stash: Frame? = nil -- the folded move buttons
local powerAt = Vector2.zero -- POWER's centre (screen pixels)
local ringSize = 50
local mirror = 1 -- -1 while left-handed
-- gaps152 (nate: "didnt know that i had to double tap leap to fly"): a small tip over MOVE while you can fly and
-- have not yet flown with a double-tap this session
local moveTip: TextLabel
local flewByTap = false
local heldMove = false -- MOVE has been held once this session (the tip has done its job)
-- (gaps152, nate: "remember the weapons has a set of powers too") with the weapon out the wheel holds its moves,
-- and the button says so
local picked: string? = nil

-- A full-screen frame at the cluster's place (so a moved button keeps its offsets and its round shadow lines up)
local function overlay(name: string): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 1)
	f.Visible = false
	f.ZIndex = cluster.ZIndex + 2
	f.Parent = gui
	local ink = Instance.new("Folder")
	ink.Name = "Ink"
	ink.Parent = f
	return f
end

-- A cluster button (and its round shadow and starburst) into `to`, or back into the cluster
local function moveTo(action: string, to: Instance)
	local entry = if action ~= "Power" then buttons[action] else powerEntry
	if not entry then
		return
	end
	entry.button.Parent = to
	local toInk = to:FindFirstChild("Ink")
	for _, holder in { cluster, wheel, stash } do
		local ink = holder and holder:FindFirstChild("Ink")
		if ink and ink ~= toInk then
			for _, d in ink:GetChildren() do
				if string.sub(d.Name, 1, #action) == action and not buttons[d.Name] then
					local rest = string.sub(d.Name, #action + 1)
					if rest == "Shadow" or string.match(rest, "^Burst%d$") then
						d.Parent = toInk
					end
				end
			end
		end
	end
end

-- Shown powers in the ring round POWER: from down-left over the top to the right
local function placeRing(all: boolean?)
	local list = {}
	for _, action in WHEEL do
		local entry = buttons[action]
		if entry and (all or entry.button.Visible) then
			table.insert(list, entry)
		end
	end
	local n = #list
	local r = PM.ring * (ringSize / PM.ringButton)
	local from, to = math.rad(PM.arcFrom), math.rad(PM.arcTo)
	for i, entry in list do
		local t = if n == 1 then 0.5 else (i - 1) / (n - 1)
		local ang = from + (to - from) * t
		local b = entry.button
		b.AnchorPoint = Vector2.new(0.5, 0.5)
		b.Position = UDim2.fromOffset(
			math.floor(powerAt.X + mirror * math.cos(ang) * r + 0.5), -- left-handed: the ring mirrors
			math.floor(powerAt.Y + math.sin(ang) * r + 0.5)
		)
		b.Size = UDim2.fromOffset(ringSize, ringSize)
		entry.corner.CornerRadius = UDim.new(0, ringSize // 2)
		local py, px = math.floor(ringSize * 0.18), math.floor(ringSize * 0.1)
		entry.pad.PaddingTop = UDim.new(0, py)
		entry.pad.PaddingBottom = UDim.new(0, py)
		entry.pad.PaddingLeft = UDim.new(0, px)
		entry.pad.PaddingRight = UDim.new(0, px)
		entry.hint.Visible = false
	end
	return n
end

local function setWheel(open: boolean)
	if not wheel then
		return
	end
	wheelOpen = open and merged
	picked = nil
	if wheelOpen then
		placeRing()
	end
	wheel.Visible = wheelOpen
	if powerBtn then
		powerBtn.Text = if wheelOpen then "X" else powerWord
	end
end

-- The power the finger is over (a little past each button's edge), or nil
local function powerUnder(p: Vector2): string?
	local best, bestD = nil, ringSize * 0.75
	for _, action in WHEEL do
		local entry = buttons[action]
		if entry and entry.button.Visible and entry.button.Parent == wheel then
			local b = entry.button
			local c = b.AbsolutePosition + b.AbsoluteSize / 2
			local d = (c - p).Magnitude
			if d < bestD then
				best, bestD = action, d
			end
		end
	end
	return best
end

-- One quick press of an action (a cast from the wheel, a leap, flight on or off)
local function tap(action: string)
	InputController.set(action, true)
	task.delay(PM.tapHold, function()
		InputController.set(action, false)
	end)
end

local function markPicked(action: string?)
	if action == picked then
		return
	end
	picked = action
	for _, a in WHEEL do
		local entry = buttons[a]
		if entry then
			entry.charge.Enabled = a == action
			if a == action then
				entry.charge.Thickness = 4
				entry.charge.Color = Color3.new(1, 1, 1)
			end
		end
	end
end

-- POWER: a press opens the wheel (or shuts an open one); slide onto a power and let go to cast it
local powerTouch: InputObject? = nil
local powerOpened = false
pressHooks.Power = function(input: InputObject): boolean
	if not merged then
		return false
	end
	powerTouch = input
	ownedTouches[input] = true
	powerOpened = not wheelOpen
	if not wheelOpen then
		setWheel(true)
	end
	return true
end

-- MOVE (the Leap button): a tap leaps, a hold sprints (or holds the leap where there is no sprint), a second tap
-- right after a leap turns flight on or off
local moveTouch: InputObject? = nil
local moveAt = 0
local lastLeap = -math.huge
local moveHeld: string? = nil
local moveDouble = false
pressHooks.Leap = function(input: InputObject): boolean
	if not merged then
		return false
	end
	moveTouch = input
	ownedTouches[input] = true
	local now = os.clock()
	moveAt = now
	moveHeld = nil
	moveDouble = now - lastLeap < PM.doubleTap and MoveController.labels().fly ~= nil
	if moveDouble then
		lastLeap = -math.huge
		flewByTap = true -- (gaps152) the tip has done its job
		tap("Fly")
		return true
	end
	task.delay(PM.holdAfter, function()
		if moveTouch == input and moveAt == now and not moveHeld then
			-- (the mobility rework, 2026-12-25) MOVE held is the one button to go fast: the pick's own way (a swinger
			-- swings: let go to release), and its drag turns the camera like every other held travel button
			local hold = MoveController.travelHold()
			heldMove = true
			moveHeld = hold
			InputController.set(hold, true)
			InputController.holdTouch(input, hold, true)
		end
	end)
	return true
end

local UIS = game:GetService("UserInputService")
-- a quick flick of the thumb holding a swing pulls the line (up: height; sideways: speed; down: zips up the line)
local flickFrom, flickAt = Vector2.zero, 0
UIS.TouchMoved:Connect(function(input: InputObject)
	if input == moveTouch and moveHeld == "Fly" then
		local p = Vector2.new(input.Position.X, input.Position.Y)
		local now = os.clock()
		if now - flickAt > PM.flick.time then
			flickFrom, flickAt = p, now
		elseif now >= flickAt and (p - flickFrom).Magnitude >= PM.flick.px then
			local d = p - flickFrom
			flickFrom, flickAt = p, now + PM.flick.gap
			if d.Y > math.abs(d.X) then
				tap("Leap") -- down: up the line itself (the zip, and the slingshot off a roof edge)
			else
				MoveController.pullLine(-d.Y > math.abs(d.X))
			end
		end
	end
	if input == powerTouch and wheelOpen then
		markPicked(powerUnder(Vector2.new(input.Position.X, input.Position.Y)))
	end
end)
UIS.TouchEnded:Connect(function(input: InputObject)
	ownedTouches[input] = nil
	if input == powerTouch then
		powerTouch = nil
		local cast = picked
		if cast then
			markPicked(nil)
			tap(cast)
			setWheel(false)
		elseif not powerOpened then
			setWheel(false) -- a tap on an open wheel's POWER shuts it
		end
	elseif input == moveTouch then
		moveTouch = nil
		if moveHeld then
			InputController.set(moveHeld, false)
			moveHeld = nil
		elseif not moveDouble then
			tap("Leap")
			lastLeap = os.clock()
		end
	end
end)
-- a power tapped in the open wheel casts as its own button does, then the wheel shuts
InputController.Released:Connect(function(action: string)
	if wheelOpen and table.find(WHEEL, action) and picked == nil then
		setWheel(false)
	end
end)

-- On or off for this screen and device; the folded buttons move into their frames (or back)
local function applyMerge()
	local a = Kit.area()
	local want = PM.on
		and InputController.device == "touch"
		and not Kit.tenFoot
		and focus == nil
		and TouchLayout.compact(Config, a.X, a.Y)
	if want == merged and wheel then
		return
	end
	if not wheel then
		wheel = overlay("PowerWheel")
		stash = overlay("FoldedMoves")
		moveTip = Kit.label({
			Name = "MoveTip",
			Text = PM.tip,
			AnchorPoint = Vector2.new(0.5, 1),
			Size = UDim2.fromOffset(PM.tipW, 18),
			BackgroundColor3 = Kit.color.paper,
			BackgroundTransparency = 0,
			TextColor3 = Kit.color.ink,
			Font = Kit.bodyFont,
			Visible = false,
			maxText = 12,
		})
		Kit.round(moveTip, 9)
		moveTip.Parent = gui
	end
	merged = want
	moveTip:SetAttribute("BareOff", if merged then nil else true) -- (tests: off unless the 4 buttons are on)
	Kit.setHudOpts({ bare = merged and U.phone.bare.on or nil }) -- gaps151: the bare corner goes with the 4 buttons
	for _, action in WHEEL do
		moveTo(action, if merged then wheel :: Frame else cluster)
	end
	for _, action in FOLD do
		moveTo(action, if merged then stash :: Frame else cluster)
	end
	setWheel(false)
	if powerBtn then
		powerBtn.Visible = merged
		moveTo("Power", if merged then cluster else stash :: Frame) -- off the cluster's layout when not in use
	end
	if not merged then
		for _, action in WHEEL do
			local entry = buttons[action]
			if entry then
				entry.charge.Enabled = false
			end
		end
	end
end

-- Place every action button and the display parts for this screen (Shared.TouchLayout): on rotation, a
-- resize, the device changing, left-handed and the Button size setting
layout = function()
	if not cluster then
		return
	end
	local a = Kit.area()
	local opts = Kit.hudOptions()
	opts.present = { Block = buttons.Block ~= nil }
	applyMerge()
	local placed = TouchLayout.cluster(Config, a.X, a.Y, opts :: any)
	if merged and placed.Basic then
		-- gaps150: the phone's 4 buttons, placed from the Basic slot at the cluster's scale (the rest are folded)
		local k = placed.Basic.size / TouchLayout.SLOTS.Basic.d
		mirror = if opts.leftHanded then -1 else 1
		local bx = placed.Basic.x - mirror * (PM.basic - TouchLayout.SLOTS.Basic.d) / 2 * k
		local by = placed.Basic.y - (PM.basic - TouchLayout.SLOTS.Basic.d) / 2 * k
		local function at(spot: { x: number, y: number, d: number }): any
			return { x = bx + mirror * spot.x * k, y = by + spot.y * k, size = spot.d * k }
		end
		placed.Basic = { x = bx, y = by, size = PM.basic * k }
		placed.Leap = at(PM.move)
		if placed.Block then
			placed.Block = at(PM.block)
		end
		placed.Power = at(PM.power)
		if placed.Lock then
			placed.Lock = at(PM.lock) -- shown only while locked on
		end
		if placed.Down then
			placed.Down = at(PM.down) -- shown only while a down move is there
		end
		if placed.Swap then
			placed.Swap = at(PM.swap) -- gaps152: shown while a weapon is carried
		end
		local mv = at(PM.move)
		moveTip.Position = UDim2.fromOffset(math.floor(mv.x + 0.5), math.floor(mv.y - mv.size / 2 - 4))
		powerAt = Vector2.new(placed.Power.x, placed.Power.y)
		ringSize = math.max(math.floor(PM.ringButton * k + 0.5), U.phone.minPrimary)
		-- the folded buttons wait on screen in their hidden frames: the ring's spots, and MOVE's for the moves
		placeRing(true)
		local mv = placed.Leap
		for _, action in FOLD do
			local entry = buttons[action]
			if entry then
				entry.button.Position = UDim2.fromOffset(math.floor(mv.x + 0.5), math.floor(mv.y + 0.5))
				entry.button.Size = UDim2.fromOffset(math.floor(mv.size), math.floor(mv.size))
				entry.hint.Visible = false
			end
		end
	end
	if not merged and powerBtn and placed.Super then
		-- folded away: it waits (hidden) on the Super's spot
		powerBtn.Position =
			UDim2.fromOffset(math.floor(placed.Super.x + 0.5), math.floor(placed.Super.y + 0.5))
		powerBtn.Size = UDim2.fromOffset(math.floor(placed.Super.size), math.floor(placed.Super.size))
	end
	if keyMode and placed.Block and placed.Leap then
		-- mouse and keyboard: no movement column (the key line), so the shield closes up beside the skills
		placed.Block = { x = placed.Leap.x, y = placed.Leap.y, size = placed.Block.size }
	end
	cluster.AnchorPoint = Vector2.zero
	cluster.Position = UDim2.new()
	cluster.Size = UDim2.fromScale(1, 1)
	for action, p in placed do
		local entry = if action ~= "Power" then buttons[action] else powerEntry
		if entry and entry.button.Parent == cluster then
			local size = math.floor(p.size + 0.5)
			local b = entry.button
			b.AnchorPoint = Vector2.new(0.5, 0.5)
			b.Position = UDim2.fromOffset(math.floor(p.x + 0.5), math.floor(p.y + 0.5))
			b.Size = UDim2.fromOffset(size, size)
			entry.corner.CornerRadius = UDim.new(0, size // 2)
			local py, px = math.floor(size * 0.18), math.floor(size * 0.1)
			entry.pad.PaddingTop = UDim.new(0, py)
			entry.pad.PaddingBottom = UDim.new(0, py)
			entry.pad.PaddingLeft = UDim.new(0, px)
			entry.pad.PaddingRight = UDim.new(0, px)
			local sweepCorner = entry.sweep and entry.sweep:FindFirstChildOfClass("UICorner")
			if sweepCorner then
				sweepCorner.CornerRadius = UDim.new(0, size // 2)
			end
			setSweep(entry, 0)
			-- the key or pad hint sits in the top padding (below the button it would land on the next one)
			entry.hint.Position = UDim2.fromOffset(0, -py + 1)
			entry.hint.Size = UDim2.new(1, 0, 0, math.floor((py + 3) * TV)) -- (a TV: taller, console lane)
			entry.hint.ZIndex = b.ZIndex + 1
		end
	end
	-- the stamina dots ring the Boost button
	local boost = buttons.Boost
	if boost then
		local r = boost.button.Size.X.Offset / 2 + TouchLayout.RING * 0.8
		local n = #staminaDots
		for i, d in staminaDots do
			local ang = (i - 1) / n * math.pi * 2 - math.pi / 2
			d.Position = UDim2.new(0.5, math.cos(ang) * r, 0.5, math.sin(ang) * r)
		end
	end
	-- the display parts and the top row's span
	local hb = Kit.hudBoxes()
	statusCard.Position = UDim2.fromOffset(hb.status.x, hb.status.y)
	local wasW = cardFull.X
	cardFull = Vector2.new(hb.status.w, hb.status.h)
	local wasBare = bareCard
	bareCard = hb.bare == true
	fitCard()
	if cardFull.X ~= wasW or bareCard ~= wasBare then
		refreshInfo() -- (Lane C) the renown line's words follow the card's width
	end
	buffRow.Position = UDim2.fromOffset(hb.buffs.x, hb.buffs.y)
	buffRow.Size = UDim2.fromOffset(hb.buffs.w, hb.buffs.h)
	walletText.AnchorPoint = Vector2.zero
	walletText.Position = UDim2.fromOffset(hb.wallet.x, hb.wallet.y)
	walletText.Size = UDim2.fromOffset(hb.wallet.w, hb.wallet.h)
	walletText.TextXAlignment = if hb.compact then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	walletText.Visible = hb.wallet.h > 0 -- gaps151: the bare phone screen's Credits are in MENU's screens
	Kit.dockSpan(hb.dockLo, hb.dockHi, hb.dockFromLo)
	-- (polish pass 12) the left-handed and one-hand stick's zone, under the buttons
	if stickPad then
		local mode = InputController.stickMode
		local z = TouchLayout.stickZone(a.X, a.Y, mode)
		stickPad.Position = UDim2.fromOffset(math.floor(z.x), math.floor(z.y))
		stickPad.Size = UDim2.fromOffset(math.ceil(z.w), math.ceil(z.h))
		stickPad.Visible = InputController.device == "touch" and mode ~= "default"
	end
end
Hud.layout = layout

-- Left-handed layout (spec: "left-handed mirror"): the action cluster moves to the bottom left, every
-- button mirrored, so the right thumb gets the move stick (InputController.setStick); on a phone the
-- status corner moves right (TouchLayout.hud)
function Hud.setLeftHanded(on: boolean)
	if on == mirrored then
		return
	end
	mirrored = on
	Kit.setHudOpts({ leftHanded = on })
end

-- The right-side move stick's ring (left-handed and one-hand modes)
local function drawStick()
	local origin, vec = InputController.stickState()
	stickRing.Visible = origin ~= nil
	if origin then
		-- (polish pass 12) the touch is in screen space; the HUD sits inside the notch insets (CoreUISafeInsets), so
		-- the ring is drawn at the touch less the HUD's own offset (it sat a notch's width, 47 px, off the thumb)
		local at = origin - gui.AbsolutePosition
		stickRing.Position = UDim2.fromOffset(at.X, at.Y)
		stickKnob.Position = UDim2.new(0.5 + vec.X * 0.5, 0, 0.5 + vec.Y * 0.5, 0)
	end
end

function Hud.init()
	gui = Kit.screen("Hud", 1)
	local stamFill = buildTopLeft()
	buildCrosshair()
	buildCluster()
	keyLine = Kit.label({
		Name = "KeyLine",
		Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Size = UDim2.fromOffset(460, 18),
		Position = UDim2.new(1, -U.safe, 1, -6),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0.2,
		Font = Kit.bodyFont,
		Visible = false,
		maxText = 13,
	})
	keyLine.Parent = gui
	stickRing = Kit.frame({
		Name = "StickRing",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(140, 140),
		BackgroundColor3 = Kit.color.paper,
		BackgroundTransparency = 0.75,
		Visible = false,
	})
	Kit.round(stickRing, 70)
	stickRing.Parent = gui
	stickKnob = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(56, 56),
		BackgroundColor3 = Kit.color.gold,
		BackgroundTransparency = 0.2,
	})
	Kit.round(stickKnob, 28)
	stickKnob.Parent = stickRing
	-- (polish pass 12) the left-handed and one-hand modes' own stick: an Active see-through pad over its zone, under the
	-- action buttons, so its touches are taken (Roblox's camera turned with every push of the right-side stick, since
	-- only Roblox's own stick's touches are left out of the camera's drag). InputController.onStickPad reads it.
	stickPad = Instance.new("Frame")
	stickPad.Name = "StickPad"
	stickPad.BackgroundTransparency = 1
	stickPad.BorderSizePixel = 0
	stickPad.Active = true
	stickPad.ZIndex = 0
	stickPad.Visible = false
	stickPad.Parent = cluster
	InputController.stickPad = stickPad
	InputController.StickChanged:Connect(function()
		layout()
	end)
	RunService.RenderStepped:Connect(FrameProf.wrap("Hud", drawStick))
	refreshInfo()
	applyDevice(InputController.device)
	layout()
	Kit.LayoutChanged:Connect(layout)
	-- console (EL 890): the pad's B goes back and LB / RB change tabs in a screen, the selection stays inside the
	-- screen it is in, and the hints swap to PlayStation glyphs when that pad is in use
	InputController.menuBack = Kit.back
	InputController.menuTab = Kit.tab
	Kit.padTrap()
	InputController.PadChanged:Connect(function()
		applyDevice(InputController.device)
	end)
	InputController.Pressed:Connect(function(action)
		if action == "Menu" then
			-- gamepad Select: into the top row (and its drawer) for the D-pad, or back out
			local modal = Kit.modalButton() -- the main menu or the creator is up: Select goes into it
			if GuiService.SelectedObject and not modal then
				GuiService.SelectedObject = nil
				Kit.dockDrawer(false)
			elseif modal then
				if not GuiService.SelectedObject then
					GuiService.SelectedObject = modal
				end
			elseif not focus then
				GuiService.SelectedObject = Kit.dockSelect()
			end
		end
	end)
	State.Changed:Connect(refreshInfo)
	State.StatusChanged:Connect(refreshBuffs)
	local function refreshWallet()
		local c = State.profile.currency or { credits = 0, banked = 0, dust = 0 }
		walletText.Text =
			string.format("CREDITS %s   DUST %s", Kit.comma(c.credits + c.banked), Kit.comma(c.dust))
	end
	State.ProfileChanged:Connect(refreshWallet)
	refreshWallet()
	local lastFull = false
	InputController.DeviceChanged:Connect(function(d: string)
		applyDevice(d)
		layout()
	end)
	CombatClient.HitConfirm:Connect(function(crit)
		local scale = crosshair:FindFirstChildOfClass("UIScale") :: UIScale
		scale.Scale = if crit then 1.8 else 1.4
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 1 }):Play()
	end)
	local low = rgb(U.colors.healthLow)
	local ok = rgb(U.colors.health)
	-- (Lane B, after polish pass 28) a swap pressed through a wind-up or the 0.25 s swap gap waits: the swap button's
	-- own charge ring (never a charge there) pulses gold until it goes, so the tap reads as taken
	RunService.RenderStepped:Connect(FrameProf.wrap("Hud", function()
		local swapEntry = buttons.Swap
		if swapEntry then
			local queued = CombatClient.swapQueued()
			swapEntry.charge.Enabled = queued
			if queued then
				swapEntry.charge.Color = Kit.color.gold
				swapEntry.charge.Thickness = 3 + 2 * math.abs(math.sin(os.clock() * math.pi * 4))
			end
		end
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hum then
			local frac = math.clamp(hum.Health / math.max(1, hum.MaxHealth), 0, 1)
			healthFill.Size = UDim2.fromScale(frac, 1)
			healthFill.BackgroundColor3 = if frac < 0.3 then low else ok
			healthText.Text = string.format("%d / %d", math.ceil(hum.Health), hum.MaxHealth)
		end
		local stam = MoveController.stamina / Config.Move.stamina.max
		stamFill.Size = UDim2.fromScale(stam, 1)
		local lit = math.floor(stam * #staminaDots + 0.5)
		for i, d in staminaDots do
			d.BackgroundTransparency = if i <= lit then 0 else 0.8
		end
		-- shield on the health bar
		local shield = State.buff("shield")
		local maxH = math.max(1, State.hero.maxHealth or 1)
		shieldFill.Size = UDim2.fromScale(math.clamp(shield / maxH, 0, 1), 0.4)
		-- Awakening meter and button
		local st = State.status
		local awake = State.awakened()
		local maxM = Config.Abilities.awakening.max
		if awake then
			local left = st.awakeUntil - os.clock()
			meterFill.Size = UDim2.fromScale(math.clamp(left / Config.Abilities.awakening.duration, 0, 1), 1)
			meterText.Text = string.format("AWAKENED %d", math.ceil(left))
		else
			meterFill.Size = UDim2.fromScale(math.clamp(st.meter / maxM, 0, 1), 1)
			-- (Lane B, after nate's 2026-11-27 call: Awakening every 2-3 minutes, max 250) the slower fill shows its share
			meterText.Text = if st.meter >= maxM
				then "AWAKENING READY"
				else string.format("AWAKENING %d%%", math.floor(math.clamp(st.meter / maxM, 0, 1) * 100))
		end
		-- the meter shows once it holds any charge; empty, the card closes up over it
		local meterOn = awake or st.meter > 0
		-- the Rage row: its fill, its words, and a hot pulse when full
		local rage = player:GetAttribute("Rage")
		local rageOn = typeof(rage) == "number" and rage > 0
		if rageOn then
			local fullR = RageRules.isFull(Config, rage)
			rageFill.Size = UDim2.fromScale(RageRules.share(Config, rage), 1)
			rageFill.BackgroundColor3 = if fullR
				then Color3.fromRGB(195, 94, 63)
					:Lerp(Color3.fromRGB(214, 180, 94), (math.sin(os.clock() * 9) + 1) * 0.5)
				else Color3.fromRGB(195, 94, 63)
			rageText.Text = RageRules.label(Config, rage)
		end
		if meterOn ~= meterShown or rageOn ~= rageShown then
			meterShown = meterOn
			rageShown = rageOn
			fitCard()
		end
		-- (polish pass 17) hidden while Downed: the server refuses an Awakening then, so the button pulsed for nothing
		local full = st.meter >= maxM and not awake and player:GetAttribute("Downed") ~= true
		buttons.Awaken.button.Visible = full
		if full and not lastFull then
			Kit.pulse(buttons.Awaken.button, 0.3)
		end
		lastFull = full
		updateSuperExtras()
		-- cooldown sweeps
		local kit = State.kit()
		local skills = kit.skills
		for action, id in
			{
				Basic = kit.basic,
				Skill1 = skills[1],
				Skill2 = skills[2],
				Skill3 = skills[3],
				Skill4 = skills[4],
				Super = kit.super,
			}
		do
			local entry = buttons[action]
			if entry and entry.sweep and id then
				local f = CombatClient.cooldownFraction(id)
				setSweep(entry, f)
				-- whole seconds left, shown from 1 s up (a basic's short cooldown stays a sweep)
				local left = if f > 0 then CombatClient.cooldownLeft(id) else 0
				entry.cooldown.Text = if left >= 1 then tostring(math.ceil(left)) else ""
				-- the charge ring while held (chargeable damaging skills only). (polish pass 12) It is the real hold's
				-- level (CombatClient.holdState): a charge-up power fills over its own charge.max (the ring went white at
				-- the plain 1.2 s while the power still charged), and a key held on a cooldown charges nothing
				local row = A[id]
				local heldNow, heldLevel = CombatClient.holdState()
				local level = if heldNow == id and row and ChargeRules.chargeable(row) then heldLevel else 0
				entry.charge.Enabled = level > 0
				entry.charge.Thickness = 2 + 4 * level
				entry.charge.Color = if level >= 1 then Color3.new(1, 1, 1) else Kit.color.gold
			elseif entry then
				entry.cooldown.Text = ""
				entry.charge.Enabled = false
			end
		end
		local gadget = buttons.Gadget
		if gadget and gadget.sweep then
			setSweep(gadget, GadgetClient.fraction())
		end
		local leap = buttons.Leap
		if leap and leap.sweep then
			setSweep(leap, 1 - MoveController.leapReady())
		end
		-- the movement buttons follow the hero's mobility and what they are doing (MoveController.labels)
		local labels = MoveController.labels()
		-- mouse and keyboard: the movement keys are one key line, not round buttons (the declutter pass)
		local keys = keyMode and focus == nil
		buttons.Fly.button.Visible = labels.fly ~= nil and not keys
		moveButton("Fly", "mobility", State.hero.mobility or "flight", labels.fly or "FLY")
		buttons.Boost.button.Visible = labels.boost ~= nil and not keys
		moveButton("Boost", "moveKey", "Boost", labels.boost or "BOOST")
		buttons.Down.button.Visible = labels.down ~= nil and not keys
		moveButton("Down", "moveKey", "Down", labels.down or "DOWN")
		moveButton("Leap", "moveKey", "Leap", labels.leap)
		buttons.Leap.button.Visible = not keys
		keyLine.Visible = keys
		if keys then
			local parts = {}
			for _, action in U.dock.keyLine do
				local label = (labels :: any)[string.lower(action)]
				local key = InputController.hints[action]
				if label and key then
					table.insert(parts, string.upper(key) .. " " .. label)
				end
			end
			local text = table.concat(parts, "   ")
			if keyLine.Text ~= text then
				keyLine.Text = text
			end
		end
		-- H1: the Guard ring, and the shield button lit while blocking
		local g = BlockClient.guard()
		local litG = math.floor(g * #guardDots + 0.5)
		local broken = BlockClient.broken()
		for i, d in guardDots do
			d.BackgroundTransparency = if i <= litG then 0 else 0.8
			d.BackgroundColor3 = if broken
				then Color3.fromRGB(204, 133, 84)
				else Color3.fromRGB(148, 181, 212)
		end
		-- H2: the charge ring fills on the held skill's button (charge-up powers fill gold, others blue)
		local heldId, level, charges = CombatClient.holdState()
		for _, action in SLOT_ACTIONS do
			local entry = buttons[action]
			if entry then
				local fill = entry.button:FindFirstChild("ChargeFill") :: Frame?
				local on = heldId ~= nil
					and charges
					and skills[table.find(SLOT_ACTIONS, action) or 0] == heldId
				if on and not fill then
					local f = Instance.new("Frame")
					f.Name = "ChargeFill"
					f.BorderSizePixel = 0
					f.AnchorPoint = Vector2.new(0, 1)
					f.Position = UDim2.new(0, -6, 1, 10)
					f.BackgroundTransparency = 0.35
					f.ZIndex = 3
					f.Parent = entry.button
					Kit.round(f, entry.button.Size.X.Offset // 2)
					fill = f
				end
				if fill then
					fill.Visible = on == true and level > 0
					if on then
						local row = heldId and A[heldId]
						local power = row ~= nil and row.charge ~= nil
						fill.Size = UDim2.new(1, 12, level, if level > 0 then 20 * level else 0)
						fill.BackgroundColor3 = if level >= 1
							then Color3.fromRGB(255, 255, 255)
							elseif power then Color3.fromRGB(216, 189, 109)
							else Color3.fromRGB(140, 177, 210)
					end
				end
			end
		end
		-- the heat meter (Searing Gaze, 2026-11-23; Config.Combat.sweep.heat): a bar up the side of its button that
		-- fills while the beam is on and cools after; past three quarters it turns red, and an overheat flashes it
		-- and reads HOT until the lockout ends (touch and keys alike: it sits on the skill's own button)
		local heat, locked = CombatClient.heatState()
		for i, action in SLOT_ACTIONS do
			local entry = buttons[action]
			local row = entry and skills[i] and A[skills[i]]
			local bar = entry and entry.button:FindFirstChild("HeatBar") :: Frame?
			local want = row ~= nil and row.sweep == "heat" and (heat > 0.01 or locked)
			if entry and want and not bar then
				local f = Instance.new("Frame")
				f.Name = "HeatBar"
				f.BorderSizePixel = 0
				f.AnchorPoint = Vector2.new(1, 1)
				f.Position = UDim2.new(0, -4, 1, 0)
				f.Size = UDim2.new(0, 8, 1, 0)
				f.BackgroundColor3 = Color3.fromRGB(40, 30, 30)
				f.BackgroundTransparency = 0.3
				f.ZIndex = 3
				Kit.round(f, 4)
				local fillBar = Instance.new("Frame")
				fillBar.Name = "Fill"
				fillBar.BorderSizePixel = 0
				fillBar.AnchorPoint = Vector2.new(0, 1)
				fillBar.Position = UDim2.fromScale(0, 1)
				fillBar.ZIndex = 4
				Kit.round(fillBar, 4)
				fillBar.Parent = f
				local tag = Instance.new("TextLabel")
				tag.Name = "Hot"
				tag.BackgroundTransparency = 1
				tag.AnchorPoint = Vector2.new(0.5, 1)
				tag.Position = UDim2.new(0.5, 0, 0, -2)
				tag.Size = UDim2.fromOffset(40, 14)
				tag.Font = Enum.Font.GothamBlack
				tag.TextScaled = true
				tag.Text = "HOT"
				tag.TextColor3 = Color3.fromRGB(193, 86, 68)
				tag.ZIndex = 5
				tag.Parent = f
				f.Parent = entry.button
				bar = f
			end
			if bar then
				bar.Visible = want
				local fillBar = bar:FindFirstChild("Fill") :: Frame?
				local tag = bar:FindFirstChild("Hot") :: TextLabel?
				if fillBar then
					fillBar.Size = UDim2.fromScale(1, math.clamp(heat, 0, 1))
					local flash = locked and (os.clock() * 6) % 2 < 1
					fillBar.BackgroundColor3 = if flash
						then Color3.fromRGB(255, 255, 255)
						elseif locked or heat > 0.75 then Color3.fromRGB(189, 70, 58)
						else Color3.fromRGB(207, 149, 81)
				end
				if tag then
					tag.Visible = locked
				end
			end
		end
		-- lock-on: the LOCK button while the setting is on (PC uses middle mouse and Tab), lit while locked
		local lockBtn = buttons.Lock
		if lockBtn then
			-- gaps149 (nate: "so much on my screen"): a phone keeps LOCK off until a lock is on (the fight's auto
			-- lock takes targets), so the button only shows to let one go
			local a = Kit.area()
			local phone = TouchLayout.compact(Config, a.X, a.Y)
			lockBtn.button.Visible = LockClient.hardOn and not keys and (not phone or LockClient.locked())
			lockBtn.button.BackgroundColor3 = if LockClient.locked()
				then Color3.fromRGB(192, 79, 72)
				else Color3.fromRGB(210, 152, 139)
		end
		local blockBtn = buttons.Block
		if blockBtn then
			local blocking = BlockClient.blocking()
			blockBtn.button.BackgroundColor3 = if blocking
				then Color3.fromRGB(188, 209, 221)
				else Color3.fromRGB(116, 158, 204)
			local icon = blockBtn.button:FindFirstChild("Icon") :: ImageLabel?
			if icon then
				icon.ImageTransparency = if blocking then 0.4 else 0 -- lit: the pale fill shows through
			end
		end
		-- gaps150: the phone's 4 buttons follow the device, the screen and the opening's focus
		local wasMerged = merged
		applyMerge()
		if merged ~= wasMerged then
			layout()
		end
		if moveTip then
			-- (2026-12-25) or, for a pick with a hold of its own, that hold until it has been used once
			local pick = State.hero.mobility or "flight"
			local tip = PM.tips[pick]
			local flies = labels.fly == "FLY"
			moveTip.Visible = merged
				and ((flies and not flewByTap) or (not flies and tip ~= nil and not heldMove))
			local words = if flies or not tip then PM.tip else tip
			if moveTip.Text ~= words then
				moveTip.Text = words
			end
			moveTip:SetAttribute("BareOff", if merged then nil else true) -- (tests: off unless the 4 buttons are on)
		end
		applyFocus()
	end))
end

return Hud
