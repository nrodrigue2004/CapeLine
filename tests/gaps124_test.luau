-- gaps124 (nate 2026-12-18, the prologue's jump QTE: "he wasnt jumping onto the proper locations", "like he was going
-- through buildings"): every jump lands on the real roof and its arc clears the real city. ONLY="Gaps124"
local fs = require("@lune/fs")

return function(env: any)
	local test, check, Config = env.test, env.check, env.Config
	local PrologueCine = require("../src/shared/PrologueCine")
	local P = Config.Story.opening.qte.path

	-- a toy city: boxes { x0, x1, z0, z1, top } on flat ground at 0
	local function city(boxes: { { number } })
		local function topAt(x: number, z: number): number
			local best = 0
			for _, b in boxes do
				if x >= b[1] and x <= b[2] and z >= b[3] and z <= b[4] then
					best = math.max(best, b[5])
				end
			end
			return best
		end
		local function probe(x: number, _y: number, z: number): number?
			return topAt(x, z)
		end
		local function blocked(a: { number }, b: { number }): boolean
			for i = 0, 20 do
				local f = i / 20
				local x, y, z = a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f
				if y < topAt(x, z) - 0.01 then
					return true
				end
			end
			return false
		end
		return probe, blocked
	end

	test("Gaps124 prologue jump: the landing is the real roof, stepping round a hut", function()
		-- the route says a roof at 40; the built roof is 41.5, with a 6-stud hut on its middle
		local probe = city({ { -10, 10, -10, 10, 41.5 }, { -2, 2, -2, 2, 47.5 } })
		local spot = PrologueCine.landSpot(P, { 0, 40, 0 }, probe)
		check(math.abs(spot[2] - 41.5) < 1e-6, "lands on the real roof height: " .. spot[2])
		check(math.abs(spot[1]) > 2 or math.abs(spot[3]) > 2, "beside the hut, not inside or on it")
		local plain = PrologueCine.landSpot(P, { 0, 40, 0 }, city({ { -10, 10, -10, 10, 39 } }))
		check(
			plain[1] == 0 and plain[3] == 0 and plain[2] == 39,
			"a clean roof: its own spot, its real height"
		)
		local none = PrologueCine.landSpot(P, { 0, 40, 0 }, function()
			return nil
		end)
		check(none[1] == 0 and none[2] == 40 and none[3] == 0, "no city found: the route's point")
	end)

	test("Gaps124 prologue jump: an arc over a taller building between the roofs is lifted clear", function()
		-- roof A (top 30) at x -20, roof B (top 30) at x 20, a 44-stud tower between them at x -4 to 4
		local _, blocked = city({ { -26, -14, -6, 6, 30 }, { 14, 26, -6, 6, 30 }, { -4, 4, -20, 20, 44 } })
		local h, clear = PrologueCine.clearArc(P, { -20, 30, 0 }, { 20, 30, 0 }, 6, 3, blocked, 0.08)
		check(clear, "a clear arc found")
		check(h > 6, "lifted from 6 to " .. h)
		local peak = PrologueCine.arcAt({ -20, 30, 0 }, { 20, 30, 0 }, h, 0.5)
		check(peak[2] + 3 >= 44, "the body passes over the tower")
		local h0, c0 = PrologueCine.clearArc(P, { -20, 30, 0 }, { 20, 30, 0 }, 6, 3, function()
			return false
		end)
		check(h0 == 6 and c0, "an open hop keeps its height")
		local hx, cx = PrologueCine.clearArc(P, { 0, 0, 0 }, { 10, 0, 0 }, 4, 3, function()
			return true
		end)
		check(not cx and hx - 4 <= P.raiseMax, "a wall it cannot clear stops at raiseMax")
	end)

	test("Gaps124 prologue jump: the device uses the real city for every arc", function()
		local q = fs.readFile("src/client/Fx/PrologueQte.luau")
		for _, needle in
			{
				"PrologueCine.landSpot(P, to, probe)",
				"PrologueCine.clearArc(P, here, to, height, up",
				"ledgeOnWall(here, to, up)",
				"settle(m.seg, m.to)",
				"MoveController.travel(at, time, true)",
				"PrologueFx.slowLeap(time)",
			}
		do
			check(string.find(q, needle, 1, true) ~= nil, "PrologueQte: " .. needle)
		end
		-- the QTE prompt is back to how it was (nate: "put it back to how it was")
		local hud = fs.readFile("src/client/Ui/QteHud.luau")
		check(string.find(hud, 'Name = "Ring"', 1, true) == nil, "the old prompt plate")
	end)
	test(
		"Audit: the headless audit finds nothing Critical or High (tests/audit.luau, notes/Audit Report.md)",
		function()
			local Audit = require("./audit")
			local findings, counts = Audit.run(Config)
			local bad = {}
			for _, f in findings do
				if f.sev == "Critical" or f.sev == "High" then
					table.insert(bad, f.sev .. " " .. f.area .. ": " .. f.what .. " (" .. f.where .. ")")
				end
			end
			check(#bad == 0, #bad .. " Critical or High: " .. table.concat(bad, " | "))
			check((counts["prologue moves"] or 0) >= 500, "the prologue's moves were checked")
			check(
				(counts["side quest sites placed"] or 0) >= 400,
				"every side quest site was placed on 5 cities"
			)
			check((counts["robot names checked"] or 0) >= 500, "every named robot was checked")
			local dev = fs.readFile("src/server/Services/DevService.luau")
			check(
				string.find(dev, "autotest = function", 1, true) ~= nil,
				"the Dev panel's AUTO-TEST ALL command"
			)
			local panel = fs.readFile("src/client/Ui/DevPanel.luau")
			check(string.find(panel, '"AUTO-TEST ALL"', 1, true) ~= nil, "the AUTO-TEST ALL button")
		end
	)
end
