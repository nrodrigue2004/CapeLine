-- Heroic replays (missions lane, 2026-11-22; nate 2026-11-19: "Heroic replays of every mission (tougher robots,
-- better gear, finisher badge)"): the rules (Shared.HeroicRules story*), the loot sources, the save (v19), the
-- remotes, the badges and titles. Run by tests/run.luau (ONLY="Heroic" runs this file); the Missions walk plays
-- every mission on Heroic on the real MissionService.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local HeroicRules = require("../src/shared/HeroicRules")
	local LootTable = require("../src/shared/LootTable")
	local NetSchema = require("../src/shared/NetSchema")
	local ProfileSchema = require("../src/shared/ProfileSchema")
	local Remotes = require("../src/shared/Remotes")
	local StoryPlan = require("../src/shared/StoryPlan")
	local BadgeRules = require("../src/shared/BadgeRules")
	local Rng = require("../src/shared/Rng")
	local H = Config.Heroic.story
	local S = Config.Story

	local function story(upTo: number): any
		local st = { missions = 0, heroic = 0, choices = {} }
		for k = 1, upTo do
			StoryPlan.clear(st, k)
		end
		return st
	end

	test("Heroic: opens after Act 3, only on cleared missions, and the prologue too", function()
		check(H.on and H.after == 18 and S.missions[H.after].finale, "Heroic opens after Become One")
		local early = story(17)
		check(not HeroicRules.storyOpen(Config, early), "not before Act 3's last mission")
		local ok, why = HeroicRules.canStory(Config, early, 3)
		check(not ok and why == "heroic", "a cleared mission waits for Act 3")
		local done = story(#S.missions)
		check(HeroicRules.storyOpen(Config, done), "open after Act 3")
		for num in S.missions do
			check(HeroicRules.canStory(Config, done, num), "mission " .. num .. " replays on Heroic")
		end
		check(not HeroicRules.canStory(Config, done, 99), "no mission 99")
		-- a save that skipped one (a helper's Act 3 cleared, mission 5 never played) cannot Heroic it
		local gap = story(#S.missions)
		gap.missions -= 2 ^ 4
		local ok2, why2 = HeroicRules.canStory(Config, gap, 5)
		check(not ok2 and why2 == "locked", "only missions this save has cleared")
	end)

	test("Heroic: tougher robots, more pay and a higher tier gear roll", function()
		local lv, hp = HeroicRules.storyFoes(Config, 20, true)
		check(lv == 20 + H.levelBonus and hp == H.hpMult and hp > 1, "robots +5 levels and more health")
		local lv0, hp0 = HeroicRules.storyFoes(Config, 20, false)
		check(lv0 == 20 and hp0 == 1, "a normal replay is unchanged")
		local c, r = HeroicRules.storyPay(Config, 100, 40, true)
		check(c == 150 and r == 60, "x1.5 Credits and Renown")
		local src, zone = HeroicRules.storyLoot(Config, 18, 49)
		check(src == H.finaleLoot and zone == Config.Stats.levelCap, "a finale's roll, capped at the cap")
		local src2, zone2 = HeroicRules.storyLoot(Config, 3, 22)
		check(src2 == H.loot and zone2 == 22 + H.gearLevels, "a mission's roll, item levels up")
		-- higher tiers than the first clear's Rare
		local L = Config.Loot.sources
		check(L[H.loot] and L[H.loot].fixed[1] == "Epic", "a Heroic clear rolls Epic (the first clear: Rare)")
		local legendary = 0
		local rng = Rng.new(7)
		for _ = 1, 4000 do
			local t = LootTable.roll(Config, rng, H.finaleLoot, { level = 40 })
			check(#t == 2, "two finale pieces")
			if t[1] == "Legendary" then
				legendary += 1
			end
		end
		local share = legendary / 4000
		check(math.abs(share - L[H.finaleLoot].legendary) < 0.03, "the finale's Legendary roll at its odds")
		local low = LootTable.roll(Config, Rng.new(3), H.loot, { level = 15 })
		check(low[1] == "Rare", "level gated like any drop (Epic from 20)")
		check(
			table.find(Config.Loot.order, H.loot) and table.find(Config.Loot.order, H.finaleLoot),
			"in Loot Info"
		)
	end)

	test("Heroic: the save marks each mission once and counts acts and all 18", function()
		local st = story(#S.missions)
		check(HeroicRules.storyMark(st, 4) and not HeroicRules.storyMark(st, 4), "marked once")
		check(HeroicRules.storyCleared(st, 4) and HeroicRules.storyCount(Config, st) == 1, "counted")
		for _, num in StoryPlan.actMissions(Config, 1) do
			HeroicRules.storyMark(st, num)
		end
		check(
			HeroicRules.storyAct(Config, st, 1) and not HeroicRules.storyAct(Config, st, 2),
			"Act 1 on Heroic"
		)
		check(not HeroicRules.storyAll(Config, st), "not all yet")
		for num in S.missions do
			HeroicRules.storyMark(st, num)
		end
		check(
			HeroicRules.storyAll(Config, st) and HeroicRules.storyCount(Config, st) == #S.missions,
			"all 18"
		)
		check(#S.missions == 18, "18 story missions")
	end)

	test("Heroic: save v19 adds the Heroic bits and keeps them inside the room", function()
		check(ProfileSchema.VERSION >= 19, "save v19")
		local fresh = ProfileSchema.default()
		local c = ProfileSchema.active(fresh) or ProfileSchema.newCharacter("hero")
		check(c.story.heroic == 0, "a new hero has none")
		local old = ProfileSchema.default()
		old.version = 18
		old.characters = { ProfileSchema.newCharacter("hero") }
		old.characters[1].story.heroic = nil
		old.characters[1].story.missions = 2 ^ 18 - 1
		local back = ProfileSchema.load(old)
		check(back.version == ProfileSchema.VERSION, "migrated to today's version")
		check(back.characters[1].story.heroic == 0, "an old save gets none cleared")
		check(back.characters[1].story.missions == 2 ^ 18 - 1, "and keeps its clears")
		local bad = ProfileSchema.default()
		bad.characters = { ProfileSchema.newCharacter("hero") }
		bad.characters[1].story.heroic = 2 ^ 40
		local fixed = ProfileSchema.load(bad)
		check(fixed.characters[1].story.heroic <= 2 ^ S.saveRoom.missions - 1, "clamped to the room")
	end)

	test("Heroic: Mission.Enter takes the Heroic flag and the prologue its own act", function()
		local def = Remotes.MissionEnter
		check(NetSchema.validate(def.schema, { 5 }, 1), "a normal start still passes")
		check(NetSchema.validate(def.schema, { 5, 0, 1 }, 3), "a Heroic start passes")
		check(not NetSchema.validate(def.schema, { 5, 0, 2 }, 3), "no other mode")
		check(NetSchema.validate(Remotes.OpeningAct.schema, { 10 }, 1), "OpeningAct 10: the Heroic prologue")
	end)

	test("Heroic: the badges, the finisher title and its icon", function()
		local group = nil
		for _, g in Config.Badges.groups do
			if g.id == "heroic" then
				group = g
			end
		end
		check(group ~= nil and group.at == 232 and #group.badges <= 24, "the Heroic group's save bits")
		local legend = nil
		for _, e in BadgeRules.list(Config.Badges) do
			if e.id == "heroicAll" then
				legend = e
			end
		end
		check(legend ~= nil and legend.name == "Heroic Legend" and legend.key == "heroicAll", "Heroic Legend")
		check(legend ~= nil and legend.bit < Config.Badges.bits, "inside the 256 bits")
		-- the badge's name is a title once earned
		local profile = ProfileSchema.default()
		local c = ProfileSchema.active(profile) or ProfileSchema.newCharacter("hero")
		local words = profile.mmo.badges
		BadgeRules.earn(Config.Badges, words, { heroicAll = 1, heroic = 18 })
		local found = false
		for _, t in BadgeRules.titles(Config, profile, c) do
			found = found or t.name == "Heroic Legend"
		end
		check(found, "Heroic Legend is a title")
		check(Config.Icons.badgeGroup.heroic ~= nil, "the Badge Book's Heroic disc")
	end)
end
