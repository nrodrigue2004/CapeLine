-- gaps124 (nate 2026-12-18, the prologue's jump QTE: "he wasnt jumping onto the proper locations", "like he was going
-- through buildings"): every jump lands on the real roof and its arc clears the real city. ONLY="Gaps124"
local fs = require("@lune/fs")

return function(env: any)
	local test, check, Config = env.test, env.check, env.Config
	local PrologueCine = require("../src/shared/PrologueCine")
	local Remotes = require("../src/shared/Remotes")
	local P = Config.Story.opening.qte.path

	-- a toy city: boxes { x0, x1, z0, z1, top } on flat ground at 0
	local function city(boxes: { { number } })
		local function topAt(x: number, z: number): number
			local best = 0
			for _, b in boxes do
				if x >= b[1] and x <= b[2] and z >= b[3] and z <= b[4] then
					best = math.max(best, b[5])
				end
			end
			return best
		end
		local function probe(x: number, _y: number, z: number): number?
			return topAt(x, z)
		end
		local function blocked(a: { number }, b: { number }): boolean
			for i = 0, 20 do
				local f = i / 20
				local x, y, z = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f
				if y < topAt(x, z) - 0.01 then
					return true
				end
			end
			return false
		end
		return probe, blocked
	end

	test("Gaps124 prologue jump: the landing is the real roof, stepping round a hut", function()
		-- the route says a roof at 40; the built roof is 41.5, with a 6-stud hut on its middle
		local probe = city({ { -10, 10, -10, 10, 41.5 }, { -2, 2, -2, 2, 47.5 } })
		local spot = PrologueCine.landSpot(P, { 0, 40, 0 }, probe)
		check(math.abs(spot[2] - 41.5) < 1e-6, "lands on the real roof height: " .. spot[2])
		check(math.abs(spot[1]) > 2 or math.abs(spot[3]) > 2, "beside the hut, not inside or on it")
		local plain = PrologueCine.landSpot(P, { 0, 40, 0 }, city({ { -10, 10, -10, 10, 39 } }))
		check(
			plain[1] == 0 and plain[3] == 0 and plain[2] == 39,
			"a clean roof: its own spot, its real height"
		)
		local none = PrologueCine.landSpot(P, { 0, 40, 0 }, function()
			return nil
		end)
		check(none[1] == 0 and none[2] == 40 and none[3] == 0, "no city found: the route's point")
	end)

	test("Gaps124 prologue jump: an arc over a taller building between the roofs is lifted clear", function()
		-- roof A (top 30) at x -20, roof B (top 30) at x 20, a 44-stud tower between them at x -4 to 4
		local _, blocked = city({ { -26, -14, -6, 6, 30 }, { 14, 26, -6, 6, 30 }, { -4, 4, -20, 20, 44 } })
		local h, clear = PrologueCine.clearArc(P, { -20, 30, 0 }, { 20, 30, 0 }, 6, 3, blocked, 0.08)
		check(clear, "a clear arc found")
		check(h > 6, "lifted from 6 to " .. h)
		local peak = PrologueCine.arcAt({ -20, 30, 0 }, { 20, 30, 0 }, h, 0.5)
		check(peak[2] + 3 >= 44, "the body passes over the tower")
		local h0, c0 = PrologueCine.clearArc(P, { -20, 30, 0 }, { 20, 30, 0 }, 6, 3, function()
			return false
		end)
		check(h0 == 6 and c0, "an open hop keeps its height")
		local hx, cx = PrologueCine.clearArc(P, { 0, 0, 0 }, { 10, 0, 0 }, 4, 3, function()
			return true
		end)
		check(not cx and hx - 4 <= P.raiseMax, "a wall it cannot clear stops at raiseMax")
	end)

	test("Gaps124 prologue jump: the device uses the real city for every arc", function()
		local q = fs.readFile("src/client/Fx/PrologueQte.luau")
		for _, needle in
			{
				"PrologueCine.landSpot(P, to, probe)",
				"PrologueCine.clearArc(P, here, to, height, up",
				"ledgeOnWall(here, to, up)",
				"settle(m.seg, m.to)",
				"MoveController.travel(at, time, true)",
				"PrologueFx.slowLeap(time)",
			}
		do
			check(string.find(q, needle, 1, true) ~= nil, "PrologueQte: " .. needle)
		end
		-- the QTE prompt is back to how it was (nate: "put it back to how it was")
		local hud = fs.readFile("src/client/Ui/QteHud.luau")
		check(string.find(hud, 'Name = "Ring"', 1, true) == nil, "the old prompt plate")
	end)
	test(
		"Audit: the headless audit finds nothing Critical or High (tests/audit.luau, notes/Audit Report.md)",
		function()
			local Audit = require("./audit")
			local findings, counts = Audit.run(Config)
			local bad = {}
			for _, f in findings do
				if f.sev == "Critical" or f.sev == "High" then
					table.insert(bad, f.sev .. " " .. f.area .. ": " .. f.what .. " (" .. f.where .. ")")
				end
			end
			check(#bad == 0, #bad .. " Critical or High: " .. table.concat(bad, " | "))
			check((counts["prologue moves"] or 0) >= 400, "the prologue's moves were checked")
			check(
				(counts["side quest sites placed"] or 0) >= 400,
				"every side quest site was placed on 5 cities"
			)
			check((counts["robot names checked"] or 0) >= 500, "every named robot was checked")
			local dev = fs.readFile("src/server/Services/DevService.luau")
			check(
				string.find(dev, "autotest = function", 1, true) ~= nil,
				"the Dev panel's AUTO-TEST ALL command"
			)
			local panel = fs.readFile("src/client/Ui/DevPanel.luau")
			check(string.find(panel, '"AUTO-TEST ALL"', 1, true) ~= nil, "the AUTO-TEST ALL button")
		end
	)
	test("Gaps125 launch: library music by district, mouse camera speed, AFK, LIVE CHECK", function()
		local MusicPlan = require("../src/shared/MusicPlan")
		local M, C = Config.Audio.music, Config.Audio.musicContext
		local function lib(ctx)
			return MusicPlan.library(Config, MusicPlan.pick(Config, ctx), ctx)
		end
		for d, row in C.city do
			check(
				M[row] ~= nil and (M[row].asset or 0) > 0 and M[row].clip == false,
				d .. ": a library piece"
			)
			check(lib({ district = d }) == row, d .. ": its calm piece by day")
		end
		check(lib({ night = true, district = "Docks" }) == C.cityNight, "one quiet piece at night")
		check(lib({ district = "Nowhere" }) == C.city.Downtown, "outside a district: Downtown's piece")
		check(lib({ mission = true }) == C.libraryFor.mission, "a mission's fuller piece")
		-- (gaps133) fights and bosses play our own orchestral battle loops, not the calm library pieces
		check(lib({ boss = true }) == "boss", "a boss: our own boss theme")
		check(lib({ hitAgo = 1, district = "Docks" }) == "combat", "a fight: our own battle loop")
		check(lib({ opening = "ceremony" }) == "ceremony", "the prologue keeps our own music")
		check(lib({ override = "victory" }) == "victory", "the film's own pick stays")
		for _, row in C.libraryFor do
			check(
				M[row] ~= nil and (M[row].asset or 0) > 0 and type(M[row].name) == "string",
				row .. ": named"
			)
			check(M[row].volume <= 0.4, row .. ": restrained")
		end
		C.library = false
		check(lib({ district = "Uptown" }) == "patrolDay", "library off: our own loops")
		C.library = true
		local ac = fs.readFile("src/client/Controllers/AudioController.luau")
		check(
			string.find(ac, "MusicPlan.library(Config, want, ctx)", 1, true) ~= nil,
			"the device asks for it"
		)
		-- settings: graphics, sounds, colour-safe markers, sensitivity
		local ids = {}
		for _, k in Config.Settings.keys do
			ids[k.id] = k
		end
		for _, id in { "preset", "music", "sfx", "padSens", "mouseSens", "reduceFlashing", "textSize" } do
			check(ids[id] ~= nil, "the setting " .. id)
		end
		check(
			ids.mouseSens.mouse == true and #Config.Settings.keys <= 64,
			"mouse camera speed, with a mouse only"
		)
		check(
			string.find(
				fs.readFile("src/client/Controllers/SettingsClient.luau"),
				"MouseDeltaSensitivity",
				1,
				true
			) ~= nil,
			"it sets the mouse's speed"
		)
		-- AFK
		local afk = fs.readFile("src/server/Services/AfkService.luau")
		check(string.find(afk, "player.Idled:Connect", 1, true) ~= nil, "Roblox's idle signal")
		check(Config.Safety.afk.move > 0 and Config.Safety.afk.every > 0, "AFK numbers")
		local boss = fs.readFile("src/server/Services/BossService.luau")
		check(
			string.find(boss, 'player:GetAttribute("Afk") ~= true', 1, true) ~= nil,
			"the boss never lands for nobody"
		)
		check(
			string.find(fs.readFile("src/client/Ui/Plates.luau"), '"AFK"', 1, true) ~= nil,
			"the plate says AFK"
		)
		local boot = fs.readFile("src/server/init.server.luau")
		check(
			string.find(boot, 'boot("AfkService", AfkService.init)', 1, true) ~= nil
				and string.find(boot, 'boot("AutoTest", AutoTest.init)', 1, true) ~= nil,
			"the server boots AFK and LIVE CHECK"
		)
		check(Remotes.LiveCheck ~= nil and Remotes.LiveCheck.dir == "C2S", "the LiveCheck remote")
		-- gaps145 (nate on the published game: "live check button is showing"): off for release
		check(Config.Dev.liveCheck == false, "LIVE CHECK is off in the release build")
		check(
			string.find(
				require("@lune/fs").readFile("src/server/Services/AutoTest.luau"),
				"if not Config.Dev.liveCheck then",
				1,
				true
			) ~= nil,
			"AutoTest marks no owner while it is off"
		)
	end)
	test(
		"Gaps127: the rail yard's 74 imported meshes are in every build and cover every yard look",
		function()
			local roblox = require("@lune/roblox")
			local SetPieceKit = require("../src/shared/SetPieceKit")
			local PocketLayout = require("../src/shared/PocketLayout")
			local m = roblox.deserializeModel(fs.readFile("art/models/RailYard.rbxm"))[1]
			local have: { [string]: boolean } = {}
			local n = 0
			for _, d in m:GetDescendants() do
				if d:IsA("MeshPart") then
					check(
						tonumber(string.match(d.MeshId, "%d+$") or "0") :: number > 0,
						d.Name .. " has its mesh id"
					)
					have[d.Name] = true
					n += 1
				end
			end
			check(n == 74, "74 meshes (" .. n .. ")")
			for look, fit in Config.RailYardArt do
				for name in fit do
					check(have[name] == true, look .. ": " .. name .. " imported")
				end
				check(
					SetPieceKit.ready(Config, look, function(x)
						return have[x] == true
					end),
					look .. " draws as meshes"
				)
			end
			local project = fs.readFile("default.project.json")
			check(
				string.find(project, '"RailYard": { "$path": "art/models/RailYard.rbxm" }', 1, true) ~= nil,
				"Rojo maps it"
			)
			-- every yard placement of a rail yard look is drawn (the tram carriages come from Art.Vehicles)
			local l = PocketLayout.build(Config, PocketLayout.subwayIndex(Config), "subway")
			local drawn = SetPieceKit.drawn(Config, l.art, function(x)
				return have[x] == true
			end)
			local yard, shown = 0, 0
			for i, pl in l.art or {} do
				if Config.RailYardArt[pl.look] then
					yard += 1
					if drawn[i] then
						shown += 1
					end
				end
			end
			check(yard > 0 and shown == yard, string.format("%d of %d yard placements drawn", shown, yard))
		end
	)

	-- gaps128 (nate 2026-12-19: "npcs in capeline kinda just floating ... at least give them believable idle poses",
	-- "i mean quest givers"; then on Tidal surge: "i bring them out of water. nothing happens ... why dont i, the
	-- player, know that?")
	local NpcAnim = require("../src/shared/NpcAnim")
	local EventPlan = require("../src/shared/EventPlan")
	local IncidentSpots = require("../src/shared/IncidentSpots")
	local WorldMap = require("../src/shared/WorldMap")
	local Rng = require("../src/shared/Rng")
	local function src(path: string): string
		return fs.readFile(path)
	end
	local function has(text: string, bit: string, what: string)
		check(string.find(text, bit, 1, true) ~= nil, what)
	end

	test(
		"Gaps128: the givers' living stand (four stances, breathing, a weight shift, never in step)",
		function()
			local seen = {}
			for i = 0, 99 do
				seen[NpcAnim.stance(i / 100)] = true
			end
			for _, k in NpcAnim.STANCES do
				check(seen[k] == true, k .. " is picked by some seeds")
			end
			for _, seed in { 0.05, 0.3, 0.55, 0.8 } do
				local a = NpcAnim.stand(seed, 1)
				local b = NpcAnim.stand(seed, 2.7)
				local moved = false
				for _, j in
					{ "Root", "Waist", "Neck", "RightShoulder", "LeftShoulder", "RightHip", "LeftKnee" }
				do
					check(a[j] ~= nil, NpcAnim.stance(seed) .. " poses " .. j)
					for t = 0, 30, 0.5 do
						for _, v in NpcAnim.stand(seed, t)[j] do
							check(v == v and math.abs(v) < 60, j .. " stays a believable angle")
						end
					end
					for n = 1, 3 do
						if math.abs((a[j][n] or 0) - (b[j][n] or 0)) > 0.05 then
							moved = true
						end
					end
				end
				check(moved, NpcAnim.stance(seed) .. " breathes and sways (not a still pose)")
			end
			-- a hip stance moves the weight over to the other leg now and then, and back
			local seed = 0.05
			check(NpcAnim.stance(seed) == "weightRight", "seed 0.05 stands on the right leg")
			local right, left = 0, 0
			for t = 0, 60, 0.25 do
				local p = NpcAnim.stand(seed, t)
				if p.LeftKnee[1] < -10 then
					right += 1 -- the left knee soft: the weight on the right
				elseif p.RightKnee[1] < -10 then
					left += 1
				end
			end
			check(
				right > left and left > 0,
				string.format("weight mostly right (%d), over to the left at times (%d)", right, left)
			)
			-- two givers never breathe in step
			local x, y = NpcAnim.stand(0.31, 4).Waist[1], NpcAnim.stand(0.62, 4).Waist[1]
			check(math.abs(x - y) > 0.01, "two seeds breathe apart")
			local g = src("src/client/Controllers/NpcGestures.luau")
			has(g, "NpcAnim.stand(p.stand, now + p.clock", "NpcGestures plays the stand under every gesture")
			has(
				g,
				"local function hold(p: Person)",
				"past the animated few they hold their stance, not the bind pose"
			)
			has(g, "math.atan2(-d.X, -d.Z)", "the head turns to a hero who comes over")
		end
	)

	test("Gaps128: every quest giver stands on the real ground (no float, no sinking)", function()
		local kit = src("src/server/Services/SiteKit.luau")
		has(
			kit,
			"function SiteKit.settle(m: Model, feetY: number",
			"SiteKit.settle casts down to what is there"
		)
		has(kit, "settleRay.IgnoreWater = true", "never on water")
		has(kit, "SiteKit.settle(m, pos.Y) -- gaps128", "stranded citizens settle")
		has(
			kit,
			"c.model:PivotTo(c.rest)",
			"a dropped carry stands back as they stood (not sunk to the waist)"
		)
		local sq = src("src/server/Services/SideQuestService.luau")
		local n = 0
		for _ in string.gmatch(sq, "SiteKit%.settle%(") do
			n += 1
		end
		check(n >= 3, "side quest givers, relay posts and witnesses settle (" .. n .. ")")
		local ms = src("src/server/Services/MissionService.luau")
		has(
			ms,
			"NpcRig.place(rig, CFrame.new(v3(p, -3))",
			"a mission's talk person stands on the floor, not 1.5 up"
		)
		has(ms, "SiteKit.settle(rig.model, p[2] - 3, nil, 5.5, 4)", "and settles on what is there")
		has(ms, 'rig.model:SetAttribute("Gesture", "giver")', "with the givers' living idle")
		local gc = src("src/client/Controllers/GuideClient.luau")
		has(gc, "feet = onFloor(feet, rig.model)", "Lodestar stands on the floor")
		has(gc, 'CollectionService:AddTag(rig.model, "NpcGesture")', "with the same idle")
	end)

	test(
		"Gaps128: Tidal surge: nobody on the harbour's water, the boats marked, what to do on screen",
		function()
			local w = WorldMap.build(Config, 202647)
			local B = Config.City.docks.basin
			local rng = Rng.new(7)
			local d = Config.Events.events.TidalSurge
			local wet = 0
			for _ = 1, 30 do
				local x, z = EventPlan.place(Config, d, rng)
				for _, r in { { 0, 110 }, { 150, 220 }, { 180, 220 } } do
					for _ = 1, 4 do
						local s = IncidentSpots.find(Config, w, "street", x, z, r[1], r[2], rng)
						local px, pz = if s then s.x else x, if s then s.z else z
						if not s then
							local gx, _, gz = IncidentSpots.groundNear(Config, w, x, z, r[2], rng)
							px, pz = gx, gz
						end
						if px > B.minX and px < B.maxX and pz > B.minZ and pz < B.maxZ then
							wet += 1
						end
					end
				end
			end
			check(wet == 0, wet .. " citizens or boats on the harbour basin's water")
			check(IncidentSpots.wet(Config, w, 600, 700, 0), "the basin counts as water")
			-- the carrier's device is told where to go, and draws it
			local kit = src("src/server/Services/SiteKit.luau")
			has(kit, 'player:SetAttribute("RescueTo", at)', "the server names the drop-off while carrying")
			local hud = src("src/client/Ui/WorldHud.luau")
			has(hud, "CARRY TO SAFETY", "the tracker says what to do")
			has(hud, '"Green circle"', "and where")
			has(hud, 'p.Name = "Pillar"', "a green pillar over the drop-off")
			has(hud, '"DROP-OFF"', "and a marker with how far")
			-- every event says what to do on its tracker row, both sides, short enough to read
			for id in Config.Events.events do
				for _, side in { "hero", "villain" } do
					local h = EventPlan.hint(Config.Events, id, side)
					check(h ~= "" and #h <= 24, id .. " " .. side .. ": " .. h)
				end
			end
			check(EventPlan.pointName(Config.Events, "TidalSurge") == "BOAT", "the boats are marked")
			check(EventPlan.pointName(Config.Events, "HarbourFog") == "BOAT", "the fog's boats too")
			check(EventPlan.pointName(Config.Events, "Blackout") == "GENERATOR", "the generators")
			check(EventPlan.pointName(Config.Events, "StadiumLockdown") == "GATE", "the gates")
			check(EventPlan.pointName(Config.Events, "PowerPlantOverload") == "CLAMP", "the clamps")
			local ev = src("src/server/Services/EventService.luau")
			has(ev, "points(ev), -- gaps128", "the packet carries the pieces still to do")
			has(hud, "EventPlan.hint(Config.Events, ev.id, State.hero.side)", "the row shows the hint")
		end
	)

	test(
		"Gaps128: side quest marks lead to the next thing to do (a carry's person, a fetch's next piece)",
		function()
			local sq = src("src/server/Services/SideQuestService.luau")
			has(
				sq,
				'goal.st.kind == "carry" and person and person.state == "stuck"',
				"a carry marks the person first"
			)
			has(sq, "if not h.taken then", "a fetch marks the next piece still lying there")
			has(sq, "goal.person = person", "the carry keeps its person")
			has(sq, "table.insert(goal.pickups, h)", "the fetch keeps its pieces")
		end
	)

	-- gaps147 (nate made Quick Swap and 2x Credits and Renown as developer products): sold once, kept for life
	test("gaps147: the two passes made as developer products grant once and stay", function()
		local ShopRules = require("../src/shared/ShopRules")
		local ProfileSchema = require("../src/shared/ProfileSchema")
		local S = Config.Shop
		local made = 0
		for _, row in S.products do
			if row.id ~= 0 then
				made += 1
			end
		end
		check(made == 54, "all 54 products carry nate's ids (" .. made .. ")")
		for key, row in S.passes do
			check(row.product == true and row.id ~= 0, key .. " is a developer product with its id")
			check(ShopRules.byProductId(Config, row.id) == key, key .. ": its receipt finds it")
			check(ShopRules.byPassId(Config, row.id) == nil, key .. ": never asked as a game pass")
			local p = ProfileSchema.default()
			check(ShopRules.available(Config, p, key, os.time()) == true, key .. " is for sale")
			local ok = ShopRules.grant(Config, p, key, "r-" .. key, os.time())
			check(ok and p.purchases.passes[key] == true, key .. " is kept on the profile")
			local again = ShopRules.grant(Config, p, key, "r-" .. key, os.time())
			check(again == false, key .. ": the same receipt grants nothing")
			local can, why = ShopRules.available(Config, p, key, os.time())
			check(can == false and why == "owned", key .. " is never sold twice")
		end
		check(Config.Pass.startWeek == 2973, "Hero Pass season 1 starts Monday 2026-12-21")
	end)
end
