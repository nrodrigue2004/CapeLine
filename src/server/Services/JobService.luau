-- JobService: the Scout and HQ Operator jobs (spec Phase 2; Everything Left 492, Lane B 2026-11-23; Config.Jobs,
-- Shared.JobRules). Each hero's jobs table lives on its character in the save. The server picks, pays and ranks:
-- * Scout: a beacon found (BeaconService.Discovered), a sunken cache opened (UnderwaterService.CacheOpened), a new lore
--   page (LoreService.Found), and from rank 3 its Danger ping sweeps (DeathService.Pinged): robots it may touch within
--   the sweep's radius of the ping are marked on its own and its squadmates' screens (JobMarks) and pay a little each,
--   and more when one goes down within the mark's time (EnemyService.Killed).
-- * HQ Operator: the drones' haul collected (HqService.Collected), and ops sent from the desk (JobDispatch) that pay
--   Credits, Dust and progress when collected (JobCollect, or on the next JobOpen) once their time has run, online or
--   not.
-- * Bounty Hunter (Lane B 2026-11-23): a player bounty collected (DeathService.BountyCollected), a PvP win that paid
--   (DeathService.PvpWon) and a control point taken (ControlService.Captured); its bountyPay perk raises the Credits a
--   collected bounty pays (DeathService.bountyBonus), and the device draws the radar perks from the Bounty attribute.
-- JobState goes to the device on load, on asking and after every change; JobEarned on every earn (the toast and a
-- rank-up's juice). Nothing here changes combat stats.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local JobRules = require(Shared:WaitForChild("JobRules"))
local ProfileSchema = require(Shared:WaitForChild("ProfileSchema"))

local DataService = require(script.Parent.DataService)
local EnemyService = require(script.Parent.EnemyService)
local EconomyService = require(script.Parent.EconomyService)
local SquadService = require(script.Parent.SquadService)
local BeaconService = require(script.Parent.BeaconService)
local UnderwaterService = require(script.Parent.UnderwaterService)
local HqService = require(script.Parent.HqService)
local LoreService = require(script.Parent.LoreService)
local DeathService = require(script.Parent.DeathService)
local ControlService = require(script.Parent.ControlService)

local J = Config.Jobs

local JobService = {}

local lastSweep: { [Player]: number } = {}
-- robot id -> { player = the Scout, untilT = os.clock() it stays marked }
local marks: { [number]: { player: Player, untilT: number } } = {}

local function jobsOf(player: Player): any?
	local profile = DataService.get(player)
	local c = profile and ProfileSchema.active(profile)
	return c and c.jobs
end

local function send(player: Player)
	local jobs = jobsOf(player)
	if jobs and player.Parent then
		Net.fire("JobState", player, JobRules.view(Config, jobs, os.time()))
	end
end

-- Pay a job's earn row (only on the picked job): tells the device, saves soon
function JobService.earn(player: Player, job: string, kind: string, count: number?)
	local jobs = jobsOf(player)
	if not jobs then
		return
	end
	local amount, before, after = JobRules.earn(Config, jobs, job, kind, count)
	if not amount then
		return
	end
	DataService.saveSoon(player)
	Net.fire("JobEarned", player, { job = job, amount = amount, rank = after, up = after > before })
	if after > before then
		send(player)
	end
end

local function collect(player: Player): number
	local jobs = jobsOf(player)
	if not jobs then
		return 0
	end
	local credits, dust, minutes, n = JobRules.collect(Config, jobs, os.time())
	if n == 0 then
		return 0
	end
	if credits > 0 then
		EconomyService.addCredits(player, credits)
	end
	if dust > 0 then
		EconomyService.addDust(player, dust)
	end
	Net.fire(
		"Toast",
		player,
		{ id = "note", text = string.format("Ops done: +%d Credits, +%d Dust", credits, dust) }
	)
	JobService.earn(player, "Operator", "opPerMinute", minutes)
	DataService.changed(player)
	DataService.saveSoon(player)
	return n
end

local function pick(player: Player, index: number)
	local jobs = jobsOf(player)
	local id = if index == 0 then "" else J.order[index]
	if not jobs or id == nil then
		return
	end
	if JobRules.pick(Config, jobs, id) then
		DataService.saveSoon(player)
	end
	send(player)
end

local function dispatch(player: Player, op: number)
	local jobs = jobsOf(player)
	if not jobs then
		return
	end
	collect(player)
	local slot, why = JobRules.dispatch(Config, jobs, op, os.time())
	if slot then
		DataService.saveSoon(player)
	elseif why == "busy" then
		Net.fire("Toast", player, { id = "note", text = "Every ops slot is busy." })
	end
	send(player)
end

-- The Scout's sweep: a Danger ping (kind 3) from rank 3 marks the robots this hero may touch near the spot
local function sweep(hero: any, kind: number, pos: Vector3)
	local player = hero.player
	if kind ~= 3 or not player then
		return
	end
	local jobs = jobsOf(player)
	if not JobRules.mine(Config, jobs, "Scout", "sweep") then
		return
	end
	local now = os.clock()
	if now - (lastSweep[player] or -1e9) < J.sweep.cooldown then
		return
	end
	lastSweep[player] = now
	for id, m in marks do -- marks run out
		if now > m.untilT then
			marks[id] = nil
		end
	end
	local big = JobRules.mine(Config, jobs, "Scout", "sweepBig")
	local radius = if big then J.sweep.big.radius else J.sweep.radius
	local seconds = if big then J.sweep.big.seconds else J.sweep.seconds
	local ids = {}
	for _, c in EnemyService.candidatesFor(hero) do
		if #ids >= J.sweep.max then
			break
		end
		if EnemyService.alive(c.id) and (Vector3.new(c.x, c.y, c.z) - pos).Magnitude <= radius then
			table.insert(ids, c.id)
			marks[c.id] = { player = player, untilT = now + seconds }
		end
	end
	local to = { player }
	for _, m in SquadService.mates(player) do
		if m ~= player then
			table.insert(to, m)
		end
	end
	for _, p in to do
		Net.fire("JobMarks", p, { ids = ids, seconds = seconds, from = player.UserId })
	end
	if #ids > 0 then
		JobService.earn(player, "Scout", "mark", #ids)
	end
end

function JobService.init()
	if not J.on then
		return
	end
	Net.on("JobOpen", function(player)
		collect(player)
		send(player)
	end)
	Net.on("JobPick", pick)
	Net.on("JobDispatch", dispatch)
	Net.on("JobCollect", function(player)
		collect(player)
		send(player)
	end)
	DataService.Loaded:Connect(function(player, profile)
		local c = ProfileSchema.active(profile)
		if c and c.jobs and c.jobs.seed == 0 then
			c.jobs.seed = math.random(1, 1000000) -- the hero's own ops desk
		end
		send(player)
	end)
	BeaconService.Discovered:Connect(function(player)
		JobService.earn(player, "Scout", "beacon")
	end)
	UnderwaterService.CacheOpened:Connect(function(player)
		JobService.earn(player, "Scout", "cache")
	end)
	LoreService.Found:Connect(function(player)
		JobService.earn(player, "Scout", "lore")
	end)
	HqService.Collected:Connect(function(player)
		JobService.earn(player, "Operator", "haul")
	end)
	DeathService.Pinged:Connect(sweep)
	-- the Bounty Hunter (Lane B 2026-11-23): collected bounties, PvP wins that paid, control points taken
	DeathService.BountyCollected:Connect(function(winner)
		if winner.player then
			JobService.earn(winner.player, "Hunter", "bounty")
		end
	end)
	DeathService.PvpWon:Connect(function(winner)
		if winner.player then
			JobService.earn(winner.player, "Hunter", "win")
		end
	end)
	ControlService.Captured:Connect(function(player)
		JobService.earn(player, "Hunter", "capture")
	end)
	DeathService.bountyBonus = function(player: Player): number
		return JobRules.mine(Config, jobsOf(player), "Hunter", "bountyPay") or 1
	end
	EnemyService.Killed:Connect(function(_kind, _by, _pos, id)
		local m = id and marks[id]
		if m then
			marks[id] = nil
			if os.clock() <= m.untilT and m.player.Parent then
				JobService.earn(m.player, "Scout", "markedDown")
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastSweep[player] = nil
		for id, m in marks do
			if m.player == player then
				marks[id] = nil
			end
		end
	end)
end

return JobService
