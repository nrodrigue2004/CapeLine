--!strict
-- MissionShots (2026-11-23, Lane B, EL 842: "game still needs to be more cinematic"): a story mission opens on a
-- high wide shot behind the hero that sweeps down to over the shoulder while the MISSION card slams in, and ends on
-- a close orbit round the hero before the result card. Both are device-started scenes (CinemaClient owner
-- "client": they wait for a quiet moment and a hit stops them), letterboxed, never over a mission's own camera
-- beat, and off when Camera motion is Off. Config.Cinema.missionShots.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))

local StoryClient = require(script.Parent.Parent.Controllers.StoryClient)
local CinemaClient = require(script.Parent.Parent.Controllers.CinemaClient)
local SettingsClient = require(script.Parent.Parent.Controllers.SettingsClient)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local CinemaHud = require(script.Parent.Parent.Ui.CinemaHud)

local MissionShots = {}

local M = Config.Cinema.missionShots
local player = Players.LocalPlayer
local lastNum = 0

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function allowed(): boolean
	return SettingsClient.get("cameraMotion") ~= 2 -- Full 0, Reduced 1, Off 2
end

-- The opening sweep: from high and far behind the hero down to over its shoulder, looking past it
function MissionShots.start(num: number)
	local def = Config.Story.missions[num]
	local r = root()
	if not def or not r or not allowed() then
		return
	end
	local S = M.start
	local face = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z)
	face = if face.Magnitude > 1e-3 then face.Unit else Vector3.new(0, 0, -1)
	local right = face:Cross(Vector3.yAxis)
	local t = 0
	local ok = CinemaClient.play({
		owner = "client",
		key = "missionStart" .. num,
		shots = {},
		seconds = S.seconds,
		follow = function(dt: number)
			t += dt
			local k = ease(t / S.seconds)
			local p = (root() or r).Position
			local far = p - face * S.back + Vector3.yAxis * S.up
			local near = p - face * S.endBack + Vector3.yAxis * S.endUp + right * S.side
			local look = p + Vector3.yAxis * 2.5 + face * (S.ahead * k)
			return far:Lerp(near, k), look
		end,
	})
	if ok then
		CinemaHud.card("MISSION " .. num, string.upper(def.name or ""), nil, nil)
		AudioController.play(M.sting)
	end
end

-- The closing orbit: in close round the hero, low, turning past its front
function MissionShots.finish()
	local r = root()
	if not r or not allowed() then
		return
	end
	local F = M.finish
	local face = r.CFrame.LookVector
	local yaw0 = math.atan2(face.X, face.Z) - math.rad(F.turn * 0.5)
	local t = 0
	CinemaClient.play({
		owner = "client",
		key = "missionEnd" .. os.clock(),
		shots = {},
		seconds = F.seconds,
		follow = function(dt: number)
			t += dt
			local a = yaw0 + math.rad(F.turn) * ease(t / F.seconds)
			local p = (root() or r).Position
			local at = p + Vector3.new(math.sin(a) * F.radius, F.height, math.cos(a) * F.radius)
			return at, p + Vector3.yAxis * F.look
		end,
	})
end

function MissionShots.init()
	StoryClient.Changed:Connect(function(what: string)
		if what ~= "mission" then
			return
		end
		local m = StoryClient.mission
		local num = m.num or 0
		local def = Config.Story.missions[num]
		-- a new story mission (never the prologue, which has its own film and camera beats)
		if num > 0 and num ~= lastNum and not m.done and def and not def.opening then
			lastNum = num
			task.delay(0.6, MissionShots.start, num) -- after the trip's fade
		elseif num == 0 then
			lastNum = 0
		end
	end)
	StoryClient.Result:Connect(function()
		MissionShots.finish()
	end)
end

return MissionShots
