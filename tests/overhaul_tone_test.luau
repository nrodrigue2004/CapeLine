-- The overhaul's tone pass (nate 2026-12-24: the game "feels kiddish ... the cutscenes, the sound effects, the visual
-- effects, the NPCs, maybe the city look"; the approved tone: "a serious superhero movie that still has some fun in
-- it", blood-free). These tests keep the party out for good. ONLY="Tone" runs just these.
return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local FxTone = require("../src/shared/FxTone")
	local FxPlan = require("../src/shared/FxPlan")
	local PeopleLooks = require("../src/shared/PeopleLooks")
	local StoryPlan = require("../src/shared/StoryPlan")
	local SQ = Config.SideQuests

	local function read(p: string): string
		return fs.readFile(p)
	end

	test("Tone: the effects grade takes the candy out and leaves every hue, white and grey alone", function()
		local G = Config.Fx.tone
		local r, g, b = FxTone.grade(G, 1, 0.3, 0.75) -- hot pink
		check(r > b and b > g, "still a pink")
		check(math.max(r, g, b) - math.min(r, g, b) < 0.55, "but a dusty one")
		check(FxTone.grade(G, 1, 1, 1) == 1, "white stays white")
		local w, x, y = FxTone.grade(G, 0.5, 0.52, 0.5)
		check(w == 0.5 and x == 0.52 and y == 0.5, "a grey stays")
		for _, kind in { "smoke", "dust", "chip", "rock" } do
			local a, c, d = FxTone.soot(G, kind, 0, 1, 1)
			check(a ~= nil and math.max(a, c :: any, d :: any) < 0.75, kind .. " is the colour of the street")
		end
		check(
			FxTone.embers(G, 100, "low", false) <= FxTone.embers(G, 100, "high", false),
			"phones throw fewer"
		)
		check(FxTone.embers(G, 1000, "high", false) <= G.embers.max, "a cap")
		check(FxTone.embers(G, 40, "high", true) == 0, "none with reduced flashing")
		check(Config.Fx.tone.words == false, "no comic words over the fight")
	end)

	test("Tone: every hit throws grit, inside the preset budgets", function()
		local grit = Config.Fx.lib.grit
		check(
			grit.impact.chip >= 1 and grit.super.smoke >= 3 and grit.super.dust >= 3,
			"chips, dust and smoke"
		)
		check(type(FxPlan.plan) == "function", "the one place that adds it")
		check(Config.Destruction.repair.damagedAfter >= 240, "a broken building stays broken a while")
		check(Config.Destruction.ground.life >= 200, "and so does the hole in the street")
	end)

	test("Tone: the reward effects hold no confetti, coins, stars, fireworks or rosettes", function()
		local s = string.lower(read("src/client/Fx/JuiceFx.luau"))
		s = string.gsub(s, "%-%-[^\n]*", "") -- the comments may name what is gone
		for _, word in { "confetti", "coinburst", "firework", "rosette", "rainbow" } do
			check(string.find(s, word, 1, true) == nil, "JuiceFx: no " .. word)
		end
		-- no springy toy tweens on any device code (the prologue has its own worker)
		local bad = {}
		for _, dir in { "src/client/Fx", "src/client/Ui", "src/client/Controllers", "src/first" } do
			for _, f in fs.readDir(dir) do
				if
					string.find(f, "Prologue")
					or string.find(f, "Opening")
					or f == "IntroFilm.luau"
					or f == "CityProps.luau"
				then
					continue
				end
				if fs.isFile(dir .. "/" .. f) then
					local t = read(dir .. "/" .. f)
					for _, e in { "Bounce", "Elastic", "Back" } do
						if string.find(t, "EasingStyle." .. e .. "%f[%A]") then
							table.insert(bad, f .. " " .. e)
						end
					end
				end
			end
		end
		check(#bad == 0, "no bouncy tweens: " .. table.concat(bad, ", "))
	end)

	test("Tone: the screen reads: every pair of the palette keeps 4.5 to 1", function()
		local C = Config.Ui.colors
		local function lum(c: { number }): number
			local function ch(v: number): number
				local x = v / 255
				return if x <= 0.03928 then x / 12.92 else ((x + 0.055) / 1.055) ^ 2.4
			end
			return 0.2126 * ch(c[1]) + 0.7152 * ch(c[2]) + 0.0722 * ch(c[3])
		end
		local function ratio(a: { number }, b: { number }): number
			local x, y = lum(a), lum(b)
			return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
		end
		for _, p in
			{
				{ "paper", "night" },
				{ "white", "night" },
				{ "gold", "night" },
				{ "ink", "paper" },
				{ "ink", "gold" },
				{ "volt", "night" },
				{ "muted", "night" },
			}
		do
			local k = ratio(C[p[1]], C[p[2]])
			check(k >= 4.5, string.format("%s on %s: %.1f", p[1], p[2], k))
		end
	end)

	test("Tone: the city stays readable at night on a phone", function()
		for _, k in Config.World.light.keys do
			local a = k.ambient
			if a then
				check(
					0.299 * a[1] + 0.587 * a[2] + 0.114 * a[3] >= 70,
					string.format("%.1f h: the shadows still show a street", k.at)
				)
			end
		end
		-- paint, brick and cloth only: a lit window, a lamp, a beacon or a shop's marker light may still glow
		local LIT = {
			"window",
			"[Ll]ight",
			"[Ll]amp",
			"[Bb]ulb",
			"[Gg]low",
			"beacon",
			"hallLift",
			"hallBurst",
			"[Nn]eon",
		}
		local MARK = { bank = true, loadout = true, contracts = true, safe = true }
		for name, c in Config.City.palette do
			if type(c) == "table" and type(c[1]) == "number" and #c == 3 and not MARK[name] then
				local lit = false
				for _, w in LIT do
					lit = lit or string.find(name, w) ~= nil
				end
				local hi, lo = math.max(c[1], c[2], c[3]), math.min(c[1], c[2], c[3])
				check(lit or (hi <= 235 and hi - lo <= 130), tostring(name) .. " is no candy colour")
			end
		end
	end)

	test("Tone: the world's grade dulls what the art scripts made and never a light", function()
		-- a fresh copy, graded once more, may only ever go duller; anything Neon stays as it was
		local fake = {
			Demo = {
				A = { color = { 255, 80, 180 }, mat = "Metal" },
				B = { color = { 255, 80, 180 }, mat = "Neon" },
				C = { color = { 255, 255, 255 }, mat = "Metal" },
			},
		}
		local Grime = Config.Grime
		local modules = Grime.modules
		Grime.modules = { Demo = { sat = 0.6, value = 0.8 } }
		Grime.apply(fake)
		Grime.modules = modules
		local a, b, c = fake.Demo.A.color, fake.Demo.B.color, fake.Demo.C.color
		check(a[1] < 225 and a[1] - a[2] < 130, "the pink went to rust")
		check(b[1] == 255 and b[2] == 80, "the light stayed lit")
		check(c[1] == 255, "a baked white stays")
	end)

	test("Tone: the biggest sounds land in a split second of quiet, over low layers that exist", function()
		local A = Config.Audio
		local clips = Config.AudioClips.clips
		local function exists(name: string): boolean
			return clips[name] ~= nil or clips[name .. "_1"] ~= nil
		end
		for id, low in A.tone.low do
			check(exists(low.clip), "layer " .. id .. ": " .. low.clip)
		end
		for id, t in A.tone.rows do
			check(A.sounds[id] ~= nil, "row " .. id .. " is a real juice sound")
			check(t.clip == nil or exists(t.clip), id .. ": " .. tostring(t.clip))
			for _, u in t.under or {} do
				check(A.tone.low[u] ~= nil, id .. " sits on a real layer")
			end
			check((t.hush or 0) <= 0.2, id .. ": a split second, no more")
		end
		for id, m in A.tone.moves do
			for moment, row in m do
				check(exists(row.clip), id .. " " .. moment .. ": " .. row.clip)
			end
		end
		check(
			A.tone.rows.superLand ~= nil and A.tone.superHush > 0 and A.tone.superHush <= 0.15,
			"supers too"
		)
	end)

	test("Tone: cutscenes are short, low and hand over mid-punch", function()
		local n, long = 0, 0
		for _, m in Config.Story.missions do
			for _, side in { "hero", "villain" } do
				for _, st in m[side] or {} do
					if st.kind == "scene" then
						n += 1
						local sec = StoryPlan.sceneSeconds(Config, st)
						if sec > 20 then
							long += 1
							print(string.format("    %s %s: %.1f s", m.id, side, sec))
						end
					end
				end
			end
		end
		check(n >= 40, "the story's scenes are all still there")
		check(long == 0, "none runs past 20 s")
		for id, sc in Config.Cinema.scenes do
			check(#(sc.lines or {}) <= 2, id .. ": two lines at most")
			check((sc.seconds or 0) <= 20, id .. ": short")
		end
		local H = Config.Cinema.camera.hard
		check(H.lunge <= 0.5 and H.blend <= 0.2, "a fight's scene cuts to play mid-punch")
		check(type(StoryPlan.FIGHTS) == "table" and next(StoryPlan.FIGHTS) ~= nil, "the steps that do")
	end)

	-- nothing a grown-up would not say: no shouting, no baby talk
	local BABY = {
		"yay",
		"woo",
		"wooo",
		"yikes",
		"oopsie",
		"yummy",
		"snacks",
		"cereal",
		"petunias",
		"lovelies",
		"beasties",
		"yo ho",
	}
	local function childish(t: string): string?
		if string.find(t, "!", 1, true) then
			return "!"
		end
		local low = " " .. string.gsub(string.lower(t), "[^%a%s]", " ") .. " "
		for _, w in BABY do
			if string.find(low, " " .. w .. " ", 1, true) then
				return w
			end
		end
		return nil
	end
	local TEXT =
		{ "text", "villainText", "hero", "villain", "caption", "offer", "resume", "done", "name", "title" }
	local function walk(t: any, where: string, out: { string }, seen: any)
		if seen[t] then
			return
		end
		seen[t] = true
		for k, v in t do
			if type(v) == "table" then
				walk(v, where, out, seen)
			elseif type(v) == "string" and (type(k) == "number" or table.find(TEXT, k)) then
				local why = childish(v)
				if why then
					table.insert(out, where .. " [" .. why .. "] " .. v)
				end
			end
		end
	end

	test("Tone: every kept side quest talks like adults", function()
		local out, kept = {}, 0
		for _, chain in SQ.chains do
			if not SQ.bench[chain.id] then
				kept += 1
				walk(chain, chain.id, out, {})
			end
		end
		check(kept >= 40, kept .. " chains kept")
		check(#out == 0, "childish lines: " .. table.concat(out, " | "))
		for _, id in { "WindUpLane", "FanMail", "PerfectStreet" } do
			check(not SQ.bench[id], id .. " stays, darker")
		end
	end)

	test(
		"Tone: the givers, the scenes, the mentors, the rivals and the street talk like adults too",
		function()
			for _, name in
				{
					"Mentors",
					"Rivals",
					"Nemesis",
					"Remembers",
					"Episodes",
					"Contracts",
					"Incidents",
					"Events",
					"Rogues",
					"Lore",
				}
			do
				local out = {}
				walk(Config[name], name, out, {})
				check(#out == 0, name .. ": " .. table.concat(out, " | "))
			end
			local out = {}
			for id, g in SQ.givers do
				walk(g.early or {}, id, out, {})
			end
			for id, sc in Config.Cinema.scenes do
				walk(sc.lines or {}, id, out, {})
			end
			check(#out == 0, table.concat(out, " | "))
		end
	)

	test("Tone: people wear worn cloth, and the loudest outfits are dyed the hardest", function()
		local W = Config.NpcLooks.worn
		for id, c in W.person do
			check(Config.NpcLooks.people[id] ~= nil, id .. " is a real person")
			check(math.max(c[1], c[2], c[3]) < W.people[1], id .. " is darker than the rest")
		end
		check(PeopleLooks.dye(Config, "Superfan") == W.person.Superfan, "their own")
		for id, w in W.plain do
			check(W.person[id] == nil, id .. " is dyed in one place")
			local plain = PeopleLooks.outfit(Config, id) :: any
			check(
				plain and plain.shirt and plain.pants and plain.dye == w[3] and plain.dyePants == w[4],
				id .. " wears normal clothes off the heroes' rail"
			)
		end
		check(PeopleLooks.dye(Config, "Gus") == W.people, "or everybody's")
		local fit = PeopleLooks.outfit(Config, "Gus")
		check(fit ~= nil and (fit :: any).dye == W.people, "the outfit carries it")
	end)
end
