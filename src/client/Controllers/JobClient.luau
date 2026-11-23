-- JobClient: this device's copy of the hero's jobs (Everything Left 492; JobService, Config.Jobs, Shared.JobRules).
-- `state` is the last JobState ({ pick, xp, ops, slots, offers, next, now }); `marks` the robots a squad Scout's sweep
-- marked (id -> os.clock() it stays marked until; Fx.JobFx draws them). An earn shows as a toast (not the sweep's
-- small marks); a rank up as its own toast with the badge juice.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local JobRules = require(Shared:WaitForChild("JobRules"))

local State = require(script.Parent.Parent.State)

local J = Config.Jobs
local T = J.text

local JobClient = {}

JobClient.Changed = Signal.new()
JobClient.Marked = Signal.new() -- (count) a sweep's marks came in
JobClient.RankUp = Signal.new() -- (job name, rank) Fx.JobFx plays the juice
JobClient.state = nil :: { [string]: any }?
JobClient.clockOffset = 0 -- server os.time minus this device's
JobClient.marks = {} :: { [number]: number }

-- A perk of the picked job at its rank (nil when not picked or not reached)
function JobClient.perk(job: string, key: string): any
	local st = JobClient.state
	if not st then
		return nil
	end
	return JobRules.mine(Config, { pick = st.pick, xp = st.xp, ops = {}, seed = 0 }, job, key)
end

-- The radar's reach as a multiple of its own (the Scout's rank 2 and 7)
function JobClient.radarScale(): number
	return JobClient.perk("Scout", "radar") or 1
end

-- The server's os.time now (for ops countdowns)
function JobClient.now(): number
	return os.time() + JobClient.clockOffset
end

function JobClient.request()
	Net.send("JobOpen")
end

function JobClient.pick(job: string)
	Net.send("JobPick", if job == "" then 0 else (table.find(J.order, job) or 0))
end

function JobClient.dispatch(op: number)
	Net.send("JobDispatch", op)
end

function JobClient.collect()
	Net.send("JobCollect")
end

function JobClient.init()
	if not J.on then
		return
	end
	Net.listen("JobState", function(d)
		if type(d) ~= "table" or type(d.xp) ~= "table" then
			return
		end
		if type(d.now) == "number" then
			JobClient.clockOffset = d.now - os.time()
		end
		JobClient.state = d
		JobClient.Changed:Fire()
	end)
	Net.listen("JobEarned", function(e)
		if type(e) ~= "table" or type(e.amount) ~= "number" then
			return
		end
		local st = JobClient.state
		if st and st.xp and type(e.job) == "string" then
			st.xp[e.job] = (st.xp[e.job] or 0) + e.amount
		end
		local def = J.jobs[e.job]
		if not def then
			return
		end
		if e.up then
			State.Toast:Fire({
				id = "note",
				calm = true,
				text = string.format(T.rankUp, def.name, e.rank or 1),
			})
			JobClient.RankUp:Fire(def.name, e.rank or 1)
		elseif e.amount >= 10 then -- (a sweep's marks are small: they show as the markers, not toasts)
			State.Toast:Fire({ id = "note", calm = true, text = string.format(T.earned, e.amount, def.name) })
		end
		JobClient.Changed:Fire()
	end)
	Net.listen("JobMarks", function(m)
		if type(m) ~= "table" or type(m.ids) ~= "table" then
			return
		end
		local untilT = os.clock() + (tonumber(m.seconds) or J.sweep.seconds)
		local count = 0
		for _, id in m.ids do
			if type(id) == "number" then
				JobClient.marks[id] = untilT
				count += 1
			end
		end
		JobClient.Marked:Fire(count)
	end)
end

return JobClient
