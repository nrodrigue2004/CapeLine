--!strict
-- PromptCard: every "press to" prompt in Capeline's own comic style (gaps129, nate on Dex the Firefighter's Talk
-- prompt: "the bland popup"). Roblox's default prompt (a plain dark box, a grey key circle) is swapped on this
-- device for a card: an ink-outlined navy panel tilted a touch like a comic caption, the role's symbol on a gold
-- diamond (a side quest giver, a story person, a rescue, a terminal), the person's name in gold over what pressing
-- does in big cream letters, and the key for the device in use: the keyboard key (B on PC: E is Skill 2), the
-- controller's own button picture, or TAP on a phone, where the whole card is the button. It pops in with a little
-- overshoot and fades out; a hold fills a gold bar under the words. The prompts themselves (their keys, ranges,
-- holds and what they do) are the server's and unchanged: this is how they look.
-- Server-side hints, all optional: the prompt's PromptIcon attribute (a Config.Icons "marker" key) and PromptTag
-- (a small word over the name, "SIDE QUEST", "STORY").

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Kit = require(script.Parent.Kit)

local PromptCard = {}

local P = Config.Ui.promptCard
local cards: { [ProximityPrompt]: any } = {}
local gui: Instance? = nil

-- the role's symbol from what the prompt does, when the server named none
local function iconFor(prompt: ProximityPrompt): string
	local named = prompt:GetAttribute("PromptIcon")
	if type(named) == "string" then
		return named
	end
	local a = string.lower(prompt.ActionText)
	for _, row in P.icons do
		if string.find(a, row[1], 1, true) then
			return row[2]
		end
	end
	return P.defaultIcon
end

-- the text on the key badge for an input type ("" when a picture shows instead)
function PromptCard.keyText(inputType: Enum.ProximityPromptInputType, key: Enum.KeyCode): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		return "TAP"
	end
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		return ""
	end
	local ok, s = pcall(function()
		return UserInputService:GetStringForKeyCode(key)
	end)
	local text = if ok and type(s) == "string" and s ~= "" then s else key.Name
	return string.upper(text)
end

local function setKey(c: any, inputType: Enum.ProximityPromptInputType)
	local prompt: ProximityPrompt = c.prompt
	c.inputType = inputType
	local pad = inputType == Enum.ProximityPromptInputType.Gamepad
	local picture = ""
	if pad then
		local ok, img = pcall(function()
			return UserInputService:GetImageForKeyCode(prompt.GamepadKeyCode)
		end)
		picture = if ok and type(img) == "string" then img else ""
	end
	c.keyImage.Image = picture
	c.keyImage.Visible = picture ~= ""
	local t = PromptCard.keyText(inputType, prompt.KeyboardKeyCode)
	if pad and picture == "" then
		t = string.gsub(prompt.GamepadKeyCode.Name, "^Button", "") -- no picture: the button's letter
	end
	c.keyText.Text = t
	c.keyText.Visible = t ~= ""
	c.keyText.TextSize = if #t > 2 then 18 else 28
end

local function refresh(c: any)
	local prompt: ProximityPrompt = c.prompt
	c.action.Text = string.upper(prompt.ActionText)
	c.name.Text = string.upper(prompt.ObjectText)
	c.name.Visible = prompt.ObjectText ~= ""
	local tag = prompt:GetAttribute("PromptTag")
	c.tag.Text = if type(tag) == "string" then tag else ""
	c.tag.Visible = c.tag.Text ~= ""
	Kit.showMark(c.mark, "diamond", Kit.color.gold, "marker", iconFor(prompt))
	c.bar.Visible = prompt.HoldDuration > 0
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): any
	local b = Instance.new("BillboardGui")
	b.Name = "PromptCard"
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.ResetOnSpawn = false
	-- a phone draws it smaller: the card is sized in screen pixels, and a phone's screen is small
	local k = if Kit.compact() then P.phone else 1
	b.Size = UDim2.fromOffset(P.w * k, P.h * k)
	b.StudsOffsetWorldSpace = Vector3.new(0, P.lift, 0)
	b.Adornee = prompt.Parent :: any
	b.MaxDistance = prompt.MaxActivationDistance + 20
	local group = Instance.new("CanvasGroup")
	group.Name = "Card"
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromOffset(P.w, P.h) -- drawn at full size; the UIScale brings it to the card's size
	group.GroupTransparency = 1
	group.Parent = b
	local scale = Instance.new("UIScale")
	scale.Scale = 0.55 * k
	scale.Parent = group
	-- the panel: ink outline, navy fill, a hard comic shadow, a slight tilt
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.BackgroundColor3 = Kit.color.ink
	shadow.BackgroundTransparency = 0.35
	shadow.BorderSizePixel = 0
	shadow.Position = UDim2.new(0, 14, 0, 12)
	shadow.Size = UDim2.new(1, -16, 1, -14)
	shadow.Rotation = P.tilt
	Kit.round(shadow, 10)
	shadow.Parent = group
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.BackgroundColor3 = Kit.color.night
	panel.BorderSizePixel = 0
	panel.Position = UDim2.fromOffset(10, 8)
	panel.Size = UDim2.new(1, -16, 1, -14)
	panel.Rotation = P.tilt
	Kit.round(panel, 10)
	Kit.stroke(panel, Kit.color.ink, 3)
	panel.Parent = group
	-- the gold edge the role's diamond sits on
	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.BackgroundColor3 = Kit.color.gold
	edge.BorderSizePixel = 0
	edge.Size = UDim2.new(0, 6, 1, -12)
	edge.Position = UDim2.fromOffset(6, 6)
	Kit.round(edge, 3)
	edge.Parent = panel
	local mark = Instance.new("Frame")
	mark.Name = "Mark"
	mark.BackgroundTransparency = 1
	mark.Size = UDim2.fromOffset(46, 46)
	mark.Position = UDim2.new(0, 16, 0.5, -23)
	mark.Parent = panel
	-- the words: a small tag, the name, what pressing does
	local tag = Instance.new("TextLabel")
	tag.Name = "Tag"
	tag.BackgroundTransparency = 1
	tag.Font = Kit.bodyFont
	tag.TextSize = 11
	tag.TextColor3 = Kit.color.muted
	tag.TextXAlignment = Enum.TextXAlignment.Left
	tag.Position = UDim2.fromOffset(70, 6)
	tag.Size = UDim2.new(1, -140, 0, 12)
	tag.Parent = panel
	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.BackgroundTransparency = 1
	name.Font = Kit.bodyFont
	name.TextScaled = true
	name.TextColor3 = Kit.color.gold
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.Position = UDim2.fromOffset(70, 17)
	name.Size = UDim2.new(1, -140, 0, 15)
	name.Parent = panel
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 15
	limit.MinTextSize = 9
	limit.Parent = name
	local action = Instance.new("TextLabel")
	action.Name = "Action"
	action.BackgroundTransparency = 1
	action.Font = Kit.font
	action.TextSize = 30
	action.TextColor3 = Kit.color.paper
	action.TextXAlignment = Enum.TextXAlignment.Left
	action.TextStrokeTransparency = 0
	action.TextStrokeColor3 = Kit.color.ink
	action.Position = UDim2.fromOffset(70, 30)
	action.Size = UDim2.new(1, -140, 0, 30)
	action.Parent = panel
	-- the hold bar (only for a prompt held to fire)
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BackgroundColor3 = Kit.color.ink
	bar.BorderSizePixel = 0
	bar.Position = UDim2.new(0, 70, 1, -10)
	bar.Size = UDim2.new(1, -140, 0, 5)
	Kit.round(bar, 3)
	bar.Parent = panel
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = Kit.color.gold
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	Kit.round(fill, 3)
	fill.Parent = bar
	-- the key: a cream disc with an ink ring (or the controller's own button picture), on the right
	local key = Instance.new("Frame")
	key.Name = "Key"
	key.BackgroundColor3 = Kit.color.paper
	key.BorderSizePixel = 0
	key.AnchorPoint = Vector2.new(1, 0.5)
	key.Position = UDim2.new(1, -10, 0.5, 0)
	key.Size = UDim2.fromOffset(52, 52)
	Kit.round(key, 26)
	Kit.stroke(key, Kit.color.ink, 3)
	key.Parent = panel
	local keyText = Instance.new("TextLabel")
	keyText.Name = "KeyText"
	keyText.BackgroundTransparency = 1
	keyText.Font = Kit.font
	keyText.TextColor3 = Kit.color.ink
	keyText.Size = UDim2.fromScale(1, 1)
	keyText.Parent = key
	local keyImage = Instance.new("ImageLabel")
	keyImage.Name = "KeyImage"
	keyImage.BackgroundTransparency = 1
	keyImage.AnchorPoint = Vector2.new(0.5, 0.5)
	keyImage.Position = UDim2.fromScale(0.5, 0.5)
	keyImage.Size = UDim2.fromScale(0.78, 0.78)
	keyImage.Parent = key
	-- the whole card is a button: a tap on a phone, a click with the mouse (keys and buttons work as ever)
	local press = Instance.new("TextButton")
	press.Name = "Press"
	press.BackgroundTransparency = 1
	press.Text = ""
	press.Size = UDim2.fromScale(1, 1)
	press.Parent = group
	local c = {
		prompt = prompt,
		gui = b,
		group = group,
		scale = scale,
		k = k,
		mark = mark,
		tag = tag,
		name = name,
		action = action,
		bar = bar,
		fill = fill,
		keyText = keyText,
		keyImage = keyImage,
		conns = {},
		holding = nil :: Tween?,
	}
	local function down()
		if prompt.Enabled then
			prompt:InputHoldBegin()
		end
	end
	local function up()
		prompt:InputHoldEnd()
	end
	table.insert(c.conns, press.MouseButton1Down:Connect(down))
	table.insert(c.conns, press.MouseButton1Up:Connect(up))
	table.insert(c.conns, press.MouseLeave:Connect(up))
	table.insert(
		c.conns,
		prompt.PromptButtonHoldBegan:Connect(function()
			if prompt.HoldDuration > 0 then
				fill.Size = UDim2.fromScale(0, 1)
				local t = TweenService:Create(
					fill,
					TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear),
					{ Size = UDim2.fromScale(1, 1) }
				)
				c.holding = t
				t:Play()
			end
		end)
	)
	table.insert(
		c.conns,
		prompt.PromptButtonHoldEnded:Connect(function()
			if c.holding then
				c.holding:Cancel()
				c.holding = nil
			end
			fill.Size = UDim2.fromScale(0, 1)
		end)
	)
	table.insert(
		c.conns,
		prompt.Triggered:Connect(function()
			-- a quick squash so the press reads
			scale.Scale = 0.92 * k
			TweenService
				:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
					Scale = k,
				})
				:Play()
		end)
	)
	table.insert(
		c.conns,
		prompt.Changed:Connect(function()
			refresh(c)
		end)
	)
	-- a prompt that goes away while shown takes its card with it
	table.insert(
		c.conns,
		prompt.AncestryChanged:Connect(function()
			if not prompt:IsDescendantOf(game) then
				task.defer(PromptCard.hide, prompt)
			end
		end)
	)
	refresh(c)
	setKey(c, inputType)
	b.Parent = gui
	-- pop in: a little overshoot, fading up
	TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {
		Scale = k,
	}):Play()
	TweenService:Create(group, TweenInfo.new(0.12), { GroupTransparency = 0 }):Play()
	return c
end

function PromptCard.hide(prompt: ProximityPrompt)
	local c = cards[prompt]
	if not c then
		return
	end
	cards[prompt] = nil
	for _, conn in c.conns do
		conn:Disconnect()
	end
	TweenService:Create(c.scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Scale = 0.7 * c.k,
	}):Play()
	local fade = TweenService:Create(c.group, TweenInfo.new(0.12), { GroupTransparency = 1 })
	fade.Completed:Connect(function()
		c.gui:Destroy()
	end)
	fade:Play()
end

-- every prompt draws as a card on this device (the property is local to it; the server's prompt is unchanged)
local function adopt(inst: Instance)
	if inst:IsA("ProximityPrompt") then
		inst.Style = Enum.ProximityPromptStyle.Custom
	end
end

function PromptCard.init()
	-- the cards go straight in PlayerGui (each with ResetOnSpawn off): a BillboardGui under a ScreenGui would
	-- not draw, and a respawn must not take a card that shows
	gui = Players.LocalPlayer:WaitForChild("PlayerGui") :: any
	for _, d in Workspace:GetDescendants() do
		adopt(d)
	end
	Workspace.DescendantAdded:Connect(adopt)
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if cards[prompt] then
			setKey(cards[prompt], inputType)
			return
		end
		cards[prompt] = build(prompt, inputType)
	end)
	ProximityPromptService.PromptHidden:Connect(PromptCard.hide)
	-- the key follows the device in use (a pad picked up, a keyboard pressed) while a card shows
	UserInputService.LastInputTypeChanged:Connect(function(t)
		local inputType = if t == Enum.UserInputType.Touch
			then Enum.ProximityPromptInputType.Touch
			elseif string.find(t.Name, "Gamepad", 1, true) then Enum.ProximityPromptInputType.Gamepad
			elseif
				t == Enum.UserInputType.Keyboard or string.find(t.Name, "Mouse", 1, true)
			then Enum.ProximityPromptInputType.Keyboard
			else nil
		if inputType then
			for _, c in cards do
				if c.inputType ~= inputType then
					setKey(c, inputType)
				end
			end
		end
	end)
end

return PromptCard
