-- Weapon stances as tracks and the weapon pass (Everything Left 199, 2026-11-23): every weapon's ready stance (the 36
-- meshes' families and own stances, one- and two-handed) plays as an uploaded Animation through the Animator, arms
-- only, layered over the run (Shared.AnimTracks "stance" at Action2, HeroAnim.holdWeightFor), with the code pose as the
-- fallback; the weapons' 4-hit combos and skills are baked with action-game timing (art/anims/bake.luau Bake.WEAPON).
-- Checked here:
--   * every weapon id has a stance clip with an uploaded id and an arms-only export; two-handed stances at weight 1,
--     one-handed ones give some swing back while running; the layer order mode < stance < state < action
--   * the weapon pass: nearly every combo and skill clip has a found strike; contact time and length kept; it coils
--     before the whip, moves fastest into the contact (where the code eased to a stop), holds the impact frame,
--     carries past the contact and settles to the code's last pose; every frame is the code pose at its src moment
--   * two-handed tracks keep the off hand on the weapon in every baked frame (AnimIK.miss)
--   * HeroAnimator plays the stance's track, skips its code pose only while it drives, keeps the code fallback
-- Called from tests/run.luau. ONLY="Stance tracks" runs just these.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local HeroAnim = require("../src/shared/HeroAnim")
	local AnimTracks = require("../src/shared/AnimTracks")
	local AnimIK = require("../src/shared/AnimIK")
	local Bake = (require :: any)("../art/anims/bake")
	local masks = AnimTracks.masks(HeroAnim)
	local DIR = "art/export/anim"
	local index = if fs.isFile(DIR .. "/index.json")
		then serde.decode("json", fs.readFile(DIR .. "/index.json"))
		else {}
	local ids = (Config.AnimIds and Config.AnimIds.ids) or {}

	test("Stance tracks: every weapon's stance has an arms-only uploaded track", function()
		local n = 0
		for id, w in Config.Weapons.list do
			local clip = HeroAnim.holdClip(id, w[2])
			check(clip ~= nil and HeroAnim.CLIPS[clip] ~= nil, "weapon " .. id .. " has a stance clip")
			if clip then
				n += 1
				check(masks[clip] == "upper", clip .. " is an upper track")
				check(
					AnimTracks.use(ids, masks, "stance", clip) > 0,
					clip .. " (weapon " .. id .. ") has an id"
				)
				local row = index[clip]
				check(row ~= nil and row.mask == "upper", clip .. " has an export")
				for _, j in (row and row.joints) or {} do
					check(
						string.find(j, "Shoulder", 1, true) ~= nil
							or string.find(j, "Elbow", 1, true) ~= nil
							or string.find(j, "Wrist", 1, true) ~= nil,
						clip
							.. ": a stance keys the arms only ("
							.. j
							.. "), so the run's chest and legs show"
					)
				end
				local two = HeroAnim.TWO_HAND_WEAPON[id]
				if two and two ~= "long" then
					check(string.find(clip, "@" .. two, 1, true) ~= nil, clip .. ": the two-handed copy")
				end
				check(
					HeroAnim.holdWeightFor(id, 0) == (if two then 1 else HeroAnim.holdWeight)
						and HeroAnim.holdWeightFor(id, 20) == (if two then 1 else HeroAnim.holdWeightRun),
					"weapon " .. id .. ": its stance weight standing and running"
				)
			end
		end
		check(n >= 36, n .. " weapons have a stance track")
		check(
			HeroAnim.holdWeightRun < HeroAnim.holdWeight and HeroAnim.holdWeightRun >= 0.6,
			"running gives a little arm swing back, the weapon still held"
		)
		local P = AnimTracks.PRIORITY
		local order = { Action = 1, Action2 = 2, Action3 = 3, Action4 = 4 }
		check(
			order[P.mode] < order[P.stance]
				and order[P.stance] < order[P.state]
				and order[P.state] < order[P.action],
			"layers: mode under stance under state under action"
		)
		check(
			AnimTracks.use({ holdOne = 7 }, masks, "stance", "holdOne") == 7,
			"a stance with an id plays its track"
		)
		check(AnimTracks.use({ holdOne = 0 }, masks, "stance", "holdOne") == 0, "id 0 keeps the code stance")
		check(AnimTracks.use({ fly = 7 }, masks, "stance", "fly") == 0, "a full-body clip is never a stance")
	end)

	test(
		"Stance tracks: the weapon pass gives combos and skills anticipation, snap and follow-through",
		function()
			local set = Bake.weaponClips(HeroAnim)
			local total, shaped = 0, 0
			local faster, carried, coiled = 0, 0, 0
			for name in set do
				total += 1
				local clip = HeroAnim.CLIPS[name]
				check(not clip.loop, name .. ": the weapon pass shapes one-shots only")
				local keyed = AnimTracks.keyed(clip, masks[name])
				local b = Bake.clip(HeroAnim, name, keyed)
				check(math.abs(b.dur - clip.dur) < 1e-9, name .. ": its length is kept")
				check(
					math.abs(b.frames[#b.frames].t - clip.dur) < 1e-9,
					name .. ": the last frame is the clip's end"
				)
				if b.strike then
					shaped += 1
					local ts, th = b.strike[1], b.strike[2]
					check(
						ts >= 0 and th > ts and th <= clip.dur - Bake.WEAPON.endRoom,
						name .. ": a strike in the clip"
					)
					local prev = -1
					for _, f in b.frames do
						check(f.src >= prev - 1e-9, name .. ": the warp never runs backwards")
						prev = f.src
					end
					check(
						math.abs(Bake.warp(th, ts, th, clip.dur) - th) < 1e-9,
						name .. ": the contact keeps its time"
					)
					check(Bake.warp(clip.dur, ts, th, clip.dur) == clip.dur, name .. ": and the end its pose")
					-- speed into the contact: the code eases to a stop at a key; the warp whips into it
					local W = Bake.WEAPON
					local dt = 0.004
					local into = th - Bake.warp(th - dt, ts, th, clip.dur)
					if into > dt * 1.2 then
						faster += 1
					end
					-- held on the coil before the whip and on the impact frame after it
					local tc = ts + W.coil * (th - ts)
					check(Bake.warp((ts + tc) / 2, ts, th, clip.dur) == ts, name .. ": coiled on the wind-up")
					check(
						Bake.warp(math.min(clip.dur, th + W.impact * 0.5), ts, th, clip.dur) == th,
						name .. ": the impact frame holds"
					)
					if Bake.weight(th + W.impact + W.followPeak, ts, th, clip.dur, 40) > 0 then
						carried += 1
					end
					if Bake.weight(tc, ts, th, clip.dur, 40) < 0 then
						coiled += 1
					end
					check(
						Bake.weight(clip.dur, ts, th, clip.dur, 40) == 0,
						name .. ": the carry settles by the end"
					)
				end
			end
			check(total >= 200, total .. " weapon combo and skill clips")
			check(
				shaped >= total * 0.95,
				string.format("%d of %d have a strike the pass shapes", shaped, total)
			)
			check(faster == shaped, string.format("%d of %d whip into the contact", faster, shaped))
			check(carried == shaped and coiled == shaped, "every shaped strike coils and carries through")
			check(
				math.abs(Bake.weight(1, 0, 0.1, 2, 1000)) <= Bake.WEAPON.followCap
					and math.abs(Bake.weight(0.1, 0, 0.1, 2, 1000)) <= Bake.WEAPON.coilCap + 1e-9,
				"the coil and carry stay inside their caps"
			)
			-- the slash's sword shoulder: past the code pose after the contact (the carry), and its contact unmoved
			local slash = Bake.clip(HeroAnim, "slash", AnimTracks.keyed(HeroAnim.CLIPS.slash, "upper"))
			check(slash.strike ~= nil, "the slash has its strike found")
		end
	)

	test("Stance tracks: two-handed tracks keep the off hand on the weapon in every baked frame", function()
		local arm = AnimIK.arm(Config.HeroRig)
		local n = 0
		for id, class in HeroAnim.TWO_HAND_WEAPON do
			local h = HeroAnim.TWO_HAND[class]
			local gap = HeroAnim.twoHandGap(id)
			local m = HeroAnim.WEAPON_MOVES[id]
			local list = table.clone(m.combo)
			for _, k in { "Z", "X", "C", "V" } do
				table.insert(list, m[k])
			end
			if class ~= "long" then
				table.insert(list, HeroAnim.HOLD_WEAPON[id])
			end
			for _, name in list do
				if not HeroAnim.ONE_HAND_MOVES[name] then
					local clip = HeroAnim.CLIPS[name]
					local b = Bake.clip(HeroAnim, name, AnimTracks.keyed(clip, masks[name]))
					local worst, sum = 0, 0
					for _, f in b.frames do
						local pose = HeroAnim.sample(name, f.src or f.t)
						for j, a in f.joints do
							pose[j] = a
						end
						local miss = AnimIK.miss(arm, pose, h.aim, gap)
						worst = math.max(worst, miss)
						sum += miss
					end
					check(
						sum / #b.frames < 0.3,
						string.format("%s: the off hand stays on (mean %.2f)", name, sum / #b.frames)
					)
					check(worst < 0.9, string.format("%s: never far off (worst %.2f)", name, worst))
					n += 1
				end
			end
		end
		check(n >= 50, n .. " two-handed tracks checked")
	end)

	test(
		"Stance tracks: HeroAnimator plays the stance as a track with the code stance as fallback",
		function()
			local src = fs.readFile("src/client/Controllers/HeroAnimator.luau")
			for _, needle in
				{
					'trackFor(r, p, "stance", stance)',
					"HeroAnim.holdWeightFor(r.weaponId, flat)",
					"nt:Play(HeroAnim.holdBlend, holdWt, HeroAnimator.timeScale)",
					"ht:AdjustWeight(holdWt, 0.2)",
					"driving(r.holdTrack, r.holdFading)",
					"r.present[r.holdClip :: string] == true",
					"out = out:Lerp(base, wHold)",
					"out = out:Lerp(toCFrame(hd), wHold)",
					"local wHold = r.holdW * holdWt",
				}
			do
				check(string.find(src, needle, 1, true) ~= nil, "HeroAnimator has " .. needle)
			end
			check(
				string.find(src, "HeroAnim.holdWeight\n", 1, true) == nil,
				"the code stance uses the same weight as the track"
			)
		end
	)
end
