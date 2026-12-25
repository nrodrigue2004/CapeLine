-- RideClient: car and tram surfing and the hero carry on this device (nate, 2026-11-23, Everything Left 879, the rest
-- of his movement list; Config.Move.feel.surf and .carry, Shared.RideMath, RideService on the server).
-- Surfing (a `picks` hero: the Swing): falling (or zipping) onto a moving vehicle's roof catches it: an ambient
-- traffic car (Fx.CityLife.carUnder: they are this device's own and have no collision) or a server vehicle tagged
-- Surfable (a ray down finds it: the escorts, the towed car, the runaway tram). MoveController.follow then holds the
-- body on the roof at the vehicle's drawn pose (VehicleRig's eased pose, or the model eased here), turning with it;
-- the stick walks the roof, Down held crouches (surfLow: holds on through anything), a hard brake or turn throws a
-- standing rider off, and Leap jumps off carrying the vehicle's speed (RideMath.jumpOff). SurfOn / SurfOff tell
-- the server (its speed allowance, the car other devices draw under the rider).
-- The carry: flying (the Flight pick, or a Weightless buff) near a squadmate shows CARRY over them (tap it; B on PC);
-- the server asks them (CarryAsked: HANG ON / NO, one tap). Carrying (the Carrying attribute) the hero flies at
-- `scale` speed in the carrying pose and its prompt reads LET GO; carried (CarriedBy) the body hangs under the
-- carrier (MoveController.follow, `carried`), Leap or B lets go. Every device draws each carried hero under its
-- carrier every frame (their own replicated copy would trail behind at speed). RideNote's lines show as toasts.
-- Sounds: Config.Audio surfLand, surfJump (a throw off too), carryLift, carryDrop (PLACEHOLDER SOUND).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local RideMath = require(Shared:WaitForChild("RideMath"))
local TouchLayout = require(Shared:WaitForChild("TouchLayout"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))

local InputController = require(script.Parent.InputController)
local MoveController = require(script.Parent.MoveController)
local AudioController = require(script.Parent.AudioController)
local SquadClient = require(script.Parent.SquadClient)
local ThrowClient = require(script.Parent.ThrowClient)
local State = require(script.Parent.Parent.State)
local CityLife = require(script.Parent.Parent.Fx.CityLife)
local VehicleRig = require(script.Parent.Parent.Fx.VehicleRig)
local Kit = require(script.Parent.Parent.Ui.Kit)
local Popups = require(script.Parent.Parent.Ui.Popups)
local CarryCard = require(script.Parent.Parent.Ui.CarryCard)
local Toasts = require(script.Parent.Parent.Ui.Toasts)

local RideClient = {}
RideClient.Changed = Signal.new() -- (what) "surf", "carry", "carried" or "off"

local S = Config.Move.feel.surf
local C = Config.Move.feel.carry
local player = Players.LocalPlayer

type Surf = {
	car: any?, -- a traffic car (Fx.CityLife)
	model: Model?, -- or a tagged vehicle
	hx: number,
	hz: number,
	roofY: number, -- the roof over the vehicle pose's origin
	lx: number, -- the feet on the roof (the vehicle's frame)
	lz: number,
	sm: CFrame?, -- a tagged vehicle's pose eased here (when VehicleRig does not draw it)
	vel: Vector3,
	accel: number,
	crouch: boolean,
	thrown: boolean,
}
local surf: Surf? = nil
local offAt = -math.huge
local carriedFrom: { at: Vector3, t: number }? = nil
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function root(): BasePart?
	local ch = player.Character
	return ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function standHeight(): number
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	local r = root()
	return (if hum then hum.HipHeight else 2) + (if r then r.Size.Y / 2 else 1)
end

local function rootOf(p: Player): BasePart?
	local ch = p.Character
	return ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- a line from Config (RideNote keys; %s the name)
local function line(key: string, name: string?): string?
	local text = C.lines[key]
	if not text then
		return nil
	end
	return if string.find(text, "%s", 1, true) then string.format(text, name or "your squadmate") else text
end

---------------------------------------------------------------------------
-- Surfing
---------------------------------------------------------------------------

-- the vehicle's pose now, its velocity and acceleration (nil once it is gone)
local function vehiclePose(sf: Surf, dt: number): (CFrame?, Vector3, number)
	if sf.car then
		return CityLife.carPose(sf.car)
	end
	local m = sf.model
	if not m or m.Parent == nil then
		return nil, sf.vel, 0
	end
	local target = VehicleRig.poseOf(m)
	if not target then
		local base = if m.PrimaryPart then m.PrimaryPart.CFrame else m:GetPivot()
		local R = Config.Destruction.vehicles.rig
		local sm = sf.sm
		target = if sm == nil or (base.Position - sm.Position).Magnitude > R.snap
			then base
			else sm:Lerp(base, 1 - math.exp(-R.smooth * dt))
	end
	local cf = target :: CFrame
	local prev = sf.sm or cf
	sf.sm = cf
	local v = if dt > 0 then (cf.Position - prev.Position) / dt else sf.vel
	local accel = if dt > 0 then (v - sf.vel).Magnitude / dt else 0
	sf.accel += (accel - sf.accel) * math.min(1, dt * 12)
	return cf, v, sf.accel
end

local function endSurf()
	local sf = surf
	if not sf then
		return
	end
	surf = nil
	offAt = os.clock()
	if sf.car then
		CityLife.ride(nil)
	end
	MoveController.rideHint.leap, MoveController.rideHint.down = nil, nil
	Net.send("SurfOff")
	local r = root()
	if r then
		AudioController.play("surfJump", r.Position)
	end
	RideClient.Changed:Fire("off")
end

local function followSurf(dt: number): (CFrame?, Vector3?)
	local sf = surf
	if not sf then
		return nil, nil
	end
	local pose, v, accel = vehiclePose(sf, dt)
	if not pose then
		return nil, sf.vel -- the car turned off at the end of its road: off it at its speed
	end
	sf.vel = v
	sf.crouch = InputController.isDown("Down")
	if not RideMath.holds(S, accel, sf.crouch) then
		sf.thrown = true
		local tx, ty, tz = RideMath.throwOff(S, v.X, v.Y, v.Z)
		return nil, Vector3.new(tx, ty, tz)
	end
	-- the stick walks the roof (in the vehicle's frame)
	local wish = MoveController.wishDirs()
	local lw = pose:VectorToObjectSpace(wish)
	sf.lx, sf.lz = RideMath.walk(S, sf.lx, sf.lz, lw.X, lw.Z, sf.crouch, dt, sf.hx, sf.hz)
	MoveController.followMode(if sf.crouch then "surfLow" else "surf")
	return pose * CFrame.new(sf.lx, sf.roofY + standHeight(), sf.lz), v
end

local function startSurf(sf: Surf, kind: number, id: number, look: number, paint: number)
	surf = sf
	if not MoveController.follow(followSurf, "surf") then
		surf = nil
		if sf.car then
			CityLife.ride(nil)
		end
		return
	end
	MoveController.rideHint.leap, MoveController.rideHint.down = S.words.leap, S.words.down
	Net.send("SurfOn", kind, id, look, paint)
	local r = root()
	if r then
		AudioController.play("surfLand", r.Position)
	end
	RideClient.Changed:Fire("surf")
end

-- a tagged vehicle's roof in its pose frame (half sizes and the roof's height over the pose's origin)
local function roofOf(m: Model, pose: CFrame): (number, number, number)
	local cf, size = m:GetBoundingBox()
	local mid = pose:PointToObjectSpace(cf.Position)
	return size.X / 2, size.Z / 2, mid.Y + size.Y / 2
end

local function surfable(inst: Instance): Model?
	local m = inst:FindFirstAncestorWhichIsA("Model")
	while m do
		if CollectionService:HasTag(m, S.tag) then
			return m
		end
		m = m.Parent and m.Parent:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

local CATCH_MODES = { air = true, glide = true, dash = true }

local function tryCatch(now: number)
	if surf or MoveController.following() or now - offAt < S.cooldown then
		return
	end
	if not RideMath.surfPick(S, State.hero.mobility) or not CATCH_MODES[MoveController.mode] then
		return
	end
	if MoveController.held() or player:GetAttribute("Downed") == true or player:GetAttribute("CarriedBy") then
		return
	end
	local r = root()
	if not r then
		return
	end
	local fall = -MoveController.velocity.Y
	local feet = r.Position - Vector3.new(0, standHeight(), 0)
	-- a traffic car (this device's own)
	local car = CityLife.carUnder(feet, fall)
	if car then
		local pose = CityLife.carPose(car)
		if pose then
			local l = pose:PointToObjectSpace(feet)
			local hx, hz = S.car.size[1] / 2, S.car.size[2] / 2
			local lx, lz = RideMath.clampRoof(S, l.X, l.Z, hx, hz)
			local look, paint = CityLife.ride(car)
			startSurf({
				car = car,
				hx = hx,
				hz = hz,
				roofY = S.car.roof,
				lx = lx,
				lz = lz,
				vel = Vector3.zero,
				accel = 0,
				crouch = false,
				thrown = false,
			}, 1, 0, look, paint)
			return
		end
	end
	-- a tagged server vehicle under the feet
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local hit =
		Workspace:Raycast(r.Position, Vector3.new(0, -(standHeight() + S.catchBelow + 0.5), 0), params)
	local m = hit and surfable(hit.Instance)
	local id = m and m:GetAttribute("SurfId")
	if m and type(id) == "number" then
		local pose = VehicleRig.poseOf(m) or (if m.PrimaryPart then m.PrimaryPart.CFrame else m:GetPivot())
		local hx, hz, roofY = roofOf(m, pose)
		local l = pose:PointToObjectSpace(feet)
		if RideMath.catches(S, l.X, l.Y, l.Z, hx, hz, roofY, fall) then
			local lx, lz = RideMath.clampRoof(S, l.X, l.Z, hx, hz)
			startSurf({
				model = m,
				hx = hx,
				hz = hz,
				roofY = roofY,
				lx = lx,
				lz = lz,
				sm = pose,
				vel = Vector3.zero,
				accel = 0,
				crouch = false,
				thrown = false,
			}, 2, id, 0, 0)
		end
	end
end

local function jumpOff()
	local sf = surf
	if not sf then
		return
	end
	local wish = MoveController.wishDirs()
	local vx, vy, vz = RideMath.jumpOff(S, sf.vel.X, sf.vel.Y, sf.vel.Z, wish.X, wish.Z)
	MoveController.unfollow(Vector3.new(vx, vy, vz)) -- (Unfollowed ends the surf)
end

---------------------------------------------------------------------------
-- The carry
---------------------------------------------------------------------------

local function carrierOf(p: Player): Player?
	local id = p:GetAttribute("CarriedBy")
	return if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
end

-- where a carried hero's root hangs under its carrier's (the carrier's yaw only: the flight's tilt stays out)
local function holdPose(carrier: BasePart): CFrame
	local _, yaw = carrier.CFrame:ToOrientation()
	local h = C.hold
	local who = Players:GetPlayerFromCharacter(carrier.Parent :: Model)
	if who and who:GetAttribute("CarryUp") == true then
		-- (2026-12-25, the team throw) held up overhead, lying along the way they will fly
		return CFrame.new(carrier.Position)
			* CFrame.Angles(0, yaw, 0)
			* CFrame.new(0, 4.6, 0)
			* CFrame.Angles(math.rad(-80), 0, 0)
	end
	return CFrame.new(carrier.Position) * CFrame.Angles(0, yaw, 0) * CFrame.new(h[1], h[2], h[3])
end

local function followCarried(_dt: number): (CFrame?, Vector3?)
	local carrier = carrierOf(player)
	local cr = carrier and rootOf(carrier)
	if not cr then
		return nil, nil
	end
	local pose = holdPose(cr)
	local from = carriedFrom
	if from then
		local k = RideMath.rise(C, os.clock() - from.t)
		if k < 1 then
			pose = CFrame.new(from.at:Lerp(pose.Position, k)) * pose.Rotation
		end
	end
	return pose, cr.AssemblyLinearVelocity
end

local function canFlyNow(): boolean
	return MoveController.canFly() and MoveController.mode == "fly"
end

-- the squadmate a CARRY prompt is over now (nil: none)
local promptFor: Player? = nil
local function nearestMate(): Player?
	local r = root()
	if not r or not canFlyNow() or player:GetAttribute("Carrying") or player:GetAttribute("CarriedBy") then
		return nil
	end
	if not SquadClient.inSquad() then
		return nil
	end
	local best, bestD = nil, C.reach
	for _, p in Players:GetPlayers() do
		if
			p ~= player
			and SquadClient.isMate(p)
			and p:GetAttribute("CarriedBy") == nil
			and p:GetAttribute("Carrying") == nil
		then
			local pr = rootOf(p)
			local d = pr and (pr.Position - r.Position).Magnitude
			if d and d <= bestD and p:GetAttribute("Downed") ~= true then
				best, bestD = p, d
			end
		end
	end
	return best
end

local function ask()
	if player:GetAttribute("Carrying") or player:GetAttribute("CarriedBy") then
		Net.send("CarryDrop")
	elseif promptFor then
		Net.send("CarryAsk", promptFor.UserId)
	end
end

-- the input surfing and the carry take first (MoveController.rideInput)
local function onInput(action: string, down: boolean): boolean
	if surf then
		if action == "Leap" then
			if down then
				jumpOff()
			end
			return true
		elseif action == "Down" then
			return true -- held: crouch and hold on (read each frame)
		end
		return false
	end
	if player:GetAttribute("CarriedBy") then
		if action == "Leap" then
			if down then
				Net.send("CarryDrop")
				local carrier = carrierOf(player)
				local cr = carrier and rootOf(carrier)
				MoveController.unfollow(if cr then cr.AssemblyLinearVelocity else nil)
			end
			return true
		end
		return action == "Down" -- no slide or flip while hanging
	end
	return false
end

---------------------------------------------------------------------------
-- The prompt and the card
---------------------------------------------------------------------------

local gui: BillboardGui
local button: TextButton
local anchor: Part
local card: Frame
local cardUntil = 0

local function buildUi()
	anchor = Instance.new("Part")
	anchor.Name = "CarryAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Parent = Workspace
	gui = Instance.new("BillboardGui")
	gui.Name = "CarryPrompt"
	gui.Size = UDim2.fromOffset(150, 60)
	gui.StudsOffset = Vector3.new(0, 4.5, 0)
	gui.AlwaysOnTop = true
	gui.Active = true
	gui.Enabled = false
	gui.Adornee = anchor
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	button = Kit.button({
		Text = C.words.ask,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Kit.color.volt,
		maxText = 26,
	}, ask)
	button.Parent = gui

	-- the ask card (Ui.CarryCard: in the touch corner on phones, the missions lane's phone pass)
	CarryCard.init(function(answer: number)
		Net.send("CarryAnswer", answer)
	end)
	card = CarryCard.card :: Frame
end

local function showCard(data: { [string]: any })
	local life = tonumber(data.life) or C.askLife
	local at = os.clock()
	Popups.panel("carryAsk", function()
		return card
	end)
	Popups.show("carryAsk", function()
		cardUntil = at + life
		CarryCard.show(if data.name ~= nil then tostring(data.name) else nil, data.throw == true)
	end, function()
		return card.Visible
	end, function()
		card.Visible = false
	end)
end

---------------------------------------------------------------------------

local function carryChanged()
	local carrying = player:GetAttribute("Carrying") ~= nil
	MoveController.carrying = carrying
	MoveController.setScale("heroCarry", if carrying then C.scale else nil)
	local r = root()
	if carrying then
		if r then
			AudioController.play("carryLift", r.Position)
		end
		RideClient.Changed:Fire("carry")
	end
	local carrier = carrierOf(player)
	if carrier then
		if surf then
			MoveController.unfollow()
		end
		carriedFrom = if r then { at = r.Position, t = os.clock() } else nil
		if MoveController.follow(followCarried, "carried") then
			MoveController.rideHint.leap = C.words.leap
			MoveController.rideHint.down = nil
			if r then
				AudioController.play("carryLift", r.Position)
			end
			RideClient.Changed:Fire("carried")
		end
	elseif MoveController.following() == "carried" then
		local last = carriedFrom
		carriedFrom = nil
		MoveController.unfollow()
		if r and last then
			AudioController.play("carryDrop", r.Position)
		end
	end
	if not carrying and not carrier then
		RideClient.Changed:Fire("off")
	end
end

-- every carried hero drawn under its carrier on this device (yours: MoveController.follow does it)
local function drawCarried()
	for _, p in Players:GetPlayers() do
		if p ~= player then
			local carrier = carrierOf(p)
			local cr = carrier and rootOf(carrier)
			local pr = rootOf(p)
			if cr and pr then
				pr.CFrame = holdPose(cr)
			end
		end
	end
end

local function step()
	local now = os.clock()
	tryCatch(now)
	-- the CARRY / LET GO prompt
	local holding = player:GetAttribute("Carrying")
	local mate = nearestMate()
	promptFor = mate
	local target: Player? = mate
	if type(holding) == "number" then
		target = Players:GetPlayerByUserId(holding)
	end
	local tr = target and rootOf(target)
	if tr then
		anchor.CFrame = CFrame.new(tr.Position)
		button.Text = if holding and player:GetAttribute("CarryUp") == true
			then (if InputController.device == "touch"
				then "ATTACK: THROW"
				else "THROW: " .. (if InputController.device == "gamepad"
					then InputController.padHints.Basic
					else "click"))
			elseif holding then C.words.catch
			else C.words.ask
		-- a thumb-sized tap target on touch (Config.Ui.phone.prompt; the missions lane's phone pass)
		local pw, ph = TouchLayout.prompt(Config, InputController.device == "touch")
		if gui.Size.X.Offset ~= pw or gui.Size.Y.Offset ~= ph then
			gui.Size = UDim2.fromOffset(pw, ph)
		end
		gui.Enabled = true
	else
		gui.Enabled = false
	end
	if card.Visible and now > cardUntil then
		card.Visible = false
		Net.send("CarryAnswer", 0)
	end
end

function RideClient.surfing(): boolean
	return surf ~= nil
end

function RideClient.init()
	buildUi()
	MoveController.rideInput = onInput
	-- B (the interact key) asks or lets go while a CARRY or LET GO prompt shows (before a grab of a thing near)
	local before = ThrowClient.catchTaken
	ThrowClient.catchTaken = function(): boolean
		return (before ~= nil and before()) or gui.Enabled or player:GetAttribute("CarriedBy") ~= nil
	end
	InputController.Pressed:Connect(function(action: string)
		if action == "Catch" and card.Visible and InputController.device == "gamepad" then
			-- a pad's X (square) says HANG ON to the ask card from play (console lane; the card shows it)
			card.Visible = false
			Net.send("CarryAnswer", 1)
		elseif action == "Catch" and gui.Enabled and not ThrowClient.holding() then
			ask()
		elseif action == "Catch" and player:GetAttribute("CarriedBy") then
			Net.send("CarryDrop")
		end
	end)
	MoveController.Unfollowed:Connect(function()
		if surf then
			endSurf()
		end
		if player:GetAttribute("CarriedBy") then
			Net.send("CarryDrop") -- off the carrier on this device (a pull-back, a knock, a dash): the server lets go too
			MoveController.rideHint.leap = nil
		end
	end)
	player:GetAttributeChangedSignal("Carrying"):Connect(carryChanged)
	player:GetAttributeChangedSignal("CarriedBy"):Connect(carryChanged)
	player.CharacterAdded:Connect(function()
		surf = nil
		CityLife.ride(nil)
		MoveController.setScale("heroCarry", nil)
	end)
	Net.listen("CarryAsked", function(data)
		if type(data) == "table" then
			showCard(data)
		end
	end)
	Net.listen("RideNote", function(data)
		if type(data) ~= "table" or type(data.key) ~= "string" then
			return
		end
		local text = line(data.key, if type(data.name) == "string" then data.name else nil)
		if text then
			Toasts.show({ id = "note", text = text })
		end
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("RideClient", step))
	RunService.RenderStepped:Connect(drawCarried)
end

return RideClient
