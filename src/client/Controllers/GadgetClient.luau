-- GadgetClient: the GADGET button (spec: Tiers, slots: the gadget slot holds one active gadget). Sends the
-- aim; the server checks the cooldown and range and answers. The Grappling Hook then pulls this hero along
-- an arc to the hooked point (the server already allowed the distance). Smoke, the shield drone and the
-- decoy draw their looks for everyone through GadgetFx (gap polish 2026-11-19: a smoke cloud, a shield drone
-- with its bubble, and the decoy as a flickering hologram of the owner's own body).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local GearMath = require(Shared:WaitForChild("GearMath"))

local InputController = require(script.Parent.InputController)
local MoveController = require(script.Parent.MoveController)
local HeroAnimator = require(script.Parent.HeroAnimator)
local GadgetFx = require(script.Parent.Parent.Fx.GadgetFx)
local State = require(script.Parent.Parent.State)

local GadgetClient = {}

local G = Config.Gear.gadgets
local readyAt = 0
local length = 1

-- 0 when ready, 1 right after use (the HUD sweep)
function GadgetClient.fraction(): number
	return math.clamp((readyAt - os.clock()) / length, 0, 1)
end

local function draw(kind: string, at: Vector3, owner: Player?)
	if kind == "GrapplingHook" then
		GadgetFx.hook(owner, at, G.GrapplingHook.time) -- (polish pass 35) the line it pulls along (there was none)
	elseif kind == "SmokeBomb" then
		GadgetFx.smoke(at)
	elseif kind == "Decoy" then
		if not GadgetFx.decoy(owner, at, G.Decoy.duration) then
			GadgetFx.field(at, G.Decoy.duration, State.hero.fxStyle or "Comic")
		end
	elseif kind == "ShieldDrone" then
		GadgetFx.drone(owner, G.ShieldDrone.duration)
		if owner == Players.LocalPlayer then
			-- your own shield can break early: the drone goes with it
			task.spawn(function()
				task.wait(0.6)
				local t0 = os.clock()
				while os.clock() - t0 < G.ShieldDrone.duration do
					if State.buff("shield") <= 0 then
						GadgetFx.endDrone(owner)
						return
					end
					task.wait(0.25)
				end
			end)
		end
	end
end

-- (polish pass 12) The gadget's aim from the hero: where the crosshair (touch, pad) or the mouse points, as casts aim
-- (InputController.aimRay); it went along the camera's look, the screen's middle, so a phone's or pad's Grappling Hook
-- went above the crosshair and a mouse's ignored the mouse
local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
function GadgetClient.aimDir(): Vector3
	local cam = Workspace.CurrentCamera
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local ray = InputController.aimRay()
	if not root then
		return ray.Direction.Unit
	end
	aimParams.FilterDescendantsInstances = { char :: Instance, cam }
	local far = Config.Gear.gadgets.GrapplingHook.range or 120
	local hit = Workspace:Raycast(ray.Origin, ray.Direction.Unit * (far + 60), aimParams)
	local point = if hit then hit.Position else ray.Origin + ray.Direction.Unit * (far + 60)
	local dir = point - root.Position
	return if dir.Magnitude > 1 then dir.Unit else cam.CFrame.LookVector
end

local lastAim: Vector3? = nil
-- (polish pass 39) the Magnet Palm perk on this device: every rescue prompt (SiteKit tags them RescuePrompt with their
-- base reach and hold) reaches and fills as GearMath.rescueReach says for this hero's perks; the server checks the reach
local function rescuePrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") or prompt.MaxActivationDistance <= 0 then
		return -- (PhaseClient hides another phase's prompt at reach 0: left hidden)
	end
	local reach, hold = prompt:GetAttribute("RescueReach"), prompt:GetAttribute("RescueHold")
	if type(reach) == "number" and type(hold) == "number" then
		prompt.MaxActivationDistance, prompt.HoldDuration =
			GearMath.rescueReach(Config, State.hero.perks, reach, hold)
	end
end

function GadgetClient.init()
	CollectionService:GetInstanceAddedSignal("RescuePrompt"):Connect(rescuePrompt)
	-- (polish pass 47) and every prompt already here when the device starts: the added signal fires only for new ones,
	-- so a hero without the perk joining beside a live rescue saw the server's 24-stud prompt, held it from 20 studs
	-- and the server's own check (12 + 4) refused it with nothing on screen
	for _, prompt in CollectionService:GetTagged("RescuePrompt") do
		rescuePrompt(prompt)
	end
	local hadPalm = false
	State.Changed:Connect(function()
		local palm = State.hero.perks ~= nil and State.hero.perks.MagnetPalm == true
		if palm ~= hadPalm then
			hadPalm = palm
			for _, prompt in CollectionService:GetTagged("RescuePrompt") do
				rescuePrompt(prompt)
			end
		end
	end)
	InputController.Pressed:Connect(function(action)
		if action ~= "Gadget" or not State.hero.gadget or os.clock() < readyAt then
			return
		end
		lastAim = GadgetClient.aimDir()
		Net.send("GadgetUse", lastAim)
	end)
	Net.listen("GadgetResult", function(data)
		if not data.ok then
			-- (polish pass 35) a hook that found nothing in reach shot out and wound back with no sign at all
			local char = Players.LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if data.miss and data.kind == "GrapplingHook" and root and lastAim then
				HeroAnimator.gadget(Players.LocalPlayer, data.kind)
				GadgetFx.hook(
					Players.LocalPlayer,
					root.Position + lastAim * G.GrapplingHook.range,
					0.35,
					true
				)
			end
			return
		end
		if data.by then
			local who = HeroAnimator.byUserId(data.by)
			HeroAnimator.gadget(who, data.kind) -- their throw, toss or hook shot
			if data.target then
				draw(data.kind, data.target, who)
			end
			return
		end
		length = math.max(1, data.cd or 1)
		readyAt = os.clock() + length
		HeroAnimator.gadget(Players.LocalPlayer, data.kind)
		local row = G[data.kind]
		if data.kind == "GrapplingHook" and data.target then
			MoveController.arcTo(data.target, row.time, row.height)
			draw(data.kind, data.target, Players.LocalPlayer)
		elseif data.target then
			draw(data.kind, data.target, Players.LocalPlayer)
		end
	end)
end

return GadgetClient
