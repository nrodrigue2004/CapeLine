-- Acts 2 and 3's art pass (missions lane, 2026-11-23): the Archive, the Old Grounds, Confession's park, the Spark
-- Vault and the Core wear the third set of pocket props (art/blender/actprops.py via pocketprops.py --set 3,
-- Art.PocketProps3, Config.PocketPropArt3), and the story's Act 2 and 3 pieces are the second story set
-- (art/blender/story2.py, Art.Story2, Config.StoryArt2): the Spark cells, the freed Spark, the hologram's emitters,
-- the shield dome, the light beam, Lodestar's star and the HQ memorial; the Mk II and Crane dresses wear their own
-- uploaded suits (Config.NpcLooks.people). Collision is the same parts as before.
-- Called from tests/run.luau:
--   require("./act_art_test")({ test = test, check = check, Config = Config, placePath = placePath })
-- ONLY="Act art" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local PocketLayout = require("../src/shared/PocketLayout")
	local PocketDress = require("../src/shared/PocketDress")
	local PocketPropKit = require("../src/shared/PocketPropKit")
	local StoryArtKit = require("../src/shared/StoryArtKit")

	local function has(text: string, needle: string): boolean
		return string.find(text, needle, 1, true) ~= nil
	end
	local ACT = { "archive", "grounds", "memorial", "vault", "core" }

	test(
		"Act art: every Act 2 and 3 pocket wears the third set, built for its boxes and phone-light",
		function()
			local third = Config.PocketPropArt3
			check(type(third) == "table", "Config.PocketPropArt3 (art/blender/pocketprops.py --set 3)")
			for look in third do
				check(
					Config.PocketPropArt[look] == nil and Config.PocketPropArt2[look] == nil,
					look .. ": its own set"
				)
			end
			local all = 0
			for _, layout in ACT do
				local seen = 0
				for _, index in { 1, Config.Story.pockets.count } do
					local l = PocketLayout.build(Config, index, layout)
					local dress = PocketDress.apply(Config, l, layout)
					local bad = PocketPropKit.check(Config, l, dress, layout)
					check(#bad == 0, layout .. " " .. index .. ": " .. table.concat(bad, "; "))
					local places = PocketPropKit.places(Config, l, dress, layout)
					if index == 1 then
						seen = #places
						local tris = 0
						for _, p in places do
							check(third[p.look] ~= nil, layout .. ": " .. p.look .. " is a third set look")
							for _, m in third[p.look].meshes do
								tris += m.tris
							end
						end
						-- the whole pocket's props, every placement drawn (the high preset): phones draw fewer
						check(tris <= 90000, layout .. ": the props are light: " .. tris .. " tris")
						-- the low preset draws some of every pocket's props, within its mesh budget
						local ready = PocketPropKit.readyLooks(Config, function()
							return true
						end)
						local low = PocketPropKit.pick(Config, places, "low", ready)
						local meshes = 0
						for _, p in low do
							meshes += PocketPropKit.cost(Config, p)
						end
						check(
							#low > 0 and meshes <= Config.Presets.low.pockets.props,
							layout .. ": the low preset's share"
						)
					end
				end
				check(seen > 0, layout .. " has props")
				all += seen
			end
			check(all >= 90, "the Act 2 and 3 props drawn as meshes: " .. all)
			for look, fit in third do
				local tris = 0
				for _, m in fit.meshes do
					tris += m.tris
				end
				check(tris > 0 and tris <= 10000, look .. " is one phone-light mesh set: " .. tris)
			end
			-- every look all or nothing: nothing drawn until each of its meshes is imported
			check(not PocketPropKit.ready(Config, "PkCore", function(name)
				return name ~= "PkCoreRing"
			end), "the core without its ring: today's boxes")
			check(
				PocketPropKit.ready(Config, "PkCore", function()
					return true
				end),
				"all imported: the look"
			)
			-- the vault doors are slabs now (an upright cylinder drew them as a 4-wide post), never colliding
			for _, layout in { "archive", "vault" } do
				local l = PocketLayout.build(Config, 1, layout)
				local door
				for _, b in l.boxes do
					if b.kind == "prop" and b.sx == 22 and b.sy == 22 then
						door = b
					end
				end
				check(
					door ~= nil and door.shape == nil and door.ghost == true,
					layout .. ": the door is a ghost slab"
				)
			end
			check(PocketPropKit.SETS[3].set == "PocketProps3", "PocketDecor looks in Art.PocketProps3")
		end
	)

	test("Act art: the second story set, its cells, sparks, hologram, sacrifice and memorial", function()
		local bad = StoryArtKit.check(Config)
		check(#bad == 0, "StoryArtKit.check: " .. table.concat(bad, "; "))
		local total = 0
		for _, look in
			{
				"StorySparkCell",
				"StoryFreedSpark",
				"StoryHoloRig",
				"StoryShieldDome",
				"StoryLightBeam",
				"StoryStar",
				"StoryMemorial",
			}
		do
			local fit = Config.StoryArt2[look]
			check(fit ~= nil and Config.StoryArt[look] == nil, look .. " is in the second story set")
			check(StoryArtKit.setOf(Config, look) == "Story2", look .. " is looked up in Art.Story2")
			local tris = 0
			for _, m in (fit or { meshes = {} }).meshes do
				tris += m.tris
			end
			check(tris > 0 and tris <= 6000, look .. " is phone-light: " .. tris)
			total += tris
		end
		check(total <= 18000, "the set is light: " .. total)
		check(StoryArtKit.setOf(Config, "StoryTrain") == "Story", "the first set stays in Art.Story")
		-- the cell: the same three parts as before, its look centred on its Root
		local cell = StoryArtKit.BOXES.cell
		check(#cell == 3 and cell[1].neon and cell[1].size[1] == 2.6, "the cell's glowing core")
		check(cell[2].size[2] == 0.5 and math.abs(cell[2].at[2]) == 1.6, "the cell's caps")
		check(StoryArtKit.middle(Config, "StorySparkCell") == 0, "the cell's look sits on its Root's centre")
		check(StoryArtKit.middle(Config, "StoryMemorial") > 0, "the others stand on their foot")
		check(
			Config.StoryArt2.StorySparkCell.meshes.StorySparkCellCore.mat == "Neon",
			"the cell's crystal glows"
		)
		check(not StoryArtKit.ready(Config, "StoryShieldDome", function(n)
			return n ~= "StoryShieldDomeStruts"
		end), "half a dome: today's parts")
		-- the wiring
		local ms = fs.readFile("src/server/Services/MissionService.luau")
		check(
			has(ms, 'storyParts(m, "cell", { look = "StorySparkCell" })'),
			"the cells are tagged with their look"
		)
		local site = StoryArtKit.SITE_LOOKS.memorial
		check(
			site ~= nil and site.look == "StoryParkStone",
			"Confession's park stone is the memorial site's look"
		)
		check(
			has(ms, "local function siteLook(") and has(ms, "siteLook(layout,"),
			"the mission sites hand their stone to StoryProps"
		)
		local fin = fs.readFile("src/client/Fx/FinisherFx.luau")
		check(has(fin, 'StoryProps.place("StoryFreedSpark"'), "a freed Spark flies home in its look")
		local sfx = fs.readFile("src/client/Fx/StoryFx.luau")
		for _, look in { "StoryHoloRig", "StoryFreedSpark", "StoryShieldDome", "StoryLightBeam", "StoryStar" } do
			check(has(sfx, '"' .. look .. '"'), "StoryFx draws " .. look)
		end
		local guide = fs.readFile("src/client/Controllers/GuideClient.luau")
		check(has(guide, 'StoryProps.place("StoryMemorial", feet, m)'), "the HQ memorial in its look")
		check(has(guide, "prompt.Parent = star"), "the Remember prompt stays on the star part")
		local props = fs.readFile("src/client/Fx/StoryProps.luau")
		check(
			has(props, "StoryArtKit.SETS") and has(props, "p.Anchored = true"),
			"StoryProps finds both sets"
		)
	end)

	test("Act art: the gatekeepers' Mk II suits and Crane's stolen powers wear their own outfits", function()
		local people = Config.NpcLooks.people
		for _, id in { "RadiantMk2", "BulwarkMk2", "SkylanceMk2", "CraneStolen" } do
			check(Config.Story.dress[id] ~= nil, id .. " is a story dress")
			local row = people[id]
			check(
				row ~= nil and type(row.clothes) == "number" and row.clothes > 0,
				id .. " has its uploaded suit"
			)
		end
		for _, pair in
			{ { "RadiantMk2", "Radiant" }, { "BulwarkMk2", "Bulwark" }, { "SkylanceMk2", "Skylance" } }
		do
			check(people[pair[1]].cracked == people[pair[2]].cracked, pair[1] .. " still cracks to the metal")
		end
		check(people.CraneStolen.cracked == nil, "Crane never cracks")
	end)

	if T.placePath then
		test("Act art: Art.PocketProps3 and Art.Story2 are in the place, every mesh uploaded", function()
			local roblox = require("@lune/roblox")
			local game = roblox.deserializePlace(fs.readFile(T.placePath))
			local art = game:GetService("ReplicatedStorage"):FindFirstChild("Art")
			for _, pair in { { "PocketProps3", Config.PocketPropArt3 }, { "Story2", Config.StoryArt2 } } do
				local set = art and art:FindFirstChild(pair[1])
				check(set ~= nil, "ReplicatedStorage.Art." .. pair[1])
				if not set then
					continue
				end
				for look, fit in pair[2] do
					for name, row in fit.meshes do
						local m = set:FindFirstChild(name, true)
						check(m ~= nil and m:IsA("MeshPart"), "Art." .. pair[1] .. " has " .. name)
						if m and m:IsA("MeshPart") then
							check(string.match(m.MeshId, "^rbxassetid://%d+$") ~= nil, name .. " is uploaded")
							if row.maps then
								local sa = m:FindFirstChildOfClass("SurfaceAppearance")
								check(
									sa ~= nil and string.match(sa.ColorMap, "%d+") ~= nil,
									look .. " " .. name .. " keeps its baked texture set"
								)
							end
						end
					end
				end
			end
		end)
	end
end
