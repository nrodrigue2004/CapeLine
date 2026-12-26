-- TitanClient: climbing the giants, tearing them apart and the finish on this device (nate 2026-12-25; Config.Titan,
-- Shared.TitanParts, TitanService on the server, Fx.TitanFx the looks).
-- * Getting on: near its body CLIMB shows (B on a keyboard and on a pad, a tap); in the air every pick but Flight takes hold by itself
--   when it comes close (a leap, a glide, a swing, a bound), a flying hero presses CLIMB.
-- * On it: the body follows its posed body (MoveController.follow): the stick climbs along the hold lines as they look on
--   this screen, Boost scurries, Leap kicks off, Fly lets go into flight, Down is HOLD ON.
-- * By a part: hits on it loosen it; once loose, hold the grab button (or tap it) and it tears off.
-- * It shakes itself: HOLD ON! whoever is not holding when the beat lands is flung off (the server says so).
-- * Its torn-off cannon: pick it up, fire it with the attack button, put it down with the grab button.
-- * Its open core: fly or leap in (or DIVE IN); inside, the attack button smashes the rods; it blows, you fly out of its back.
-- * Its hand threw this hero: the body flies the arc and is yours again from `free` of the way on.
-- One prompt (a billboard, thumb-sized on touch) says what the grab button does now.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local TitanParts = require(Shared:WaitForChild("TitanParts"))
local TouchLayout = require(Shared:WaitForChild("TouchLayout"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))

local InputController = require(script.Parent.InputController)
local MoveController = require(script.Parent.MoveController)
local CameraController = require(script.Parent.CameraController)
local AudioController = require(script.Parent.AudioController)
local CombatClient = require(script.Parent.CombatClient)
local HeroAnimator = require(script.Parent.HeroAnimator)
local ThrowClient = require(script.Parent.ThrowClient)
local WorldClient = require(script.Parent.WorldClient)
local State = require(script.Parent.Parent.State)
local WorldFx = require(script.Parent.Parent.Fx.WorldFx)
local BossAnim = require(script.Parent.Parent.Fx.BossAnim)
local TitanFx = require(script.Parent.Parent.Fx.TitanFx)
local CombatFx = require(script.Parent.Parent.Fx.CombatFx)
local FxLib = require(script.Parent.Parent.Fx.FxLib)
local Kit = require(script.Parent.Parent.Ui.Kit)

local TitanClient = {}

local TT = Config.Titan
local C = TT.climb
local player = Players.LocalPlayer
local UP = Vector3.yAxis
local GOLD = Color3.fromRGB(255, 210, 80)

-- hanging on it now
type On = {
	web: TitanParts.Web,
	c: TitanParts.Climb,
	pos: Vector3?,
	grip: boolean,
	pull: number, -- how far the part in hand is torn (0 to 1)
	pullOf: string?,
	since: number,
}
local on: On? = nil
local offAt = -math.huge
local shakeUntil = 0
-- inside its core
type Inside = { room: any, at: CFrame, rod: number, blowAt: number, from: number, t: number, pos: Vector3? }
local inside: Inside? = nil
local insideBy: number? = nil -- who is in there (Boss.Attack dive)
local fireAt = 0
local promptDo: string? = nil -- what the grab button does now: "climb", "rip", "gun", "drop", "dive"
local promptHeld = false -- the prompt itself held down (a thumb on it)
local askedDive = 0

local function root(): BasePart?
	local ch = player.Character
	return ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function free(): boolean
	return player:GetAttribute("Downed") ~= true and not MoveController.held()
end

local function key(action: string): string
	if InputController.device == "touch" then
		return ""
	end
	local k = if InputController.device == "gamepad"
		then InputController.padHints[action]
		else InputController.hints[action]
	return if k then " [" .. k .. "]" else ""
end

---------------------------------------------------------------------------
-- Its body: holds in the frame of its feet, as it is posed on this screen
---------------------------------------------------------------------------

local function placeOf(a: BossAnim.Anim): TitanParts.Place
	return function(h: TitanParts.Hold)
		local p = (a.xf[h.seg] or a.xf.Root or CFrame.identity)
			* (Vector3.new(h.at[1], h.at[2], h.at[3]) * a.grow)
		return p.X, p.Y, p.Z
	end
end

-- which way each hold faces off the body (in its segment's frame): away from the segment's middle, level
local centres: { [string]: { [string]: Vector3 } } = {}
local function outward(id: string, a: BossAnim.Anim, h: TitanParts.Hold): Vector3
	local by = centres[id]
	if not by then
		by = {}
		local sums: { [string]: { v: Vector3, n: number } } = {}
		for _, row in Config.BossArt[id].pieces do
			local seg = row.seg or "Body"
			local s = sums[seg] or { v = Vector3.zero, n = 0 }
			sums[seg] = { v = s.v + Vector3.new(row.offset[1], 0, row.offset[3]), n = s.n + 1 }
		end
		for seg, s in sums do
			by[seg] = s.v / s.n
		end
		centres[id] = by
	end
	local d = Vector3.new(h.at[1], 0, h.at[3]) - (by[h.seg] or Vector3.zero)
	d = if d.Magnitude > 1 then d.Unit else Vector3.new(0, 0, -1)
	local w = (a.lastRoot * (a.xf[h.seg] or CFrame.identity)):VectorToWorldSpace(d)
	w = Vector3.new(w.X, 0, w.Z)
	return if w.Magnitude > 0.05 then w.Unit else -a.lastRoot.LookVector
end

-- The nearest hold line to a spot: the climber there, how far, and where on its body (world)
local function nearestHold(t: any, pos: Vector3): (TitanParts.Climb?, number, Vector3?)
	local web = TitanParts.web(Config, t.id)
	if not web then
		return nil, math.huge, nil
	end
	local a = t.anim
	local l = a.lastRoot:PointToObjectSpace(pos)
	if l.Magnitude > 130 * a.grow then
		return nil, math.huge, nil
	end
	local place = placeOf(a)
	local c, d = TitanParts.nearest(web, l.X, l.Y, l.Z, place, t.crawling)
	if not c then
		return nil, math.huge, nil
	end
	local x, y, z = TitanParts.at(web, c, place)
	return c, d, a.lastRoot * Vector3.new(x, y, z)
end

---------------------------------------------------------------------------
-- Hanging on
---------------------------------------------------------------------------

local function endClimb()
	if not on then
		return
	end
	on = nil
	offAt = os.clock()
	MoveController.rideHint.leap, MoveController.rideHint.down = nil, nil
	Net.send("TitanClimb", 0)
end

local function followClimb(dt: number): (CFrame?, Vector3?)
	local o = on
	local t = WorldFx.titan()
	local r = root()
	if not o or not t or not r or not t.fighting or t.id ~= o.web.id then
		return nil, if r then r.AssemblyLinearVelocity * 0.3 + UP * 10 else nil
	end
	local a = t.anim
	-- a hold that is gone (it went down on one arm, its cannon came off with a hero on it): the nearest one left
	if not TitanParts.there(o.web, o.c.a, t.crawling) or not TitanParts.there(o.web, o.c.b, t.crawling) then
		local c, d = nearestHold(t, r.Position)
		if not c or d > C.catch * 2.5 then
			return nil, a.lastRoot.LookVector * 40 + UP * 30
		end
		o.c = c
	end
	local place = placeOf(a)
	local grip = InputController.isDown("Down")
	if grip ~= o.grip then
		o.grip = grip
		Net.send("TitanGrip", if grip then 1 else 0)
	end
	local cam = Workspace.CurrentCamera
	local v = InputController.moveVector()
	if cam and not grip and o.pull <= 0 and v.Magnitude > 0.15 then
		local toCam = cam.CFrame:Inverse() * a.lastRoot
		local speed = C.speed * (if InputController.isDown("Boost") then C.boost else 1)
		TitanParts.step(
			o.web,
			o.c,
			v.X,
			-v.Z,
			speed * dt * math.min(1, v.Magnitude),
			place,
			function(dx, dy, dz)
				local d = toCam:VectorToWorldSpace(Vector3.new(dx, dy, dz))
				return d.X, d.Y
			end,
			C.turn,
			t.crawling
		)
	end
	local x, y, z = TitanParts.at(o.web, o.c, place)
	local n = outward(t.id, a, o.web.holds[o.c.a]):Lerp(outward(t.id, a, o.web.holds[o.c.b]), o.c.t)
	n = if n.Magnitude > 0.05 then n.Unit else a.lastRoot.LookVector
	local at = a.lastRoot * Vector3.new(x, y, z) + n * C.gap
	local was = o.pos or r.Position
	-- eased onto it (the reach for the hold) and over its 45 to 60 Hz poses, tighter the longer they hang there
	local k = math.min(1, dt * (if os.clock() - o.since < 0.25 then 14 else 30))
	local pos = was:Lerp(at, k)
	if os.clock() < shakeUntil then
		pos += Vector3.new(math.noise(os.clock() * 22, 1), math.noise(os.clock() * 25, 2), 0) * (if grip
			then 0.5
			else 1.1)
	end
	o.pos = pos
	return CFrame.lookAt(pos, pos - n), (pos - was) / math.max(dt, 1 / 240)
end

local function startClimb(t: any, c: TitanParts.Climb)
	local web = TitanParts.web(Config, t.id)
	if on or not web or MoveController.following() or not free() then
		return
	end
	if
		player:GetAttribute("TitanGun")
		or player:GetAttribute("CarriedBy")
		or player:GetAttribute("Carrying")
	then
		return
	end
	on = { web = web, c = c, pos = nil, grip = false, pull = 0, since = os.clock() }
	if not MoveController.follow(followClimb, "climb") then
		on = nil
		return
	end
	MoveController.rideHint.leap, MoveController.rideHint.down = "KICK OFF", "HOLD ON"
	Net.send("TitanClimb", 1)
	local r = root()
	if r then
		AudioController.play("clank", r.Position, { volume = 0.8 })
		FxLib.emit("spark", GOLD, r.Position, 5, UP)
	end
end

-- Off it with a kick (Leap): away from its body and up, the stick bends it
local function kickOff()
	local t = WorldFx.titan()
	local r = root()
	if not on or not r then
		return
	end
	local n = if t then -r.CFrame.LookVector else Vector3.zero
	local wish = MoveController.wishDirs()
	local side = Vector3.new(wish.X, 0, wish.Z) * 24
	MoveController.unfollow(n * C.jump.out + side + UP * C.jump.up)
	AudioController.play("leap", r.Position)
end

-- The part beside them (its objective's index, its row, its health 0 to 100), or nil
local function partHere(): (number?, any, number)
	local o = on
	local s = WorldClient.boss
	if not o or not s.id then
		return nil, nil, 0
	end
	local list = Config.Boss.bosses[s.id].objectives.list
	local function hp(id: string): number
		for i, row in list do
			if row.id == id then
				return (s.objectives or {})[i] or 0
			end
		end
		return 0
	end
	local id = TitanParts.partAt(o.web, o.c, function(p: string)
		return hp(p) > 0
	end)
	for i, row in list do
		if id and row.id == id then
			return i, row, hp(id)
		end
	end
	return nil, nil, 0
end

---------------------------------------------------------------------------
-- The grab button: one prompt for whatever it does now
---------------------------------------------------------------------------

local gui: BillboardGui
local button: TextButton
local bar: Frame
local anchor: Part

local function corePoint(t: any): Vector3
	return BossAnim.point(t.anim, "Body", Vector3.new(0, 72, -20))
end

local function dive()
	local now = os.clock()
	if inside or now - askedDive < 0.6 then
		return
	end
	askedDive = now
	Net.send("TitanDive")
end

local function gunNear(r: BasePart): Vector3?
	local at = TitanFx.gunAt(WorldClient.boss)
	return if at and (at - r.Position).Magnitude <= TT.cannon.pickup + 4 then at else nil
end

local function press()
	local r = root()
	local t = WorldFx.titan()
	if not r or not free() then
		return
	end
	if promptDo == "climb" and t then
		local c, d = nearestHold(t, r.Position)
		if c and d <= C.catch * 1.3 then
			startClimb(t, c)
		end
	elseif promptDo == "gun" then
		Net.send("TitanGun", 1)
	elseif promptDo == "drop" then
		Net.send("TitanGun", 0)
	elseif promptDo == "dive" then
		dive()
	elseif promptDo == "rip" and on then
		on.pull += TT.rip.tap / TT.rip.time -- a tap counts too (a thumb that cannot hold)
	end
end

local function show(what: string?, at: Vector3?, text: string, fill: number?, tappable: boolean?)
	promptDo = what
	if not at then
		gui.Enabled = false
		promptHeld = false
		return
	end
	anchor.CFrame = CFrame.new(at)
	if button.Text ~= text then
		button.Text = text
	end
	button.BackgroundColor3 = if tappable == false then Kit.color.paper else Kit.color.volt
	bar.Visible = fill ~= nil
	bar.Size = UDim2.new(math.clamp(fill or 0, 0, 1), 0, 0, 6)
	local pw, ph = TouchLayout.prompt(Config, InputController.device == "touch")
	pw = math.max(pw, 170)
	if gui.Size.X.Offset ~= pw or gui.Size.Y.Offset ~= ph then
		gui.Size = UDim2.fromOffset(pw, ph)
	end
	gui.Enabled = true
end

local function buildUi()
	anchor = Instance.new("Part")
	anchor.Name = "TitanAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Parent = Workspace
	gui = Instance.new("BillboardGui")
	gui.Name = "TitanPrompt"
	gui.Size = UDim2.fromOffset(190, 48)
	gui.AlwaysOnTop = true
	gui.Active = true
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.Adornee = anchor
	gui.Parent = player:WaitForChild("PlayerGui")
	button = Kit.button({
		Text = "CLIMB",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Kit.color.volt,
		maxText = 24,
	}, press)
	button.Parent = gui
	bar = Instance.new("Frame")
	bar.Name = "Pull"
	bar.AnchorPoint = Vector2.new(0, 1)
	bar.Position = UDim2.fromScale(0, 1)
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = Color3.fromRGB(255, 90, 60)
	bar.Visible = false
	bar.Parent = button
	button.InputBegan:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			promptHeld = true
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if
			input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			promptHeld = false
		end
	end)
end

---------------------------------------------------------------------------
-- Every frame
---------------------------------------------------------------------------

local AUTO = { air = true, glide = true, swing = true, bound = true }

-- hauling at the part in reach; returns the prompt over it
local function partStep(dt: number)
	local o = on :: On
	local idx, row, hp = partHere()
	local r = root()
	if not idx or not r then
		o.pull, o.pullOf = 0, nil
		show(nil, nil, "")
		return
	end
	if o.pullOf ~= row.id then
		o.pull, o.pullOf = 0, row.id
	end
	local over = r.Position + UP * 4.6
	if hp > TT.rip.loose * 100 then
		o.pull = 0
		show(
			nil,
			over,
			string.format("HIT IT LOOSE! %d%%", math.max(1, math.ceil(hp - TT.rip.loose * 100))),
			nil,
			false
		)
		return
	end
	local hauling = promptHeld or InputController.isDown("Catch")
	if hauling then
		if o.pull <= 0.001 then
			HeroAnimator.play(player, "brace", TT.rip.time)
		end
		o.pull += dt / TT.rip.time
		if math.random() < dt * 9 then
			FxLib.emit("spark", GOLD, r.Position + r.CFrame.LookVector * 2, 4, -r.CFrame.LookVector)
			CameraController.shake(0.1, 0.3 + o.pull * 0.5)
		end
	else
		o.pull = math.max(0, o.pull - dt * 0.35)
	end
	if o.pull >= 1 then
		o.pull = 0
		Net.send("TitanRip", idx)
		CameraController.shake(0.3, 1.2)
		show(nil, nil, "")
		return
	end
	show(
		"rip",
		over,
		if InputController.device == "touch"
			then "HOLD: TEAR IT OFF!"
			else "HOLD" .. key("Catch") .. " TEAR IT OFF!",
		o.pull
	)
end

local function insideStep(dt: number)
	local i = inside :: Inside
	local f = math.clamp((os.clock() - i.from) / i.t, 0, 1)
	TitanFx.roomStep(i.room, dt, f)
	local rod = i.room.rods[i.rod]
	if rod then
		local at = (i.at * CFrame.Angles(0, rod.a, 0) * CFrame.new(0, 6, -10)).Position
		show(nil, at + UP * 4, "SMASH IT!" .. key("Basic"), 1 - f, false)
	else
		show(nil, nil, "")
	end
end

local function step(dt: number)
	local r = root()
	if not r then
		show(nil, nil, "")
		return
	end
	if inside then
		insideStep(dt)
		return
	end
	if player:GetAttribute("TitanGun") then
		local left = player:GetAttribute("TitanGun")
		show(
			"drop",
			r.Position + UP * 8,
			if InputController.device == "touch"
				then string.format("ATTACK: FIRE (%s)  TAP: DROP", tostring(left))
				else string.format("FIRE%s x%s   DROP%s", key("Basic"), tostring(left), key("Catch"))
		)
		return
	end
	if on then
		partStep(dt)
		return
	end
	local t = WorldFx.titan()
	if not t or not free() or MoveController.following() or player:GetAttribute("InTitan") then
		show(nil, nil, "")
		return
	end
	if t.core then
		local at = corePoint(t)
		local d = (at - r.Position).Magnitude
		if insideBy == nil and d <= TT.finish.reach * 1.4 then
			if d <= 17 then
				dive() -- flew or leapt straight in
			end
			show("dive", at + UP * 6, "DIVE IN!" .. key("Catch"))
		else
			show(nil, nil, "")
		end
		return
	end
	local gun = gunNear(r)
	if gun then
		show("gun", gun + UP * 6, "PICK UP THE CANNON" .. key("Catch"))
		return
	end
	if not t.fighting then
		show(nil, nil, "")
		return
	end
	local c, d, at = nearestHold(t, r.Position)
	if not c or not at or d > C.catch then
		show(nil, nil, "")
		return
	end
	local vel = MoveController.velocity
	if
		d <= C.auto
		and AUTO[MoveController.mode]
		and os.clock() - offAt >= C.cooldown
		and (vel:Dot(at - r.Position) > 0 or vel.Y < -6)
	then
		startClimb(t, c)
		show(nil, nil, "")
		return
	end
	-- (a pad's X is Skill 1 too: it climbs with B, the button that holds on, so Skill 1 still hits beside its legs)
	local pad = InputController.device == "gamepad"
	if pad and MoveController.mode == "ground" and ThrowClient.near() then
		show(nil, nil, "") -- B picks up the thing at their feet, as its own prompt says
		return
	end
	show("climb", at + UP * 5, "CLIMB" .. key(if pad then "Down" else "Catch"))
end

---------------------------------------------------------------------------
-- The arcs: its hand's throw, the fling off it, the blast out of its back
---------------------------------------------------------------------------

-- Fly from here by (x, z) over `up` in `time` s; the body is theirs again from `share` of the way on, with its speed
local function flyArc(x: number, z: number, up: number, time: number, share: number, spin: number)
	local r = root()
	if not r then
		return
	end
	if MoveController.following() then
		MoveController.unfollow()
	end
	local from, t0 = r.Position, os.clock()
	local flat = Vector3.new(x, 0, z)
	local face = if flat.Magnitude > 0.1 then flat.Unit else r.CFrame.LookVector
	MoveController.follow(function(): (CFrame?, Vector3?)
		local u = (os.clock() - t0) / time
		local v = flat / time + UP * (4 * up * (1 - 2 * u) / time)
		if u >= share then
			return nil, v
		end
		local pos = from + flat * u + UP * (4 * up * u * (1 - u))
		local turn = CFrame.Angles(-(1 - u / share) * spin * math.pi * 2, 0, 0)
		return CFrame.lookAt(pos, pos + face) * turn, v
	end, "air")
end

local function onToss(d: any)
	if type(d) ~= "table" then
		return
	end
	local r = root()
	if r then
		CombatFx.say(r.Position + UP * 4, "THROWN!", Color3.fromRGB(255, 120, 70), true)
		AudioController.play("whoosh", r.Position, { volume = 1, pitch = 0.6 })
		CameraController.shake(0.4, 1)
	end
	flyArc(d.x or 0, d.z or 0, d.up or 90, d.time or 2.5, d.free or 0.6, 2)
end

local function onOff(d: any)
	if type(d) ~= "table" then
		return
	end
	local r = root()
	if not r or not on then
		return
	end
	local time = d.time or 0.8
	MoveController.unfollow(Vector3.new((d.x or 0) / time, (d.y or 40) / time * 1.6, (d.z or 0) / time))
	if d.why == "shake" then
		CombatFx.say(r.Position + UP * 4, "SHAKEN OFF!", Color3.fromRGB(255, 120, 70), true)
		CameraController.shake(0.4, 1)
	end
end

---------------------------------------------------------------------------
-- Inside its core
---------------------------------------------------------------------------

local function closeInside()
	local i = inside
	inside = nil
	if i then
		TitanFx.closeRoom(i.room)
		WorldFx.hideBoss(false)
	end
end

local function insideFollow(dt: number): (CFrame?, Vector3?)
	local i = inside
	if not i then
		return nil, nil
	end
	local rod = i.room.rods[i.rod] or i.room.rods[#i.room.rods]
	local want = (i.at * CFrame.Angles(0, rod.a, 0) * CFrame.new(0, 0.2, -5.4)).Position
	local was = i.pos or want
	local pos = was:Lerp(want, math.min(1, dt * 14))
	i.pos = pos
	local look = (i.at * CFrame.Angles(0, rod.a, 0) * CFrame.new(0, 0.2, -10)).Position
	return CFrame.lookAt(pos, Vector3.new(look.X, pos.Y, look.Z)), Vector3.zero
end

local function onInside(d: any)
	if type(d) ~= "table" then
		return
	end
	if d.on then
		if MoveController.following() then
			MoveController.unfollow()
		end
		closeInside()
		local at = Vector3.new(d.x or 0, d.y or 0, d.z or 0)
		local rods = d.rods or TT.finish.rods
		local room = TitanFx.room(at, rods, math.ceil((d.left or rods * TT.finish.perRod) / rods))
		inside = { room = room, at = room.at, rod = 1, blowAt = 0, from = os.clock(), t = d.t or 7 }
		WorldFx.hideBoss(true)
		MoveController.follow(insideFollow, "surf")
		CombatFx.banner("SMASH THE RODS!", GOLD, State.hero.fxStyle)
		AudioController.play("sub", at, { volume = 1 })
	else
		local was = inside ~= nil
		closeInside()
		if MoveController.following() then
			MoveController.unfollow()
		end
		if was then
			CameraController.shake(0.8, 1.6)
			AudioController.play("sonicBoom", nil, { volume = 1 })
			flyArc(d.x or 0, d.z or 0, d.y or 60, d.time or 1.4, 0.8, 1)
		end
	end
end

local BLOWS = { "punch", "punchL", "uppercut" }
local function blow()
	local i = inside
	local now = os.clock()
	if not i or now - i.blowAt < TT.finish.hitGap then
		return
	end
	local rod = i.room.rods[i.rod]
	if not rod then
		return
	end
	i.blowAt = now
	HeroAnimator.play(player, BLOWS[math.random(1, #BLOWS)], 0.3)
	Net.send("TitanBlow")
	TitanFx.rodHit(i.room, i.rod, State.hero.fxStyle)
	if rod.left <= 0 then
		i.rod += 1
	end
end

---------------------------------------------------------------------------

-- the cannon on this hero's shoulder: it hums up, then fires where they aim
local function fire()
	local now = os.clock()
	local r = root()
	if not r or now < fireAt then
		return
	end
	fireAt = now + TT.cannon.gap
	AudioController.play("chargeFull", r.Position, { volume = 0.8, pitch = 0.6 })
	FxLib.emit("implode", Color3.fromRGB(255, 128, 40), r.Position + r.CFrame.LookVector * 9 + UP * 2.4, 1)
	task.delay(TT.cannon.wind, function()
		local rt = root()
		if rt and player:GetAttribute("TitanGun") and free() then
			Net.send("TitanFire", CombatClient.aimAt(TT.cannon.range, rt.Position))
		end
	end)
end

-- the input a climber's moves take first (after RideClient's own)
local function onInput(action: string, down: boolean): boolean
	if inside then
		return action == "Leap" or action == "Down" or action == "Boost" or action == "Fly"
	end
	if on then
		if action == "Leap" then
			if down then
				kickOff()
			end
			return true
		elseif action == "Down" then
			return true -- held: HOLD ON (read each frame)
		elseif action == "Fly" and down and MoveController.canFly() then
			MoveController.unfollow(UP * 12) -- and MoveController takes off from the air
			return false
		end
		return action == "Boost"
	end
	return false
end

function TitanClient.climbing(): boolean
	return on ~= nil
end

function TitanClient.init()
	buildUi()
	local ride = MoveController.rideInput
	MoveController.rideInput = function(action: string, down: boolean): boolean
		if (on or inside) and MoveController.following() then
			return onInput(action, down)
		end
		return ride ~= nil and ride(action, down)
	end
	local taken = ThrowClient.catchTaken
	ThrowClient.catchTaken = function(): boolean
		return (taken ~= nil and taken()) or (gui.Enabled and promptDo ~= nil) or inside ~= nil
	end
	local blocked = CombatClient.blocked
	CombatClient.blocked = function(): boolean
		return inside ~= nil
			or player:GetAttribute("TitanGun") ~= nil
			-- (a pad's X is Skill 1 too: while it tears, picks the cannon up or dives in, it casts nothing)
			or (
				InputController.device == "gamepad"
				and gui.Enabled
				and (promptDo == "rip" or promptDo == "gun" or promptDo == "dive")
			)
			or (blocked ~= nil and blocked())
	end
	InputController.Pressed:Connect(function(action: string)
		local pad = InputController.device == "gamepad"
		if action == "Down" and pad and gui.Enabled and promptDo == "climb" then
			if not ThrowClient.holding() then
				press()
			end
		elseif
			action == "Catch"
			and gui.Enabled
			and promptDo
			and not (pad and promptDo == "climb")
			and not ThrowClient.holding()
		then
			press()
		elseif action == "Basic" then
			if inside then
				blow()
			elseif player:GetAttribute("TitanGun") and free() then
				fire()
			end
		end
	end)
	MoveController.Unfollowed:Connect(endClimb)
	player:GetAttributeChangedSignal("TitanGun"):Connect(function()
		local has = player:GetAttribute("TitanGun") ~= nil
		MoveController.setScale("titanGun", if has then TT.cannon.speed else nil)
		local r = root()
		if has and r and on == nil then
			AudioController.play("clank", r.Position, { volume = 0.9, pitch = 0.6 })
		end
	end)
	player.CharacterAdded:Connect(function()
		endClimb()
		closeInside()
		MoveController.setScale("titanGun", nil)
	end)
	WorldClient.BossAttack:Connect(function(ev: any)
		if ev.k == "warn" and ev.shape == "shake" and on then
			shakeUntil = os.clock() + (ev.t or 1.5) + (ev.dur or 1.7)
			CombatFx.banner("HOLD ON!" .. key("Down"), Color3.fromRGB(255, 90, 60), State.hero.fxStyle)
			AudioController.play("braceWarn", nil, { volume = 1 })
		elseif ev.k == "warn" and ev.a == "SteamVent" and on then
			local r = root()
			if r then
				CombatFx.say(r.Position + UP * 4, "STEAM! CLIMB AWAY!", Color3.fromRGB(255, 240, 200), true)
			end
		elseif ev.k == "dive" then
			insideBy = tonumber(ev.id)
		elseif ev.k == "land" or ev.k == "dead" or ev.k == "retreat" or ev.k == "core" then
			insideBy = nil
		end
	end)
	WorldClient.Changed:Connect(function(what)
		if what == "boss" and WorldClient.boss.inside == nil then
			insideBy = nil -- (whoever was in there left or went down: the way in is open again)
		end
	end)
	Net.listen("TitanToss", onToss)
	Net.listen("TitanOff", onOff)
	Net.listen("TitanInside", onInside)
	Net.listen("TitanShot", function(d: any)
		if type(d) == "table" and typeof(d.from) == "Vector3" and typeof(d.to) == "Vector3" then
			TitanFx.shot(d.from, d.to, d.hit == true, State.hero.fxStyle)
		end
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("TitanClient", step))
end

return TitanClient
