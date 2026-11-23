-- The joints pass (2026-11-23, Everything Left 210): the bosses' living joints (Shared.BossRig over Shared.BossPose, run
-- by Fx.BossAnim): chains that curve and lag with follow-through, weight shifts on steps, anticipation and recoil,
-- hits that bend the part they land on, the defeat folding link by link, breathing, and the preset budget.
-- ONLY="Boss rig" runs these. Called from tests/run.luau.

return function(T: any)
	local test, check, Config = T.test, T.check, T.Config
	local fs = require("@lune/fs")
	local BossPose = require("../src/shared/BossPose")
	local BossRig = require("../src/shared/BossRig")
	local B, A = Config.Boss, Config.BossArt
	local RIG = Config.Cinema.boss.rig

	local function rigOf(id: string): { [string]: boolean }
		local out = {}
		for _, r in A[id].rig do
			out[r.name] = true
		end
		return out
	end

	local function newState(id: string, preset: string?): any
		return BossRig.new(id, A[id].rig, nil, RIG[preset or "high"])
	end

	local function ctx(t: number, extra: { [string]: any }?): any
		local c = { t = t, phase = 1, busy = false, walkW = 0, walkU = 0 }
		for k, v in extra or {} do
			c[k] = v
		end
		return c
	end

	local function finite(x: number): boolean
		return x == x and x < math.huge and x > -math.huge
	end

	test("Boss rig: every boss has living joints that match its rig", function()
		for id in B.bosses do
			local p = BossRig.PROFILES[id]
			check(p ~= nil, id .. " has a joint profile")
			if not p then
				continue
			end
			local rig = rigOf(id)
			local spin = (BossPose.SETS[id] and BossPose.SETS[id].spin) or {}
			local seen = {}
			for _, ch in p.chains do
				check(#ch.links >= 1, id .. " " .. ch.name .. " has links")
				for i, seg in ch.links do
					check(rig[seg] == true, id .. " " .. ch.name .. ": " .. seg .. " is a rig segment")
					check(spin[seg] == nil, id .. " " .. ch.name .. ": " .. seg .. " only spins, never bends")
					check(not seen[seg], id .. ": " .. seg .. " is in one chain")
					seen[seg] = true
					if i > 1 then
						-- a chain runs down the rig: each link's parent is the link before it
						local parent
						for _, r in A[id].rig do
							if r.name == seg then
								parent = r.parent
							end
						end
						check(
							parent == ch.links[i - 1],
							id .. " " .. ch.name .. ": " .. seg .. " hangs off the last link"
						)
					end
				end
				check(ch.k > 0 and ch.damp > 0 and ch.damp < 1.2, id .. " " .. ch.name .. " is a sane spring")
				check(ch.max > 0 and ch.max <= 15, id .. " " .. ch.name .. " lags a few degrees at most")
				if ch.spread then
					local sum = 0
					for _, w in ch.spread do
						check(w > 0, id .. " " .. ch.name .. " spreads forward")
						sum += w
					end
					check(
						math.abs(sum - 1) < 1e-6,
						id .. " " .. ch.name .. "'s curve keeps the clip's whole turn"
					)
					check(#ch.spread <= #ch.links, id .. " " .. ch.name .. " spreads over its links")
				end
				if ch.wave then
					check(math.abs(ch.wave.amp) <= 6, id .. " " .. ch.name .. "'s idle wave is gentle")
					check(
						ch.wave.axis >= 1 and ch.wave.axis <= 3,
						id .. " " .. ch.name .. "'s wave turns an axis"
					)
				end
				check(
					ch.fold ~= nil and #ch.fold <= #ch.links,
					id .. " " .. ch.name .. " folds in the defeat"
				)
			end
			for seg in p.still or {} do
				check(spin[seg] ~= nil, id .. ": still " .. seg .. " is spinning machinery")
			end
			for seg in p.recoil do
				check(rig[seg] == true, id .. ": recoil on " .. seg .. " is a segment")
			end
			check(p.solo.max <= 8, id .. "'s other segments bend only a little")
			check(
				p.windup.crouch > 0 and p.windup.rise > 0,
				id .. " sinks into a wind-up and rises to strike"
			)
		end
		-- the meshes are split so the long ones bend as chains (art/blender/bosses.py MAW_TAIL, LEV_NECK)
		local tail, neck = 0, 0
		for _, ch in BossRig.PROFILES.LumenMaw.chains do
			if ch.name == "tail" then
				tail = #ch.links
			end
		end
		for _, ch in BossRig.PROFILES.LeviathanEngine.chains do
			if ch.name == "neck" then
				neck = #ch.links
			end
		end
		check(tail >= 5, "the Maw's tail is a chain of " .. tail .. " links")
		check(neck >= 4, "the Leviathan's neck is a chain of " .. neck .. " links")
		for _, seg in { "Tail2", "Tail3", "Tail4", "Tail5" } do
			local found = false
			for _, row in A.LumenMaw.pieces do
				found = found or row.seg == seg
			end
			check(found, "the Maw has a " .. seg .. " mesh")
		end
		for _, seg in { "Neck2", "Neck3", "Neck4" } do
			local found = false
			for _, row in A.LeviathanEngine.pieces do
				found = found or row.seg == seg
			end
			check(found, "the Leviathan has a " .. seg .. " mesh")
		end
	end)

	test("Boss rig: a clip's turn curves down a chain", function()
		local st = newState("LeviathanEngine")
		local pose
		for i = 1, 180 do
			pose = { Neck = { -40, 10, 0, 0, 0, 0 } }
			BossRig.apply(st, pose, 1 / 60, ctx(i / 60, { busy = true }))
		end
		check(
			math.abs(pose.Neck[1]) < 40 and pose.Neck2 ~= nil and pose.Neck4 ~= nil,
			"the neck turn is shared"
		)
		local sum = pose.Neck[1] + pose.Neck2[1] + pose.Neck3[1] + pose.Neck4[1]
		check(math.abs(sum + 40) < 6, string.format("the S curve keeps the whole turn (%.1f of -40)", sum))
		check(pose.Neck2[1] < 0 and pose.Neck4[1] < 0, "every link bends the same way")
		local maw = newState("LumenMaw")
		local mp
		for i = 1, 180 do
			mp = { Tail = { 20, 0, 0, 0, 0, 0 } }
			BossRig.apply(maw, mp, 1 / 60, ctx(i / 60, { busy = true }))
		end
		check(mp.Tail5 ~= nil and mp.Tail5[1] > 0, "the Maw's tail curls to the tip")
	end)

	test("Boss rig: follow-through: links lag, overshoot and settle", function()
		local st = newState("RustjawPrime")
		local dt = 1 / 60
		-- the upper arm swings 60 degrees fast, then holds: the forearm lags behind it, carries past, then settles
		local minOff, maxOff = 0, 0
		for i = 1, 240 do
			local turn = math.min(i / 12, 1) * 60
			local pose = { ArmR = { turn, 0, 0, 0, 0, 0 } }
			BossRig.apply(st, pose, dt, ctx(i * dt, { busy = true }))
			local off = (pose.ForeR and pose.ForeR[1]) or 0
			minOff = math.min(minOff, off)
			maxOff = math.max(maxOff, off)
			check(finite(off), "finite")
		end
		check(minOff < -2, string.format("the forearm lags the swing (%.1f)", minOff))
		check(maxOff > 0.3, string.format("then carries through past it (%.1f)", maxOff))
		local sp = st.springs.ForeR
		check(math.abs(sp.s[1] - sp.d[1]) < 0.3, "and settles")
		-- a slow 8 Hz far update stays stable and inside the limit
		local far = newState("LumenMaw", "low")
		for i = 1, 80 do
			local pose = {
				Tail = { 30 * math.sin(i), 40 * math.cos(i * 0.7), 0, 0, 0, 0 },
				Body = { 0, 0, 0, 0, 0, 0 },
			}
			BossRig.apply(far, pose, 1 / 8, ctx(i / 8, { busy = true }))
			for seg, sp2 in far.springs do
				for k = 1, 3 do
					local o = sp2.s[k] - sp2.d[k]
					check(finite(o), seg .. " stays finite at 8 Hz")
					check(math.abs(o) <= sp2.max * 1.5 + 1e-6, seg .. " stays near its target at 8 Hz")
				end
			end
		end
	end)

	test("Boss rig: weight shifts on steps, sinks into wind-ups and recoils at the strike", function()
		local p = BossRig.PROFILES.RustjawPrime
		local roll, shift, dip = BossRig.weight(p, 0.25, 1)
		check(roll > 0 and shift < 0, "on the left plant it rolls and shifts onto the left leg")
		local roll2, shift2 = BossRig.weight(p, 0.75, 1)
		check(roll2 < 0 and shift2 > 0, "and onto the right on the right plant")
		local _, _, dip0 = BossRig.weight(p, 0, 1)
		check(dip0 < dip and dip0 < 0, "it dips at each footfall")
		local r0, s0, d0, c0 = BossRig.weight(p, 0.3, 0)
		check(r0 == 0 and s0 == 0 and d0 == 0 and c0 == 0, "no shift standing still")
		local sinkPeak, leanPeak = BossRig.anticipation(p, 0.6, 0.6, nil)
		local sinkHit = BossRig.anticipation(p, 1, 0.6, nil)
		local sinkEnd = BossRig.anticipation(p, nil, nil, 1)
		check(sinkPeak < 0 and leanPeak > 0, "it sinks and leans back into the anticipation peak")
		check(sinkHit > 0, "it rises into the strike")
		check(math.abs(sinkEnd) < 1e-6, "and settles after the recover")
		local st = newState("RustjawPrime")
		BossRig.recoil(st, 1)
		local v = st.springs.Body.v[1]
		BossRig.recoil(st, 1)
		check(v ~= 0 and st.springs.Body.v[1] == v, "the recoil kicks once a strike")
		BossRig.ready(st)
		BossRig.recoil(st, 1)
		check(st.springs.Body.v[1] ~= v, "and again for the next attack")
		-- every attack of every boss has an anticipation peak inside its wind-up
		for id, def in B.bosses do
			for _, atk in def.attacks do
				local tm = BossPose.timing(id, atk.id, 2)
				if tm then
					check(
						tm.peak > 0 and tm.peak <= tm.hit,
						id .. " " .. atk.id .. " has an anticipation peak"
					)
				end
			end
		end
	end)

	test("Boss rig: hits bend the part they land on", function()
		local st = newState("LumenMaw")
		-- a push from the left on the tail's tip bends it right (about +y, lever back along +z)
		local tip = A.LumenMaw.rig[#A.LumenMaw.rig].pivot
		local seg = BossRig.hit(st, { tip[1], tip[2], tip[3] + 2 }, { 1, 0, 0 }, 1, RIG.hitGap)
		check(
			seg ~= nil and string.sub(seg, 1, 4) == "Tail",
			"a hit on the tail bends the tail (" .. tostring(seg) .. ")"
		)
		local sp = st.springs[seg :: string]
		check(sp.v[2] > 0, "it turns away from the blow")
		check(
			BossRig.hit(st, { tip[1], tip[2], tip[3] + 2 }, { 1, 0, 0 }, 1, RIG.hitGap) == nil,
			"not twice at once"
		)
		-- the parent link and the body feel a share
		check(st.springs.Tail.v[2] > 0 or st.springs.Tail4.v[2] > 0, "the chain above it feels the hit")
		-- the bend springs back to rest: after a few seconds it moves just like a boss never hit
		local calm = newState("LumenMaw")
		for i = 1, 300 do
			BossRig.apply(st, {}, 1 / 60, ctx(i / 60))
			BossRig.apply(calm, {}, 1 / 60, ctx(i / 60))
		end
		for name, s in st.springs do
			local c = calm.springs[name]
			check(
				math.abs((s.s[2] - s.d[2]) - (c.s[2] - c.d[2])) < 0.5,
				name .. " springs back after the hit"
			)
		end
		-- Rustjaw's head hit bends the head (its centre is where the head's pieces are)
		local r = BossRig.new("RustjawPrime", A.RustjawPrime.rig, { Head = { 0, 98, -2 } }, RIG.high)
		check(
			BossRig.hit(r :: any, { 0, 99, -6 }, { 0, 0, 1 }, RIG.hit) == "Head",
			"a hit on the face bends the head"
		)
	end)

	test("Boss rig: the defeat folds link by link and breath leads the chains", function()
		local p = BossRig.PROFILES.LeviathanEngine
		check(BossRig.foldAt(p, 1, 0.05) > BossRig.foldAt(p, 3, 0.05), "the base folds first")
		check(math.abs(BossRig.foldAt(p, 3, 6) - 1) < 0.02, "every link settles folded")
		local st = newState("LeviathanEngine")
		local pose = {}
		BossRig.apply(st, pose, 1 / 60, ctx(0, { deadT = 3 }))
		check(pose.Neck3 ~= nil and pose.Neck3[1] < 0, "the neck slumps")
		local swellA = BossRig.breath(p, 0.25 / p.breath.rate, 1)
		local swell3 = BossRig.breath(p, 0.25 / p.breath.rate, 3)
		check(swellA > 0 and swell3 > swellA, "it breathes, deeper in phase 3")
	end)

	test("Boss rig: phones run fewer chain links (the preset budget)", function()
		for _, name in Config.Presets.order do
			check(RIG[name] ~= nil, "a joint budget for " .. name)
		end
		check(RIG.low.links < RIG.high.links and RIG.low.springs < RIG.high.springs, "low runs fewer links")
		check(RIG.low.step >= RIG.high.step, "and steps them less often")
		for id in BossRig.PROFILES do
			local lo, hi = newState(id, "low"), newState(id, "high")
			check(BossRig.springCount(lo) <= RIG.low.springs, id .. " fits the low budget")
			check(BossRig.springCount(lo) <= BossRig.springCount(hi), id .. ": low runs no more than high")
			for _, ch in lo.profile.chains do
				for i, seg in ch.links do
					if i > RIG.low.links and lo.springs[seg] then
						check(not lo.springs[seg].sim, id .. ": " .. seg .. " follows rigidly on low")
					end
				end
			end
			-- switching presets keeps it sane
			BossRig.setBudget(hi, RIG.low)
			check(BossRig.springCount(hi) == BossRig.springCount(lo), id .. " drops to the low budget live")
		end
		local maw = newState("LumenMaw", "low")
		check(
			BossRig.springCount(maw) < BossRig.springCount(newState("LumenMaw", "high")),
			"the Maw's tail is cut on low"
		)
	end)

	test("Boss rig: the client wires it in and keeps the rules", function()
		local rig = fs.readFile("src/shared/BossRig.luau")
		local anim = fs.readFile("src/client/Fx/BossAnim.luau")
		local wf = fs.readFile("src/client/Fx/WorldFx.luau")
		local bf = fs.readFile("src/client/Fx/BossFightFx.luau")
		local cc = fs.readFile("src/client/Controllers/CombatClient.luau")
		local py = fs.readFile("art/blender/bosses.py")
		for _, word in { "game:", "Instance.", "Vector3", "CFrame", "workspace" } do
			check(string.find(rig, word, 1, true) == nil, "BossRig is pure (" .. word .. ")")
		end
		check(string.find(rig, "PLACEHOLDER ANIMATION", 1, true) ~= nil, "the code motion is labelled")
		check(string.find(anim, "BossRig.apply", 1, true) ~= nil, "BossAnim layers the joints every pose")
		check(string.find(anim, "Config.Cinema.boss.rig", 1, true) ~= nil, "on the preset's budget")
		check(string.find(anim, "BossRig.setBudget", 1, true) ~= nil, "and follows a preset change")
		check(
			string.find(wf, "function WorldFx.bossHit", 1, true) ~= nil,
			"WorldFx takes hits on the drawn boss"
		)
		check(
			string.find(bf, "CombatClient.bossImpact = bossImpact", 1, true) ~= nil,
			"BossFightFx hooks the hits"
		)
		check(
			string.find(cc, "CombatClient.bossImpact(", 1, true) ~= nil,
			"CombatClient reports hits on a boss"
		)
		check(
			string.find(py, "MAW_TAIL", 1, true) ~= nil and string.find(py, "LEV_NECK", 1, true) ~= nil,
			"the Blender script splits the tail and neck into links"
		)
		-- draw only: nothing about the joints reaches the server, and BossSim never depends on it
		check(string.find(rig, "Net.", 1, true) == nil, "draw only")
		check(
			string.find(fs.readFile("src/shared/BossSim.luau"), "BossRig", 1, true) == nil,
			"BossSim is unchanged"
		)
		check(
			string.find(anim, "Config.Boss.schedule", 1, true) == nil,
			"no live schedule read on the device"
		)
	end)
end
