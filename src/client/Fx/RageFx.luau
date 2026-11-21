-- RageFx: what the Rage perk looks like on every hero (2026-11-21, Config.Gear.perks.Rage, Shared.RageRules). Reads the
-- Rage attribute PerkService sets (0 to 100 in steps; nil without the perk), so nothing else crosses the network.
--   building   red-orange cartoon heat: flame licks and embers rise off the hero, faster and bigger as it fills
--   full       a pulsing red-orange glow (a PointLight), a heat ring at the feet every so often, and the moment it
--              fills a flare ring burst; your own full rage fires the rageFull juice row (sound, RAGE! stamp, a
--              camera punch and a buzz on phones)
-- Cartoon heat only, never blood. Particles come from FxLib's pool and its per-preset budget (QualityController);
-- phones on low draw about a third.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local RageRules = require(Shared:WaitForChild("RageRules"))
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local CombatFx = require(script.Parent.CombatFx)
local FxLib = require(script.Parent.FxLib)
local Juice = require(script.Parent.Juice)
local JuiceFx = require(script.Parent.JuiceFx)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local PhaseClient = require(script.Parent.Parent.Controllers.PhaseClient)

local RageFx = {}

local RED = Color3.fromRGB(255, 70, 40)
local ORANGE = Color3.fromRGB(255, 150, 40)
local SCALE = { low = 0.35, medium = 0.7, high = 1 }
local RANGE = 160 -- studs from the camera: heroes further away draw no heat

type Rig = { char: Model, light: PointLight, nextLick: number, nextRing: number, full: boolean }
local rigs: { [Player]: Rig } = {}

local function rootOf(char: Model?): BasePart?
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function rigFor(p: Player): Rig?
	local char = p.Character
	local root = rootOf(char)
	if not char or not root then
		return nil
	end
	local r = rigs[p]
	if r and r.char == char then
		return r
	end
	if r then
		r.light:Destroy()
	end
	local light = Instance.new("PointLight")
	light.Name = "RageGlow"
	light.Color = RED
	light.Brightness = 0
	light.Range = 10
	light.Shadows = false
	light.Parent = root
	r = { char = char, light = light, nextLick = 0, nextRing = 0, full = false }
	rigs[p] = r
	return r
end

local function share(): number
	return SCALE[QualityController.name] or SCALE.medium
end

-- the flare burst when a hero's rage fills (everyone nearby sees it)
local function flare(pos: Vector3)
	CombatFx.ring(pos - Vector3.new(0, 2.5, 0), 9, ORANGE, 0.45, 0.4)
	CombatFx.ring(pos - Vector3.new(0, 2.5, 0), 6, RED, 0.35, 0.25)
	local k = share()
	FxLib.emit("flame", RED, pos, math.max(3, math.floor(14 * k)), Vector3.yAxis)
	FxLib.emit("ember", ORANGE, pos, math.max(4, math.floor(22 * k)), Vector3.yAxis)
	FxLib.emit("glow", ORANGE, pos, 1)
end

local function update(p: Player, now: number, cam: Vector3?)
	local v = p:GetAttribute("Rage")
	local r = rigs[p]
	if typeof(v) ~= "number" or v <= 0 then
		if r then
			r.light.Brightness = 0
			r.full = false
		end
		return
	end
	r = rigFor(p)
	if not r then
		return
	end
	local root = rootOf(r.char)
	if not root then
		return
	end
	local s = RageRules.share(Config, v)
	local full = RageRules.isFull(Config, v)
	local seen = PhaseClient.seesPlayer(p) and (not cam or (root.Position - cam).Magnitude <= RANGE)
	-- the glow: faint while it builds, pulsing hot when full
	local pulse = if full then 1.6 + math.sin(now * 9) * 0.6 else s * 1.1
	r.light.Brightness = if seen then pulse else 0
	r.light.Color = RED:Lerp(ORANGE, if full then 0.5 + math.sin(now * 9) * 0.5 else 0.2)
	r.light.Range = 8 + s * 6
	if not seen then
		r.full = full
		return
	end
	if full and not r.full then
		flare(root.Position)
	end
	r.full = full
	if now >= r.nextLick then
		-- licks every 0.5 s at a little rage, every 0.15 s when full
		r.nextLick = now + 0.5 - 0.35 * s
		local k = share()
		local off = Vector3.new(math.random() * 2 - 1, -1.5 + math.random() * 2, math.random() * 2 - 1)
		FxLib.emit(
			"flame",
			RED:Lerp(ORANGE, math.random()),
			root.Position + off,
			math.max(1, math.floor((1 + 3 * s) * k + 0.5)),
			Vector3.yAxis
		)
		FxLib.emit(
			"ember",
			ORANGE,
			root.Position + off,
			math.max(1, math.floor((1 + 5 * s) * k + 0.5)),
			Vector3.yAxis
		)
	end
	if full and now >= r.nextRing then
		r.nextRing = now + 0.7
		CombatFx.ring(root.Position - Vector3.new(0, 2.6, 0), 3.5, ORANGE, 0.4, 0.15)
	end
end

-- Your own rage filling: the juice row (sound, the stamp, a buzz) and a camera punch
local function mine(value: any, was: any)
	if typeof(value) ~= "number" or not RageRules.isFull(Config, value) then
		return
	end
	if typeof(was) == "number" and RageRules.isFull(Config, was) then
		return
	end
	local root = rootOf(Players.LocalPlayer.Character)
	Juice.fire("rageFull", root and root.Position, { mine = true })
	JuiceFx.stamp("RAGE!", RED, "+" .. math.floor(Config.Gear.perks.Rage.bonus * 100 + 0.5) .. "% damage")
	if not CameraController.reduceMotion then
		CameraController.punch(0.03)
	end
end

function RageFx.init()
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("RageFx", function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = os.clock()
		local camera = workspace.CurrentCamera
		local cam = camera and camera.CFrame.Position
		for _, p in Players:GetPlayers() do
			update(p, now, cam)
		end
		for p, r in rigs do
			if p.Parent == nil then
				r.light:Destroy()
				rigs[p] = nil
			end
		end
	end))
	local me = Players.LocalPlayer
	local last = me:GetAttribute("Rage")
	me:GetAttributeChangedSignal("Rage"):Connect(function()
		local v = me:GetAttribute("Rage")
		mine(v, last)
		last = v
	end)
end

return RageFx
