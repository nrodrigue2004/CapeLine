-- PlotClient: this device's copy of the weekly villain plot (Everything Left 487; PlotService, Config.Plots). The bar's
-- totals and stages, your points, what is owed; `until` is when the tracker's plot row stops showing (it shows a
-- few seconds after your own points or a new stage).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local PlotRules = require(Shared:WaitForChild("PlotRules"))

local PlotClient = {}

PlotClient.Changed = Signal.new()
PlotClient.state = nil :: { [string]: any }?
PlotClient.showUntil = 0
PlotClient.clockOffset = 0 -- server os.time minus this device's

function PlotClient.plot(): any?
	local st = PlotClient.state
	return st and PlotRules.byNum(Config, st.num)
end

function PlotClient.request()
	Net.send("PlotOpen")
end

function PlotClient.claim()
	Net.send("PlotClaim")
end

function PlotClient.init()
	Net.listen("PlotState", function(d)
		if type(d) ~= "table" or type(d.num) ~= "number" then
			return
		end
		local old = PlotClient.state
		local mine = type(d.mine) == "table" and d.mine or { v = 0, s = 0 }
		d.mine = mine
		if old and old.week == d.week then
			local moved = (mine.v or 0) > (old.mine.v or 0) or (mine.s or 0) > (old.mine.s or 0)
			local staged = (d.vStage or 0) > (old.vStage or 0) or (d.sStage or 0) > (old.sStage or 0)
			if moved or staged then
				PlotClient.showUntil = os.clock() + Config.Plots.hud.show
			end
		end
		if type(d.now) == "number" then
			PlotClient.clockOffset = d.now - os.time()
		end
		PlotClient.state = d
		PlotClient.Changed:Fire()
	end)
end

return PlotClient
