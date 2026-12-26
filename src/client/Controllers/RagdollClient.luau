-- RagdollClient: a beaten hero falls like a body on this device (nate's overhaul doc 3E, 2026-12-25: "Players ragdoll ONLY
-- when defeated ... The final hit decides how they fly"; the server's RagdollService owns when; Config.Brawl.ragdoll).
-- * Yours: the blow's throw (RagdollFx) lets your body go: the physics tumbles it whole (MoveController.limp), the camera
--   stays on you, and it stands you back up when the server says it is over (the Ragdoll attribute goes), for the kneel, a
--   revive or a new body.
-- * Everyone's: the arms, legs and head of a hero with the Ragdoll attribute flop (Fx.FlopFx through HeroAnimator.limpPose),
--   within the preset's count; past it they fall in the plain Downed pose.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))

local AudioController = require(script.Parent.AudioController)
local HeroAnimator = require(script.Parent.HeroAnimator)
local MoveController = require(script.Parent.MoveController)
local FlopFx = require(script.Parent.Parent.Fx.FlopFx)
local FxLib = require(script.Parent.Parent.Fx.FxLib)

local RagdollClient = {}

local H = Config.Brawl.ragdoll.hero
local player = Players.LocalPlayer
local flops: { [Player]: FlopFx.Flop } = {}
local thrown: { v: Vector3, at: number }? = nil

local function mine()
	return player:GetAttribute("Ragdolled") == true
end

local function letGo()
	local t = thrown
	if not t or not mine() then
		return
	end
	thrown = nil
	local v = t.v
	local side = Vector3.yAxis:Cross(v)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	-- (it tips over backwards along the throw, a little askew)
	MoveController.limp(v, side * -H.spin + Vector3.new(0, (math.random() - 0.5) * H.spin, 0))
end

-- HeroAnimator asks for each hero it poses: true when the limbs are loose now (it wrote them)
local function pose(p: Player, root: BasePart, dt: number, put: (string, CFrame) -> ()): boolean
	if p:GetAttribute("Ragdolled") ~= true then
		if flops[p] then
			flops[p] = nil
		end
		return false
	end
	local cam = Workspace.CurrentCamera
	local d = if p == player or not cam then 0 else (cam.CFrame.Position - root.Position).Magnitude
	if not FlopFx.allow(d) then
		return false
	end
	local f = flops[p]
	if not f then
		f = FlopFx.new()
		flops[p] = f
	end
	FlopFx.step(f, root.CFrame, dt, root.AssemblyLinearVelocity.Magnitude < 5)
	FlopFx.write(f, put)
	return true
end

function RagdollClient.init()
	HeroAnimator.limpPose = pose
	Net.listen("RagdollFx", function(d: any)
		if
			type(d) ~= "table"
			or type(d.vx) ~= "number"
			or type(d.vy) ~= "number"
			or type(d.vz) ~= "number"
		then
			return
		end
		local who = Players:GetPlayerByUserId(d.u)
		local char = who and who.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			AudioController.playSpec(Config.Audio.impact.down, root.Position, { pitch = 0.8 })
			FxLib.dust(root.Position - Vector3.new(0, 2.5, 0), 5)
		end
		if who == player then
			thrown = { v = Vector3.new(d.vx, d.vy, d.vz), at = os.clock() }
			letGo()
		end
	end)
	player:GetAttributeChangedSignal("Ragdolled"):Connect(function()
		if mine() then
			letGo() -- (the attribute and the throw come in either order)
		else
			thrown = nil
			MoveController.limp(nil)
		end
	end)
	player.CharacterAdded:Connect(function()
		thrown = nil
	end)
	Players.PlayerRemoving:Connect(function(p)
		flops[p] = nil
	end)
end

return RagdollClient
