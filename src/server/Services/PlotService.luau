-- PlotService: Update 2's weekly villain plot (Everything Left 487; Shared.PlotRules, Config.Plots).
-- * The week's plot (PlotRules.pick, the same on every server) tilts the spawns: IncidentService.boost weighs its
--   incident templates up and EventService.weights multiplies its events into the episode's weights.
-- * Points: every count PassService makes (PassService.Counted: incidents by template, contracts, robots, world
--   bosses) and every event that paid a hero (EventService.Paid: event and event:<id>), scored by
--   PlotRules.points, go to the hero's side: heroes fill the Vigil's end, villains the Syndicate's. Bots score
--   nothing.
-- * The city-wide bar is shared by every server: every store.flushEvery s this server adds what it scored to one
--   MemoryStore hash map key for the week (UpdateAsync) and reads the total back. A server that can't reach the
--   store keeps counting its own (the panel says "this server only") and adds it in once it can.
-- * A side's new stage posts the news (plotVigil / plotSyndicate), the bar airs every newsEvery s (plotNow) and the
--   headline when the server starts the week (plotStart). Each player online when a stage is reached has it
--   marked seen (PlotRules.see); what they are owed is paid on PlotClaim or when the next week starts
--   (PlotRules.roll), in Credits, Renown and Pass XP.
-- * PlotState goes to a device when it asks (the Journal's REP tab), after its own points (at most every 2 s, for
--   the tracker row) and to everyone after each flush.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PlotRules = require(Shared:WaitForChild("PlotRules"))

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EventService = require(script.Parent.EventService)
local HeroService = require(script.Parent.HeroService)
local IncidentService = require(script.Parent.IncidentService)
local NewsService = require(script.Parent.NewsService)
local PassService = require(script.Parent.PassService)

local PlotService = {}

local P = Config.Plots
local week = 0
local plot: any? = nil
local pending = { v = 0, s = 0 } -- scored here, not yet in the store
local stored = { v = 0, s = 0 } -- the store's total at the last flush
local reached = false -- the store answered at least once this week
local stages: { v: number, s: number }? = nil -- the stages last seen (nil: not read yet this week)
local sentAt: { [Player]: number } = {}
local owedTold: { [Player]: boolean } = {}

local mapOk, map = pcall(function()
	return MemoryStoreService:GetHashMap(P.store.map)
end)

-- The city-wide totals as this server sees them
function PlotService.totals(): (number, number, boolean)
	return stored.v + pending.v, stored.s + pending.s, not reached
end

function PlotService.plot(): any?
	return plot
end

local function stagesNow(): (number, number)
	local v, s = PlotService.totals()
	return (PlotRules.stage(Config, v)), (PlotRules.stage(Config, s))
end

local function rollFor(player: Player): any?
	local profile = DataService.get(player)
	if not profile or not plot then
		return nil
	end
	local owed = PlotRules.roll(Config, profile.plot, week)
	if owed then
		EconomyService.addCredits(player, owed.credits)
		EconomyService.addRenown(player, owed.renown, true) -- (polish pass 43) a flat lump: no rookie boost
		PassService.xp(player, owed.xp, nil, "plot")
		Net.fire(
			"Toast",
			player,
			{ id = "plotPaid", last = true, credits = owed.credits, renown = owed.renown }
		)
		Analytics.event(player, "plot_reward", owed.credits, { "last", owed.effort + owed.stages })
		DataService.saveSoon(player)
	end
	if stages then
		PlotRules.see(profile.plot, stages.v, stages.s)
	end
	return profile.plot
end

local function sendState(player: Player)
	if not plot then
		return
	end
	local pp = rollFor(player)
	if not pp then
		return
	end
	sentAt[player] = os.clock()
	local v, s, localOnly = PlotService.totals()
	local vStage, vFrac = PlotRules.stage(Config, v)
	local sStage, sFrac = PlotRules.stage(Config, s)
	local hero = HeroService.get(player)
	local owed = PlotRules.owed(Config, pp)
	Net.fire("PlotState", player, {
		num = plot.num,
		week = week,
		now = os.time(),
		endsAt = PlotRules.weekEnds(os.time()),
		v = v,
		s = s,
		vStage = vStage,
		vFrac = vFrac,
		sStage = sStage,
		sFrac = sFrac,
		mine = { v = pp.v, s = pp.s },
		side = PlotRules.sideKey(hero and hero.side),
		owed = { credits = owed.credits, renown = owed.renown, xp = owed.xp },
		localOnly = localOnly,
	})
	-- a reward waiting: one toast a session pointing at the Journal
	if owed.credits > 0 and not owedTold[player] then
		owedTold[player] = true
		Net.fire("Toast", player, { id = "plotOwed" })
	end
end
PlotService.sendState = sendState

-- Score `n` counts of `key` for this player's side
function PlotService.count(player: Player, key: string, n: number?)
	if not plot then
		return
	end
	local pts = PlotRules.points(Config, plot, key) * (n or 1)
	if pts <= 0 then
		return
	end
	local hero = HeroService.get(player)
	local pp = rollFor(player)
	if not hero or not pp then
		return
	end
	local side = PlotRules.sideKey(hero.side)
	PlotRules.add(pp, side, pts)
	pending[side] += pts
	if os.clock() - (sentAt[player] or -math.huge) >= 2 then
		sendState(player)
	end
end

local function claim(player: Player)
	local profile = DataService.get(player)
	if not profile or not plot then
		return
	end
	rollFor(player)
	local got = PlotRules.claim(Config, profile.plot)
	if got.credits > 0 or got.renown > 0 or got.xp > 0 then
		EconomyService.addCredits(player, got.credits)
		EconomyService.addRenown(player, got.renown, true) -- (polish pass 43) a flat lump: no rookie boost
		PassService.xp(player, got.xp, nil, "plot")
		Net.fire("Toast", player, { id = "plotPaid", credits = got.credits, renown = got.renown })
		Analytics.event(
			player,
			"plot_reward",
			got.credits,
			{ plot and plot.id or "", got.effort + got.stages }
		)
		DataService.saveSoon(player)
	end
	sendState(player)
end

-- A new week (or the first look): the plot, its tilt and fresh tallies
local function newWeek()
	local p, _, w = PlotRules.now(Config, os.time())
	week, plot = w, p
	pending.v, pending.s, stored.v, stored.s = 0, 0, 0, 0
	reached, stages = false, nil
	IncidentService.boost = PlotRules.incidentBoost(Config, p)
	EventService.weights = function(base)
		return PlotRules.eventWeights(Config, plot, base)
	end
end

-- Add this server's points to the store and read the total back
local function flush()
	if not plot then
		return
	end
	local dv, ds = pending.v, pending.s
	local ok, total = false, nil
	if mapOk and map then
		ok, total = pcall(function()
			return map:UpdateAsync("w" .. week, function(old: any)
				local v = if type(old) == "table" and type(old.v) == "number" then old.v else 0
				local s = if type(old) == "table" and type(old.s) == "number" then old.s else 0
				return { v = v + dv, s = s + ds }
			end, P.store.ttl)
		end)
	end
	if ok and type(total) == "table" and type(total.v) == "number" and type(total.s) == "number" then
		pending.v -= dv
		pending.s -= ds
		stored.v, stored.s = total.v, total.s
		reached = true
	end
	local vStage, sStage = stagesNow()
	if stages then
		if vStage > stages.v then
			NewsService.post("plotVigil", nil, plot.num * 10 + vStage)
		end
		if sStage > stages.s then
			NewsService.post("plotSyndicate", nil, plot.num * 10 + sStage)
		end
	end
	local up = stages ~= nil and (vStage > stages.v or sStage > stages.s)
	stages = { v = vStage, s = sStage }
	for _, player in Players:GetPlayers() do
		sendState(player)
		if up then
			Net.fire("Toast", player, { id = "plotStage", num = plot.num, v = vStage, s = sStage })
		end
	end
end

function PlotService.init()
	if not P.on then
		return
	end
	newWeek()
	Net.on("PlotOpen", sendState)
	Net.on("PlotClaim", claim)
	PassService.Counted:Connect(PlotService.count)
	EventService.Paid:Connect(function(player: Player, id: string)
		PlotService.count(player, "event")
		PlotService.count(player, "event:" .. tostring(id))
	end)
	DataService.Loaded:Connect(function(player: Player)
		task.delay(7, function()
			if player.Parent then
				sendState(player)
			end
		end)
	end)
	Players.PlayerRemoving:Connect(function(player)
		sentAt[player] = nil
		owedTold[player] = nil
	end)
	task.spawn(function()
		task.wait(5)
		flush() -- the first read: this week's stages so far
		task.wait(55)
		if plot then
			NewsService.post("plotStart", nil, plot.num)
		end
		local lastNews = os.clock()
		while true do
			task.wait(P.store.flushEvery)
			if PlotRules.week(os.time()) ~= week then
				flush() -- what was scored at the end of the old week still counts there
				newWeek()
				flush()
				if plot then
					NewsService.post("plotStart", nil, plot.num)
				end
			else
				flush()
			end
			if plot and stages and os.clock() - lastNews >= P.newsEvery then
				lastNews = os.clock()
				NewsService.post("plotNow", nil, PlotRules.packNews(plot.num, stages.v, stages.s))
			end
		end
	end)
	game:BindToClose(function()
		if pending.v > 0 or pending.s > 0 then
			pcall(flush)
		end
	end)
end

return PlotService
