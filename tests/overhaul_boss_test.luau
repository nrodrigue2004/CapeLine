-- The boss overhaul (nate 2026-12-25, notes/Duet Overhaul Doc.md 3I): the giant robot's march, its climb, its parts, the
-- cannon, the crawl and the finish from inside; what every other boss gained; the whole game's difficulty curve; and the
-- bot fights that judge each boss (an idle hero, a button masher, one who circles, a decent player).
-- ONLY="Boss overhaul" runs just these; BALANCE_REPORT=1 prints the tables.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local process = require("@lune/process")
	local WorldMap = require("../src/shared/WorldMap")
	local BuildingState = require("../src/shared/BuildingState")
	local TitanMarch = require("../src/shared/TitanMarch")
	local Rng = require("../src/shared/Rng")
	local B = Config.Boss
	local REPORT = process.env.BALANCE_REPORT == "1"
	local world = T.world or WorldMap.build(Config, 202647)

	local function cityMap(): (any, any)
		local book = BuildingState.new(Config.Destruction, world.buildings)
		return TitanMarch.mapOf(Config, world, function(x, z, r)
			return BuildingState.boxesNear(book, x, z, r)
		end, function(x, z)
			return WorldMap.heightAt(world, x, z)
		end),
			book
	end

	test("Boss overhaul: the giant robot's march is made from the map by name, whatever the dice", function()
		local map = cityMap()
		local bt = world.downtown.beacon
		local def = B.bosses.RustjawPrime
		local town = TitanMarch.district(map, def.march.to)
		local seen = {}
		for s = 1, 12 do
			local p = TitanMarch.plan(map, def.march, def.bodyR, bt.x, bt.z, Rng.new(s))
			check(p ~= nil, "seed " .. s .. ": it has a way")
			if not p then
				continue
			end
			seen[p.from] = true
			local a, z = p.points[1], p.points[#p.points]
			if REPORT then
				print(
					string.format(
						"  [march] seed %d: %s -> %s, %d studs, %d points, %d buildings, speed %.1f, plaza %.0f",
						s,
						p.from,
						p.block,
						p.length,
						#p.points,
						p.smashes,
						TitanMarch.speed(def.march, p.length),
						math.sqrt((a[1] - bt.x) ^ 2 + (a[2] - bt.z) ^ 2)
					)
				)
			end
			check(
				math.sqrt((a[1] - bt.x) ^ 2 + (a[2] - bt.z) ^ 2) <= B.schedule.firstNear,
				"near enough for a first boss"
			)
			check(
				z[1] >= town.x0 - 80
					and z[1] <= town.x1 + 80
					and z[2] >= town.z0 - 80
					and z[2] <= town.z1 + 80,
				"it goes to Downtown"
			)
			check(p.block ~= "" and p.block ~= def.march.to, "it reaches a named block: " .. p.block)
			for _, pt in p.points do
				for _, b in map.near(pt[1], pt[2], def.bodyR) do
					local dx = math.max(math.abs(pt[1] - b.x) - b.sx / 2, 0)
					local dz = math.max(math.abs(pt[2] - b.z) - b.sz / 2, 0)
					check(
						not (b.pinned and dx * dx + dz * dz < def.bodyR ^ 2),
						"never through a building that may not break"
					)
				end
				check(not map.wet(pt[1], pt[2]), "never over water")
			end
		end
		local n = 0
		for _ in seen do
			n += 1
		end
		check(n >= 2, "it does not always come the same way (" .. n .. ")")
	end)

	---------------------------------------------------------------------------
	-- The bot fights: who wins against each boss, on the real sim
	---------------------------------------------------------------------------
	local BossSim = require("../src/shared/BossSim")
	local BossMath = require("../src/shared/BossMath")
	local Sim = require("./balance_sim")
	local TT = Config.Titan

	-- what a hero does: up (the share of its time it hits), dodge (the share of the warnings it gets out of), jump (the
	-- waves and low beams it clears), parts (goes for the parts and the openings), dps (0: it only stands there)
	local BOTS = {
		idle = { up = 0, dodge = 0, jump = 0, parts = false },
		masher = { up = 0.95, dodge = 0, jump = 0, parts = false },
		circler = { up = 0.72, dodge = 0.35, jump = 0.15, parts = false },
		decent = { up = 0.8, dodge = 0.75, jump = 0.75, parts = true },
	}
	local function fight(id: string, kinds: { string }, level: number, seed: number?): any
		local def = B.bosses[id]
		local n = #kinds
		local rng = Rng.new((seed or 5) * 131 + n)
		local maxHp = BossMath.maxHp(Config, n, level, 0, id)
		local sim = BossSim.new(Config, id, 0, 0, 0, maxHp, level, 0, Rng.new((seed or 5) + 60))
		sim.crowd, sim.prep = n, 0
		if def.march then
			sim.route = { { 0, 0 }, { 0, 250 }, { 60, 500 }, { 60, 800 } }
			sim.routeAt = 2
			sim.marchSpeed = TitanMarch.speed(def.march, 805)
		end
		sim.finishOn = def.finish ~= nil
		local t = B.schedule.landing + 0.05
		BossSim.step(sim, t, {})
		local t0 = t
		local st, heroes, rows = {}, {}, {}
		for i, k in kinds do
			local dps, hpMax = Sim.typical(Config, level)
			local a = (i - 1) / n * math.pi * 2 + 0.4
			st[i] = {
				bot = BOTS[k],
				kind = k,
				dps = dps,
				hp = hpMax,
				hpMax = hpMax,
				a = a,
				downUntil = 0,
				busy = 0,
				skip = {},
				downs = 0,
			}
			heroes[i] =
				{ id = i, x = math.cos(a) * 24, y = 3, z = math.sin(a) * 24, alive = true, fights = true }
			rows[i] = { level = level, last = nil, near = true }
		end
		local res = { downs = 0, seen = {}, gun = nil, quiet = 0 }
		local lastAct, dt = t, 0.1
		while (sim.state == "fight" or sim.state == "core") and t < sim.endsAt + 5 do
			t += dt
			for i, h in heroes do
				local s = st[i]
				h.alive = t >= s.downUntil
				if h.alive and s.hp <= 0 then
					s.hp = s.hpMax
				end
				if s.kind == "circler" then
					s.a += 20 / 34 * dt
				end
				local r = if s.kind == "circler" then 34 else 24
				if s.kind == "masher" or s.kind == "idle" then
					-- it stands where it stands and only walks after a boss that has left it behind
					local dx, dz = sim.x - h.x, sim.z - h.z
					local d = math.sqrt(dx * dx + dz * dz)
					if d > 40 and h.alive and s.kind == "masher" then
						h.x += dx / d * 20 * dt
						h.z += dz / d * 20 * dt
					end
				else
					h.x, h.z = sim.x + math.cos(s.a) * r, sim.z + math.sin(s.a) * r
				end
				if s.climbUntil then
					h.climb = t < s.climbUntil
					h.grip = s.bot.dodge > 0.5
					h.y = if h.climb then 80 else 3
				end
			end
			BossSim.followCrowd(sim, t, rows)
			BossSim.step(sim, t, heroes)
			for _, ev in BossSim.drain(sim) do
				if ev.k == "warn" or ev.k == "strike" then
					res.quiet = math.max(res.quiet, t - lastAct)
					lastAct = t
				end
				if ev.k == "warn" then
					res.seen[ev.a] = (res.seen[ev.a] or 0) + 1
					for i, h in heroes do
						local s = st[i]
						if
							h.alive
							and rng:chance(if ev.low or ev.shape == "wave" then s.bot.jump else s.bot.dodge)
						then
							s.skip[ev.a] = t + ev.t + 0.4
							if s.kind == "decent" and i % 2 == 1 and not ev.low then
								s.busy = math.max(s.busy, t + math.min(ev.t, 1.2) * 0.6)
							end
						end
					end
				elseif ev.k == "strike" or ev.k == "tick" or ev.k == "shaken" then
					for _, hit in ev.hits or {} do
						local s = st[hit[1]]
						local dodged = s.skip[ev.a] and t <= s.skip[ev.a]
						if ev.wave == true or ev.k == "tick" then
							dodged = rng:chance(if ev.wave == true then s.bot.jump else s.bot.dodge)
						end
						if not dodged and s.hp > 0 then
							s.hp -= hit[2]
							if ev.toss then
								s.hp = math.max(s.hp, 1)
								s.busy = t + ev.toss.time + 1.5
							end
							if s.hp <= 0 then
								s.downUntil = t + 20
								s.downs += 1
								res.downs += 1
								BossSim.knockout(sim, hit[1], level)
							end
						end
					end
				elseif ev.k == "objective" then
					if sim.cfg.objectives.list[ev.idx].id == TT.cannon.part then
						res.gun = TT.cannon.shots
						res.gunAt = t + 3
					end
				elseif ev.k == "core" then
					res.coreAt = t
				end
			end
			if sim.state == "core" then
				for i, h in heroes do
					if h.alive and st[i].bot.up > 0 and t > res.coreAt + 3 and not sim.diver then
						BossSim.dive(sim, i, t)
						res.blowAt = t + TT.finish.rods * TT.finish.perRod * TT.finish.hitGap + 1
					end
				end
				if res.blowAt and t >= res.blowAt then
					BossSim.blow(sim, sim.diver)
				end
				continue
			end
			if sim.state ~= "fight" then
				break
			end
			local body, weak, parts = {}, {}, {}
			for _, tg in BossSim.targets(sim) do
				if tg.objective then
					table.insert(parts, tg)
				elseif not tg.covered then
					table.insert(if tg.weak then weak else body, tg.key)
				end
			end
			for i, h in heroes do
				local s = st[i]
				if h.alive and s.bot.up > 0 and t >= s.busy then
					rows[i].last = t
					local key = if #body > 0 then body[rng:int(1, #body)] else nil
					local open = sim.openUntil ~= nil and t < sim.openUntil
					if s.bot.parts then
						local web = Config.Titan.giants[id]
						if #parts > 0 and (i % 3 == 1 or (def.guard and not sim.exposed)) and not open then
							local ob = sim.objectives[parts[1].objective]
							if web and sim.cfg.objectives.list[ob.idx].at then
								if not (s.climbUntil and t < s.climbUntil) then
									s.climbUntil = t + 14
									s.busy = t + 3 -- hand over hand up to it
								end
								if ob.hp <= ob.maxHp * TT.rip.loose then
									s.busy = t + TT.rip.time
									BossSim.rip(sim, ob.idx, TT.rip.loose, t)
								end
							end
							key = parts[1].key
						elseif def.guard and sim.exposed then
							key = def.guard.key
						elseif #weak > 0 and rng:chance(if open then 0.6 else 0.25) then
							key = weak[rng:int(1, #weak)]
						end
						if res.gun and res.gun > 0 and t >= res.gunAt and i == 1 then
							res.gun -= 1
							res.gunAt = t + TT.cannon.gap
							BossSim.damage(sim, "body", sim.maxHp * TT.cannon.share)
							s.busy = t + TT.cannon.gap
						end
					elseif def.guard and sim.exposed and rng:chance(0.4) then
						key = def.guard.key
					elseif
						#parts > 0
						and (rng:chance(0.3) or (def.guard and not sim.exposed and rng:chance(0.6)))
					then
						key = parts[rng:int(1, #parts)].key
					elseif #weak > 0 and rng:chance(0.12) then
						key = weak[rng:int(1, #weak)]
					end
					if key then
						BossSim.damage(sim, key, s.dps * s.bot.up * dt)
					end
				end
			end
		end
		res.won = sim.state == "dead"
		res.time = t - t0
		res.left = math.max(0, sim.hp / sim.maxHp)
		res.sim = sim
		return res
	end
	local function line(id: string, kinds: { string }, level: number): (string, number, number, number)
		local wins, time, downs, left = 0, 0, 0, 0
		for s = 1, 5 do
			local r = fight(id, kinds, level, s)
			wins += if r.won then 1 else 0
			time += r.time / 5
			downs += r.downs / 5 / #kinds
			left += r.left / 5
		end
		return string.format("%d/5 %3.0fs %.1fd %3.0f%%", wins, time, downs, left * 100), wins, time, left
	end
	local function many(kind: string, n: number): { string }
		return table.create(n, kind)
	end
	if REPORT then
		test("Boss overhaul: the bot fights' table (BALANCE_REPORT=1)", function()
			local ids = table.clone(B.order)
			table.insert(ids, "NullWarFrame")
			print("  won of 5, seconds, downs a hero, boss health left")
			for _, id in ids do
				for _, k in { "masher", "circler", "decent" } do
					print(
						string.format(
							"  [bots] %-16s %-8s L5 %s | L15 %s | L25 %s | L40 %s | x5 %s | x20 %s",
							id,
							k,
							(line(id, { k }, 5)),
							(line(id, { k }, 15)),
							(line(id, { k }, 25)),
							(line(id, { k }, 40)),
							(line(id, many(k, 5), 25)),
							(line(id, many(k, 20), 25))
						)
					)
				end
			end
		end)
	end

	---------------------------------------------------------------------------
	-- The real client: every boss drawn through a whole fight, and the giant robot climbed, torn apart and blown up
	---------------------------------------------------------------------------
	local placePath: string? = T.placePath
	local fs = require("@lune/fs")
	local roblox = require("@lune/roblox")
	local V3, CF = roblox.Vector3, roblox.CFrame
	local placeCopy: any = nil

	-- the client modules on a stand-in screen; the hero's body goes where MoveController.follow says
	local function client(touch: boolean?): any
		local UiSim = require("./uisim")
		if not placeCopy then
			placeCopy = roblox.deserializePlace(fs.readFile(placePath :: string))
		end
		local s = UiSim.new(UiSim.load(placeCopy), {
			name = "PC",
			w = 1280,
			h = 720,
			top = 36,
			left = 0,
			right = 0,
			bottom = 0,
			touch = touch == true,
		})
		s.fakeClock = true
		s.now = 100
		-- (parented first: a module's cache key is its full name)
		s.service("ReplicatedStorage")
		s.service("StarterPlayer")
		s.workspace._props.BulkMoveTo = function(_, parts, cfs)
			for i, p in parts do
				p.CFrame = cfs[i]
			end
		end
		local char = UiSim.newInstance("Model")
		local root = UiSim.newInstance("Part")
		root.Name = "HumanoidRootPart"
		root.CFrame = CF.new(300, 3, 0)
		root.Parent = char
		char.Parent = s.workspace
		s.player.Character = char
		s.camera.CFrame = CF.lookAt(V3.new(0, 60, -200), V3.new(0, 60, 0))
		local C: any = { sim = s, root = root, sent = {}, heard = {} }
		local Net = s:require("Shared.Net")
		Net.send = function(name, ...)
			table.insert(C.sent, { name, ... })
		end
		Net.listen = function(name, f)
			C.heard[name] = f
		end
		local MC = s:require("Client.Controllers.MoveController")
		MC.held = function()
			return false
		end
		MC.follow = function(at, mode)
			C.at, C.mode = at, mode
			return true
		end
		MC.following = function()
			return if C.at then C.mode else nil
		end
		MC.unfollow = function(v)
			if C.at then
				C.at = nil
				C.left = v
				MC.Unfollowed:Fire()
			end
		end
		C.stick = V3.zero
		local IC = s:require("Client.Controllers.InputController")
		IC.moveVector = function()
			return C.stick
		end
		C.MC, C.IC = MC, IC
		C.world = s:require("Client.Controllers.WorldClient")
		C.fx = s:require("Client.Fx.WorldFx")
		C.titan = s:require("Client.Controllers.TitanClient")
		s:run("WorldFx.init", C.fx.init)
		s:run("TitanClient.init", C.titan.init)
		local RS = s.service("RunService")
		function C.frames(seconds: number)
			local dt = 1 / 30
			for _ = 1, math.max(1, math.floor(seconds / dt)) do
				s:renderFrame(dt)
				for _, h in table.clone(RS.Heartbeat.handlers) do
					s:run("Heartbeat", function()
						h(dt)
					end)
				end
				if C.at then
					s:run("follow", function()
						local cf, v = C.at(dt)
						if cf then
							root.CFrame = cf
							root.Position = cf.Position
						else
							MC.unfollow(v)
						end
					end)
				end
			end
		end
		function C.state(st: { [string]: any })
			st.received = s.now
			C.world.boss = st
			s:run("state", function()
				C.world.Changed:Fire("boss")
			end)
		end
		function C.event(ev: { [string]: any })
			s:run("event " .. tostring(ev.k) .. " " .. tostring(ev.a), function()
				C.world.BossAttack:Fire(ev)
			end)
		end
		function C.took(name: string): number
			local n = 0
			for _, x in C.sent do
				n += if x[1] == name then 1 else 0
			end
			return n
		end
		function C.put(p: any)
			root.CFrame = CF.new(p)
			root.Position = p
		end
		return C
	end

	-- a Boss.State and a Boss.Attack as BossService sends them
	local function packet(id: string, sim: any): { [string]: any }
		local obs = {}
		for _, ob in sim.objectives do
			table.insert(obs, if ob.alive then math.ceil(ob.hp / ob.maxHp * 100) else 0)
		end
		return {
			state = if sim.state == "landing" then 2 else 3,
			num = sim.cfg.num,
			id = id,
			x = sim.x,
			y = sim.y,
			z = sim.z,
			yaw = sim.yaw,
			hp = math.ceil(sim.hp),
			max = sim.maxHp,
			phase = sim.phase,
			objectives = obs,
			alt = if sim.alt ~= 0 then sim.alt else nil,
			crawl = if sim.crawling then true else nil,
			core = if sim.state == "core" then true else nil,
			march = if sim.route then 500 else nil,
			block = if sim.route then "Glass Mile" else nil,
			level = 20,
			at = 200,
		}
	end
	local function wire(sim: any, ev: any): any
		local out = table.clone(ev)
		out.hits = nil
		out.num = sim.cfg.num
		return out
	end

	test(
		"Boss overhaul: every boss's whole fight draws on a device with no error (phases, parts, waves, zones)",
		function()
			if not placePath then
				return
			end
			local ids = table.clone(B.order)
			table.insert(ids, "NullWarFrame")
			for _, id in ids do
				local C = client()
				local def = B.bosses[id]
				local maxHp = 60000
				local sim = BossSim.new(Config, id, 0, 0, 0, maxHp, 20, 0, Rng.new(3))
				sim.finishOn = def.finish ~= nil
				C.put(V3.new(40, 3, -60))
				local heroes = {
					{ id = 1, x = 40, y = 3, z = -60, alive = true, fights = true },
					{ id = 2, x = -30, y = 40, z = 50, alive = true, fights = true },
				}
				C.event({ k = "land", num = def.num, x = 0, y = 0, z = 0 })
				C.state(packet(id, sim))
				local seen, t = {}, 0
				while t < 70 and sim.state ~= "dead" do
					t += 0.25
					BossSim.step(sim, t, heroes)
					for _, ev in BossSim.drain(sim) do
						seen[ev.k .. (if ev.k == "warn" then ev.a else "")] = true
						if ev.k ~= "tick" and ev.k ~= "pull" and ev.k ~= "smash" then
							C.event(wire(sim, ev))
						end
					end
					if math.floor(t * 4) % 2 == 0 then
						C.state(packet(id, sim))
					end
					-- down through its phases, a part broken every few seconds
					if t > 8 and sim.state == "fight" then
						BossSim.damage(sim, "body", maxHp / 58 / 4)
						BossSim.damage(sim, "head", maxHp / 58 / 4)
						local n = math.floor(t / 14)
						if n >= 1 and sim.objectives[n] and not def.guard then
							BossSim.damage(sim, "obj" .. n, 1e9)
						end
					end
					if sim.state == "core" and sim.diver == nil then
						BossSim.dive(sim, 1, t)
					elseif sim.state == "core" then
						BossSim.blow(sim, 1)
					end
					C.frames(0.1)
				end
				local n = 0
				for k in seen do
					n += if string.sub(k, 1, 4) == "warn" then 1 else 0
				end
				C.frames(1)
				C.state({ state = 0 })
				C.frames(8)
				check(n >= 4, id .. ": " .. n .. " attacks seen")
				check(
					#C.sim.errors == 0,
					id .. ": " .. (C.sim.errors[1] or "no errors") .. " (" .. #C.sim.errors .. ")"
				)
			end
		end
	)

	test("Boss overhaul: the giant robot stands dark, hunched and 1.4 times its size, then crawls", function()
		if not placePath then
			return
		end
		local C = client()
		local def = B.bosses.RustjawPrime
		local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 60000, 20, 0, Rng.new(3))
		BossSim.step(sim, 6, {})
		C.state(packet("RustjawPrime", sim))
		C.frames(4)
		local m = C.fx.bossModel()
		local dress, top, glow = 0, 0, nil
		for _, p in m:GetChildren() do
			if p.Name == "Dress" then
				dress += 1
				if p:GetAttribute("Role") == "glow" then
					glow = p.Color
				end
			end
			if p.Name == "Head_Hull" then
				top = p.CFrame.Position.Y
			end
		end
		check(dress >= 55, "its dressing is on: " .. dress)
		check(top > 125 and top < 155, "its head towers over the street: " .. math.floor(top))
		check(glow ~= nil and glow.R > 0.9 and glow.B < 0.3, "it glows molten")
		-- its hit spots are where its look is: each target's middle near a piece of its body
		local function spots(what: string)
			for _, t in BossSim.targets(sim) do
				local best = math.huge
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and p.Name ~= "Root" then
						local l = p.CFrame:PointToObjectSpace(V3.new(t.x, t.y, t.z))
						local s = p.Size / 2
						best = math.min(
							best,
							V3.new(
								math.max(math.abs(l.X) - s.X, 0),
								math.max(math.abs(l.Y) - s.Y, 0),
								math.max(math.abs(l.Z) - s.Z, 0)
							).Magnitude
						)
					end
				end
				check(best <= 7, what .. ": " .. t.key .. " is on its body (" .. math.floor(best) .. " off)")
			end
		end
		spots("standing")
		BossSim.damage(sim, "head", sim.maxHp * 0.7)
		C.state(packet("RustjawPrime", sim))
		for _, ev in BossSim.drain(sim) do
			C.event(wire(sim, ev))
		end
		C.frames(4)
		check(sim.crawling, "phase 3: it crawls")
		for _, p in m:GetChildren() do
			if p.Name == "Head_Hull" then
				top = p.CFrame.Position.Y
			end
			check(p:GetAttribute("TitanPart") ~= "armCannon", "its cannon came off with its legs")
		end
		check(top < 90, "its head is down at " .. math.floor(top))
		spots("crawling")
		check(#C.sim.errors == 0, "no errors: " .. (C.sim.errors[1] or ""))
		check(def.height > 100, "big")
	end)

	test(
		"Boss overhaul: a hero climbs the giant robot, holds on, tears a launcher off and fires its cannon back",
		function()
			if not placePath then
				return
			end
			local C = client()
			local s = C.sim
			local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 60000, 20, 0, Rng.new(3))
			BossSim.step(sim, 6, {})
			C.state(packet("RustjawPrime", sim))
			C.frames(3)
			-- on the street at its foot: the prompt, then the grab button
			C.put(V3.new(-20, 4, -28))
			C.frames(0.1)
			local gui = s.player.PlayerGui:FindFirstChild("TitanPrompt")
			check(gui ~= nil and gui.Enabled, "CLIMB shows at its foot")
			C.IC.set("Catch", true)
			C.IC.set("Catch", false)
			check(C.took("TitanClimb") == 1 and C.at ~= nil, "the hero takes hold")
			C.frames(0.5)
			-- the camera behind it looks at its back... the stick up climbs to its shoulders
			C.stick = V3.new(0, 0, -1)
			s.camera.CFrame = CF.lookAt(V3.new(0, 60, -200), V3.new(0, 60, 0))
			C.frames(9)
			local high = C.root.CFrame.Position.Y
			check(high > 105, "up to its shoulders: " .. math.floor(high))
			-- a loose launcher beside it: hold the grab button and it tears
			C.stick = V3.zero
			local web = require("../src/shared/TitanParts").web(Config, "RustjawPrime") :: any
			local st = packet("RustjawPrime", sim)
			st.objectives = { 30, 30, 30, 30 }
			C.state(st)
			local tries = 0
			C.stick = V3.new(-1, 0, -0.4)
			repeat
				tries += 1
				C.frames(0.2)
			until tries > 40
				or string.find(gui:FindFirstChildWhichIsA("TextButton").Text, "TEAR", 1, true) ~= nil
			C.stick = V3.zero
			check(
				string.find(gui:FindFirstChildWhichIsA("TextButton").Text, "TEAR", 1, true) ~= nil,
				"a loose part says so: " .. gui:FindFirstChildWhichIsA("TextButton").Text
			)
			C.IC.set("Catch", true)
			C.frames(1.4)
			C.IC.set("Catch", false)
			check(C.took("TitanRip") >= 1, "the haul asks the server to tear it")
			-- its shake: Down holds on, the server's word flings
			C.event({
				k = "warn",
				a = "Shake",
				shape = "shake",
				num = 1,
				x = 0,
				y = 0,
				z = 0,
				t = 1.5,
				dur = 1.7,
			})
			C.IC.set("Down", true)
			C.frames(0.3)
			check(C.took("TitanGrip") == 1, "HOLD ON is told")
			C.IC.set("Down", false)
			C.frames(0.2)
			s:run("off", function()
				C.heard.TitanOff({ why = "shake", x = 0, y = 40, z = -70, time = 0.8 })
			end)
			check(C.at == nil and C.left.Y > 30 and C.left.Z < 0, "shaken off it flies away from it")
			check(C.took("TitanClimb") == 2, "and the server hears it let go")
			-- the cannon on the street, then on its shoulder
			local g = packet("RustjawPrime", sim)
			g.objectives[3] = 0
			g.gun = { 40, 0, -20, 6, 0 }
			C.put(V3.new(44, 3, -22))
			C.state(g)
			C.frames(0.3)
			check(s.workspace.WorldFx:FindFirstChild("TitanCannon") ~= nil, "the cannon lies in the street")
			C.IC.set("Catch", true)
			C.IC.set("Catch", false)
			check(C.took("TitanGun") == 1, "the grab button picks it up")
			s.player:SetAttribute("TitanGun", 6)
			g.gun[5] = 1
			C.state(g)
			C.frames(0.2)
			C.IC.set("Basic", true)
			C.IC.set("Basic", false)
			C.frames(0.6)
			check(C.took("TitanFire") == 1, "the attack button fires it")
			s:run("shot", function()
				C.heard.TitanShot({ from = V3.new(0, 5, 0), to = V3.new(0, 60, 0), hit = true, u = 1 })
			end)
			s.player:SetAttribute("TitanGun", nil)
			-- thrown across the city: the body flies, then it is the hero's again
			s:run("toss", function()
				C.heard.TitanToss({ x = 240, z = 0, up = 95, time = 2.6, free = 0.6 })
			end)
			local x0 = C.root.CFrame.Position.X
			C.frames(1.2)
			check(C.at ~= nil and C.root.CFrame.Position.X > x0 + 90, "it flies")
			C.frames(0.6)
			check(C.at == nil and C.left.X > 60, "and gets its body back in the air with its speed")
			-- the core: dive in, smash the rods, out of its back
			sim.finishOn = true
			BossSim.damage(sim, "head", 1e9)
			check(sim.state == "core", "at 0 health its core opens")
			C.state(packet("RustjawPrime", sim))
			C.frames(3)
			local at = C.fx.titan().anim
			check(at ~= nil and C.fx.titan().core, "the device knows")
			C.put(V3.new(0, 30, -80))
			C.frames(0.2)
			check(
				gui.Enabled
					and string.find(gui:FindFirstChildWhichIsA("TextButton").Text, "DIVE", 1, true) ~= nil,
				"DIVE IN shows"
			)
			C.IC.set("Catch", true)
			C.IC.set("Catch", false)
			check(C.took("TitanDive") >= 1, "in")
			s:run("inside", function()
				C.heard.TitanInside({ on = true, rods = 3, left = 6, t = 7, x = 0, y = 20, z = -40 })
			end)
			check(s.workspace.WorldFx:FindFirstChild("TitanCore") ~= nil, "the chamber stands")
			for _ = 1, 6 do
				C.IC.set("Basic", true)
				C.IC.set("Basic", false)
				C.frames(0.3)
			end
			check(C.took("TitanBlow") == 6, "six blows: " .. C.took("TitanBlow"))
			s:run("out", function()
				C.heard.TitanInside({ on = false, x = 0, y = 80, z = 120, time = 1.5 })
			end)
			check(s.workspace.WorldFx:FindFirstChild("TitanCore") == nil and C.at ~= nil, "out of its back")
			C.frames(2)
			check(C.at == nil, "and free again")
			check(web ~= nil and #s.errors == 0, "no errors: " .. (s.errors[1] or ""))
		end
	)

	---------------------------------------------------------------------------
	-- The server's side: the real TitanService over the real BossSim, the services round it stood in
	---------------------------------------------------------------------------
	local TitanParts = require("../src/shared/TitanParts")

	local function server(): any
		local luau = require("@lune/luau")
		local W: any =
			{ now = 1000, sent = {}, on = {}, heroes = {}, credits = {}, granted = {}, wrecked = 0 }
		local function signal(): any
			local list = {}
			return {
				Connect = function(_, f)
					table.insert(list, f)
				end,
				Fire = function(_, ...)
					for _, f in list do
						f(...)
					end
				end,
			}
		end
		local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 60000, 20, W.now, Rng.new(3))
		sim.finishOn = true
		sim.route, sim.routeAt, sim.marchSpeed = { { 0, 0 }, { 0, 600 } }, 2, 5
		W.fight = { id = "RustjawPrime", sim = sim, ledger = {} }
		W.sim = sim
		W.Hero = {
			Spawned = signal(),
			Removed = signal(),
			all = function()
				return W.heroes
			end,
			get = function(p)
				return p.hero
			end,
			byId = function(id)
				return W.heroes[id]
			end,
			position = function(h)
				return h.pos
			end,
			damage = function(h, n)
				h.health -= n
				return n
			end,
		}
		W.Boss = {
			Event = signal(),
			live = function()
				return if sim.state == "fight" or sim.state == "core" then W.fight else nil
			end,
			credit = function(_, id, dmg, obj)
				W.credits[id] = (W.credits[id] or 0) + dmg + obj
			end,
			wentDown = function(h)
				W.down = h.id
			end,
		}
		W.Death = { Downed = signal() }
		local mods: { [string]: any } = {
			Config = Config,
			Net = {
				on = function(name, f)
					W.on[name] = f
				end,
				fire = function(name, p, d)
					table.insert(W.sent, { name = name, to = p.UserId, d = d })
				end,
				fireAll = function(name, d)
					table.insert(W.sent, { name = name, d = d })
				end,
			},
			FrameProf = {
				wrap = function(_, f)
					return f
				end,
			},
			BossSim = BossSim,
			TitanParts = TitanParts,
			BossService = W.Boss,
			BuildingService = {
				ray = function()
					return W.wall or math.huge
				end,
				hit = function()
					W.wrecked += 1
				end,
			},
			DeathService = W.Death,
			HeroService = W.Hero,
			MoveGuard = {
				grant = function(h, n)
					W.granted[h.id] = (W.granted[h.id] or 0) + n
				end,
				allow = function(h, n)
					W.granted[h.id] = math.max(W.granted[h.id] or 0, n)
				end,
			},
		}
		local node: any = setmetatable({}, {
			__index = function(_, k)
				if k == "WaitForChild" then
					return function(self, name)
						return if name == "Shared" then self else { name = name }
					end
				end
				return { name = k }
			end,
		})
		local beat = signal()
		local env = {
			game = {
				GetService = function(_, name)
					if name == "RunService" then
						return { Heartbeat = beat }
					elseif name == "Players" then
						return { PlayerRemoving = signal() }
					end
					return node
				end,
			},
			script = { Parent = node },
			require = function(x)
				return mods[x.name]
			end,
			os = {
				clock = function()
					return W.now
				end,
			},
			Vector3 = V3,
			CFrame = CF,
		}
		local fn = luau.load(
			fs.readFile("src/server/Services/TitanService.luau"),
			{ debugName = "TitanService", environment = env }
		)
		W.titan = fn()
		W.titan.init()
		function W.hero(id: number, x: number, y: number, z: number): any
			local attrs = {}
			local p: any = {
				UserId = id,
				attrs = attrs,
				SetAttribute = function(_, k, v)
					attrs[k] = v
				end,
			}
			local h = {
				id = id,
				player = p,
				pos = V3.new(x, y, z),
				alive = true,
				downed = false,
				health = 2000,
				maxHealth = 2000,
			}
			p.hero = h
			W.heroes[id] = h
			return h
		end
		function W.step(seconds: number)
			for _ = 1, math.max(1, math.floor(seconds / 0.1 + 0.5)) do
				W.now += 0.1
				local list = {}
				for _, h in W.heroes do
					local climb, grip = W.Boss.climbInfo(h.id)
					table.insert(list, {
						id = h.id,
						x = h.pos.X,
						y = h.pos.Y,
						z = h.pos.Z,
						alive = h.alive and not h.downed,
						climb = climb,
						grip = grip,
						fights = true,
					})
				end
				BossSim.step(sim, W.now, list)
				for _, ev in BossSim.drain(sim) do
					W.Boss.Event:Fire(W.fight, ev)
				end
				beat:Fire(0.21)
			end
		end
		function W.got(name: string): any
			for i = #W.sent, 1, -1 do
				if W.sent[i].name == name then
					return W.sent[i].d
				end
			end
			return nil
		end
		W.step(6)
		return W
	end

	test("Boss overhaul: a pad climbs with B, and X hits, tears or picks up but never two at once", function()
		if not placePath then
			return
		end
		local C = client()
		local s = C.sim
		local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 60000, 20, 0, Rng.new(3))
		BossSim.step(sim, 6, {})
		C.state(packet("RustjawPrime", sim))
		C.frames(3)
		C.put(V3.new(-20, 4, -28))
		C.IC.device = "gamepad"
		C.frames(0.2)
		local Combat = s:require("Client.Controllers.CombatClient")
		local prompt = s.player.PlayerGui:FindFirstChild("TitanPrompt")
		check(prompt ~= nil and prompt.Enabled, "CLIMB shows on a pad")
		check(not Combat.blocked(), "Skill 1 still hits beside its legs")
		C.IC.set("Catch", true)
		C.IC.set("Catch", false)
		check(C.took("TitanClimb") == 0, "X does not climb")
		C.IC.set("Down", true)
		C.IC.set("Down", false)
		check(C.took("TitanClimb") == 1 and C.at ~= nil, "B does")
		-- the cannon on the street: X picks it up and casts nothing
		C.MC.unfollow(V3.zero)
		local g = packet("RustjawPrime", sim)
		g.objectives[3] = 0
		g.gun = { 90, 0, -80, 6, 0 }
		C.put(V3.new(94, 3, -82))
		C.state(g)
		C.frames(1)
		check(Combat.blocked(), "X casts nothing by the cannon")
		C.IC.set("Catch", true)
		C.IC.set("Catch", false)
		check(C.took("TitanGun") == 1, "and picks it up")
	end)

	test("Boss overhaul: the server decides who climbs, tears and is flung off", function()
		local W = server()
		local sim = W.sim
		sim.nextAttack = math.huge -- (its own attacks wait: the climb is tested alone)
		local a, far = W.hero(1, 0, 70, 22), W.hero(2, 300, 5, 0)
		W.on.TitanClimb(far.player, 1)
		check(not W.Boss.climbInfo(2), "nobody climbs from across the street")
		W.on.TitanClimb(a.player, 1)
		check(W.Boss.climbInfo(1) == true and a.player.attrs.OnTitan == true, "beside its body: climbing")
		check((W.granted[1] or 0) >= TT.climb.cap, "and the move guard knows")
		-- only a loose part, only beside it, only as fast as a haul takes
		local x, y, z = BossSim.objectivePos(sim, sim.objectives[1])
		a.pos = V3.new(x, y + 4, z + 6)
		W.on.TitanRip(a.player, 1)
		check(sim.objectives[1].alive, "a sound launcher does not come off by hand")
		sim.objectives[1].hp = sim.objectives[1].maxHp * 0.3
		W.on.TitanRip(far.player, 1)
		check(sim.objectives[1].alive, "nor for a hero across the street")
		W.on.TitanRip(a.player, 1)
		check(sim.objectives[1].alive, "nor twice within one haul")
		W.step(1.2)
		x, y, z = BossSim.objectivePos(sim, sim.objectives[1])
		a.pos = V3.new(x, y + 4, z + 6)
		W.on.TitanRip(a.player, 1)
		check(not sim.objectives[1].alive, "loose, beside it, the haul done: it comes off")
		check((W.credits[1] or 0) > 0, "and counts for whoever tore it")
		-- the shake: holding on stays, letting go is flung, never into a Downed
		local b = W.hero(3, sim.x, sim.y + 70, sim.z + 22)
		W.on.TitanClimb(b.player, 1)
		W.on.TitanGrip(b.player, 1)
		a.health = 260
		sim.shakeUntil, sim.shakeNext = W.now + 1, W.now
		W.step(0.5)
		check(W.Boss.climbInfo(3) == true, "whoever holds on stays on")
		check(not W.Boss.climbInfo(1) and W.got("TitanOff") ~= nil, "whoever does not is flung off")
		check(a.health >= a.maxHealth * 0.12 - 1, "never to a Downed by the fling: " .. a.health)
		-- walking off it, or going down, ends the climb
		b.pos = V3.new(500, 0, 0)
		W.step(0.3)
		check(not W.Boss.climbInfo(3), "a hero far from its body is not climbing")
	end)

	test("Boss overhaul: the torn-off cannon has one holder, six shots, and never strands", function()
		local W = server()
		local sim = W.sim
		sim.nextAttack = math.huge
		BossSim.damage(sim, "obj3", 1e9)
		W.step(0.2)
		local out: any = {}
		W.Boss.extra(W.fight, out)
		check(out.gun ~= nil and out.gun[4] == TT.cannon.shots, "it lies in the street")
		local a = W.hero(1, out.gun[1] + 3, 3, out.gun[3])
		local b = W.hero(2, out.gun[1] - 3, 3, out.gun[3])
		W.on.TitanGun(a.player, 1)
		W.on.TitanGun(b.player, 1)
		check(
			a.player.attrs.TitanGun == TT.cannon.shots and b.player.attrs.TitanGun == nil,
			"the first one has it"
		)
		W.step(0.6)
		local hp = sim.hp
		W.on.TitanFire(a.player, V3.new(sim.x, sim.y + 90, sim.z))
		check(sim.hp <= hp - sim.maxHp * TT.cannon.share * 0.99, "a shot at it takes its share")
		W.on.TitanFire(a.player, V3.new(sim.x, sim.y + 90, sim.z))
		check(a.player.attrs.TitanGun == TT.cannon.shots - 1, "not twice in one beat")
		W.wall = 10
		W.step(1.2)
		hp = sim.hp
		W.on.TitanFire(a.player, V3.new(sim.x, sim.y + 90, sim.z + 1))
		check(sim.hp == hp and W.wrecked >= 1, "a building in the way takes it")
		W.wall = nil
		-- its holder goes down: the next one takes it
		a.downed = true
		W.Death.Downed:Fire(a)
		W.step(0.3)
		b.pos = V3.new(a.pos.X, 3, a.pos.Z)
		W.on.TitanGun(b.player, 1)
		check(b.player.attrs.TitanGun == TT.cannon.shots - 2, "the next hero picks up what is left")
		for _ = 1, 8 do
			W.step(1.2)
			W.on.TitanFire(b.player, V3.new(sim.x, sim.y + 90, sim.z))
		end
		W.Boss.extra(W.fight, out)
		out = {}
		W.Boss.extra(W.fight, out)
		check(out.gun == nil and b.player.attrs.TitanGun == nil, "empty: it is gone from the shoulder")
	end)

	test("Boss overhaul: the finish from inside: one diver, six blows, and nobody is ever stuck", function()
		local function open(): any
			local W = server()
			W.sim.nextAttack = math.huge
			BossSim.damage(W.sim, "head", 1e9)
			W.step(0.2)
			check(W.sim.state == "core", "its health gone, the core opens")
			return W
		end
		local W = open()
		local cx, cy, cz = W.titan.corePos(W.sim)
		local a, b = W.hero(1, cx, cy, cz - 8), W.hero(2, cx + 5, cy, cz - 8)
		W.on.TitanDive(a.player)
		W.on.TitanDive(b.player)
		check(W.sim.diver == 1 and a.player.attrs.InTitan and not b.player.attrs.InTitan, "one goes in")
		for _ = 1, TT.finish.rods * TT.finish.perRod do
			W.on.TitanBlow(b.player) -- (not theirs)
			W.on.TitanBlow(a.player)
			W.on.TitanBlow(a.player) -- (too soon)
			W.step(0.3)
		end
		check(W.sim.state == "dead", "the rods broken, it blows up")
		local out = W.got("TitanInside")
		check(
			out ~= nil and out.on == false and out.y >= 60 and a.player.attrs.InTitan == nil,
			"out of its back"
		)
		-- the diver leaves: the way in is open again
		W = open()
		cx, cy, cz = W.titan.corePos(W.sim)
		a = W.hero(1, cx, cy, cz - 8)
		W.on.TitanDive(a.player)
		W.heroes[1] = nil
		W.Hero.Removed:Fire(a)
		W.step(0.4)
		check(W.sim.state == "dead" or W.sim.diver == nil, "a diver who left holds nobody up")
		W.hero(4, cx, cy, cz - 8)
		W.step(W.sim.cfg.finish.window + 1)
		check(W.sim.state == "dead", "and it melts down by itself in the end")
		-- the diver does nothing: out of time, it blows with them blown out of it
		W = open()
		cx, cy, cz = W.titan.corePos(W.sim)
		a = W.hero(1, cx, cy, cz - 8)
		W.on.TitanDive(a.player)
		W.step(W.sim.cfg.finish.inside + W.sim.cfg.finish.window + 1)
		check(W.sim.state == "dead" and a.player.attrs.InTitan == nil, "an idle diver is not stuck in there")
	end)

	test("Boss overhaul: every giant's hold lines are whole, on its body, and climb by any stick", function()
		local BossPose = require("../src/shared/BossPose")
		for id, g in TT.giants do
			local web = TitanParts.web(Config, id) :: any
			check(web ~= nil and TitanParts.whole(web), id .. ": one web, no island")
			check(TitanParts.whole(web, true), id .. ": and still one once it crawls")
			local def = B.bosses[id]
			check((def.grow or 1) == g.grow, id .. ": as big as it is drawn")
			local segs: { [string]: boolean } = {}
			for _, r in Config.BossArt[id].rig do
				segs[r.name] = true
			end
			local parts: { [string]: boolean } = {}
			for _, h in web.holds do
				check(segs[h.seg] == true, id .. " " .. h.id .. " rides on a segment it has: " .. h.seg)
				if h.part then
					parts[h.part] = true
				end
			end
			for _, row in def.objectives.list do
				if row.takes then
					check(parts[row.id] == true, id .. ": a hold beside its " .. row.id)
					local best = math.huge
					for _, h in web.holds do
						if h.part == row.id then
							best = math.min(best, TitanParts.partDist(row.at, 1, h.at[1], h.at[2], h.at[3]))
						end
					end
					check(best <= TT.rip.reach, id .. " " .. row.id .. " can be reached from it: " .. best)
				end
			end
			-- a hero anywhere on it, the camera behind them: with eight ways to push the stick every hold can be got to
			local place = TitanParts.rest(web)
			local seen, list = {}, { web.order[1] }
			seen[web.order[1]] = true
			while #list > 0 do
				local at = table.remove(list) :: string
				local h = web.holds[at]
				local out = V3.new(h.at[1], 0, h.at[3])
				out = if out.Magnitude > 0.1 then out.Unit else V3.new(0, 0, -1)
				local cam = CF.lookAt(out * 60 + V3.new(0, h.at[2] + 8, 0), V3.new(0, h.at[2], 0))
				for k = 0, 7 do
					local a = k / 8 * math.pi * 2
					local c = { a = at, b = h.links[1], t = 0 }
					TitanParts.step(web, c, math.cos(a), math.sin(a), 400, place, function(x, y, z)
						local d = cam:VectorToObjectSpace(V3.new(x, y, z))
						return d.X, d.Y
					end, TT.climb.turn)
					for _, n in { c.a, c.b } do
						if not seen[n] and (n == c.a or c.t > 0) then
							seen[n] = true
							table.insert(list, n)
						end
					end
					-- one link at a time too (a long push can run past a hold)
					local c2 = { a = at, b = h.links[1], t = 0 }
					TitanParts.step(web, c2, math.cos(a), math.sin(a), 6, place, function(x, y, z)
						local d = cam:VectorToObjectSpace(V3.new(x, y, z))
						return d.X, d.Y
					end, TT.climb.turn)
					if c2.t > 0 and not seen[c2.b] then
						seen[c2.b] = true
						table.insert(list, c2.b)
					end
				end
			end
			for _, n in web.order do
				check(seen[n] == true, id .. ": the stick gets a climber to " .. n)
			end
		end
		-- as it stands hunched and swings, a climber's real place stays within what the server allows
		local set = BossPose.SETS.RustjawPrime
		check(
			set.clips.hunch ~= nil and set.clips.crawl ~= nil and set.clips.crawlWalk ~= nil,
			"it stands hunched, and crawls"
		)
	end)

	test(
		"Boss overhaul: each part takes its attack away for good, and the chest plate covers the core",
		function()
			for _, id in B.order do
				local def = B.bosses[id]
				local owned: { [string]: { number } } = {}
				for i, row in def.objectives.list do
					if row.takes then
						owned[row.takes] = owned[row.takes] or {}
						table.insert(owned[row.takes], i)
					end
				end
				for atk, idx in owned do
					local sim = BossSim.new(Config, id, 0, 0, 0, 1e6, 20, 0, Rng.new(7))
					BossSim.step(sim, 6, {})
					check(BossSim.attackOn(sim, atk), id .. " has its " .. atk)
					for n, i in idx do
						BossSim.damage(sim, "obj" .. i, 1e9)
						check(
							BossSim.attackOn(sim, atk) == (n < #idx),
							id .. " " .. atk .. ": gone with the last part that makes it"
						)
					end
					local hero = { id = 1, x = 30, y = 3, z = 0, alive = true, fights = true }
					BossSim.damage(sim, "body", sim.maxHp * 0.4)
					for k = 1, 900 do
						BossSim.step(sim, 7 + k * 0.1, { hero })
						for _, ev in BossSim.drain(sim) do
							check(
								not (ev.k == "warn" and ev.a == atk),
								id .. " never uses " .. atk .. " again"
							)
						end
					end
				end
			end
			local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 1e6, 20, 0, Rng.new(7))
			BossSim.step(sim, 6, {})
			local function core(): boolean
				for _, t in BossSim.targets(sim) do
					if t.key == "core" then
						return true
					end
				end
				return false
			end
			check(not core(), "the plate covers the core")
			BossSim.damage(sim, "obj4", 1e9)
			check(core(), "the plate off, the core can be hit")
		end
	)

	test("Boss overhaul: the march is a real loss at its end, never a stuck one", function()
		local sim = BossSim.new(Config, "RustjawPrime", 0, 0, 0, 1e6, 20, 0, Rng.new(7))
		sim.route, sim.routeAt, sim.marchSpeed, sim.marchLeft =
			{ { 0, 0 }, { 0, 200 }, { 80, 420 } }, 2, 8, 440
		local t, breach, back = 0, nil, false
		while t < 300 and not back do
			t += 0.1
			BossSim.step(
				sim,
				t,
				{ { id = 1, x = sim.x + 40, y = 3, z = sim.z, alive = true, fights = true } }
			)
			for _, ev in BossSim.drain(sim) do
				breach = breach or (ev.k == "breach" and ev) or nil
			end
			back = sim.state == "retreat"
		end
		check(
			breach ~= nil and math.abs(breach.x - 80) < 30 and math.abs(breach.z - 420) < 30,
			"it reaches its block"
		)
		check(back and sim.state == "retreat", "and the fight ends there")
		-- on the city's own streets nobody stopping it takes it there inside the time it has
		local M = B.bosses.RustjawPrime.march
		check(M.time + B.schedule.landing < B.schedule.lifespan, "well before its time runs out")
	end)

	test("Boss overhaul: an idle or a button mashing hero loses, a decent one wins", function()
		local ids = table.clone(B.order)
		for _, id in ids do
			for _, level in { 5, 15, 25 } do
				local _, wins = line(id, { "masher" }, level)
				check(
					wins <= 1,
					string.format("%s level %d: a masher alone loses (%d of 5 won)", id, level, wins)
				)
				local r = fight(id, { "idle" }, level, 2)
				check(not r.won, id .. ": an idle hero does not win")
			end
			local _, wins, time = line(id, { "decent" }, 15)
			check(wins >= 4, string.format("%s: a decent hero alone wins (%d of 5)", id, wins))
			check(time >= 60 and time <= 150, string.format("%s: in a boss fight's time (%d s)", id, time))
			local _, w5, t5 = line(id, { "decent", "circler", "decent", "circler", "masher" }, 25)
			check(
				w5 >= 4 and t5 >= 45 and t5 <= 130,
				string.format("%s: a mixed five wins (%d of 5, %d s)", id, w5, t5)
			)
		end
	end)

	---------------------------------------------------------------------------
	-- The redesigned robot's meshes, and the difficulty curve
	---------------------------------------------------------------------------
	test(
		"Boss overhaul: the redesigned meshes fit the same rig and hit spots, and are used only when all are in",
		function()
			local old, new = Config.BossArt.RustjawPrime, Config.BossArt4.RustjawPrime
			check(
				new ~= nil and new.triangles <= 16000,
				"within the budget: " .. tostring(new and new.triangles)
			)
			check(
				Config.BossArt.RustjawPrime.set == nil,
				"it does not replace the shipped meshes in Config.BossArt"
			)
			check(#new.rig == #old.rig, "the same rig")
			for i, r in old.rig do
				local q = new.rig[i]
				check(q.name == r.name and q.parent == r.parent, r.name .. " hangs where it did")
				for k = 1, 3 do
					check(math.abs(q.pivot[k] - r.pivot[k]) < 0.01, r.name .. " turns about the same pivot")
				end
			end
			for _, t in B.bosses.RustjawPrime.targets do
				if t.weak then
					local w = new.weak[t.id]
					check(
						w ~= nil
							and math.sqrt(
									(w[1] - t.at[1]) ^ 2 + (w[2] - t.at[2]) ^ 2 + (w[3] - t.at[3]) ^ 2
								)
								<= t.r,
						t.id .. "'s lamp burns inside its hit spot"
					)
				end
			end
			local comes = {}
			for _, row in new.pieces do
				comes[row.part or ""] = true
			end
			check(
				comes.armCannon and comes.chestPlate,
				"its cannon and its chest plate are pieces of their own"
			)
			if not placePath then
				return
			end
			local UiSim = require("./uisim")
			local C = client()
			local art = C.sim.service("ReplicatedStorage"):FindFirstChild("Art")
			check(
				art:FindFirstChild("Bosses4") == nil,
				"not imported yet: the shipped meshes stand in (checked above)"
			)
			local set = UiSim.newInstance("Folder")
			set.Name = "Bosses4"
			local all = {}
			for _, group in { new.pieces, new.objective } do
				for name in group do
					local p = UiSim.newInstance("MeshPart")
					p.Name = "RustjawPrime_" .. name
					p.CFrame = CF.new()
					table.insert(all, p)
					p.Parent = set
				end
			end
			set.Parent = art
			local function pieces(): (number, number)
				local sh = C.fx._build("RustjawPrime", { x = 0, y = 0, z = 0, yaw = 0, state = 3 })
				local dress, hull = 0, 0
				for _, p in sh.model:GetChildren() do
					dress += if p.Name == "Dress" then 1 else 0
					hull += if p.Name == "ChestPlate" or p.Name == "ArmCannon" then 1 else 0
				end
				return dress, hull
			end
			local dress, hull = pieces()
			check(dress == 0 and hull == 2, "all of it in: the new meshes, no dressing over them")
			all[1].Parent = nil
			dress, hull = pieces()
			check(dress > 40 and hull == 0, "one missing: all of the shipped look")
			check(#C.sim.errors == 0, "no errors: " .. (C.sim.errors[1] or ""))
		end
	)

	test(
		"Boss overhaul: the difficulty curve starts after the first levels and never touches ordinary robots",
		function()
			local DifficultyRules = require("../src/shared/DifficultyRules")
			local EnemyVariety = require("../src/shared/EnemyVariety")
			local Formulas = require("../src/shared/Formulas")
			local D = Config.Difficulty
			local E = Config.Enemies
			for level = 1, 3 do
				check(
					DifficultyRules.share(Config, level) == 0,
					"level " .. level .. " is as welcoming as it was"
				)
				for _, kind in E.order do
					check(
						DifficultyRules.of(Config, E[kind], level) == nil,
						kind .. " unchanged at " .. level
					)
				end
				local g, h = DifficultyRules.script(Config, level)
				check(g == 1 and h == 1, "nor the first missions' bosses")
			end
			local was = 0
			for level = 4, 40 do
				local s = DifficultyRules.share(Config, level)
				check(s >= was and s <= 1, "it only rises, to 1")
				was = s
			end
			check(was == 1 and DifficultyRules.share(Config, D.full) == 1, "full from level " .. D.full)
			-- grunts keep their health and their hits (another change makes them fly in one or two): only their pace moves
			for _, kind in { "SparkDrone", "BurglarBot", "SneakBot", "Swarmer", "WindupToy" } do
				local m = DifficultyRules.of(Config, E[kind], 30) :: any
				check(m.hp == 1 and m.dmg == 1 and m.pace > 1, kind .. ": a grunt")
			end
			for kind, class in
				{
					BruteBot = "special",
					Sniper = "special",
					NullSentinel = "elite",
					Captain = "elite",
					Bulwark = "boss",
					CaptainBrine = "boss",
					EvilTwin = "boss",
				}
			do
				check(DifficultyRules.classOf(Config, E[kind]) == class, kind .. " is " .. class)
				local m = DifficultyRules.of(Config, E[kind], 30) :: any
				check(
					m.dmg > 1 and m.pace > 1 and m.hp >= 1 and m.hp <= 1.25,
					kind .. " is a bit harder, no sponge"
				)
			end
			check(
				Formulas.enemyHealth(Config, "NullSentinel", 30)
					> E.NullSentinel.hp * Formulas.robotScale(Config, 30),
				"an elite's health is on the curve"
			)
			-- a wait set this tick is shortened, one that was there is left alone
			check(math.abs(DifficultyRules.sooner(1.25, 10, 10, 15) - 14) < 1e-9, "5 s becomes 4")
			check(DifficultyRules.sooner(1.25, 10, 15, 15) == 15, "an old wait is kept")
			check(DifficultyRules.sooner(1.25, 10, 5, math.huge) == math.huge, "never is never")
			-- more mixed squads, from the same rules
			local function specials(level: number): number
				local rng, n = Rng.new(5), 0
				for _ = 1, 400 do
					for _, row in
						EnemyVariety.squad(Config, { { kind = "BurglarBot", n = 5 } }, level, function()
							return rng:next()
						end)
					do
						n += if row.kind ~= "BurglarBot" then row.n else 0
					end
				end
				return n
			end
			D.on = false
			local before = specials(20)
			D.on = true
			local after = specials(20)
			check(after > before * 1.1, string.format("squads are more mixed (%d, %d)", before, after))
			-- one switch puts the old game back
			D.on = false
			check(
				DifficultyRules.of(Config, E.Captain, 30) == nil and DifficultyRules.share(Config, 40) == 0,
				"off is off"
			)
			D.on = true
		end
	)

	-- The real BossService (its march planned on the real city), every service round it stood in: a fight from the
	-- landing to the block it reaches, and one it wins by knockouts
	test(
		"Boss overhaul: the live service lands the march, sends it, counts knockouts and loses the block",
		function()
			local luau = require("@lune/luau")
			local function boot(pickIndex: number): any
				local W: any = { now = 5000, sent = {}, hits = 0, deferred = {}, heroes = {} }
				local function quiet(): any
					return setmetatable({}, {
						__index = function()
							return function() end
						end,
					})
				end
				local beat
				local players = {}
				local stubs: { [string]: any } = {
					Net = {
						fire = function(name, p, d)
							table.insert(W.sent, { name = name, to = p, d = d })
						end,
						fireAll = function() end,
					},
					FrameProf = {
						wrap = function(_, f)
							return f
						end,
					},
					CityBuilder = {
						world = world,
						seed = function()
							return 202647
						end,
					},
					BuildingService = {
						book = BuildingState.new(Config.Destruction, world.buildings),
						hit = function()
							W.hits += 1
						end,
						street = function() end,
						smash = function(id, at, dmg, r)
							W.smashed = (W.smashed or 0) + 1
							BuildingState.blast(
								Config.Destruction,
								W.book,
								id,
								at.X,
								at.Y,
								at.Z,
								r,
								dmg,
								W.now
							)
						end,
					},
					EnemyService = {
						target = function(id)
							return W.targets and W.targets[id]
						end,
						addTarget = function(t)
							W.targets = W.targets or {}
							table.insert(W.targets, t)
							return #W.targets
						end,
						removeTarget = function(id)
							W.targets[id] = nil
						end,
						soloKey = function()
							return nil
						end,
					},
					HeroService = {
						all = function()
							return W.heroes
						end,
						get = function(p)
							return p.hero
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
							return h.pos
						end,
						statLevel = function(h)
							return h.level
						end,
						damage = function(h, n)
							h.health -= n
							return n
						end,
						cc = function() end,
						Supported = quiet(),
					},
					DataService = {
						get = function()
							return nil
						end,
						Loaded = quiet(),
					},
					IncidentService = { Cleared = quiet(), Rescued = quiet(), prep = false },
					EconomyService = {
						friendsHere = function()
							return {}
						end,
					},
				}
				W.book = stubs.BuildingService.book
				local node: any
				node = setmetatable({}, {
					__index = function(_, k)
						if k == "WaitForChild" then
							return function(_, name)
								return if name == "Shared" or name == "Util" then node else { name = name }
							end
						end
						return { name = k }
					end,
				})
				local real: { [string]: any } = {}
				for _, n in
					{
						"SendGate",
						"Rng",
						"BossMath",
						"BossSim",
						"TitanMarch",
						"GearMath",
						"ZoneLevel",
						"Progress",
						"ProfileSchema",
						"IncidentSpots",
						"WorldMap",
						"BuildingState",
						"ImpactRules",
					}
				do
					real[n] = (require :: any)("../src/shared/" .. n)
				end
				real.Signal = {
					new = function()
						local list = {}
						return {
							Connect = function(_, f)
								table.insert(list, f)
							end,
							Fire = function(_, ...)
								for _, f in list do
									f(...)
								end
							end,
						}
					end,
				}
				local env = {
					game = {
						GetService = function(_, name)
							if name == "RunService" then
								return {
									Heartbeat = {
										Connect = function(_, f)
											beat = f
										end,
									},
								}
							elseif name == "Players" then
								return {
									GetPlayers = function()
										return players
									end,
									PlayerRemoving = quiet(),
								}
							end
							return node
						end,
					},
					script = { Parent = node },
					require = function(x)
						return if x.name == "Config" then Config else stubs[x.name] or real[x.name] or quiet()
					end,
					os = {
						clock = function()
							return W.now
						end,
						time = os.time,
					},
					task = {
						defer = function(f)
							table.insert(W.deferred, f)
						end,
						spawn = function(f)
							f()
						end,
						delay = function() end,
						wait = function() end,
					},
					warn = function(m)
						W.warned = m
					end,
					Vector3 = V3,
					CFrame = CF,
					typeof = typeof,
				}
				W.svc = luau.load(
					fs.readFile("src/server/Services/BossService.luau"),
					{ debugName = "BossService", environment = env }
				)()
				W.svc.init()
				for _, f in W.deferred do
					f()
				end
				function W.hero(id: number, x: number, y: number, z: number): any
					local p: any = {
						UserId = id,
						Parent = true,
						DisplayName = "Hero",
						GetAttribute = function()
							return nil
						end,
					}
					local h = {
						id = id,
						player = p,
						pos = V3.new(x, y, z),
						alive = true,
						loaded = true,
						health = 1e6,
						maxHealth = 1e6,
						level = 20,
					}
					p.hero = h
					table.insert(players, p)
					table.insert(W.heroes, h)
					return h
				end
				function W.run(seconds: number, each: (() -> ())?)
					for _ = 1, math.floor(seconds / 0.1 + 0.5) do
						W.now += 0.1
						if each then
							each()
						end
						beat(0.11)
					end
				end
				function W.last(name: string, k: string?): any
					for i = #W.sent, 1, -1 do
						local x = W.sent[i]
						if x.name == name and (k == nil or x.d.k == k) then
							return x.d
						end
					end
					return nil
				end
				W.svc.startPick(pickIndex)
				return W
			end
			local index = table.find(B.order, "RustjawPrime") :: number
			local W = boot(index)
			local h = W.hero(1, 0, 3, 0)
			W.run(10)
			local f = W.svc.live()
			check(W.warned == nil, "no warning: " .. tostring(W.warned))
			check(f ~= nil and f.plan ~= nil and f.sim.route ~= nil, "it lands at the start of its march")
			local st = W.last("BossState")
			check(
				st.march ~= nil and st.block == f.plan.block,
				"the packet says how far from which block: " .. tostring(st.block)
			)
			check(st.stand ~= nil and st.stand >= 2, "and the knockouts left")
			local first = st.march
			W.run(60, function()
				h.pos = V3.new(f.sim.x + 60, f.sim.y + 3, f.sim.z)
			end)
			st = W.last("BossState")
			check(st.march < first - 100, string.format("it marches (%d to %d studs)", first, st.march))
			check(
				W.last("BossAttack", "warn") ~= nil and W.last("BossAttack", "strike") ~= nil,
				"and fights on the way"
			)
			check(W.warned == nil, "no warning: " .. tostring(W.warned))
			W.run(330, function()
				h.pos = V3.new(f.sim.x + 60, f.sim.y + 3, f.sim.z)
			end)
			local b = W.last("BossAttack", "breach")
			check(b ~= nil and b.block == f.plan.block, "nobody stops it: it reaches the block")
			check(W.hits > 8 and W.svc.live() == nil, "wrecks it, and the fight is over")
			check((W.smashed or 0) > 0, "and it smashed its way through the city: " .. tostring(W.smashed))
			W.run(60)
			check(W.svc.status() == "waiting", "the next boss comes as always")
			-- too many knockouts: it wins
			W = boot(index)
			h = W.hero(1, 0, 3, 0)
			W.run(10)
			f = W.svc.live()
			h.pos = V3.new(f.sim.x + 30, f.sim.y + 3, f.sim.z)
			W.svc.credit(f, 1, 100, 0)
			for _ = 1, 40 do
				W.svc.wentDown(h)
			end
			W.run(0.5)
			local r = W.last("BossAttack", "retreat")
			check(r ~= nil and r.beaten == true and W.svc.live() == nil, "too many knockouts and it wins")
			-- every other boss goes through the same service
			for i, id in B.order do
				if id ~= "RustjawPrime" then
					W = boot(i)
					h = W.hero(1, 0, 3, 0)
					W.run(10)
					f = W.svc.live()
					check(f ~= nil and f.id == id, id .. " lands")
					if f then
						W.run(40, function()
							h.pos = V3.new(f.sim.x + 30, f.sim.y + 3, f.sim.z)
						end)
						check(
							W.last("BossAttack", "strike") ~= nil and W.warned == nil,
							id .. " fights: " .. tostring(W.warned)
						)
					end
				end
			end
		end
	)

	test(
		"Boss overhaul: a mission boss's moves have an aftermath from phase 2, with time to get out, never in the prologue",
		function()
			local FakeBoss = require("../src/shared/FakeBoss")
			local function run(K: any, chain: boolean?, frac: number): any
				local st = FakeBoss.new(Config, 0, K)
				st.chain = chain
				local seen, t, bad = {}, 0, 0
				local boss, hero = { 0, 0 }, { 30, 0 }
				while t < 90 do
					t += 0.1
					for _, ev in FakeBoss.step(Config, st, t, frac, boss[1], boss[2], hero[1], hero[2], 0.4) do
						local a = ev.attack
						if ev.kind == "warn" then
							seen[a.id] = (seen[a.id] or 0) + 1
							if a.after and a.warn < 1 then
								bad += 1
							end
							if a.after and a.id == "FloorBreak" then
								-- the boss is stuck at its lane's end: a hero at its far side is out of the break
								for _, p in a.points do
									if (p[1] - 36) ^ 2 + p[2] ^ 2 < (a.r + 3) ^ 2 then
										bad += 1
									end
								end
							end
						end
					end
				end
				return seen, bad
			end
			for name, K in Config.Story.bossScripts do
				local calm = run(K, nil, 0.5)
				check(calm.FloorBreak == nil and calm.GroundBurst == nil, name .. ": quiet without the curve")
				local one = run(K, true, 1)
				check(one.FloorBreak == nil and one.GroundBurst == nil, name .. ": phase 1 stays as it was")
				local two, bad = run(K, true, K.phases[2] + 0.02)
				local three, bad3 = run(K, true, 0.02)
				check(bad + bad3 == 0, name .. ": a second or more to get out, and the opening stays safe")
				check(
					(two.FloorBreak or 0) + (three.FloorBreak or 0) + (three.GroundBurst or 0) > 0,
					name .. ": its later phases have an aftermath"
				)
				local kinds = 0
				for _ in three do
					kinds += 1
				end
				check(kinds >= 3, name .. ": " .. kinds .. " different things to read in phase 3")
			end
			local p = run(nil, nil, 0.1)
			check(p.FloorBreak == nil and p.GroundBurst == nil, "the prologue is untouched")
			local src = fs.readFile("src/server/Services/MissionService.luau")
			check(
				string.find(src, "track.fb.chain = DifficultyRules.share", 1, true) ~= nil,
				"MissionService turns it on by level"
			)
		end
	)
end
