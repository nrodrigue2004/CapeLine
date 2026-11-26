-- The nineteenth polish pass (2026-11-26): the underwater areas end to end, played as a hero would: getting in and out
-- of the water, swimming on touch and pad, the camera and the look under the surface, every power path's skills under
-- the sea (the table test #20: every damaging skill of every path does something there), the sea robots' torpedoes,
-- the Leviathan Engine over the Trench, the rescues and caches, and the soft-locks (stuck under the seabed, a slot
-- switch mid-rescue). The rules run as plain data; the rest read the code path that was fixed (the Studio checks are
-- notes/Tasks.md 2400-2449). The list is notes/Polish Pass.md ("Nineteenth pass"). Called from tests/run.luau:
--   require("./polish_pass19_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 19" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local DeepLayout = require("../src/shared/DeepLayout")
	local MoveMath = require("../src/shared/MoveMath")
	local CastPlan = require("../src/shared/CastPlan")
	local BossSim = require("../src/shared/BossSim")
	local EnemySim = require("../src/shared/EnemySim")
	local Rng = require("../src/shared/Rng")
	local D = Config.Deep
	local WY = Config.World.coast.waterY
	local A = Config.Abilities

	local cache: { [string]: string } = {}
	local function src(path: string): string
		if not cache[path] then
			cache[path] = fs.readFile(path)
		end
		return cache[path]
	end
	local function has(path: string, needle: string): boolean
		return string.find(src(path), needle, 1, true) ~= nil
	end
	local MC = "src/client/Controllers/MoveController.luau"
	local DC = "src/client/Controllers/DeepClient.luau"
	local CC = "src/client/Controllers/CombatClient.luau"
	local CS = "src/server/Services/CombatService.luau"
	local US = "src/server/Services/UnderwaterService.luau"
	local SS = "src/server/Services/SafehouseService.luau"

	-- a Coral Shelf spot: three bands out from the beach (about 31 deep), and the floor under it
	local half = Config.City.mapSize / 2
	local SX, SZ = 0, half + 330
	local FLOOR = DeepLayout.floorAt(Config, SX, SZ, WY - 5) :: number

	---------------------------------------------------------------------------
	-- Swimming (MoveController)
	---------------------------------------------------------------------------

	test(
		"Polish pass 19 #1: Leap deep under the water swims up; only near the top does it leap out",
		function()
			check(MoveMath.swimLeapsOut(Config.Move, 2), "2 under the top leaps out")
			check(MoveMath.swimLeapsOut(Config.Move, Config.Move.swim.leapOut), "at leapOut it still leaps")
			check(not MoveMath.swimLeapsOut(Config.Move, 10), "10 under swims up")
			check(not MoveMath.swimLeapsOut(Config.Move, nil), "no top above (deep): swims up")
			check(
				has(MC, "not MoveMath.swimLeapsOut(M, feel.swimTop(root.Position))"),
				"the Leap press checks it"
			)
		end
	)

	test(
		"Polish pass 19 #2: swimming, the touch DOWN button reads DIVE, LEAP reads UP, SPRINT goes",
		function()
			local text = src(MC)
			local a = string.find(
				text,
				'if mode == "ground" and feel.swimming() then\n\t\tout.down = "DIVE"',
				1,
				true
			)
			check(a ~= nil, "labels name DIVE while swimming")
			local b = a and string.find(text, "return out", a, true)
			local chunk = if a and b then string.sub(text, a, b) else ""
			check(string.find(chunk, 'out.leap = "UP"', 1, true) ~= nil, "UP in deep water")
			check(string.find(chunk, "out.boost = nil", 1, true) ~= nil, "no SPRINT in the water")
			-- the HUD shows the touch DOWN button whenever labels.down is set
			check(
				has("src/client/Ui/Hud.luau", "buttons.Down.button.Visible = labels.down ~= nil"),
				"DOWN shows when named"
			)
		end
	)

	test("Polish pass 19 #3: Down while swimming dives, it never fires the Acrobat's air flip", function()
		local text = src(MC)
		local a = string.find(text, 'elseif action == "Down" then', 1, true)
		local b = a and string.find(text, "feel.startSlide(os.clock())", a, true)
		local chunk = if a and b then string.sub(text, a, b) else ""
		check(
			string.find(chunk, 'mode == "ground" and feel.swimming()', 1, true) ~= nil,
			"the swim check first"
		)
	end)

	---------------------------------------------------------------------------
	-- The look and the markers (DeepClient)
	---------------------------------------------------------------------------

	test("Polish pass 19 #4: an area is named once a visit, not on every dip at the surface", function()
		check(DeepLayout.nameAgain(Config, "shelf", nil, 0), "the first time")
		check(not DeepLayout.nameAgain(Config, "shelf", "shelf", 2), "a dip back in after 2 s: no toast")
		check(DeepLayout.nameAgain(Config, "shelf", "shelf", D.look.renameAfter), "after a while dry: again")
		check(DeepLayout.nameAgain(Config, "trench", "shelf", 0), "a new area at once")
		check(not DeepLayout.nameAgain(Config, nil, "shelf", 99), "never out of the water")
		check(has(DC, "DeepLayout.nameAgain(Config, area, lastNamed, now - wetAt)"), "DeepClient asks it")
	end)

	test("Polish pass 19 #5: the deep look stays readable at the trench floor", function()
		local k0, b0, d0 = DeepLayout.lookAt(Config, 1)
		local k1, b1, d1 = DeepLayout.lookAt(Config, math.abs(D.trench.floor))
		check(k0 < 0.01 and k1 == 1, "k runs 0 to 1")
		check(b0 > b1 and d0 < d1, "darker and thicker with depth")
		check(b1 >= -0.2, "never darker than -0.2 (was -0.30): " .. b1)
		check(d1 <= 0.75, "the trench haze at most 0.75 (was 0.85): " .. d1)
		check(has(DC, "DeepLayout.lookAt(Config, depth)"), "DeepClient draws it")
	end)

	test("Polish pass 19 #6: a carried commuter's TRAPPED label is hidden", function()
		check(has(DC, "tag.Visible = carrier == nil"), "hidden while carried, back when waiting")
	end)

	test("Polish pass 19 #7: bubbles by preset, capped", function()
		local E = D.look.bubbleEvery
		check(E.low >= 0.25 and E.medium > E.high and E.high == D.look.bubbles, "fewer on low")
		check(D.look.bubbleCap > 0 and D.look.bubbleCap <= 20, "a cap")
		check(has(DC, "bubblesUp >= (L.bubbleCap or 14)"), "the cap is read")
		check(has(DC, "L.bubbleEvery[QualityController.name]"), "the preset is read")
	end)

	test("Polish pass 19 #8: cache countdowns write their text only when it changes", function()
		check(has(DC, "if c.label.Text ~= text then"), "one write a second, not ten a frame")
	end)

	test("Polish pass 19 #9: the camera keeps the underwater look across the waterline's bob", function()
		local x, z = SX, SZ
		check(DeepLayout.cameraUnder(Config, x, WY - 2, z, false), "under the surface: under")
		check(not DeepLayout.cameraUnder(Config, x, WY - 0.2, z, false), "at the line from above: not yet")
		check(DeepLayout.cameraUnder(Config, x, WY + 0.3, z, true), "a bob just over the line keeps it")
		check(not DeepLayout.cameraUnder(Config, x, WY + 2, z, true), "out of the water: off")
		check(not DeepLayout.cameraUnder(Config, 0, 5, 0, true), "on land: off")
		check(
			has(DC, "DeepLayout.cameraUnder(Config, p.X, p.Y, p.Z, DeepClient.underwater)"),
			"DeepClient uses it"
		)
	end)

	---------------------------------------------------------------------------
	-- Powers under the water (CombatService, CombatClient, SweepFx)
	---------------------------------------------------------------------------

	test("Polish pass 19 #10: under the sea the ground is the seabed, not street height", function()
		check(math.abs(FLOOR - (WY - 31.33)) < 1, "the shelf spot is about 31 deep: " .. FLOOR)
		check(DeepLayout.seabed(Config, SX, WY - 10, SZ) == FLOOR, "a swimmer's ground is the floor")
		check(DeepLayout.seabed(Config, SX, WY + 0.5, SZ) == FLOOR, "a surface swimmer's too")
		check(DeepLayout.seabed(Config, SX, WY + 6, SZ) == nil, "a flier over the sea keeps the surface")
		check(DeepLayout.seabed(Config, 0, -10, 0) == nil, "under the city: nothing")
		check(
			has(CS, "return DeepLayout.seabed(Config, x, y, z) or 0"),
			"CombatService's groundY falls back to it"
		)
	end)

	test(
		"Polish pass 19 #11: the server's rays stop on the seabed (a leap lands where the device lands it)",
		function()
			local d = math.sqrt(0.5)
			local t = DeepLayout.rayFloor(Config, SX, WY - 10, SZ, 0, -d, -d, 200)
			local depth = (WY - 10) - FLOOR
			check(math.abs(t - depth / d) < 2.5, "45 degrees down meets the floor: " .. t)
			check(
				DeepLayout.rayFloor(Config, SX, WY - 10, SZ, 0, 0, 1, 80) == 80,
				"flat out to sea: its whole range"
			)
			check(
				DeepLayout.rayFloor(Config, 0, 10, 0, 0, -1, 0, 50) == 50,
				"over the city: the parts decide"
			)
			-- a ray that runs out to a deeper band goes further
			local far = DeepLayout.rayFloor(Config, SX, WY - 5, half + 20, 0, -0.03, 0.9995, 400)
			check(far > 150, "across the bands: " .. far)
			-- toward the shore it stops on the step up to the shallower band (about 30 studs ahead)
			local step = DeepLayout.rayFloor(Config, SX, FLOOR + 5, SZ, 0, 0, -1, 200)
			check(step > 25 and step < 36, "the band's step toward the shore: " .. step)
			check(
				has(CS, "DeepLayout.rayFloor(Config, ox, oy, oz, u.X, u.Y, u.Z, d)"),
				"world.rayDist reads it"
			)
		end
	)

	test(
		"Polish pass 19 #12: the crosshair aims through the water; the leap's ground keeps its own rays",
		function()
			check(has(CC, "aimParams.IgnoreWater = true"), "the aim sees through the water")
			check(
				has(CC, "Workspace:Raycast(ray.Origin, ray.Direction.Unit * 400, aimParams)"),
				"the aim ray uses it"
			)
			check(has(CC, "aimParams.FilterDescendantsInstances = list"), "and skips the same parts")
		end
	)

	test(
		"Polish pass 19 #13: the eye beam and a line's blast go through the water (server and device)",
		function()
			check(has(CS, "landParams.IgnoreWater = true"), "the server's land point ignores the water")
			check(
				has(
					CS,
					"local hit = Workspace:Raycast(origin, d / len * (len + (DS.ground.landReach or 8)), landParams)"
				),
				"landPoint uses it"
			)
			check(
				has(CS, "landParams.FilterDescendantsInstances = { city, Workspace.Terrain }"),
				"city and Terrain"
			)
			check(
				has(CS, "local hit = Workspace:Raycast(origin, dir * eff.range, groundParams)"),
				"the breath keeps water"
			)
			check(
				has(
					"src/client/Fx/SweepFx.luau",
					"local hit = Workspace:Raycast(c, e.dir * range, beamParams)"
				),
				"the device's beam"
			)
		end
	)

	test("Polish pass 19 #14: a Frost raft floats only on open sea", function()
		check(DeepLayout.openWater(Config, SX, SZ), "the shelf")
		check(DeepLayout.openWater(Config, 600, 650), "the harbour basin")
		local L = D.sunkenLine
		check(
			not DeepLayout.openWater(Config, (L.fromX + L.toX) / 2, L.z),
			"not the Sunken Line (the Docks' street)"
		)
		check(not DeepLayout.openWater(Config, 0, 0), "not the city")
		check(has(CS, "if not DeepLayout.openWater(Config, at.X, at.Z) then"), "iceRaft checks it")
	end)

	---------------------------------------------------------------------------
	-- The Leviathan Engine
	---------------------------------------------------------------------------

	test(
		"Polish pass 19 #15: the Leviathan never hits or hunts a diver deep in the Trench under it",
		function()
			local B = Config.Boss.bosses.LeviathanEngine
			check(B.below == 60, "out of its fight 60 under the surface")
			local a = D.trench.arena
			local sim = BossSim.new(Config, "LeviathanEngine", a.x, WY, a.z, 1e9, 20, 0, Rng.new(3))
			BossSim.step(sim, 6, {})
			local surface = { id = 1, x = a.x + 30, y = WY - 2, z = a.z + 20, alive = true }
			local shallow = { id = 2, x = a.x - 25, y = WY - 40, z = a.z - 10, alive = true }
			local deep = { id = 3, x = a.x + 20, y = D.trench.floor + 3, z = a.z + 15, alive = true }
			local hit = { 0, 0, 0 }
			local aimed = 0
			local t = 6
			while t < 126 do
				t += 0.1
				BossSim.step(sim, t, { surface, shallow, deep })
				for _, ev in BossSim.drain(sim) do
					if ev.k == "strike" then
						for _, h in ev.hits or {} do
							hit[h[1]] += 1
						end
					elseif ev.k == "warn" then
						for _, p in ev.points or {} do
							local px, pz = p[1], if #p >= 3 then p[3] else p[2]
							if math.abs(px - deep.x) < 0.5 and math.abs(pz - deep.z) < 0.5 then
								aimed += 1
							end
						end
					end
				end
			end
			check(hit[1] > 0, "the surface swimmer is in the fight (" .. hit[1] .. " hits)")
			check(hit[2] > 0, "a dive 40 under is still in it (" .. hit[2] .. ")")
			check(hit[3] == 0, "the trench-floor diver is never hit (" .. hit[3] .. ")")
			check(aimed == 0, "nor aimed at (" .. aimed .. ")")
			check(BossSim.outOfReach(sim, deep) and not BossSim.outOfReach(sim, shallow), "outOfReach")
			-- the other bosses keep every hero in reach
			for id, b in Config.Boss.bosses do
				check(id == "LeviathanEngine" or b.below == nil, id .. " has no depth limit")
			end
		end
	)

	---------------------------------------------------------------------------
	-- Rescues, caches and soft-locks
	---------------------------------------------------------------------------

	test("Polish pass 19 #16: a hero stuck under the seabed is set back on the floor", function()
		check(
			DeepLayout.stuckUnder(Config, SX, FLOOR - 40, SZ) == FLOOR + D.stuck.up,
			"40 under: up on the floor"
		)
		check(DeepLayout.stuckUnder(Config, SX, FLOOR - 12, SZ) == nil, "in a crater's bowl: left alone")
		check(D.stuck.below > 16, "deeper than any crater digs")
		check(DeepLayout.stuckUnder(Config, SX, WY - 3, SZ) == nil, "swimming: nothing")
		check(DeepLayout.stuckUnder(Config, 0, -60, 0) == nil, "under the city: not the sea's job")
		local tf = D.trench.floor
		check(DeepLayout.stuckUnder(Config, 0, tf - 35, 3300) == tf + D.stuck.up, "the Trench too")
		check(has(SS, "DeepLayout.stuckUnder(Config, pos.X, pos.Y, pos.Z)"), "the fall pass checks it")
	end)

	test("Polish pass 19 #17: treading water at the quay's edge sets the commuter down", function()
		check(D.rescues.quay.surface >= 3.5, "a bobbing swimmer counts as at the surface")
		check(has(US, "pos.Y >= wy - (q.surface or 2)"), "the delivery reads it")
	end)

	test("Polish pass 19 #18: a new body (slot switch, respawn) lets go of the commuter", function()
		local text = src(US)
		local a = string.find(text, "HeroService.Spawned:Connect(function(hero)", 1, true)
		local b = a and string.find(text, "task.defer", a, true)
		check(a ~= nil and b ~= nil, "the spawn hook")
		check(
			string.find(string.sub(text, a or 1, b or 1), "letGo(hero.id, os.clock())", 1, true) ~= nil,
			"lets go"
		)
	end)

	test("Polish pass 19 #19: a torpedo can be swum out of; it pops at the surface", function()
		local F = Config.Enemies.TorpedoSentry.fire
		local slowest = math.huge
		for _, m in Config.Move.mobility do
			if type(m) == "table" and m.swim then
				slowest = math.min(slowest, m.swim)
			end
		end
		check(slowest < math.huge, "every mobility swims")
		-- a hero swimming across the shot's way at the slowest mobility's swim speed gets clear
		local function run(speed: number, startD: number): boolean
			local s = {
				x = 0,
				y = -20,
				z = 0,
				vx = F.shotSpeed,
				vy = 0,
				vz = 0,
				turn = math.rad(F.home),
				home = 1,
				radius = F.shotRadius,
			}
			local h = { id = 1, x = startD, y = -21.5, z = 0, alive = true }
			local dt = 1 / 30
			local life = Config.Enemies.TorpedoSentry.attackRange * 1.6 / F.shotSpeed
			local t = 0
			while t < life do
				h.z += speed * dt
				EnemySim.steer(s, { h }, dt)
				s.x += s.vx * dt
				s.y += s.vy * dt
				s.z += s.vz * dt
				local dx, dy, dz = h.x - s.x, h.y + 1.5 - s.y, h.z - s.z
				if math.sqrt(dx * dx + dy * dy + dz * dz) <= s.radius then
					return true
				end
				t += dt
			end
			return false
		end
		check(not run(slowest, 50), "swum across at " .. slowest .. " studs a second from 50 studs: clear")
		check(EnemySim.torpedoDone(Config, WY), "it pops at the surface")
		check(not EnemySim.torpedoDone(Config, WY - 3), "but runs under it")
	end)

	---------------------------------------------------------------------------
	-- The table: every damaging skill of every path does something under the water
	---------------------------------------------------------------------------

	test("Polish pass 19 #20: every damaging skill of every path does something under the sea", function()
		-- the server's world under the sea, with no parts: its rays stop on the seabed, its ground is the seabed
		local world = {
			los = nil,
			rayDist = function(ox, oy, oz, dx, dy, dz, max)
				return DeepLayout.rayFloor(Config, ox, oy, oz, dx, dy, dz, max)
			end,
			groundY = function(x, y, z)
				return DeepLayout.seabed(Config, x, y, z) or 0
			end,
		}
		local hy = FLOOR + 9 -- a swimmer 9 over the shelf's floor, about 22 under the surface
		local function robots(): { any }
			return {
				{ id = 1, x = SX, y = hy - 1, z = SZ - 10, r = 2.5 }, -- a Diver ahead at the hero's depth
				{ id = 2, x = SX + 2, y = FLOOR + 4, z = SZ - 9, r = 4 }, -- an Anchor on the floor ahead
				{ id = 3, x = SX + 4, y = hy, z = SZ - 2, r = 2.5 }, -- one beside the hero (a throw's grab)
			}
		end
		local dx, dy, dz = 0, -0.1, -1
		local l = math.sqrt(dx * dx + dy * dy + dz * dz)
		dx, dy, dz = dx / l, dy / l, dz / l
		local TRAVEL = { ride = true, dash = true, launch = true, buff = true }
		local bad, count, perSet = {}, 0, {}
		local above = {}
		for _, set in A.sets do
			perSet[set] = 0
		end
		for id, row in A.list do
			local damaging = (row.coeff or 0) > 0
			if damaging and perSet[row.set] ~= nil and not row.weapon then
				count += 1
				perSet[row.set] += 1
				local eff = table.clone(row)
				local cands = robots()
				local plan = CastPlan.build(eff, SX, hy, SZ, dx, dy, dz, 1, cands, world, nil)
				local ok = false
				if plan then
					-- travel and buffs hit along the way or through the buffed hits
					ok = #plan.hits > 0
						or (plan.channel ~= nil and #plan.channel.ids > 0)
						or TRAVEL[plan.shape] == true
					local spots = {}
					if plan.cx then
						table.insert(spots, { plan.cx, plan.cy, plan.cz, plan.radius or 0 })
					end
					if plan.field then
						table.insert(spots, { plan.field.x, plan.field.y, plan.field.z, eff.radius or 0 })
					end
					if plan.ex and (plan.shape == "leap" or plan.shape == "throw") then
						table.insert(spots, { plan.ex, plan.ey, plan.ez, eff.radius or 0 })
					end
					for _, p in plan.pieces or {} do
						table.insert(spots, { p[1], p[2], p[3], 8 })
					end
					-- a thing that lands later (a field, a throw, a leap, a decoy or summons, wall pieces) lands in the water
					-- the hero is in: under the surface and on or over the floor, where the sea robots fight (before,
					-- every one of them came down at street height over the surface)
					local wet = #spots > 0
					for _, s in spots do
						if s[2] >= WY then
							table.insert(above, id .. " (" .. plan.shape .. ")")
						end
						if not DeepLayout.underwater(Config, s[1], s[2], s[3]) then
							wet = false
						end
					end
					ok = ok or wet
				end
				if not ok then
					table.insert(bad, id .. " (" .. tostring(row.shape) .. ")")
				end
			end
		end
		table.sort(bad)
		table.sort(above)
		check(count >= 150, "every path's damaging skills are in the table (" .. count .. ")")
		for set, n in perSet do
			check(n >= 3, set .. " has damaging skills (" .. n .. ")")
		end
		-- the old ground (street height under the sea) put the ground fields over the surface
		local old = {
			rayDist = world.rayDist,
			groundY = function()
				return 0
			end,
		}
		local wasAbove = 0
		for _, row in A.list do
			if (row.coeff or 0) > 0 and row.shape == "field" and row.at ~= "self" and not row.weapon then
				local plan =
					CastPlan.build(table.clone(row), SX, hy, SZ, dx, dy, dz, 1, robots(), old :: any, nil)
				if plan and plan.field and plan.field.y >= WY then
					wasAbove += 1
				end
			end
		end
		check(wasAbove > 10, "(the old ground lifted " .. wasAbove .. " fields over the surface)")
		check(#above == 0, "nothing lands over the surface from under the sea: " .. table.concat(above, ", "))
		check(#bad == 0, "every damaging skill does something under the sea: " .. table.concat(bad, ", "))
	end)
end
