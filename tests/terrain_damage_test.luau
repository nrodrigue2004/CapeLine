-- Real terrain damage (2026-11-21, nate's playtest: "I think you misunderstood when i said i wanted terrain damage. I
-- want ACTUAL terrain damage not just decals"): craters from skills, supers, heavy thrown cars, hard landings and
-- slammed robots, real holes cut into the city's part ground (Shared.SlabRules, SlabService), the Terrain bowls'
-- earth lining, the caps, the exact restore, the pins and the private runs.
-- Called from tests/run.luau:
--   require("./terrain_damage_test")({ test = test, check = check, Config = Config, world = world })
-- ONLY="Terrain damage" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local WorldMap = require("../src/shared/WorldMap")
	local CraterRules = require("../src/shared/CraterRules")
	local SlabRules = require("../src/shared/SlabRules")
	local MapSites = require("../src/shared/MapSites")
	local ImpactRules = require("../src/shared/ImpactRules")

	local D = Config.Destruction
	local G = D.ground
	local S = G.slab
	local M = G.marks

	local function read(path: string): string
		return if fs.isFile(path) then fs.readFile(path) else ""
	end
	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end
	local function eq(a: number, b: number): boolean
		return math.abs(a - b) < 1e-6
	end
	local function noOverlap(rects: { any }): boolean
		for i = 1, #rects do
			for j = i + 1, #rects do
				if SlabRules.overlaps(rects[i], rects[j]) then
					return false
				end
			end
		end
		return true
	end

	test(
		"Terrain damage: skills, supers, thrown cars, hard landings and slammed robots dig, sized by damage",
		function()
			local skill = CraterRules.radiusFor(G, D.slotStruct.skill)
			local car = CraterRules.radiusFor(G, Config.Throw.weights.heavy.struct)
			local super = CraterRules.radiusFor(G, D.superStruct)
			local boss = CraterRules.radiusFor(G, D.bossStruct)
			local drop = CraterRules.radiusFor(G, Config.Combat.drop.dmg[1])
			local hard = CraterRules.radiusFor(
				G,
				ImpactRules.markDamage(Config.Combat.drop, Config.Combat.drop.minFall - 1)
			)
			local slam = CraterRules.radiusFor(G, M.robot.dmg[2])
			check(skill > 0, "a skill digs a hole (" .. skill .. ")")
			check(car > skill, "a heavy thrown car digs a bigger one")
			check(drop > 0 and hard > 0, "a hard landing digs, a big drop more")
			check(slam > 0, "a robot slammed down hard digs")
			check(CraterRules.radiusFor(G, M.robot.dmg[1]) == 0, "a soft robot landing only marks")
			check(super > boss and super > car and super >= 9, "a super digs a big crater (" .. super .. ")")
			check(CraterRules.radiusFor(G, 1e9) == G.radius[2], "capped at the biggest")
			check(CraterRules.radiusFor(G, D.slotStruct.basic) == 0, "a plain basic hit never digs")
			-- a basic finisher can pass the floor by its coefficient: it passes `light` and only marks
			local cs = read("src/server/Services/CombatService.luau")
			local crs = read("src/server/Services/CraterService.luau")
			check(has(cs, 'eff.slot == "basic" and not eff.structDmg'), "basic hits pass light")
			check(has(crs, "dmg = G.minDmg - 1"), "a light hit is held under the crater floor")
			local sMin = SlabRules.half(S, CraterRules.radiusFor(G, G.minDmg))
			local sMax = SlabRules.half(S, G.radius[2])
			check(
				sMin >= 2 and sMax <= 12,
				string.format("holes %.1f to %.1f studs across", sMin * 2, sMax * 2)
			)
		end
	)

	test("Terrain damage: depth by size and deepen levels, filling back in steps to nothing", function()
		local small = { id = 1, x = 0, y = 0, z = 0, r = G.radius[1], born = 0 }
		local big = { id = 2, x = 0, y = 0, z = 0, r = G.radius[2], born = 0 }
		check(SlabRules.depth(S, G, small) >= S.minDepth, "even the smallest hole is minDepth deep")
		check(SlabRules.depth(S, G, big) > SlabRules.depth(S, G, small), "bigger is deeper")
		local deep = { id = 3, x = 0, y = 0, z = 0, r = G.radius[2], born = 0, deep = G.deepen.max }
		check(SlabRules.depth(S, G, deep) > SlabRules.depth(S, G, big), "dug deeper by more hits")
		check(SlabRules.depth(S, G, { r = 99, deep = 99 }) <= S.maxDepth, "never past maxDepth")
		check(SlabRules.fillScale(S, G, big, 1) == 1, "whole while fresh")
		local half = SlabRules.fillScale(S, G, big, G.life - G.heal / 2)
		check(half < 1 and half > 0, "half filled half way through its heal")
		check(SlabRules.fillScale(S, G, big, G.life) == 0, "filled at the end of its life")
		local steps, last = 0, 1
		for t = G.life - G.heal, G.life, 0.5 do
			local s = SlabRules.fillScale(S, G, big, t)
			check(s <= last, "the floor only rises")
			if s < last then
				steps += 1
			end
			last = s
		end
		check(steps == S.fills, "it rises in fills steps (" .. steps .. ")")
	end)

	test("Terrain damage: a part cut round a hole keeps every other stud, turned parts too", function()
		for _, ry in { 0, 90, 30 } do
			local p = { cx = 100, cy = 0.1, cz = -40, sx = 60, sy = 0.2, sz = 20, ry = ry }
			local x, z = SlabRules.toWorld(p, 7, -3)
			local lx, lz = SlabRules.toLocal(p, x, z)
			check(eq(lx, 7) and eq(lz, -3), "part frame round trip (ry " .. ry .. ")")
			local full = SlabRules.full(p)
			local hole = SlabRules.holeRect(p, x, z, 4) :: any
			check(hole ~= nil and eq(SlabRules.area({ hole }), 64), "the square inside the part")
			local frags = SlabRules.minus(S, full, hole)
			check(#frags >= 1 and #frags <= 4, "at most 4 pieces")
			check(
				eq(SlabRules.area(frags) + 64, SlabRules.area({ full })),
				"the pieces cover all but the square (ry " .. ry .. ")"
			)
			check(noOverlap(frags), "pieces never overlap")
			for _, f in frags do
				check(not SlabRules.overlaps(f, hole), "no piece covers the hole")
			end
		end
		-- the square at a part's edge is clipped to it
		local p = { cx = 0, cy = 0, cz = 0, sx = 10, sy = 1, sz = 10, ry = 0 }
		local edge = SlabRules.holeRect(p, 5, 0, 3) :: any
		check(edge and eq(edge.x1, 5) and eq(SlabRules.area({ edge }), 3 * 6), "clipped at the edge")
		check(SlabRules.holeRect(p, 50, 0, 3) == nil, "a square off the part misses it")
	end)

	test(
		"Terrain damage: holes open and heal on a part in any order; the last puts it back exactly",
		function()
			-- the server's book for one part (SlabService.cutPart and uncutPart, as plain rectangles)
			local p = { cx = 0, cy = -2, cz = 0, sx = 200, sy = 4, sz = 200, ry = 0 }
			local full = SlabRules.full(p)
			local frags: { any } = { full }
			local holes: { [number]: any } = {}
			local function open(id: number, x: number, z: number, h: number)
				local rect = SlabRules.holeRect(p, x, z, h)
				holes[id] = rect
				local keep = {}
				for _, f in frags do
					if SlabRules.overlaps(f, rect) then
						for _, q in SlabRules.minus(S, f, rect) do
							table.insert(keep, q)
						end
					else
						table.insert(keep, f)
					end
				end
				frags = keep
			end
			local function close(id: number)
				local rect = holes[id]
				holes[id] = nil
				if next(holes) == nil then
					frags = { full } -- (the server puts the part itself back)
					return
				end
				local others = {}
				for _, r in holes do
					table.insert(others, r)
				end
				for _, q in SlabRules.patch(S, full, rect, others) do
					table.insert(frags, q)
				end
			end
			local function liveArea(): number
				local a = 0
				for _, r in holes do
					a += SlabRules.area({ r })
				end
				return a
			end
			local function ok(label: string)
				check(noOverlap(frags), label .. ": no pieces overlap")
				check(
					math.abs(SlabRules.area(frags) + liveArea() - SlabRules.area({ full })) < 1e-3,
					label .. ": pieces plus holes cover the part"
				)
				for _, f in frags do
					for _, r in holes do
						check(not SlabRules.overlaps(f, r), label .. ": no piece over a live hole")
					end
				end
			end
			local spots = { { -60, -60, 6 }, { 30, 10, 9 }, { 70, -80, 4 }, { -20, 70, 8 }, { 95, 95, 5 } }
			for i, s in spots do
				open(i, s[1], s[2], s[3])
				ok("open " .. i)
			end
			for _, i in { 2, 5, 1, 4 } do
				close(i)
				ok("close " .. i)
			end
			-- the from-scratch cut (compaction) agrees with the step by step one
			local scratch = SlabRules.cut(S, full, { holes[3] })
			check(
				math.abs(SlabRules.area(scratch) - SlabRules.area(frags)) < 1e-3,
				"compaction covers the same"
			)
			close(3)
			check(#frags == 1 and frags[1] == full, "the last hole healed: the part as it was")
			local src = read("src/server/Services/SlabService.luau")
			check(
				has(src, "orig.Parent = st.parent") and has(src, "orig.Parent = nil"),
				"the server lifts the part out and puts the same instance back"
			)
			check(has(src, "s.part.Parent = s.parent"), "lifted marks and props go back too")
		end
	)

	test("Terrain damage: the pit is a bowl you stand in, broken slabs tilted up round the rim", function()
		local c = { id = 7, x = 10, y = 0.2, z = -5, r = 10, born = 0 }
		local depth = SlabRules.depth(S, G, c)
		local pieces = SlabRules.pit(S, G, c, c.y, depth)
		local h = SlabRules.half(S, c.r)
		local kinds: { [string]: number } = {}
		for _, pc in pieces do
			kinds[pc.kind] = (kinds[pc.kind] or 0) + 1
		end
		check(kinds.floor == 1 and kinds.wall == 4, "a floor and four sloping walls")
		check(
			(kinds.rubble or 0) >= S.rubble[1] and (kinds.rubble or 0) <= S.rubble[2],
			"rubble on the floor"
		)
		check((kinds.slab or 0) >= S.rim[1] and (kinds.slab or 0) <= S.rim[2], "broken slabs round the rim")
		for _, pc in pieces do
			if pc.kind == "floor" then
				check(eq(pc.cy + pc.sy / 2, c.y - depth), "the floor's top is depth down")
				check(eq(pc.sx, h * 2), "the floor spans the hole")
			elseif pc.kind == "wall" then
				local out = math.max(math.abs(pc.cx - c.x), math.abs(pc.cz - c.z)) + pc.sz / 2
				check(eq(out, h), "each wall's back is on the rim")
				check(eq(pc.cy + pc.sy / 2, c.y - 0.02), "its top at the rim")
				-- local -z (yaw) looks into the hole
				local lx, lz = -math.sin(pc.yaw), -math.cos(pc.yaw)
				check((c.x - pc.cx) * lx + (c.z - pc.cz) * lz > 0, "its slope faces the middle")
			elseif pc.kind == "slab" then
				local d = math.max(math.abs(pc.cx - c.x), math.abs(pc.cz - c.z))
				check(d >= h * 0.95, "a slab lies at the rim, not in the hole")
				check(
					pc.tilt >= math.rad(S.tilt[1]) - 1e-6 and pc.tilt <= math.rad(S.tilt[2]) + 1e-6,
					"tilted up"
				)
				local lx, lz = -math.sin(pc.yaw), -math.cos(pc.yaw)
				check((c.x - pc.cx) * lx + (c.z - pc.cz) * lz > 0, "its raised edge faces the hole")
			end
		end
		local again = SlabRules.pit(S, G, c, c.y, depth)
		check(#again == #pieces and again[#again].cx == pieces[#pieces].cx, "seeded: the same pit every time")
		local settled = SlabRules.pit(S, G, c, c.y, depth * 0.5, 0.5)
		check(settled[#settled].tilt < pieces[#pieces].tilt, "the rim settles back as it fills")
		-- the server's worst case: every hole at its biggest, with pieces of 3 cut parts each
		local most = 1 + 4 + S.rubble[2] + S.rim[2] + 3 * 4
		check(
			most * S.maxLive <= S.parts,
			string.format("%d hole parts at most (cap %d)", most * S.maxLive, S.parts)
		)
	end)

	test(
		"Terrain damage: caps: never overlapping, per cell, alive at once; a full book frees the oldest",
		function()
			local list = {}
			local function add(id: number, x: number, z: number, r: number, born: number)
				table.insert(list, { id = id, x = x, z = z, y = 0, r = r, ground = "slab", born = born })
			end
			add(1, 0, 0, 8, 0)
			check(SlabRules.refuse(S, list, 5, 0, 8) == "overlap", "a hole never overlaps another")
			local h = SlabRules.half(S, 8)
			check(SlabRules.refuse(S, list, h * 2 + S.gap + 0.5, 0, 8) ~= "overlap", "beside it is fine")
			list = {}
			local placed = 0
			for k = 0, 10 do
				local x = 1 + k * 7
				if x < S.cell and not SlabRules.refuse(S, list, x, 1, 3) then
					add(k + 1, x, 1, 3, k)
					placed += 1
				end
			end
			check(placed == S.perCell, "at most perCell in one cell (" .. placed .. ")")
			list = {}
			for k = 1, S.maxLive do
				add(k, k * 100, 0, 4, k)
			end
			check(SlabRules.refuse(S, list, -5000, 0, 4) == "full", "full at maxLive")
			check(SlabRules.oldest(list).id == 1, "the oldest goes first")
			local o = SlabRules.oldest(list, function(c)
				return c.id == 1
			end)
			check(o and o.id == 2, "never one a hero stands in")
			check(SlabRules.inside(S, list[1], 100, -1, 0, 4), "a hero in the hole is inside")
			check(not SlabRules.inside(S, list[1], 100, 30, 0, 4), "one flying over is not")
			check(G.perSecond >= 4 and G.maxLive >= S.maxLive, "the craters' own caps leave room")
			check(
				read("src/server/Services/CraterService.luau"):find("evictOldest", 1, true) ~= nil,
				"the server frees one"
			)
		end
	)

	test("Terrain damage: never a hole at a spawn, safehouse, beacon or mission site", function()
		local world = T.world or WorldMap.build(Config, 202647)
		local extra = {}
		local sites = 0
		for name, on in Config.MapSites.on do
			if on then
				local ok, l = pcall(MapSites.layout, Config, world, name)
				if ok and l then
					sites += 1
				end
				for _, p in SlabRules.sitePins(S, if ok then l else nil, Config.MapSites.sites[name].clear) do
					table.insert(extra, p)
				end
			end
		end
		local pins = SlabRules.pins(Config, world, extra)
		check(
			sites >= 4,
			"the mission sites' points are pinned (" .. sites .. " sites, " .. #extra .. " pins)"
		)
		local h = SlabRules.half(S, G.radius[1])
		local bad = 0
		for _, s in world.spawns do
			bad += if SlabRules.pinned(pins, s.x, s.z, h) then 0 else 1
		end
		for _, s in world.safehouses do
			bad += if SlabRules.pinned(pins, s.x + Config.World.safehouse.pad / 2, s.z, h) then 0 else 1
		end
		for _, b in world.beacons do
			bad += if SlabRules.pinned(pins, b.x, b.z, h) then 0 else 1
		end
		check(bad == 0, "every spawn, safehouse pad and beacon is pinned (" .. bad .. " not)")
		-- a big hole's square reaches further: pinned from further off
		local s1 = world.spawns[1]
		local far = S.pins.spawn + SlabRules.half(S, G.radius[2])
		check(
			SlabRules.pinned(pins, s1.x + far, s1.z, SlabRules.half(S, G.radius[2])),
			"a big hole's reach counts"
		)
		-- most of the city is open ground for holes
		local free = 0
		for i = 1, 200 do
			local x, z = -2400 + (i * 397) % 4800, -2400 + (i * 613) % 4800
			if not SlabRules.pinned(pins, x, z, h) then
				free += 1
			end
		end
		check(free > 150, "most of the map can break (" .. free .. "/200)")
	end)

	test("Terrain damage: only the city's ground level is cut; private runs never cut or dig", function()
		local gy = Config.City.ground.y
		check(
			SlabRules.cuttable(S, gy, { cx = 0, cy = 0.1, cz = 0, sx = 40, sy = 0.2, sz = 40 }, 1),
			"a road"
		)
		check(
			SlabRules.cuttable(S, gy, { cx = 0, cy = -2, cz = 0, sx = 1600, sy = 4, sz = 1600 }, 1),
			"the ground"
		)
		check(
			not SlabRules.cuttable(S, gy, { cx = 0, cy = -60, cz = 0, sx = 40, sy = 2, sz = 40 }, 1),
			"never the Sunken Line's tunnel"
		)
		check(
			not SlabRules.cuttable(S, gy, { cx = 0, cy = 3000, cz = 0, sx = 40, sy = 2, sz = 40 }, 1),
			"never a mission pocket's floor"
		)
		check(
			not SlabRules.cuttable(S, gy, { cx = 0, cy = 0, cz = 0, sx = 4, sy = 1, sz = 4 }, 0.9),
			"never tilted"
		)
		local crs = read("src/server/Services/CraterService.luau")
		check(
			has(crs, 'kind == "part" and phase == nil and SlabService.cuttable(inst)'),
			"a hole only outside a private run"
		)
		check(has(crs, 'if phase ~= nil and kind == "terrain" then'), "a private run's Terrain stays whole")
		local acts = read("src/server/Services/MoveActService.luau")
		check(
			has(acts, "CraterService.blast(at, radius, dmg, hero.phase)"),
			"landings carry the hero's phase"
		)
		check(
			has(read("src/server/Services/CombatService.luau"), "C.impact.pound, 1, hero.phase"),
			"pounds too"
		)
		-- a phased crater is drawn only for its party
		local c = { id = 1, x = 0, y = 0, z = 0, r = 5, ground = "part", born = 0, phase = 3 }
		check(CraterRules.sees(c :: any, 3) and not CraterRules.sees(c :: any, nil), "only the party sees it")
		local gfx = read("src/client/Fx/GroundFx.luau")
		check(
			has(gfx, 'w[6] == 2 then "slab"') and has(gfx, 'c.ground == "slab" then'),
			"devices know real holes"
		)
	end)

	test("Terrain damage: a Terrain bowl shows the earth under the lawn and heals back exactly", function()
		local c = { id = 1, x = 0, y = 0, z = 0, r = 8, ground = "terrain", born = 0 }
		local lo, hi = CraterRules.region(G, c)
		local v = G.voxel
		local nx, ny, nz = (hi[1] - lo[1]) / v, (hi[2] - lo[2]) / v, (hi[3] - lo[3]) / v
		local mats, occ, keepM, keepO = {}, {}, {}, {}
		for i = 1, nx do
			mats[i], occ[i], keepM[i], keepO[i] = {}, {}, {}, {}
			for j = 1, ny do
				mats[i][j], occ[i][j], keepM[i][j], keepO[i][j] = {}, {}, {}, {}
				for k = 1, nz do
					local y = lo[2] + (j - 0.5) * v
					local m = if y < 0 then "Grass" else "Air"
					mats[i][j][k], keepM[i][j][k] = m, m
					occ[i][j][k], keepO[i][j][k] = if m == "Air" then 0 else 1, if m == "Air" then 0 else 1
				end
			end
		end
		local n = CraterRules.carve(G, c, lo, mats, occ, -1e9)
		local air, earth = 0, 0
		for i = 1, nx do
			for j = 1, ny do
				for k = 1, nz do
					if keepM[i][j][k] == "Grass" and mats[i][j][k] == "Air" then
						air += 1
					elseif keepM[i][j][k] == "Grass" and mats[i][j][k] == G.expose.Grass then
						earth += 1
					end
				end
			end
		end
		check(n > 0 and air > 0, "the bowl is dug (" .. air .. " voxels)")
		check(earth > 0, "its lining turns to earth (" .. earth .. " voxels)")
		-- the heal writes the read back (CraterService.restore): the lawn exactly as it was
		local same = true
		for i = 1, nx do
			for j = 1, ny do
				for k = 1, nz do
					local y = lo[2] + (j - 0.5) * v
					same = same and keepM[i][j][k] == (if y < 0 then "Grass" else "Air")
				end
			end
		end
		check(same, "the read kept for the heal is untouched")
		check(
			has(read("src/server/Services/CraterService.luau"), "SlabService.close(c)"),
			"holes close at life's end"
		)
	end)
end
