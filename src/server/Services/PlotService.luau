-- PlotService: the weekly villain plot on this server (Everything Left 487, spec Update 2; Config.Plots,
-- Shared.PlotRules). PassService.count hands it every counted action (the same keys the weekly episode counts):
-- a villain's pushes the week's plot on, a hero's pushes it back. At +goal the plot is pulled off (its event hits
-- the city, the villains who pushed are paid); at -goal it is foiled (the heroes who pushed are paid). Then a
-- rest and a new round of the same plot; a new week brings the next plot.
-- Every device reads the state from Workspace attributes: Plot (the plot's id), PlotMeter (-goal to +goal),
-- PlotRest (os.time() the next round starts, 0 while one runs), PlotRounds ("villain wins-hero wins" this week).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local PlotRules = require(Shared:WaitForChild("PlotRules"))
local PassRules = require(Shared:WaitForChild("PassRules"))

local HeroService = require(script.Parent.HeroService)
local EconomyService = require(script.Parent.EconomyService)
local FameService = require(script.Parent.FameService)
local EventService = require(script.Parent.EventService)

local PlotService = {}

local P = Config.Plots
local week = -1
local plot: any = nil
local round: PlotRules.Round = PlotRules.newRound()
local restUntil = 0
local wins = { villain = 0, hero = 0 }

local function publish()
	Workspace:SetAttribute("Plot", plot and plot.id or nil)
	Workspace:SetAttribute("PlotMeter", round.meter)
	Workspace:SetAttribute("PlotRest", restUntil)
	Workspace:SetAttribute("PlotRounds", string.format("%d-%d", wins.villain, wins.hero))
end

local function newWeek(w: number)
	week = w
	plot = PlotRules.plot(P, w)
	round = PlotRules.newRound()
	restUntil = 0
	wins = { villain = 0, hero = 0 }
	publish()
end

local function finish(winner: string)
	wins[winner] += 1
	for _, who in PlotRules.paid(round, winner) do
		local player = who :: Player
		if player.Parent == Players then
			EconomyService.addRenown(player, P.pay.renown)
			FameService.add(player, P.pay.fame)
		end
	end
	if winner == "villain" then
		local n = table.find(Config.Events.order, plot.event)
		if n then
			EventService.force(n)
		end
	end
	Net.fireAll(
		"Toast",
		{ id = "plot", kind = "end", winner = winner, plot = plot.id, renown = P.pay.renown }
	)
	round = PlotRules.newRound()
	restUntil = os.time() + P.rest
	publish()
end

-- A counted action (Server.PassService.count's key and n) from a player's hero
function PlotService.count(player: Player, key: string, n: number?)
	if not P.on or not plot or os.time() < restUntil then
		return
	end
	local hero = HeroService.get(player)
	if not hero then
		return
	end
	local side = hero.side
	local pts = PlotRules.points(P, plot, side, key, n)
	if pts <= 0 then
		return
	end
	local _, done, crossed = PlotRules.add(P, round, player, side, pts)
	for _, m in crossed do
		Net.fireAll("Toast", { id = "plot", kind = "mark", side = side, share = m, plot = plot.id })
	end
	if done then
		finish(done)
	else
		publish()
	end
end

function PlotService.init()
	if not P.on then
		return
	end
	newWeek(PassRules.week(os.time()))
	task.spawn(function()
		while true do
			task.wait(5)
			local w = PassRules.week(os.time())
			if w ~= week then
				newWeek(w)
			elseif restUntil > 0 and os.time() >= restUntil then
				restUntil = 0
				publish()
				Net.fireAll("Toast", { id = "plot", kind = "start", plot = plot.id })
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		round.by[player] = nil
	end)
end

return PlotService
