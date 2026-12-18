-- QteHud: the prologue's quick-time prompt on screen (fix-flow, nate's playtest 2026-11-19: the rooftop chase "should
-- be a cutscene with QTE's"; the rules are Shared.QtePlan, the runner Fx.PrologueQte). The prompt is itself a button,
-- so a tap or a click counts on every device; a finger or the mouse held on it is a hold (Held).
-- gaps123 (nate 2026-12-18: the prologue "looks unifinished and unpolished. the cutscenes, the quick time events,
-- evevrything"): the comic prompt plate. Low in the middle of the screen:
-- * the verb (JUMP!, DODGE!, SUIT UP!) in big comic letters over the disc, tilted, never squeezed inside it;
-- * a gold disc with the ink outline, its hard drop shadow and a red starburst behind (Kit.discInk, the HUD's Super
--   look), holding the key plate for this device (SPACE, Q, A or LB, TAP, TAP FAST, HOLD);
-- * a ring that closes in on the disc: on a prompt that waits for its press it closes again and again (calm: no
--   flashing), and on a timed prompt it closes once over the window, so it is the clock (the old bar stays hidden);
-- * a hold's or a mash's fill rises inside the disc (a paper fill, bottom up);
-- * a hit flashes the disc, pops it out and throws eight ink speed lines round it, with NICE! (or GOT IT! after the
--   help); a miss shakes the disc, tints it red for a moment and reads TRY AGAIN!.
-- After Config's nag.after s an unanswered prompt bounces every nag.every s and its key plate glows gold.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local Kit = require(script.Parent.Kit)
local InputController = require(script.Parent.Parent.Controllers.InputController)

local QteHud = {}

QteHud.Pressed = Signal.new() -- () the prompt itself was tapped or clicked
QteHud.Held = Signal.new() -- (down) a finger or the mouse went down on the prompt, or came up (hold prompts)

local gui: ScreenGui
local holder: Frame
local prompt: TextButton
local promptScale: UIScale
local word: TextLabel
local key: TextLabel
local ring: Frame
local ringLine: UIStroke
local barBack: Frame
local bar: Frame
local note: TextLabel
local fillBack: Frame
local fill: Frame
local fillGrad: UIGradient
local lines: { Frame } = {}
local pop: Frame -- the hit's flash: a paper disc that swells and fades where the prompt was
local popScale: UIScale
local popLine: UIStroke
local kindNow = "press"
local action = "Leap"
local shownAt = 0
local window = 1
local open = false
local untimed = false -- first-30: a prompt that waits for its press (it nags instead of running out)
local nagAt = 0
local shown = 0 -- each show's number: a late tween or delay from an older prompt leaves a newer one alone
local NAG = Config.Story.opening.qte.nag
local DISC = 0.74 -- the disc's share of the holder
local RING_FROM, RING_LOOP = 1.75, 1.1 -- the ring starts this many discs wide; on a waiting prompt it closes every RING_LOOP s

-- The key or button that answers `act` on this device (kind: "press", "mash" or "hold")
function QteHud.keyText(act: string, kind: string?): string
	local d = InputController.device
	local k = if d == "touch"
		then "TAP"
		elseif d == "gamepad" then InputController.padHints[act] or act
		else string.upper(InputController.hints[act] or act)
	if kind == "mash" then
		return if d == "touch" then "TAP FAST" else "MASH " .. k
	elseif kind == "hold" then
		return if d == "touch" then "HOLD" else "HOLD " .. k
	end
	return k
end

function QteHud.isOpen(): boolean
	return open
end

-- The closing ring at `k` (0 just started, 1 on the disc): its size and how strongly it draws
local function setRing(k: number)
	local c = math.clamp(k, 0, 1)
	local w = RING_FROM + (1 - RING_FROM) * (1 - (1 - c) * (1 - c)) -- eased in: fast at first, settling on the disc
	ring.Size = UDim2.fromScale(DISC * w, DISC * w)
	ringLine.Transparency = 0.75 - 0.6 * c
end

-- A hold's or a mash's fill (0 to 1), bottom up inside the disc
local function setFill(f: number)
	local k = math.clamp(f, 0, 1)
	fill.Visible = k > 0
	-- the gradient runs top (0) to bottom (1): transparent above the line, solid below it
	local edge = math.clamp(1 - k, 0.001, 0.998)
	fillGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(edge, 1),
		NumberSequenceKeypoint.new(math.min(0.999, edge + 0.001), 0),
		NumberSequenceKeypoint.new(1, 0),
	})
	-- (the old Done bar, kept for the tests and the uishot sample, follows the same share)
	bar.Size = UDim2.fromScale(k, 1)
end

-- Show a prompt: its verb, the action that answers it, its window (seconds) and its kind
function QteHud.show(verb: string, act: string, seconds: number, kind: string?)
	shown += 1
	action = act
	kindNow = kind or "press"
	shownAt = os.clock()
	window = math.max(0.1, seconds)
	untimed = seconds == math.huge
	nagAt = shownAt + NAG.after
	open = true
	word.Text = verb
	key.Text = QteHud.keyText(act, kindNow)
	note.Visible = false
	prompt.Visible = true
	prompt.BackgroundColor3 = Kit.color.gold
	prompt.Position = UDim2.fromScale(0.5, 0.5)
	word.Visible = true
	ring.Visible = true
	setRing(0)
	barBack.Visible = false -- the ring is the clock now
	fillBack.Visible = kindNow ~= "press"
	setFill(0)
	key.BackgroundColor3 = Kit.color.paper
	for _, l in lines do
		l.Visible = false
	end
	-- the disc pops in, the verb drops onto it
	promptScale.Scale = 0.55
	TweenService:Create(promptScale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	word.Position = UDim2.new(0.5, 0, 0, -18)
	word.TextTransparency = 1
	TweenService:Create(
		word,
		TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, -4), TextTransparency = 0 }
	):Play()
	gui.Enabled = true
end

-- A mash's or a hold's fill (0 to 1)
function QteHud.progress(f: number)
	setFill(f)
	if kindNow == "mash" and f > 0 then
		Kit.bounce(prompt)
	end
end

-- Eight ink speed lines thrown out round the disc (a hit's burst)
local function burst(id: number)
	for i, l in lines do
		local a = math.rad((i - 1) * 45 + 22.5)
		local from, to = 0.42, 0.78
		l.Rotation = math.deg(a) + 90
		l.Position = UDim2.fromScale(0.5 + math.cos(a) * from, 0.5 + math.sin(a) * from)
		l.BackgroundTransparency = 0
		l.Visible = true
		TweenService:Create(l, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.fromScale(0.5 + math.cos(a) * to, 0.5 + math.sin(a) * to),
			BackgroundTransparency = 1,
		}):Play()
	end
	task.delay(0.36, function()
		if shown == id then
			for _, l in lines do
				l.Visible = false
			end
		end
	end)
end

-- The prompt's answer: "hit", "miss" or "assist"
function QteHud.result(kind: string)
	local id = shown
	open = false
	ring.Visible = false
	barBack.Visible = false
	fillBack.Visible = false
	note.Visible = true
	if kind == "hit" or kind == "assist" then
		note.Text = if kind == "hit" then "NICE!" else "GOT IT!"
		note.TextColor3 = Kit.color.gold
		note.Rotation = -6
		-- the disc flashes paper and pops out as the lines fly
		prompt.Visible = false
		word.Visible = false
		burst(id)
		pop.Visible = true
		pop.BackgroundTransparency = 0
		popLine.Transparency = 0
		popScale.Scale = 1
		local info = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(popScale, info, { Scale = 1.35 }):Play()
		TweenService:Create(pop, info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(popLine, info, { Transparency = 1 }):Play()
		task.delay(0.2, function()
			if shown == id then
				pop.Visible = false
			end
		end)
	else
		note.Text = "TRY AGAIN!"
		note.TextColor3 = Kit.color.paper
		note.Rotation = 3
		prompt.Visible = false
		word.Visible = false
	end
	Kit.bounce(note)
	task.delay(0.8, function()
		if shown == id and not open then
			note.Visible = false
		end
	end)
end

-- A miss on a prompt that comes straight back: the disc shakes and blushes red, then settles (PrologueQte calls
-- result("miss") first; this plays when the next show is the same prompt)
local function shake(id: number)
	prompt.BackgroundColor3 = Kit.color.red
	local steps = { -10, 9, -6, 4, 0 }
	for i, dx in steps do
		task.delay((i - 1) * 0.04, function()
			if shown == id then
				prompt.Position = UDim2.new(0.5, dx, 0.5, 0)
			end
		end)
	end
	task.delay(0.22, function()
		if shown == id then
			prompt.BackgroundColor3 = Kit.color.gold
		end
	end)
end

local lastVerb, lastMissAt = "", -math.huge
local showRaw = QteHud.show
function QteHud.show(verb: string, act: string, seconds: number, kind: string?)
	local again = verb == lastVerb and os.clock() - lastMissAt < 2
	showRaw(verb, act, seconds, kind)
	lastVerb = verb
	if again then
		shake(shown)
	end
end
local resultRaw = QteHud.result
function QteHud.result(kind: string)
	if kind == "miss" then
		lastMissAt = os.clock()
	end
	resultRaw(kind)
end

function QteHud.hide()
	shown += 1
	open = false
	gui.Enabled = false
	prompt.Visible = false
	word.Visible = false
	ring.Visible = false
	barBack.Visible = false
	fillBack.Visible = false
	note.Visible = false
	pop.Visible = false
	for _, l in lines do
		l.Visible = false
	end
end

-- Each frame while a prompt is up: the ring closes (over the window on a timed prompt; again and again on one that
-- waits), and after Config's nag.after s a waiting prompt bounces every nag.every s with its key plate glowing gold
function QteHud.frame()
	if not open then
		return
	end
	local now = os.clock()
	if untimed then
		setRing(((now - shownAt) % RING_LOOP) / RING_LOOP)
		if now >= nagAt then
			nagAt = now + NAG.every
			Kit.bounce(prompt)
			key.BackgroundColor3 = Kit.color.gold
			local id = shown
			task.delay(NAG.every * 0.5, function()
				if shown == id then
					key.BackgroundColor3 = Kit.color.paper
				end
			end)
		end
		return
	end
	local k = (now - shownAt) / window
	setRing(k)
	bar.Size = UDim2.fromScale(math.clamp(1 - k, 0, 1), 1)
end

-- The uishot sample: a DODGE prompt half way through its window
function QteHud.sample()
	QteHud.show(Config.Story.opening.qte.words.Block, "Block", 2)
	setRing(0.55)
end

function QteHud.init()
	gui = Kit.screen("Qte", 40)
	gui.Enabled = false
	local T = Config.Ui.touchTarget
	local S = math.floor(T * 3.2)
	local D = math.floor(S * DISC)
	holder = Kit.frame({
		Name = "Holder",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.86, 0),
		Size = UDim2.fromOffset(S, S),
		BackgroundTransparency = 1,
		round = false,
		ink = false,
	})
	holder.Parent = gui
	-- the closing ring (over the starburst; hollow, so the disc shows through)
	ring = Kit.frame({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(DISC * RING_FROM, DISC * RING_FROM),
		BackgroundTransparency = 1,
		ZIndex = 7, -- over the starburst and the disc's edge: hollow, it closes onto the outline
		round = false,
		ink = false,
		Visible = false,
	})
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(0.5, 0)
	rc.Parent = ring
	ringLine = Instance.new("UIStroke")
	ringLine.Color = Kit.color.paper
	ringLine.Thickness = 5
	ringLine.Transparency = 0.75
	ringLine.Parent = ring
	ring.Parent = holder
	prompt = Kit.button({
		Name = "Prompt",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(D, D),
		BackgroundColor3 = Kit.color.gold,
		AutoButtonColor = false,
		ZIndex = 4,
		Visible = false,
	}, function()
		if open then
			QteHud.Pressed:Fire()
		end
	end)
	local corner = prompt:FindFirstChildOfClass("UICorner")
	if corner then
		corner.CornerRadius = UDim.new(0.5, 0) -- round
	end
	Kit.stroke(prompt, Kit.color.ink, 4)
	promptScale = Instance.new("UIScale")
	promptScale.Parent = prompt
	prompt.Parent = holder
	Kit.discInk(prompt, true) -- its hard shadow on a red starburst, as the HUD's Super
	-- a hold's or a mash's fill, bottom up inside the disc (under the key plate)
	fillBack = Kit.frame({
		Name = "Fill",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		round = false,
		ink = false,
		Visible = false,
	})
	fillBack.Parent = prompt
	fill = Kit.frame({
		Name = "Done",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Kit.color.paper,
		ZIndex = 5,
		round = false,
		ink = false,
		Visible = false,
	})
	local fc = Instance.new("UICorner")
	fc.CornerRadius = UDim.new(0.5, 0)
	fc.Parent = fill
	fillGrad = Instance.new("UIGradient")
	fillGrad.Rotation = 90
	fillGrad.Parent = fill
	fill.Parent = fillBack
	key = Kit.label({
		Name = "Key",
		Text = "SPACE",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.54),
		Size = UDim2.fromScale(0.74, 0.34),
		BackgroundTransparency = 0,
		BackgroundColor3 = Kit.color.paper,
		TextColor3 = Kit.color.ink,
		ZIndex = 6,
		maxText = 34,
	})
	local kc = Instance.new("UICorner")
	kc.CornerRadius = UDim.new(0.18, 0)
	kc.Parent = key
	Kit.stroke(key, Kit.color.ink, 3)
	local kp = Instance.new("UIPadding")
	kp.PaddingLeft = UDim.new(0.08, 0)
	kp.PaddingRight = UDim.new(0.08, 0)
	kp.PaddingTop = UDim.new(0.1, 0)
	kp.PaddingBottom = UDim.new(0.06, 0)
	kp.Parent = key
	key.Parent = prompt
	-- the verb over the disc, tilted like a comic shout (gold letters, the kit's ink outline on light display text)
	word = Kit.label({
		Name = "Word",
		Text = "JUMP!",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.new(2.2, 0, 0.36, 0),
		TextColor3 = Kit.color.gold,
		Rotation = -4,
		ZIndex = 7,
		Visible = false,
		maxText = 64,
	})
	word.Parent = holder
	-- the hit's flash
	pop = Kit.frame({
		Name = "Pop",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(D, D),
		BackgroundColor3 = Kit.color.paper,
		ZIndex = 4,
		round = false,
		ink = false,
		Visible = false,
	})
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0.5, 0)
	pc.Parent = pop
	popLine = Instance.new("UIStroke")
	popLine.Color = Kit.color.ink
	popLine.Thickness = 4
	popLine.Parent = pop
	popScale = Instance.new("UIScale")
	popScale.Parent = pop
	pop.Parent = holder
	-- the ink speed lines of a hit
	for i = 1, 8 do
		local l = Kit.frame({
			Name = "Line" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(6, math.floor(S * 0.18)),
			BackgroundColor3 = Kit.color.ink,
			ZIndex = 3,
			round = false,
			ink = false,
			Visible = false,
		})
		l.Parent = holder
		table.insert(lines, l)
	end
	-- the old running-out bar (hidden: the ring is the clock; kept so its name and the tests stay)
	barBack = Kit.frame({
		Name = "Clock",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 8),
		Size = UDim2.new(DISC, 0, 0, 10),
		BackgroundColor3 = Kit.color.ink,
		Visible = false,
	})
	barBack.Parent = holder
	bar = Kit.frame({
		Name = "Left",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Kit.color.gold,
		ink = false,
	})
	bar.Parent = barBack
	note = Kit.label({
		Name = "Note",
		Text = "",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromScale(1.8, 0.42),
		TextColor3 = Kit.color.gold,
		ZIndex = 8,
		Visible = false,
		maxText = 64,
	})
	note.Parent = holder
	-- a finger or the mouse held on the prompt (the hold prompt on a phone; any device may use it)
	prompt.InputBegan:Connect(function(input: InputObject)
		local t = input.UserInputType
		if open and (t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1) then
			QteHud.Held:Fire(true)
		end
	end)
	prompt.InputEnded:Connect(function(input: InputObject)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
			QteHud.Held:Fire(false)
		end
	end)
	local function rekey()
		if open then
			key.Text = QteHud.keyText(action, kindNow)
		end
	end
	InputController.DeviceChanged:Connect(rekey)
	InputController.PadChanged:Connect(rekey) -- Xbox or PlayStation glyphs, live (console lane)
end

return QteHud
