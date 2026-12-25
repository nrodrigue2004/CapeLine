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
local TouchLayout = require(Shared:WaitForChild("TouchLayout"))
local Controllers = script.Parent.Parent.Controllers
local CombatClient = require(Controllers.CombatClient)
local AudioController = require(Controllers.AudioController)
local Popups = require(script.Parent.Popups)

local ComboHud = {}

local FEEL = Config.Combat.feel
local COLD = Color3.fromRGB(255, 255, 255)
local WARM = Color3.fromRGB(215, 184, 102)
local HOT = Color3.fromRGB(195, 94, 69)

local gui: ScreenGui
local holder: Frame
local countText: TextLabel
local wordText: TextLabel
local bar: Frame
local scale: UIScale
local shown = false
local base = 1 -- the count's resting scale (smaller in a phone's strip or tracker column)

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

-- (Lane C mobile pass, 2026-11-27) Where the count sits. Elsewhere: the right edge a little over the middle. On a
-- phone that spot is the top of the action cluster (the count sat over SUPER and the buttons above it), so it goes
-- in the open strip under the top row beside the status card (TouchLayout.freeTop) when that is wide enough, else at
-- the top right of the tracker column on a dark backing so both stay readable
local W, H = 170, 74
local function place()
	local a = Kit.area()
	local opts = Kit.hudOptions()
	local strip = if opts.touch ~= false then TouchLayout.freeTop(Config, a.X, a.Y, opts :: any, H) else nil
	local P = Config.Ui.phone.combo
	if strip and strip.w >= P.minStrip then
		base = math.min(1, strip.w / W)
		holder.AnchorPoint = Vector2.new(1, 0)
		holder.Position = UDim2.fromOffset(strip.x + strip.w, strip.y)
		holder.BackgroundTransparency = 1
	elseif strip then
		local hb = Kit.hudBoxes()
		local t = hb.tracker
		base = math.min(P.column, t.w / W)
		holder.AnchorPoint = Vector2.new(1, 0)
		holder.Position = UDim2.fromOffset(t.x + t.w, math.min(t.y, a.Y - Config.Ui.safe - H * base))
		holder.BackgroundTransparency = P.backing
	else
		base = 1
		holder.AnchorPoint = Vector2.new(1, 0.5)
		holder.Position = UDim2.new(1, -16, 0.36, 0)
		holder.BackgroundTransparency = 1
	end
	scale.Scale = base
end

local function onCombo(count: number, word: string?, cls: string?)
	if not HitFeel.comboShown(FEEL, count) then
		return
	end
	show(true)
	countText.Text = string.format("%d HITS", count)
	countText.TextColor3 = heat(count)
	-- a pop on every hit, bigger on a launch or a finisher
	scale.Scale = base * (if cls == "launch" or cls == "finisher" then 1.35 else 1.18)
	TweenService
		:Create(
			scale,
			TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Scale = base }
		)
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
	holder.BackgroundColor3 = Kit.color.night
	countText = Kit.label({
		Name = "Count",
		Size = UDim2.new(1, 0, 0, 42),
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		Font = Enum.Font.Oswald,
		maxText = 40, -- (Lane C) was 12: the "big comic count" drew 12 px, under 10 on a phone's scale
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
		Font = Enum.Font.Oswald,
		maxText = 22, -- (Lane C) was 14
	})
	wordText.Parent = holder
	CombatClient.Combo:Connect(onCombo)
	place()
	Kit.LayoutChanged:Connect(place)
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
