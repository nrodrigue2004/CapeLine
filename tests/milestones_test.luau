-- Level milestones (missions lane 2026-11-23; nate's card "Fill the quiet stretch between level 25 and 40":
-- earned titles at levels 28, 32, 35 and 38, Config.Story.levelTitles). ONLY="Milestones" runs these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local Progress = require("../src/shared/Progress")
	local ProfileSchema = require("../src/shared/ProfileSchema")

	test("Milestones: a named reward every few levels from 25 to 40, titles that save", function()
		local LT = Config.Story.levelTitles
		local bits = Config.Story.unlocks.titles
		local used = {}
		for _, n in bits do
			check(not used[n], "title bit " .. n .. " used once")
			used[n] = true
		end
		for L, name in LT do
			check(L > 25 and L < 40, name .. ": between 25 and 40")
			check(bits[name] ~= nil, name .. ": has a title bit")
			check(
				string.find(Progress.unlockAt(Config, L) or "", "Title: " .. name, 1, true) ~= nil,
				name .. ": named on the level-up line"
			)
		end
		-- the longest run of levels with nothing named, from 20 to 40 (the stretch nate's card was about)
		local gap, run = 0, 0
		for L = 21, 40 do
			if Progress.unlockAt(Config, L) then
				run = 0
			else
				run += 1
				gap = math.max(gap, run)
			end
		end
		check(gap <= 5, "no more than 5 levels in a row with nothing new (" .. gap .. ")")
		check(
			#Progress.levelTitles(Config, 27) == 0 and #Progress.levelTitles(Config, 35) == 3,
			"earned by level"
		)
		local p = ProfileSchema.default()
		for _, name in Progress.levelTitles(Config, 50) do
			ProfileSchema.Bits.set(p.titles, bits[name])
			check(ProfileSchema.Bits.get(p.titles, bits[name]), name .. ": the bit fits the save")
		end
		local src = fs.readFile("src/server/Services/EconomyService.luau")
		check(
			string.find(src, "if grantLevelTitles(profile, level) then", 1, true) ~= nil,
			"given at the level up"
		)
		check(
			string.find(src, "grantLevelTitles(profile, top)", 1, true) ~= nil,
			"and on join for a hero past it"
		)
	end)
end
