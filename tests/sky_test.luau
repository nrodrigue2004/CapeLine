-- Capeline's own skybox (EL 842, nate 2026-11-23: "Maybe a better skybox could help with better bloom" and "make
-- sure the game is still optimized"; art/blender/skybox.py, art/sky/faces.py, art/sky/upload.py, Config.Sky,
-- WorldClient.skyFor). Headless: both sets have all six faces uploaded, the place starts on the day set, the swap
-- follows the sky's clock, and the heavier look (Bloom, SunRays) stays off on the Low preset. ONLY="Skybox" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local serde = require("@lune/serde")

	test("Skybox: day and night faces, the place starts on the day set", function()
		for _, kind in { "day", "night", "cloudy" } do
			for _, f in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
				local id = Config.Sky[kind][f]
				check(type(id) == "number" and id > 0, kind .. " " .. f .. " uploaded")
			end
		end
		local proj = serde.decode("json", fs.readFile("default.project.json"))
		local sky = proj.tree.Lighting.Sky
		check(sky ~= nil and sky["$className"] == "Sky", "a Sky in Lighting")
		for _, f in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
			check(
				sky["$properties"]["Skybox" .. f] == "rbxassetid://" .. tostring(Config.Sky.day[f]),
				"the place's " .. f .. " is the day face"
			)
		end
		local bloom = proj.tree.Lighting.Bloom["$properties"]
		check(
			bloom.Threshold >= 0.9 and bloom.Intensity <= 0.8,
			"bloom on the bright things, not the whole frame"
		)
		check(
			Config.Presets.low.bloom == false and Config.Presets.low.sunRays == false,
			"Low keeps the post effects off"
		)
	end)

	test("Skybox: the swap follows the sky's clock", function()
		local src = fs.readFile("src/client/Controllers/WorldClient.luau")
		check(string.find(src, "WorldClient.skyFor(Lighting.ClockTime)", 1, true) ~= nil, "every light step")
		check(string.find(src, "if kind == skySet then", 1, true) ~= nil, "only when the set changes")
		check(
			string.find(src, "clockTime >= 6.2 and clockTime < 18.2", 1, true) ~= nil,
			"day from dawn to dusk"
		)
		check(
			string.find(src, "Config.Sky :: any).cloudyFor[weather]", 1, true) ~= nil,
			"grey in bad weather"
		)
		local fx = fs.readFile("src/client/Fx/WeatherFx.luau")
		check(string.find(fx, "WorldClient.weatherKind = ", 1, true) ~= nil, "the weather tells the sky")
		for kind in Config.Sky.cloudyFor do
			check(Config.Weather.kinds[kind] ~= nil, "a real weather: " .. kind)
		end
		check(
			not Config.Sky.cloudyFor.clear and not Config.Sky.cloudyFor.heatwave,
			"sunny weathers keep the blue sky"
		)
	end)

	-- Time-of-day light (EL 854): golden hour, sunset, blue hour and pink dawn from Config.World.light
	test("Skybox: time-of-day light keys give golden hour, blue hour and a plain midday", function()
		local WorldClock = (require :: any)("../src/shared/WorldClock")
		local keys = Config.World.light.keys
		for i = 2, #keys do
			check(keys[i].at > keys[i - 1].at, "keys sorted by hour")
		end
		local noon = WorldClock.lightKey(keys, 12)
		check(noon.shift[1] == 0 and noon.shift[3] == 0, "midday has no colour shift")
		local gold = WorldClock.lightKey(keys, 17.2)
		check(gold.shift[1] > gold.shift[3] + 60, "golden hour is warm")
		check(gold.tint[1] > gold.tint[3], "golden hour grade is warm")
		local blue = WorldClock.lightKey(keys, 19.4)
		check(blue.shift[3] > blue.shift[1] and blue.tint[3] > blue.tint[1], "blue hour is cool")
		local dawn = WorldClock.lightKey(keys, 5.7)
		check(dawn.shift[1] > dawn.shift[2], "dawn is pink")
		local mid = WorldClock.lightKey(keys, 0.5)
		check(mid.ambient[3] > mid.ambient[1], "night ambient stays cool past midnight")
		-- smooth: no jump anywhere across the day
		local prev = WorldClock.lightKey(keys, 0)
		for h = 0.05, 24, 0.05 do
			local k = WorldClock.lightKey(keys, h)
			for _, f in { "ambient", "shift", "tint" } do
				for c = 1, 3 do
					check(math.abs(k[f][c] - prev[f][c]) < 12, "smooth at " .. h)
					check(k[f][c] >= 0 and k[f][c] <= 255, "in range")
				end
			end
			prev = k
		end
		local src = fs.readFile("src/client/Controllers/WorldClient.luau")
		check(
			string.find(src, "WorldClock.lightKey(L.keys, Lighting.ClockTime)", 1, true) ~= nil,
			"applied each light step"
		)
		check(string.find(src, "ColorShift_Top", 1, true) ~= nil, "the sunlit tint")
	end)

	-- Night glow (EL 856): windows, neon and lamps bloom after dusk, never at midday
	test("Skybox: the night glow raises bloom after dusk and leaves midday alone", function()
		local WorldClock = (require :: any)("../src/shared/WorldClock")
		local keys = Config.World.light.keys
		local noon, night = WorldClock.lightKey(keys, 12), WorldClock.lightKey(keys, 23)
		check(noon.bloom == 0 and noon.glow == 0, "midday unchanged")
		check(
			night.bloom > 0.3 and night.glow > 0.05 and night.glow < 0.25,
			"night glows, threshold stays high"
		)
		local src = fs.readFile("src/client/Fx/WeatherLook.luau")
		check(
			string.find(src, "tod.glow", 1, true) ~= nil and string.find(src, "tod.bloom", 1, true) ~= nil,
			"applied"
		)
		local M = Config.Weather.motes
		check(M.rate.low == 0 and M.rate.medium > 0 and M.rate.high >= M.rate.medium, "motes by preset")
		check(
			string.find(src, "tod.haze", 1, true) ~= nil and string.find(src, "look.rain", 1, true) ~= nil,
			"motes follow the haze"
		)
		check(
			WorldClock.lightKey(keys, 12).haze == 0 and WorldClock.lightKey(keys, 17.8).haze > 0.4,
			"golden hour hazy"
		)
	end)

	test("Skybox: lightning lights the city and Reduce flashing tones it down", function()
		local L = Config.Weather.lightning
		check(L.exposure > 0 and L.exposure <= 1.5, "an exposure kick, not a white-out")
		check(L.reduced > 0 and L.reduced < 1, "Reduce flashing scales it down")
		check(#L.color == 3, "a flash colour")
		local fx = fs.readFile("src/client/Fx/WeatherFx.luau")
		check(
			string.find(fx, "Lighting.ExposureCompensation = flash * L.exposure", 1, true) ~= nil,
			"the exposure"
		)
		check(string.find(fx, "CombatFx.reduceFlashing", 1, true) ~= nil, "Reduce flashing honoured")
		local wc = fs.readFile("src/client/Controllers/WorldClient.luau")
		check(string.find(wc, "WorldClient.flashLight", 1, true) ~= nil, "the sunlit faces flash")
	end)

	test("Skybox: rain soaks the streets and they dry; puddles are seeded and only off Low", function()
		local WeatherPlan = (require :: any)("../src/shared/WeatherPlan")
		local W = Config.Weather
		local wet = 0
		for _ = 1, 20 * 60 do
			wet = WeatherPlan.wetness(W, wet, 1, 1 / 60)
		end
		check(wet > 0.4 and wet < 0.6, "about half soaked after 20 s of rain")
		for _ = 1, 30 * 60 do
			wet = WeatherPlan.wetness(W, wet, 1.6, 1 / 60)
		end
		check(wet == 1, "a storm soaks fully, never past 1")
		for _ = 1, 60 * 60 do
			wet = WeatherPlan.wetness(W, wet, 0, 1 / 60)
		end
		check(wet > 0.4 and wet < 0.6, "drying is slower than soaking")
		local have = 0
		for cx = -20, 19 do
			for cz = -20, 19 do
				local ox, oz, d, turn = WeatherPlan.puddle(W, cx, cz)
				local ox2 = WeatherPlan.puddle(W, cx, cz)
				check(ox == ox2, "the same puddle every time")
				if ox then
					have += 1
					check(ox > 0 and ox < 1 and oz > 0 and oz < 1, "inside its cell")
					check(d >= W.wet.size[1] and d <= W.wet.size[2] and turn >= 0, "a sensible size")
				end
			end
		end
		local share = have / 1600
		check(math.abs(share - W.wet.chance) < 0.08, "about `chance` of cells have one: " .. share)
		check(W.wet.puddles.low == 0, "no puddles on Low")
		local fx = fs.readFile("src/client/Fx/WeatherFx.luau")
		check(string.find(fx, "WetStreets.step(", 1, true) ~= nil, "WeatherFx runs it")
	end)

	test("Skybox: street lamps light the pavement at night, none on Low", function()
		local L = Config.Life.lamps
		check(L.count.low == 0 and L.count.medium > 0 and L.count.high >= L.count.medium, "counts by preset")
		check(L.from > 17 and L.to < 7, "dusk to dawn")
		local src = fs.readFile("src/client/Fx/LampGlow.luau")
		check(string.find(src, "s.Shadows = false", 1, true) ~= nil, "no shadow cost")
		check(string.find(src, 'CityProps.nearBuilt("StreetLamp"', 1, true) ~= nil, "the nearest built lamps")
		local init = fs.readFile("src/client/init.client.luau")
		check(string.find(init, "LampGlow.init()", 1, true) ~= nil, "started")
	end)

	-- (2026-11-23, nate: "theres like a really large transparent square in the sky") the top face was the floor view
	test("Skybox: the top face looks up (a Blender camera at rest looks down)", function()
		local src = fs.readFile("art/blender/skybox.py")
		check(
			string.find(src, '"up": (math.radians(180), 0, 0)', 1, true) ~= nil,
			"the up camera turned to the sky"
		)
		check(string.find(src, '"dn": (0, 0, 0)', 1, true) ~= nil, "the down camera at rest")
		local proj = serde.decode("json", fs.readFile("default.project.json"))
		local sky = proj.tree.Lighting.Sky["$properties"]
		check(sky.SkyboxUp == "rbxassetid://" .. tostring(Config.Sky.day.Up), "the place's top face")
	end)

	-- (2026-11-23, nate: "attempt to index nil with number error for shop, its empty") every product card's owned
	-- check works on the device's profile view (ShopHud.profileView), the Exotic weapons' cards included
	test("Shop: every product card reads the device's profile view", function()
		local ShopRules = (require :: any)("../src/shared/ShopRules")
		local PS = (require :: any)("../src/shared/ProfileSchema")
		local function w(n)
			return table.create(n, 0)
		end
		local view = {
			pieces = w(PS.PIECE_WORDS),
			emotes = w(PS.SMALL_WORDS),
			weaponsOwned = w(PS.WEAPON_WORDS),
			purchases = { passes = {}, slots = 0, tints = 0, receipts = {} },
			mmo = { travel = w(2) },
			pass = { season = 0, paid = false },
		}
		for key in Config.Shop.products do
			local ok, err = pcall(ShopRules.owned, Config, view, key)
			check(ok, key .. ": " .. tostring(err))
			local ok2, err2 = pcall(ShopRules.available, Config, view, key)
			check(ok2, key .. " available: " .. tostring(err2))
		end
		local hud = fs.readFile("src/client/Ui/ShopHud.luau")
		check(
			string.find(hud, "weaponsOwned = bitset(p.weaponsOwned", 1, true) ~= nil,
			"the view carries weaponsOwned"
		)
	end)
	-- Boss entrances and staggers (EL 882): orchestral stingers from the Music atlas; the boss name card plays one
	test(
		"Sounds: boss entrance and stagger stingers are recorded and the boss card plays the entrance",
		function()
			local SoundPick = (require :: any)("../src/shared/SoundPick")
			for _, key in { "bossIntro", "bossStagger" } do
				local row = Config.Audio.sounds[key]
				check(row ~= nil and row.clip == "orch_" .. key, key .. " is an orchestral stinger")
				local p = SoundPick.resolve(Config, row)
				check(p ~= nil and #p.regions >= 1, key .. " is recorded")
			end
			local src = fs.readFile("src/client/Ui/CinemaHud.luau")
			check(
				string.find(src, 'AudioController.play("bossIntro")', 1, true) ~= nil,
				"the boss card plays it"
			)
		end
	)
	-- Citizens' cheer is motion capture (EL 212)
	test("Citizens: the cheer plays the captured cheer over the walk", function()
		local NpcAnim = (require :: any)("../src/shared/NpcAnim")
		local c = NpcAnim.CLIPS.mocapCheer
		check(c ~= nil and c.dur > 1, "the captured cheer is a clip")
		local a = NpcAnim.sample("mocapCheer", c.dur * 0.5)
		check(a.LeftShoulder ~= nil and a.RightShoulder ~= nil, "it moves both arms")
		local src = fs.readFile("src/client/Controllers/CitizenRenderer.luau")
		check(string.find(src, 'NpcAnim.sample("mocapCheer"', 1, true) ~= nil, "the renderer plays it")
	end)
	-- Emotes the capture library lacks move too (EL 214): keyed clips from rest into the pose and on
	test("Emotes: every emote without a capture plays keyed motion into its pose", function()
		local EmoteMotion = (require :: any)("../src/shared/EmoteMotion")
		local EmotePoses = (require :: any)("../src/shared/EmotePoses")
		local NpcAnim = (require :: any)("../src/shared/NpcAnim")
		for id = 1, 25 do
			local name = EmotePoses.MOTION[id] or EmoteMotion.BY_ID[id]
			check(name ~= nil and NpcAnim.CLIPS[name] ~= nil, "emote " .. id .. " moves")
		end
		for id, name in EmoteMotion.BY_ID do
			local start = NpcAnim.sample(name, 0)
			for _, a in start do
				check(math.abs(a[1]) + math.abs(a[2]) + math.abs(a[3]) < 0.01, name .. " starts at rest")
			end
			local mid = NpcAnim.sample(name, 1.2)
			for joint, p in EmotePoses.POSES[id] do
				local a = mid[joint]
				check(
					a ~= nil and math.abs(a[3] - p[3]) < 45 and math.abs(a[1] - p[1]) < 45,
					name .. " reaches its pose"
				)
			end
		end
		check(
			string.find(fs.readFile("src/client/Fx/EmoteFx.luau"), "EmoteMotion.BY_ID[id]", 1, true) ~= nil,
			"EmoteFx plays them"
		)
	end)
	-- Mission start and end shots (EL 842)
	test("Cinema: missions open on a sweeping shot with their card and end on an orbit", function()
		local M = Config.Cinema.missionShots
		check(M.start.seconds >= 2 and M.start.seconds <= 5 and M.finish.seconds <= 5, "short shots")
		check(
			M.start.back > M.start.endBack and M.start.up > M.start.endUp,
			"from high and far to the shoulder"
		)
		check(Config.Audio.sounds[M.sting] ~= nil, "the sting is a sound row")
		local src = fs.readFile("src/client/Fx/MissionShots.luau")
		check(
			string.find(src, 'owner = "client"', 1, true) ~= nil,
			"a device scene: quiet moments only, a hit stops it"
		)
		check(string.find(src, "def.opening", 1, true) ~= nil, "never the prologue")
		check(string.find(src, '"cameraMotion"', 1, true) ~= nil, "off with Camera motion Off")
		check(
			string.find(fs.readFile("src/client/init.client.luau"), "MissionShots.init()", 1, true) ~= nil,
			"started"
		)
	end)
	-- Boss arena dressing (EL 888)
	test("ArenaDress: barricades, police lamps and searchlights ring a live boss's arena", function()
		local A = Config.Cinema.arena
		check(A.lamps.low == 0 and A.lights.low == 0, "Low: no lamps or beams")
		for _, p in { "low", "medium", "high" } do
			check(A.barricades[p] >= A.lamps[p], p .. ": lamps sit on barricades")
		end
		check(A.ring >= 1 and A.near > A.ring, "on the arena's edge, drawn only near it")
		check(A.beam.night < A.beam.day, "brighter at night")
		local src = fs.readFile("src/client/Fx/ArenaDress.luau")
		check(string.find(src, "Enum.Material.Water", 1, true) ~= nil, "never on the water")
		check(string.find(src, "CanQuery = false", 1, true) ~= nil, "no collision or queries")
		check(
			string.find(src, "BossCinema", 1, true) == nil and string.find(src, "BossRig", 1, true) == nil,
			"boss motion untouched"
		)
		check(
			string.find(fs.readFile("src/client/init.client.luau"), "ArenaDress.init()", 1, true) ~= nil,
			"started"
		)
	end)
	-- City detail near mission spots (EL 888)
	test("SiteDress: lamps, cables, boards and flags round the mission sites' permanent pieces", function()
		local SiteDress = require("../src/shared/SiteDress")
		local S = Config.Life.sites
		check(S.lights.low == 0, "Low: no lights")
		local plan = SiteDress.plan(Config)
		local by = {}
		for _, site in plan do
			by[site.name] = site
			for _, it in site.items do
				check(it.sx > 0 and it.sy > 0 and it.sz > 0, site.name .. ": a real size")
				local d = math.sqrt((it.cx - site.x) ^ 2 + (it.cz - site.z) ^ 2)
				check(d < S.near - 100, site.name .. ": drawn while near")
				check(it.kind ~= "sign" or (it.text ~= nil and it.faces ~= nil), "signs carry fixed text")
				if it.ground then
					local inside = false
					for _, c in Config.MapSites.sites[site.name].clear or {} do
						inside = inside or math.sqrt((it.cx - c.x) ^ 2 + (it.cz - c.z) ^ 2) <= c.r
					end
					check(inside, site.name .. ": ground pieces stand on its cleared ground")
				end
			end
		end
		check(by.bridge and by.tower and by.factory, "all three pieces dressed")
		local lamps, bulbs = 0, 0
		for _, it in by.bridge.items do
			lamps += if it.color == "lamp" then 1 else 0
			bulbs += if it.color == "bulb" then 1 else 0
		end
		check(lamps >= 12 and bulbs >= 40, "lamps down both edges and bulbs on the cables")
		local src = fs.readFile("src/client/Fx/SiteDress.luau")
		check(
			string.find(src, "CanCollide = false", 1, true) ~= nil
				and string.find(src, "CanQuery = false", 1, true) ~= nil,
			"never in the way"
		)
		check(
			string.find(fs.readFile("src/client/init.client.luau"), "SiteDress.init()", 1, true) ~= nil,
			"started"
		)
	end)
	-- Every path move's own cast and hit (EL 888)
	test("Sounds: every path move casts and hits with its own recording", function()
		local Clips = Config.AudioClips
		check((Clips.atlases.Moves or 0) > 0, "the Moves atlas is uploaded")
		local last = 0
		for _, c in Clips.clips do
			if c[1] == "Moves" then
				last = math.max(last, c[2] + c[3])
			end
		end
		check(last < 420, "the Moves atlas is under Roblox's 7 minutes")
		local n = 0
		for id, a in Config.Abilities.list do
			-- held sweeps (Searing Gaze, Rime Breath, EL 886) play their own beam and breath loops instead
			if a.set ~= "Weapon" and a.slot ~= "super" and not a.sweep and Config.Audio.paths[a.set] then
				local rows = Config.Audio.moves[id]
				check(rows ~= nil and rows.cast ~= nil, id .. ": its own cast row")
				if rows and rows.cast then
					local clip = rows.cast.clip
					check(
						Clips.clips[clip] ~= nil or Clips.clips[clip .. "_1"] ~= nil,
						id .. ": its cast is recorded"
					)
				end
				n += 1
			end
		end
		check(n >= 150, "every path's moves")
		local seen = {}
		for id in Config.MoveSounds.moves do
			local c = Clips.clips[id .. "_cast"]
			check(c ~= nil and c[1] == "Moves", id .. ": in the Moves atlas")
			local key = c and (tostring(c[2]))
			check(key == nil or not seen[key], id .. ": a recording of its own")
			if key then
				seen[key] = true
			end
		end
	end)

	test(
		"Skybox: outskirts houses have windows, a porch and a chimney that break with them (EL 263)",
		function()
			local WorldMap = require("../src/shared/WorldMap")
			local world = WorldMap.build(Config, 1)
			local houses, dressed, loose = 0, 0, 0
			for _, plan in world.tilePlans do
				local byBid: { [number]: { band: number, ledge: number } } = {}
				for _, b in plan.boxes do
					local part = if b.kind == "band"
						then "band"
						elseif b.look == "Chimney" or b.look == "PorchRoof" then "ledge"
						else nil
					if b.bid and part then
						local e = byBid[b.bid] or { band = 0, ledge = 0 }
						byBid[b.bid] = e
						e[part] += 1
					elseif not b.bid and b.kind == "band" then
						loose += 1
					end
				end
				for _, b in plan.boxes do
					if b.look == "HouseDoor" then
						houses += 1
						local e = byBid[b.bid or -1]
						if e and e.band >= 4 and e.ledge >= 2 then
							dressed += 1
						end
					end
				end
			end
			check(houses > 500, "outskirts houses: " .. houses)
			-- barns (their doors are HouseDoor too) keep plain walls
			check(dressed >= houses * 0.75, string.format("%d of %d doors' houses dressed", dressed, houses))
			check(loose == 0, "no window row is left floating when a house breaks: " .. loose)
		end
	)
end
