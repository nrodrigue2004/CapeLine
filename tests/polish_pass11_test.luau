-- The eleventh polish pass (2026-11-24; nate, Everything Left 829: "having difficulty destroying terrain. Abilities and
-- powers don't really seem to do it"): the destruction and impact pillar. One test per fix, plus the table test that
-- every damaging ability of every power path breaks something it should (a wall where it lands, the ground under it).
-- The list is notes/Polish Pass.md ("Eleventh pass"). Called from tests/run.luau:
--   require("./polish_pass11_test")({ test = test, check = check, Config = Config })
-- ONLY="Polish pass 11" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local CastPlan = require("../src/shared/CastPlan")
	local AbilityRules = require("../src/shared/AbilityRules")
	local BuildingState = require("../src/shared/BuildingState")
	local CraterRules = require("../src/shared/CraterRules")
	local SlabRules = require("../src/shared/SlabRules")
	local ThrowMath = require("../src/shared/ThrowMath")
	local A = Config.Abilities
	local D = Config.Destruction
	local G = D.ground
	local M = G.marks
	local S = G.slab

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
	local SV = "src/server/Services/"
	local CS = SV .. "CombatService.luau"
	local BS = SV .. "BuildingService.luau"
	local BFX = "src/client/Fx/BuildingFx.luau"

	local open = {
		los = function()
			return true
		end,
		rayDist = function(_, _, _, _, _, _, max)
			return max
		end,
		groundY = function()
			return 0
		end,
	}

	-- one 36 x 36 x 36 building at the origin, in a book of its own
	local function oneBuilding(pinned: boolean?): (any, any)
		local b = { id = 1, hp = 10000, district = "A", x = 0, z = 0, sx = 36, sz = 36, base = 0, top = 36 }
		local book = BuildingState.new(D, { b })
		if pinned then
			BuildingState.pin(book, 1, true)
		end
		return book, b
	end

	-- a flat Terrain block: solid Grass below y = top (voxel grid from lo), Air above; ReadVoxels' layout
	local function terrain(lo: { number }, hi: { number }, top: number): ({ any }, { any })
		local v = G.voxel
		local mats, occ = {}, {}
		for i = 1, math.floor((hi[1] - lo[1]) / v + 0.5) do
			mats[i], occ[i] = {}, {}
			for j = 1, math.floor((hi[2] - lo[2]) / v + 0.5) do
				mats[i][j], occ[i][j] = {}, {}
				for k = 1, math.floor((hi[3] - lo[3]) / v + 0.5) do
					local y0 = lo[2] + (j - 1) * v
					local fill = math.clamp((top - y0) / v, 0, 1)
					mats[i][j][k] = if fill > 0 then "Grass" else "Air"
					occ[i][j][k] = fill
				end
			end
		end
		return mats, occ
	end
	local function airDug(mats: { any }, before: { any }): number
		local n = 0
		for i, plane in mats do
			for j, row in plane do
				for k, m in row do
					if m == "Air" and before[i][j][k] ~= "Air" then
						n += 1
					end
				end
			end
		end
		return n
	end
	local function carveAt(cfg: any, c: any, surface: number): number
		local lo, hi = CraterRules.region(cfg, c)
		local mats, occ = terrain(lo, hi, surface)
		local before = terrain(lo, hi, surface)
		CraterRules.carve(cfg, c, lo, mats, occ, -1000, nil)
		return airDug(mats, before)
	end

	---------------------------------------------------------------------------
	-- Terrain
	---------------------------------------------------------------------------

	test("Polish pass 11 #1: a skill's crater digs the lawn for real on the 4-stud voxel grid", function()
		for _, off in { 0, 1, 2, 3 } do
			local book = CraterRules.new()
			local c = CraterRules.add(G, book, 0, off, 0, D.slotStruct.skill, "terrain", 0) :: any
			check(c ~= nil and c.r >= G.terrainMin.r, "a skill's terrain crater is at least terrainMin wide")
			if c then
				local n = carveAt(G, c, off)
				check(n >= 4, "it digs at least a 2 x 2 voxel hole (surface +" .. off .. ": " .. n .. ")")
			end
		end
		-- before: a 700 crater was 3.2 studs and under 2 deep, and carve gave back 0 (drawn on the lawn instead)
		local old =
			{ id = 9, x = 0, y = 0, z = 0, r = CraterRules.radiusFor(G, D.slotStruct.skill), born = 0 }
		check(old.r * CraterRules.depthOf(G, old) < G.voxel * 0.5, "the old bowl was too shallow to carve")
		check(CraterRules.bowlDepth(G, old) >= G.terrainMin.depth, "the bowl now has a floor depth")
		-- part ground keeps its own size (only Terrain needs the voxel floor)
		local p = CraterRules.add(G, CraterRules.new(), 0, 0, 0, D.slotStruct.skill, "part", 0) :: any
		check(
			p and math.abs(p.r - CraterRules.radiusFor(G, D.slotStruct.skill)) < 1e-6,
			"part craters unchanged"
		)
	end)

	test(
		"Polish pass 11 #2: a dent on the lawn digs too (before: no dent under a crater ever did)",
		function()
			local book = CraterRules.new(M.idBase)
			local d = CraterRules.addMark(M, book, 0, 0, 0, M.dent, "terrain", nil, 0) :: any
			check(d and d.ground == "terrain", "the lightest dent is a Terrain dent")
			if d then
				check(d.r >= M.terrainMin.r, "wide enough for the voxels")
				check(carveAt(M, d, 0) >= 4, "and it digs voxels out")
				local lo = CraterRules.region(M, d)
				check(lo[2] <= d.y - M.terrainMin.depth, "its read region covers the floor depth")
			end
			local s = CraterRules.addMark(M, book, 200, 0, 0, M.minDmg, "terrain", nil, 0) :: any
			check(s and s.ground == "part", "a scorch still never digs")
			local p = CraterRules.addMark(M, book, 400, 0, 0, M.dent, "terrain", 3, 0) :: any
			check(p and p.ground == "part", "a private run's dent never touches Terrain")
			-- a healed bowl carves nothing (the fill steps still reach 0)
			local c = { id = 5, x = 0, y = 0, z = 0, r = G.terrainMin.r, born = 0, ground = "terrain" }
			local lo, hi = CraterRules.region(G, c)
			local mats, occ = terrain(lo, hi, 0)
			check(CraterRules.carve(G, c, lo, mats, occ, -1000, 0) == 0, "filled back it carves nothing")
			check(
				has(SV .. "CraterService.luau", "CraterRules.carve(cfg, c, lo, names, occs, waterY, scale)"),
				"the server carves through the same rules"
			)
		end
	)

	test(
		"Polish pass 11 #3: a heavy hit beside a live hole digs it deeper, and one fight keeps digging",
		function()
			local book = CraterRules.new()
			local c = CraterRules.add(G, book, 0, 0, 0, D.slotStruct.skill, "part", 0) :: any
			check(c ~= nil, "a first hole")
			local h = SlabRules.half(S, c.r)
			-- a spot where a new hole may not open (it would overlap) but which the old rule (0.8 r) left as a scorch
			local x = c.r * 1.2
			check(
				SlabRules.refuse(S, { { ground = "slab", x = 0, z = 0, r = c.r } }, x, 0, c.r) == "overlap",
				"no new hole"
			)
			check(x > c.r * 0.8 and x < h * 2 + S.gap, "inside the overlap zone")
			local deeper = CraterRules.deepen(G, book, x, 0, 2)
			check(deeper == c and c.deep == 2, "it digs the hole that is there deeper")
			-- five holes fit one 32-stud cell (was three), as the craters' own perCell
			local list = {}
			local placed = 0
			for k = 0, 8 do
				local px, pz = 2 + (k % 3) * 10, 2 + (k // 3) * 10
				if not SlabRules.refuse(S, list, px, pz, 3) then
					table.insert(list, { ground = "slab", x = px, z = pz, r = 3 })
					placed += 1
				end
			end
			check(
				S.perCell == G.perCell and placed == S.perCell,
				"holes a cell match craters a cell (" .. placed .. ")"
			)
			check(G.perSecond >= 8, "craters a second leave room for a line super")
		end
	)

	---------------------------------------------------------------------------
	-- Ability destruction
	---------------------------------------------------------------------------

	test(
		"Polish pass 11 #4: a row's own structure damage never breaks less than its slot and damage",
		function()
			local low = {}
			for id, row in A.list do
				if row.structDmg and row.slot ~= "super" and (row.coeff or 0) > 0 and not row.allyHeal then
					local per = D.structPerCoeff[row.slot]
					local floor = math.max(D.slotStruct[row.slot] or 0, math.floor((per or 0) * row.coeff))
					if BuildingState.abilityStruct(D, row) < floor then
						table.insert(low, id)
					end
				end
			end
			check(#low == 0, "no row under its floor: " .. table.concat(low, ", "))
			check(
				BuildingState.abilityStruct(D, A.list.KiBlast) >= 1300,
				"Ki Blast breaks like a coeff 2 skill"
			)
			check(
				BuildingState.abilityStruct(D, A.list.ShockwaveStomp) >= D.slotStruct.skill,
				"Shockwave Stomp at least a skill's"
			)
			-- rows above their floor keep their own numbers
			local big = { slot = "skill", coeff = 0.5, structDmg = 2000 }
			check(BuildingState.abilityStruct(D, big) == 2000, "a bigger own number is kept")
		end
	)

	test("Polish pass 11 #5: a skill bolt's blast reaches past the one panel it touches", function()
		local eff = AbilityRules.effective(Config, "Shatter", 1, nil)
		check(eff.radius <= 4, "Shatter's own radius is its aim's width")
		local r = BuildingState.blastRadius(D, eff, nil)
		check(r >= D.blastMin.skill, "the blast is at least blastMin")
		local function pieces(radius: number): number
			local book, b = oneBuilding()
			local out = BuildingState.blast(
				D,
				book,
				1,
				b.x - b.sx / 2 - 0.3,
				4.5,
				0,
				radius,
				BuildingState.abilityStruct(D, eff),
				0
			)
			return #out.hit
		end
		check(
			pieces(eff.radius) <= 1,
			"with its aim radius only one piece went (" .. pieces(eff.radius) .. ")"
		)
		check(pieces(r) >= 3, "now its structure damage is spent (" .. pieces(r) .. ")")
		check(
			BuildingState.blastRadius(D, { slot = "basic", radius = 3 }, nil) == 3,
			"basics keep theirs (capped at 5)"
		)
		check(BuildingState.blastRadius(D, { slot = "skill" }, 14) == 14, "a bigger radius is kept")
		check(has(CS, "BuildingState.blastRadius(DS, eff, plan.radius)"), "the cast uses it")
	end)

	test("Polish pass 11 #6: a line breaks along its way, not only at its end", function()
		local spots = BuildingState.lineSpots(D, 0, 4, 0, 0, 4, 64)
		check(#spots == 3, "a 64-stud line breaks 3 spots on its way (" .. #spots .. ")")
		check(#BuildingState.lineSpots(D, 0, 4, 0, 0, 4, 10) == 0, "a short one only at its end")
		check(#BuildingState.lineSpots(D, 0, 4, 0, 0, 4, 400) == D.lineBreak.max, "never more than max")
		for _, p in spots do
			check(
				p[3] > 0 and p[3] < 64 - D.lineBreak.step / 2 + 1e-6,
				"every spot is on the line, short of its end"
			)
		end
		local super = D.superStruct * D.superStructMult * D.lineBreak.share
		check(
			super >= G.minDmg and super >= 2 * D.structure.chunkCost,
			"a super's spots dig and knock pieces out"
		)
		check(has(CS, "BuildingState.lineSpots(DS, origin.X"), "the cast breaks them")
	end)

	test("Polish pass 11 #7: a damaging field's and channel's ticks break things as they go", function()
		local quiet = {}
		local n = 0
		for id, row in A.list do
			if row.shape == "field" and (row.coeff or 0) > 0 and not row.allyHeal then
				n += 1
				if not (row.tickStruct or row.ringStruct or row.zapStruct or row.structAtEnd) then
					if BuildingState.tickStruct(D, row) < D.tickStruct.min then
						table.insert(quiet, id)
					end
				end
			end
		end
		check(n > 20, "fields found (" .. n .. ")")
		check(#quiet == 0, "every damaging field's ticks break: " .. table.concat(quiet, ", "))
		-- ticks add up on a wall: a 4 s Blade Storm's every-other tick knocks pieces out
		local storm = AbilityRules.effective(Config, "BladeStorm", 1, nil)
		local per = BuildingState.tickStruct(D, storm)
		local ticks = math.floor((storm.duration or 4) / (storm.tick or 0.5) / D.tickStruct.every)
		local book = oneBuilding()
		local hit = 0
		for k = 1, ticks do
			hit += #BuildingState.blast(D, book, 1, -18.3, 4.5, 0, 6, per, k).hit
		end
		check(hit >= 2, "a Blade Storm against a wall breaks it (" .. hit .. " pieces)")
		check(
			BuildingState.tickStruct(D, { slot = "skill", coeff = 0 }) == 0,
			"a field that deals nothing breaks nothing"
		)
		local fields = string.sub(src(CS), (string.find(src(CS), "local function stepFields", 1, true)))
		check(string.find(fields, "tickBreak(hero, eff, f,", 1, true) ~= nil, "fields tick-break")
		local ch = string.sub(src(CS), (string.find(src(CS), "local function stepChannels", 1, true)))
		check(
			string.find(ch, "tickBreak(hero, eff, ch,", 1, true) ~= nil,
			"channels tick-break at their target"
		)
	end)

	test("Polish pass 11 #8: thrown street things scorch and dig where they land", function()
		local light = ThrowMath.hit(Config.Throw, "light")
		local medium = ThrowMath.hit(Config.Throw, "medium")
		check(
			light.structDmg and light.structDmg >= M.minDmg,
			"a thrown bench marks the street and chips walls"
		)
		check(medium.structDmg and medium.structDmg >= G.minDmg, "a thrown dumpster or robot digs a hole")
		check(medium.structDmg >= D.structure.chunkCost, "and knocks a piece out")
	end)

	---------------------------------------------------------------------------
	-- The table test: every damaging ability of every path
	---------------------------------------------------------------------------

	test(
		"Polish pass 11 #9: every damaging ability of every path breaks a wall and marks the ground",
		function()
			local paths: { [string]: number } = {}
			local bad = {}
			local rows = 0
			local ids = {}
			for id in A.list do
				table.insert(ids, id)
			end
			table.sort(ids)
			for _, id in ids do
				local eff = AbilityRules.effective(Config, id, 1, nil)
				local damaging = ((eff.coeff or 0) > 0 or (eff.endCoeff or 0) > 0 or (eff.dropCoeff or 0) > 0)
					and not eff.allyHeal
				if damaging then
					rows += 1
					local plan = CastPlan.build(eff, 0, 3, 0, 0, 0, 1, nil, {}, open, {})
					local dmg = BuildingState.abilityStruct(D, eff)
					local radius
					if eff.shape == "buff" then
						radius = 6 -- a counter's riposte or a skin's slap: at the robot (CombatService.riposte)
					elseif plan and BuildingState.LANDS[plan.shape] then
						radius = plan.radius or 8
					else
						radius = BuildingState.blastRadius(D, eff, plan and plan.radius)
					end
					if eff.slot == "basic" and not eff.structDmg then
						radius = math.min(radius, D.basicStructRadius)
					elseif eff.slot == "super" then
						radius *= D.superRadiusMult
					end
					-- at a wall 0.3 studs off its face, chest high: a basic twice (its hits add up), anything else once
					local book = oneBuilding()
					local knocked = 0
					for k = 1, if eff.slot == "basic" then 2 else 1 do
						knocked += #BuildingState.blast(D, book, 1, -18.3, 4.5, 0, radius, dmg, k).hit
					end
					local want = if eff.slot == "basic"
						then 1
						else math.max(1, math.min(3, dmg // D.structure.chunkCost))
					local ground = dmg >= M.minDmg and (eff.slot == "basic" or dmg >= G.minDmg)
					if knocked < want or not ground then
						table.insert(
							bad,
							string.format(
								"%s (%s %s: %d of %d, %d)",
								id,
								eff.set,
								eff.slot,
								knocked,
								want,
								dmg
							)
						)
					end
					paths[eff.set] = (paths[eff.set] or 0) + 1
				end
			end
			local nPaths = 0
			for _ in paths do
				nPaths += 1
			end
			check(
				rows > 350 and nPaths >= 27,
				"every path's damaging rows (" .. rows .. " rows, " .. nPaths .. " sets)"
			)
			check(#bad == 0, "every one breaks what it should: " .. table.concat(bad, "; "))
		end
	)

	test("Polish pass 11 #10: pins hold under tick breaks and line spots", function()
		local book = oneBuilding(true)
		for k = 1, 200 do
			BuildingState.blast(D, book, 1, -18.3, 4.5 + (k % 3) * 12, (k % 5) * 6 - 12, 10, 3600, k * 7)
		end
		local grid = BuildingState.grid(D, book, 1) :: any
		local gone = book.gone[1] or {}
		for i, p in grid.pieces do
			if p.kind == "pillar" or (p.kind == "slab" and p.storey == grid.storeys) then
				check(not gone[i], "a pinned building's pillars and roof stand")
			end
		end
		check(book.state[1] ~= BuildingState.COLLAPSED, "and it never comes down")
	end)

	---------------------------------------------------------------------------
	-- Server and device
	---------------------------------------------------------------------------

	test(
		"Polish pass 11 #11: impact notices are capped per area, so one fight never hides every other's",
		function()
			local times = { all = {}, cells = {} }
			local here = 0
			for _ = 1, 20 do
				if BuildingState.notice(D, times, 10, 10, 1) then
					here += 1
				end
			end
			check(here == D.impactRate, "one area still gets impactRate a second (" .. here .. ")")
			local there = 0
			for k = 1, 20 do
				if BuildingState.notice(D, times, 10 + k * D.impactCell, 10, 1) then
					there += 1
				end
			end
			check(
				there == D.impactServer - D.impactRate,
				"other areas get theirs up to the server's cap (" .. there .. ")"
			)
			check(BuildingState.notice(D, times, 10, 10, 2.5), "a second later the area is free again")
			check(has(BS, "BuildingState.notice(D, impactTimes"), "BuildingService sends through it")
		end
	)

	test("Polish pass 11 #12: a hit's hole opens with it, not with the next 2 Hz batch", function()
		check(D.hitFlush and D.hitFlush <= 0.15, "within hitFlush seconds")
		local hit = string.sub(src(BS), (string.find(src(BS), "function BuildingService.hit", 1, true)))
		check(string.find(hit, "flushSoon()", 1, true) ~= nil, "the hit sends its pieces soon")
		check(has(BS, "task.delay(D.hitFlush or 0.1"), "once a window")
	end)

	test(
		"Polish pass 11 #13: a wrecked building still cracks and chips; its cracks go with its pieces",
		function()
			check(has(BFX, "table.insert(list, folder)"), "the crack and chip rays see the drawn pieces")
			check(has(BFX, "addMark(m, markHost(hit))"), "a crack on a piece is the piece's")
			check(has(BFX, 'GetAttribute("WreckOf")'), "only the Wreck_ pieces host cracks")
			local ko = string.sub(src(BFX), (string.find(src(BFX), "local function knockOut", 1, true)))
			check(
				string.find(ko, "uncrack(part)", 1, true) == string.find(ko, "uncrack", 1, true),
				"knocked out: its cracks go"
			)
			local n = 0
			for _ in string.gmatch(src(BFX), "uncrack%(") do
				n += 1
			end
			check(n >= 4, "knocked out, falling and collapsing pieces all drop theirs (" .. n .. ")")
		end
	)
end
