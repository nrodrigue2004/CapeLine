-- The interactive fighting pass's server services run for real (nate's Duet Overhaul Doc 3D and 3E, 2026-12-25): BrawlKit,
-- BrawlService, FinisherService, ClashService, WeaponThrowService, ThrowService, RideService, SignService and
-- RagdollService from the built place, on the real EnemySim, with stand-ins for the services round them. Every move is
-- started the way a device does (its remote's handler) and followed to its end: nobody is ever left held, robots end down or
-- on their feet. ONLY="Overhaul fight server". Called from tests/overhaul_fight_test.luau.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local roblox = require("@lune/roblox")
	local V3, CF = roblox.Vector3, roblox.CFrame
	local EnemySim = require("../src/shared/EnemySim")
	local Status = require("../src/shared/Status")
	local B = Config.Brawl

	local function boot(): any
		local UiSim = require("./uisim")
		local sim = UiSim.new(
			UiSim.load(roblox.deserializePlace(fs.readFile(T.placePath))),
			{ name = "Server", w = 1280, h = 720, top = 0, left = 0, right = 0, bottom = 0, touch = false }
		)
		sim.fakeClock = true
		sim.now = 100
		-- (the services' own loops: task.wait comes back when its time is up)
		sim._env = function(self, script)
			local env = UiSim._env(self, script)
			env.task.wait = function(t: number?)
				local co = coroutine.running()
				table.insert(self.timers, {
					at = self.now + math.max(t or 0, 0.01),
					f = function()
						local ok, err = coroutine.resume(co, t or 0)
						if not ok then
							table.insert(self.errors, "loop: " .. tostring(err))
						end
					end,
					args = { n = 0 },
				})
				return coroutine.yield()
			end
			env.wait = env.task.wait
			return env
		end
		local W: any = { sim = sim, fired = {}, handlers = {}, heroes = {}, struck = {}, calls = {} }
		local RS = sim.service("ReplicatedStorage")
		local Signal = sim:_requireInstance(RS.Shared.Util.Signal)
		local function noop(name: string)
			return function(...)
				table.insert(W.calls, { name, ... })
				return nil
			end
		end
		local function stub(name: string, t: any): any
			return setmetatable(t, {
				__index = function(_, k)
					local f = noop(name .. "." .. k)
					rawset(t, k, f)
					return f
				end,
			})
		end
		-- the players and their heroes
		local players = sim.service("Players")
		local list = {}
		players._props.GetPlayers = function()
			return list
		end
		players._props.GetPlayerByUserId = function(_, id)
			for _, p in list do
				if p.UserId == id then
					return p
				end
			end
			return nil
		end
		function W.hero(id: number, at: any): any
			local p = if id == 1 then players.LocalPlayer else UiSim.newInstance("Player")
			p.UserId = id
			p.Name = "Hero" .. id
			p.DisplayName = p.Name
			local char = UiSim.newInstance("Model")
			local root = UiSim.newInstance("Part")
			root.Name = "HumanoidRootPart"
			root.Size = V3.new(2, 2, 1)
			root.CFrame = CF.new(at)
			root.Position = at
			root.Parent = char
			char.Parent = sim.workspace
			p.Character = char
			table.insert(list, p)
			local h = {
				id = id,
				player = p,
				alive = true,
				level = 60,
				side = "hero",
				classId = "Powerhouse",
				status = Status.new(),
				health = 1000,
				maxHealth = 1000,
				held = "weapon",
				weapon = 1,
				loadout = {},
				styles = { flight = 0, speed = 0, glide = 0, leap = 0, swing = 0 },
				root = root,
			}
			table.insert(W.heroes, h)
			return h
		end
		-- the robots: the real sim on flat ground
		local esim = EnemySim.new(Config, {
			heightAt = function()
				return 0
			end,
			water = function()
				return false
			end,
		})
		W.esim = esim
		esim.now = 100
		local S: { [string]: any } = {}
		S.Net = {
			fire = function(name, player, data)
				table.insert(W.fired, { name = name, player = player, data = data })
			end,
			fireAll = function(name, ...)
				table.insert(W.fired, { name = name, data = { ... } })
			end,
			on = function(name, f)
				W.handlers[name] = f
			end,
			listen = function() end,
			send = function() end,
		}
		S.FrameProf = {
			wrap = function(_, f)
				return f
			end,
		}
		S.HeroService = stub("HeroService", {
			Removed = Signal.new(),
			Spawned = Signal.new(),
			Defeated = Signal.new(),
			speedHooks = {},
			all = function()
				return W.heroes
			end,
			get = function(p)
				for _, h in W.heroes do
					if h.player == p then
						return h
					end
				end
				return nil
			end,
			byId = function(id)
				for _, h in W.heroes do
					if h.id == id then
						return h
					end
				end
				return nil
			end,
			position = function(h)
				return h.root.Position
			end,
			rootPart = function(h)
				return h.root
			end,
			disabled = function(h)
				return h.brawl ~= nil or h.stunned == true
			end,
			awakened = function()
				return false
			end,
			moveConfig = function()
				return Config.Move
			end,
		})
		local vec = function(e)
			return V3.new(e.x, e.y, e.z)
		end
		local ES: any = {
			Killed = Signal.new(),
			soloKey = function()
				return nil
			end,
			reaches = function()
				return true
			end,
			get = function(id)
				return esim.byId[id]
			end,
			alive = function(id)
				local e = esim.byId[id]
				return e ~= nil and e.alive
			end,
			damage = function(id, n, by)
				return EnemySim.damage(esim, id, n, by)
			end,
			applyStatus = function(id, k, t, o)
				return EnemySim.applyStatus(esim, id, k, t, o)
			end,
			launch = function(id, dir, d, l, s, src, m)
				return EnemySim.launch(esim, id, dir.X, dir.Z, d, l, s, src, m)
			end,
			juggle = function(id, dir, src, air)
				return EnemySim.juggle(esim, id, dir.X, dir.Z, src, air)
			end,
			hold = function(id, by)
				EnemySim.hold(esim, id, by)
			end,
			limbHit = function(...)
				return EnemySim.limbHit(esim, ...)
			end,
			tear = function(...)
				return EnemySim.tear(esim, ...)
			end,
			settle = function(id)
				return EnemySim.settle(esim, id)
			end,
			spike = function(id, s, src)
				return EnemySim.spike(esim, id, s, src)
			end,
			now = function()
				return esim.now
			end,
			heightAt = function()
				return 0
			end,
			place = function(id, at)
				local e = esim.byId[id]
				e.x, e.z = at.X, at.Z
			end,
			near = function(at, r)
				local out = {}
				for _, e in esim.enemies do
					if e.alive and (vec(e) - at).Magnitude <= r then
						table.insert(out, e)
					end
				end
				return out
			end,
		}
		S.EnemyService = stub("EnemyService", ES)
		esim.spikeHit = function(e, x, y, z, src)
			if ES.spikeLand then
				ES.spikeLand(e, V3.new(x, y, z), src)
			end
		end
		S.CombatService = stub("CombatService", {
			Killed = Signal.new(),
			after = function(t, f)
				sim:_env(RS.Config).task.delay(t, f)
			end,
			strikeArea = function(h, at, r, coeff)
				table.insert(W.struck, { h = h, at = at, r = r, coeff = coeff })
				return 0
			end,
			strikeIds = function(h, ids, coeff)
				table.insert(W.struck, { h = h, ids = ids, coeff = coeff })
				return #ids
			end,
			brawlCands = function()
				return EnemySim.candidates(esim)
			end,
			clearTo = function(_, _, max)
				return max
			end,
			groundY = function()
				return 0
			end,
			finishRobot = function(h, id)
				local killed, e = EnemySim.damage(esim, id, math.huge, h.id)
				if killed then
					S.CombatService.Killed:Fire(h, e)
				end
				return killed
			end,
			swung = function(h, at, _, arc, r, coeff)
				table.insert(W.struck, { h = h, at = at, r = r, coeff = coeff, arc = arc })
				return 1
			end,
		})
		rawset(S.CombatService, "structHook", false)
		S.BuildingService = stub("BuildingService", {
			Fell = Signal.new(),
			wallOnPath = function()
				if W.wall then
					return 7, 0.5, W.wall
				end
				return nil
			end,
			breakable = function()
				return true
			end,
			state = function()
				return 0
			end,
		})
		S.VehicleService = stub("VehicleService", { list = {} })
		S.CityBuilder = stub("CityBuilder", {
			world = {
				hubBoxes = {
					{
						cx = 40,
						cy = 51.5,
						cz = 0,
						sx = 22,
						sy = 9,
						sz = 0.6,
						ad = 1,
						art = { name = "RoofBillboard", x = 40, y = 40, z = 0, ry = 0 },
					},
				},
			},
			lanes = function()
				return {}
			end,
		})
		S.IncidentService = stub("IncidentService", { Rescued = Signal.new() })
		S.DeathService = stub("DeathService", {
			Downed = Signal.new(),
			PvpDefeat = Signal.new(),
			Revived = Signal.new(),
		})
		S.SafehouseService = stub("SafehouseService", { Moving = Signal.new() })
		S.SquadService = stub("SquadService", {
			allies = function()
				return true
			end,
		})
		S.FlagService = stub("FlagService", {
			flagged = function()
				return false
			end,
			canHit = function()
				return true
			end,
		})
		S.MoveGuard = stub("MoveGuard", {
			dropped = function()
				return 120
			end,
			trail = function()
				return {}
			end,
		})
		S.WeaponService = stub("WeaponService", {
			hold = function(h, n)
				h.held = if n == 2 then "weapon" else "power"
			end,
		})
		S.BlockService = stub("BlockService", {
			blocking = function()
				return false
			end,
		})
		for _, name in { "ImpactService", "CraterService", "CitizenService", "SiteKit", "PerfMonitor" } do
			S[name] = stub(name, {})
		end
		sim.stubs = S
		-- the real ones, from the source
		local folder = UiSim.newInstance("Folder")
		folder.Name = "Services"
		folder.Parent = sim.service("ServerScriptService")
		local REAL = {
			"BrawlKit",
			"ThrowService",
			"RideService",
			"FinisherService",
			"ClashService",
			"WeaponThrowService",
			"BrawlService",
			"SignService",
			"RagdollService",
		}
		for name in S do
			local m = UiSim.newInstance("ModuleScript")
			m.Name = name
			m._props.Source = "return {}"
			m.Parent = folder
		end
		for _, name in REAL do
			local m = UiSim.newInstance("ModuleScript")
			m.Name = name
			m._props.Source = fs.readFile("src/server/Services/" .. name .. ".luau")
			m.Parent = folder
		end
		for _, name in REAL do
			W[name] = sim:_requireInstance(folder:FindFirstChild(name))
		end
		for _, name in { "ThrowService", "RideService", "BrawlService", "SignService", "RagdollService" } do
			sim:run(name .. ".init", W[name].init)
		end
		W.S = S
		local beat = sim.service("RunService").Heartbeat
		function W.run(seconds: number, each: (() -> ())?)
			for _ = 1, math.ceil(seconds * 30) do
				sim:advance(1 / 30)
				EnemySim.step(esim, sim.now, {})
				if each then
					each()
				end
				for _, h in table.clone(beat.handlers) do
					sim:run("Heartbeat", function()
						h(1 / 30)
					end)
				end
			end
		end
		function W.act(h: any, what: string, id: number?, aim: any?)
			sim:run(what, function()
				W.handlers.BrawlAct(h.player, what, id or 0, aim)
			end)
		end
		function W.why(what: string): string
			for i = #W.fired, 1, -1 do
				local d = W.fired[i].data
				if W.fired[i].name == "BrawlState" and d.k == "refused" and d.what == what then
					return tostring(d.why)
				end
			end
			return "?"
		end
		function W.last(name: string, k: string?): any
			for i = #W.fired, 1, -1 do
				local f = W.fired[i]
				if f.name == name and (k == nil or (f.data and f.data.k == k)) then
					return f.data
				end
			end
			return nil
		end
		function W.clean(what: string)
			local said = {}
			for _, e in sim.errors do
				local short = string.sub(e, 1, 600)
				if not said[short] then
					said[short] = true
					check(false, what .. ": " .. short)
				end
			end
			table.clear(sim.errors)
		end
		return W
	end

	local function robot(W: any, kind: string, x: number, z: number): any
		return EnemySim.spawn(W.esim, kind, x, 0, z, 5) :: any
	end
	local function free(h: any, what: string)
		check(h.brawl == nil and h.player:GetAttribute("Brawl") == nil, what .. " lets go of the hero")
	end

	test("Overhaul fight server: finishers and clashes start, land and always let go", function()
		if not T.placePath then
			return
		end
		local W = boot()
		W.clean("starting up")
		local h = W.hero(1, V3.new(0, 3, 0))
		for i, wall in { false, true } do
			local e = robot(W, "BruteBot", 0, -6)
			W.wall = if wall then V3.new(6, 3, -6) else nil
			e.health = e.maxHealth * 0.5
			W.act(h, "finish", e.id)
			check(h.brawl == nil and e.alive, "not on one that still fights")
			e.health = e.maxHealth * 0.1
			W.act(h, "finish", e.id)
			check(h.brawl == "finish" and h.brawlSafe ~= nil, "it starts, and you are safe")
			local d = W.last("BrawlFx", "finish")
			check(d ~= nil and d.f == (if wall then "wall" else "open"), "the right one for the place")
			W.run(2)
			check(not e.alive, "it is finished")
			free(h, "a finisher")
			check(#W.struck > 0, "and those round it felt it")
			W.run(2)
			W.clean("finisher " .. i)
		end
		W.wall = nil
		-- the hero is beaten or gone half way: the robot is let go and gets up
		local e = robot(W, "BruteBot", 0, -6)
		e.health = e.maxHealth * 0.1
		W.act(h, "finish", e.id)
		W.run(0.2)
		h.alive = false
		W.run(3)
		check(e.held == nil and e.posed == nil, "a robot is never left hanging")
		h.alive = true
		free(h, "a finisher cut short")
		EnemySim.damage(W.esim, e.id, math.huge, 1)
		W.clean("cut short")
		-- a clash: a big hit on an elite mid wind-up
		local elite = nil
		for _, k in Config.Enemies.order do
			local c = Config.Enemies[k]
			if c.elite and not c.miniBoss and not c.sea and c.ai ~= "flyer" then
				elite = elite or k
			end
		end
		for _, plays in { true, false } do
			W.run(30)
			local r = robot(W, elite :: string, 0, -8)
			r.windupUntil = W.esim.now + 1
			W.sim:run("hit", function()
				W.S.CombatService.brawlHit(h, r, { id = r.id, kind = "super", dealt = 5, coeff = 5 })
			end)
			check(h.brawl == "clash", "two big blows lock")
			local n = 0
			W.run(5, function()
				n += 1
				if plays and h.brawl == "clash" and n % 3 == 0 then
					W.handlers.ClashPush(h.player, 0)
				end
			end)
			local over = W.last("BrawlState", "clashEnd")
			check(
				over ~= nil and over.won == plays,
				"who pushed wins (" .. tostring(over and over.won) .. ")"
			)
			free(h, "a clash")
			check(
				r.held == nil and r.posed == nil and r.launch == nil,
				"and the robot is on its feet or down"
			)
			check(h.health >= 1, "nobody is beaten by one")
			-- straight away again: no
			if r.alive then
				r.windupUntil = W.esim.now + 1
				W.S.CombatService.brawlHit(h, r, { id = r.id, kind = "super", dealt = 5, coeff = 5 })
				check(h.brawl == nil, "not twice in a row")
				EnemySim.damage(W.esim, r.id, math.huge, 1)
			end
			W.clean("clash")
		end
	end)

	test(
		"Overhaul fight server: weapons fly and come home, arms are torn, swung, fired and thrown",
		function()
			if not T.placePath then
				return
			end
			local W = boot()
			local h = W.hero(1, V3.new(0, 3, 0))
			for id = 1, #Config.Weapons.list do
				local family = Config.Weapons.list[id][2]
				h.weapon, h.held = id, "weapon"
				local e = robot(W, "BruteBot", 0, -20)
				W.act(h, "wthrow", 0, V3.new(0, 3, -60))
				check(
					h.weaponOut == true and h.held == "power",
					family .. " leaves the hand " .. W.why("wthrow")
				)
				check(W.last("BrawlFx", "wthrow") ~= nil, "and is seen")
				local hits = #W.struck
				W.run(1.5)
				check(#W.struck > hits, family .. " hits what it met")
				if id % 2 == 0 then
					W.act(h, "wcall")
				end
				local left = B.weapon.stay + 3
				while h.weaponOut and left > 0 do
					W.run(0.1)
					left -= 0.1
				end
				check(not h.weaponOut and h.held == "weapon", family .. " is back in the hand")
				W.act(h, "wthrow", 0, V3.new(0, 3, -60))
				check(not h.weaponOut, "not again inside its cooldown")
				W.run(B.weapon.cooldown + 0.5)
				EnemySim.damage(W.esim, e.id, math.huge, 1)
				W.clean(family)
			end
			-- beaten with it out: it still comes back
			h.held = "weapon"
			W.act(h, "wthrow", 0, V3.new(0, 3, -60))
			h.alive = false
			W.run(3)
			h.alive = true
			check(not h.weaponOut, "a beaten hero's weapon comes home too")
			-- the arm
			local function stagger(kind: string): any
				local e = robot(W, kind, 0, -6)
				W.run(0.1)
				EnemySim.applyStatus(W.esim, e.id, "stun", 3)
				return e
			end
			local brute = robot(W, "BruteBot", 0, -6)
			W.act(h, "rip", brute.id)
			check(h.carry == nil, "not off one that stands ready")
			EnemySim.damage(W.esim, brute.id, math.huge, 1)
			local e = stagger("BruteBot")
			W.act(h, "rip", e.id)
			check(h.carry ~= nil and (e.limbs or 0) ~= 0, "an arm comes off into your hands")
			check(W.last("ThrowState") ~= nil and W.last("ThrowState").kind == "arm", "the device hears it")
			local hits = #W.struck
			for _ = 1, B.rip.club.swings + 2 do
				W.sim:run("swing", function()
					W.handlers.WorldSwing(h.player, V3.new(0, 3, -10))
				end)
				W.run(B.rip.club.gap + 0.1)
			end
			check(#W.struck - hits == B.rip.club.swings, "a club for its swings (" .. #W.struck - hits .. ")")
			W.sim:run("throw", function()
				W.handlers.WorldThrow(h.player, V3.new(0, 1, -30))
			end)
			W.run(3)
			check(h.carry == nil, "then thrown")
			W.clean("the club")
			-- held too long it dies in the hands
			local e2 = stagger("BruteBot")
			W.act(h, "rip", e2.id)
			check(h.carry ~= nil, "another")
			W.run(B.rip.life + 1)
			check(h.carry == nil, "its last spark goes")
			-- a gunner's cannon
			local gunner = nil
			for _, k in Config.Enemies.order do
				local c = Config.Enemies[k]
				if
					B.rip.gunners[c.ai]
					and require("../src/shared/LimbRules").kindCan(c)
					and c.ai ~= "flyer"
				then
					gunner = gunner or k
				end
			end
			if gunner then
				local g = stagger(gunner)
				W.act(h, "rip", g.id)
				check(
					h.carry ~= nil and h.carry.shots == B.rip.gun.shots,
					gunner .. "'s cannon has its shots"
				)
				local n = #W.fired
				W.handlers.WorldSwing(h.player, V3.new(0, 3, -40))
				local shot = false
				for i = n + 1, #W.fired do
					shot = shot or (W.fired[i].data and W.fired[i].data.k == "armShot")
				end
				check(shot, "and fires")
			end
			W.clean("the arm")
		end
	)

	test("Overhaul fight server: up, down, a friend thrown, a sign dropped, a hero falls", function()
		if not T.placePath then
			return
		end
		local W = boot()
		local h = W.hero(1, V3.new(0, 3, 0))
		local mate = W.hero(2, V3.new(4, 3, 0))
		-- up after it, and into the street
		local e = robot(W, "BruteBot", 0, -8)
		W.run(0.1)
		EnemySim.launch(W.esim, e.id, 0, -1, 14, 16, 40, 1)
		W.sim:run("hit", function()
			W.S.CombatService.brawlHit(h, e, { id = e.id, kind = "heavy", dealt = 5, launched = true })
		end)
		W.run(0.2)
		W.act(h, "follow", e.id)
		check(h.airCombo == true and W.last("BrawlState", "follow") ~= nil, "up after it")
		h.root.Position = V3.new(e.x, e.y, e.z + 4)
		W.act(h, "spike", e.id)
		check(e.launch ~= nil and e.launch.spike == true, "driven down")
		W.run(6)
		check(W.last("BrawlFx", "spikeLand") ~= nil, "a crater")
		check(e.launch == nil, "and it is on its feet or down")
		check(not h.airCombo, "the combo ends")
		h.root.Position = V3.new(0, 3, 0)
		W.clean("air")
		-- the team throw
		W.act(h, "mateAsk", 2)
		check(W.last("CarryAsked") ~= nil and W.last("CarryAsked").throw == true, "the friend is asked")
		check(mate.player:GetAttribute("CarriedBy") == nil, "and nothing happens without their yes")
		W.sim:run("answer", function()
			W.handlers.CarryAnswer(mate.player, 1)
		end)
		check(h.player:GetAttribute("Carrying") == 2, "a yes, and they are up")
		W.run(0.5)
		local hits = #W.struck
		W.act(h, "mateThrow", 0, V3.new(0, 3, -80))
		check(mate.brawl == "thrown" and mate.brawlSafe ~= nil, "thrown, and safe")
		check(h.player:GetAttribute("Carrying") == nil, "out of the hands")
		W.run(2)
		check(#W.struck > hits, "they land like a missile")
		free(mate, "the throw")
		W.act(h, "mateAsk", 2)
		W.handlers.CarryAnswer(mate.player, 1)
		check(h.player:GetAttribute("Carrying") == nil, "not again so soon")
		W.run(B.team.cooldown + 1)
		W.act(h, "mateAsk", 2)
		W.sim:run("answer", function()
			W.handlers.CarryAnswer(mate.player, 1)
		end)
		check(h.player:GetAttribute("Carrying") == 2, "later, yes")
		W.run(B.team.hold + 1)
		check(h.player:GetAttribute("Carrying") == nil, "set down if nobody throws them")
		W.clean("the friend")
		-- the billboard
		check(#W.SignService.signs == 1, "one billboard")
		W.sim:run("blast", function()
			W.S.CombatService.structHook(h, V3.new(40, 45, 0), 10, 2000)
		end)
		check(W.last("BrawlFx", "sign") ~= nil and W.SignService.signs[1].down == true, "it comes off")
		hits = #W.struck
		W.run(1.5)
		check(#W.struck == hits + 1, "and lands on who is under it")
		W.clean("the sign")
		-- an entrance
		W.sim:run("drop", function()
			W.S.ImpactService.entranceHook(h, V3.new(0, 0, 0), 120)
		end)
		check(W.last("BrawlFx", "entrance") ~= nil, "an entrance is seen")
		-- beaten
		mate.lastBlow = { share = 0.5, at = W.sim.now, source = { at = V3.new(20, 3, 0) } }
		W.S.DeathService.Downed:Fire(mate)
		check(mate.player:GetAttribute("Ragdolled") == true, "a beaten hero goes limp")
		local fly = W.last("RagdollFx")
		check(fly ~= nil and fly.u == 2 and fly.vx < -20 and fly.vy > 0, "away from the blow")
		mate.alive = false
		W.run(B.ragdoll.hero.time + 0.3)
		check(mate.player:GetAttribute("Ragdolled") == nil, "and is let up on time")
		W.S.DeathService.PvpDefeat:Fire(mate, h)
		W.run(5)
		check(mate.player:GetAttribute("Ragdolled") == true, "a PvP defeat lasts until the new body")
		mate.alive = true
		W.S.HeroService.Spawned:Fire(mate)
		check(mate.player:GetAttribute("Ragdolled") == nil, "which starts clean")
		W.S.HeroService.Removed:Fire(mate)
		table.remove(W.heroes, 2)
		W.run(1)
		W.clean("the fall")
	end)
end
