-- Act 2 missions 3 to 6, "The Past" (missions lane, Everything Left 303 and 307, 2026-11-22): The Archive, The Old
-- Grounds, Confession and Stolen Light. Their boss-lite scripts through Shared.FakeBoss, their layouts' points,
-- June's comic pages and the hologram, choices 9 to 12 (reputation only) and the act2 ending. Run by
-- tests/run.luau (ONLY="Act 2" runs this file); the Missions walk plays them start to finish.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local FakeBoss = require("../src/shared/FakeBoss")
	local PocketLayout = require("../src/shared/PocketLayout")
	local StoryPlan = require("../src/shared/StoryPlan")
	local S = Config.Story

	test("Act 2 missions 3-6: the four missions, their order, levels and the act's end", function()
		local ids = { "TheArchive", "OldGrounds", "Confession", "StolenLight" }
		for i, id in ids do
			local m = S.missions[8 + i]
			check(m ~= nil and m.id == id and m.act == 2, id .. " is mission " .. (8 + i) .. " in Act 2")
			check(m.minLevel == 10 + i, id .. " opens at level " .. (10 + i))
			check(StoryPlan.actOf(Config, 8 + i) == 2, id .. " is in Act 2")
		end
		check(S.missions[12].finale and StoryPlan.ending(Config, 12) == "act2", "Stolen Light ends Act 2")
		local e = S.ending.act2
		check(
			e.nameless == true and e.enemy == "WANTED: LODESTAR",
			"the act2 card names Lodestar, not the hero"
		)
		check(#S.missions <= S.saveRoom.missions and #S.choices <= S.saveRoom.choices, "the save has room")
	end)

	test("Act 2 missions 3-6: choices 9 to 12 pay reputation only", function()
		for n = 9, 12 do
			local c = S.choices[n]
			check(
				c and c.act == 2 and c.mission == n and c.skillPoints == 0,
				"choice " .. n .. " is mission " .. n .. "'s"
			)
			for _, side in { "hero", "villain" } do
				check(#c[side] == 2, "choice " .. n .. " " .. side .. " has 2 options")
				for _, o in c[side] do
					check(o.rep ~= nil and o.gear == nil and o.unlock == nil, o.label .. ": reputation only")
				end
			end
		end
	end)

	test(
		"Act 2 missions 3-6: every scripted boss telegraphs, opens up and breaks phases (FakeBoss with a script)",
		function()
			local used = {}
			for n = 9, 12 do
				for _, side in { "hero", "villain" } do
					for _, st in S.missions[n][side] do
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
			-- Act 2's own scripts (Act 3's move-list scripts are act3_test's)
			for _, name in { "keeper", "drill", "riot" } do
				local K = S.bossScripts[name]
				check(used[name] == true, name .. " is used by a mission")
				for _, id in { K.ids.dash, K.ids.cyclone } do
					check(S.openWords[id] ~= nil, id .. " has its open word")
				end
				local st = FakeBoss.new(Config, 0, K)
				local seen = { warn = 0, strike = 0, opens = 0, breaks = 0, shapes = {} }
				local hp = 1
				local bx, bz = 0, 0
				for t = 0, 120, 0.1 do
					hp = math.max(0.05, 1 - t / 100)
					for _, ev in FakeBoss.step(Config, st, t, hp, bx, bz, 20, 5, 0.3) do
						if ev.kind == "break" then
							seen.breaks += 1
							check(not FakeBoss.open(st, t), name .. ": untouchable in a break")
						elseif ev.kind == "warn" then
							seen.warn += 1
							seen.shapes[ev.attack.shape] = true
							check(
								ev.attack.warn >= 0.8,
								name .. ": every move is readable (warn " .. ev.attack.warn .. ")"
							)
						elseif ev.kind == "strike" then
							seen.strike += 1
							local a = ev.attack
							if a.open and a.open > 0 then
								seen.opens += 1
							end
							if a.dash then
								local d = math.sqrt((a.dash[1] - bx) ^ 2 + (a.dash[2] - bz) ^ 2)
								check(
									d <= K.attacks.dash.length + 0.01,
									name .. ": the lane ends near the hero, no teleport"
								)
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
					name .. " uses all three moves"
				)
			end
			-- the drill keeps its robot in place: its lane is a quake
			local a = FakeBoss.attack(Config, 1, 1, 0, 0, 30, 0, 0, S.bossScripts.drill)
			check(a.dash == nil and a.open and a.open > 0, "the drill's quake keeps it put, fist stuck")
			-- the prologue's Skylance reads its own table as before
			local b = FakeBoss.attack(Config, 1, 1, 0, 0, 30, 0, 0)
			check(b.id == "LanceDash" and b.dash ~= nil, "Skylance's dash is unchanged")
		end
	)

	test("Act 2 missions 3-6: the layouts have every point and list the steps use", function()
		for n = 9, 12 do
			local m = S.missions[n]
			local l = PocketLayout.build(Config, 1, m.layout)
			for _, side in { "hero", "villain" } do
				local steps = table.clone(m[side])
				for _, st in (m.branches and m.branches[side]) or {} do
					table.insert(steps, st) -- one step per option
				end
				for _, st in steps do
					for _, key in { st.at, st.to, st.focus, st.lodestar, st.holo } do
						check(l.points[key] ~= nil, m.id .. " " .. side .. ": point " .. key)
					end
					if st.list then
						check(#(l.lists[st.list] or {}) >= (st.points or 1), m.id .. ": list " .. st.list)
					end
					if st.kind == "chase" then
						check(#(l.lists.path or {}) >= 3, m.id .. ": a chase path")
					end
					if st.kind == "boss" then
						check(l.points.boss ~= nil, m.id .. ": the boss point")
					end
				end
			end
		end
		check(Config.MapSites.on.memorial and Config.MapSites.sites.memorial, "Confession plays on the map")
	end)

	test("Act 2 missions 3-6: June's pages, the hologram and Lodestar's Act 3 setup", function()
		local pages = Config.Cinema.comic.pages
		local comics, holo = {}, false
		for n = 9, 12 do
			for _, side in { "hero", "villain" } do
				for _, st in S.missions[n][side] do
					if st.comic then
						comics[st.comic] = true
						check(pages[st.comic] ~= nil, st.comic .. " is a comic page")
					end
					holo = holo or st.holo ~= nil
				end
			end
		end
		check(
			comics.juneOne and comics.juneTwo and comics.stolenLight,
			"June's two pages and the cliffhanger play"
		)
		check(#pages.juneOne.panels + #pages.juneTwo.panels == 6, "the lore's six flashback pages")
		local quotes = {
			"Star says I'm the strongest he's ever trained!",
			"an accident in the field",
			"No more Sparks. No more accidents.",
		}
		local all = ""
		for _, p in pages.juneTwo.panels do
			all ..= p.caption .. " "
		end
		for _, q in quotes do
			check(string.find(all, q, 1, true) ~= nil, "the doc's words: " .. q)
		end
		check(holo, "the Old Grounds' hologram replay plays")
		check(
			S.guides.speakers.june ~= nil and Config.NpcLooks.cast.june ~= nil,
			"June speaks with her own card"
		)
		local setup = false
		for _, st in S.missions[11].hero do
			for _, l in st.lines or {} do
				if l.who == "lodestar" and string.find(l.hero or l.text or "", "Spark", 1, true) then
					setup = true
				end
			end
		end
		check(setup, "Confession sets up Lodestar's sacrifice (Act 3 plays it)")
	end)
end
