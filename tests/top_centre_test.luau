-- The top centre (Lane B polish pass, EL 894-899, nate 2026-11-23: "right now i have the hiddne pop up, the daily
-- popup, and the mission popup all overlappng", "its open hit it now", my weapon mastery level, and the mission
-- popup all overolapping"): headless (tests/uisim.luau, with a built place) at two PC sizes, a phone and a tablet,
-- a mission's tracker, the stealth meter, a guide line and a news toast all at once: none sits on another, all on
-- screen, and on a phone with no room left the toast waits instead of going down onto the buttons. Called from
-- tests/run.luau with placePath. ONLY="Top centre" runs just these.

local DEVICES = {
	{ name = "PC 1366", w = 1366, h = 768, top = 58, left = 0, right = 0, bottom = 0, touch = false },
	{ name = "PC 1920", w = 1920, h = 1080, top = 58, left = 0, right = 0, bottom = 0, touch = false },
	{ name = "iPhone 14", w = 844, h = 390, top = 58, left = 47, right = 47, bottom = 0, touch = true },
	{ name = "iPhone SE", w = 667, h = 375, top = 58, left = 0, right = 0, bottom = 0, touch = true },
	{ name = "iPad", w = 1024, h = 768, top = 58, left = 0, right = 0, bottom = 0, touch = true },
}

local function overlaps(a: any, b: any): boolean
	return a.x < b.x + b.w - 1 and b.x < a.x + a.w - 1 and a.y < b.y + b.h - 1 and b.y < a.y + a.h - 1
end

return function(ctx: { [string]: any })
	local test, check, Config = ctx.test, ctx.check, ctx.Config
	local placePath = ctx.placePath
	test(
		"Top centre: the mission box, stealth meter, guide line and toasts never sit on each other",
		function()
			if not placePath then
				return
			end
			local fs = require("@lune/fs")
			local roblox = require("@lune/roblox")
			local UiSim = require("./uisim")
			local trees = UiSim.load(roblox.deserializePlace(fs.readFile(placePath)))
			for _, d in DEVICES do
				local sim = UiSim.new(trees, d)
				sim.fakeClock = true -- the guide line is timed on os.clock: a busy machine must not run it out
				sim:run("Input", sim:require("Client.Controllers.InputController").init)
				local M = {}
				for _, m in { "Hud", "StoryHud", "Toasts", "StealthHud", "GuideHud", "DailyHud" } do
					M[m] = sim:require("Client.Ui." .. m)
					sim:run(m, M[m].init)
				end
				local pg = sim.playerGui
				local meter = pg:FindFirstChild("Stealth"):FindFirstChild("StealthMeter", true)
				sim:run("show", function()
					sim:require("Client.Controllers.StoryClient").mission = {
						num = 3,
						step = 2,
						kind = "fight",
						text = "Drive the sentries off",
						have = 1,
						need = 5,
						side = "hero",
					}
					meter.Visible = true
					sim:require("Client.State").Toast
						:Fire({ id = "note", calm = true, text = "BLADE MASTERY 2" })
				end)
				for _ = 1, 10 do
					sim:renderFrame(1 / 30)
				end
				sim:run("say", function()
					M.GuideHud.say(
						"patch",
						"Hit the sentries before they reach the deckhands!",
						{ cut = true }
					)
				end)
				sim:advance(0.3)
				for _ = 1, 5 do
					sim:renderFrame(1 / 30)
				end
				local stack = pg:FindFirstChild("Toasts"):FindFirstChild("Stack")
				local got = {}
				local seen = {}
				for _, b in sim:boxes() do
					local n = b.inst.Name
					local top = n == "Mission" or n == "Guide" or n == "StealthMeter"
					if top or (b.inst._parent == stack and n ~= "More") then
						local tag = if top then n else "toast"
						seen[tag] = true
						table.insert(got, { tag = tag, x = b.x, y = b.y, w = b.w, h = b.h })
						check(
							b.x >= -1 and b.y >= -1 and b.x + b.w <= d.w + 1 and b.y + b.h <= d.h + 1,
							d.name .. ": " .. tag .. " on screen"
						)
					end
				end
				check(
					seen.Mission and seen.StealthMeter and seen.Guide,
					d.name .. ": the mission box, meter and line show"
				)
				for i = 1, #got do
					for j = i + 1, #got do
						local a, b = got[i], got[j]
						check(
							not overlaps(a, b),
							string.format(
								"%s: %s (%d,%d %dx%d) clear of %s (%d,%d %dx%d)",
								d.name,
								a.tag,
								a.x,
								a.y,
								a.w,
								a.h,
								b.tag,
								b.x,
								b.y,
								b.w,
								b.h
							)
						)
					end
				end
				if not d.touch then
					check(seen.toast, d.name .. ": a PC has room for the toast under them")
				end
			end
		end
	)
end
