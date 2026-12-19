-- Act 3 "Become One" (missions lane, Everything Left 304, 254, 255, 308, 309 and 310, 2026-11-22): Taken, Uneasy
-- Truce, Guardian Protocol, Hero Hall, The Core and Become One. Their order and levels, choices 13 to 18
-- (reputation only) and the save's room (v18), the boss scripts through Shared.FakeBoss (move lists, Crane's
-- stolen forms, Spark cells and overload), the layouts' points, the comic pages, Duchess Vanta's unmasking,
-- Lodestar's sacrifice and his empty HQ spot, the dresses and both endings. Run by tests/run.luau (ONLY="Act 3"
-- runs this file); the Missions walk plays them start to finish.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local FakeBoss = require("../src/shared/FakeBoss")
	local FakeRules = require("../src/shared/FakeRules")
	local GuidePlan = require("../src/shared/GuidePlan")
	local NetSchema = require("../src/shared/NetSchema")
	local PocketLayout = require("../src/shared/PocketLayout")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local Remotes = require("../src/shared/Remotes")
	local StoryPlan = require("../src/shared/StoryPlan")
	local S = Config.Story

	local IDS = { "Taken", "UneasyTruce", "GuardianProtocol", "HeroHall", "TheCore", "BecomeOne" }

	-- every step a side can play in a mission: its list plus each branch option
	local function steps(m: any, side: string): { any }
		local out = table.clone(m[side])
		for _, list in (m.branches and m.branches[side]) or {} do
			for _, st in (if type(list) == "table" and list.kind == nil then list else { list }) do
				table.insert(out, st)
			end
		end
		return out
	end

	test("Act 3: the six missions, their order, levels, act and the finale", function()
		for i, id in IDS do
			local num = 12 + i
			local m = S.missions[num]
			check(m ~= nil and m.id == id and m.act == 3, id .. " is mission " .. num .. " in Act 3")
			-- (polish pass 29) the gates after nate's levels 10 to 15 card: 15, 15, 16, 17, 18, 20 (was 15 to 20)
			local gate = ({ 15, 15, 16, 17, 18, 20 })[i]
			check(m ~= nil and m.minLevel == gate, id .. " opens at level " .. gate)
			check(StoryPlan.actOf(Config, num) == 3, id .. " is in Act 3")
			check(#m.hero == #m.villain and #m.hero >= 4, id .. ": both sides' lists, 4 steps or more")
			local split = false
			for k, st in m.hero do
				split = split or st ~= m.villain[k]
			end
			check(split, id .. ": hero and villain play different steps somewhere")
			check(m.blurb and #m.blurb <= 75, id .. ": a Journal blurb that fits a phone row")
		end
		check(not StoryPlan.soon(Config, 3) and S.acts[3].soon == nil, "Act 3 is out")
		check(S.missions[18].finale and StoryPlan.actLast(Config, 18), "Become One ends Act 3")
		check(S.missions[19] == nil, "nothing after Become One")
		check(#S.missions <= S.saveRoom.missions and #S.choices <= S.saveRoom.choices, "the save has room")
		check(S.saveRoom.missions == 24 and S.saveRoom.choices == 24, "room for 24 missions and choices")
	end)

	test("Act 3: choices 13 to 18 pay reputation only", function()
		for n = 13, 18 do
			local c = S.choices[n]
			check(
				c and c.act == 3 and c.mission == n and c.skillPoints == 0,
				"choice " .. n .. " is mission " .. n .. "'s"
			)
			for _, side in { "hero", "villain" } do
				check(#c[side] == 2, "choice " .. n .. " " .. side .. " has 2 options")
				local tracks = {}
				for _, o in c[side] do
					check(o.rep ~= nil and o.gear == nil and o.unlock == nil, o.label .. ": reputation only")
					check(o.flag ~= nil and #o.label <= 26, o.label .. ": a flag and a label that fits")
					tracks[o.rep[1]] = true
				end
				check(tracks.city and tracks.side, "choice " .. n .. " " .. side .. ": City Rep or side Rep")
			end
			check(StoryPlan.actSkillPoints(Config, 3) == 0, "Act 3 pays no Skill Points")
		end
		-- a choice is asked in its own mission, on both sides
		for n = 13, 18 do
			for _, side in { "hero", "villain" } do
				local asked = false
				for _, st in S.missions[n][side] do
					asked = asked or (st.kind == "choice" and st.choice == n)
				end
				check(asked, IDS[n - 12] .. " " .. side .. " asks choice " .. n)
			end
		end
	end)

	test("Act 3: the save (v18) has a slot for every choice and keeps the old picks", function()
		check(ProfileSchema.VERSION >= 18, "save v18")
		local p = ProfileSchema.default()
		local st = p.characters[1].story
		check(#st.choices == #S.choices and #st.choices >= 18, "a new save has 18 slots")
		-- an Act 2 save (12 slots, v17) gains six 0 slots and keeps its picks
		local old = ProfileSchema.default()
		old.version = 17
		local os_ = old.characters[1].story
		os_.choices = { 1, 2, 1, 2, 1, 2, 1, 2, 1, 2, 1, 2 }
		os_.missions = 2 ^ 12 - 1
		os_.act = 2
		local back = ProfileSchema.load(old)
		local bs = back.characters[1].story
		check(back.version == ProfileSchema.VERSION, "migrated to today's version")
		check(#bs.choices == #S.choices, "the new slots are added")
		check(bs.choices[12] == 2 and bs.choices[1] == 1, "the old picks are kept")
		for n = 13, 18 do
			check(bs.choices[n] == 0, "slot " .. n .. " reads not yet")
		end
		check(bs.missions == 2 ^ 12 - 1 and bs.act == 2, "clears and act kept")
		check(StoryPlan.canEnter(Config, bs, 15, 13), "the Act 2 hero can start Taken")
		-- picks on Act 3 save and pay once
		local ok, fx = StoryPlan.pick(Config, bs, 13, 1, "hero")
		check(ok and fx and fx.rep ~= nil and (fx.skillPoints or 0) == 0, "Act 3's first choice picks")
		check(not StoryPlan.pick(Config, bs, 13, 2, "hero"), "and only once")
		-- junk in the new slots is repaired
		local junk = ProfileSchema.default()
		junk.characters[1].story.choices[17] = 9
		local jl = ProfileSchema.load(junk).characters[1].story
		check(jl.choices[17] == 2, "a bad Act 3 pick is clamped to the options")
		-- the Journal can start every mission (the MissionEnter schema once stopped at 6)
		local sch = Remotes.MissionEnter.schema
		check(
			NetSchema.validate(sch, { 18 }, 1) and NetSchema.validate(sch, { 13 }, 1),
			"MissionEnter takes Act 3's missions"
		)
		check(not NetSchema.validate(sch, { 25 }, 1), "and not past the save's room")
	end)

	test("Act 3: every scripted boss telegraphs, opens up and breaks phases (move lists)", function()
		local used = {}
		for n = 13, 18 do
			for _, side in { "hero", "villain" } do
				for _, st in steps(S.missions[n], side) do
					if st.kind == "boss" and st.script then
						used[st.script] = true
						check(S.bossScripts[st.script] ~= nil, st.script .. " is a boss script")
						check(
							st.shouts and st.shouts[2] and st.shouts[3],
							st.script .. " shouts at both breaks"
						)
					end
				end
			end
		end
		for _, name in { "collector", "radiant2", "bulwark2", "skylance2", "crane" } do
			local K = S.bossScripts[name]
			check(used[name] == true, name .. " is used by an Act 3 mission")
			check(K.moves and #K.moves == #K.phases + 1, name .. ": a move list per phase")
			for p, list in K.moves do
				local opens = false
				for _, mv in list do
					local a = K.attacks[mv]
					check(a ~= nil, name .. " phase " .. p .. ": move " .. mv)
					opens = opens or (a and a.open and a.open > 0)
				end
				check(
					opens or name == "crane" and p == 1,
					name .. " phase " .. p .. " has a move that opens it up"
				)
			end
			for mv, a in K.attacks do
				check(
					a.warn >= 0.8 and (a.warnFast or a.warn) >= 0.8,
					name .. " " .. mv .. ": telegraphed 0.8 s+"
				)
				check(a.hurt <= 0.2, name .. " " .. mv .. ": never more than a fifth of health")
				if a.open then
					check(S.openWords[a.id] ~= nil, a.id .. " has its open word")
				end
			end
			local st = FakeBoss.new(Config, 0, K)
			local seen = { warn = 0, strike = 0, opens = 0, breaks = 0, shapes = {}, forms = {}, ids = {} }
			local bx, bz = 0, 0
			for t = 0, 150, 0.1 do
				local hp = math.max(0.05, 1 - t / 120)
				for _, ev in FakeBoss.step(Config, st, t, hp, bx, bz, 20, 5, 0.3) do
					if ev.kind == "break" then
						seen.breaks += 1
						check(not FakeBoss.open(st, t), name .. ": untouchable in a break")
					elseif ev.kind == "form" then
						seen.forms[ev.form] = true
						check(st.phase == 1, name .. ": forms change in phase 1 only")
					elseif ev.kind == "warn" then
						seen.warn += 1
						seen.shapes[ev.attack.shape] = true
						seen.ids[ev.attack.id] = true
						check(
							ev.attack.warn >= 0.8,
							name .. ": every move is readable (" .. ev.attack.warn .. ")"
						)
					elseif ev.kind == "strike" then
						seen.strike += 1
						local a = ev.attack
						if a.open and a.open > 0 then
							seen.opens += 1
						end
						if a.dash then
							local d = math.sqrt((a.dash[1] - bx) ^ 2 + (a.dash[2] - bz) ^ 2)
							check(d <= 80, name .. ": a dash ends in the arena, no teleport (" .. d .. ")")
						end
						check(a.hurt <= 0.2, name .. ": a strike never takes more than a fifth of health")
					end
				end
			end
			check(seen.warn > 10 and seen.strike > 10, name .. " attacks through the fight")
			check(seen.opens > 3, name .. " leaves openings")
			check(seen.breaks == 2, name .. " breaks twice (" .. seen.breaks .. ")")
			check(
				seen.shapes.lines and seen.shapes.circles and seen.shapes.ring,
				name .. " varies its shapes"
			)
			local n = 0
			for _ in seen.ids do
				n += 1
			end
			check(n >= 4, name .. " uses 4 moves or more (" .. n .. ")")
			if name == "crane" then
				local f = 0
				for _ in seen.forms do
					f += 1
				end
				check(f >= 3, "Crane cycles his stolen forms (" .. f .. ")")
				check(
					seen.ids.SparkGrab and seen.ids.FloorBreak and seen.ids.OverloadNova,
					"Crane's big beats play"
				)
			end
		end
		-- Crane's forms: one copied power per archetype, each its own moves
		local K = S.bossScripts.crane
		check(#K.forms.list == 5 and K.forms.every >= 15, "five stolen forms, a new one every 20 s")
		for _, f in K.forms.list do
			check(
				#f.moves >= 2 and string.sub(f.name, 1, 7) == "STOLEN ",
				f.id .. ": a named form with moves"
			)
		end
		-- the cells: each one broken takes his health a share of phase 2 down, the last to phase 3's line
		check(K.cells.phase == 2 and K.cells.count >= 3 and K.cells.hits >= 4, "Spark cells in phase 2")
		local last = 2
		for b = 0, K.cells.count do
			local fr = FakeBoss.cellFrac(K, b)
			check(fr < last + 1e-9, "each cell brings him lower (" .. fr .. ")")
			last = fr
		end
		check(
			math.abs(FakeBoss.cellFrac(K, K.cells.count) - K.phases[2]) < 0.01,
			"the last cell ends phase 2"
		)
		check(
			K.overload.phase == 3 and K.overload.slow < 1 and K.overload.dmg > 1,
			"overload: slower, harder"
		)
		check(
			K.attacks.grab.steal and K.attacks.grab.steal <= 6,
			"SPARK GRAB steals a skill for a few seconds"
		)
		check(string.format(S.stealText, "Bolt") == "STOLEN: Bolt!", "the stolen skill's toast")
		check(
			Remotes.CooldownLock and Remotes.CooldownLock.dir == "S2C",
			"the device hears which skill was stolen"
		)
	end)

	test("Act 3: the bosses' looks (Hero Hall's Mk II gatekeepers, Crane's stolen body)", function()
		local want = {
			HeroHall = { "RadiantMk2", "BulwarkMk2", "SkylanceMk2" },
			BecomeOne = { "CraneStolen" },
		}
		for n = 13, 18 do
			local m = S.missions[n]
			local dressed = {}
			for _, side in { "hero", "villain" } do
				for _, st in steps(m, side) do
					if st.dress then
						dressed[st.dress] = true
						local d = FakeRules.dress(Config, st.dress)
						check(d ~= nil and d.name ~= nil, st.dress .. " resolves to a look")
						check(Config.Enemies[st.enemy] ~= nil, st.dress .. " is over a real enemy")
					end
				end
			end
			for _, id in want[m.id] or {} do
				check(dressed[id], m.id .. " wears " .. id)
			end
		end
		check(S.dress.RadiantMk2.famous and S.dress.CraneStolen.robot, "fakes over fakes, Crane over a robot")
		local gates = {}
		for _, st in S.missions[16].hero do
			if st.kind == "boss" then
				table.insert(gates, st.enemy)
			end
		end
		check(
			table.concat(gates, ",") == "Radiant,Bulwark,Skylance",
			"Radiant, Bulwark and Skylance hold the gates"
		)
	end)

	test("Act 3: the layouts have every point and list the steps use", function()
		for n = 13, 18 do
			local m = S.missions[n]
			local l = PocketLayout.build(Config, 1, m.layout)
			check(l ~= nil, m.id .. ": layout " .. tostring(m.layout))
			for _, side in { "hero", "villain" } do
				for _, st in steps(m, side) do
					for _, key in { st.at, st.to, st.focus, st.lodestar, st.holo, st.who and st.at } do
						check(l.points[key] ~= nil, m.id .. " " .. side .. ": point " .. tostring(key))
					end
					if st.list then
						check(#(l.lists[st.list] or {}) >= (st.points or 1), m.id .. ": list " .. st.list)
					end
					if st.kind == "chase" then
						check(#(l.lists.path or {}) >= 3, m.id .. ": a chase path")
					end
					if st.kind == "boss" then
						check(l.points[st.at or "boss"] ~= nil, m.id .. ": the boss point")
					end
				end
			end
		end
	end)

	test("Act 3: the Chairman unmasked as Duchess Vanta, Lodestar's sacrifice and the comic pages", function()
		local pages = Config.Cinema.comic.pages
		local comics = {}
		for n = 13, 18 do
			for _, side in { "hero", "villain" } do
				for _, st in steps(S.missions[n], side) do
					if st.comic then
						comics[st.comic] = true
						check(pages[st.comic] ~= nil, st.comic .. " is a comic page")
					end
				end
			end
		end
		for _, id in { "vantaMask", "lodestarLight", "vigilEnd", "syndicateEnd", "lastSpark" } do
			check(comics[id], id .. " plays")
			for i in (pages[id] and pages[id].panels) or {} do
				check(Config.ComicArt.panels[id .. "." .. i] ~= nil, id .. "." .. i .. " has an art row")
			end
		end
		-- the unmasking happens at the truce (14) and Vanta speaks from then on
		check(S.guides.speakers.vanta ~= nil, "Vanta has her own speaker card")
		check(
			Config.NpcLooks.cast.vanta ~= nil and Config.ComicArt.aliases.vanta == "Vanta",
			"her look and portrait"
		)
		local first = nil
		for n = 1, 18 do
			for _, side in { "hero", "villain" } do
				for _, st in S.missions[n][side] or {} do
					for _, l in st.lines or {} do
						if l.who == "vanta" and not first then
							first = n
						end
					end
				end
			end
		end
		check(first == 14, "Vanta first speaks at the truce (" .. tostring(first) .. ")")
		-- Lodestar's sacrifice in The Core, both sides, and no Lodestar lines after it
		for _, side in { "hero", "villain" } do
			local sac = false
			for _, st in S.missions[17][side] do
				sac = sac or st.sacrifice ~= nil
			end
			check(sac, "The Core " .. side .. ": Lodestar's sacrifice plays")
			for _, st in S.missions[18][side] do
				for _, l in st.lines or {} do
					check(l.who ~= "lodestar", "Become One " .. side .. ": Lodestar is gone (no lines)")
				end
			end
		end
		-- his HQ spot after The Core: a memorial, Patch's lines
		local story = ProfileSchema.newCharacter().story
		for n = 1, 16 do
			StoryPlan.clear(story, n)
		end
		check(not GuidePlan.lodestarGone(Config, story), "Lodestar still at the HQ before The Core")
		StoryPlan.clear(story, 17)
		check(GuidePlan.lodestarGone(Config, story), "gone from the HQ after The Core")
		local g = S.guides.lodestar.gone
		check(g and #g.lines >= 2 and g.prompt == "Remember", "the memorial's prompt and lines")
		for _, l in g.lines do
			check(type(l) == "string" and #l > 0 and #l <= 90, "a memorial line fits a bubble")
		end
		local said = GuidePlan.talk(Config, story, "hero", 1)
		check(said and said.who == "patch" and said.text == g.lines[1], "Patch remembers him at the star")
	end)

	test(
		"Act 3: both endings (Vigil: Crane arrested; Syndicate: locked in his vault, his tower taken)",
		function()
			check(StoryPlan.ending(Config, 18, "hero") == "act3", "the Vigil's ending")
			check(StoryPlan.ending(Config, 18, "villain") == "act3s", "the Syndicate's ending")
			check(
				StoryPlan.ending(Config, 12) == "act2" and StoryPlan.ending(Config, 6) ~= nil,
				"older endings unchanged"
			)
			check(StoryPlan.ending(Config, 17, "hero") == nil, "only the finale ends the act")
			local v, s = S.ending.act3, S.ending.act3s
			check(string.find(v.headline, "ARRESTED", 1, true) ~= nil, "Crane is arrested")
			check(string.find(s.headline, "CRANE TOWER", 1, true) ~= nil, "the Syndicate takes his tower")
			for _, e in { v, s } do
				check(
					e.seconds >= 5 and e.seconds <= 20 and #e.lines >= 2,
					e.headline .. ": a 5 to 20 s card"
				)
				for _, l in e.lines do
					check(S.guides.speakers[l.who] ~= nil, e.headline .. ": speaker " .. l.who)
				end
			end
			-- the finale's split pages: human again / the vault door
			local hero, villain = {}, {}
			for _, st in S.missions[18].hero do
				hero[st.comic or ""] = true
			end
			for _, st in S.missions[18].villain do
				villain[st.comic or ""] = true
			end
			check(hero.vigilEnd and not hero.syndicateEnd, "the Vigil sees the arrest")
			check(villain.syndicateEnd and not villain.vigilEnd, "the Syndicate sees the vault and the tower")
		end
	)

	test(
		"Act 3: gaps137 the Spark Vault's rows of pods, a sleeper floating in each, clear of play",
		function()
			local l = PocketLayout.build(Config, 1, "vault")
			local sl = l.lists.sleepers or {}
			check(#sl >= 30, #sl .. " pods with sleepers")
			local function d2(a: { number }, x: number, z: number): number
				return math.sqrt((a[1] - x) ^ 2 + (a[3] - z) ^ 2)
			end
			local bad = {}
			for _, p in sl do
				local why = nil
				if d2(l.points.boss, p[1], p[3]) < 75 then
					why = "on the Collector's floor"
				end
				for _, key in { "path", "loads", "racks", "pods" } do
					for _, q in l.lists[key] or {} do
						if d2(q, p[1], p[3]) < 9 then
							why = "by " .. key
						end
					end
				end
				if math.abs(p[1] - l.cx) > 192 or p[3] - l.cz > 100 then
					why = "out of the hall"
				end
				if why then
					table.insert(bad, why)
				end
			end
			check(#bad == 0, table.concat(bad, ", "))
			-- see-through glass (the dress gives the pods Glass at 0.55) and no pod in the robots' heights
			local PocketDress = require("../src/shared/PocketDress")
			PocketDress.looks(Config, l, "vault")
			local glass, solid = 0, 0
			for _, b in l.boxes do
				local bb = b :: any
				if b.kind == "prop" and b.color == "glass" and b.shape == "cylinder" then
					glass += if bb.mat == "Glass" and bb.alpha and bb.alpha >= 0.4 then 1 else 0
					solid += if b.ghost then 0 else 1
				end
			end
			check(glass >= #sl and solid == 0, glass .. " see-through pods, " .. solid .. " colliding")
			local ms = require("@lune/fs").readFile("src/server/Services/MissionService.luau")
			check(string.find(ms, "sleepers(m, l)", 1, true) ~= nil, "the pocket build hangs the sleepers")
		end
	)

	test("Act 3: gaps139 the summit is dressed, its fight floor and task spots kept clear", function()
		local l = PocketLayout.build(Config, 1, "core")
		check(#l.boxes >= 600, #l.boxes .. " boxes on the summit")
		local below, skyline = 0, 0
		for _, b in l.boxes do
			local x, z = b.cx - l.cx, b.cz - l.cz
			if b.kind == "building" and b.cy + b.sy / 2 < l.cy - 20 then
				below += 1
			elseif b.kind == "building" and math.abs(z) > 300 and b.cy + b.sy / 2 > l.cy + 10 then
				skyline += 1
			end
		end
		check(below >= 40 and skyline >= 12, below .. " towers below, " .. skyline .. " on the horizon")
		-- nothing solid on the fight's floor or a task's spot
		local bad = {}
		local spots = { { l.points.boss, 85 }, { l.points.lift, 8 }, { l.points.exit, 8 } }
		for _, key in { "conduits", "taps", "captives", "consoles" } do
			for _, q in l.lists[key] or {} do
				table.insert(spots, { q, 6 })
			end
		end
		for _, b in l.boxes do
			local solid = not b.ghost and b.tag ~= "decor" and b.kind ~= "glow" and b.kind ~= "plaza"
			if solid and b.cy - b.sy / 2 < l.cy + 6 then
				for _, sp in spots do
					local p, r = sp[1], sp[2]
					local hx, hz = b.sx / 2, b.sz / 2
					local dx = math.max(0, math.abs(p[1] - b.cx) - hx)
					local dz = math.max(0, math.abs(p[3] - b.cz) - hz)
					if math.sqrt(dx * dx + dz * dz) < r and not (b.kind == "building" and b.sy >= 30) then
						table.insert(bad, string.format("%s at %d,%d", b.kind, b.cx - l.cx, b.cz - l.cz))
					end
				end
			end
		end
		check(#bad == 0, table.concat(bad, "; "))
	end)
end
