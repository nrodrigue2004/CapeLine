-- Missions walk (missions lane, 2026-11-20; nate: "Missions are glitched ... I got stuck after I told Lodestar a
-- fake name"). Every Act 1 mission in a pocket (2 to 6) played end to end headless on the real MissionService and
-- StoryService from the built place, for both sides and every option of its own choice (and both sets of earlier
-- picks, so every branch runs). Only the world around them is stubbed: heroes stand where the walker puts them,
-- robots die when it says so, break targets break, the battle form takes hits through BossSim. A choice is
-- answered the way a client does: its ChoicePick goes through the real Remotes schema first (the bug: ids 5 and 6
-- failed it and the mission waited forever). Each run must finish with its result card and send the hero home.
-- Called from tests/run.luau. ONLY="Missions walk" runs just these.

return function(T: any)
	local test, check = T.test, T.check
	local fs = require("@lune/fs")
	local roblox = require("@lune/roblox")
	local luau = require("@lune/luau")
	local placePath = T.place

	-- one fresh copy of the services for each run (their state is module-local)
	-- the place is read once (a fresh copy per walk ran out of memory); each walk gets fresh modules
	local placeGame: any = nil
	local sharedWorld: any = nil
	local current: any = nil -- the walk running now (side quests' Lune methods read it)
	local implemented = false
	-- opts (missions lane 2026-11-23, tests/mission_qa_test.luau's side quest failsafes): { sideQuests = true } loads
	-- the real SideQuestService beside MissionService too (W.SideQuest), on stand-ins for the city's props
	local function boot(opts: any?): any
		opts = opts or {}
		if not placeGame then
			placeGame = roblox.deserializePlace(fs.readFile(placePath))
		end
		local game = placeGame
		local RS = game:GetService("ReplicatedStorage")
		local services =
			game:GetService("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
		local W: any =
			{ clock = 1000, queue = {}, log = {}, handlers = {}, heroes = {}, enemies = {}, nextId = 0 }
		W.errors = {}

		-- time and tasks on the walker's clock
		local function later(at: number, f: any, ...)
			table.insert(W.queue, { at = at, f = f, args = table.pack(...) })
		end
		W.task = {
			spawn = function(f, ...)
				f(...)
			end,
			defer = function(f, ...)
				later(W.clock, f, ...)
			end,
			delay = function(t, f, ...)
				later(W.clock + (t or 0), f, ...)
			end,
			wait = function()
				return 0
			end,
		}
		function W.run(dt: number)
			W.clock += dt
			local due = {}
			for i = #W.queue, 1, -1 do
				if W.queue[i].at <= W.clock then
					table.insert(due, 1, table.remove(W.queue, i))
				end
			end
			for _, q in due do
				local ok, err = pcall(q.f, table.unpack(q.args, 1, q.args.n))
				if not ok then
					table.insert(W.errors, tostring(err))
				end
			end
			if W.beat then
				local ok, err = pcall(W.beat, dt)
				if not ok then
					table.insert(W.errors, tostring(err))
				end
			end
		end

		local function signal()
			local s = { list = {} }
			function s:Connect(f)
				table.insert(self.list, f)
				return { Disconnect = function() end }
			end
			function s:Fire(...)
				for _, f in self.list do
					f(...)
				end
			end
			return s
		end

		-- the world the missions stand in
		local _V3, CF = roblox.Vector3, roblox.CFrame
		local stubs: { [string]: any } = {}
		stubs.Net = {
			fire = function(name, player, data)
				table.insert(W.log, { name = name, player = player, data = data })
			end,
			fireAll = function(name, data)
				table.insert(W.log, { name = name, data = data })
			end,
			on = function(name, f)
				W.handlers[name] = f
			end,
			listen = function() end,
		}
		stubs.FrameProf = {
			wrap = function(_, f)
				return f
			end,
		}
		local Hero: any = {
			Leveled = signal(),
			all = function()
				local out = {}
				for _, h in W.heroes do
					table.insert(out, h)
				end
				return out
			end,
			get = function(p)
				return W.heroes[p]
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
			rootPart = function(h)
				return { CFrame = CF.new(h.pos), Position = h.pos }
			end,
			damage = function() end,
			inCombat = function()
				return false
			end,
			refresh = function() end,
			sendState = function() end,
			statLevel = function(h)
				return h.level
			end,
		}
		stubs.HeroService = Hero
		local Enemy: any = { Killed = signal() }
		function Enemy.spawnAt(kind, pos, level)
			W.nextId += 1
			local id = W.nextId
			W.levels = W.levels or {}
			table.insert(W.levels, level) -- (Heroic replays: the level each robot spawned at)
			W.enemies[id] = {
				id = id,
				kind = kind,
				alive = true,
				health = 100,
				maxHealth = 100,
				x = pos.X,
				y = pos.Y,
				z = pos.Z,
			}
			return id
		end
		function Enemy.spawnTwin(_, pos, level)
			local id = Enemy.spawnAt("Twin", pos, level)
			W.twins = W.twins or {}
			W.twins[id] = true
			return id
		end
		function Enemy.alive(id)
			local e = W.enemies[id]
			return e ~= nil and e.alive
		end
		function Enemy.get(id)
			return W.enemies[id]
		end
		function Enemy.place(id, pos)
			local e = W.enemies[id]
			if e then
				e.x, e.y, e.z = pos.X, pos.Y, pos.Z
			end
		end
		function Enemy.remove(id)
			local e = W.enemies[id]
			if e then
				e.alive = false
			end
		end
		function Enemy.kill(id)
			local e = W.enemies[id]
			if e and e.alive then
				e.alive, e.health = false, 0
				Enemy.Killed:Fire(nil, nil, nil, id)
			end
		end
		Enemy.tune = function(id, opts)
			local e = W.enemies[id]
			if e and opts and opts.hpMult then
				e.hpMult = (e.hpMult or 1) * opts.hpMult -- (Heroic replays: the health bump)
			end
		end
		-- (Act 2's scripted bosses, 2026-11-22: openings and the sidestep switch)
		function Enemy.expose(id)
			W.exposed = (W.exposed or 0) + 1
			local e = W.enemies[id]
			if e then
				e.exposedUntil = W.clock
			end
		end
		Enemy.holdDash = function() end
		Enemy.brace = function() end -- (polish pass 4)
		-- (Act 3, 2026-11-22: the bosses' own looks, Crane's overload slow)
		function Enemy.dress(id, dressId)
			local e = W.enemies[id]
			if e then
				e.dress = dressId
			end
			W.dressed = W.dressed or {}
			table.insert(W.dressed, dressId)
			return true
		end
		function Enemy.applyStatus(_id, kind)
			W.statuses = W.statuses or {}
			table.insert(W.statuses, kind)
			return 1
		end
		Enemy.untouchable = function(id)
			local e = W.enemies[id]
			return e ~= nil and e.untouchable == true
		end
		-- (scene actors, 2026-11-23: a camera beat's robot held still, harmless and untouchable until its step)
		function Enemy.stage(id, on, face)
			local e = W.enemies[id]
			if e and e.alive then
				e.held, e.untouchable, e.scripted = on or nil, on or nil, on or nil
				if on then
					e.face = face
				end
			end
		end
		-- (stability pass 2026-11-23: the floor a robot stands on, so squads land on their step's floor,
		-- MissionRules.ringSpot: the pocket's own heights, or the map site's ground, roofs and pieces)
		Enemy.usePocket = function(_, l)
			W.pocketL = l
		end
		Enemy.useSite = function(_, l) -- (on-map sites' own heights, Shared.MapSites)
			W.siteL = l
		end
		function Enemy.heightAt(x, z, y)
			if W.pocketL then
				return W.PocketLayout.heightAt(W.pocketL, x, z)
			elseif W.siteL then
				return W.MapSites.standing(W.Config, W.world, W.siteL, x, y, z) or (y + 50) -- (inside: a wall)
			end
			return y - 3
		end
		Enemy.setPocketHeight = function() end
		Enemy.target = function() end
		-- (the phasing layer: a run's robots carry its phase, PhaseService)
		function Enemy.setPhase(id, phase)
			local e = W.enemies[id]
			if e then
				e.phase = phase
			end
		end
		function Enemy.phaseOf(id)
			local e = W.enemies[id]
			return e and e.phase
		end
		stubs.EnemyService = Enemy
		stubs.SiteKit = {
			settle = function() end, -- (gaps128) no city parts to stand on here
			part = function(parent, size)
				local p = roblox.Instance.new("Part")
				p.Size = size
				p.Parent = parent
				return p
			end,
			ring = function()
				return { ring = true }
			end,
			object = function(name, pos, _lift, _radius, hp, build, _onHit, onBroken)
				local m = roblox.Instance.new("Model")
				m.Name = name
				pcall(build, m)
				return { model = m, pos = pos, hp = hp, maxHp = hp, onBroken = onBroken, target = 0 }
			end,
			moveObject = function(h, pos)
				h.pos = pos
				h.moved = (h.moved or 0) + 1
			end,
			removeObject = function(h)
				h.removed = true
			end,
			inPhase = function(thing, phase)
				if type(thing) == "table" then
					thing.phase = phase
				end
				return thing
			end,
			clear = function(things)
				for _, t in things do
					if type(t) == "table" then
						t.cleared = true
					end
				end
				table.clear(things)
			end,
			model = function(name)
				local m = roblox.Instance.new("Model")
				m.Name = name
				return m
			end,
			heroesIn = function(pos, r)
				local out = {}
				for _, h in W.heroes do
					if h.alive and (h.pos - pos).Magnitude <= r then
						table.insert(out, h)
					end
				end
				return out
			end,
		}
		stubs.SiteKit.citizen = function(pos, opts)
			return { state = "stuck", home = pos, onSafe = opts.onSafe, who = opts.who, prompt = true }
		end
		stubs.SiteKit.pad = function(pos)
			return { pos = pos, model = true }
		end
		stubs.SiteKit.carrying = function()
			return false
		end
		stubs.SiteKit.bystander = function()
			return roblox.Instance.new("Model")
		end
		stubs.CityBuilder = {
			part = function(_b)
				local p = roblox.Instance.new("Part")
				return p
			end,
		}
		stubs.PocketArt = {
			dress = function()
				return {}
			end,
			tier1 = function() end,
		}
		stubs.SetPieceMeshes = {
			drawn = function()
				return {}
			end,
			hide = function() end,
			add = function() end,
			yaw = function()
				return CF.new()
			end,
		}
		stubs.DataService = {
			Loaded = signal(),
			get = function(p)
				return W.profiles[p]
			end,
			changed = function() end,
			saveSoon = function() end,
		}
		stubs.EconomyService = {
			reward = function()
				return 100, 10
			end,
			addRenown = function() end,
			addCredits = function() end,
		}
		stubs.GearService = {
			grant = function(_, source, zone)
				W.grants = W.grants or {}
				table.insert(W.grants, { source = source, zone = zone })
				return { {} }
			end,
			grantPiece = function() end,
			refresh = function() end,
		}
		stubs.SafehouseService = {
			place = function(hero, cf)
				hero.pos = cf.Position
				hero.placed = (hero.placed or 0) + 1
			end,
			-- (polish pass 15) a hero defeated in the pocket and sent home comes back by the way they came in
			backHome = function(hero, pos)
				hero.backHome = pos
			end,
			-- (polish pass 40) the fight check that counts the HQ's dummies as practice
			fighting = function(hero)
				return hero.scene ~= "hq" and stubs.HeroService.inCombat(hero)
			end,
			-- (polish pass 38) the scene's own respawn: the services' spawnOverride chain, as SafehouseService reads it
			ownRespawn = function(hero)
				local override = stubs.SafehouseService.spawnOverride
				return override ~= nil and override(hero) ~= nil
			end,
		}
		stubs.BeaconService = {
			traveling = function()
				return false
			end,
		}
		stubs.BossService = {
			STATE = setmetatable({ idle = 0 }, {
				__index = function()
					return 3
				end,
			}),
			linkTargets = function() end,
			unlinkTargets = function() end,
			-- (polish pass 15) the city's boss state, sent to a member going home
			packet = function()
				return { state = 0, at = 321 }
			end,
			strikeHero = function() end,
		}
		stubs.BlockService = { watchBoss = function() end }
		stubs.CinemaService = {
			mark = function() end,
			seen = function()
				return false
			end,
		}
		stubs.Analytics = { event = function() end, step = function() end }
		stubs.IncidentService = { Rescued = signal() }

		if opts.sideQuests then
			-- (a spawned loop that waits, like a relay giver's blinking light, ends at its first wait: the walker
			-- runs spawns at once and has no threads to park)
			W.task.spawn = function(f, ...)
				pcall(f, ...)
			end
			W.task.wait = function()
				error("walker: no waits", 0)
			end
			-- (Lune's Models have no pivots: a Model keeps the one it was last put at; the methods are put in once,
			-- for every walk, and read the walk that is running now)
			current = W
			if not implemented then
				implemented = true
				local pivots = setmetatable({}, { __mode = "k" })
				pcall(function()
					local rb: any = roblox
					rb.implementMethod("Model", "PivotTo", function(m, cf)
						pivots[m] = cf
					end)
					rb.implementMethod("Model", "GetPivot", function(m)
						return pivots[m] or CF.new()
					end)
					rb.implementMethod("Workspace", "Raycast", function()
						-- (nil: nothing in the way, the walker has no city parts; a test may block sight)
						return current and current.rayHit
					end)
				end)
			end
			-- side quests' props as plain records: where each stands, what a pickup does when taken
			W.props = {}
			stubs.SiteKit.squad = function(list, at, level)
				local out = {}
				for _, row in list do
					for i = 1, row.n or 1 do
						local a = i * 1.3
						local id = Enemy.spawnAt(
							row.kind,
							roblox.Vector3.new(at.X + math.cos(a) * 8, at.Y, at.Z + math.sin(a) * 8),
							level
						)
						table.insert(out, id)
					end
				end
				return out
			end
			stubs.SiteKit.pickup = function(at, _r, _c, onGet)
				local h = { pos = at, onGet = onGet, pickup = true }
				W.pickups = W.pickups or {}
				table.insert(W.pickups, h)
				return h
			end
			stubs.SiteKit.prop = function(name, build)
				local m = roblox.Instance.new("Model")
				m.Name = name
				pcall(build, m)
				return m
			end
			stubs.SiteKit.place = function(m, pos)
				W.props[m] = pos
				pcall(function()
					m:PivotTo(CF.new(pos))
				end)
			end
			stubs.SiteKit.skin = function() end
			stubs.SetPieceMeshes.ready = function()
				return false
			end
			stubs.SetPieceMeshes.rig = function() end
			stubs.BuildingService = {
				pin = function() end,
				state = function()
					return 0
				end,
			}
			stubs.IncidentService.force = function() end
			stubs.IncidentService.Cleared = signal()
			stubs.SquadService = {
				mates = function(p)
					local out = {}
					for _, q in W.squad or {} do
						if q ~= p then
							table.insert(out, q)
						end
					end
					return out
				end,
			}
			Enemy.dying = function()
				return false
			end
		end
		local PlayersStub = {
			PlayerRemoving = signal(),
			GetPlayers = function()
				return {}
			end,
		}
		W.Players = PlayersStub -- (polish pass 15: a test can drop a player, PlayerRemoving)
		-- (every service's Heartbeat runs, in the order they connected)
		local beats = {}
		local RunStub = {
			Heartbeat = {
				Connect = function(_, f)
					table.insert(beats, f)
					W.beat = function(dt)
						for _, b in beats do
							b(dt)
						end
					end
					return { Disconnect = function() end }
				end,
			},
			IsStudio = function()
				return false
			end,
		}
		-- (side quests: the givers' tags, the map's JSON attributes and Debris, which Lune's services lack)
		local svcStubs = {
			CollectionService = {
				AddTag = function() end,
				HasTag = function()
					return false
				end,
				GetTagged = function()
					return {}
				end,
			},
			HttpService = {
				JSONEncode = function()
					return "{}"
				end,
				GenerateGUID = function()
					W.nextGuid = (W.nextGuid or 0) + 1
					return "guid" .. W.nextGuid
				end,
			},
			Debris = { AddItem = function() end },
		}
		local gameProxy = setmetatable({}, {
			__index = function(_, k)
				if k == "GetService" then
					return function(_, name)
						if name == "Players" then
							return PlayersStub
						elseif name == "RunService" then
							return RunStub
						elseif opts.sideQuests and svcStubs[name] then
							return svcStubs[name]
						end
						return game:GetService(name)
					end
				end
				return (game :: any)[k]
			end,
		})

		local cache: { [any]: any } = {}
		local GLOBALS = { "Instance", "CFrame", "Vector3", "Color3", "Enum", "UDim2", "UDim", "Vector2" }
		local fakeOs = {
			clock = function()
				return W.clock
			end,
			time = os.time,
			date = os.date,
		}
		-- keyed by full name: Lune hands out a new userdata for the same Instance on every lookup
		local function load(mod: any): any
			local key = mod:GetFullName()
			if cache[key] ~= nil then
				return cache[key]
			end
			local stub = stubs[mod.Name]
			if stub and (mod.Parent == services or mod.Name == "Net" or mod.Name == "FrameProf") then
				cache[key] = stub
				return stub
			end
			local env: { [string]: any } = {}
			for _, g in GLOBALS do
				env[g] = (roblox :: any)[g]
			end
			-- Lune's Instances have no events: a prompt is a stand-in whose Triggered the walker never needs (it
			-- calls the step's prompt handlers itself, as Triggered would)
			env.Instance = {
				new = function(cls: string)
					if cls == "ProximityPrompt" then
						return {
							Triggered = { Connect = function() end },
							Enabled = true,
							SetAttribute = function() end,
							GetAttribute = function() end,
						}
					end
					return roblox.Instance.new(cls)
				end,
			}
			env.game = gameProxy
			-- (SideQuestService's photo line of sight: Lune has no RaycastParams; the walker never raycasts)
			env.RaycastParams = (roblox :: any).RaycastParams
				or {
					new = function()
						return {}
					end,
				}
			env.workspace = game:GetService("Workspace")
			env.script = mod
			env.task = W.task
			env.os = fakeOs
			env.warn = function() end
			env.print = function() end
			env.typeof = roblox.typeof or typeof
			env.require = load
			local src = string.gsub(mod.Source, ":WaitForChild%(", ":FindFirstChild(")
			local out = luau.load(src, { debugName = mod:GetFullName(), environment = env })()
			cache[key] = out
			return out
		end
		W.Config = load(RS:FindFirstChild("Config"))
		local shared = RS:FindFirstChild("Shared")
		-- the real city (missions on the map, Config.MapSites): built once from the place's own WorldMap (plain data)
		if not sharedWorld then
			sharedWorld = load(shared:FindFirstChild("WorldMap")).build(W.Config, 202647)
		end
		stubs.CityBuilder.world = sharedWorld
		W.world = sharedWorld
		W.Remotes = load(shared:FindFirstChild("Remotes"))
		W.NetSchema = load(shared:FindFirstChild("NetSchema"))
		W.StoryPlan = load(shared:FindFirstChild("StoryPlan"))
		W.ProfileSchema = load(shared:FindFirstChild("ProfileSchema"))
		W.BossSim = load(shared:FindFirstChild("BossSim"))
		W.PocketLayout = load(shared:FindFirstChild("PocketLayout"))
		W.MapSites = load(shared:FindFirstChild("MapSites"))
		W.MissionRules = load(shared:FindFirstChild("MissionRules"))
		W.Story = load(services:FindFirstChild("StoryService"))
		W.Mission = load(services:FindFirstChild("MissionService"))
		W.Enemy = Enemy
		-- (polish pass 15) the stand-ins and the loader, so a test can load a real service beside the walk's
		W.Hero, W.stubs, W.load, W.services = Hero, stubs, load, services
		W.profiles = {}
		W.Story.init()
		W.Mission.init()
		if opts.sideQuests then
			W.SideQuestPlan = load(shared:FindFirstChild("SideQuestPlan"))
			W.SideQuest = load(services:FindFirstChild("SideQuestService"))
			W.SideQuest.init()
		end
		return W
	end

	-- a player as the services see one
	local function newPlayer(W: any, side: string, level: number): any
		local p: any = { Name = "Walker", UserId = 1, Parent = true, attrs = {} }
		function p:SetAttribute(k, v)
			self.attrs[k] = v
		end
		function p:GetAttribute(k)
			return self.attrs[k]
		end
		local profile = W.ProfileSchema.default()
		local c = W.ProfileSchema.active(profile)
		if not c then
			profile.characters = profile.characters or {}
			table.insert(profile.characters, W.ProfileSchema.newCharacter(side))
			profile.active = #profile.characters
			c = W.ProfileSchema.active(profile)
		end
		c.side = side
		W.profiles[p] = profile
		W.heroes[p] = {
			id = 1,
			player = p,
			level = level,
			side = side,
			alive = true,
			loaded = true,
			pos = roblox.Vector3.new(0, 30, 0),
			bonusPoints = 0,
		}
		return p, c.story
	end

	-- answer the open prompt the way a client does: through the real schema, then the server's handler
	local function answer(W: any, player: any, option: number): (boolean, string?)
		local prompt = nil
		for i = #W.log, 1, -1 do
			local e = W.log[i]
			if e.name == "ChoicePrompt" and e.player == player then
				prompt = e.data
				break
			end
		end
		if not prompt or prompt.id < 0 then
			return false, "no prompt"
		end
		local def = W.Remotes.ChoicePick
		local args = { prompt.id, math.min(option, #prompt.labels) }
		local ok, why = W.NetSchema.validate(def.schema, args, #args)
		if not ok then
			return false,
				"ChoicePick refused by its schema (" .. tostring(why) .. ") for choice " .. prompt.id
		end
		W.handlers.ChoicePick(player, args[1], args[2])
		return true, nil
	end

	-- one mission start to finish; returns what happened
	local function walk(
		num: number,
		side: string,
		own: number,
		earlier: number,
		leaveAtChoice: boolean?,
		heroic: boolean?,
		opts: any?
	): any
		local W = boot()
		local Config, StoryPlan = W.Config, W.StoryPlan
		local S = Config.Story
		local m = S.missions[num]
		local player, story = newPlayer(W, side, math.max(m.minLevel, if heroic then 22 else 10))
		-- (missions QA 2026-11-23, tests/mission_qa_test.luau) opts: { mobility, mates (squadmates' sides), airFake
		-- (a cracked fake is up in the air, as a flyer can be) }; the walker records how high each spot it stands at
		-- is over its floor (out.gaps) and keeps the run's log (out.log)
		opts = opts or {}
		W.heroes[player].mobility = opts.mobility
		local mates = {}
		for i, mside in opts.mates or {} do
			local mp, mstory = newPlayer(W, mside, math.max(m.minLevel, if heroic then 22 else 10))
			mp.Name, mp.UserId = "Mate" .. i, 1 + i
			W.heroes[mp].id = 1 + i
			W.heroes[mp].mobility = opts.mobility
			mstory.opening = true
			for k = 1, if heroic then #S.missions else num - 1 do
				StoryPlan.clear(mstory, k)
			end
			for _, ch in S.choices do
				if heroic or ch.mission < num or (ch.mission == 1 and num > 1) then
					mstory.choices[ch.num] =
						math.min(earlier, #ch[if mside == "villain" then "villain" else "hero"])
				end
			end
			table.insert(mates, mp)
		end
		if #mates > 0 then
			W.Mission.partyOf = function()
				return mates
			end
		end
		-- the story so far: every earlier mission cleared, every earlier choice on `earlier`
		-- (a Heroic walk, 2026-11-22: the whole story cleared, so Heroic is open)
		story.opening = true
		for k = 1, if heroic then #S.missions else num - 1 do
			StoryPlan.clear(story, k)
		end
		if heroic then
			for _, ch in S.choices do
				story.choices[ch.num] =
					math.min(earlier, #ch[if side == "villain" then "villain" else "hero"])
			end
		end
		local picksBefore = table.clone(story.choices)
		for _, ch in S.choices do
			if ch.mission < num or (ch.mission == 1 and num > 1) then
				story.choices[ch.num] =
					math.min(earlier, #ch[if side == "villain" then "villain" else "hero"])
			end
		end
		local out = {
			stuck = nil,
			steps = {},
			texts = {},
			errors = W.errors,
			finished = false,
			gaps = {},
			log = W.log,
		}
		out.W, out.player, out.mates = W, player, mates
		-- (stability pass 2026-11-23, nate: "the scanner count in safehouse mission is incorrect"): every counted
		-- step's goal as the tracker shows it (need), what the step really made (robots, targets, spots, people,
		-- ring seconds), the kills the walker made, the robots' floors and the progress it ended on
		out.counts = {}
		local counts: { [any]: any } = {}
		local ok, why = W.Mission.enter(player, num, heroic)
		if not ok then
			out.stuck = "could not enter: " .. tostring(why)
			return out
		end
		local run = W.Mission.runOf(player)
		out.partyHp = run and run.partyHp
		out.foeHp = run and run.foeHp
		-- (missions on the map, Config.MapSites: where the run plays, and the highest the hero stood during it)
		out.layouts, out.topY = {}, -math.huge
		local limit = W.clock + m.minutes * 60
		local lastStage, stageAt = 0, W.clock
		local hero = W.heroes[player]
		while W.clock < limit do
			W.run(0.1)
			run = W.Mission.runOf(player)
			if not run then
				break
			end
			if opts.onTick then
				opts.onTick(run, W, story, player) -- (tests/scene_actors_test.luau looks at every tick)
			end
			out.layouts[run.layout] = true
			if hero.pos and hero.scene then
				out.topY = math.max(out.topY, hero.pos.Y)
			end
			if run.done then
				-- the result card shows, then the trip home
				for _ = 1, 120 do
					W.run(0.1)
				end
				break
			end
			if run.stage ~= lastStage then
				lastStage, stageAt = run.stage, W.clock
			end
			for key, t in run.tracks do
				local st = t.st
				-- (missions QA: in a mixed squad each side's track is played by a member of that side, and the rest
				-- of the party stands with them)
				local player, hero = player, hero
				if key ~= "both" and run.sides[player] ~= key then
					for _, mp in mates do
						if run.sides[mp] == key and W.Mission.runOf(mp) then
							player, hero = mp, W.heroes[mp]
							break
						end
					end
				end
				if st and not t.done then
					local k = st.kind
					local tag = string.format("%d:%s:%s", run.stage, key, k)
					if not out.steps[tag] then
						out.steps[tag] = true
						table.insert(out.steps, tag)
						local text = StoryPlan.text(st, side)
						table.insert(out.texts, { stage = run.stage, kind = k, text = text })
						if StoryPlan.COUNTED[k] or k == "hold" then
							local made = 0
							local floors = {}
							if k == "defeat" or k == "twin" then
								for id in t.enemies do
									made += 1
									local e = W.Enemy.get(id)
									if e and W.pocketL then
										-- (ground robots: on the floor under the step's point, PocketLayout heights)
										table.insert(floors, W.PocketLayout.heightAt(W.pocketL, e.x, e.z))
									end
								end
							elseif k == "break" then
								for _, h in t.things do
									if type(h) == "table" and h.onBroken then
										made += 1
									end
								end
							elseif k == "find" then
								made = #(t.prompts or {})
							elseif k == "carry" then
								made = #(t.people or {})
							elseif k == "hold" then
								made = #t.points * st.seconds
							end
							local rec = {
								tag = tag,
								kind = k,
								stage = run.stage,
								need = t.need,
								config = StoryPlan.need(st),
								made = made,
								killed = 0,
								track = t,
								floors = floors,
							}
							counts[t] = rec
							table.insert(out.counts, rec)
						end
					end
					local l = run.layout
					local function v3(p, up)
						return roblox.Vector3.new(p[1], p[2] + (up or 0), p[3])
					end
					-- (missions QA) how high a spot the hero must stand at is over the floor under it
					local function gap(p)
						local f = nil
						if W.pocketL then
							f = W.PocketLayout.heightAt(W.pocketL, p[1], p[3])
						elseif W.siteL then
							f = W.MapSites.standing(W.Config, W.world, W.siteL, p[1], p[2] + 3, p[3])
						end
						if f then
							table.insert(out.gaps, { tag = tag, gap = p[2] - f })
						end
					end
					if k == "hold" then
						-- stand in the first ring not yet held
						for i, p in t.points do
							if t.held[i] < st.seconds then
								gap(p)
								hero.pos = v3(p, 2)
								break
							end
						end
					elseif k == "break" then
						for _, h in t.things do
							if type(h) == "table" and h.onBroken and not h.broke then
								h.broke, h.hp = true, 0
								h.onBroken(1)
								break
							end
						end
					elseif k == "boss" and t.fb and W.clock - stageAt < 15 then
						-- a scripted boss (Act 2) is worn down over 15 s so its telegraphs, openings and phase
						-- breaks play, the hero standing in front of it
						local e = t.bossId and W.Enemy.get(t.bossId)
						if e then
							e.health = math.max(1, e.health - 0.6)
							hero.pos = roblox.Vector3.new(e.x + 10, e.y + 2, e.z)
						end
						-- (Act 3) Crane's Spark cells: break one a tick while they stand, as the party would
						local cells = t.fb.cells
						if cells and cells.left > 0 then
							for _, h in cells.list do
								if h.onBroken and not h.broke then
									h.broke, h.hp = true, 0
									h.onBroken(1)
									out.cellsBroken = (out.cellsBroken or 0) + 1
									break
								end
							end
						end
					elseif k == "defeat" or k == "boss" or k == "twin" or k == "chase" then
						for id in t.enemies do
							W.Enemy.kill(id)
							if counts[t] then
								counts[t].killed += 1
							end
							break
						end
					elseif k == "reach" then
						gap(l.points[st.at])
						hero.pos = v3(l.points[st.at], 2)
					elseif k == "fake" then
						local e = t.fakeId and W.Enemy.get(t.fakeId)
						if e and opts.airFake and not e.lifted then
							e.lifted = true
							e.y += 30 -- a flyer up in the air when its face cracks (nate's Radiant soft-lock)
						end
						if e then
							e.health = math.max(1, e.health - 10)
						end
					elseif k == "talk" or k == "find" then
						-- walk up and press the prompt (one a tick, like a player going spot to spot)
						for i, e in t.prompts or {} do
							if k == "talk" and t.talkAt then
								break
							end
							if k == "talk" or (t.found and not t.found[i]) then
								gap(e.at)
								hero.pos = v3(e.at, 2)
								e.fn(player)
								break
							end
						end
					elseif k == "carry" then
						for _, c in t.people or {} do
							if c.state == "stuck" then
								if c.who(hero) then
									c.state = "safe"
									c.onSafe(hero, nil)
								end
								break
							end
						end
					elseif k == "choice" then
						if t.asked and leaveAtChoice then
							-- LEAVE with the choice card up (nate was stuck in the Safehouse): the trip home
							W.handlers.MissionLeave(player)
							for _ = 1, 120 do
								W.run(0.1)
							end
							out.left = true
						elseif t.asked then
							local good, err = answer(W, player, own)
							if not good and err ~= "no prompt" then
								out.stuck = err
							end
						end
					elseif k == "warframe" then
						local wf = t.wf
						if wf and not wf.over then
							local sim = wf.sim
							local key = if sim.shield > 0 then sim.cfg.shield.key else "body"
							local d = W.BossSim.damage(sim, key, sim.maxHp * 0.01)
							if d == 0 then
								for i, ob in sim.objectives do
									if ob.alive then
										W.BossSim.damage(sim, "obj" .. i, ob.maxHp)
										break
									end
								end
							end
						end
					end
				end
			end
			if out.stuck or out.left then
				break
			end
			if W.clock - stageAt > 240 then
				out.stuck = "stage " .. run.stage .. " never finished: " .. table.concat(out.steps, ", ")
				break
			end
		end
		for _, e in W.log do
			if e.name == "MissionResult" and e.player == player then
				out.finished = true
				out.result = e.data
			end
		end
		for _, rec in out.counts do
			rec.have, rec.done = rec.track.have, rec.track.done
			rec.track = nil
			-- what the tracker was sent for that step (MissionState's need and have)
			rec.sent = {}
			for _, e in W.log do
				local d = e.data
				if
					e.name == "MissionState"
					and e.player == player
					and type(d) == "table"
					and d.step == rec.stage
					and d.kind == rec.kind
				then
					rec.sent[d.need] = true
					rec.lastSent = d
				end
			end
		end
		out.home = W.Mission.runOf(player) == nil and player.attrs.Mission == nil and hero.scene == nil
		-- the scripted bosses' moments the party saw (Boss.Attack with story = true) and openings made
		out.attacks = {}
		for _, e in W.log do
			if e.name == "BossAttack" and e.player == player and type(e.data) == "table" and e.data.story then
				out.attacks[e.data.k] = (out.attacks[e.data.k] or 0) + 1
			end
		end
		out.exposed = W.exposed or 0
		out.dressed = W.dressed or {}
		out.statuses = W.statuses or {}
		out.choice = nil
		for _, ch in S.choices do
			if ch.mission == num then
				out.choice = story.choices[ch.num]
			end
		end
		out.time = W.clock
		out.story = story
		out.StoryPlan = StoryPlan
		out.picksBefore = picksBefore
		out.levels = W.levels or {}
		out.grants = W.grants or {}
		out.twinMults = {}
		for id in W.twins or {} do
			table.insert(out.twinMults, W.enemies[id].hpMult or 1)
		end
		out.missionLevel = math.max(m.minLevel, if heroic then 22 else 10)
		out.asked = 0
		for _, e in W.log do
			if
				e.name == "ChoicePrompt"
				and e.player == player
				and type(e.data) == "table"
				and e.data.id >= 0
			then
				out.asked += 1
			end
		end
		return out
	end

	test("Missions walk: every mission ends for both sides and every choice", function()
		if not placePath then
			return
		end
		local Config = T.Config
		local S = Config.Story
		local n = 0
		for num, m in S.missions do
			if not m.opening then -- every act's missions (Act 2 since 2026-11-20)
				local own = nil
				for _, ch in S.choices do
					if ch.mission == num then
						own = ch
					end
				end
				for _, side in { "hero", "villain" } do
					local options = if own then #own[side] else 1
					for o = 1, options do
						for earlier = 1, 2 do
							local r = walk(num, side, o, earlier)
							n += 1
							local name =
								string.format("%s %s option %d (earlier picks %d)", m.id, side, o, earlier)
							check(r.stuck == nil, name .. ": " .. tostring(r.stuck))
							check(r.finished, name .. ": the result card comes")
							check(r.home, name .. ": the hero goes home")
							-- nate's "Mix" (2026-11-20): a story mission whose layout is on (Config.MapSites) plays at its
							-- map site, its party never up at the pockets
							if Config.MapSites.on[m.layout] then
								local site = nil
								for l in r.layouts or {} do
									site = site or (l.onMap and l.site)
								end
								check(
									site == m.layout,
									name .. ": plays on the map (" .. tostring(site) .. ")"
								)
								check(
									r.topY < S.pockets.y - 500,
									name .. ": the party stays on the map (" .. tostring(r.topY) .. ")"
								)
							end
							if own then
								check(
									r.choice == o,
									name .. ": the pick is saved (" .. tostring(r.choice) .. ")"
								)
							end
							for _, tx in r.texts do
								-- a scene is a camera beat with its own subtitle lines, not a goal
								check(
									tx.kind == "scene" or tx.text ~= "",
									string.format(
										"%s: stage %d (%s) has a goal line",
										name,
										tx.stage,
										tx.kind
									)
								)
							end
							check(#r.errors == 0, name .. ": no script errors: " .. (r.errors[1] or ""))
						end
					end
				end
			end
		end
		check(n >= 20, "every mission walked (" .. n .. ")")
	end)

	-- Stability pass (2026-11-23, nate: "the scanner count in safehouse mission is incorrect"): for every mission
	-- step with a counted goal (robots, break targets, spots, people, twins; ring seconds), on both sides and both
	-- branches, the tracker's total is what the step really made and what the config asks for, every robot the
	-- walker beat counted (the step ends on the last one, never short or over), the tracker's line shows that count
	-- (never the step of the mission) and a squad's robots stand on their step's own floor.
	test("Missions walk: every counted goal's tracker total is what spawns and every one counts", function()
		if not placePath then
			return
		end
		local S = T.Config.Story
		local n, seenSafehouse = 0, false
		for num, m in S.missions do
			if m.opening then
				continue
			end
			for _, side in { "hero", "villain" } do
				for o = 1, 2 do
					local r = walk(num, side, o, o)
					local name = string.format("%s %s (picks %d)", m.id, side, o)
					check(r.stuck == nil, name .. ": " .. tostring(r.stuck))
					for _, c in r.counts do
						n += 1
						local at = string.format("%s stage %d %s", name, c.stage, c.kind)
						check(
							c.need == c.made,
							string.format(
								"%s: the tracker's total %d is what it made (%d)",
								at,
								c.need,
								c.made
							)
						)
						if c.kind ~= "twin" then
							-- (a twin is one per hero, set when they spawn; the rest read their config)
							check(
								c.need == c.config,
								string.format("%s: the total %d is the config's (%d)", at, c.need, c.config)
							)
						end
						check(c.done, at .. ": the step finished")
						check(
							c.have >= c.need and (c.kind == "hold" or c.have == c.need),
							string.format("%s: it ended on %s of %d", at, tostring(c.have), c.need)
						)
						if c.kind == "defeat" or c.kind == "twin" then
							check(
								c.killed == c.need,
								string.format("%s: %d kills ended it (needs %d)", at, c.killed, c.need)
							)
						end
						for sentNeed in c.sent do
							check(
								sentNeed == c.need,
								string.format("%s: sent %d of %d", at, sentNeed, c.need)
							)
						end
						local d = c.lastSent
						if d and c.kind ~= "hold" then
							local line = r.StoryPlan.trackerText(d.text, d.kind, d.need, d.need)
							if c.need >= 2 then
								check(
									string.sub(line, -#string.format("%d/%d", c.need, c.need))
										== string.format("%d/%d", c.need, c.need),
									at .. ": the tracker shows the count (" .. line .. ")"
								)
							end
							check(
								not string.find(line, string.format("(%d/%d)", d.step, d.steps), 1, true),
								at .. ": the line never shows the mission's step (" .. line .. ")"
							)
						end
						if #c.floors > 0 then
							local lo, hi = math.huge, -math.huge
							for _, f in c.floors do
								lo, hi = math.min(lo, f), math.max(hi, f)
							end
							check(
								hi - lo <= 3,
								string.format("%s: its robots share a floor (%.1f to %.1f)", at, lo, hi)
							)
						end
						if m.id == "Safehouse" and c.stage == 2 then
							seenSafehouse = true
							check(
								c.need == (if side == "villain" then 3 else 4),
								at .. ": 4 scanner robots or 3 relays (" .. c.need .. ")"
							)
						end
					end
				end
			end
		end
		check(seenSafehouse, "the Safehouse's scanner step was walked")
		check(n >= 60, "every counted step checked (" .. n .. ")")
	end)

	-- MissionRules.ringSpot on the real layouts: every squad, boss add and wave robot of missions 2 to 18 stands on
	-- its step point's own floor (pockets: PocketLayout heights; map sites: ground, roofs and pieces, never inside)
	test("Missions walk: every squad robot's spot is on its step's floor", function()
		if not placePath then
			return
		end
		local W = boot()
		local Config, MissionRules = W.Config, W.MissionRules
		local bad, n = {}, 0
		for _, m in Config.Story.missions do
			if m.opening then
				continue
			end
			local onMap = Config.MapSites.on[m.layout]
			local l = if onMap
				then W.MapSites.layout(Config, W.world, m.layout)
				else W.PocketLayout.build(Config, 1, m.layout)
			for _, side in { "hero", "villain" } do
				local steps = table.clone(m[side])
				for _, st in (m.branches and m.branches[side]) or {} do
					table.insert(steps, st)
				end
				for _, st in steps do
					local rings = {}
					if st.kind == "defeat" then
						local p = if st.room
							then l.lists.rooms[st.room]
							elseif st.at then l.points[st.at]
							else l.points.spawn
						for _, row in st.squads do
							table.insert(rings, { p = p, r = 20, n = row[2] })
						end
					elseif st.kind == "boss" and st.adds then
						table.insert(
							rings,
							{ p = l.points[st.at or "boss"] or l.points.boss, r = 22, n = st.adds[2] }
						)
					elseif st.kind == "break" and st.guards and not st.train then
						local list = if st.at then { l.points[st.at] } else l.lists[st.list or "crates"]
						for i = 1, st.points or 1 do
							table.insert(rings, { p = list[i], r = 14, n = st.guards[2] })
						end
					end
					for _, ring in rings do
						local p = ring.p
						local function floorAt(x, z)
							if onMap then
								return W.MapSites.standing(Config, W.world, l, x, p[2] + 3, z) or (p[2] + 50)
							end
							return W.PocketLayout.heightAt(l, x, z)
						end
						local base = floorAt(p[1], p[3])
						for i = 1, ring.n do
							for _, off in { 0, 0.25, 0.5 } do
								n += 1
								local a = i / ring.n * math.pi * 2 + off
								local x, z =
									MissionRules.ringSpot(floorAt, p[1], p[3], a, ring.r + (i % 3) * 4)
								if math.abs(floorAt(x, z) - base) > 3 then
									table.insert(bad, string.format("%s %s %s", m.id, side, st.kind))
								end
							end
						end
					end
				end
			end
		end
		check(n > 100, "squad spots checked (" .. n .. ")")
		check(#bad == 0, #bad .. " squad spots off their step's floor: " .. (bad[1] or ""))
		-- the rule itself: a ring spot off a roof comes in to the roof; a flat floor keeps the ring
		local function roof(x, z)
			return if math.abs(x) <= 10 and math.abs(z) <= 10 then 28 else 0
		end
		local x, z = MissionRules.ringSpot(roof, 0, 0, 0, 24)
		check(roof(x, z) == 28 and x > 0, "off the roof: in to the roof (" .. x .. ")")
		x, z = MissionRules.ringSpot(function()
			return 3
		end, 0, 0, 0, 24)
		check(math.abs(x - 24) < 1e-6 and math.abs(z) < 1e-6, "a flat floor keeps the ring spot")
	end)

	-- Stability pass (2026-11-23): two heroes in The Copy's twin fight, one LEAVEs: their twin goes with them, the
	-- count drops to one and beating the other hero's own twin ends the step (it used to wait on a twin nobody hunted)
	test("Missions walk: a member who leaves mid-twin takes their twin and the count", function()
		if not placePath then
			return
		end
		local W = boot()
		local S = W.Config.Story
		local num = 0
		for k, m in S.missions do
			if m.id == "TheCopy" then
				num = k
			end
		end
		local level = S.missions[num].minLevel + 5
		local a, storyA = newPlayer(W, "hero", level)
		local b, storyB = newPlayer(W, "hero", level)
		b.Name, b.UserId = "Mate", 2
		W.heroes[b].id = 2
		for _, st in { storyA, storyB } do
			st.opening = true
			for k = 1, num - 1 do
				W.StoryPlan.clear(st, k)
			end
		end
		W.Mission.partyOf = function()
			return { b }
		end
		local ok, why = W.Mission.enter(a, num)
		check(ok, "both enter The Copy: " .. tostring(why))
		if not ok then
			return
		end
		for _ = 1, 30 do
			W.run(0.1)
		end
		local run = W.Mission.runOf(a)
		check(run ~= nil and #run.members == 2, "a party of two")
		local stage = 0
		for i, st in S.missions[num].hero do
			if st.kind == "twin" then
				stage = i
			end
		end
		W.Mission.jumpStage(a, stage)
		W.run(0.1)
		local track = nil
		for _, t in run.tracks do
			if t.st and t.st.kind == "twin" then
				track = t
			end
		end
		check(track ~= nil, "the twin fight is on")
		if not track then
			return
		end
		check(track.need == 2, "a twin each (" .. track.need .. ")")
		local mine, theirs = track.twinOf[a], track.twinOf[b]
		check(mine ~= nil and theirs ~= nil, "both twins stand")
		W.handlers.MissionLeave(b)
		for _ = 1, 30 do
			W.run(0.1)
		end
		check(W.Mission.runOf(b) == nil, "the mate is home")
		check(not W.Enemy.alive(theirs), "their twin went with them")
		check(track.need == 1 and not track.done, "the count is one (" .. track.need .. ")")
		W.Enemy.kill(mine)
		W.run(0.1)
		check(track.done, "beating your own twin ends the step")
		check(#W.errors == 0, "no script errors: " .. (W.errors[1] or ""))
	end)

	-- Act 2 missions 3 to 6 (Everything Left 303, 2026-11-22): the boss-lite fights play their scripts for both sides
	test("Missions walk: Act 2's scripted bosses telegraph, strike, open up and break phases", function()
		if not placePath then
			return
		end
		local S = T.Config.Story
		for _, num in { 9, 10, 12 } do -- (Confession, 11, is a talk and a chase: no boss)
			local m = S.missions[num]
			for _, side in { "hero", "villain" } do
				local r = walk(num, side, 1, 1)
				local name = m.id .. " " .. side
				check(r.finished and r.home, name .. ": finished and home (" .. tostring(r.stuck) .. ")")
				local a = r.attacks or {}
				check((a.warn or 0) > 0 and (a.strike or 0) > 0, name .. ": telegraphs then strikes")
				check((a.open or 0) > 0 and r.exposed > 0, name .. ": its big move leaves an opening")
				check((a.phase or 0) >= 1, name .. ": a phase break")
				check(#r.errors == 0, name .. ": no script errors: " .. (r.errors[1] or ""))
			end
		end
	end)

	-- Act 3 (Everything Left 304, 254, 255, 2026-11-22): Taken's Collector, Hero Hall's three gatekeepers and the
	-- Crane finale play their scripts for both sides; Crane changes stolen forms, has his cells broken, overloads
	-- and goes down to the finisher
	test("Missions walk: Act 3's scripted bosses telegraph, strike, open up and break phases", function()
		if not placePath then
			return
		end
		local S = T.Config.Story
		for _, num in { 13, 16, 18 } do
			local m = S.missions[num]
			for _, side in { "hero", "villain" } do
				local r = walk(num, side, 1, 1)
				local name = m.id .. " " .. side
				check(r.finished and r.home, name .. ": finished and home (" .. tostring(r.stuck) .. ")")
				local a = r.attacks or {}
				check((a.warn or 0) > 0 and (a.strike or 0) > 0, name .. ": telegraphs then strikes")
				check((a.open or 0) > 0 and r.exposed > 0, name .. ": its big moves leave openings")
				check((a.phase or 0) >= 1, name .. ": a phase break")
				check(#r.errors == 0, name .. ": no script errors: " .. (r.errors[1] or ""))
				if num == 16 then
					local d = table.concat(r.dressed, ",")
					check(
						string.find(d, "RadiantMk2", 1, true)
							and string.find(d, "BulwarkMk2", 1, true)
							and string.find(d, "SkylanceMk2", 1, true),
						name .. ": the three gatekeepers come back upgraded (" .. d .. ")"
					)
				elseif num == 18 then
					check(table.find(r.dressed, "CraneStolen") ~= nil, name .. ": Crane in his stolen body")
					check((a.form or 0) >= 1, name .. ": a stolen form is named")
					check(
						(r.cellsBroken or 0) >= 1 and (a.free or 0) >= 1,
						name .. ": a Spark cell breaks free"
					)
					check((a.overload or 0) >= 1, name .. ": the overload phase")
					check(table.find(r.statuses, "slow") ~= nil, name .. ": overloaded, he slows")
					check((a.dead or 0) >= 1, name .. ": the finisher's last hit")
				end
			end
		end
	end)

	-- Heroic replays (missions lane 2026-11-22, Config.Heroic.story): every mission 2 to 18 on Heroic for both
	-- sides, on a save with the whole story cleared: robots at the mission level plus the bonus with more health,
	-- the Heroic clear marked once with its higher tier gear roll, no choice asked again, the picks unchanged
	test("Missions walk: every mission replays on Heroic for both sides", function()
		if not placePath then
			return
		end
		local Config = T.Config
		local H = Config.Heroic.story
		for num, m in Config.Story.missions do
			if not m.opening then
				for _, side in { "hero", "villain" } do
					local r = walk(num, side, 1, 2, nil, true)
					local name = string.format("Heroic %s %s", m.id, side)
					check(r.stuck == nil, name .. ": " .. tostring(r.stuck))
					check(
						r.finished and r.result and r.result.heroic == true,
						name .. ": a Heroic result card"
					)
					check(r.home, name .. ": the hero goes home")
					check(#r.errors == 0, name .. ": no script errors: " .. (r.errors[1] or ""))
					check(
						r.result ~= nil and r.result.heroicFirst == true and r.result.first == false,
						name .. ": the first Heroic clear (no second first-clear pay)"
					)
					check(
						r.story.heroic ~= nil and (r.story.heroic // 2 ^ (num - 1)) % 2 == 1,
						name .. ": its Heroic bit is saved"
					)
					local want = if m.loot == "storyFinale" then H.finaleLoot else H.loot
					local g = r.grants[1]
					check(
						#r.grants == 1 and g.source == want and g.zone == r.missionLevel + H.gearLevels,
						name .. ": one Heroic gear roll, " .. want .. " at item level +" .. H.gearLevels
					)
					local lowest = math.huge
					for _, lv in r.levels do
						lowest = math.min(lowest, lv)
					end
					check(
						#r.levels == 0 or lowest >= r.missionLevel + H.levelBonus,
						name .. ": robots spawn " .. H.levelBonus .. " levels up (" .. tostring(lowest) .. ")"
					)
					check(
						r.foeHp == H.hpMult and math.abs((r.partyHp or 0) - H.hpMult) < 1e-6,
						name .. ": robots get the Heroic health (solo: x" .. tostring(r.partyHp) .. ")"
					)
					local twins = true
					for _, e in r.twinMults or {} do
						twins = twins and e >= H.hpMult - 1e-6
					end
					check(twins, name .. ": evil twins get it too")
					check(r.asked == 0, name .. ": no choice card on Heroic")
					for i, o in r.picksBefore do
						check(r.story.choices[i] == o, name .. ": choice " .. i .. " keeps its first pick")
					end
				end
			end
		end
	end)

	test("Missions walk: Heroic is refused before Act 3 is done", function()
		if not placePath then
			return
		end
		local r = walk(3, "hero", 1, 1, nil, false)
		check(r.finished, "a normal replay still plays")
		local W = boot()
		local Config = W.Config
		local player, story = newPlayer(W, "hero", 20)
		for k = 1, 10 do
			W.StoryPlan.clear(story, k)
		end
		local ok, why = W.Mission.enter(player, 3, true)
		check(not ok and why == "heroic", "Heroic needs Act 3 cleared (" .. tostring(why) .. ")")
		for k = 11, #Config.Story.missions do
			W.StoryPlan.clear(story, k)
		end
		local ok2 = W.Mission.enter(player, 3, true)
		check(ok2, "and opens once it is")
	end)

	test("Missions walk: LEAVE with the choice card up sends the hero home", function()
		if not placePath then
			return
		end
		for _, side in { "hero", "villain" } do
			local r = walk(2, side, 1, 1, true)
			check(r.left == true, side .. ": the Safehouse reached its choice")
			check(r.home, side .. ": LEAVE sends the hero home from the choice")
			check(#r.errors == 0, side .. ": no script errors: " .. (r.errors[1] or ""))
		end
	end)
	-- (missions QA 2026-11-23) the walker for tests/mission_qa_test.luau
	return { boot = boot, walk = walk, newPlayer = newPlayer, answer = answer }
end
