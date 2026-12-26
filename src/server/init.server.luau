-- Capeline server boot (spec: Server lifecycle and Services). Order matters: the live balance before any
-- service is required (WP8, BalanceService), then the city first (the drone AI
-- reads its heights), then remotes, heroes, movement checks, enemies, combat, abilities, economy, gear and
-- perks, safehouses and beacons, destruction (buildings, vehicles, citizens), world activity (sites,
-- incidents, contracts, events, the world boss, the clock), the story (choices and rewards, the opening,
-- mission pockets, side quests), PvP and safety (the flag, Fame, strikes and reports, Downed and defeats),
-- the creator, HQ and shops (M9), settings and squads (M10), analytics (M12), then saves (a loaded profile fires into all of those), and the Studio-only tools.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Studio only: copy every server error to ReplicatedStorage.ServerErrors, so the loading screen can show it
-- on screen (no digging through the Output window). Connected first, before any require can fail.
if RunService:IsStudio() then
	local log = Instance.new("StringValue")
	log.Name = "ServerErrors"
	log.Parent = ReplicatedStorage
	game:GetService("ScriptContext").Error:Connect(function(message, trace)
		log.Value = string.sub(log.Value .. message .. "\n" .. trace .. "\n", -3000)
	end)
end

local Config = require(ReplicatedStorage:WaitForChild("Config"))
-- WP8: live tuning first, before any other service is required, so every module reads the tuned numbers
-- from its first line (Balance_v<N>; any trouble or no answer in Config.Balance.timeout s runs the bundled
-- Config). Never throws.
local BalanceService = require(script:WaitForChild("Services"):WaitForChild("BalanceService"))
BalanceService.load()
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local Services = script:WaitForChild("Services")
local PerfMonitor = require(Services.PerfMonitor)
local CityBuilder = require(Services.CityBuilder)
local HeroService = require(Services.HeroService)
local HeroBody = require(Services.HeroBody)
local MoveGuard = require(Services.MoveGuard)
local EnemyService = require(Services.EnemyService)
local CombatService = require(Services.CombatService)
local MinionService = require(Services.MinionService) -- summoned minions (the Nature path, 2026-11-21)
local TimeService = require(Services.TimeService) -- the Time path's Rewind trail (2026-11-21)
local PortalService = require(Services.PortalService) -- Space's Portal Gate (the rework, 2026-11-21)
local BlockService = require(Services.BlockService)
local BrawlService = require(Services.BrawlService) -- 2026-12-25: limbs, finishers, clashes, air combos (Duet doc 3D)
local SignService = require(Services.SignService) -- 2026-12-25: billboards come down when their supports break
local RagdollService = require(Services.RagdollService) -- 2026-12-25: beaten heroes fall like bodies (Duet doc 3E)
local ThrowService = require(Services.ThrowService)
local MoveActService = require(Services.MoveActService)
local AbilityService = require(Services.AbilityService)
local DataService = require(Services.DataService)
local EconomyService = require(Services.EconomyService)
local GearService = require(Services.GearService)
local PerkService = require(Services.PerkService)
local SafehouseService = require(Services.SafehouseService)
local BeaconService = require(Services.BeaconService)
local BuildingService = require(Services.BuildingService)
local CraterService = require(Services.CraterService)
local VehicleService = require(Services.VehicleService)
local CitizenService = require(Services.CitizenService)
local NpcLookService = require(Services.NpcLookService)
local CatalogLookService = require(Services.CatalogLookService)
local AvatarService = require(Services.AvatarService)
local SiteKit = require(Services.SiteKit)
local PhaseService = require(Services.PhaseService) -- missions lane: private story runs on the map
local IncidentService = require(Services.IncidentService)
local ContractService = require(Services.ContractService)
local EventService = require(Services.EventService)
local BossService = require(Services.BossService)
local UnderwaterService = require(Services.UnderwaterService)
local ClockService = require(Services.ClockService)
local WeatherService = require(Services.WeatherService)
local SpaceService = require(Services.SpaceService)
local StoryService = require(Services.StoryService)
local OpeningService = require(Services.OpeningService)
local MissionService = require(Services.MissionService)
local CinemaService = require(Services.CinemaService) -- lore step 7: the seen set
local NewsService = require(Services.NewsService) -- lore step 7: the in-city news
local TaskForceService = require(Services.TaskForceService)
local NemesisService = require(Services.NemesisService)
local RivalService = require(Services.RivalService) -- 2026-12-18: rival heroes and villains
local MentorService = require(Services.MentorService)
local BadgeService = require(Services.BadgeService)
local CollectService = require(Services.CollectService)
local LoreService = require(Services.LoreService)
local RoguesService = require(Services.RoguesService) -- the Rogues File (the Journal's ROGUES tab)
local ContestService = require(Services.ContestService)
local PassService = require(Services.PassService)
local TravelStyleService = require(Services.TravelStyleService)
local SideQuestService = require(Services.SideQuestService)
local FlagService = require(Services.FlagService)
local ImpactService = require(Services.ImpactService)
local FameService = require(Services.FameService)
local GuardService = require(Services.GuardService)
local DeathService = require(Services.DeathService)
local CreatorService = require(Services.CreatorService)
local HqService = require(Services.HqService)
local HallService = require(Services.HallService) -- hero-hall: Crane's Hero Hall
local CraneLiftService = require(Services.CraneLiftService) -- gaps132: lifts up the Docks cranes and Crane Tower
local HangoutService = require(Services.HangoutService) -- EL 737: the city's hangouts
local VisitService = require(Services.VisitService) -- WP12: visit a friend's HQ
local ShopService = require(Services.ShopService)
local RepService = require(Services.RepService) -- lore step 12: the city remembers
local PurchaseService = require(Services.PurchaseService)
local SettingsService = require(Services.SettingsService)
local SquadService = require(Services.SquadService)
local TeleportHub = require(Services.TeleportHub) -- Everything Left 357, 501: joins and party hops
local ServerLink = require(Services.ServerLink) -- Everything Left 356: talk between servers
local PlotService = require(Services.PlotService) -- Everything Left 487: the weekly villain plot
local JobService = require(Services.JobService) -- Everything Left 492: the Scout and HQ Operator jobs
local ControlService = require(Services.ControlService) -- Everything Left 490: map control
local WeaponService = require(Services.WeaponService)
local DailyService = require(Services.DailyService) -- WP1: the daily login streak and daily quests
local PromoService = require(Services.PromoService) -- WP10: the group-join piece and creator codes
local Analytics = require(Services.Analytics)
local AnalyticsHooks = require(Services.AnalyticsHooks)
local FavoriteService = require(Services.FavoriteService) -- WP4: the favorite prompt, once per account
local BoardService = require(Services.BoardService) -- WP2: the weekly boards
local RideService = require(Services.RideService) -- EL 879: car and tram surfing, the hero carry
local TitanService = require(Services.TitanService) -- 2026-12-25: climbing the giants, tearing parts off, the finish
local TrialService = require(Services.TrialService) -- EL 879: the mobility time trials
local LoadBots = require(Services.LoadBots)
local DevService = require(Services.DevService)
local AutoTest = require(Services.AutoTest)
local AfkService = require(Services.AfkService)
local StealthService = require(Services.StealthService) -- sight cones, sneaking, takedowns, the Rogue's cloak
local DarkService = require(Services.DarkService) -- the Dark path's darkness and shade test (2026-11-21)

print(string.format("[Capeline] boot, balance %s, build %s", BalanceService.tag(), Config.Version.build))
local t0 = os.clock()
-- Each step runs on its own: one failing service is reported (in Studio, on screen) and the rest still
-- start, so a single bug never leaves an empty world
local function report(text: string)
	warn(text)
	local log = ReplicatedStorage:FindFirstChild("ServerErrors") :: StringValue?
	if log then
		log.Value = string.sub(log.Value .. text .. "\n", -3000)
	end
end
-- (2026-11-27, nate: "i loaded the game and this is all i see, unplayable": an empty sky and no hero) a step that
-- yields and never comes back held every later step, so no profile loaded and no hero ever spawned, with nothing on
-- screen to say why. Each step now has a time budget: past it, the step keeps running on its own, the rest start
-- without it, and the screen (ErrorBox, Studio only) shows which step and the exact line it waits on. The step
-- running now is ReplicatedStorage's BootStep attribute ("ready" when done), which the loading card waits on.
local BUDGET = { CityBuilder = 60, DataService = 30 }
local function boot(name: string, fn: (...any) -> ...any, ...: any)
	ReplicatedStorage:SetAttribute("BootStep", name)
	local args = table.pack(...)
	local done = false
	local began = os.clock()
	local thread = task.spawn(function()
		local ok, err = xpcall(fn, debug.traceback, table.unpack(args, 1, args.n))
		done = true
		if not ok then
			report(string.format("[Capeline] %s failed to start: %s", name, tostring(err)))
		end
	end)
	local limit = BUDGET[name] or 15
	while not done and os.clock() - began < limit do
		task.wait(0.1)
	end
	if not done then
		report(
			string.format(
				"[Capeline] %s is still starting after %d s; the rest start without it. It waits at:\n%s",
				name,
				limit,
				debug.traceback(thread)
			)
		)
	elseif os.clock() - began > 3 then
		print(string.format("[Capeline] %s took %.1f s to start", name, os.clock() - began))
	end
end

boot("CityBuilder", CityBuilder.build)
Net.initServer()
boot("PerfMonitor", PerfMonitor.init)
boot("HeroService", HeroService.init)
boot("HeroBody", HeroBody.init) -- before any character loads
boot("MoveGuard", MoveGuard.init)
boot("EnemyService", EnemyService.init, CityBuilder.heightAt)
boot("CombatService", CombatService.init)
boot("MinionService", MinionService.init) -- after CombatService: it sets the summon hook
boot("TimeService", TimeService.init) -- after CombatService: it sets the rewind hook
boot("PortalService", PortalService.init) -- after CombatService: it sets the portal hook
boot("BlockService", BlockService.init) -- H1: block, breaker, interrupt
boot("AbilityService", AbilityService.init)
boot("EconomyService", EconomyService.init)
boot("GearService", GearService.init)
boot("PerkService", PerkService.init)
boot("SafehouseService", SafehouseService.init)
boot("BeaconService", BeaconService.init)
boot("BuildingService", BuildingService.init)
boot("CraterService", CraterService.init) -- fix-destroy: ground craters (terrain dug, part ground drawn)
EnemyService.useHoles(CraterService.holeFloor) -- (polish pass 27) robots on foot walk into real holes
BuildingService.Fell:Connect(EnemyService.floorGone) -- (polish pass 37) robots fall with a building's floor
boot("VehicleService", VehicleService.init)
boot("ThrowService", ThrowService.init) -- H3: pick up and throw (after the city and its vehicles)
boot("MoveActService", MoveActService.init) -- the 20 mobility moves (nate 2026-11-20)
boot("CitizenService", CitizenService.init)
boot("NpcLookService", NpcLookService.init) -- the robots' Roblox hair
boot("CatalogLookService", function()
	CatalogLookService.init() -- the heroes' Roblox catalog hair and facial hair
	CatalogLookService.Loaded:Connect(function()
		for _, player in game:GetService("Players"):GetPlayers() do
			pcall(GearService.refresh, player) -- every look rebuilds with its catalog items in
		end
	end)
end)
boot("AvatarService", AvatarService.init) -- heroes wear the player's own avatar plus hero gear
boot("SiteKit", SiteKit.init)
boot("PhaseService", PhaseService.init)
boot("IncidentService", IncidentService.init)
boot("ContractService", ContractService.init)
boot("EventService", EventService.init)
boot("BossService", BossService.init)
boot("UnderwaterService", UnderwaterService.init)
boot("ClockService", ClockService.init)
boot("WeatherService", WeatherService.init) -- lightning storms strike roofs (Config.Weather.strikes)
boot("SpaceService", SpaceService.init) -- the orbit zone, planet travel, Calder and the alien planet
boot("StoryService", StoryService.init)
boot("OpeningService", OpeningService.init)
boot("MissionService", MissionService.init)
boot("CinemaService", CinemaService.init)
boot("NewsService", NewsService.init)
boot("TaskForceService", TaskForceService.init) -- H4: the Task Force board and quick join
boot("NemesisService", NemesisService.init) -- H5: your nemesis
boot("RivalService", RivalService.init) -- 2026-12-18: rival challenges and the Duel Board
boot("MentorService", MentorService.init) -- H6: mentors
boot("BadgeService", BadgeService.init) -- H7: badges, titles, accolades
boot("CollectService", CollectService.init) -- H7: collections
boot("LoreService", LoreService.init) -- side-content: lore pages at the landmarks
boot("RoguesService", RoguesService.init) -- the Rogues File: pages from defeats, gold boss pages, milestones
boot("ContestService", ContestService.init) -- H7: costume contests
boot("PassService", PassService.init) -- H8: the Hero Pass and the weekly episode
boot("TravelStyleService", TravelStyleService.init) -- H8: travel power styles
boot("SideQuestService", SideQuestService.init)
boot("FlagService", FlagService.init)
boot("ControlService", ControlService.init) -- EL 490: after FlagService and CityBuilder (its rings go into the flag's zones)
boot("StealthService", StealthService.init) -- 2026-11-21: after Mission, Flag and Combat
boot("DarkService", DarkService.init) -- after Combat and Stealth: it sets their shade and dark hooks
boot("ImpactService", ImpactService.init) -- 2026-11-19: rams and throws break walls (after Building and Flag)
boot("FameService", FameService.init)
boot("GuardService", GuardService.init)
boot("DeathService", DeathService.init)
boot("CreatorService", CreatorService.init)
boot("HqService", HqService.init)
boot("CraneLiftService", CraneLiftService.init)
boot("HallService", HallService.init) -- hero-hall: the Hall's prompts, lifts, dummies, Burst Test, launch pad
boot("HangoutService", HangoutService.init) -- EL 737: the diner, the bar, the rec room and Crane Tower's lobby
boot("VisitService", VisitService.init) -- WP12: after HqService (it draws the copies) and GuardService
boot("ShopService", ShopService.init)
boot("RepService", RepService.init) -- lore step 12: reputation tiers, side rewards, the city's reactions
boot("PurchaseService", PurchaseService.init)
boot("SettingsService", SettingsService.init)
boot("SquadService", SquadService.init)
boot("TeleportHub", TeleportHub.init) -- after SquadService (the party helper reads squads)
boot("ServerLink", ServerLink.init) -- after NewsService and TeleportHub
boot("PlotService", PlotService.init) -- after PassService and EventService; before DataService (the roll on load)
boot("JobService", JobService.init) -- EL 492: before DataService (a loaded hero gets its ops seed and JobState)
boot("WeaponService", WeaponService.init)
boot("DailyService", DailyService.init) -- WP1: before DataService (a loaded profile counts the day)
boot("PromoService", PromoService.init) -- WP10: before DataService (a loaded profile checks the group)
boot("Analytics", Analytics.init)
boot("AnalyticsHooks", AnalyticsHooks.init)
boot("BalanceService", BalanceService.init) -- WP8: balance_live once per session (after Analytics)
boot("FavoriteService", FavoriteService.init)
boot("BoardService", BoardService.init) -- WP2: the weekly boards (before DataService: the claim on join)
boot("RideService", RideService.init) -- EL 879: after SquadService and FlagService (the carry's rules)
boot("TitanService", TitanService.init) -- after BossService (its hooks and events) and DeathService
boot("TrialService", TrialService.init) -- EL 879: after RideService (it chains MoveGuard.onReset) and BoardService
boot("BrawlService", BrawlService.init) -- 2026-12-25: after Combat, Throw, Citizen, Impact, Building and Ride (it sets their hooks)
boot("SignService", SignService.init) -- 2026-12-25: after CityBuilder, Building and Combat
boot("RagdollService", RagdollService.init) -- 2026-12-25: after DeathService and SafehouseService
boot("DataService", DataService.init) -- last of the game services: profile loads fire into the handlers above
boot("LoadBots", LoadBots.init)
boot("DevService", DevService.init)
boot("AutoTest", AutoTest.init) -- (gaps124) the owner's LIVE CHECK
boot("AfkService", AfkService.init) -- (gaps125) away players: the plate's AFK, the boss never lands for them
-- Characters load only once the world and every service are up (the place starts with CharacterAutoLoads
-- off), so nobody spawns over an empty world and falls
Players.CharacterAutoLoads = true
ReplicatedStorage:SetAttribute("BootStep", "ready")
for _, player in Players:GetPlayers() do
	if not player.Character then
		-- a failed load was swallowed before (an empty sky, no hero, no error); it is reported now and tried again
		-- (Roblox never spawns a player who is already in when CharacterAutoLoads turns on)
		task.spawn(function()
			for try = 1, 3 do
				if player.Character or player.Parent == nil then
					return
				end
				local ok, err = pcall(player.LoadCharacter, player)
				if ok then
					return
				end
				report(
					string.format(
						"[Capeline] %s's hero failed to load (try %d): %s",
						player.Name,
						try,
						tostring(err)
					)
				)
				task.wait(3)
			end
		end)
	end
end
print(
	string.format(
		"[Capeline] hub ready in %.2f s (%d parts; the outskirts build in the background)",
		os.clock() - t0,
		CityBuilder.builtParts
	)
)
