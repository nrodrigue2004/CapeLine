-- CameraController: keeps the default Roblox follow camera (players already know it, on every device) and
-- adds the juice: FOV widens 6% on a leap and stretches at boost, short shakes on landing, hits and supers
-- (spec: juice table). Shake and FOV punches are off in reduce-flashing mode.
-- The dynamic camera (nate's lore, build plan step 7, K3; Config.Cinema.camera): a slight lean into dashes, a
-- gentle push in on heavy hits and finishers, a small orbit round the hero on supers. On by default; Settings
-- "Camera motion" scales it (CinemaPlan.motion: Full, Reduced halves, Off removes, shakes and punches too);
-- Reduce flashing still removes flashes and shakes. No new tables per frame: the motion scales live in one
-- table refreshed only when a setting changes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local CinemaPlan = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CinemaPlan"))
local BossCinema = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("BossCinema"))
local PadScheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PadScheme"))
local TouchLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TouchLayout"))
local SteerHelp = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SteerHelp"))

local MoveController = require(script.Parent.MoveController)
local InputController = require(script.Parent.InputController)
local CamClear = require(script.Parent.CamClear)
local TravelSpeed = require(script.Parent.TravelSpeed)

local CameraController = {}
-- console lane: how far (degrees) the nearest robot is off the crosshair, or nil (CombatClient sets it; the pad's
-- camera friction)
CameraController.padFriction = nil :: (() -> number?)?
-- (first-30 polish, 2026-11-20) a cutscene owns the field of view: CinemaClient sets this while its camera plays,
-- so the gameplay FOV (the leap and boost widening) never pumps the zoom mid-shot; kicks and pushes still land
CameraController.fovOverride = nil :: number?
CameraController.reduceMotion = false -- Settings: Reduce flashing (no shakes, punches or hit-pause)
CameraController.motionOption = 0 -- Settings: Camera motion (0 Full, 1 Reduced, 2 Off)
CameraController.motion = CinemaPlan.motion(Config, 0, false) -- the scales in use (CinemaPlan.Motion)

local F = Config.Fx.fov
local CC = Config.Cinema.camera
local shakeTime, shakeLeft, shakeAmount = 0, 0, 0
local fovKick = 0
-- hit feel (EL 839): the camera's kick along a hit (CameraController.kick): a jolt that eases back
local kickVec, kickTime, kickLeft = Vector3.zero, 0, 0
local pushKick = 0
local lean, leanWant, leanUntil = 0, 0, 0
local orbitTotal, orbitLeft = 0, 0
-- cinematic movement (2026-11-23): the flight bank, the boost rumble and the landing dip
local bank = 0
local lastYaw: number? = nil
local dipTotal, dipLeft = 0, 0
-- the super cut-in (2026-11-23, Everything Left 853): a short close shot of the hero from the front as a super
-- goes off (CameraController.cutIn), skipped by any key or tap, none on Camera motion Off or Reduce flashing
local cutLeft, cutNext = 0, 0
-- the boss shots (2026-11-23, EL 884; Config.Cinema.boss): the entrance push in on a boss from behind your hero and the
-- finisher's orbit round it, blended over the follow camera, skipped by any key or tap, never through a wall
type BossShot = { kind: string, t: number, at: Vector3, height: number, yaw0: number }
local bossShot: BossShot? = nil
local fightShot: {
	at: (t: number, cam: CFrame) -> (Vector3?, Vector3?),
	t: number,
	time: number,
	blend: number,
	loose: boolean, -- looking round or acting ends it
}? =
	nil
-- the Swing's speed feel (2026-11-19, Config.Move.mobility.swing.feel): FOV wider and the camera pulled back with
-- the swing's speed, both scaled by Camera motion (Off: none)
local SWING = Config.Move.mobility.swing.feel
local swingPull = 0
-- the blend back from a cutscene's last shot to the follow camera (CameraController.blendFrom)
local blendCf: CFrame? = nil
local blendTime, blendLeft = 0, 0
local pullParams = RaycastParams.new()
-- (polish pass 6, perf) the pull rays' filter is set only when the character changes (it was a new list every frame of
-- a swing, a fast flight or a cut-in)
local pullOn: Instance? = nil
local function pullFilter(char: Instance)
	if pullOn ~= char then
		pullOn = char
		pullParams.FilterDescendantsInstances = { char }
	end
end
pullParams.FilterType = Enum.RaycastFilterType.Exclude

-- Settings changed: Camera motion's option and Reduce flashing (the scales are kept in one table)
function CameraController.setMotion(option: number?, reduceFlashing: boolean?)
	if option ~= nil then
		CameraController.motionOption = option
	end
	if reduceFlashing ~= nil then
		CameraController.reduceMotion = reduceFlashing
	end
	CinemaPlan.motion(
		Config,
		CameraController.motionOption,
		CameraController.reduceMotion,
		CameraController.motion
	)
end

function CameraController.shake(time: number, amount: number)
	local scale = CameraController.motion.shake
	if CameraController.reduceMotion or scale <= 0 then
		return
	end
	amount *= scale
	if amount >= shakeAmount * (shakeLeft / math.max(shakeTime, 1e-3)) then
		shakeTime, shakeLeft, shakeAmount = time, time, amount
	end
end

-- (polish pass 17) the character's body scale (Model:GetScale; a form scales it on the server), 1 without one
local function bodyScale(char: Model?): number
	if not char then
		return 1
	end
	local ok, s = pcall(function()
		return char:GetScale()
	end)
	return if ok and type(s) == "number" then s else 1
end

-- The super cut-in: the camera cuts to a close shot of your hero's front for CC.cutIn.time s, at most once every
-- CC.cutIn.gap s; false when it did not (motion off, a cutscene, too soon)
function CameraController.cutIn(): boolean
	local cam = Workspace.CurrentCamera
	local now = os.clock()
	if
		CameraController.reduceMotion
		or CameraController.motion.push <= 0
		or now < cutNext
		or not cam
		or cam.CameraType == Enum.CameraType.Scriptable
		or CameraController.fovOverride
	then
		return false
	end
	cutLeft, cutNext = CC.cutIn.time, now + CC.cutIn.gap
	return true
end

local function shotFree(): boolean
	local cam = Workspace.CurrentCamera
	return not (
		CameraController.reduceMotion
		or CameraController.motion.push <= 0
		or not cam
		or cam.CameraType == Enum.CameraType.Scriptable
		or CameraController.fovOverride
	)
end

-- gaps122: is a super cut-in or a boss shot on screen now? (LockClient leaves the camera to it meanwhile)
function CameraController.shotActive(): boolean
	return cutLeft > 0 or bossShot ~= nil or fightShot ~= nil
end

-- A fight's own short shot (2026-12-25, Config.Brawl: a finisher's close camera, the follow of someone you sent through a
-- building): at(t, cam) gives the eye and what it looks at (no eye: it stays where the player's camera is and only turns);
-- blended in and out over `blend` s. False when none may start now (Camera motion Off, Reduce flashing, another shot)
function CameraController.brawlShot(
	at: (t: number, cam: CFrame) -> (Vector3?, Vector3?),
	time: number,
	blend: number,
	loose: boolean?
): boolean
	if bossShot or cutLeft > 0 or not shotFree() then
		return false
	end
	fightShot = { at = at, t = 0, time = time, blend = math.max(0.05, blend), loose = loose == true }
	return true
end

function CameraController.endBrawlShot()
	local f = fightShot
	if f then
		f.time = math.min(f.time, f.t + f.blend) -- it eases out from here
	end
end

-- Is a boss shot (or a cutscene's camera) free to start now? (Fx.BossFightFx waits for a cutscene to end)
function CameraController.bossShotFree(): boolean
	return bossShot == nil and cutLeft <= 0 and shotFree()
end

-- A boss shot (EL 884): kind "intro" (the entrance push in on the boss at `at`, `height` tall) or "orbit" (the
-- finisher's turn round it); false when it did not start (Camera motion Off, Reduce flashing, a cutscene)
function CameraController.bossShot(kind: string, at: Vector3, height: number): boolean
	if not shotFree() then
		return false
	end
	local cam = Workspace.CurrentCamera
	local off = cam.CFrame.Position - at
	bossShot = { kind = kind, t = 0, at = at, height = height, yaw0 = math.atan2(off.Z, off.X) }
	cutLeft = 0
	return true
end

-- A kick along a hit (hit feel, EL 839; Shared.HitFeel.kick sets `studs` by the hit's class, capped): the camera jolts
-- `studs` along `dir` and eases back over `time` s. Scaled by Camera motion's shake; none under Reduce flashing
function CameraController.kick(dir: Vector3, studs: number, time: number?)
	local scale = CameraController.motion.shake
	if CameraController.reduceMotion or scale <= 0 or studs <= 0 or dir.Magnitude < 1e-3 then
		return
	end
	local want = dir.Unit * studs * scale
	if kickLeft <= 0 or want.Magnitude >= kickVec.Magnitude * (kickLeft / math.max(kickTime, 1e-3)) then
		kickVec, kickTime, kickLeft = want, time or 0.14, time or 0.14
	end
end

-- A quick FOV push (camera push 8% on clash moments; small on supers)
function CameraController.punch(amount: number)
	if not CameraController.reduceMotion then
		fovKick = math.max(fovKick, amount * CameraController.motion.push)
	end
end

-- A gentle push in (the FOV narrows a little, then eases back): heavy hits and finishers. scaled: the amount
-- already carries the Camera motion scale (a finisher's plan)
function CameraController.push(amount: number?, scaled: boolean?)
	local a = (amount or CC.push.heavy) * (if scaled then 1 else CameraController.motion.push)
	if a > pushKick then
		pushKick = a
	end
end

-- A slight lean (roll) into a dash: dir is the dash's way in the world
function CameraController.lean(dir: Vector3)
	local cam = Workspace.CurrentCamera
	local m = CameraController.motion.lean
	if not cam or m <= 0 then
		return
	end
	leanWant = -dir:Dot(cam.CFrame.RightVector) * CC.lean.max * m
	leanUntil = os.clock() + 0.25
end

-- A small orbit round the hero on a super (the swing keeps going the way it started; the player still steers)
function CameraController.orbit(sign: number?)
	local m = CameraController.motion.orbit
	if m <= 0 or orbitLeft > 0 then
		return
	end
	orbitTotal = CC.orbit.super * m * (if (sign or 1) < 0 then -1 else 1)
	orbitLeft = CC.orbit.time
end

-- A cutscene ended (CinemaClient): ease the camera from its last shot to the follow camera over `seconds`
-- instead of snapping behind the hero (first-30 polish: nate found the cutscenes' ends jumpy)
function CameraController.blendFrom(cf: CFrame, seconds: number)
	if seconds <= 0 then
		return
	end
	blendCf, blendTime, blendLeft = cf, seconds, seconds
end

-- (polish pass 16) the shots a respawn or a server move (a mission pocket, the HQ, a fast travel's landing, a fall's
-- set-down) must not carry: a boss's entrance push or finisher orbit kept aiming at the arena from inside the pocket,
-- a cut-in or a cutscene's blend-back framed the old spot, a landing dip or a kick from before the move played after
-- it. The FOV punches only ease back, so they may stay.
function CameraController.resetShots()
	bossShot = nil
	fightShot = nil
	cutLeft = 0
	blendLeft, blendCf = 0, nil
	orbitLeft = 0
	dipLeft = 0
	kickLeft = 0
	shakeLeft = 0
	leanWant, leanUntil = 0, 0
	swingPull = 0
	lastYaw = nil
end
-- The touch steering help (the mobility rework, 2026-12-25; Shared.SteerHelp): going fast on a phone with no thumb
-- turning the camera, a building ahead at a slant turns the view gently round it. Answers radians this frame.
local STEER = Config.Move.momentum.steer
local steerAt, steerWant, steerNow = 0, 0, 0
local STEER_MODES = {
	fly = true,
	air = true,
	glide = true,
	swing = true,
	ground = true,
	water = true,
	powerSlide = true,
}
local steerParams = RaycastParams.new()
steerParams.FilterType = Enum.RaycastFilterType.Exclude
local steerOn: Instance? = nil
local steerFrom, steerDir = Vector3.zero, Vector3.zAxis
local function steerRay(yaw: number, reach: number): (number?, number)
	local dir = CFrame.Angles(0, -math.rad(yaw), 0) * steerDir -- right is +
	local hit = Workspace:Raycast(steerFrom, dir * reach, steerParams)
	if not hit or math.abs(hit.Normal.Y) > 0.5 then
		return nil, 0 -- open, or only a slope or a street
	end
	local inst = hit.Instance
	if inst:IsA("BasePart") and (not inst.Anchored or inst.Size.Y < 10) then
		return nil, 0 -- a car, a robot, a kerb: nothing to go round
	end
	return hit.Distance, math.abs(dir:Dot(hit.Normal))
end
function CameraController.steerHelp(dt: number): number
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local v = MoveController.velocity
	local flat = Vector3.new(v.X, 0, v.Z)
	local now = os.clock()
	if
		InputController.device ~= "touch"
		or not root
		or not STEER_MODES[MoveController.mode]
		or MoveController.lockAt
		or InputController.looking()
		or flat.Magnitude < STEER.from
	then
		steerWant = 0
	elseif now - steerAt >= STEER.every then
		steerAt = now
		if steerOn ~= char then
			steerOn = char
			steerParams.FilterDescendantsInstances = { char :: Instance }
		end
		steerFrom, steerDir = root.Position, flat.Unit
		steerWant = SteerHelp.want(STEER, flat.Magnitude, steerRay)
	end
	steerNow += (steerWant - steerNow) * math.min(1, dt * STEER.ease)
	if math.abs(steerNow) < 0.01 then
		return 0
	end
	return -steerNow * math.rad(STEER.rate) * dt
end

-- a root that moved this far in one frame was moved by the server (no flight goes 150 studs in a frame)
local TELEPORT = 150
local lastRoot: Vector3? = nil

function CameraController.init()
	-- any key, click or tap skips the super cut-in (polish pass 12: moving does not: a stick nudge, or a finger on
	-- the move stick, Shared.TouchLayout.skipsShot)
	game:GetService("UserInputService").InputBegan:Connect(function(input: InputObject)
		local v = Workspace.CurrentCamera.ViewportSize
		if
			TouchLayout.skipsShot(
				input.UserInputType.Name,
				input.KeyCode.Name,
				input.Position.X,
				input.Position.Y,
				v.X,
				v.Y,
				InputController.stickMode
			)
		then
			cutLeft = 0
			bossShot = nil -- and a boss's entrance or finisher shot (EL 884)
			if fightShot and fightShot.loose then
				CameraController.endBrawlShot()
			end
		end
	end)
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(function()
		CameraController.resetShots()
		lastRoot = nil
	end)
	player.CameraMaxZoomDistance = 60
	player.CameraMinZoomDistance = 6
	-- (polish pass 17) a scaled form's body (Grow, Titan Form, the Chimera, Siege, the mech) zooms out with it, and
	-- back to the plain range as it ends (CinemaPlan.formZoom); checked a few times a second
	local zoomScale = 1
	task.spawn(function()
		while true do
			task.wait(0.25)
			local s = bodyScale(player.Character)
			if math.abs(s - zoomScale) > 0.01 then
				zoomScale = s
				local lo, hi = CinemaPlan.formZoom(Config, s)
				player.CameraMaxZoomDistance = hi
				player.CameraMinZoomDistance = lo
			end
		end
	end)
	local leapGlow = 0
	MoveController.Leaped:Connect(function()
		leapGlow = 0.6
	end)
	MoveController.Landed:Connect(function(_, fallSpeed: number)
		local ls = Config.Fx.landShake
		if fallSpeed >= ls.minFall then
			CameraController.shake(ls.time, ls.amount * math.clamp(fallSpeed / 60, 0.5, 2))
		end
		-- a hard landing dips the camera and springs it back (Cinema.camera.landDip)
		local D = CC.landDip
		if fallSpeed >= D.minFall and CameraController.motion.push > 0 then
			dipTotal = math.min(D.max, D.studs * fallSpeed / D.minFall) * CameraController.motion.push
			dipLeft = D.time
		end
	end)
	-- one-hand flight's auto-turn: the stick's sideways push swings the camera (and so the flight path)
	-- around the hero before the default camera runs
	RunService:BindToRenderStep(
		"CapelineAutoTurn",
		Enum.RenderPriority.Camera.Value - 1,
		FrameProf.wrap("CameraController", function(dt)
			local rate = InputController.turnRate()
			local yaw = 0
			if math.abs(rate) >= 0.08 then
				yaw = -rate * 2.2 * dt -- about 125 degrees a second at full push
			end
			-- console lane (EL 890): the right stick's camera speed setting and the light aim friction near a robot,
			-- on top of Roblox's own turn (Shared.PadScheme.camTurn)
			local pitch = 0
			if InputController.device == "gamepad" then
				local look = InputController.padLook
				local fr = 1
				if look.Magnitude >= Config.Input.camera.dead and CameraController.padFriction then
					fr = PadScheme.friction(Config, CameraController.padFriction(), InputController.padAssist)
				end
				local py, pp = PadScheme.camTurn(Config, look.X, look.Y, InputController.padSens, fr, dt)
				yaw += py
				pitch = pp
			end
			yaw += CameraController.steerHelp(dt)
			-- a super's small orbit: an eased swing of orbitTotal over CC.orbit.time
			if orbitLeft > 0 then
				local T = CC.orbit.time
				local k0 = 1 - orbitLeft / T
				orbitLeft = math.max(0, orbitLeft - dt)
				local k1 = 1 - orbitLeft / T
				yaw += orbitTotal * (CinemaPlan.ease(k1) - CinemaPlan.ease(k0))
			end
			if yaw == 0 and pitch == 0 then
				return
			end
			local cam = Workspace.CurrentCamera
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or cam.CameraType == Enum.CameraType.Scriptable then
				return
			end
			local pivot = root.Position
			local cf = CFrame.new(pivot) * CFrame.Angles(0, yaw, 0) * CFrame.new(-pivot) * cam.CFrame
			if pitch ~= 0 then
				-- about the camera's right axis, kept inside maxPitch
				local now = math.asin(math.clamp(cf.LookVector.Y, -1, 1))
				local limit = math.rad(Config.Input.camera.maxPitch)
				local d = math.clamp(now + pitch, -limit, limit) - now
				if math.abs(d) > 1e-5 then
					cf = CFrame.new(pivot) * CFrame.fromAxisAngle(cf.RightVector, d) * CFrame.new(-pivot) * cf
				end
			end
			cam.CFrame = cf
		end)
	)
	RunService:BindToRenderStep(
		"CapelineCamera",
		Enum.RenderPriority.Camera.Value + 1,
		FrameProf.wrap("CameraController", function(dt)
			local cam = Workspace.CurrentCamera
			local r0 = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local rp = r0 and r0.Position
			if rp and lastRoot and (rp - lastRoot).Magnitude > TELEPORT then
				CameraController.resetShots()
			end
			lastRoot = rp
			local mode = MoveController.mode
			-- (polish pass 26) the speed feel for every move (CinemaPlan.speedView): a boost, a leap and a flight as
			-- before, read against the hero's own trained cruise (a trained flier cruising read as "fast"), and any
			-- fast move off a flight (Super-speed's run, wall runs, rides, dashes, swings) widens and pulls back too
			local mv = MoveController.velocity
			local cruise = MoveController.config().flight.cruise
			local viewK, viewPull = CinemaPlan.speedView(
				Config,
				mode,
				mv.Magnitude,
				Vector3.new(mv.X, 0, mv.Z).Magnitude,
				cruise,
				MoveController.boosting,
				leapGlow > 0,
				CameraController.motion.push
			)
			-- (the mobility rework, 2026-12-25) the travel speed widens and pulls back on top, for every pick
			local travelK = TravelSpeed.k * CameraController.motion.push
			viewPull += CC.travel.pull * travelK
			local target = F.base * viewK * (1 + CC.travel.fov * travelK)
			local sp = MoveController.swingPose
			local swingK = if sp.state ~= "none"
				then math.clamp(sp.speed, 0, 1) * CameraController.motion.push
				else 0
			if swingK > 0 then
				target = math.max(target, F.base * (1 + SWING.fov * swingK))
			end
			leapGlow = math.max(0, leapGlow - dt)
			fovKick = math.max(0, fovKick - dt * 0.6)
			pushKick = math.max(0, pushKick - dt * (CC.push.heavy / CC.push.time))
			local scripted = cam.CameraType == Enum.CameraType.Scriptable
			local over = CameraController.fovOverride
			if over then
				-- a cutscene's own FOV (the kicks and pushes still land on it)
				local want = over * (1 + fovKick - pushKick)
				cam.FieldOfView += (want - cam.FieldOfView) * math.min(1, dt * F.blend * 2)
			elseif not scripted then
				-- (a Scriptable camera that is no cutscene, the HQ's or a preview's, keeps the FOV it set)
				local want = target * (1 + fovKick - pushKick)
				cam.FieldOfView += (want - cam.FieldOfView) * math.min(1, dt * F.blend)
			end
			-- the blend back from a cutscene's last shot: eased in from where the shot left the camera
			if blendLeft > 0 and blendCf then
				if scripted then
					blendLeft = 0
				else
					blendLeft = math.max(0, blendLeft - dt)
					local k = CinemaPlan.ease(1 - blendLeft / blendTime)
					cam.CFrame = (blendCf :: CFrame):Lerp(cam.CFrame, k)
				end
			end
			-- the dash lean: rolls in fast, settles back slower (not while a cutscene owns the camera)
			local wantLean = if os.clock() < leanUntil then leanWant else 0
			local rate = if math.abs(wantLean) > math.abs(lean) then CC.lean.rise else CC.lean.fall
			lean += (wantLean - lean) * math.min(1, dt * rate)
			if math.abs(lean) > 1e-4 and cam.CameraType ~= Enum.CameraType.Scriptable then
				cam.CFrame *= CFrame.Angles(0, 0, lean)
			end
			-- (2026-11-23, cinematic movement) flying, the camera banks into the turn: the camera's own yaw rate
			-- this frame, by speed; eased in and out
			local look = cam.CFrame.LookVector
			local yawNow = math.atan2(-look.X, -look.Z)
			local wantBank = 0
			if mode == "swing" and sp.anchor and rp then
				-- (2026-12-25) swinging, the view leans in toward the side the line hangs from
				local off = (sp.anchor :: Vector3) - rp
				local side = if off.Magnitude > 1 then off.Unit:Dot(cam.CFrame.RightVector) else 0
				wantBank = -side * SWING.tilt * swingK * CameraController.motion.lean
			elseif mode == "fly" and lastYaw and dt > 0 and cam.CameraType ~= Enum.CameraType.Scriptable then
				local d = (yawNow - lastYaw + math.pi) % (2 * math.pi) - math.pi
				local speedK = math.clamp(MoveController.velocity.Magnitude / cruise, 0, 1.5)
				wantBank = math.clamp(d / dt / 3, -1, 1) * CC.bank.max * speedK * CameraController.motion.lean
			end
			lastYaw = yawNow
			bank += (wantBank - bank) * math.min(
				1,
				dt * (if math.abs(wantBank) > math.abs(bank) then CC.bank.rise else CC.bank.fall)
			)
			if math.abs(bank) > 1e-4 and cam.CameraType ~= Enum.CameraType.Scriptable then
				cam.CFrame *= CFrame.Angles(0, 0, bank)
			end
			-- the landing dip: down fast, back up eased
			if dipLeft > 0 then
				dipLeft = math.max(0, dipLeft - dt)
				local k = dipLeft / CC.landDip.time
				if cam.CameraType ~= Enum.CameraType.Scriptable then
					cam.CFrame -= Vector3.new(0, dipTotal * math.sin(k * math.pi) * k, 0)
				end
			end
			-- boosting: a fine rumble that grows with speed (Reduce flashing or Camera motion Off: none)
			if
				MoveController.boosting
				and not CameraController.reduceMotion
				and CameraController.motion.shake > 0
				and cam.CameraType ~= Enum.CameraType.Scriptable
			then
				local k = CC.rumble.amount
					* CameraController.motion.shake
					* math.clamp(MoveController.velocity.Magnitude / cruise, 0, 2)
				cam.CFrame *= CFrame.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0)
			end
			-- the swing's pull-back: eased, and never through a wall behind the camera
			-- (2026-11-23, cinematic movement) flying faster than cruise pulls the camera back too (CC.flyPull studs);
			-- (polish pass 26) and any fast move off a flight (CinemaPlan.speedView's pull)
			-- (2026-12-25) a chain of swings pulls it back up to feel.travel studs, and the bottom of an arc close over the
			-- street (or a roof) brings it back in low behind the hero: the skim
			local swingWant = (SWING.pull + (SWING.travel - SWING.pull) * TravelSpeed.k) * swingK
			local ease = 3
			if mode == "swing" and rp and swingWant > 0 and math.abs(sp.phase) < 0.35 then
				pullFilter(player.Character :: Instance)
				local under = Workspace:Raycast(rp, Vector3.new(0, -SWING.skimAt, 0), pullParams)
				if under then
					swingWant = math.max(0, swingWant - SWING.skim * (1 - under.Distance / SWING.skimAt))
					ease = 6
				end
			end
			swingPull += (math.max(swingWant, viewPull) - swingPull) * math.min(1, dt * ease)
			if swingPull > 0.05 and cam.CameraType ~= Enum.CameraType.Scriptable then
				local back = -cam.CFrame.LookVector * swingPull
				pullFilter(player.Character :: Instance)
				local hit = Workspace:Raycast(cam.CFrame.Position, back * 1.2, pullParams)
				local k = if hit then math.max(0, (hit.Distance / 1.2 - 0.5) / swingPull) else 1
				cam.CFrame += back * math.min(1, k)
			end
			-- the super cut-in's close shot (never through a wall: pulled in to what is in the way)
			if cutLeft > 0 then
				cutLeft -= dt
				local char = Players.LocalPlayer.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and cam.CameraType ~= Enum.CameraType.Scriptable then
					-- (polish pass 17) on the body's scale: a giant's close shot was taken from inside it
					local dist, side, height = CinemaPlan.cutInShot(Config, bodyScale(char))
					local rc = root.CFrame
					local head = rc.Position + Vector3.new(0, height, 0)
					local want = (rc * CFrame.new(side, height - 0.3, -dist)).Position
					pullFilter(char :: Instance)
					local hit = Workspace:Raycast(head, want - head, pullParams)
					local eye = if hit
						then head + (want - head).Unit * math.max(1.5, hit.Distance - 0.5)
						else want
					cam.CFrame = CFrame.lookAt(eye, head)
				else
					cutLeft = 0
				end
			end
			-- a boss shot (EL 884): blended over the follow camera, pulled in short of any wall
			local bs = bossShot
			if bs then
				bs.t += dt
				local B = Config.Cinema.boss
				local k, eye, aim
				local char = Players.LocalPlayer.Character
				local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				if bs.kind == "intro" then
					k = BossCinema.introK(Config, bs.t)
					if root then
						local hp = root.Position
						local e, l = BossCinema.introEye(
							Config,
							hp.X,
							hp.Y,
							hp.Z,
							bs.at.X,
							bs.at.Y,
							bs.at.Z,
							bs.height
						)
						eye, aim = Vector3.new(e[1], e[2], e[3]), Vector3.new(l[1], l[2], l[3])
					end
					if bs.t >= B.intro.seconds then
						bossShot = nil
					end
				else
					local F = B.finish
					local s0 = math.clamp(bs.t / 0.4, 0, 1)
					local s1 = math.clamp((F.seconds - bs.t) / 0.5, 0, 1)
					k = math.min(s0 * s0 * (3 - 2 * s0), s1 * s1 * (3 - 2 * s1))
					local a, r, up = BossCinema.orbitAt(Config, bs.t)
					local yaw = bs.yaw0 + a
					aim = bs.at + Vector3.new(0, bs.height * 0.5, 0)
					eye = bs.at + Vector3.new(math.cos(yaw) * r, bs.height * 0.5 + up, math.sin(yaw) * r)
					if bs.t >= F.seconds then
						bossShot = nil
					end
				end
				if eye and aim and cam.CameraType ~= Enum.CameraType.Scriptable and k > 0 then
					-- (Client.CamClear: only big still world blocks it; the boss's own drawn model never does)
					local fx = Workspace:FindFirstChild("WorldFx")
					eye = CamClear.spot(aim, eye, if fx then { fx } else nil)
					cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(eye, aim), k)
				end
			end
			local fs = fightShot
			if fs then
				fs.t += dt
				if fs.t >= fs.time then
					fightShot = nil
				elseif cam.CameraType ~= Enum.CameraType.Scriptable then
					local eye, look = fs.at(fs.t, cam.CFrame)
					if look then
						local a = math.clamp(fs.t / fs.blend, 0, 1)
						local z = math.clamp((fs.time - fs.t) / (fs.blend * 1.6), 0, 1)
						local k = math.min(a * a * (3 - 2 * a), z * z * (3 - 2 * z))
						local from = if eye then CamClear.spot(look, eye) else cam.CFrame.Position
						if (look - from).Magnitude > 1 then
							cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(from, look), k)
						end
					end
				end
			end
			if shakeLeft > 0 then
				shakeLeft -= dt
				local k = shakeAmount * math.max(0, shakeLeft / shakeTime)
				local rx, ry = (math.random() - 0.5) * k, (math.random() - 0.5) * k
				cam.CFrame *= CFrame.new(rx, ry, 0) * CFrame.Angles(ry * 0.02, rx * 0.02, 0)
			end
			if kickLeft > 0 then
				-- a sharp jolt, then an ease back (the hit's kick)
				kickLeft -= dt
				local u = 1 - math.max(0, kickLeft) / kickTime
				local k = if u < 0.25 then u / 0.25 else (1 - (u - 0.25) / 0.75) ^ 2
				cam.CFrame += kickVec * k
			end
		end)
	)
end

return CameraController
