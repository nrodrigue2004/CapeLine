-- TrialService: the mobility time trials on the server (nate, 2026-11-23, Everything Left 879; Config.Trials,
-- Shared.TrialMath has the rules).
-- * TrialStart (a course's board order): the hero's own pick, standing on the course's start pad, free (not Downed,
--   carried, carrying or in another run), past the cooldown. A countdown (TrialState "count"); stepping off the pad
--   in it cancels. At GO ("go", with the hero's best time and its ghost) the server samples the hero at
--   Config.Trials.sample Hz from its own copy of the position (never the device's clock or claims): each ring passed
--   in order ("ring"), the finish timed at the crossing moment.
-- * The time must be possible: the straight path through the rings at the hero's own top speed (its trained caps,
--   boosting) is the floor (TrialMath.plausible); MoveGuard already pulls back anything faster than the caps. A
--   server move (MoveGuard.onReset: fast travel, respawn, a pocket), Downed, the timeout or QUIT ends the run ("over").
-- * A finished run ("done"): the save's all-time and weekly bests (TrialMath.record), the best run's ghost
--   (TrialMath.encode), the medal and the day's Credits for it (TrialMath.pay: once a UTC day a course), and a new
--   weekly best queued on the weekly board (BoardService's write batch: Weekly_<week>, scope Trial_<course>).
-- * TrialBoard: a course's weekly top (TrialBoardData) with Roblox display names, and your own row.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local Status = require(Shared:WaitForChild("Status"))
local MoveMath = require(Shared:WaitForChild("MoveMath"))
local TrialMath = require(Shared:WaitForChild("TrialMath"))
local BoardKeys = require(Shared:WaitForChild("BoardKeys"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local BoardService = require(script.Parent.BoardService)
local BoardStore = require(script.Parent.BoardStore)
local RideService = require(script.Parent.RideService)

local TrialService = {}

local T = Config.Trials

type Live = {
	hero: any,
	course: any,
	goAt: number, -- os.clock of GO
	run: TrialMath.Run?, -- set at GO
	moved: boolean,
}

local live: { [Player]: Live } = {}
local endedAt: { [Player]: number } = {}
TrialService.live = live

local function state(player: Player, data: { [string]: any })
	Net.fire("TrialState", player, data)
end

local function over(player: Player, why: string)
	local l = live[player]
	if l then
		live[player] = nil
		endedAt[player] = os.clock()
		state(player, { phase = "over", course = l.course.id, why = why })
	end
end

-- the hero's own top speed now (its pick's trained caps with every move, boosting, its speed buffs)
local function topSpeed(hero: any): number
	local now = os.clock()
	local class = Config.Classes[hero.classId]
	return MoveMath.guardCap(HeroService.moveConfig(hero), hero.styles, true, {
		zeroG = Status.has(hero.status, "zeroG", now),
		speedBuff = Status.value(hero.status, "speed", now, 0),
		classSpeed = class and class.moveSpeed or 0,
		ride = Status.value(hero.status, "ride", now, 0),
	})
end

local function start(player: Player, index: number)
	local c = T.courses[index]
	local hero = HeroService.get(player)
	if not c or not hero then
		return
	end
	local why: string? = nil
	local pos = HeroService.position(hero)
	if hero.mobility ~= c.pick then
		why = "pick"
	elseif
		live[player] ~= nil
		or not hero.alive
		or hero.downed
		or RideService.carries[hero.id] ~= nil
		or player:GetAttribute("CarriedBy")
	then
		why = "busy"
	elseif os.clock() - (endedAt[player] or -math.huge) < T.cooldown then
		why = "wait"
	elseif not pos or not TrialMath.onPad(T, c, pos.X, pos.Y, pos.Z) then
		why = "pad"
	end
	if why then
		state(player, { phase = "refused", course = c.id, why = why })
		return
	end
	local profile = DataService.get(player)
	local tr = profile and profile.trials
	live[player] = { hero = hero, course = c, goAt = os.clock() + T.countdown, moved = false }
	state(player, {
		phase = "count",
		course = c.id,
		count = T.countdown,
		best = tr and tr.best[c.id],
		ghost = tr and tr.ghost[c.id],
		rate = T.ghost.rate,
	})
end

local function finish(player: Player, l: Live)
	local run = l.run :: TrialMath.Run
	local c = l.course
	local seconds = run.finish :: number
	live[player] = nil
	endedAt[player] = os.clock()
	if not TrialMath.plausible(T, c, seconds, topSpeed(l.hero), Config.Move.tolerance) then
		warn(string.format("[TrialService] implausible %s run by %s: %.2f s", c.id, player.Name, seconds))
		state(player, { phase = "over", course = c.id, why = "cheat" })
		return
	end
	local ms = math.floor(seconds * 1000 + 0.5)
	local profile = DataService.get(player)
	if not profile then
		return
	end
	local tr = profile.trials
	local week = BoardService.week()
	local newBest, newWeek = TrialMath.record(tr, c.id, ms, week)
	if newBest and #run.samples <= T.ghost.max * 3 then
		tr.ghost[c.id] = TrialMath.encode(T, run.samples, T.sample)
	end
	local medal = TrialMath.medal(c, seconds)
	local day = os.time() // 86400
	local credits, paid = TrialMath.pay(T, medal, tr.paid[c.id] or 0, tr.paidDay[c.id] or 0, day)
	if credits > 0 then
		tr.paid[c.id] = paid
		tr.paidDay[c.id] = day
		EconomyService.addCredits(player, credits)
	end
	if newWeek then
		BoardKeys.queue(
			BoardService.batch,
			week,
			TrialMath.boardId(T, c.id),
			player.UserId,
			TrialMath.boardScore(T, ms)
		)
	end
	DataService.changed(player)
	DataService.saveSoon(player)
	state(player, {
		phase = "done",
		course = c.id,
		ms = ms,
		medal = medal,
		credits = credits,
		best = tr.best[c.id],
		weekBest = tr.weekBest[c.id],
		newBest = newBest,
		newWeek = newWeek,
		ghost = if newBest then tr.ghost[c.id] else nil,
		rate = T.ghost.rate,
	})
end

local function step(player: Player, l: Live, now: number)
	local hero = l.hero
	local pos = HeroService.position(hero)
	if HeroService.byId(hero.id) ~= hero or not pos then
		over(player, "downed")
		return
	end
	if not hero.alive or hero.downed then
		over(player, "downed")
		return
	end
	if l.moved then
		over(player, "cheat")
		return
	end
	-- a trial is run at the control speeds its rings and medals were made for (the mobility rework, 2026-12-25)
	MoveGuard.holdPace(hero, now + 0.5)
	if not l.run then
		-- the countdown: stay on the pad
		if not TrialMath.onPad(T, l.course, pos.X, pos.Y, pos.Z) then
			over(player, "left")
			return
		end
		if now >= l.goAt then
			local run = TrialMath.newRun(l.course.id, l.goAt)
			l.run = run
			TrialMath.step(T, run, pos.X, pos.Y, pos.Z, now)
			state(player, { phase = "go", course = l.course.id, rings = #l.course.rings })
		end
		return
	end
	local run = l.run :: TrialMath.Run
	if now - run.start > T.timeout then
		over(player, "timeout")
		return
	end
	local got, done = TrialMath.step(T, run, pos.X, pos.Y, pos.Z, now)
	for _, i in got do
		state(player, { phase = "ring", course = l.course.id, ring = i, t = run.passed[i] })
	end
	if done then
		finish(player, l)
	end
end

local function board(player: Player, index: number)
	local c = T.courses[index]
	if not c then
		return
	end
	task.spawn(function()
		local week = BoardService.week()
		local id = TrialMath.boardId(T, c.id)
		local entries = BoardStore.read(week, id, Config.Boards.readCount)
		if player.Parent ~= Players then
			return
		end
		if not entries then
			Net.fire("TrialBoardData", player, { course = c.id, error = true })
			return
		end
		local profile = DataService.get(player)
		local tr = profile and profile.trials
		local myMs = tr and tr.week == week and tr.weekBest[c.id]
		local myScore = if myMs then TrialMath.boardScore(T, myMs) else 0
		local rows, mine = BoardKeys.rows(entries, player.UserId, myScore, {}, "all", T.board.top)
		local ids = {}
		for _, r in rows do
			table.insert(ids, r.userId)
		end
		local names = BoardStore.names(ids)
		local out = {}
		for _, r in rows do
			table.insert(out, {
				rank = r.rank,
				name = names[r.userId] or "Hero",
				ms = TrialMath.boardMs(T, r.value),
				me = r.me,
			})
		end
		Net.fire("TrialBoardData", player, {
			course = c.id,
			rows = out,
			mine = if mine then { rank = mine.rank, ms = myMs } else nil,
		})
	end)
end

function TrialService.init()
	Net.on("TrialStart", start)
	Net.on("TrialQuit", function(player)
		over(player, "quit")
	end)
	Net.on("TrialBoard", board)
	-- a server move (fast travel, respawn, a pocket) ends the run: chained after RideService's hook
	local before = MoveGuard.onReset
	MoveGuard.onReset = function(hero)
		if before then
			before(hero)
		end
		local p = hero.player
		local l = p and live[p]
		if l and l.hero == hero then
			l.moved = true
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		live[player] = nil
		endedAt[player] = nil
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("TrialService", function(dt)
		acc += dt
		if acc < 1 / T.sample then
			return
		end
		acc = 0
		local now = os.clock()
		for player, l in live do
			step(player, l, now)
		end
	end))
end

return TrialService
