--!strict
-- StealthClient: your own stealth on this device (2026-11-21, Config.Stealth; the server's StealthService owns it).
-- * Sneak: the Sneak action toggles it (Caps Lock; a hold of L3 on a gamepad; the SNEAK button on touch). On the
--   ground only: taking off, gliding, swimming, a Boost or being Downed stands you up. While sneaking the walk is
--   slower (MoveController scale "sneak") and the server makes you quiet.
-- * Cloak (Rogue): the Cloak action (4; CLOAK on touch; on a gamepad a hold of L3 while sneaking, when it is ready).
-- * Takedown: at 10 Hz the nearest drawn robot that is unaware (Patrol, no "?"), not a mini-boss, that you are
--   behind or above within reach (StealthRules.canTakedown) is the candidate; the prompt shows (StealthHud) and the
--   interact key (B; X on a gamepad, which then casts nothing; the TAKEDOWN button on touch) asks the server.
-- * StealthState from the server: the meter, quiet, shade, the cloak's time and cooldown, the quiet route.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local StealthRules = require(Shared:WaitForChild("StealthRules"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local State = require(script.Parent.Parent.State)
local InputController = require(script.Parent.InputController)
local MoveController = require(script.Parent.MoveController)
local EnemyRenderer = require(script.Parent.EnemyRenderer)
local CombatClient = require(script.Parent.CombatClient)
local ThrowClient = require(script.Parent.ThrowClient)
local StoryClient = require(script.Parent.StoryClient)

local StealthClient = {}

local S = Config.Stealth
local SUS = 128 -- EnemySim.EXTRA.sus
local PATROL = 1
local player = Players.LocalPlayer

StealthClient.Changed = Signal.new() -- (data) a StealthState arrived
StealthClient.SneakChanged = Signal.new() -- (on)
StealthClient.Event = Signal.new() -- (data) a StealthEvent (takedown, cloak, uncloak, ghost, refused)
StealthClient.data =
	{ m = 0, a = 0, q = false, sh = false, ck = 0, cd = 0, qr = 0, r = 1 } :: { [string]: any }
StealthClient.dataAt = 0
StealthClient.candidate = nil :: number? -- the robot a takedown would hit now
StealthClient.candidateHow = nil :: string? -- "behind" or "above"

local sneaking = false
-- (polish pass 35) no prompt until the server's takedown cooldown (Config.Stealth.takedown.cooldown) is over: a press
-- inside it showed the prompt and the server refused it with nothing on screen. A refusal clears it (press again)
local takedownReady = 0

function StealthClient.sneaking(): boolean
	return sneaking
end

function StealthClient.isRogue(): boolean
	return State.hero.classId == "Rogue"
end

function StealthClient.cloaked(): boolean
	return player:GetAttribute("Cloaked") == true
end

-- seconds of the cloak's cooldown left (from the last state, counted down here)
function StealthClient.cloakCooldown(): number
	return math.max(0, (StealthClient.data.cd or 0) - (os.clock() - StealthClient.dataAt))
end

local GROUNDED = { ground = true, air = true, charge = true, crawl = false }
local function canSneak(): boolean
	local mode = MoveController.mode
	return GROUNDED[mode] == true and not InputController.frozen and player:GetAttribute("Downed") ~= true
end

function StealthClient.setSneak(on: boolean)
	if on and not canSneak() then
		on = false
	end
	if sneaking == on then
		return
	end
	sneaking = on
	MoveController.setScale("sneak", if on then S.sneak.speed else nil)
	Net.send("StealthSneak", on)
	StealthClient.SneakChanged:Fire(on)
end

function StealthClient.toggle()
	StealthClient.setSneak(not sneaking)
end

function StealthClient.cloak()
	if StealthClient.isRogue() and StealthClient.cloakCooldown() <= 0 and not StealthClient.cloaked() then
		Net.send("StealthCloak")
	end
end

function StealthClient.takedown(): boolean
	local id = StealthClient.candidate
	if not id then
		return false
	end
	Net.send("StealthTakedown", id)
	StealthClient.candidate = nil
	takedownReady = os.clock() + S.takedown.cooldown
	return true
end

local function rootPos(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

-- the takedown candidate: the nearest unaware robot you are behind or above, in reach
local function scan()
	local best, bestD, bestHow = nil, math.huge, nil
	local pos = rootPos()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if
		pos
		and hum
		and hum.Health > 0
		and not InputController.frozen
		and StoryClient.openingStep() ~= "catch"
		and os.clock() >= takedownReady
	then
		local reach = S.takedown.aboveRange * 2.2
		for id, at in EnemyRenderer.each() do
			local d = (at - pos).Magnitude
			if d < bestD and d <= reach then
				local cfg = EnemyRenderer.cfgOf(id)
				local face = EnemyRenderer.facing(id)
				if
					cfg
					and face
					and EnemyRenderer.stateOf(id) == PATROL
					and bit32.band(EnemyRenderer.extra(id), SUS) == 0
				then
					local ok, how = StealthRules.canTakedown(S, pos.X, pos.Y, pos.Z, {
						x = at.X,
						y = at.Y,
						z = at.Z,
						yaw = math.atan2(-face.X, -face.Z),
						cfg = cfg,
					})
					if ok then
						best, bestD, bestHow = id, d, how
					end
				end
			end
		end
	end
	StealthClient.candidate, StealthClient.candidateHow = best, bestHow
end

function StealthClient.init()
	InputController.Pressed:Connect(function(action: string)
		if action == "Sneak" then
			-- gamepad: a hold of L3 while sneaking cloaks a Rogue when it is ready; otherwise it toggles
			if
				InputController.device == "gamepad"
				and sneaking
				and StealthClient.isRogue()
				and StealthClient.cloakCooldown() <= 0
				and not StealthClient.cloaked()
			then
				StealthClient.cloak()
			else
				StealthClient.toggle()
			end
		elseif action == "Cloak" then
			StealthClient.cloak()
		elseif action == "Catch" and not (ThrowClient.holding and ThrowClient.holding()) then
			StealthClient.takedown()
		elseif action == "Boost" and sneaking and MoveController.mode == "ground" then
			StealthClient.setSneak(false) -- a sprint stands you up
		end
	end)
	-- the interact key takes the robot down instead of grabbing; X on a gamepad casts nothing while it shows
	ThrowClient.catchTaken = function(): boolean
		return StealthClient.candidate ~= nil
	end
	local before = CombatClient.blocked
	CombatClient.blocked = function(): boolean
		if
			InputController.device == "gamepad"
			and StealthClient.candidate ~= nil
			and UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonX)
		then
			return true
		end
		return before ~= nil and before()
	end
	MoveController.ModeChanged:Connect(function(mode: string)
		if sneaking and not GROUNDED[mode] then
			StealthClient.setSneak(false)
		end
	end)
	player.CharacterAdded:Connect(function()
		sneaking = false
		MoveController.setScale("sneak", nil)
		StealthClient.SneakChanged:Fire(false)
	end)
	Net.listen("StealthState", function(data: any)
		if type(data) ~= "table" then
			return
		end
		local d = StealthClient.data
		for k, v in data do
			d[k] = v
		end
		if data.spots == nil and (data.qr or 0) == 0 then
			d.spots, d.text = nil, nil
		end
		StealthClient.dataAt = os.clock()
		StealthClient.Changed:Fire(d)
	end)
	Net.listen("StealthEvent", function(data: any)
		if type(data) == "table" and data.k == "refused" and data.why ~= "cooldown" then
			takedownReady = 0
		end
		if type(data) == "table" then
			StealthClient.Event:Fire(data)
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("StealthClient", function(dt: number)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		scan()
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		-- (polish pass 16) Downed too (canSneak): the body stays up (1% health) on the ground, so the client kept sneaking
		-- while the server stood the hero up; revived, the walk stayed at the sneak's speed and SNEAK lit with no quiet
		if sneaking and (not hum or hum.Health <= 0 or not canSneak()) then
			StealthClient.setSneak(false)
		end
	end))
end

return StealthClient
