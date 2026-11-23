-- Capeline's own skybox (EL 842, nate 2026-11-23: "Maybe a better skybox could help with better bloom" and "make
-- sure the game is still optimized"; art/blender/skybox.py, art/sky/faces.py, art/sky/upload.py, Config.Sky,
-- WorldClient.skyFor). Headless: both sets have all six faces uploaded, the place starts on the day set, the swap
-- follows the sky's clock, and the heavier look (Bloom, SunRays) stays off on the Low preset. ONLY="Skybox" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local serde = require("@lune/serde")

	test("Skybox: day and night faces, the place starts on the day set", function()
		for _, kind in { "day", "night", "cloudy" } do
			for _, f in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
				local id = Config.Sky[kind][f]
				check(type(id) == "number" and id > 0, kind .. " " .. f .. " uploaded")
			end
		end
		local proj = serde.decode("json", fs.readFile("default.project.json"))
		local sky = proj.tree.Lighting.Sky
		check(sky ~= nil and sky["$className"] == "Sky", "a Sky in Lighting")
		for _, f in { "Bk", "Dn", "Ft", "Lf", "Rt", "Up" } do
			check(
				sky["$properties"]["Skybox" .. f] == "rbxassetid://" .. tostring(Config.Sky.day[f]),
				"the place's " .. f .. " is the day face"
			)
		end
		local bloom = proj.tree.Lighting.Bloom["$properties"]
		check(
			bloom.Threshold >= 0.9 and bloom.Intensity <= 0.8,
			"bloom on the bright things, not the whole frame"
		)
		check(
			Config.Presets.low.bloom == false and Config.Presets.low.sunRays == false,
			"Low keeps the post effects off"
		)
	end)

	test("Skybox: the swap follows the sky's clock", function()
		local src = fs.readFile("src/client/Controllers/WorldClient.luau")
		check(string.find(src, "WorldClient.skyFor(Lighting.ClockTime)", 1, true) ~= nil, "every light step")
		check(string.find(src, "if kind == skySet then", 1, true) ~= nil, "only when the set changes")
		check(
			string.find(src, "clockTime >= 6.2 and clockTime < 18.2", 1, true) ~= nil,
			"day from dawn to dusk"
		)
		check(
			string.find(src, "Config.Sky :: any).cloudyFor[weather]", 1, true) ~= nil,
			"grey in bad weather"
		)
		local fx = fs.readFile("src/client/Fx/WeatherFx.luau")
		check(string.find(fx, "WorldClient.weatherKind = ", 1, true) ~= nil, "the weather tells the sky")
		for kind in Config.Sky.cloudyFor do
			check(Config.Weather.kinds[kind] ~= nil, "a real weather: " .. kind)
		end
		check(
			not Config.Sky.cloudyFor.clear and not Config.Sky.cloudyFor.heatwave,
			"sunny weathers keep the blue sky"
		)
	end)
end
