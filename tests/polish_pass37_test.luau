-- The thirty-seventh polish pass (2026-11-27): destruction as a player lives it, after the balance passes (13, 14, 22,
-- 24, 33). #0 is a small pure sim of the whole loop on the real data (Config.Abilities through AbilityRules.effective,
-- BuildingState and Structure, CraterRules, the real world's buildings from WorldMap): how many casts and seconds a hero
-- of level 5, 15, 30 and 40 needs to hole a wall, drop a storey and bring down a small, medium and tower building, by
-- power kind and with the whole kit; how long a spree's wrecks stand before the drones mend them; and how the collapse
-- cap holds a spree. The fixes each have their own test. The list is notes/Polish Pass.md ("Thirty-seventh pass").
-- Called from tests/run.luau:
--   require("./polish_pass37_test")({ test = test, check = check, Config = Config, world = world })
-- ONLY="Polish pass 37" runs just these; PASS37_REPORT=1 prints the tables.

return function(T: any)
	local test, check, Config, world = T.test, T.check, T.Config, T.world
	local fs = require("@lune/fs")
	local process = require("@lune/process")
	local CastPlan = require("../src/shared/CastPlan")
	local AbilityRules = require("../src/shared/AbilityRules")
	local ChargeRules = require("../src/shared/ChargeRules")
	local BuildingState = require("../src/shared/BuildingState")
	local Structure = require("../src/shared/Structure")
	local CraterRules = require("../src/shared/CraterRules")
	local EnemySim = require("../src/shared/EnemySim")
	local IncidentSpots = require("../src/shared/IncidentSpots")
	local A = Config.Abilities
	local D = Config.Destruction
	local G = D.ground
	local report = process.env.PASS37_REPORT == "1"
	local function say(...)
		if report then
			print(...)
		end
	end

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

	---------------------------------------------------------------------------
	-- The sim's pieces
	---------------------------------------------------------------------------

	-- the median building of each size class in the real world (by height; plain boxes, not round, not a beacon's host)
	local function classes(): { [string]: any }
		local by = { small = {}, medium = {}, tower = {} }
		for _, b in world.buildings do
			if b.sx and not b.round and not b.fixed then
				local h = b.top - b.base
				local k = if h <= D.smallMax then "small" elseif h <= D.mediumMax then "medium" else "tower"
				table.insert(by[k], b)
			end
		end
		local out = {}
		for k, list in by do
			table.sort(list, function(a, b)
				return (a.top - a.base) * a.sx * a.sz < (b.top - b.base) * b.sx * b.sz
			end)
			out[k] = list[math.max(1, (#list + 1) // 2)]
		end
		return out
	end
	local SIZES = classes()

	-- one move as the sim casts it: its structure damage, blast radius and cooldown (pass 11 #9's reading of a cast)
	local function move(id: string, rank: number, charge: number?): any?
		local eff = AbilityRules.effective(Config, id, rank, nil)
		if charge and charge > 0 and ChargeRules.chargeable(eff) then
			ChargeRules.apply(Config.Combat, eff, charge)
		end
		local damaging = ((eff.coeff or 0) > 0 or (eff.endCoeff or 0) > 0 or (eff.dropCoeff or 0) > 0)
			and not eff.allyHeal
		if not damaging then
			return nil, 0, 0
		end
		local plan = CastPlan.build(eff, 0, 3, 0, 0, 0, 1, nil, {}, open, {})
		local dmg = BuildingState.abilityStruct(D, eff)
		local radius
		if eff.shape == "buff" then
			radius = 6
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
		local hold = if charge
				and charge > 0
				and eff.chargeLevel
			then (eff.charge and eff.charge.max or 1)
			else 0
		return {
			id = id,
			slot = eff.slot,
			dmg = dmg,
			radius = radius,
			cd = math.max(eff.cd or 0.5, 0.3),
			hold = hold,
		}
	end

	-- a set's moves in its list order
	local function setRows(set: string): (string?, { string }, string?)
		local basic, skills, super = nil, {}, nil
		for _, id in A.order do
			local row = A.list[id]
			if row.set == set then
				if row.slot == "basic" then
					basic = basic or id
				elseif row.slot == "skill" then
					table.insert(skills, id)
				elseif row.slot == "super" then
					super = super or id
				end
			end
		end
		return basic, skills, super
	end

	-- the kit a hero of `level` carries in `set`: the basic, the skill slots it has (its first damaging skills), the
	-- super from superLevel; ranks by level (5: all rank 1; 15: rank 2; 30: rank 3, super 2; 40: rank 5, super 3)
	local RANKS = { [5] = { 1, 1 }, [15] = { 2, 1 }, [30] = { 3, 2 }, [40] = { 5, 3 } }
	local function kit(set: string, level: number): { any }
		local basic, skills, super = setRows(set)
		local r = RANKS[level] or { 1, 1 }
		local out = {}
		local slots = AbilityRules.skillSlots(Config, level)
		for _, id in skills do
			if #out >= slots then
				break
			end
			local m = move(id, r[1])
			if m then
				table.insert(out, m)
			end
		end
		if super and AbilityRules.superUnlocked(Config, level) then
			local m = move(super, r[2])
			if m then
				table.insert(out, 1, m)
			end
		end
		local b = basic and move(basic, 1)
		if b then
			table.insert(out, b)
		end
		return out
	end

	-- one building in a book of its own, at the origin
	local function book1(box: any): (any, any)
		local b = { id = 1, hp = 10000, district = "A", x = 0, z = 0, sx = box.sx, sz = box.sz, base = 0 }
		b.top = box.top - box.base
		return BuildingState.new(D, { b }), b
	end

	-- where a hero standing at (hx, hz) aims next: the nearest point of the nearest standing ground-storey pillar or
	-- wall (it walks into the holes it made), chest high
	local function aim(book: any, hx: number, hz: number): (number?, number, number)
		local grid = BuildingState.grid(D, book, 1) :: any
		local gone = book.gone[1] or {}
		local best, bestD = nil, math.huge
		for _, i in grid.bearing[1] do
			if not gone[i] then
				local p = grid.pieces[i]
				local d = Structure.distance(p, hx, 4.5, hz)
				if d < bestD then
					best, bestD = p, d
				end
			end
		end
		if not best then
			return nil, 0, 0
		end
		local px = math.clamp(hx, best.cx - best.sx / 2, best.cx + best.sx / 2)
		local pz = math.clamp(hz, best.cz - best.sz / 2, best.cz + best.sz / 2)
		return px, math.min(4.5, best.cy + best.sy / 2), pz
	end

	-- A hero at the front face casting `moves` (first ready wins, a cast every `gap` s at most): the casts and seconds to
	-- the first hole, the first storey down and the collapse (nil: not within `limit` s)
	local GAP = 0.4
	local function breakRun(moves: { any }, box: any, limit: number?): any
		local book, b = book1(box)
		local hx, hz = 0, -b.sz / 2 - 2
		local ready = {}
		local t, casts = 0, 0
		local out: any = {}
		local stop = limit or 600
		while t < stop and not out.collapse do
			local pick = nil
			for k in moves do
				if (ready[k] or 0) <= t then
					pick = k
					break
				end
			end
			if not pick then
				local soon = math.huge
				for k in moves do
					soon = math.min(soon, ready[k] or 0)
				end
				t = math.max(t + 0.05, soon)
				continue
			end
			local m = moves[pick]
			t += m.hold
			local x, y, z = aim(book, hx, hz)
			if not x then
				break
			end
			casts += 1
			local r = BuildingState.blast(D, book, 1, x, y, z, m.radius, m.dmg, t)
			if #r.hit > 0 and not out.hole then
				out.hole = { casts = casts, t = t }
			end
			if (r.failed or r.state == BuildingState.COLLAPSED) and not out.storey then
				out.storey = { casts = casts, t = t }
			end
			if r.state == BuildingState.COLLAPSED then
				out.collapse = { casts = casts, t = t }
			end
			ready[pick] = t + m.cd
			t += GAP
		end
		return out
	end

	local function median(list: { number }): number
		if #list == 0 then
			return 0
		end
		local s = table.clone(list)
		table.sort(s)
		return s[(#s + 1) // 2]
	end
	local function range(list: { number }): string
		if #list == 0 then
			return "-"
		end
		local s = table.clone(list)
		table.sort(s)
		return string.format("%d (%d-%d)", s[(#s + 1) // 2], s[1], s[#s])
	end

	-- A spree on the real world: `n` heroes of `level` (paths in turn) in `district`, each bringing down the nearest
	-- building still standing to where it is (its whole kit, as breakRun), for `seconds`; then the drones mend it all
	-- (stepDrones once a second, stepHeld twice). cfg: Config.Destruction or a copy with numbers changed. Returns the
	-- collapses, the longest and median wait of a held building (its ground storey gone, the cap full), the most held
	-- at once, the wrecked when the spree ends and the seconds after it until the last wreck is mended.
	local function spree(
		cfg: any,
		n: number,
		level: number,
		district: string,
		seconds: number,
		inside: any?
	): any
		local book = BuildingState.new(cfg, world.buildings)
		local list = {}
		for _, b in world.buildings do
			if b.district == district and b.sx and not b.fixed then
				table.insert(list, b)
			end
		end
		local seed = 37
		local function rnd(): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local heroes = {}
		for h = 1, n do
			local b0 = list[1 + math.floor(rnd() * #list)]
			table.insert(heroes, {
				x = b0.x,
				z = b0.z,
				moves = kit(A.sets[(h - 1) % #A.sets + 1], level),
				ready = {},
				next = rnd() * 2,
				target = nil,
			})
		end
		local heldAt, waits = {}, {}
		local collapses, mostHeld = 0, 0
		local function pickTarget(hero: any): any?
			local best, bestD = nil, math.huge
			for _, b in list do
				if book.state[b.id] ~= BuildingState.COLLAPSED and not book.held[b.id] then
					local d = (b.x - hero.x) ^ 2 + (b.z - hero.z) ^ 2
					if d < bestD then
						best, bestD = b, d
					end
				end
			end
			return best
		end
		local dt = 0.1
		local t = 0
		local function heldStep(now: number)
			for _, h in BuildingState.stepHeld(cfg, book, now) do
				collapses += 1
				if heldAt[h.id] then
					table.insert(waits, now - heldAt[h.id])
					heldAt[h.id] = nil
				end
			end
		end
		while t < seconds do
			for _, hero in heroes do
				if t < hero.next then
					continue
				end
				local b = hero.target
				if not b or book.state[b.id] == BuildingState.COLLAPSED or book.held[b.id] then
					b = pickTarget(hero)
					if b and hero.target then
						-- the walk (or flight) over: 40 studs a second
						hero.next = t + math.sqrt((b.x - hero.x) ^ 2 + (b.z - hero.z) ^ 2) / 40
					end
					hero.target = b
					if b then
						hero.x, hero.z = b.x, b.z - b.sz / 2 - 2
					end
					continue
				end
				local pick = nil
				for k in hero.moves do
					if (hero.ready[k] or 0) <= t then
						pick = k
						break
					end
				end
				if not pick then
					continue
				end
				local m = hero.moves[pick]
				local grid = BuildingState.grid(cfg, book, b.id) :: any
				local gone = book.gone[b.id] or {}
				local best, bestD = nil, math.huge
				for _, i in grid.bearing[1] do
					if not gone[i] then
						local p = grid.pieces[i]
						local d = Structure.distance(p, hero.x, b.base + 4.5, hero.z)
						if d < bestD then
							best, bestD = p, d
						end
					end
				end
				if best then
					local px = math.clamp(hero.x, best.cx - best.sx / 2, best.cx + best.sx / 2)
					local pz = math.clamp(hero.z, best.cz - best.sz / 2, best.cz + best.sz / 2)
					local r = BuildingState.blast(cfg, book, b.id, px, b.base + 4.5, pz, m.radius, m.dmg, t)
					if r.changed and r.state == BuildingState.COLLAPSED then
						collapses += 1
					end
					if r.cut and not heldAt[b.id] then
						heldAt[b.id] = t
					end
				end
				hero.ready[pick] = t + m.cd
				hero.next = t + GAP
			end
			if math.floor(t / 0.5 + 1e-6) ~= math.floor((t - dt) / 0.5 + 1e-6) then
				heldStep(t)
				local h = 0
				for _ in book.held do
					h += 1
				end
				mostHeld = math.max(mostHeld, h)
			end
			if math.floor(t + 1e-6) ~= math.floor(t - dt + 1e-6) then
				BuildingState.stepDrones(cfg, book, t, inside)
			end
			t += dt
		end
		local wrecked = 0
		for _, b in list do
			if book.state[b.id] ~= 0 then
				wrecked += 1
			end
		end
		-- every hold left comes down; then the drones mend the district
		local stop = t
		local healed = nil
		while t < stop + 7200 do
			heldStep(t)
			BuildingState.stepDrones(cfg, book, t, inside)
			local left = 0
			for _, b in list do
				if book.state[b.id] ~= 0 then
					left += 1
				end
			end
			if left == 0 then
				healed = t - stop
				break
			end
			t += 1
		end
		for id, at in heldAt do
			local _ = id
			table.insert(waits, t - at)
		end
		table.sort(waits)
		return {
			buildings = #list,
			collapses = collapses,
			waitMax = waits[#waits] or 0,
			waitMid = waits[(#waits + 1) // 2] or 0,
			held = #waits,
			mostHeld = mostHeld,
			wrecked = wrecked,
			healed = healed,
		}
	end

	---------------------------------------------------------------------------
	-- #0 the measurements
	---------------------------------------------------------------------------

	-- casts of one kind alone to the collapse, per set (median, range over the 28 paths)
	local function kindTable(): { [string]: any }
		local rows = {}
		for _, kind in { "basic", "skill", "charged", "super" } do
			local per = { small = {}, medium = {}, tower = {}, hole = {}, crater = {} }
			for _, set in A.sets do
				local basic, skills, super = setRows(set)
				local pickList: { any } = {}
				if kind == "basic" then
					pickList = { basic and move(basic, 1) }
				elseif kind == "super" then
					pickList = { super and move(super, 1) }
				else
					local best = {}
					for _, id in skills do
						local m = move(id, 1, if kind == "charged" then 1 else nil)
						if m and (kind == "skill" or m.hold > 0) then
							table.insert(best, m)
						end
					end
					table.sort(best, function(a, b)
						return a.dmg < b.dmg
					end)
					pickList = { best[math.max(1, (#best + 1) // 2)] }
				end
				local m = pickList[1]
				if m then
					local solo = table.clone(m)
					solo.cd = 0 -- casts, not time
					solo.hold = 0
					for size, box in SIZES do
						local r = breakRun({ solo }, box, 4000)
						table.insert(per[size], if r.collapse then r.collapse.casts else 999)
						if size == "medium" then
							table.insert(per.hole, if r.hole then r.hole.casts else 999)
						end
					end
					table.insert(per.crater, CraterRules.radiusFor(G, m.dmg))
				end
			end
			rows[kind] = per
		end
		return rows
	end

	-- seconds with the whole kit to bring each size down, per level (median, range over the paths)
	local function levelTable(): { [number]: any }
		local out = {}
		for _, level in { 5, 15, 30, 40 } do
			local per = { small = {}, medium = {}, tower = {}, hole = {}, storey = {} }
			for _, set in A.sets do
				local moves = kit(set, level)
				for size, box in SIZES do
					local r = breakRun(moves, box, 600)
					table.insert(per[size], if r.collapse then r.collapse.t else 600)
					if size == "medium" then
						table.insert(per.hole, if r.hole then r.hole.t else 600)
						table.insert(per.storey, if r.storey then r.storey.t else 600)
					end
				end
			end
			out[level] = per
		end
		return out
	end

	test(
		"Polish pass 37 #0: the destruction loop's sim (hits and seconds to break, by level and kind)",
		function()
			for size, box in SIZES do
				say(
					string.format(
						"[pass37] %s: %d x %d x %d (%d pieces)",
						size,
						box.sx,
						box.sz,
						box.top - box.base,
						#Structure.build(
							D,
							{ x = 0, z = 0, sx = box.sx, sz = box.sz, base = 0, top = box.top - box.base }
						).pieces
					)
				)
			end
			local kinds = kindTable()
			for _, kind in { "basic", "skill", "charged", "super" } do
				local k = kinds[kind]
				say(
					string.format(
						"[pass37] %-8s casts: hole (medium) %s, collapse small %s, medium %s, tower %s; crater r %.1f",
						kind,
						range(k.hole),
						range(k.small),
						range(k.medium),
						range(k.tower),
						median(k.crater)
					)
				)
			end
			local levels = levelTable()
			for _, level in { 5, 15, 30, 40 } do
				local l = levels[level]
				say(
					string.format(
						"[pass37] level %d kit seconds: hole %s, storey %s (medium), collapse small %s, medium %s, tower %s",
						level,
						range(l.hole),
						range(l.storey),
						range(l.small),
						range(l.medium),
						range(l.tower)
					)
				)
			end
			-- the pass's spree numbers, before (the whole server's cap, 3 crews a district) and after
			local old = table.clone(D)
			old.collapseNear, old.collapseServer = nil, nil
			old.repair = table.clone(D.repair)
			old.repair.surge = nil
			local rows = {}
			for _, row in
				{
					{ 1, 15, "Downtown" },
					{ 5, 15, "Downtown" },
					{ 10, 30, "Downtown" },
					{ 10, 30, "OldTown" },
				}
			do
				local before = spree(old, row[1], row[2], row[3], 180)
				local after = spree(D, row[1], row[2], row[3], 180)
				table.insert(rows, { row = row, before = before, after = after })
				for _, pair in { { "before", before }, { "after", after } } do
					local r = pair[2]
					say(
						string.format(
							"[pass37] spree %s: %d heroes level %d, %s (%d buildings), 3 min: %d collapses, %d held (wait median %.1f s, longest %.1f s, %d at once), %d wrecked at the end, all mended %s s later",
							pair[1],
							row[1],
							row[2],
							row[3],
							r.buildings,
							r.collapses,
							r.held,
							r.waitMid,
							r.waitMax,
							r.mostHeld,
							r.wrecked,
							if r.healed then string.format("%.0f", r.healed) else "never"
						)
					)
				end
			end
			check(median(kinds.super.small) <= 3, "a super brings a small building down in a few")
			check(median(kinds.basic.small) >= 8, "basics alone take a while (no one-button wrecks)")
			local one = rows[1]
			check(
				one.after.held == 0 and one.after.healed == one.before.healed,
				"one hero's wrecks are mended exactly as before (" .. tostring(one.after.healed) .. " s)"
			)
			for _, r in rows do
				-- (10 heroes flattening all of Old Town's small houses in 3 minutes still queue there: about 30 s)
				check(
					r.after.waitMax <= math.max(r.before.waitMax, 12)
						and (r.after.waitMid <= 12 or r.after.waitMid <= r.before.waitMid / 4),
					"a held building waits a few seconds, not minutes ("
						.. r.row[3]
						.. ": "
						.. string.format("%.1f", r.after.waitMid)
						.. " s)"
				)
				check(
					r.after.healed ~= nil and r.after.healed <= (r.before.healed or math.huge),
					"and the district is mended no later than before"
				)
			end
			check(rows[3].after.healed <= 0.6 * rows[3].before.healed, "a big spree is mended far sooner")
			check(
				rows[3].after.healed >= D.repair.collapsedAfter + D.repair.each,
				"but every wreck still stands its quiet wait first"
			)
		end
	)

	---------------------------------------------------------------------------
	-- The fixes
	---------------------------------------------------------------------------

	-- a small Downtown block of buildings in a book of their own (ids 1..n, 40 studs apart, or `gap` apart)
	local function row(n: number, gap: number?): any
		local list = {}
		for i = 1, n do
			table.insert(list, {
				id = i,
				hp = 10000,
				district = "A",
				x = (i - 1) * (gap or 40),
				z = 0,
				sx = 24,
				sz = 24,
				base = 0,
				top = 24,
			})
		end
		return BuildingState.new(D, list), list
	end
	-- bring building id down at time t (its whole ground storey)
	local function drop(book: any, b: any, t: number, cfg: any?): any
		local r
		for k = 1, 30 do
			r = BuildingState.blast(
				cfg or D,
				book,
				b.id,
				b.x,
				4.5,
				b.z - b.sz / 2 + 1,
				30,
				9000,
				t + k * 0.001
			)
			if r.state == BuildingState.COLLAPSED or r.cut then
				return r
			end
		end
		return r
	end

	test("Polish pass 37 #1: a drone never mends a building round a hero standing in it", function()
		local book, list = row(2)
		drop(book, list[1], 0)
		check(book.state[1] == BuildingState.COLLAPSED, "down")
		local inside = { [1] = true }
		local function fn(id: number): boolean
			return inside[id] == true
		end
		local T = D.repair.collapsedAfter
		local _, started = BuildingState.stepDrones(D, book, T + 1, fn)
		check(#started == 0, "no job on a wreck with a hero in it")
		inside[1] = nil
		_, started = BuildingState.stepDrones(D, book, T + 2, fn)
		check(#started == 1 and started[1].target == 1, "the drone starts once they are out")
		inside[1] = true -- they walk back in during the job
		local repaired = BuildingState.stepDrones(D, book, T + 2 + D.repair.each, fn)
		check(#repaired == 0 and book.state[1] == BuildingState.COLLAPSED, "the job ends unmended round them")
		inside[1] = nil
		BuildingState.stepDrones(D, book, T + 3 + D.repair.each, fn)
		repaired = BuildingState.stepDrones(D, book, T + 3 + 2 * D.repair.each, fn)
		check(#repaired == 1 and book.state[1] == 0, "then it is mended")
		-- no inside function: as before
		local b2, l2 = row(1)
		drop(b2, l2[1], 0)
		BuildingState.stepDrones(D, b2, T + 1)
		check(#BuildingState.stepDrones(D, b2, T + 1 + D.repair.each) == 1, "without a check, as before")
		-- the box: in the rubble or a holed storey yes, on the roof no
		local b = list[2]
		local C = D.repair.clear
		check(BuildingState.inBox(b, b.x, 3, b.z, C.pad, C.above), "standing in its footprint is inside")
		check(BuildingState.inBox(b, b.x + b.sx / 2 + 1, 3, b.z, C.pad, C.above), "at its wall's face too")
		check(not BuildingState.inBox(b, b.x, b.top + 3, b.z, C.pad, C.above), "on its roof is not")
		check(
			not BuildingState.inBox(b, b.x + b.sx / 2 + 4, 3, b.z, C.pad, C.above),
			"the street beside it is not"
		)
		check(
			has(SV .. "BuildingService.luau", "BuildingState.stepDrones(D, book, os.clock(), heroInside)")
				and has(
					SV .. "BuildingService.luau",
					"BuildingState.inBox(b, pos.X, pos.Y, pos.Z, C.pad, C.above)"
				),
			"BuildingService asks about every hero"
		)
	end)

	test("Polish pass 37 #2: robots on a roof fall with it, never hang over the rubble", function()
		local top = 30
		local sim = EnemySim.new(Config, {
			heightAt = function(x: number, z: number): number
				if math.abs(x) <= 12 and math.abs(z) <= 12 then
					return top
				end
				return 0
			end,
		})
		local guard = EnemySim.spawn(sim, "BruteBot", 0, top, 0, 10) :: any
		local turret = EnemySim.spawn(sim, "Turret", 6, top, 6, 10) :: any
		local street = EnemySim.spawn(sim, "BruteBot", 40, 0, 0, 10) :: any
		check(guard and turret and street, "spawned")
		local gy, ty, sy = guard.y, turret.y, street.y
		check(gy > top and ty > top, "they stand on the roof")
		top = 4 -- the building came down: its rubble heap
		local n = EnemySim.floorGone(sim, 0, 0, 24, 24)
		check(n == 2, "both over it fall (" .. n .. ")")
		for k = 1, 60 do
			EnemySim.step(sim, k / 30, {})
		end
		local half = EnemySim.halfHeight(guard.cfg)
		check(
			guard.y >= top - 0.1 and guard.y <= top + half + 0.6,
			"the guard is down on the rubble (" .. guard.y .. ")"
		)
		check(
			turret.y < ty - 10 and turret.y <= top + EnemySim.halfHeight(turret.cfg) + 0.6,
			"and the turret"
		)
		check(street.y == sy, "a robot on the street is left alone")
		check(EnemySim.floorGone(sim, 0, 0, 24, 24) == 0, "once")
		check(
			has(SV .. "BuildingService.luau", "BuildingService.Fell:Fire(b)")
				and has("src/server/init.server.luau", "BuildingService.Fell:Connect(EnemyService.floorGone)")
				and has(SV .. "EnemyService.luau", "EnemySim.floorGone(sim, b.x, b.z, b.sx, b.sz)"),
			"collapses and fallen storeys drop them on the server"
		)
	end)

	test("Polish pass 37 #3: the collapse cap is one place's, not the whole server's", function()
		local book, list = row(12, 60)
		for i = 1, 3 do
			check(drop(book, list[i], 0).state == BuildingState.COLLAPSED, "collapse " .. i)
		end
		-- the 4th within collapseNear of the three is held up, as before
		local r = drop(book, list[4], 1)
		check(r.cut and book.held[4], "a 4th beside them waits its turn")
		-- one across town (collapseNear away from all three) comes down now
		local far = list[8]
		check((far.x - list[3].x) >= D.collapseNear, "far enough")
		check(drop(book, far, 1).state == BuildingState.COLLAPSED, "a collapse across town is not held up")
		check(#BuildingState.stepHeld(D, book, 2) == 0, "the held one still waits for its own place")
		check(#BuildingState.stepHeld(D, book, D.collapseTime + 0.1) == 1, "then comes down")
		-- the server's ceiling
		local wide = {}
		for i = 1, 12 do
			table.insert(wide, {
				id = i,
				hp = 10000,
				district = "A",
				x = i * 400,
				z = 0,
				sx = 24,
				sz = 24,
				base = 0,
				top = 24,
			})
		end
		local b2 = BuildingState.new(D, wide)
		local down = 0
		for i = 1, 12 do
			if drop(b2, wide[i], 0).state == BuildingState.COLLAPSED then
				down += 1
			end
		end
		check(down == D.collapseServer, "at most collapseServer at once on the server (" .. down .. ")")
		-- no collapseNear: the old whole-server cap
		local old = table.clone(D)
		old.collapseNear = nil
		local b3 = BuildingState.new(old, wide)
		local n3 = 0
		for i = 1, 5 do
			if drop(b3, wide[i], 0, old).state == BuildingState.COLLAPSED then
				n3 += 1
			end
		end
		check(n3 == D.maxCollapses, "the old rule kept for a config without it")
	end)

	test("Polish pass 37 #4: a building held up by the cap is never mended before it falls", function()
		local book, list = row(4)
		for i = 1, 3 do
			drop(book, list[i], 0)
		end
		drop(book, list[4], 0)
		check(book.held[4] == true, "held")
		check(not BuildingState.repairable(D, book, 4, 1000), "not repairable while held")
		-- (the cap would never hold it this long, but a quiet held one used to be mended first)
		local _, started = BuildingState.stepDrones(D, book, D.repair.damagedAfter + 1)
		for _, d in started do
			check(d.target ~= 4, "no drone takes it")
		end
		check(#BuildingState.stepHeld(D, book, D.collapseTime + 1) == 1, "it comes down")
		check(book.state[4] == BuildingState.COLLAPSED, "Collapsed")
	end)

	test("Polish pass 37 #5: a badly wrecked district calls in more crews", function()
		local n = 40
		local book, list = row(n, 30)
		for i, b in list do
			-- far apart in time so the cap never holds them
			drop(book, b, i * 10)
		end
		local wrecked = 0
		for id = 1, n do
			wrecked += if book.state[id] ~= 0 then 1 else 0
		end
		check(wrecked == n, "all " .. n .. " down")
		local t = n * 10 + D.repair.collapsedAfter + 1
		local _, started = BuildingState.stepDrones(D, book, t)
		local S = D.repair.surge
		local want = D.repair.dronesPerDistrict + math.min(S.max, n // S.per)
		check(#started == want, "crews: " .. #started .. " (want " .. want .. ")")
		-- a few wrecks: only the district's own crews
		local b2, l2 = row(5, 30)
		for i, b in l2 do
			drop(b2, b, i * 10)
		end
		local _, s2 = BuildingState.stepDrones(D, b2, 50 + D.repair.collapsedAfter + 1)
		check(#s2 == D.repair.dronesPerDistrict, "a hero's few wrecks: the 3 crews as before (" .. #s2 .. ")")
		check(
			S.per >= 5 and S.max <= 12,
			"inside the device's drone draw (one model a job, near the camera only)"
		)
	end)

	test("Polish pass 37 #6: incident sites stand on whole buildings, held whole while they run", function()
		local wrecked: { [number]: boolean } = {}
		local picked = 0
		local rng = {
			int = function(_, a, b)
				return math.floor((a + b) / 2)
			end,
			chance = function()
				return false
			end,
			range = function(_, a, b)
				return (a + b) / 2
			end,
		}
		local function find(kind: string): any
			return IncidentSpots.find(Config, world, kind, 0, 0, 0, 3000, rng, { hops = 5 })
		end
		local kinds = { "nest", "tower", "roof", "sign" }
		local first: { [string]: any } = {}
		for _, k in kinds do
			first[k] = find(k)
			check(first[k] ~= nil and first[k].building ~= nil, k .. " spot found")
		end
		for _, k in kinds do
			wrecked[first[k].building] = true
		end
		for _, id in first.roof.roofs do
			wrecked[id] = true
		end
		IncidentSpots.standing = function(id: number): boolean
			return not wrecked[id]
		end
		local ok, err = pcall(function()
			for _, k in kinds do
				local s2 = find(k)
				check(s2 ~= nil, k .. " still found")
				if s2 then
					picked += 1
					check(not wrecked[s2.building], k .. " is never on a wreck")
					for _, id in s2.roofs or {} do
						check(not wrecked[id], "a roof chase never hops onto a wreck")
					end
				end
			end
		end)
		IncidentSpots.standing = nil
		check(ok, tostring(err))
		check(picked == #kinds, "every kind")
		-- what a live site holds whole
		check(
			#IncidentSpots.holds(first.nest) == 1
				and IncidentSpots.holds(first.nest)[1] == first.nest.building,
			"a nest's roof"
		)
		check(#IncidentSpots.holds(first.roof) == #first.roof.roofs, "every roof of a chase")
		check(
			#IncidentSpots.holds({ kind = "street", x = 0, y = 0, z = 0 }) == 0,
			"a street site holds nothing"
		)
		check(
			has(SV .. "IncidentService.luau", "BuildingService.pin(bid, true)")
				and has(SV .. "IncidentService.luau", "BuildingService.pin(bid, false)")
				and has(
					SV .. "BuildingService.luau",
					"IncidentSpots.standing = function(id: number): boolean"
				),
			"the server holds them and lets go at the end, and every site finder reads the book"
		)
		-- pins stay shells: a pinned building takes holes, never falls
		local book, list = row(1)
		BuildingState.pin(book, 1, true)
		for k = 1, 20 do
			BuildingState.blast(D, book, 1, list[1].x, 4.5, list[1].z - 11, 30, 9000, k)
		end
		check(book.state[1] ~= BuildingState.COLLAPSED, "a held site never comes down")
	end)
end
