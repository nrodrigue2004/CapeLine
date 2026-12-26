-- Capeline client boot. Waits for every remote once, then starts the controllers, effects and screens in
-- dependency order.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

-- gaps149 (nate: "get rid of the Roblox health bar that pops up in top right, we already have our own"): the
-- status card is the health bar, so Roblox's top-bar one stays off (CaptureMode turns it off again after a shot)
pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

Net.waitForRemotes()

local State = require(script.State)
local Controllers = script.Controllers
local Fx = script.Fx
local Ui = script.Ui

-- Studio only, first of all: every error on screen as it happens (nate 2026-11-23, no Output panel for him)
local ErrorBox = require(script.Controllers.ErrorBox)
task.spawn(ErrorBox.init)

local QualityController = require(Controllers.QualityController)
local CityProps = require(Controllers.CityProps)
local PocketDecor = require(Controllers.PocketDecor)
local InputController = require(Controllers.InputController)
local MoveController = require(Controllers.MoveController)
local GroundGuard = require(Controllers.GroundGuard)
local CameraController = require(Controllers.CameraController)
local EnemyRenderer = require(Controllers.EnemyRenderer)
local CitizenRenderer = require(Controllers.CitizenRenderer)
local HeroAnimator = require(Controllers.HeroAnimator)
local NpcGestures = require(Controllers.NpcGestures)
local CursorClient = require(Controllers.CursorClient) -- gaps129: the comic mouse cursor
local WorldClient = require(Controllers.WorldClient)
local DeepClient = require(Controllers.DeepClient)
local SpaceClient = require(Controllers.SpaceClient) -- the orbit zone and planet travel (Config.Space)
local StoryClient = require(Controllers.StoryClient)
local PvpClient = require(Controllers.PvpClient)
local HqClient = require(Controllers.HqClient)
local HallClient = require(Controllers.HallClient) -- hero-hall: Crane's Hero Hall
local HangoutClient = require(Controllers.HangoutClient) -- EL 737: the diner, the bar, the rec room, the lobby
local AudioController = require(Controllers.AudioController)
local IdleWatch = require(Controllers.IdleWatch)
local Telemetry = require(Controllers.Telemetry)
local FavoritePrompt = require(Controllers.FavoritePrompt) -- WP4: the favorite prompt after a first boss win
local JuiceFx = require(Fx.JuiceFx)
local Juice = require(Fx.Juice)
local CombatFx = require(Fx.CombatFx)
local MoveFx = require(Fx.MoveFx)
local TravelFx = require(Fx.TravelFx) -- the city answers a fast pass: dust, rattling windows, car alarms, the big boom (2026-12-25)
local SpeedFx = require(Fx.SpeedFx) -- cinematic movement: wind streaks, the boom ring, close passes, super landings
local FeelFx = require(Fx.FeelFx) -- the feel moves: slide sparks, roll dust, kicks, vaults, bounces, dolphin, pole
local MoveAudio = require(Fx.MoveAudio) -- the sounds pass: pound, bounce, splash, dash, sonic boom, the Super Speed rush
local SwingFx = require(Fx.SwingFx) -- the Swing's lines, shots, misses and whooshes (2026-11-19)
local IceFx = require(Fx.IceFx) -- gap polish 2026-11-19: the Snow Wall, Ice Slide and raft looks
local AuraFx = require(Fx.AuraFx)
local RageFx = require(Fx.RageFx) -- 2026-11-21: the Rage perk's heat on every hero
local EyeBeamFx = require(Fx.EyeBeamFx) -- 2026-11-21: eye beams' twin rays, eye glow and the cast pose
local TetherFx = require(Fx.TetherFx)
local SwingTrailFx = require(Fx.SwingTrailFx)
local BuildingFx = require(Fx.BuildingFx)
local CityLife = require(Fx.CityLife)
local PickVoices = require(Fx.PickVoices)
local ParkLife = require(Fx.ParkLife)
local LitWindows = require(Fx.LitWindows)
local LampGlow = require(Fx.LampGlow)
local MissionShots = require(Fx.MissionShots)
local ArenaDress = require(Fx.ArenaDress)
local SiteDress = require(Fx.SiteDress)
local FarSkyline = require(Fx.FarSkyline) -- 2026-11-21: the buildings past the streaming radius
local WaterSurface = require(Fx.WaterSurface)
local HighlightBudget = require(Fx.HighlightBudget)
local ImpactFx = require(Fx.ImpactFx) -- 2026-11-19: rams and throws through walls
local MoveActClient = require(Controllers.MoveActClient) -- the 20 mobility moves (nate 2026-11-20)
local GroundFx = require(Fx.GroundFx) -- fix-destroy: ground craters
local VehicleFx = require(Fx.VehicleFx)
local VehicleRig = require(Fx.VehicleRig) -- gap-vehicles: wheels roll and steer, bodies sway
local WorldFx = require(Fx.WorldFx)
local ActivityFx = require(Fx.ActivityFx)
local StoryFx = require(Fx.StoryFx)
local PrologueFx = require(Fx.PrologueFx)
local IntroFilmFx = require(Fx.IntroFilm) -- the intro film (list-combat 2026-11-20)
local PrologueVideo = require(Fx.PrologueVideo) -- the prologue as a pre-rendered film (EL 831)
local PrologueQte = require(Fx.PrologueQte) -- fix-flow: the rooftop chase as quick-time prompts
local QteHud = require(Ui.QteHud)
local FakeBossHud = require(Ui.FakeBossHud) -- the prologue's Skylance boss bar (2026-11-21)
local PvpFx = require(Fx.PvpFx)
local EmoteFx = require(Fx.EmoteFx)
local CombatClient = require(Controllers.CombatClient)
local GadgetClient = require(Controllers.GadgetClient)
local BlockClient = require(Controllers.BlockClient) -- H1: block, breaker, interrupt
local GuardFx = require(Fx.GuardFx)
local FormFx = require(Fx.FormFx)
local MinionFx = require(Fx.MinionFx) -- summoned minions (the Nature path's plant creatures, 2026-11-21)
local MorphFx = require(Fx.MorphFx) -- the Morph path's creature shells, extra arms and morph bursts (2026-11-21)
local GaleFx = require(Fx.GaleFx) -- the Gale path's cyclone, funnel debris and vacuum inrush (2026-11-23)
local EnergyFx = require(Fx.EnergyFx) -- the Energy path's sink shells, burning outlines, primed things, hex panels (2026-11-21)
local MimicFx = require(Fx.MimicFx) -- the Mimic path's skins, guises and giant copy (2026-11-21)
local CapeSway = require(Fx.CapeSway)
local WeatherFx = require(Fx.WeatherFx)
local SetMotion = require(Fx.SetMotion)
local ChargeFx = require(Fx.ChargeFx) -- H2: charge-up powers
local ThrowClient = require(Controllers.ThrowClient) -- H3: pick up and throw
local LockClient = require(Controllers.LockClient) -- nate's playtest 2026-11-19: soft and hard lock-on
local StealthClient = require(Controllers.StealthClient) -- 2026-11-21: sneak, takedowns, the Rogue's cloak
local StealthFx = require(Fx.StealthFx)
local StealthHud = require(Ui.StealthHud)
local ComboHud = require(Ui.ComboHud) -- the combo counter (hit feel, EL 839)
local ThrowFx = require(Fx.ThrowFx)
local CraterDecor = require(Fx.CraterDecor) -- lore step 9: the Crater's loose lab debris, per preset
local TravelClient = require(Controllers.TravelClient)
local Hud = require(Ui.Hud)
local LoadoutScreen = require(Ui.LoadoutScreen)
local GearScreen = require(Ui.GearScreen)
local Toasts = require(Ui.Toasts)
local MapScreen = require(Ui.MapScreen)
local WorldHud = require(Ui.WorldHud)
local ContractBoard = require(Ui.ContractBoard)
local TaskForceHud = require(Ui.TaskForceHud) -- H4: the Task Force board
local NemesisHud = require(Ui.NemesisHud) -- H5: the WANTED poster and taunts
local RivalHud = require(Ui.RivalHud) -- 2026-12-18: rival challenges and the Duel Board
local NemesisFx = require(Fx.NemesisFx)
local MentorHud = require(Ui.MentorHud) -- H6: the mentor card, picker and panels
local MentorFx = require(Fx.MentorFx)
local BadgeHud = require(Ui.BadgeHud) -- H7: the Badge Book, collections and titles
local HelpHud = require(Ui.HelpHud) -- HOW TO PLAY (Everything Left 86)
local InviteHud = require(Ui.InviteHud) -- INVITE FRIENDS (Everything Left 350)
local WhatsNewHud = require(Ui.WhatsNewHud) -- WHAT'S NEW (Everything Left 688)
local ContestHud = require(Ui.ContestHud) -- H7: costume contests
local CollectClient = require(Controllers.CollectClient) -- H7: collection sparkles and the scanner marker
local LoreClient = require(Controllers.LoreClient) -- side-content: the lore pages' books and caption cards
local SideOnly = require(Controllers.SideOnly) -- side-content: hides the other side's quest givers
local PhaseClient = require(Controllers.PhaseClient) -- missions lane: hides other runs' private pieces
local PassHud = require(Ui.PassHud) -- H8: the Hero Pass, the episode and travel styles
local BoardHud = require(Ui.BoardHud) -- WP2: the weekly boards and the plaza board
local DailyHud = require(Ui.DailyHud) -- WP1: the daily streak card and the daily quest tracker
local ReturnHud = require(Ui.ReturnHud) -- retention pass: the WELCOME BACK card and the TO DO button
local TravelStyleFx = require(Fx.TravelStyleFx) -- H8: travel styles on every screen
local StoryHud = require(Ui.StoryHud)
local GuideHud = require(Ui.GuideHud) -- lore step 6: the guides' line box
local MoveTutor = require(Ui.MoveTutor) -- first-30: NEW MOVE cards and move names
local GuideClient = require(Controllers.GuideClient) -- lore step 6: stage lines, Patch's radio, Lodestar
local Journal = require(Ui.Journal)
local PvpHud = require(Ui.PvpHud)
local Plates = require(Ui.Plates)
local PromptCard = require(Ui.PromptCard) -- gaps129: every prompt as a comic card
local CreatorScreen = require(Ui.CreatorScreen)
local WeaponRack = require(Ui.WeaponRack)
local ShopHud = require(Ui.ShopHud)
local HqHud = require(Ui.HqHud)
local SettingsClient = require(Controllers.SettingsClient)
local SquadClient = require(Controllers.SquadClient)
local SettingsMenu = require(Ui.SettingsMenu)
local SquadHud = require(Ui.SquadHud)
local BrawlClient = require(Controllers.BrawlClient) -- 2026-12-25: finishers, clashes, air combos, weapon and friend throws
local RagdollClient = require(Controllers.RagdollClient) -- 2026-12-25: a beaten hero falls like a body
local BrawlFx = require(Fx.BrawlFx) -- 2026-12-25: how the interactive fighting looks
local RideClient = require(Controllers.RideClient) -- EL 879: car and tram surfing, carrying a squadmate
local TitanClient = require(Controllers.TitanClient) -- 2026-12-25: climbing the giants, tearing them apart, the finish
local TrialClient = require(Controllers.TrialClient) -- EL 879: the mobility time trials (inits Ui.TrialHud)
local LinkClient = require(Controllers.LinkClient) -- Everything Left 356, 357: other servers and joins
local JoinHud = require(Ui.JoinHud) -- Everything Left 357: the confirm card, boss alert and teleport cover
local PlotClient = require(Controllers.PlotClient) -- Everything Left 487: the weekly villain plot
local JobClient = require(Controllers.JobClient) -- Everything Left 492: the Scout and HQ Operator jobs
local JobHud = require(Ui.JobHud)
local JobFx = require(Fx.JobFx)
local ControlClient = require(Controllers.ControlClient) -- Everything Left 490: map control
local ControlFx = require(Fx.ControlFx)
local Radar = require(Ui.Radar)
local MainMenu = require(Ui.MainMenu)
local PhotoMode = require(Ui.PhotoMode)
local Kit = require(Ui.Kit)
local DevPanel = require(Ui.DevPanel)
local CinemaClient = require(Controllers.CinemaClient) -- lore step 7: the one cutscene player
local CinemaHud = require(Ui.CinemaHud) -- lore step 7: letterbox, SKIP, comic pages, name cards, finisher screen
local NewsHud = require(Ui.NewsHud) -- lore step 7: the big screens and the corner TV
local FinisherFx = require(Fx.FinisherFx) -- lore step 7: slow-mo finishers
local BossFightFx = require(Fx.BossFightFx) -- EL 884: every boss fight's entrance, wind-ups, openings, staggers, finish
local ImpactFrameFx = require(Fx.ImpactFrameFx) -- first-30: the big blows' black and white impact frames
local KoFx = require(Fx.KoFx) -- first-30: the knockout blow

State.init()
QualityController.init()
CityProps.init() -- the city kit's street props near the camera, within the preset's budget
PocketDecor.init() -- the pockets' kit dressing above tier 1, lights and props, within the preset's budget
InputController.init()
MoveController.init()
GroundGuard.init() -- holds the hero still until the ground under a spawn or a server move has streamed in
CameraController.init()
CinemaClient.init()
-- (nate's playtest 2026-11-21) a scene's camera never sits inside a car or a person: no car driven and no
-- citizen drawn right at the lens, and anything else moving there faded on this device (Config.Cinema.camera.clear)
do
	local CamClear = require(Controllers.CamClear)
	local K = Config.Cinema.camera.clear
	CinemaClient.onLens = function(at: Vector3?)
		CityLife.clearAt, CityLife.clearRadius = at, K.gap
		CitizenRenderer.clearAt, CitizenRenderer.clearRadius = at, K.people
		CamClear.fadeNear(at)
	end
end
EnemyRenderer.init()
CitizenRenderer.init()
WorldClient.init()
DeepClient.init()
SpaceClient.init()
StoryClient.init()
PvpClient.init()
AudioController.init()
-- first-30 (nate 2026-11-20: "Music should change according to context"): what is going on, for Shared.MusicPlan
do
	local lastDealt = -math.huge
	CombatClient.HitConfirm:Connect(function()
		lastDealt = os.clock()
	end)
	AudioController.musicContext = function()
		local now = os.clock()
		local taken = CinemaClient.lastHit or 0
		local last = math.max(lastDealt, if taken > 0 then taken else -math.huge)
		local near: number? = nil
		local char = Players.LocalPlayer.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and now - last <= Config.Audio.musicContext.combatNear then
			for _, p in EnemyRenderer.each() do
				local d = (p - root.Position).Magnitude
				if near == nil or d < near then
					near = d
				end
			end
		end
		return {
			menu = MainMenu.isOpen() or CreatorScreen.isOpen(),
			opening = if StoryClient.inOpening() then StoryClient.openingStep() else nil,
			scene = CinemaClient.playing(),
			hq = HqClient.inside(),
			hangout = HangoutClient.track(),
			underwater = DeepClient.underwater,
			mission = StoryClient.inMission(),
			hitAgo = if last > -math.huge then now - last else nil,
			enemyNear = near,
		}
	end
end
JuiceFx.init()
Juice.init()
CombatFx.init()
MoveFx.init()
MoveAudio.init()
SpeedFx.init()
TravelFx.init()
FeelFx.init()
SwingFx.init()
IceFx.init()
AuraFx.init()
RageFx.init()
EyeBeamFx.init()
BuildingFx.init()
CityLife.init() -- the living world: traffic, pigeons, steam, flags, news drones, shop lights, prop bursts
PickVoices.init() -- 2026-11-24: calm citizens near you remember your story picks out loud
ParkLife.init() -- the city park: joggers, dogs, picnics, buskers, ducks, rowboats, the carousel, fountains, splashes
LitWindows.init() -- shapes-2: the kit fronts' windows light up after dusk
LampGlow.init() -- EL 856: the nearest street lamps pool warm light on the pavement after dusk
MissionShots.init() -- EL 842: a mission opens on a sweeping shot with its card and ends on an orbit
ArenaDress.init() -- EL 888: barricades, flashing police lamps and sweeping searchlights round a world boss's arena
SiteDress.init() -- EL 888: Harbour Bridge's lamps and bulb cables, Crane Tower's boards and flags, the plant's sign and floodlights
FarSkyline.init() -- 2026-11-21: stand-ins for the hub buildings not streamed in, with window bands
WaterSurface.init() -- shapes-2: pools, ponds and fountains ripple
HighlightBudget.init() -- Lane C mobile8: the preset's share of Highlight outlines, your own hero's first
ImpactFx.init()
MoveActClient.init()
GroundFx.init()
VehicleFx.init()
VehicleRig.init()
WorldFx.init()
ActivityFx.init()
StoryFx.init()
PrologueFx.init()
IntroFilmFx.init()
PrologueVideo.init()
QteHud.init()
FakeBossHud.init()
PrologueQte.init()
PvpFx.init()
CombatClient.init()
BlockClient.init()
GuardFx.init()
FormFx.init()
MinionFx.init()
EnergyFx.init()
GaleFx.init()
MorphFx.init()
MimicFx.init()
CapeSway.init()
WeatherFx.init()
SetMotion.init()
ChargeFx.init()
ThrowClient.init() -- after BlockClient: it wraps CombatClient.blocked
LockClient.init() -- after CombatClient and WorldFx: it aims casts (CombatClient.lockAim) and frames the camera
StealthClient.init() -- after ThrowClient: it wraps CombatClient.blocked and owns B while a takedown prompt shows
ThrowFx.init()
CraterDecor.init()
HeroAnimator.init()
NpcGestures.init()
CursorClient.init()
TetherFx.init()
SwingTrailFx.init() -- the weapons' swing trails, lit during their moves (list-combat)
HqClient.init()
HallClient.init()
HangoutClient.init()
EmoteFx.init()
GadgetClient.init()
Hud.init()
LoadoutScreen.init()
GearScreen.init()
ContractBoard.init()
TaskForceHud.init()
NemesisHud.init()
RivalHud.init()
NemesisFx.init()
MentorHud.init()
MentorFx.init()
BadgeHud.init()
HelpHud.init()
InviteHud.init()
WhatsNewHud.init()
ContestHud.init()
CollectClient.init()
LoreClient.init()
SideOnly.init()
PhaseClient.init()
PassHud.init()
BoardHud.init()
DailyHud.init()
ReturnHud.init()
TravelStyleFx.init()
Toasts.init()
-- pt-ui (2026-11-19): a cast or a landed hit is fighting, so non-urgent popups wait (Ui.Popups; hits taken come
-- from CinemaClient.lastHit)
do
	local Popups = require(Ui.Popups)
	CombatClient.Cast:Connect(Popups.fought)
	CombatClient.HitConfirm:Connect(Popups.fought)
end
MapScreen.init()
PlotClient.init() -- before WorldHud and the Journal (they read it)
JobClient.init() -- EL 492: before the Journal and the Radar (they read it)
JobHud.init()
JobFx.init() -- the Scout sweep's markers, a job rank up's juice
ControlClient.init() -- EL 490: before the Radar
ControlFx.init() -- the control points' rings, columns and signs
WorldHud.init()
CreatorScreen.init()
WeaponRack.init()
GuideHud.init()
CinemaHud.init()
StoryHud.init()
NewsHud.init()
FinisherFx.init()
BossFightFx.init()
ImpactFrameFx.init()
KoFx.init() -- first-30: a robot you take down lands as the big blow
StealthFx.init() -- after ImpactFrameFx and HeroAnimator
StealthHud.init()
ComboHud.init()
GuideClient.init()
MoveTutor.init()
Journal.init()
PvpHud.init()
Plates.init()
PromptCard.init()
ShopHud.init()
HqHud.init()
TravelClient.init()
SettingsClient.init()
SquadClient.init()
SettingsMenu.init()
LinkClient.init()
SquadHud.init()
RideClient.init() -- after ThrowClient, StealthClient and SquadClient: it wraps ThrowClient.catchTaken
TitanClient.init() -- after RideClient (it wraps MoveController.rideInput) and WorldFx
BrawlClient.init() -- 2026-12-25: after ThrowClient, StealthClient, RideClient and SquadClient: it wraps their B, blocked and ride input
BrawlFx.init() -- after EnemyRenderer, HeroAnimator and FinisherFx
RagdollClient.init() -- after HeroAnimator and MoveController
TrialClient.init()
JoinHud.init()
Radar.init()
MainMenu.init()
PhotoMode.init()
require(script.Controllers.CaptureMode).init() -- 2026-12-18: Studio-only clip capture (F8)
IdleWatch.busyCheck = function()
	return TravelClient.flying == true
		or PhotoMode.isOpen()
		or SettingsMenu.isOpen()
		or MainMenu.isOpen()
		or CreatorScreen.isOpen()
end
IdleWatch.init()
-- lore step 7: a device-started scene only plays in a quiet moment (no fight would leave the hero defenceless)
CinemaClient.context = function()
	local player = game:GetService("Players").LocalPlayer
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local pos = root and root.Position
	local nearest = math.huge
	if pos then
		for _, p in EnemyRenderer.each() do
			nearest = math.min(nearest, (p - pos).Magnitude)
		end
	end
	local b = WorldClient.boss
	local def = b and b.id and require(ReplicatedStorage:WaitForChild("Config")).Boss.bosses[b.id]
	local inBoss = def ~= nil
		and pos ~= nil
		and b.state == 3
		and (Vector3.new(b.x, pos.Y, b.z) - pos).Magnitude <= (def.arenaRadius or 200) + 100
	return {
		hitAgo = os.clock() - CinemaClient.lastHit,
		enemy = nearest,
		downed = player:GetAttribute("Downed") == true,
		pvp = player:GetAttribute("Pvp") == true,
		boss = inBoss,
		story = StoryClient.inOpening(), -- the prologue plays only its own story (nate's playtest 2026-11-18)
	}
end
Telemetry.init()
FavoritePrompt.init()
DevPanel.init()

-- the gear button opens Settings; left-handed mirrors the action buttons (one-hand keeps them right)
Hud.OpenSettings:Connect(SettingsMenu.open)
local function handed()
	Hud.setLeftHanded(SettingsClient.on("leftHanded") and not SettingsClient.on("oneHand"))
end
local function flashes()
	local on = SettingsClient.on("reduceFlashing")
	JuiceFx.reduce = on
	PhotoMode.reduce = on
end
SettingsClient.Changed:Connect(function(id)
	if id == "leftHanded" or id == "oneHand" then
		handed()
	elseif id == "reduceFlashing" then
		flashes()
	end
end)
handed()
flashes()

-- any reply from the server ends a button's waiting state (spec: every remote call shows it is pending)
State.ProfileChanged:Connect(Kit.settle)
State.Notice:Connect(Kit.settle)
State.Toast:Connect(Kit.settle)
