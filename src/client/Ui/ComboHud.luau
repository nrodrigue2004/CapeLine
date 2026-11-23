--!strict
-- ComboHud: your combo counter (hit feel, missions lane 2026-11-23, Everything Left 839; Config.Combat.feel.combo,
-- Shared.HitFeel.combo). Your hits on robots chain while each lands within `window` s of the last; from `show` hits a
-- big comic count ("12 HITS") sits at the right edge, a little over the middle (clear of the move stick, the action
-- buttons at the bottom right and the radar at the top right on a phone), popping on each hit and turning hotter as
-- it climbs; each tier's word ("NICE!", "GREAT!", "SUPER!"...) stamps in once under it with the crit sound row
-- (its own stamp sound, Config.Audio.impact.stamp). A bar under the count runs down the window; the counter fades when
-- the chain drops. Cosmetic only: the server never counts it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HitFeel = require(Shared:WaitForChild("HitFeel"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local Kit = require(script.Parent.Kit)
local Controllers = script.Parent.Parent.Controllers
local CombatClient = require(Controllers.CombatClient)
local AudioController = require(Controllers.AudioController)
local Popups = require(script.Parent.Popups)

local ComboHud = {}

local FEEL = Config.Combat.feel
local COLD = Color3.fromRGB(255, 255, 255)
local WARM = Color3.fromRGB(255, 205, 70)
local HOT = Color3.fromRGB(255, 90, 50)

local gui: ScreenGui
local holder: Frame
local countText: TextLabel
local wordText: TextLabel
local bar: Frame
local scale: UIScale
local shown = false

local function heat(count: number): Color3
	local k = math.clamp(count / 30, 0, 1)
	if k < 0.5 then
		return COLD:Lerp(WARM, k * 2)
	end
	return WARM:Lerp(HOT, (k - 0.5) * 2)
end

local function show(on: boolean)
	if on == shown then
		return
	end
	shown = on
	holder.Visible = on
end

local function onCombo(count: number, word: string?, cls: string?)
	if not HitFeel.comboShown(FEEL, count) then
		return
	end
	show(true)
	countText.Text = string.format("%d HITS", count)
	countText.TextColor3 = heat(count)
	-- a pop on every hit, bigger on a launch or a finisher
	scale.Scale = if cls == "launch" or cls == "finisher" then 1.35 else 1.18
	TweenService
		:Create(scale, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
		:Play()
	if word then
		wordText.Text = word
		wordText.TextTransparency = 0
		wordText.Rotation = -6
		TweenService:Create(wordText, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			TextTransparency = 1,
			Rotation = 0,
		}):Play()
		AudioController.playSpec(Config.Audio.impact.stamp, nil) -- the tier stamp (Lane B's own sound, 2026-11-23)
	end
end

function ComboHud.init()
	gui = Kit.screen("ComboHud", 4)
	holder = Kit.frame({
		Name = "Combo",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -16, 0.36, 0),
		Size = UDim2.fromOffset(170, 74),
		BackgroundTransparency = 1,
		Visible = false,
	})
	holder.Parent = gui
	scale = Instance.new("UIScale")
	scale.Parent = holder
	countText = Kit.label({
		Name = "Count",
		Size = UDim2.new(1, 0, 0, 42),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Enum.Font.Bangers,
		maxText = 12,
	})
	countText.Parent = holder
	bar = Kit.frame({
		Name = "Window",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 44),
		Size = UDim2.new(1, 0, 0, 4),
		BackgroundColor3 = WARM,
	})
	bar.Parent = holder
	wordText = Kit.label({
		Name = "Word",
		Position = UDim2.fromOffset(0, 50),
		Size = UDim2.new(1, 0, 0, 24),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = WARM,
		TextTransparency = 1,
		Font = Enum.Font.Bangers,
		maxText = 14,
	})
	wordText.Parent = holder
	CombatClient.Combo:Connect(onCombo)
	RunService.RenderStepped:Connect(FrameProf.wrap("ComboHud", function()
		if not shown then
			return
		end
		local c = CombatClient.combo
		local now = os.clock()
		if HitFeel.comboLapsed(FEEL, c, now) or c.count == 0 then
			show(false)
			return
		end
		-- EL 895 (Lane B, nate 2026-11-23: "5 different popups on my screen at once when i finish a mission"): the
		-- count steps aside while a big card (the mission's result, the level badge) is up
		holder.Visible = not Popups.cardUp()
		local left = math.clamp(1 - (now - c.last) / FEEL.combo.window, 0, 1)
		bar.Size = UDim2.new(left, 0, 0, 4)
	end))
end

return ComboHud
