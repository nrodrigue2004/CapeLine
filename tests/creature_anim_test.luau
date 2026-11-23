-- The side quest creatures' own animation (missions lane sweep 2026-11-22, Everything Left 217): the Bramblebeast,
-- the Wind-Up Giant and the Voidhound move like what they are, over their brains' timings. Also the dress id fix:
-- a dressed finale villain is drawn by its dress (the Voidhound's model, the Pitboss's own outfit), not by the
-- robot kind under it. ONLY="Creature anim" runs just these.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local NpcAnim = require("../src/shared/NpcAnim")
	local FakeRules = require("../src/shared/FakeRules")

	local JOINTS = {
		Root = true,
		Waist = true,
		Neck = true,
		RightShoulder = true,
		LeftShoulder = true,
		RightElbow = true,
		LeftElbow = true,
		RightWrist = true,
		LeftWrist = true,
		RightHip = true,
		LeftHip = true,
		RightKnee = true,
		LeftKnee = true,
		RightAnkle = true,
		LeftAnkle = true,
	}

	test("Creature anim: each creature has its own clips over its brain", function()
		for who, set in NpcAnim.CREATURE do
			check(Config.FinaleArt[who] ~= nil, who .. " is a side quest creature with its own model")
			local own = 0
			for event, clip in set do
				local c = NpcAnim.CLIPS[clip]
				check(c ~= nil and c.dur > 0, who .. " " .. event .. ": a real clip")
				if c then
					for joint, keys in c.joints do
						check(JOINTS[joint] == true, who .. " " .. clip .. ": a real joint " .. joint)
						check(#keys >= 1 and keys[#keys][1] <= c.dur + 1e-6, clip .. ": keys inside the clip")
					end
					local pose = NpcAnim.sample(clip, c.dur * 0.5)
					check(next(pose) ~= nil, clip .. " samples")
				end
				check(NpcAnim.robotClip("brute", event, who) == clip, who .. " " .. event .. ": its own wins")
				own += 1
			end
			check(own >= 4, who .. ": a wind-up, strikes and a react of its own")
			check(
				NpcAnim.robotClip("brute", "windup", who) ~= NpcAnim.robotClip("brute", "windup"),
				who .. " winds up its own way"
			)
		end
		check(NpcAnim.robotClip("brute", "hit") == "hit", "every other robot keeps its clips")
		check(
			NpcAnim.robotClip("brute", "lob", "WindupGiant") == NpcAnim.robotClip("brute", "lob"),
			"a missing one falls through"
		)
		for _, who in { "Bramblebeast", "WindupGiant", "Voidhound" } do
			check(NpcAnim.CREATURE[who] ~= nil, who .. " is animated")
		end
	end)

	-- Everything Left 211 ("the 12 new boss counter attacks have simple code poses"): each has the main attacks'
	-- shape now, a settle, the held anticipation and the strike, sold through more of the body
	test("Counter anim: the 12 boss counters move like the main attacks", function()
		local BossPose = require("../src/shared/BossPose")
		local n = 0
		for _, row in
			{
				{ "RustjawPrime", { "JunkFlak", "Swat", "Leap" } },
				{ "LumenMaw", { "LightSeekers", "SnapUp", "LureBeam" } },
				{ "LeviathanEngine", { "SkyTorpedoes", "Breach", "Harpoon" } },
				{ "NullWarFrame", { "SeekerMissiles", "FlakBurst", "GrappleClaw" } },
			}
		do
			local set = BossPose.SETS[row[1]]
			for _, id in row[2] do
				local a = set and set.attacks[id]
				check(a ~= nil and #a.windup.keys >= 4, row[1] .. " " .. id .. ": rest, settle, peak, strike")
				if a then
					local segs = 0
					for _ in a.windup.keys[3].pose do
						segs += 1
					end
					check(segs >= 5, row[1] .. " " .. id .. ": the anticipation uses the whole body")
				end
				n += 1
			end
		end
		check(n == 12, "all 12 counters")
	end)

	test("Creature anim: devices name the creature by its dress", function()
		local d = FakeRules.dress(Config, "Voidhound")
		check(d ~= nil and d.dressId == "Voidhound" and d.dress == true, "a dress carries its id")
		local p = FakeRules.dress(Config, "Pitboss")
		check(p ~= nil and p.dressId == "Pitboss", "the Pitboss's too (over the Bramblebeast's brain)")
		local er = fs.readFile("src/client/Controllers/EnemyRenderer.luau")
		check(
			string.find(er, "PeopleLooks.villain(ident and ident.dressId, kind)", 1, true) ~= nil,
			"looked up by it"
		)
		check(string.find(er, "NpcAnim.robotClip(body.cfg.ai, event, body.who)", 1, true) ~= nil, "strikes")
		check(string.find(er, 'NpcAnim.robotClip(cfg.ai, "windup", body.who)', 1, true) ~= nil, "wind-ups")
		check(string.find(er, 'NpcAnim.robotClip(cfg.ai, "stagger", body.who)', 1, true) ~= nil, "staggers")
	end)
end
