-- device_ride: the real MoveController (and InputController, TravelSpeed, State) from the built place, run headless frame
-- by frame over plain boxes (tests/uisim.luau's stand-in client): a tiny physics step moves the body the way the
-- LinearVelocity, or the Humanoid's walk, would. For tests/overhaul_mobility_test.luau (the mobility rework, 2026-12-25).
local roblox = require("@lune/roblox")
local UiSim = require("./uisim")
local SwingMath = require("../src/shared/SwingMath")

local Vector3, Vector2, CFrame, Enum = roblox.Vector3, roblox.Vector2, roblox.CFrame, roblox.Enum

-- o: trees (UiSim.load), pick, ranks (the trained rank of the pick), boxes, water (a y: the ground is a sea there),
-- device ("mouse", "touch"), look (the camera's look Y), start
return function(Config: any, o: any): any
	local sim = UiSim.new(
		o.trees,
		{ name = "ride", w = 844, h = 390, top = 0, left = 0, right = 0, bottom = 0, touch = true }
	)
	sim.fakeClock = true
	sim.now = 100
	local cast = SwingMath.boxCast(o.boxes or {}, 0)
	local city = UiSim.newInstance("Model")
	city:SetAttribute("BuildingId", 7)
	city.Parent = sim.service("Workspace")
	local wall = UiSim.newInstance("Part")
	wall.Anchored, wall.CanCollide, wall.Size = true, true, Vector3.new(60, 200, 60)
	wall.Parent = city
	local street = UiSim.newInstance("Part")
	street.Anchored, street.CanCollide, street.Size = true, true, Vector3.new(500, 1, 500)
	street.Parent = sim.service("Workspace")
	local ws = sim.service("Workspace")
	ws._props.Raycast = function(_, from: any, dir: any, params: any)
		local x, y, z, nx, ny, nz = cast(from.X, from.Y, from.Z, dir.X, dir.Y, dir.Z)
		if not x then
			return nil
		end
		local at = Vector3.new(x, y :: number, z :: number)
		local sea = o.water and (y :: number) < 0.01
		if sea and params and params.IgnoreWater ~= false then
			return nil
		end
		return {
			Position = at,
			Normal = Vector3.new(nx, ny, nz),
			Distance = (at - from).Magnitude,
			Instance = if (y :: number) < 0.01 then street else wall,
			Material = if sea then Enum.Material.Water else Enum.Material.Concrete,
		}
	end
	local cam = ws.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom

	local me = sim.player
	local char = UiSim.newInstance("Model")
	char.Name = "Tester"
	local root = UiSim.newInstance("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.AssemblyLinearVelocity = Vector3.zero
	local start = o.start or Vector3.new(0, 3, 0)
	root.CFrame, root.Position = CFrame.new(start), start
	root.Parent = char
	local hum = UiSim.newInstance("Humanoid")
	hum.Health, hum.MaxHealth, hum.HipHeight, hum.WalkSpeed = 100, 100, 2, 20
	hum.PlatformStand, hum.AutoRotate = false, true
	local state = Enum.HumanoidStateType.Running
	hum._props.GetState = function()
		return state
	end
	hum._props.ChangeState = function() end
	hum.Parent = char
	char.Parent = ws
	me.Character = char

	local sent: { any } = {}
	local real = sim:require("Shared.Net")
	real.send = function(name: string, ...)
		table.insert(sent, { name, ... })
	end
	real.listen = function() end

	local State = sim:require("Client.State")
	local Input = sim:require("Client.Controllers.InputController")
	Input.device = o.device or "mouse"
	local stick = Vector3.new(0, 0, -1)
	Input.moveVector = function()
		return stick
	end
	local i = table.find(Config.Move.mobilityOrder, o.pick) :: number
	State.hero.mobility = o.pick
	State.hero.styles = { [o.pick] = true }
	State.hero.level = o.level or 1
	State.hero.mobRanks = { 0, 0, 0, 0, 0 }
	State.hero.mobRanks[i] = o.rank or 0
	State.hero.mobMoves = o.moves
	local MC = sim:require("Client.Controllers.MoveController")
	MC.init()

	local ride = {
		mc = MC,
		input = Input,
		sent = sent,
		sim = sim,
		root = root,
		hum = hum,
		player = me,
		wall = wall,
		t = 0,
	}
	ride.look = o.look or 0
	function ride.pos(): any
		return root.Position
	end
	function ride.stick(v: any)
		stick = v
	end
	function ride.fight(on: boolean)
		me:SetAttribute("InFight", on or nil)
	end
	local DT = 1 / 60
	-- one frame: the camera behind the hero along +z, the controller's step, then the physics
	function ride.frame()
		local p = root.Position
		local flat = math.sqrt(math.max(0, 1 - ride.look * ride.look))
		-- (Lune's CFrame.lookAt looks the other way: the few parts of the camera the controller reads, by hand)
		cam._props.CFrame = {
			Position = p,
			LookVector = Vector3.new(0, ride.look, flat),
			RightVector = Vector3.new(-1, 0, 0),
			UpVector = Vector3.new(0, 1, 0),
		}
		sim:advance(DT)
		for _, fn in table.clone(sim.service("RunService").PreSimulation.handlers) do
			sim:run("PreSimulation", function()
				fn(DT)
			end)
		end
		local lv = root:FindFirstChildOfClass("LinearVelocity")
		local v
		if lv and lv.Enabled then
			v = lv.VectorVelocity
		else
			-- the Humanoid: walks where the stick points, falls under gravity, steps on the ground
			local old = root.AssemblyLinearVelocity
			local way = MC.wishDirs()
			local h = way * hum.WalkSpeed
			v = Vector3.new(h.X, old.Y - 196.2 * DT, h.Z)
		end
		-- walls and floors stop it
		local from = root.Position
		local move = v * DT
		if move.Magnitude > 1e-6 then
			for _ = 1, 3 do
				local len = move.Magnitude
				if len < 1e-6 then
					break
				end
				local reach = move + move.Unit * 1
				local x, y, z, nx, ny, nz = cast(from.X, from.Y, from.Z, reach.X, reach.Y, reach.Z)
				if not x then
					break
				end
				local n = Vector3.new(nx, ny, nz)
				move -= n * math.min(0, move:Dot(n))
				v -= n * math.min(0, v:Dot(n))
			end
		end
		local to = from + move
		local _, gy = cast(to.X, to.Y + 1, to.Z, 0, -4 - math.max(0, -move.Y), 0)
		local seaUnder = o.water and gy and gy < 0.01
		if gy and to.Y < (gy :: number) + 3 and v.Y <= 1 and not seaUnder then
			to = Vector3.new(to.X, (gy :: number) + 3, to.Z)
			v = Vector3.new(v.X, 0, v.Z)
		end
		root.Position = to
		root.CFrame = CFrame.new(to) * root.CFrame.Rotation
		root.AssemblyLinearVelocity = v
		ride.t += DT
	end
	-- run until stop() or `most` seconds; each(ride) before every frame. Returns the time it took.
	function ride.run(most: number, each: (() -> ())?, stop: (() -> boolean)?): number
		local t0 = ride.t
		while ride.t - t0 < most do
			if each then
				each()
			end
			ride.frame()
			if stop and stop() then
				break
			end
		end
		return ride.t - t0
	end
	return ride
end
