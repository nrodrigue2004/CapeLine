-- RagdollService: a beaten hero falls like a body (2026-12-25, nate's overhaul doc 3E: "Players ragdoll ONLY when
-- defeated, never from hits mid-fight. The final hit decides how they fly"; Config.Brawl.ragdoll.hero, Shared.Ragdoll).
-- The server owns the state: health at 0 (Downed by a robot, beaten by a player) sets the hero's Ragdoll attribute and
-- works out the throw from the last blow (which way, how big a share of their health, a boss's harder), and tells the
-- devices near (RagdollFx). The hero's own device flies the body (it owns its physics: Controllers.RagdollClient), every
-- device flops its limbs. It ends by itself after `time` s for a Downed hero (who then kneels and can be helped up), and
-- at once on a revive, a respawn, a new body or a server move: nothing on the rig is ever detached, so there is nothing
-- left over to put back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local Ragdoll = require(Shared:WaitForChild("RagdollRules"))

local BrawlKit = require(script.Parent.BrawlKit)
local DeathService = require(script.Parent.DeathService)
local EnemyService = require(script.Parent.EnemyService)
local HeroService = require(script.Parent.HeroService)
local MoveGuard = require(script.Parent.MoveGuard)
local SafehouseService = require(script.Parent.SafehouseService)

local RagdollService = {}

local H = Config.Brawl.ragdoll.hero
local untilT: { [any]: number } = {} -- hero -> when it stops (math.huge: until the new body)

function RagdollService.limp(hero: any): boolean
	return untilT[hero] ~= nil
end

local function stop(hero: any)
	if untilT[hero] then
		untilT[hero] = nil
		if hero.player then
			hero.player:SetAttribute("Ragdolled", nil)
		end
	end
end
RagdollService.stop = stop

-- Where the last blow came from, flat, toward the hero
local function blowDir(hero: any, pos: Vector3): (Vector3, boolean)
	local b = hero.lastBlow
	local src = b and b.source
	local from: Vector3? = nil
	local boss = false
	if src then
		boss = src.boss ~= nil
		if typeof(src.at) == "Vector3" then
			from = src.at
		elseif src.enemy then
			local e = EnemyService.get(src.enemy)
			from = if e then Vector3.new(e.x, e.y, e.z) else nil
		elseif src.pvp then
			from = HeroService.position(src.pvp)
		end
	end
	local root = HeroService.rootPart(hero)
	local back = if root then -root.CFrame.LookVector else Vector3.new(0, 0, 1)
	return BrawlKit.flat(if from then pos - from else back, back), boss
end

-- time: seconds it lasts, nil until the new body
function RagdollService.start(hero: any, time: number?)
	if not hero.player or untilT[hero] or hero.scene == "creator" then
		return
	end
	local pos = HeroService.position(hero)
	if not pos then
		return
	end
	local b = hero.lastBlow
	-- (a blow long gone is not why they fell: a fall, a reset)
	local share = if b and os.clock() - b.at < 1.5 then b.share else 0.1
	local dir, boss = blowDir(hero, pos)
	local vx, vy, vz = Ragdoll.throw(H, dir.X, dir.Z, share, boss)
	untilT[hero] = if time then os.clock() + time else math.huge
	MoveGuard.grant(hero, math.sqrt(vx * vx + vy * vy + vz * vz) * 1.6 + 30)
	hero.player:SetAttribute("Ragdolled", true)
	BrawlKit.near(pos, EnemyService.soloKey(hero), {
		u = hero.player.UserId,
		vx = vx,
		vy = vy,
		vz = vz,
		at = Workspace:GetServerTimeNow(),
	}, "RagdollFx")
end

function RagdollService.init()
	DeathService.Downed:Connect(function(hero)
		RagdollService.start(hero, H.time)
	end)
	DeathService.PvpDefeat:Connect(function(loser)
		RagdollService.start(loser, nil)
	end)
	DeathService.Revived:Connect(stop)
	HeroService.Spawned:Connect(stop)
	HeroService.Removed:Connect(function(hero)
		untilT[hero] = nil
	end)
	SafehouseService.Moving:Connect(stop)
	RunService.Heartbeat:Connect(FrameProf.wrap("RagdollService", function()
		local now = os.clock()
		for hero, at in untilT do
			-- up again on time; a hero stood up by a scene (DeathService.standUp) or gone from the game too
			if now >= at or hero.alive or HeroService.byId(hero.id) ~= hero then
				stop(hero)
			end
		end
	end))
end

return RagdollService
