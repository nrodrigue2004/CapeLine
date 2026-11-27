-- Lane B's polish pass (2026-11-23, nate: "it just lacks so much polish"): plain-data walk-throughs of Lane B's
-- places. Hangouts: from where you arrive, a hero can walk to the door, the host, the jukebox and every terminal
-- (a 0.5 stud grid flood fill at standing height round the furniture, props and walls). ONLY="Polish B" runs these.

local SKIP = {
	floor = true,
	ceiling = true,
	tile = true,
	rug = true,
	sign = true,
	lamp = true,
	screen = true,
	screenGlow = true,
	jukeboxGlow = true,
	menu = true,
	logo = true,
	plaque = true,
	frame = true,
	door = true,
}

return function(ctx: { [string]: any })
	local test, check, Config = ctx.test, ctx.check, ctx.Config
	test(
		"Polish B: every hangout's door, host, jukebox and terminals are a walk from where you arrive",
		function()
			local HL = require("../src/shared/HangoutLayout")
			for _, id in Config.Hangouts.order do
				local r = HL.room(Config, id)
				local floor = r.cy
				local solid = {}
				local minx, maxx, minz, maxz = math.huge, -math.huge, math.huge, -math.huge
				for _, b in r.boxes do
					if b.kind == "floor" then
						minx, maxx = b.cx - b.sx / 2, b.cx + b.sx / 2
						minz, maxz = b.cz - b.sz / 2, b.cz + b.sz / 2
					end
					if not SKIP[b.kind] and b.cy - b.sy / 2 < floor + 5 and b.cy + b.sy / 2 > floor + 0.8 then
						table.insert(solid, b)
					end
				end
				for _, p in r.props do
					table.insert(solid, { cx = p.x, cz = p.z, sx = 2, sz = 2 })
				end
				local R = 1.2 -- half a hero's width
				local function free(x: number, z: number): boolean
					if x < minx + R or x > maxx - R or z < minz + R or z > maxz - R then
						return false
					end
					for _, b in solid do
						if math.abs(x - b.cx) < b.sx / 2 + R and math.abs(z - b.cz) < b.sz / 2 + R then
							return false
						end
					end
					return true
				end
				local sx, sz = r.spots.entry[1], r.spots.entry[3]
				check(free(sx, sz), id .. ": you arrive on open floor")
				local seen = { [0] = true }
				local q = { { 0, 0 } }
				local h = 1
				while h <= #q do
					local c = q[h]
					h += 1
					for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local i, j = c[1] + d[1], c[2] + d[2]
						local k = i * 10000 + j
						if not seen[k] and free(sx + i * 0.5, sz + j * 0.5) then
							seen[k] = true
							table.insert(q, { i, j })
						end
					end
				end
				check(#q > 1000, id .. " has room to walk (" .. #q .. " cells)")
				for name, sp in r.spots do
					local best = math.huge
					for _, c in q do
						best = math.min(
							best,
							math.sqrt((sx + c[1] * 0.5 - sp[1]) ^ 2 + (sz + c[2] * 0.5 - sp[3]) ^ 2)
						)
					end
					check(best <= 3, string.format("%s: the %s is a walk away (%.1f)", id, name, best))
				end
			end
		end
	)
	test(
		"Polish B: the creator speaks each device's own controls, and catalog hair shows its picture",
		function()
			local fs = require("@lune/fs")
			local cs = fs.readFile("src/client/Ui/CreatorScreen.luau")
			check(string.find(cs, "Z X C V: skills", 1, true) == nil, "no keyboard keys told to a phone")
			check(string.find(cs, 'dev == "touch"', 1, true) ~= nil, "touch gets its buttons")
			check(
				string.find(cs, 'PadScheme.glyph(Config, "ButtonR2"', 1, true) ~= nil,
				"a pad gets its own button names"
			)
			check(Config.Ui.catalogThumbs ~= nil, "catalog hair tiles show the catalog's picture")
			-- HOW TO PLAY on a phone: the move, fight and block pages read the screen's buttons, never keys
			for _, page in Config.Ui.help do
				for n, line in page.lines do
					local keyish = string.find(line, "^%u: ")
						or string.find(line, "Z X C V", 1, true)
						or string.find(line, "Left Shift", 1, true)
						or string.find(line, "Hold Q", 1, true)
						or string.find(line, "Space:", 1, true)
						or string.find(line, "Gamepad:", 1, true)
						or string.find(line, "Middle mouse", 1, true)
						or string.find(line, "press Y", 1, true)
						or string.find(line, "1 holds", 1, true)
					if keyish then
						check(
							page.touch ~= nil and page.touch[n] ~= nil,
							page.title .. " line " .. n .. " has a phone line"
						)
					end
				end
			end
			check(
				string.find(fs.readFile("src/client/Ui/HelpHud.luau"), "page.touch[n]", 1, true) ~= nil,
				"HelpHud reads them"
			)
			check(
				string.find(fs.readFile("src/client/Controllers/HallClient.luau"), "tap its button", 1, true)
					~= nil,
				"the Hall says tap"
			)
		end
	)
	test("Polish B: walkers and runners move on motion-captured gait cycles", function()
		local NpcAnim = require("../src/shared/NpcAnim")
		local Gait = require("../src/shared/NpcGait")
		for _, name in { "mocapWalk", "mocapJog", "mocapRun" } do
			local c = Gait[name]
			check(c ~= nil and c.loop == true and c.dur > 0.4 and c.dur < 1.6, name .. " is one looped cycle")
			local n = 0
			for joint, keys in c.joints do
				n += 1
				local a, b = keys[1], keys[#keys]
				check(
					a[2] == b[2] and a[3] == b[3] and a[4] == b[4],
					name .. " " .. joint .. " loops without a jump"
				)
			end
			check(n >= 15, name .. " moves the whole body (" .. n .. " joints)")
			check(NpcAnim.CLIPS[name] ~= nil, name .. " is an NpcAnim clip")
			for _, keys in c.joints do
				check(keys[1][6] == 1, name .. ": dense keys play linear (no stop at every key)")
				break
			end
		end
		local w = NpcAnim.gaitRate(4)
		local r = NpcAnim.gaitRate(24)
		check(w == "mocapWalk" and r == "mocapRun", "a stroll walks, a sprint runs")
		local _, slow = NpcAnim.gaitRate(4)
		local _, fast = NpcAnim.gaitRate(14)
		check(fast > slow, "faster bodies step faster")
		-- the knees only ever bend backward
		for _, name in { "mocapWalk", "mocapRun" } do
			for _, k in Gait[name].joints.LeftKnee do
				check(k[2] <= 1, name .. ": the knee bends the right way")
			end
		end
		local fs = require("@lune/fs")
		local cr = fs.readFile("src/client/Controllers/CitizenRenderer.luau")
		check(string.find(cr, "NpcAnim.gaitRate(body.speed)", 1, true) ~= nil, "citizens walk and run on it")
	end)
	test("Polish B: the captured gestures play linear between their dense keys (no 10 Hz stutter)", function()
		local Mocap = require("../src/shared/NpcMocap")
		for name, c in Mocap do
			for joint, keys in c.joints do
				for _, k in keys do
					if k[6] ~= 1 then
						check(false, name .. " " .. joint .. " has an eased key")
						break
					end
				end
			end
		end
		check(true, "every captured key is linear")
	end)
	test("Polish B: a pack card names its count and a few pieces, not the whole list (phones)", function()
		local fs = require("@lune/fs")
		local src = fs.readFile("src/client/Ui/ShopHud.luau")
		check(string.find(src, '"%d PIECES: %s"', 1, true) ~= nil, "the count leads")
		check(
			string.find(src, "if Kit.compact() then 3 else 6", 1, true) ~= nil,
			"3 names on a phone, 6 elsewhere"
		)
	end)
	test(
		"Polish B: the radar's clock, boss and boost lines stop short of the HUD boxes beside them",
		function()
			local fs = require("@lune/fs")
			local src = fs.readFile("src/client/Ui/Radar.luau")
			check(
				string.find(src, "for _, b in { hb.status, hb.wallet, hb.buffs, hb.tracker } do", 1, true)
					~= nil,
				"capped"
			)
			local TouchLayout = require("../src/shared/TouchLayout")
			local hb = TouchLayout.hud(Config, 667, 375, {})
			local t, wl = hb.radarText, hb.wallet
			local y = t.y + t.h -- the boss line
			local w = t.w + 40
			if wl.x > t.x and y < wl.y + wl.h and y + t.h > wl.y then
				w = math.min(w, wl.x - t.x - 4)
			end
			check(t.x + w <= wl.x, "on a phone BOSS FIGHT! ends before CREDITS starts")
		end
	)
	test("Polish B: each mentor's quest line has its own part names (EL 330)", function()
		local M = Config.Mentors
		for _, m in M.list do
			check(
				type(m.parts) == "table" and #m.parts == #M.quest,
				m.name .. " names all " .. #M.quest .. " parts"
			)
			for _, n in m.parts or {} do
				check(not string.find(n, "^Part %d"), m.name .. ": " .. n .. " is a real name")
			end
		end
	end)
	test("Polish B: the task force panel between legs says what the next leg asks first", function()
		for _, t in Config.TaskForce.list do
			for i, leg in t.legs do
				local first = leg.steps and leg.steps[1]
				check(
					first ~= nil and type(first.text) == "string" and #first.text > 0,
					t.id .. " leg " .. i .. " has a first step line"
				)
			end
		end
		local fs = require("@lune/fs")
		check(
			string.find(fs.readFile("src/client/Ui/TaskForceHud.luau"), '"UP NEXT: "', 1, true) ~= nil,
			"the panel shows it"
		)
	end)
	test("Polish B: a jump of several levels names every skipped unlock", function()
		local Progress = require("../src/shared/Progress")
		local all = {}
		for L = 2, 8 do
			local u = Progress.unlockAt(Config, L)
			if u then
				table.insert(all, u)
			end
		end
		check(#all >= 2, "levels 2 to 8 open at least two things")
		local joined = Progress.unlocksBetween(Config, 1, 8) or ""
		for _, u in all do
			check(string.find(joined, u, 1, true) ~= nil, "the level 8 banner names " .. u)
		end
		check(
			Progress.unlocksBetween(Config, 7, 8) == Progress.unlockAt(Config, 8),
			"one level: just its own"
		)
		local short = Progress.unlocksBetween(Config, 1, 30, 2) or ""
		check(string.find(short, "more", 1, true) ~= nil, "a long jump names two, then +N more: " .. short)
		local fs = require("@lune/fs")
		check(
			string.find(
				fs.readFile("src/server/Services/EconomyService.luau"),
				"from = level - gained",
				1,
				true
			) ~= nil,
			"the server says where the jump began"
		)
		local t = fs.readFile("src/client/Ui/Toasts.luau")
		local _, n = string.gsub(t, "Progress.unlocksBetween", "")
		check(n >= 2, "the banner and the badge both list the jump")
	end)
	test("Polish B: the Ceremony crowd cheers on a seamless captured loop", function()
		local NpcAnim = require("../src/shared/NpcAnim")
		local Mocap = require("../src/shared/NpcMocap")
		local names = {}
		for _, row in NpcAnim.crowd.cheer do
			names[row[1]] = true
		end
		for _, name in { "mocapCrowdHappy", "mocapCrowdHappy2" } do
			local c = Mocap[name]
			check(names[name] == true and c ~= nil and c.loop == true, name .. " is a looping crowd cheer")
			local worst = 0
			for _, keys in c.joints do
				local a, b = keys[1], keys[#keys]
				worst = math.max(worst, math.abs(a[2] - b[2]), math.abs(a[3] - b[3]), math.abs(a[4] - b[4]))
			end
			check(worst < 12, name .. " loops without a jump (" .. math.floor(worst) .. " degrees)")
			local pose = NpcAnim.sample(name, 1.3, {})
			check(pose.RightShoulder ~= nil, name .. " samples")
		end
	end)
	test("Polish B: the waits and idles fold arms and look round on captured motion", function()
		local NpcAnim = require("../src/shared/NpcAnim")
		local Mocap = require("../src/shared/NpcMocap")
		local wait = Mocap[NpcAnim.crowd.waiting]
		check(
			NpcAnim.crowd.waiting == "mocapWaitFold" and wait ~= nil and wait.loop == true,
			"the stage waits on a captured loop"
		)
		for _, keys in wait.joints do
			local a, b = keys[1], keys[#keys]
			check(a[2] == b[2] and a[3] == b[3] and a[4] == b[4], "the fold loops with no jump")
		end
		for _, kind in { "giver", "helper", "citizen" } do
			local has = {}
			for _, row in NpcAnim.PEOPLE[kind].idle do
				has[row[1]] = true
				check(NpcAnim.CLIPS[row[1]] ~= nil, kind .. " idle " .. row[1] .. " is a clip")
			end
			check(
				has.mocapLookAround and has.mocapArmsFold,
				kind .. " idles with the captured fold and look round"
			)
		end
		local function inIdle(kind, name)
			for _, row in NpcAnim.PEOPLE[kind].idle do
				if row[1] == name then
					return true
				end
			end
			return false
		end
		check(inIdle("citizen", "mocapPhone"), "citizens take a captured phone call")
		check(
			inIdle("helper", "mocapPoint") and inIdle("citizen", "mocapPoint"),
			"helpers and citizens point on capture"
		)
		for _, name in { "mocapArmsFold", "mocapLookAround", "mocapPhone", "mocapPoint" } do
			local c = Mocap[name]
			for j, keys in c.joints do
				local a, b = keys[1], keys[#keys]
				check(
					math.abs(a[2]) + math.abs(a[3]) + math.abs(a[4]) < 0.5,
					name .. " " .. j .. " starts at rest"
				)
				check(
					math.abs(b[2]) + math.abs(b[3]) + math.abs(b[4]) < 0.5,
					name .. " " .. j .. " ends at rest"
				)
			end
		end
	end)
	test("Polish B: citizens flinch on captured fear", function()
		local Mocap = require("../src/shared/NpcMocap")
		local c = Mocap.mocapScared
		check(c ~= nil and c.loop == true, "the scared capture loops")
		for _, keys in c.joints do
			local a, b = keys[1], keys[#keys]
			check(a[2] == b[2] and a[3] == b[3] and a[4] == b[4], "the flinch loops with no jump")
		end
		local fs = require("@lune/fs")
		local cr = fs.readFile("src/client/Controllers/CitizenRenderer.luau")
		check(string.find(cr, 'NpcAnim.sample("mocapScared"', 1, true) ~= nil, "the flinch plays it")
	end)
	test("Polish B: the mission's new leader is told", function()
		local fs = require("@lune/fs")
		local t = fs.readFile("src/client/Ui/Toasts.luau")
		check(string.find(t, 'id == "missionLead"', 1, true) ~= nil, "a missionLead toast")
		check(string.find(t, "YOU LEAD THE MISSION NOW", 1, true) ~= nil, "the new leader's line")
		check(string.find(t, "LEADS THE MISSION NOW", 1, true) ~= nil, "the others' line")
	end)
	test("Polish B: a better drop and a stash swap say so (polish pass 7 ask)", function()
		local fs = require("@lune/fs")
		local t = fs.readFile("src/client/Ui/Toasts.luau")
		check(string.find(t, 'if data.better then "BETTER!  "', 1, true) ~= nil, "BETTER on a better drop")
		check(
			string.find(t, 'data.kind == "replaced"', 1, true) ~= nil,
			"a replaced drop says the stash swap"
		)
	end)
	test("Polish B: every side quest site resolves to a place and a door on several seeds", function()
		-- (2026-11-23) the Docks have six warehouses about 115 studs apart and the Foundry's door by two: three
		-- Docks sites at 200 apart resolved to nothing (Two-Tone Motors and the Pier Nine co-op never stood)
		local WorldMap = require("../src/shared/WorldMap")
		local SideQuestSites = require("../src/shared/SideQuestSites")
		for _, seed in { 202647, 12345 } do
			local world = WorldMap.build(Config, seed)
			for id in Config.SideQuests.sites do
				local b, d = SideQuestSites.place(Config, world, id)
				check(b ~= nil and d ~= nil, id .. " resolves on seed " .. seed)
			end
		end
	end)
	test("Polish B: Off the Air's station stands on Radio Hill's far side (EL 54)", function()
		-- (2026-11-23) a second Radio Hill site: the first terrace like the Radio Mast's, on the other face
		local WorldMap = require("../src/shared/WorldMap")
		local SideQuestSites = require("../src/shared/SideQuestSites")
		local world = WorldMap.build(Config, 202647)
		local front = SideQuestSites.hill(Config, world, "RadioMast") :: any
		local back = SideQuestSites.hill(Config, world, "ZoneHillHut") :: any
		local steps, mid = SideQuestSites.hillSteps(Config)
		check(front ~= nil and back ~= nil and steps ~= nil and mid ~= nil, "both hill sites stand")
		if front and back and steps and mid then
			local s1, s2 = steps[1], steps[2]
			check(
				math.abs(back.x - s1.cx) < s1.sx / 2 and math.abs(back.z - s1.cz) < s1.sz / 2,
				"on the hill"
			)
			check(math.abs(back.x - s2.cx) > s2.sx / 2, "on the first terrace, off the second step")
			check(back.door.fx == -front.door.fx and back.door.fz == -front.door.fz, "facing away from town")
			check(math.abs(back.x - front.x) > s2.sx, "the far side, nowhere near the Radio Mast's spot")
			check(back.kind == "back" and front.kind == "terrace", "each keeps its kind")
			local again = SideQuestSites.place(Config, WorldMap.build(Config, 12345), "ZoneHillHut") :: any
			check(again ~= nil and again.x == back.x and again.z == back.z, "the same every week")
		end
		local chain
		for _, c in Config.SideQuests.chains do
			if c.id == "OffAir" then
				chain = c
			end
		end
		check(
			chain ~= nil and chain.district == "RadioHill" and chain.layer == "district",
			"Radio Hill's own chain"
		)
	end)
	test(
		"Polish B: the Kite Festival's field stands on Radio Hill's side, between the other two (EL 54)",
		function()
			-- (2026-11-24) a third Radio Hill site: the first terrace a quarter turn round from the town side
			local WorldMap = require("../src/shared/WorldMap")
			local SideQuestSites = require("../src/shared/SideQuestSites")
			local world = WorldMap.build(Config, 202647)
			local front = SideQuestSites.hill(Config, world, "RadioMast") :: any
			local back = SideQuestSites.hill(Config, world, "ZoneHillHut") :: any
			local side = SideQuestSites.hill(Config, world, "ZoneKiteField") :: any
			local steps = SideQuestSites.hillSteps(Config)
			check(front ~= nil and back ~= nil and side ~= nil and steps ~= nil, "all three hill sites stand")
			if front and back and side and steps then
				local s1, s2 = steps[1], steps[2]
				check(
					math.abs(side.x - s1.cx) < s1.sx / 2 and math.abs(side.z - s1.cz) < s1.sz / 2,
					"on the hill"
				)
				check(
					math.abs(side.x - s2.cx) > s2.sx / 2 or math.abs(side.z - s2.cz) > s2.sz / 2,
					"on the first terrace, off the second step"
				)
				check(
					side.door.fx * front.door.fx + side.door.fz * front.door.fz == 0,
					"a quarter turn from the town side"
				)
				for _, o in { front, back } do
					check(
						math.sqrt((side.x - o.x) ^ 2 + (side.z - o.z) ^ 2) > s2.sx / 2,
						"clear of the other hill sites"
					)
				end
				check(side.kind == "side", "keeps its kind")
			end
		end
	)
	test("Polish B: the city remembers your picks: citizens' lines for every choice (2026-11-24)", function()
		local PickVoices = require("../src/shared/PickVoices")
		local fs = require("@lune/fs")
		local P = Config.Remembers.picks
		check(P ~= nil and P.every > 0 and P.range > P.near and P.show > 0, "the timing reads")
		for _, c in Config.Story.choices do
			local row = P.lines[c.num]
			check(row ~= nil, "choice " .. c.num .. " has lines")
			if row then
				for _, side in { "hero", "villain" } do
					check(
						#row[side] == #c[side],
						"choice " .. c.num .. " " .. side .. ": one line per option"
					)
					for _, t in row[side] do
						check(#t <= P.maxChars, "a bubble line fits: " .. t)
					end
				end
			end
		end
		local n = #Config.Story.choices
		local none = table.create(n, 0)
		check(PickVoices.pick(Config, "hero", none, {}, 0) == nil, "no picks yet, nothing to say")
		check(PickVoices.pick(Config, "hero", nil, {}, 0) == nil, "no journal yet, nothing to say")
		local two = table.create(n, 0)
		two[1], two[4] = 1, 2
		local said = {}
		local a = PickVoices.pick(Config, "hero", two, said, 0) :: any
		check(a ~= nil and a.text == P.lines[Config.Story.choices[4].num].hero[2], "the newest pick first")
		local b = PickVoices.pick(Config, "hero", two, said, 0) :: any
		check(b ~= nil and b.text == P.lines[Config.Story.choices[1].num].hero[1], "then the next unsaid one")
		local c = PickVoices.pick(Config, "hero", two, said, 0) :: any
		check(c ~= nil and c.num == a.num, "once all are said, it starts over")
		local v = PickVoices.pick(Config, "villain", two, {}, 0) :: any
		check(
			v ~= nil and v.text == P.lines[Config.Story.choices[4].num].villain[2],
			"a villain hears their side's line"
		)
		check(not PickVoices.due(Config, P.first - 1, math.huge), "not in the first seconds of a session")
		check(
			PickVoices.due(Config, P.first, P.every) and not PickVoices.due(Config, P.first, P.every - 1),
			"then every so often"
		)
		local src = fs.readFile("src/client/Fx/PickVoices.luau")
		check(
			src:find("inMission", 1, true) ~= nil and src:find("inOpening", 1, true) ~= nil,
			"never in the prologue or a mission"
		)
	end)
	test("Polish B: every voice pack line has a clip in the Voice atlas (EL 106, 374)", function()
		local Clips = require("../src/config/AudioClips")
		check((Clips.atlases.Voice or 0) > 0, "the Voice atlas is uploaded")
		for pack in Config.Shop.voiceSounds do
			for _, line in Config.Audio.voice.lines do
				local c = Clips.clips["voice_" .. pack .. "_" .. line]
				check(
					c ~= nil and c[1] == "Voice" and c[3] > 0.3 and c[3] < 2.5,
					pack .. " " .. line .. " has a clip"
				)
			end
		end
		local fs = require("@lune/fs")
		local ac = fs.readFile("src/client/Controllers/AudioController.luau")
		check(
			string.find(ac, '"voice_" .. pack .. "_" .. line', 1, true) ~= nil,
			"the voice line plays its clip"
		)
	end)
	test("Polish B: names stay out of Roblox's automatic translation (EL 369)", function()
		local fs = require("@lune/fs")
		local plates = fs.readFile("src/client/Ui/Plates.luau")
		local _, n = string.gsub(plates, "AutoLocalize = false", "")
		check(n >= 3, "name plates and the player menu keep names as written")
		check(
			string.find(fs.readFile("src/client/Ui/PhotoMode.luau"), "AutoLocalize = false", 1, true) ~= nil,
			"photo caption"
		)
		check(
			string.find(fs.readFile("src/client/Ui/StoryHud.luau"), "Name.AutoLocalize = false", 1, true)
				~= nil,
			"news name"
		)
		check(
			string.find(fs.readFile("notes/Launch Checklist.md"), "Automatic Translation", 1, true) ~= nil,
			"nate's steps"
		)
	end)
	test("Polish B: Power Up and Comic Pose play the superhero capture", function()
		local EmotePoses = require("../src/shared/EmotePoses")
		local Mocap = require("../src/shared/NpcMocap")
		for id, name in { [8] = "mocapPowerUp", [18] = "mocapComicPose" } do
			check(EmotePoses.MOTION[id] == name and Mocap[name] ~= nil, "emote " .. id .. " plays " .. name)
			local top = 0
			for _, k in Mocap[name].joints.RightShoulder do
				top = math.max(top, math.abs(k[2]), math.abs(k[4]))
			end
			check(top > 45, name .. " moves the arm (peak " .. math.floor(top) .. ")")
		end
	end)
	test(
		"Polish B: a side switch drops the other side's incidents; Photo Mode's drag ends on close",
		function()
			local fs = require("@lune/fs")
			local IncidentPlan = require("../src/shared/IncidentPlan")
			check(
				not IncidentPlan.sees("villain", "hero") and IncidentPlan.sees("hero", "hero"),
				"sides see their own"
			)
			local inc = fs.readFile("src/server/Services/IncidentService.luau")
			check(
				string.find(inc, "wrongSide or", 1, true) ~= nil,
				"a known incident on the wrong side is sent gone"
			)
			local pm = fs.readFile("src/client/Ui/PhotoMode.luau")
			check(string.find(pm, "WindowFocusReleased", 1, true) ~= nil, "a lost window focus ends the drag")
			local close = string.match(pm, "local function close%(%)(.-)\nend")
			check(
				close ~= nil and string.find(close, "dragging, lastPinch = nil, nil", 1, true) ~= nil,
				"close ends the drag"
			)
		end
	)
	test("Polish B: every title is written once in Story's title bits", function()
		-- (the missions lane caught "Showstopper" twice, 2026-11-26: a second key silently replaces the first;
		-- then "Headliner", an older non-chain title, so every key of the titles table is read, not only chains)
		local fs = require("@lune/fs")
		local src = fs.readFile("src/config/Story.luau")
		local block = string.match(src, "\n\t\ttitles = {\n(.-)\n\t\t},")
		check(block ~= nil, "the title bits table is found")
		local names, bits, count = {}, {}, 0
		for line in string.gmatch(block or "", "[^\n]+") do
			local key, bit = string.match(line, '^%s*%[?"?([^"%]=]-)"?%]? = (%d+),')
			if key then
				count += 1
				check(not names[key], "title " .. key .. " written once")
				check(not bits[bit], "bit " .. bit .. " used once (" .. key .. ")")
				names[key], bits[bit] = true, true
			end
		end
		check(count == 0 or count >= 60, count .. " title keys read")
		local n = 0
		for _ in Config.Story.unlocks.titles do
			n += 1
		end
		check(n == count, "every key written is a key loaded (" .. n .. " loaded, " .. count .. " written)")
		check(names["Reel Hero"] and names.Showstopper, "The Lost Reel and Showstopper keep their own titles")
		check(
			names.Headliner and names["Show Saver"],
			"the Rock Concert's Show Saver and the old Headliner both stand"
		)
	end)
	test(
		"Polish B: the Stargazers' lookout stands on Radio Hill's flank, across from the kite field (EL 54)",
		function()
			local WorldMap = require("../src/shared/WorldMap")
			local SideQuestSites = require("../src/shared/SideQuestSites")
			local world = WorldMap.build(Config, 202647)
			local side = SideQuestSites.hill(Config, world, "ZoneKiteField") :: any
			local flank = SideQuestSites.hill(Config, world, "ZoneStarLookout") :: any
			local steps = SideQuestSites.hillSteps(Config)
			check(side ~= nil and flank ~= nil and steps ~= nil, "both hill sites stand")
			if side and flank and steps then
				local s1, s2 = steps[1], steps[2]
				check(
					math.abs(flank.x - s1.cx) < s1.sx / 2 and math.abs(flank.z - s1.cz) < s1.sz / 2,
					"on the hill"
				)
				check(
					math.abs(flank.x - s2.cx) > s2.sx / 2 or math.abs(flank.z - s2.cz) > s2.sz / 2,
					"on the first terrace, off the second step"
				)
				check(
					flank.door.fx == -side.door.fx and flank.door.fz == -side.door.fz,
					"facing away from the kite field"
				)
				check(math.abs(flank.top - side.top) < 0.01, "the same terrace height")
			end
		end
	)
	test(
		"Polish B: other heroes' flight trails draw only near the camera, no motes on the low preset",
		function()
			local fs = require("@lune/fs")
			local TS = Config.TravelStyles
			for _, preset in { "low", "medium", "high" } do
				check(
					type(TS.othersRange[preset]) == "number" and TS.othersRange[preset] >= 100,
					preset .. ": a range"
				)
			end
			check(
				TS.othersRange.low < TS.othersRange.medium and TS.othersRange.medium < TS.othersRange.high,
				"low < high"
			)
			check(TS.motes.low == false and TS.motes.high == true, "motes off on low only")
			local fx = fs.readFile("src/client/Fx/TravelStyleFx.luau")
			check(string.find(fx, "TS.othersRange[preset]", 1, true) ~= nil, "TravelStyleFx reads the range")
			check(string.find(fx, "TS.motes[preset]", 1, true) ~= nil, "and the motes switch")
		end
	)
	test("Polish B: the level-up toast, its badge and NEXT LV pass the Journal (pass 25 #1)", function()
		local fs = require("@lune/fs")
		local toasts = fs.readFile("src/client/Ui/Toasts.luau")
		local _, n = string.gsub(toasts, "data.level, %d, StoryClient.journal%)", "")
		check(n == 2, "both level-up lines in Toasts (" .. n .. ")")
		check(
			string.find(toasts, "story = StoryClient.journal", 1, true) ~= nil,
			"the badge gets the Journal"
		)
		local hud = fs.readFile("src/client/Ui/Hud.luau")
		check(string.find(hud, "nextUnlock(Config, h.level, StoryClient.journal)", 1, true) ~= nil, "NEXT LV")
		local fx = fs.readFile("src/client/Fx/JuiceFx.luau")
		check(
			string.find(fx, "unlockAt(Config, L, data and data.story)", 1, true) ~= nil,
			"the badge's next unlock"
		)
	end)
	test(
		"Polish B: a locked weapon key shows Mastery progress and a queued swap pulses the swap button",
		function()
			local fs = require("@lune/fs")
			local AR = require("../src/shared/AbilityRules")
			-- progress is the shared rule's level (polish pass 28's tail), never worked out from points in the UI
			check(AR.masteryLevel(Config, 0) == 0, "no points, level 0")
			check(AR.masteryLevel(Config, AR.masteryPoints(Config, 25)) == 25, "X's points read 25")
			local cc = fs.readFile("src/client/Controllers/CombatClient.luau")
			check(string.find(cc, '"Mastery %d/%d opens %s"', 1, true) ~= nil, "the locked key's note")
			check(
				string.find(cc, "WeaponRules.masteryLevel(Config, State.hero.weaponMastery)", 1, true) ~= nil,
				"its level"
			)
			check(string.find(cc, "function CombatClient.swapQueued", 1, true) ~= nil, "the queued swap")
			local ls = fs.readFile("src/client/Ui/LoadoutScreen.luau")
			check(string.find(ls, '"MASTERY %d/%d OPENS IT"', 1, true) ~= nil, "the loadout card")
			local hud = fs.readFile("src/client/Ui/Hud.luau")
			check(string.find(hud, "CombatClient.swapQueued()", 1, true) ~= nil, "the swap button pulses")
		end
	)
	test(
		"Polish B: passes 29-31 follow-ups (act mission numbers, the wait line, trackers, radio, Legacy, pass, late looks)",
		function()
			local fs = require("@lune/fs")
			local sh = fs.readFile("src/client/Ui/StoryHud.luau")
			local _, n = string.gsub(sh, "StoryPlan%.missionIndex%(Config, m?%.?num%)", "")
			check(n >= 3, "the pill, the next card and the tracker count the act's missions (" .. n .. ")")
			check(
				string.find(Config.Ui.nextMission.level, "side quest", 1, true) ~= nil,
				"the wait line names side quests"
			)
			local wh = fs.readFile("src/client/Ui/WorldHud.luau")
			check(
				string.find(wh, 'shownKeys["i" .. tostring(inc.id)]', 1, true) ~= nil,
				"a hidden incident row stays hidden"
			)
			local gc = fs.readFile("src/client/Controllers/GuideClient.luau")
			check(
				string.find(gc, 'if not SettingsClient.on("guideRadio") then', 1, true) ~= nil,
				"radio off drops the rank line"
			)
			local hq = fs.readFile("src/client/Ui/HqHud.luau")
			check(
				string.find(hq, "move training, your job", 1, true) ~= nil,
				"the Legacy confirm names what is kept"
			)
			check(
				string.find(fs.readFile("src/server/Services/PassService.luau"), '"passSettled"', 1, true)
					~= nil,
				"toast"
			)
			check(
				string.find(fs.readFile("src/client/Ui/Toasts.luau"), '"passSettled"', 1, true) ~= nil,
				"shown"
			)
			-- every late level but move training 5's (45) opens a look
			local CreatorRules = require("../src/shared/CreatorRules")
			local at = {}
			for _, list in CreatorRules.index(Config).byTab do
				for _, p in list do
					if p.source.kind == "lvl" then
						at[tonumber(p.source.n) or 0] = true
					end
				end
			end
			for L = 41, 49 do
				if L ~= 45 then
					check(at[L] == true, "a look opens at level " .. L)
				end
			end
		end
	)
end
