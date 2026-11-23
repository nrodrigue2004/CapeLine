-- Real animations (Everything Left 204, 205, 206, 2026-11-23): every Shared.HeroAnim clip baked by art/anims/bake.luau
-- into a KeyframeSequence (art/export/anim, art/anims/export.luau), uploaded as Animations (art/anims/upload.py ->
-- Config.AnimIds), played by HeroAnimator through the Animator with the code poses as the fallback (Shared.AnimTracks).
-- Checked here:
--   * every clip has an export (or nothing a track could drive), each file a KeyframeSequence with the R15 Pose tree,
--     the joints its mask keys, its loop and length, and the export is current (its signature matches a fresh bake)
--   * the polish: loops keep a clean seam, held poses breathe, two-handed copies keep their solved arms exactly,
--     nothing strays further from the code pose than the cap allows
--   * Config.AnimIds: clip names only, whole positive unique ids, each with an export, in step with art/anims/ids.json
--   * the fallback: id 0, no id or a mask that does not fit the layer keep the code pose; HeroAnimator keeps its code
--     poses and only skips a layer while its track is loaded and playing
-- Called from tests/run.luau: require("./anim_ids_test")({ test = test, check = check, Config = Config })
-- ONLY="Anim ids" runs just these.

local fs = require("@lune/fs")
local serde = require("@lune/serde")

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local roblox = require("@lune/roblox")
	local HeroAnim = require("../src/shared/HeroAnim")
	local AnimTracks = require("../src/shared/AnimTracks")
	local Bake = (require :: any)("../art/anims/bake")
	local DIR = "art/export/anim"
	local index = if fs.isFile(DIR .. "/index.json")
		then serde.decode("json", fs.readFile(DIR .. "/index.json"))
		else {}
	local masks = AnimTracks.masks(HeroAnim)
	local PART = {
		Root = "LowerTorso",
		Waist = "UpperTorso",
		Neck = "Head",
		LeftShoulder = "LeftUpperArm",
		LeftElbow = "LeftLowerArm",
		LeftWrist = "LeftHand",
		RightShoulder = "RightUpperArm",
		RightElbow = "RightLowerArm",
		RightWrist = "RightHand",
		LeftHip = "LeftUpperLeg",
		LeftKnee = "LeftLowerLeg",
		LeftAnkle = "LeftFoot",
		RightHip = "RightUpperLeg",
		RightKnee = "RightLowerLeg",
		RightAnkle = "RightFoot",
	}
	local PARENT = {
		LowerTorso = "HumanoidRootPart",
		UpperTorso = "LowerTorso",
		Head = "UpperTorso",
		LeftUpperArm = "UpperTorso",
		LeftLowerArm = "LeftUpperArm",
		LeftHand = "LeftLowerArm",
		RightUpperArm = "UpperTorso",
		RightLowerArm = "RightUpperArm",
		RightHand = "RightLowerArm",
		LeftUpperLeg = "LowerTorso",
		LeftLowerLeg = "LeftUpperLeg",
		LeftFoot = "LeftLowerLeg",
		RightUpperLeg = "LowerTorso",
		RightLowerLeg = "RightUpperLeg",
		RightFoot = "RightLowerLeg",
	}

	test("Anim ids: every HeroAnim clip has a current export with the R15 Pose tree", function()
		local n, missing, stale, none = 0, {}, {}, 0
		for name, clip in HeroAnim.CLIPS do
			n += 1
			local row = index[name]
			local keyed = AnimTracks.keyed(clip, masks[name])
			if not row then
				table.insert(missing, name)
			elseif row.mask == "none" then
				none += 1
				check(#keyed == 0, name .. ": only a clip with nothing for a track to drive has no export")
			else
				check(row.mask == masks[name], name .. ": its export's mask is " .. masks[name])
				check(fs.isFile(DIR .. "/" .. row.file), name .. ": " .. tostring(row.file) .. " exists")
				local b = Bake.clip(HeroAnim, name, keyed)
				if Bake.signature(b) ~= row.sig then
					table.insert(stale, name)
				end
			end
		end
		check(
			#missing == 0,
			"clips with no export (run lune run art/anims/export.luau): " .. table.concat(missing, ", ")
		)
		check(
			#stale == 0,
			"exports older than their clip (re-export and upload): " .. table.concat(stale, ", ")
		)
		check(n > 600 and none <= 3, string.format("%d clips exported (%d with nothing to key)", n, none))
		-- a sample of files read back: KeyframeSequence, its loop, keyframe count, the Pose tree and the keyed joints
		local pin = nil
		for name in HeroAnim.CLIPS do
			if string.find(name, "@", 1, true) and (pin == nil or name < pin) then
				pin = name
			end
		end
		check(pin ~= nil, "a two-handed copy is among the clips")
		for _, name in
			{ "fly", "hover", "glide", "downed", "swim", "punch", "flinch", "revive", pin or "fly" }
		do
			local row = index[name]
			if row and row.file and fs.isFile(DIR .. "/" .. row.file) then
				local seq = roblox.deserializeModel(fs.readFile(DIR .. "/" .. row.file))[1]
				check(
					seq.ClassName == "KeyframeSequence" and seq.Name == name,
					name .. " is a KeyframeSequence"
				)
				check(seq.Loop == (HeroAnim.CLIPS[name].loop == true), name .. ": its loop matches the clip")
				local kfs = seq:GetChildren()
				check(#kfs == row.frames and #kfs >= 2, name .. ": a keyframe per baked frame")
				local last = 0
				for _, kf in kfs do
					last = math.max(last, kf.Time)
				end
				check(
					math.abs(last - HeroAnim.CLIPS[name].dur) < 1e-3,
					name .. ": the last keyframe is the clip's end"
				)
				local weighted = {}
				for _, pose in kfs[1]:GetDescendants() do
					local up = pose.Parent
					local want = PARENT[pose.Name]
					check(
						pose.ClassName == "Pose"
							and (if want then up.Name == want else up.ClassName == "Keyframe"),
						name .. ": " .. pose.Name .. " sits under its parent part"
					)
					if pose.Weight > 0 then
						weighted[pose.Name] = true
					end
				end
				for _, j in row.joints do
					check(weighted[PART[j]] == true, name .. ": " .. j .. " is keyed")
				end
				if row.mask == "upper" then
					check(
						not weighted.LowerTorso and not weighted.RightUpperLeg,
						name .. ": an upper track leaves legs and Root"
					)
				end
			else
				check(false, name .. " has an export file")
			end
		end
	end)

	test(
		"Anim ids: the polish keeps loops seamless, breathes held poses, keeps two-handed arms exact",
		function()
			for name, clip in HeroAnim.CLIPS do
				local keyed = AnimTracks.keyed(clip, masks[name])
				if #keyed > 0 then
					local b = Bake.clip(HeroAnim, name, keyed)
					local first, last = b.frames[1], b.frames[#b.frames]
					local locked = Bake.armsLocked(HeroAnim, name)
					for _, j in keyed do
						if clip.loop then
							for c = 1, 4 do
								check(
									math.abs(first.joints[j][c] - last.joints[j][c]) < 1e-6,
									name .. ": " .. j .. " loops without a seam"
								)
							end
						end
						for _, f in b.frames do
							-- the weapon pass samples the code clip through its time warp (f.src): every frame is still the
							-- code pose at some moment, so a two-handed copy's solved arms stay exact
							local code = HeroAnim.sampleKeys(clip.joints[j], f.src or f.t, b.dur, clip.loop)
							if locked and j ~= "Waist" and j ~= "Neck" then
								check(
									math.abs(code[1] - f.joints[j][1]) < 1e-6
										and math.abs(code[3] - f.joints[j][3]) < 1e-6,
									name .. ": " .. j .. " keeps its solved two-handed pose"
								)
							end
							check(f.joints[j][4] == code[4], name .. ": the height offset is never polished")
						end
					end
				end
			end
			-- a held pose breathes: the guard's chest (one key) moves in its baked track
			for _, name in { "guard", "hover", "carry" } do
				local clip = HeroAnim.CLIPS[name]
				if clip and clip.joints.Waist and #clip.joints.Waist == 1 and clip.dur >= 0.5 then
					local b = Bake.clip(HeroAnim, name, AnimTracks.keyed(clip, masks[name]))
					local lo, hi = math.huge, -math.huge
					for _, f in b.frames do
						lo = math.min(lo, f.joints.Waist[1])
						hi = math.max(hi, f.joints.Waist[1])
					end
					check(hi - lo > 0.5, name .. ": its held chest breathes in the track")
				end
			end
			-- a punch gets anticipation: the shoulder dips the other way before it swings out (vs the code curve)
			local b = Bake.clip(HeroAnim, "punch", AnimTracks.keyed(HeroAnim.CLIPS.punch, "upper"))
			local differs = false
			for _, f in b.frames do
				local code = HeroAnim.sampleKeys(HeroAnim.CLIPS.punch.joints.RightShoulder, f.t, b.dur, false)
				if math.abs(code[1] - f.joints.RightShoulder[1]) > 0.5 then
					differs = true
				end
			end
			check(differs, "the punch's track is polished, not a copy of the code keys")
		end
	)

	test("Anim ids: Config.AnimIds is valid and in step with the uploads", function()
		local ids = Config.AnimIds and Config.AnimIds.ids
		check(type(ids) == "table", "Config.AnimIds.ids is a table")
		local seen = {}
		local n = 0
		for name, id in ids or {} do
			n += 1
			check(HeroAnim.CLIPS[name] ~= nil, name .. " is a HeroAnim clip")
			check(type(id) == "number" and id > 0 and id == math.floor(id), name .. ": a whole positive id")
			check(not seen[id], name .. ": its id is not shared")
			seen[id] = true
			local row = index[name]
			check(row ~= nil and row.mask ~= "none", name .. ": an uploaded clip has an export")
		end
		if fs.isFile("art/anims/ids.json") then
			local up = serde.decode("json", fs.readFile("art/anims/ids.json"))
			for name, row in up do
				check(ids[name] == row.id, name .. ": AnimIds matches art/anims/ids.json")
				local ex = index[name]
				check(
					ex ~= nil and ex.sig == row.sig,
					name .. ": its upload is the current bake (re-run upload.py)"
				)
			end
		end
		check(AnimTracks.any(ids) == (n > 0), "AnimTracks.any sees the ids")
		local byId = AnimTracks.byId(ids)
		for name, id in ids or {} do
			check(byId[id] == name, name .. ": its replicated track is told back by id")
		end
	end)

	test("Anim ids: the fallback keeps the code pose", function()
		local ids = { fly = 123, punch = 456, hover = 0, ["slash@hilt"] = 789 }
		check(AnimTracks.use(ids, masks, "mode", "fly") == 123, "a mode clip with an id plays its track")
		check(AnimTracks.use(ids, masks, "action", "punch") == 456, "an action with an id plays its track")
		check(
			AnimTracks.use(ids, masks, "action", "slash@hilt") == 789,
			"a two-handed copy is an upper track"
		)
		check(AnimTracks.use(ids, masks, "mode", "hover") == 0, "id 0 keeps the code pose")
		check(AnimTracks.use(ids, masks, "mode", "glide") == 0, "no id keeps the code pose")
		check(AnimTracks.use(ids, masks, "mode", "punch") == 0, "an upper track never plays as a mode pose")
		check(AnimTracks.use(ids, masks, "action", "fly") == 0, "a full-body track never plays as an action")
		check(AnimTracks.use(nil, masks, "mode", "fly") == 0, "no ids at all: code poses")
		check(
			AnimTracks.use({ fly = 1.5 } :: any, masks, "mode", "fly") == 0,
			"a broken id keeps the code pose"
		)
		check(
			AnimTracks.parseId("rbxassetid://106233729425237") == 106233729425237,
			"ids parse from rbxassetid"
		)
		check(AnimTracks.parseId("http://www.roblox.com/asset/?id=42") == 42, "and from asset urls")
		check(AnimTracks.parseId(nil) == 0, "and nil is 0")
		for _, m in
			{
				"fly",
				"hover",
				"glide",
				"dash",
				"wallrun",
				"swing",
				"swim",
				"water",
				"ride",
				"downed",
				"giveUp",
			}
		do
			check(masks[m] == "full", m .. " is a full-body mode track")
		end
		for _, m in
			{ "punch", "flinch", "revive", "guard", "takeoff", "landHard", "slash", "blast2", "windup" }
		do
			check(masks[m] == "upper", m .. " is an upper-body track")
		end
		-- HeroAnimator: tracks only through the Animator, a layer skipped only while its track has loaded, the code
		-- poses still written
		local src = fs.readFile("src/client/Controllers/HeroAnimator.luau")
		for _, needle in
			{
				"AnimTracks.use(ANIM_IDS, MASKS, layer, clip)",
				"LoadAnimation(anim)",
				"t.Length > 0",
				"GetPlayingAnimationTracks()",
				"motor.Transform = out",
				"HeroAnim.sample(r.modeTo",
				"out:Lerp(toCFrame(ac), wAct * lw)",
				"if not TRACKS_ON or p ~= player or not clip then",
			}
		do
			check(string.find(src, needle, 1, true) ~= nil, "HeroAnimator has " .. needle)
		end
	end)
end
