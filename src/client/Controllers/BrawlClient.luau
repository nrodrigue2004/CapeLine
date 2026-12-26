-- BrawlClient: the interactive fighting pass on your side (nate's overhaul doc 3D, 2026-12-25; Config.Brawl; the server's
-- BrawlService owns every bit of it). A phone has four buttons, so nothing here adds one: one prompt at a time floats over
-- what you can do now (tap it; B on a keyboard, X on a pad), the most worthwhile first:
--   a finisher on a nearly beaten strong robot (its word says which: a wall, a car, a ledge, a lamp post, in the air),
--   SPIKE and FOLLOW on a robot you launched (Down spikes too), a car to slam the robot in your hands into, THROW a
--   squadmate beside you, CALL BACK your weapon.
-- * Weapon throw: BLOCK held + ATTACK, on every device (or key 2 again with the weapon out). The same calls it back.
-- * Power clash: ATTACK, mashed or simply held (holding is worth nearly as much, and presses past the cap count for nothing).
-- * The body: held where a finisher, a clash or an air combo puts it, thrown by a friend, then let go whatever happens.
-- * The camera: a short look after someone you sent a long way, dropped the moment you act or look round.
-- Tearing an arm off (hold Grab on a staggered robot), swinging it, and lamp posts are ThrowClient's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FinisherRules = require(Shared:WaitForChild("FinisherRules"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local Net = require(Shared:WaitForChild("Net"))
local Status = require(Shared:WaitForChild("Status"))
local TouchLayout = require(Shared:WaitForChild("TouchLayout"))

local State = require(script.Parent.Parent.State)
local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local CombatClient = require(script.Parent.CombatClient)
local EnemyRenderer = require(script.Parent.EnemyRenderer)
local InputController = require(script.Parent.InputController)
local MoveController = require(script.Parent.MoveController)
local SquadClient = require(script.Parent.SquadClient)
local StealthClient = require(script.Parent.StealthClient)
local StoryClient = require(script.Parent.StoryClient)
local ThrowClient = require(script.Parent.ThrowClient)
local Kit = require(script.Parent.Parent.Ui.Kit)

local BrawlClient = {}

local B = Config.Brawl
local A = Config.Audio
local BITS = Status.BITS
local player = Players.LocalPlayer

type Prompt = { what: string, id: number, text: string, at: Vector3, up: number }
local prompt: Prompt? = nil
local quiet = 0 -- no prompt until then (one was just taken)
local gui: BillboardGui
local button: TextButton
local anchor: Part

local function root(): BasePart?
	local ch = player.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	return if hum and hum.Health > 0 then ch:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function act(what: string, id: number?, aim: Vector3?)
	Net.send("BrawlAct", what, id or 0, aim)
end

local function busy(): boolean
	return player:GetAttribute("Brawl") ~= nil
		or player:GetAttribute("Downed") == true
		or player:GetAttribute("Ragdolled") == true
		or player:GetAttribute("CarriedBy") ~= nil
		or InputController.frozen
end

---------------------------------------------------------------------------
-- The body: a finisher's, a clash's or an air combo's place
---------------------------------------------------------------------------

type Place = { at: (dt: number) -> Vector3?, face: (() -> Vector3?)?, untilT: number, mode: string }
local held: Place? = nil

local function letGo(v: Vector3?)
	if held then
		held = nil
		local f = MoveController.following()
		if f == "surf" or f == "air" then
			MoveController.unfollow(v or Vector3.zero)
		end
	end
end

local function hold(p: Place)
	letGo()
	MoveController.unfollow() -- (off a car roof, out of anything else that held it)
	held = p
	local ok = MoveController.follow(function(dt: number): (CFrame?, Vector3?)
		local r = root()
		if held ~= p or not r or os.clock() >= p.untilT then
			if held == p then
				held = nil
			end
			return nil, Vector3.zero
		end
		local at = p.at(dt)
		if not at then
			held = nil
			return nil, Vector3.zero
		end
		local look = p.face and p.face()
		local flat = if look
			then Vector3.new(look.X - at.X, 0, look.Z - at.Z)
			else r.CFrame.LookVector * Vector3.new(1, 0, 1)
		flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
		return CFrame.lookAt(at, at + flat), Vector3.zero
	end, p.mode)
	if not ok then
		held = nil
	end
end

-- a finisher: beside the robot the whole way, never over the ledge or into the wall with it
local function finisherPlace(d: any)
	local row = B.finish.kinds[d.f]
	local r = root()
	if not row or not r then
		return
	end
	local stage: FinisherRules.Stage =
		{ kind = d.f, x = d.x, y = d.y, z = d.z, tx = d.tx, ty = d.ty, tz = d.tz }
	local start = os.clock()
	local from = r.Position
	local a = Vector3.new(d.x, d.y, d.z)
	local way = Vector3.new(d.tx - d.x, 0, d.tz - d.z)
	if way.Magnitude < 1 then
		way = Vector3.new(a.X - from.X, 0, a.Z - from.Z)
	end
	way = if way.Magnitude > 0.05 then way.Unit else Vector3.new(0, 0, -1)
	local floor = from.Y
	hold({
		mode = if d.f == "air" then "air" else "surf",
		untilT = start + row.time,
		at = function()
			local t = os.clock() - start
			local u = t / row.time
			local x, y, z =
				FinisherRules.at(B.finish, stage, if d.f == "ledge" then math.min(u, row.hitAt * 0.55) else u)
			local want = Vector3.new(x, if d.f == "air" then y + 1.5 else floor, z) - way * 3.4
			return from:Lerp(want, math.clamp(t / 0.14, 0, 1))
		end,
		face = function()
			local x, y, z = FinisherRules.at(B.finish, stage, (os.clock() - start) / row.time)
			return Vector3.new(x, y, z)
		end,
	})
end

---------------------------------------------------------------------------
-- The power clash
---------------------------------------------------------------------------

local clash: { bar: number, left: number, at: number, foe: Vector3 }? = nil
local clashGui: ScreenGui
local clashFill: Frame
local clashText: TextLabel
local clashScale: UIScale
local holding = false
local pressedAt = 0

local function clashPlace(d: any)
	local mine = d.u == player.UserId
	if not mine and d.v ~= player.UserId then
		return
	end
	local mid = Vector3.new(d.x, d.y, d.z)
	local dir = Vector3.new(d.dx, 0, d.dz)
	local spot = mid + dir * (if mine then -d.gap / 2 else d.gap / 2)
	local r = root()
	local from = r and r.Position or spot
	spot = Vector3.new(spot.X, from.Y, spot.Z)
	local start = os.clock()
	clash = { bar = 0.5, left = d.t, at = start, foe = mid }
	holding = InputController.isDown("Basic")
	pressedAt = if holding then start else 0
	if holding then
		Net.send("ClashPush", 1)
	end
	hold({
		mode = "surf",
		untilT = start + d.t + 0.5,
		at = function()
			-- pushed back or gaining ground by the bar
			local c = clash
			local lean = if c then (c.bar - 0.5) * 3 else 0
			return from:Lerp(spot, math.clamp((os.clock() - start) / 0.12, 0, 1))
				+ dir * (if mine then lean else -lean)
		end,
		face = function()
			return mid
		end,
	})
end

local function clashOver(won: boolean?)
	if not clash then
		return
	end
	clash = nil
	holding, pressedAt = false, 0
	letGo()
	if won ~= nil then
		clashText.Text = if won then "YOU WIN!" else "BROKEN!"
		clashGui.Enabled = true
		task.delay(0.8, function()
			if not clash then
				clashGui.Enabled = false
			end
		end)
	end
end

local function clashStep(now: number)
	local c = clash
	if not c then
		return
	end
	if now - c.at > B.clash.time + 1.2 then
		clashOver(nil)
		clashGui.Enabled = false
		return
	end
	clashGui.Enabled = true
	-- held a moment: it counts by itself from here (a pad's trigger, a tired thumb)
	if pressedAt > 0 and not holding and now - pressedAt > 0.22 then
		holding = true
		Net.send("ClashPush", 1)
	end
	clashFill.Size = clashFill.Size:Lerp(UDim2.fromScale(c.bar, 1), 0.25)
	clashText.Text = if holding then "KEEP HOLDING!" else "MASH OR HOLD ATTACK!"
	clashScale.Scale = 1 + 0.05 * math.sin(now * 22)
end

local function buildClash()
	clashGui = Kit.screen("PowerClash", 12)
	clashGui.Enabled = false
	local box = Kit.frame({
		Name = "Clash",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromOffset(340, 70),
		BackgroundTransparency = 1,
		ink = false,
		round = false,
	})
	box.Parent = clashGui
	clashScale = Instance.new("UIScale")
	clashScale.Parent = box
	clashText = Kit.label({
		Name = "Say",
		Size = UDim2.new(1, 0, 0, 34),
		Text = "MASH OR HOLD ATTACK!",
		TextColor3 = Kit.color.gold,
		maxText = 32,
	})
	Kit.stroke(clashText, Kit.color.ink, 3)
	clashText.Parent = box
	local bar = Kit.frame({
		Name = "Bar",
		Position = UDim2.fromOffset(0, 40),
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundColor3 = Color3.fromRGB(214, 62, 54),
	})
	bar.ClipsDescendants = true
	bar.Parent = box
	clashFill = Kit.frame({
		Name = "You",
		Size = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = Kit.color.volt,
		ink = false,
		round = false,
	})
	clashFill.Parent = bar
end

---------------------------------------------------------------------------
-- The air combo
---------------------------------------------------------------------------

local airId: number? = nil
local airUntil = 0

local function airPlace(d: any)
	local r = root()
	if not r then
		return
	end
	airId = d.e
	airUntil = os.clock() + d.t + B.air.hang + 0.25
	local from, to = r.Position, Vector3.new(d.x, d.y, d.z)
	local start = os.clock()
	local p: Place = {
		mode = "air",
		untilT = math.huge,
		at = function(dt: number)
			local now = os.clock()
			if now >= airUntil then
				airId = nil
				return nil
			end
			local u = math.clamp((now - start) / d.t, 0, 1)
			if u < 1 then
				return from:Lerp(to, 1 - (1 - u) * (1 - u))
			end
			-- it stays at the robot's side as each hit pops it up
			local e = airId and EnemyRenderer.position(airId)
			local me = root()
			if e and me then
				local off = Vector3.new(me.Position.X - e.X, 0, me.Position.Z - e.Z)
				off = if off.Magnitude > 0.5 then off.Unit else Vector3.new(0, 0, 1)
				local want = e + off * B.air.stop
				if (want - me.Position).Magnitude < 30 then
					return me.Position:Lerp(want, math.min(1, dt * 9))
				end
			end
			return me and me.Position
		end,
		face = function()
			return airId and EnemyRenderer.position(airId) or nil
		end,
	}
	hold(p)
end

local function airEnd()
	if airId then
		airId = nil
		airUntil = 0
		letGo()
	end
end

---------------------------------------------------------------------------
-- The weapon throw
---------------------------------------------------------------------------

local weaponOut = false
local weaponCd = 0
local heldLast = "power" -- what was in hand last frame: key 2 on a weapon already out throws it

local function throwWeapon()
	local r = root()
	if not r or busy() or ThrowClient.holding() then
		return
	end
	if weaponOut then
		act("wcall")
		return
	end
	if os.clock() < weaponCd then
		State.Toast:Fire({ id = "note", text = "NOT READY TO THROW YET" })
		return
	end
	local aim = CombatClient.aimAt(95, r.Position + Vector3.new(0, 1, 0))
	act("wthrow", 0, aim)
end

---------------------------------------------------------------------------
-- What the prompt offers
---------------------------------------------------------------------------

local WAYS = 8
local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
local WORD = {
	air = "METEOR FINISH",
	lamp = "FINISH: LAMP POST",
	car = "FINISH: INTO THE CAR",
	wall = "FINISH: THROUGH THE WALL",
	ledge = "FINISH: OFF THE EDGE",
	open = "FINISH IT",
}

-- which finisher the server would pick here (it checks for itself; this is the prompt's word)
local function finisherWord(at: Vector3, air: boolean): string
	local F = B.finish
	local env: FinisherRules.Env = { air = air }
	local _, lamp = ThrowClient.nearestKind({ lampPost = true }, at, F.kinds.lamp.near + 1)
	local id2, car =
		ThrowClient.nearestKind({ car = true, truck = true, bus = true }, at, F.kinds.car.near + 3)
	if lamp <= F.kinds.lamp.near then
		env.lamp = lamp
	end
	if id2 then
		env.car = math.max(0, car - 3)
	end
	if Workspace:FindFirstChild("City") then
		for i = 1, WAYS do
			local a = i / WAYS * math.pi * 2
			local dir = Vector3.new(math.cos(a), 0, math.sin(a))
			local hit = Workspace:Raycast(at, dir * F.kinds.wall.near, ray)
			if hit then
				if math.abs(hit.Normal.Y) < 0.3 and hit.Instance.Size.Y > 6 then
					env.wall = math.min(env.wall or math.huge, hit.Distance)
				end
			elseif not env.ledge then
				local down = Workspace:Raycast(
					at + dir * F.kinds.ledge.near,
					Vector3.new(0, -(F.kinds.ledge.drop + 4), 0),
					ray
				)
				if not down then
					env.ledge = F.kinds.ledge.near * 0.6
				end
			end
		end
	end
	return WORD[FinisherRules.pick(F, env)] or WORD.open
end

local mateAt = 0
local function nearFight(p: Vector3): boolean
	for _, pos in EnemyRenderer.each() do
		if (pos - p).Magnitude < B.team.range then
			return true
		end
	end
	return false
end

local function pick(now: number): Prompt?
	local r = root()
	if not r or clash or busy() or now < quiet or StoryClient.openingStep() == "catch" then
		return nil
	end
	local p = r.Position
	ray.FilterDescendantsInstances =
		{ Workspace:FindFirstChild("City") or Workspace.Terrain, Workspace.Terrain }
	if player:GetAttribute("CarryUp") == true or type(player:GetAttribute("Carrying")) == "number" then
		return nil -- (RideClient's own prompt says what the hands can do)
	end
	if ThrowClient.holding() then
		if ThrowClient.carrying() == "robot" then
			local id, _, at =
				ThrowClient.nearestKind({ car = true, truck = true, bus = true }, p, B.grab.car.reach)
			if id and at then
				return { what = "car", id = 0, text = "SLAM IT INTO THE CAR", at = at, up = 5 }
			end
		end
		return nil
	end
	-- a robot: finish it, spike it, go up after it
	local F = B.finish
	local best: Prompt? = nil
	local bestScore = math.huge
	for id, at in EnemyRenderer.each() do
		local d = (at - p).Magnitude
		if d <= B.air.followReach then
			local cfg = EnemyRenderer.cfgOf(id)
			local f = EnemyRenderer.flags(id)
			local lifted = bit32.band(f, BITS.lifted) ~= 0
			local share = EnemyRenderer.healthOf(id) or 1
			if cfg and FinisherRules.can(F, cfg, share, d, lifted) then
				if d < bestScore then
					best, bestScore = { what = "finish", id = id, text = "", at = at, up = 4 }, d
				end
			elseif lifted and airId == id and d < 14 then
				if d + 100 < bestScore then
					best, bestScore = { what = "spike", id = id, text = "SPIKE IT", at = at, up = 3 }, d + 100
				end
			elseif lifted and airId == nil and d > B.air.stop then
				local hit = CombatClient.myHits[id]
				if hit and now - hit < B.air.followWindow and at.Y - p.Y > -6 and d + 200 < bestScore then
					-- (off the ground for real: what is under it is far enough down)
					local down = Workspace:Raycast(at, Vector3.new(0, -B.air.minUp, 0), ray)
					if not down then
						best, bestScore =
							{ what = "follow", id = id, text = "FOLLOW IT UP", at = at, up = 3 }, d + 200
					end
				end
			end
		end
	end
	if best then
		local b = best :: Prompt
		if b.what == "finish" then
			local lifted = bit32.band(EnemyRenderer.flags(b.id), BITS.lifted) ~= 0
			b.text = finisherWord(b.at, lifted)
		end
		return b
	end
	if ThrowClient.offering() then
		return nil -- (GRAB is up: B is its)
	end
	if weaponOut then
		-- (the weapon is on its way or stuck: call it home)
		return { what = "wcall", id = 0, text = "CALL YOUR WEAPON BACK", at = p, up = 6 }
	end
	-- a squadmate beside you, on foot, with something to throw them at
	if now >= mateAt and MoveController.mode == "ground" and SquadClient.inSquad() then
		local mate, mateD = nil, B.team.reach
		for _, o in Players:GetPlayers() do
			local oc = o ~= player and SquadClient.isMate(o) and o.Character
			local orp = oc and oc:FindFirstChild("HumanoidRootPart") :: BasePart?
			local d = orp and (orp.Position - p).Magnitude
			if
				d
				and d < mateD
				and o:GetAttribute("Downed") ~= true
				and o:GetAttribute("CarriedBy") == nil
			then
				mate, mateD = o, d
			end
		end
		local mr = mate and mate.Character and mate.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if mate and mr and nearFight(p) then
			return {
				what = "mateAsk",
				id = mate.UserId,
				text = "THROW " .. string.upper(mate.DisplayName),
				at = mr.Position,
				up = 5,
			}
		end
	end
	return nil
end

local function take()
	local p = prompt
	if not p then
		return
	end
	prompt = nil
	gui.Enabled = false
	quiet = os.clock() + 0.35
	if p.what == "mateAsk" then
		mateAt = os.clock() + 4 -- (the answer takes a moment; no second card meanwhile)
	end
	act(p.what, p.id)
end

local function show(p: Prompt?)
	if not p then
		gui.Enabled = false
		return
	end
	local at = p.at
	if p.what ~= "car" and p.what ~= "wcall" and p.what ~= "mateAsk" then
		at = EnemyRenderer.position(p.id) or at
	end
	anchor.CFrame = CFrame.new(at)
	local touch = InputController.device == "touch"
	local w, h = TouchLayout.prompt(Config, touch)
	if gui.Size.X.Offset ~= w then
		gui.Size = UDim2.fromOffset(w, h)
	end
	gui.StudsOffset = Vector3.new(0, p.up, 0)
	local key = if InputController.device == "gamepad"
		then InputController.padHints.Catch
		else InputController.hints.Catch
	button.Text = if touch then p.text else p.text .. " [" .. tostring(key) .. "]"
	button.BackgroundColor3 = if p.what == "finish" then Kit.color.gold else Kit.color.volt
	gui.Enabled = true
end

---------------------------------------------------------------------------
-- The camera: a look after someone you sent a long way
---------------------------------------------------------------------------

local watchNext = 0
local function watch(now: number)
	local W = B.follow
	if now < watchNext or CameraController.shotActive() or clash or held then
		return
	end
	local r = root()
	if not r then
		return
	end
	for id, t in CombatClient.myHits do
		if now - t > 2.5 then
			CombatClient.myHits[id] = nil
		elseif bit32.band(EnemyRenderer.flags(id), BITS.lifted) ~= 0 then
			local at = EnemyRenderer.position(id)
			if at then
				local far = Vector3.new(at.X - r.Position.X, 0, at.Z - r.Position.Z).Magnitude
				if far >= W.minDist and not InputController.isDown("Basic") then
					watchNext = now + W.gap
					local last = at
					CameraController.brawlShot(function(_, cam: CFrame): (Vector3?, Vector3?)
						last = EnemyRenderer.position(id) or last
						-- a part turn, not a snap: your hero stays in the picture
						local want = (last - cam.Position)
						local dir = cam.LookVector:Lerp(want.Unit, W.turn)
						return nil, cam.Position + dir * 40
					end, W.time, W.blend, true)
					return
				end
			end
		end
	end
end

---------------------------------------------------------------------------

local WHY = {
	finish = { far = "TOO FAR", cooldown = nil },
	mateAsk = {
		cooldown = "NOT READY TO THROW A FRIEND YET",
		busy = "THEY CAN'T RIGHT NOW",
		gone = "THEY'RE GONE",
	},
	wthrow = { cooldown = "NOT READY TO THROW YET", weapon = "HOLD YOUR WEAPON TO THROW IT" },
	rip = { big = "ITS ARMS WON'T COME OFF", awake = "STAGGER IT FIRST", gone = "NO ARMS LEFT" },
	car = { far = "NO CAR CLOSE ENOUGH" },
} :: { [string]: { [string]: string } }

local function onState(d: any)
	if type(d) ~= "table" then
		return
	end
	if d.k == "clash" then
		local c = clash
		if c and type(d.bar) == "number" then
			c.bar, c.left = d.bar, d.left or 0
		end
	elseif d.k == "clashEnd" then
		clashOver(d.won)
	elseif d.k == "weapon" then
		weaponOut = d.out == true
		if weaponOut then
			State.hero.held = "power"
		else
			weaponCd = os.clock() + (tonumber(d.cd) or 0)
			if d.held == "weapon" then
				State.hero.held = "weapon" -- back in the hand
			end
		end
		heldLast = State.hero.held
		State.Changed:Fire()
	elseif d.k == "follow" then
		airPlace(d)
	elseif d.k == "hang" then
		if airId then
			airUntil = math.max(airUntil, os.clock() + (tonumber(d.t) or 0) + 0.15)
		end
	elseif d.k == "fly" then
		-- thrown by a friend: straight at it
		letGo()
		local to = Vector3.new(d.x, d.y, d.z)
		MoveController.arcTo(to, math.max(0.1, tonumber(d.t) or 0.5), 3)
	elseif d.k == "refused" then
		local text = WHY[d.what] and WHY[d.what][d.why]
		if text then
			State.Toast:Fire({ id = "note", text = text })
		end
	end
end

local scanAcc = 0
local function step(dt: number)
	local now = os.clock()
	clashStep(now)
	scanAcc += dt
	if scanAcc >= 0.1 then
		scanAcc = 0
		prompt = pick(now)
		watch(now)
	end
	show(prompt)
	if airId and (not held or MoveController.mode == "ground") then
		airId = nil
	end
	if not InputController.isDown("HoldWeapon") then
		heldLast = State.hero.held
	end
end

function BrawlClient.prompt(): Prompt?
	return prompt
end

function BrawlClient.init()
	anchor = Instance.new("Part")
	anchor.Name = "BrawlAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Parent = Workspace
	gui = Instance.new("BillboardGui")
	gui.Name = "BrawlPrompt"
	gui.Size = UDim2.fromOffset(200, 56)
	gui.AlwaysOnTop = true
	gui.Active = true
	gui.Enabled = false
	gui.ResetOnSpawn = false
	gui.Adornee = anchor
	gui.Parent = player:WaitForChild("PlayerGui")
	button = Kit.button({
		Text = "",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Kit.color.gold,
		maxText = 24,
		onDown = true,
	}, take)
	button.Parent = gui
	buildClash()

	-- B is this prompt's while it shows (a takedown first: StealthClient), and a pad's X casts nothing meanwhile
	local takenBefore = ThrowClient.catchTaken
	local function mine(): boolean
		return prompt ~= nil and not (takenBefore ~= nil and takenBefore())
	end
	ThrowClient.catchTaken = function(): boolean
		return prompt ~= nil or (takenBefore ~= nil and takenBefore())
	end
	ThrowClient.heldTaken = function(): boolean
		return prompt ~= nil and prompt.what == "car"
	end
	local before = CombatClient.blocked
	CombatClient.blocked = function(): boolean
		if clash or player:GetAttribute("Brawl") ~= nil or player:GetAttribute("Ragdolled") == true then
			return true
		end
		if type(player:GetAttribute("Carrying")) == "number" then
			return true -- a friend in your hands: ATTACK throws them (below)
		end
		if
			InputController.device == "gamepad"
			and (prompt ~= nil or os.clock() < quiet)
			and UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonX)
		then
			return true
		end
		return before ~= nil and before()
	end
	InputController.Pressed:Connect(function(action: string)
		if clash then
			if action == "Basic" then
				pressedAt = os.clock()
				Net.send("ClashPush", 0)
				AudioController.playSpec(
					A.impact.clank,
					nil,
					{ pitch = 1.2 + math.random() * 0.3, volume = 0.35 }
				)
			end
			return
		end
		if action == "Catch" then
			if mine() and StealthClient.candidate == nil then
				take()
			end
		elseif action == "Basic" then
			if
				type(player:GetAttribute("Carrying")) == "number"
				and player:GetAttribute("CarryUp") == true
			then
				local r = root()
				if r then
					act("mateThrow", 0, (CombatClient.aimAt(B.team.range, r.Position)))
				end
			elseif InputController.isDown("Block") and (State.hero.held == "weapon" or weaponOut) then
				throwWeapon()
			end
		elseif action == "HoldWeapon" then
			if weaponOut then
				State.hero.held = "power" -- (it is not in your hands: no swap to it)
				State.Changed:Fire()
				throwWeapon()
			elseif heldLast == "weapon" then
				throwWeapon()
			end
			heldLast = "weapon"
		elseif action == "Down" and airId then
			local id = airId
			act("spike", id)
		elseif action == "Leap" and airId then
			airEnd() -- out of the combo: the leap is yours
		end
	end)
	InputController.Released:Connect(function(action: string)
		if action == "Basic" then
			pressedAt = 0
			if holding then
				holding = false
				if clash then
					Net.send("ClashPush", 2)
				end
			end
		end
	end)
	Net.listen("BrawlState", onState)
	Net.listen("BrawlFx", function(d: any)
		if type(d) ~= "table" then
			return
		end
		if d.k == "finish" and d.u == player.UserId then
			finisherPlace(d)
		elseif d.k == "clash" then
			clashPlace(d)
		elseif d.k == "spike" and d.u == player.UserId then
			airUntil = math.min(airUntil, os.clock() + 0.3)
		end
	end)
	player:GetAttributeChangedSignal("Brawl"):Connect(function()
		-- the server let go (done, cut short, beaten): the body is yours again
		if player:GetAttribute("Brawl") == nil then
			if not airId then
				letGo()
			end
			local c = clash
			if c then
				-- (its result comes on its own remote, a moment before or after)
				task.delay(0.4, function()
					if clash == c then
						clashOver(nil)
						clashGui.Enabled = false
					end
				end)
			end
		end
	end)
	-- a knock, a pull or a new move took the body off its place
	MoveController.Unfollowed:Connect(function()
		if MoveController.following() == nil then
			held = nil
		end
	end)
	-- held in a finisher or a clash the body answers to nothing else; out of an air combo a leap is always yours
	local rideBefore = MoveController.rideInput
	MoveController.rideInput = function(action: string, down: boolean): boolean
		if held then
			if held.mode == "surf" or player:GetAttribute("Brawl") ~= nil then
				return true
			elseif action == "Down" then
				return true -- (it spikes: below)
			elseif down then
				airEnd()
			end
		end
		return rideBefore ~= nil and rideBefore(action, down)
	end
	player.CharacterAdded:Connect(function()
		held, clash, airId, prompt = nil, nil, nil, nil
		weaponOut = false
		holding, pressedAt = false, 0
		clashGui.Enabled = false
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("BrawlClient", step))
end

return BrawlClient
