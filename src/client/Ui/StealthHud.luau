--!strict
-- StealthHud: the stealth HUD (2026-11-21, Config.Stealth; nate: "keep mobile players in mind": every action has a
-- touch button, readable at phone sizes).
-- * The eye meter (top centre, under the top row) while you sneak, are cloaked or are on a quiet route: an eye that
--   is shut (HIDDEN), half open and gold (WATCHED: a robot is suspicious) or wide open and red (SEEN!), a bar of the
--   highest suspicion on you, IN SHADOW when shade hides you, the cloak's time or cooldown for a Rogue, and the
--   quiet route's line (optional) or SPOTTED.
-- * The takedown prompt: a comic tag over the robot ("B TAKEDOWN", "X TAKEDOWN" on a gamepad) and on touch a big
--   TAKEDOWN button beside the action cluster.
-- * Touch: SNEAK (STAND while sneaking) and, for a Rogue, CLOAK just above the cluster's inner corner (thumb reach,
--   clear of the move stick, the top row and the tracker), placed from TouchLayout like the cluster itself.
-- * The first-time hint (once a session, no tutorial): the first unaware robot near you in view gets a card saying
--   it has not seen you, how to sneak and how to take it down, in this device's own keys.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local TouchLayout = require(Shared:WaitForChild("TouchLayout"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local Kit = require(script.Parent.Kit)
local GuideHud = require(script.Parent.GuideHud)
local Controllers = script.Parent.Parent.Controllers
local StealthClient = require(Controllers.StealthClient)
local InputController = require(Controllers.InputController)
local EnemyRenderer = require(Controllers.EnemyRenderer)
local MoveController = require(Controllers.MoveController)
local StoryClient = require(Controllers.StoryClient)

local StealthHud = {}

local S = Config.Stealth
local U = Config.Ui
local PATROL = 1
local SUS = 128
local player = Players.LocalPlayer

local GOLD = Color3.fromRGB(215, 184, 102)
local RED = Color3.fromRGB(194, 85, 85)
local HAZE = Color3.fromRGB(148, 181, 212)

local gui: ScreenGui
local meter: Frame
local eye: Frame
local pupil: Frame
local lid: Frame
local stateText: TextLabel
local fill: Frame
local shadeTag: TextLabel
local cloakTag: TextLabel
local routeText: TextLabel
local hint: Frame
local hintBody: TextLabel
local sneakButton: TextButton
local cloakButton: TextButton
local takedownButton: TextButton
local tag: BillboardGui
local tagText: TextLabel

local hintShown = false
local meterOn = false
local meterScale: UIScale
local spottedUntil = 0
local lastQr = 0
-- (Lane B, after polish pass 35) a refused takedown says why on its robot's tag for a moment (StealthEvent
-- "refused"; the cooldown is not shown, the prompt already waits it out)
local REFUSED = {
	aware = "IT SEES YOU!",
	far = "GET CLOSER",
	front = "GET BEHIND IT",
	boss = "TOO BIG!",
	busy = "NOT NOW",
	gone = "IT'S GONE",
}
local refused: { id: number?, why: string, until_: number }? = nil
-- (Lane B, after polish pass 35) the grace window: a "?" raised from unaware gives the hero
-- Config.Stealth.awareness.grace s before it can alert; the meter reads HIDE NOW! for it
local watchedAt = -math.huge
local lastA = 0

local function keyOf(action: string): string
	local dev = InputController.device
	if dev == "gamepad" then
		return InputController.padHints[action] or "?"
	end
	return InputController.hints[action] or "?"
end

local function build()
	gui = Kit.screen("Stealth", 8)
	-- the meter
	meter = Kit.frame({
		Name = "StealthMeter",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(220, 74),
		BackgroundColor3 = Kit.color.night,
		BackgroundTransparency = 0.15,
		Visible = false,
	})
	meter.Parent = gui
	meterScale = Instance.new("UIScale")
	meterScale.Parent = meter
	eye = Kit.frame({
		Name = "Eye",
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(52, 30),
		BackgroundColor3 = Kit.color.paper,
		ink = false,
	})
	Kit.round(eye, 15)
	eye.ClipsDescendants = true
	eye.Parent = meter
	pupil = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = Kit.color.ink,
		ink = false,
	})
	Kit.round(pupil, 8)
	pupil.Parent = eye
	lid = Kit.frame({
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(67, 74, 97),
		round = false,
	})
	lid.Parent = eye
	stateText = Kit.label({
		Position = UDim2.fromOffset(74, 8),
		Size = UDim2.fromOffset(136, 26),
		Text = "HIDDEN",
		TextColor3 = Kit.color.paper,
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 26,
	})
	stateText.Parent = meter
	local bar = Kit.frame({
		Position = UDim2.fromOffset(12, 50),
		Size = UDim2.fromOffset(196, 8),
		BackgroundColor3 = Color3.fromRGB(20, 26, 44),
		ink = false,
	})
	bar.Parent = meter
	fill = Kit.frame({ Size = UDim2.fromScale(0, 1), BackgroundColor3 = GOLD, ink = false })
	fill.Parent = bar
	shadeTag = Kit.label({
		Position = UDim2.fromOffset(74, 32),
		Size = UDim2.fromOffset(70, 16),
		Text = "IN SHADOW",
		TextColor3 = HAZE,
		TextXAlignment = Enum.TextXAlignment.Left,
		maxText = 16,
		Visible = false,
	})
	shadeTag.Parent = meter
	cloakTag = Kit.label({
		Position = UDim2.fromOffset(140, 32),
		Size = UDim2.fromOffset(70, 16),
		Text = "",
		TextColor3 = HAZE,
		TextXAlignment = Enum.TextXAlignment.Right,
		maxText = 16,
		Visible = false,
	})
	cloakTag.Parent = meter
	routeText = Kit.label({
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 6),
		Size = UDim2.fromOffset(320, 22),
		Text = "",
		TextColor3 = HAZE,
		maxText = 20,
		Visible = false,
	})
	routeText.Parent = meter
	-- the first-time hint
	hint = Kit.frame({
		Name = "StealthHint",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(340, 78),
		BackgroundColor3 = Kit.color.paper,
		Visible = false,
	})
	hint.Parent = gui
	local title = Kit.label({
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.new(1, -24, 0, 28),
		Text = "IT HASN'T SEEN YOU",
		TextColor3 = Kit.color.ink,
		maxText = 26,
	})
	title.Parent = hint
	hintBody = Kit.label({
		Position = UDim2.fromOffset(12, 38),
		Size = UDim2.new(1, -24, 0, 32),
		Text = "",
		Font = Kit.bodyFont,
		TextColor3 = Kit.color.ink,
		TextWrapped = true,
		maxText = 16,
	})
	hintBody.Parent = hint
	-- touch buttons
	sneakButton = Kit.button({
		Name = "SneakButton",
		Text = "SNEAK",
		BackgroundColor3 = Color3.fromRGB(105, 118, 160),
		Size = UDim2.fromOffset(U.touchTarget, U.touchTarget),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		maxText = 16,
		onDown = true,
	}, function()
		StealthClient.toggle()
	end)
	Kit.round(sneakButton, U.touchTarget)
	sneakButton.Parent = gui
	cloakButton = Kit.button({
		Name = "CloakButton",
		Text = "CLOAK",
		BackgroundColor3 = HAZE,
		Size = UDim2.fromOffset(U.touchTarget, U.touchTarget),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		maxText = 16,
		onDown = true,
	}, function()
		StealthClient.cloak()
	end)
	Kit.round(cloakButton, U.touchTarget)
	cloakButton.Parent = gui
	takedownButton = Kit.button({
		Name = "TakedownButton",
		Text = "TAKEDOWN",
		BackgroundColor3 = GOLD,
		Size = UDim2.fromOffset(U.touchTarget, U.touchTarget),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		maxText = 18,
		onDown = true,
	}, function()
		StealthClient.takedown()
	end)
	takedownButton.Parent = gui
	-- round buttons: a thin padding so the word fills the circle (readable at phone sizes)
	for _, b in { sneakButton, cloakButton, takedownButton } do
		local pad = b:FindFirstChildOfClass("UIPadding")
		if pad then
			pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 3), UDim.new(0, 3)
			pad.PaddingTop, pad.PaddingBottom = UDim.new(0.22, 0), UDim.new(0.22, 0)
		end
	end
	takedownButton.Text = "TAKE\nDOWN"
	-- the tag over the robot
	tag = Instance.new("BillboardGui")
	tag.Name = "TakedownTag"
	tag.Size = UDim2.fromOffset(150, 34)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 3.6, 0)
	tag.AlwaysOnTop = true
	tag.Enabled = false
	tag.LightInfluence = 0
	tagText = Kit.label({
		Size = UDim2.fromScale(1, 1),
		Text = "TAKEDOWN",
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0,
		TextColor3 = Kit.color.ink,
		maxText = 22,
	})
	Kit.round(tagText, 8)
	tagText.Parent = tag
	tag.Parent = gui
end

-- Where everything goes for this screen (the meter under the top row; the touch buttons above the cluster's inner
-- corner, the takedown button beside it)
local function layout()
	local area = Kit.area()
	local opts = Kit.hudOptions()
	local compact = TouchLayout.compact(Config, area.X, area.Y)
	local row = if compact then U.phone.rowCompact else U.phone.row
	-- EL 899 (nate 2026-11-23: "the hidden pop up, the daily popup, and the mission popup all overlapping"): the
	-- meter starts under the mission, quest and guide boxes when they hold the top centre
	local top = U.safe + row + (if compact then 8 else 40)
	-- (the guide line box keeps clear of the meter instead, so it is skipped here)
	local y = Kit.belowTop(top, 220, meter, nil, { GuideHud.frame() })
	local box = if opts.touch ~= false then Kit.hudBoxes().stealth else nil
	if box then
		-- (Lane C mobile pass, 2026-11-27) a phone: the top of the tracker column (TouchLayout.hud's stealth box,
		-- Kit.setHudOpts stealth while it shows), scaled to fit; centred under the row it covered the status card
		meterScale.Scale = math.min(1, box.w / 220, box.h / 74)
		meter.AnchorPoint = Vector2.zero
		meter.Position = UDim2.fromOffset(box.x, box.y)
	else
		meterScale.Scale = 1
		meter.AnchorPoint = Vector2.new(0.5, 0)
		meter.Position = UDim2.new(0.5, 0, 0, y)
	end
	hint.Position = UDim2.new(0.5, 0, 0, y + (if compact then 104 else 106))
	if compact then
		hint.Size = UDim2.fromOffset(math.min(340, area.X - 2 * U.safe), 78)
	end
	-- the touch buttons: a column in the strip between the move stick's zone and the cluster's inner edge (thumb
	-- reach for the right thumb, nothing else lives there): SNEAK at the bottom, CLOAK over it, TAKEDOWN on top
	local cb = TouchLayout.clusterBox(Config, area.X, area.Y, opts)
	local left = opts.leftHanded == true
	local zone = TouchLayout.stickZone(area.X, area.Y, if left then "left" else "default")
	local gap = U.phone.gap
	local avail = if left then zone.x - (cb.x + cb.w) - gap * 2 else cb.x - (zone.x + zone.w) - gap * 2
	local s = math.clamp(avail, U.phone.minTap, U.touchTarget)
	local big = math.clamp(avail, U.phone.minTap, U.touchTarget * 1.3)
	local cx = if left then cb.x + cb.w + gap + big / 2 else cb.x - gap - big / 2
	local bottom = area.Y - U.safe
	sneakButton.Size = UDim2.fromOffset(s, s)
	cloakButton.Size = UDim2.fromOffset(s, s)
	takedownButton.Size = UDim2.fromOffset(big, big)
	Kit.round(takedownButton, math.ceil(big))
	sneakButton.Position = UDim2.fromOffset(cx, bottom - s / 2)
	cloakButton.Position = UDim2.fromOffset(cx, bottom - s * 1.5 - gap)
	takedownButton.Position = UDim2.fromOffset(cx, bottom - s * 2 - gap * 2 - big / 2)
end

local function hintText(): string
	local dev = InputController.device
	if dev == "touch" then
		return "Tap SNEAK, get behind it, then tap TAKEDOWN"
	elseif dev == "gamepad" then
		return string.format(
			"Hold %s to sneak, get behind it, then %s: TAKEDOWN",
			keyOf("Sneak"),
			keyOf("Takedown")
		)
	end
	return string.format("%s to sneak, get behind it, then %s: TAKEDOWN", keyOf("Sneak"), keyOf("Takedown"))
end

-- the first unaware robot near you and in view (once a session)
local function maybeHint()
	if hintShown or StoryClient.inOpening() or MoveController.mode == "fly" then
		return
	end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local cam = Workspace.CurrentCamera
	if not root or not cam or (StealthClient.data.a or 0) > 0 then
		return
	end
	for id, at in EnemyRenderer.each() do
		if
			(at - root.Position).Magnitude <= S.hint.range
			and EnemyRenderer.stateOf(id) == PATROL
			and bit32.band(EnemyRenderer.extra(id), SUS) == 0
		then
			local _, onScreen = cam:WorldToViewportPoint(at)
			if onScreen then
				hintShown = true
				hintBody.Text = hintText()
				hint.Visible = true
				task.delay(S.hint.time, function()
					hint.Visible = false
				end)
				return
			end
		end
	end
end

local function step(now: number)
	local d = StealthClient.data
	local sneaking = StealthClient.sneaking()
	local cloaked = StealthClient.cloaked()
	local qr = d.qr or 0
	if qr == 2 and lastQr ~= 2 then
		spottedUntil = now + 4
	end
	lastQr = qr
	local touch = InputController.device == "touch"
		and not StoryClient.inOpening()
		and not InputController.frozen
	-- the meter
	local on = sneaking or cloaked or qr == 1 or now < spottedUntil
	meter.Visible = on
	if on ~= meterOn then
		meterOn = on
		Kit.setHudOpts({ stealth = on }) -- a phone's tracker steps down under the meter (LayoutChanged places both)
	end
	if on then
		local a = d.a or 0
		local m = math.clamp((d.m or 0) / 100, 0, 1)
		if a >= 2 then
			stateText.Text, stateText.TextColor3 = "SEEN!", RED
			lid.Size = UDim2.fromScale(1, 0)
			eye.BackgroundColor3 = Color3.fromRGB(255, 220, 220)
		elseif a == 1 then
			if lastA == 0 then
				watchedAt = now
			end
			local grace = (S.awareness and S.awareness.grace) or 0
			stateText.Text, stateText.TextColor3 =
				if now - watchedAt < grace then "HIDE NOW!" else "WATCHED", GOLD
			lid.Size = UDim2.fromScale(1, 0.45)
			eye.BackgroundColor3 = Kit.color.paper
		else
			stateText.Text, stateText.TextColor3 = if d.q then "HIDDEN" else "LOUD", Kit.color.paper
			lid.Size = UDim2.fromScale(1, if d.q then 1 else 0.7)
			eye.BackgroundColor3 = Kit.color.paper
		end
		lastA = a
		-- the pupil darts toward whoever is watching (a small wobble while WATCHED)
		pupil.Position = UDim2.fromScale(0.5 + (if a == 1 then math.sin(now * 6) * 0.12 else 0), 0.5)
		fill.Size = UDim2.fromScale(if a >= 2 then 1 else m, 1)
		fill.BackgroundColor3 = if a >= 2 then RED elseif a == 1 then GOLD else HAZE
		shadeTag.Visible = d.sh == true and a < 2
		if StealthClient.isRogue() then
			local left = math.max(0, (d.ck or 0) - (now - StealthClient.dataAt))
			local cd = StealthClient.cloakCooldown()
			cloakTag.Visible = true
			cloakTag.Text = if cloaked
				then string.format("CLOAK %ds", math.ceil(left))
				elseif cd > 0 then string.format("CLOAK %ds", math.ceil(cd))
				elseif touch then "CLOAK"
				else "CLOAK " .. keyOf("Cloak")
		else
			cloakTag.Visible = false
		end
		if qr == 1 and d.text then
			routeText.Visible = true
			routeText.Text = d.text .. " (optional)"
			routeText.TextColor3 = HAZE
		elseif now < spottedUntil then
			routeText.Visible = true
			routeText.Text = "SPOTTED: quiet route lost"
			routeText.TextColor3 = RED
		else
			routeText.Visible = false
		end
	end
	-- the takedown prompt
	local id = StealthClient.candidate
	local head = id and EnemyRenderer.headOf(id)
	local r = refused
	local refusedHead = r and now < r.until_ and r.id and EnemyRenderer.headOf(r.id)
	if refusedHead then
		tag.Adornee = refusedHead
		tag.Enabled = true
		tagText.Text = REFUSED[(r :: any).why] or "CAN'T"
	elseif head then
		tag.Adornee = head
		tag.Enabled = true
		tagText.Text = if touch then "TAKEDOWN" else keyOf("Takedown") .. "  TAKEDOWN"
	else
		tag.Enabled = false
		tag.Adornee = nil
	end
	takedownButton.Visible = touch and head ~= nil
	-- the touch buttons
	-- gaps149 (nate: "so much on my screen"): a phone shows SNEAK only around stealth (a quiet route, sneaking,
	-- spotted, a takedown in reach); a tablet keeps it out
	local a = Kit.area()
	sneakButton.Visible = touch and (on or head ~= nil or not TouchLayout.compact(Config, a.X, a.Y))
	sneakButton.Text = if sneaking then "STAND" else "SNEAK"
	local rogue = StealthClient.isRogue()
	cloakButton.Visible = touch and rogue
	if rogue then
		local cd = StealthClient.cloakCooldown()
		cloakButton.Text = if cd > 0 then string.format("%ds", math.ceil(cd)) else "CLOAK"
		cloakButton.AutoButtonColor = cd <= 0
		cloakButton.BackgroundTransparency = if cd > 0 then 0.4 else 0
	end
	maybeHint()
end

function StealthHud.init()
	build()
	layout()
	Kit.LayoutChanged:Connect(layout)
	Kit.ClearChanged:Connect(layout) -- EL 899: a tracker or the guide line box came or went at the top centre
	Kit.keepClearOf(meter) -- and the toasts step under the meter
	GuideHud.keepClear(meter) -- the guide line box finds a spot clear of it
	InputController.DeviceChanged:Connect(layout)
	InputController.PadChanged:Connect(layout) -- PlayStation glyphs (console lane)
	StealthClient.Event:Connect(function(data: any)
		if data.k == "takedown" and data.a == player.UserId then
			hint.Visible = false
		elseif data.k == "refused" and data.why ~= "cooldown" and type(data.why) == "string" then
			refused = { id = tonumber(data.e), why = data.why, until_ = os.clock() + 1.5 }
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("StealthHud", function(dt: number)
		acc += dt
		if acc < 0.05 then
			return
		end
		acc = 0
		step(os.clock())
	end))
end

return StealthHud
