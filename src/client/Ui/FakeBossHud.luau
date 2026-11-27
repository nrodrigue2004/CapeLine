--!strict
-- FakeBossHud: the prologue's subway fight with Skylance on screen as a boss fight (nate's playtest 2026-11-21:
-- "Skylance fight is very disappointing"; Shared.FakeBoss, OpeningService's fight beat).
-- * A boss bar at the top while the fight runs: SKYLANCE and its title, a red fill that empties at the face crack
--   (the fight's end), the phase lines marked on it and the phase in pips.
-- * As the fight opens: its name card (CinemaHud.card). At each phase break: the phase's card word as a banner,
--   Skylance's line on its name card, a camera punch. The slow-motion hit stop
--   and impact frames come with the server's Boss.Attack phase event (FinisherFx).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local FakeBoss = require(Shared:WaitForChild("FakeBoss"))

local Kit = require(script.Parent.Kit)
local CinemaHud = require(script.Parent.CinemaHud)
local State = require(script.Parent.Parent.State)
local StoryClient = require(script.Parent.Parent.Controllers.StoryClient)
local EnemyRenderer = require(script.Parent.Parent.Controllers.EnemyRenderer)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local CombatFx = require(script.Parent.Parent.Fx.CombatFx)

local FakeBossHud = {}

local O = Config.Story.opening
local K = O.boss
local CRACK = Config.Enemies.fakes.crack

local gui: ScreenGui
local bar: Frame
local fill: Frame
local nameLabel: TextLabel
local phaseLabel: TextLabel
local shownPhase = 0
local carded = false
local cap: UISizeConstraint
local wasOn = false

-- The bar's fill for a health fraction: full at full health, empty at the face crack
function FakeBossHud.fillOf(frac: number): number
	return math.clamp((frac - CRACK) / math.max(1e-3, 1 - CRACK), 0, 1)
end

local function fakeTitle(): string
	local def = Config.Enemies[O.fight.fake]
	return (def and def.fake and def.fake.title or ""):upper()
end

local function build()
	gui = Kit.screen("FakeBoss", 34)
	gui.Enabled = false
	bar = Kit.frame({
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 58),
		Size = UDim2.new(0.46, 0, 0, 20),
		BackgroundColor3 = Kit.color.ink,
		round = false,
		ink = true,
	})
	cap = Instance.new("UISizeConstraint")
	cap.MinSize = Vector2.new(240, 20)
	cap.MaxSize = Vector2.new(560, 20)
	cap.Parent = bar
	bar.Parent = gui
	fill = Kit.frame({
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Kit.color.red,
		round = false,
		ink = false,
	})
	fill.Parent = bar
	-- the phase lines: where the next phase starts on the bar
	for _, at in K.phases do
		local tick = Kit.frame({
			Name = "PhaseLine",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(FakeBossHud.fillOf(at), 0),
			Size = UDim2.new(0, 3, 1, 0),
			BackgroundColor3 = Kit.color.paper,
			round = false,
			ink = false,
			ZIndex = 3,
		})
		tick.Parent = bar
	end
	nameLabel = Kit.label({
		Name = "Name",
		Text = O.fight.fake:upper() .. "  /  " .. fakeTitle(),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 0, -2),
		Size = UDim2.new(0.75, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.gold,
		TextStrokeTransparency = 0,
		maxText = 24,
	})
	nameLabel.Parent = bar
	phaseLabel = Kit.label({
		Name = "Phase",
		Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 0, -2),
		Size = UDim2.new(0.25, 0, 0, 24),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Kit.color.paper,
		TextStrokeTransparency = 0,
		maxText = 20,
	})
	phaseLabel.Parent = bar
end

-- (Lane C, 2026-11-27) on touch the bar takes the world boss bar's spot (TouchLayout.hud's boss box: the top of the
-- tracker's column; Kit.setHudOpts fakeBoss while it shows); centred at the top it sat over a phone's status card
local function place()
	local box = Kit.hudBoxes().boss
	if box and Kit.hudOptions().touch ~= false then
		local nameH = 26 -- the name and pips over the bar
		local h = math.clamp(box.h - nameH - 4, 20, 28)
		cap.MinSize = Vector2.new(math.min(240, box.w), h)
		cap.MaxSize = Vector2.new(560, h)
		bar.AnchorPoint = Vector2.zero
		bar.Position = UDim2.fromOffset(box.x, box.y + nameH)
		bar.Size = UDim2.fromOffset(box.w, h)
		nameLabel.Text = O.fight.fake:upper() -- the title would shrink the name on a ~200 px bar
		nameLabel.Size = UDim2.new(0.6, 0, 0, 24)
		phaseLabel.Size = UDim2.new(0.4, 0, 0, 24)
	else
		cap.MinSize = Vector2.new(240, 20)
		cap.MaxSize = Vector2.new(560, 20)
		bar.AnchorPoint = Vector2.new(0.5, 0)
		bar.Position = UDim2.new(0.5, 0, 0, 58)
		bar.Size = UDim2.new(0.46, 0, 0, 20)
		nameLabel.Text = O.fight.fake:upper() .. "  /  " .. fakeTitle()
		nameLabel.Size = UDim2.new(0.75, 0, 0, 24)
		phaseLabel.Size = UDim2.new(0.25, 0, 0, 24)
	end
end

local function pips(phase: number): string
	local n = #K.phases + 1
	return string.rep("● ", phase) .. string.rep("○ ", math.max(0, n - phase))
end

local function frame()
	local o = StoryClient.opening
	local on = StoryClient.openingStep() == "fight" and type(o.fake) == "number"
	gui.Enabled = on
	if on ~= wasOn then
		wasOn = on
		Kit.setHudOpts({ fakeBoss = on }) -- the tracker steps down under the bar on a phone (its LayoutChanged places it)
		place()
	end
	if not on then
		shownPhase, carded = 0, false
		return
	end
	local frac = 1
	local id = o.fake :: number
	local h = EnemyRenderer.healthOf(id)
	if h then
		frac = h
	end
	fill.Size = UDim2.fromScale(FakeBossHud.fillOf(frac), 1)
	local phase = tonumber(o.bossPhase) or FakeBoss.phaseOf(Config, frac)
	phaseLabel.Text = pips(phase)
	if not carded then
		carded = true
		CinemaHud.card(O.fight.fake:upper(), fakeTitle(), nil)
	end
	if phase > shownPhase then
		if shownPhase > 0 then
			-- a phase break: its word, its line, a punch (the slow-mo is FinisherFx's, from the server's event)
			local word = K.cards[phase]
			if word then
				CombatFx.banner(word, Kit.color.red, State.hero.fxStyle or "Comic")
			end
			local line = K.lines[phase]
			if line then
				-- its line on a name card (no portrait of its own yet in the comic art sheets)
				CinemaHud.card(O.fight.fake:upper() .. (if word then ": " .. word else ""), line, nil)
			end
			CameraController.punch(0.12)
		end
		shownPhase = phase
	end
end

function FakeBossHud.init()
	build()
	place()
	Kit.LayoutChanged:Connect(place)
	RunService.RenderStepped:Connect(FrameProf.wrap("FakeBossHud", frame))
end

return FakeBossHud
