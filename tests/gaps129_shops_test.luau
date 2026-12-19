-- gaps129 (nate 2026-12-19: "The shops arent showing the previews for anything"): every shop now shows what you would
-- buy on your hero. The checks boot the WHOLE client from the built place (tests/uisim.luau, as fix_respawn_test does),
-- open each shop and hover each item through its real signals, then read what the preview's viewport holds:
-- * the Robux shop: a pack's pieces on the body, a weapon in the hand, an effect colour as a charged orb, an emote or
--   landing pose on the joints, a travel style's trail behind a leaning hero; it builds with no character in the
--   world (the main menu, between respawns), which the old copy of the live character could not;
-- * Gizmo's bench: a pane above the rows wears the hovered or picked style; the first tap picks, the second buys;
-- * the Weapon Rack: a pane holds your hero with the hovered weapon;
-- * the Hero Pass: a pane wears a hovered reward or travel style.
-- PC and phone. ONLY="Gaps129 shops"
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3

return function(env: any)
	local test, check = env.test, env.check
	local placePath: string? = env.placePath
	if not placePath or not fs.isFile(placePath) then
		test("Gaps129 shops: the place checks (needs the built place)", function()
			check(false, "run with build/Capeline.rbxl")
		end)
		return
	end
	local place = roblox.deserializePlace(fs.readFile(placePath :: string))
	local UiSim = require("./uisim")
	local RR = require("../src/config/RobloxRig")

	local function boot(dev: any, withChar: boolean): any
		local trees = UiSim.load(place)
		local sim = UiSim.new(trees, dev)
		if withChar then
			local new = UiSim.newInstance
			local char = new("Model")
			char.Name = "Tester"
			local root = new("Part")
			root.Name = "HumanoidRootPart"
			root.CFrame = CFrame.new(0, 3, 10)
			root.Parent = char
			for name, p in RR.parts do
				local part = new("MeshPart")
				part.Name = name
				part.Size = Vector3.new(p.size[1], p.size[2], p.size[3])
				part.CFrame = CFrame.new(p.centre[1], p.centre[2], p.centre[3])
				part.Parent = char
			end
			local hum = new("Humanoid")
			hum.Name = "Humanoid"
			hum.Parent = char
			char.PrimaryPart = root
			char.Parent = sim.workspace
			sim.player.Character = char
		end
		local client = trees.StarterPlayer:FindFirstChild("StarterPlayerScripts"):FindFirstChild("Client")
		local cenv = sim:_env(client)
		cenv.os = os
		local co =
			coroutine.create(luau.load(client._props.Source, { debugName = "Client", environment = cenv }))
		local ok, err = coroutine.resume(co)
		check(ok, "the client boots: " .. tostring(err))
		return sim
	end
	local function frames(sim: any, n: number)
		for _ = 1, n do
			sim:run("frame", function()
				local RS = sim.service("RunService")
				RS.RenderStepped:Fire(1 / 30)
				RS.Heartbeat:Fire(1 / 30)
			end)
			sim:advance(1 / 30)
		end
	end
	local function viewportIn(gui: any): any
		for _, d in gui:GetDescendants() do
			if d.ClassName == "ViewportFrame" then
				return d
			end
		end
		return nil
	end
	-- what the preview holds: the hero, its parts, its extras folder, any posed joint, any weapon part
	local function read(vp: any): { [string]: any }
		local wm = vp and vp:FindFirstChildOfClass("WorldModel")
		local hero = wm and wm:FindFirstChild("PreviewHero")
		local out = { hero = hero, parts = 0, extras = 0, posed = false, weapon = 0, gear = 0 }
		if not hero then
			return out
		end
		for _, d in hero:GetDescendants() do
			if d:IsA("BasePart") then
				out.parts += 1
			elseif d.ClassName == "Motor6D" and d.Transform ~= CFrame.identity then
				out.posed = true
			end
		end
		local ex = hero:FindFirstChild("PreviewExtra")
		out.extras = if ex then #ex:GetChildren() else 0
		local gl = hero:FindFirstChild("GearLook")
		if gl then
			for _, d in gl:GetDescendants() do
				if d:IsA("BasePart") then
					out.gear += 1
				end
			end
		end
		for _, d in hero:GetDescendants() do
			if d:IsA("BasePart") and string.find(string.lower(d.Name), "weapon") then
				out.weapon += 1
			end
		end
		return out
	end
	local function hover(sim: any, g: any)
		sim:run("hover", function()
			g._signals.MouseEnter:Fire()
		end)
	end
	-- the item cards of the open shop tab: frames that answer a mouse over
	local function cards(gui: any): { any }
		local out = {}
		for _, d in gui:GetDescendants() do
			if
				d.ClassName == "Frame"
				and d._signals
				and d._signals.MouseEnter
				and #d._signals.MouseEnter.handlers > 0
				and d.Visible
			then
				table.insert(out, d)
			end
		end
		return out
	end

	local DEVICES = {
		{ name = "PC", w = 1920, h = 1080, top = 36, left = 0, right = 0, bottom = 0 },
		{ name = "Phone", w = 844, h = 390, top = 36, left = 44, right = 44, bottom = 21, touch = true },
	}

	for _, dev in DEVICES do
		test("Gaps129 shops: every Robux shop item shows on the hero (" .. dev.name .. ")", function()
			local sim = boot(dev, true)
			frames(sim, 5)
			local Config = sim:require("Config")
			local ShopRules = sim:require("Shared.ShopRules")
			local Shop = sim:require("Client.Ui.ShopHud")
			local gui = sim.playerGui:FindFirstChild("Shop")
			Shop.open("packs")
			frames(sim, 3)
			local vp = viewportIn(gui)
			check(vp ~= nil, "the shop has a preview")
			local plain = read(vp)
			check(plain.hero ~= nil and plain.parts >= 15, "the hero stands in the preview on open")
			local seen: { [string]: number } = {}
			for _, tab in Config.Shop.tabs do
				Shop.open(tab.id)
				frames(sim, 2)
				local list = cards(gui)
				check(#list >= #tab.items, tab.id .. ": every card answers a mouse over")
				for i, card in list do
					local key = tab.items[i]
					local _, kind = ShopRules.item(Config, key or "")
					hover(sim, card)
					frames(sim, 2)
					local r = read(vp)
					local name = tab.id .. " " .. tostring(key)
					check(r.hero ~= nil and r.parts >= 15, name .. ": the hero is in the preview")
					if kind == "pack" or kind == "starter" then
						check(r.parts > plain.parts, name .. ": the pack's pieces are on the body")
					elseif kind == "weapon" then
						check(r.parts > plain.parts, name .. ": the weapon is in the hand")
					elseif kind == "tint" then
						check(r.extras >= 2, name .. ": the effect colour glows")
					elseif kind == "emote" then
						check(r.posed, name .. ": the pose is struck")
					elseif kind == "travel" then
						check(r.extras >= 4, name .. ": the trail streams behind")
					end
					if kind then
						seen[kind] = (seen[kind] or 0) + 1
					end
				end
			end
			for _, k in { "pack", "weapon", "tint", "emote", "travel" } do
				check((seen[k] or 0) > 0, "a " .. k .. " was shown")
			end
		end)
	end

	test("Gaps129 shops: the shop preview builds with no character in the world (the main menu)", function()
		local sim = boot(DEVICES[1], false)
		frames(sim, 5)
		local Shop = sim:require("Client.Ui.ShopHud")
		Shop.open("packs")
		frames(sim, 3)
		local r = read(viewportIn(sim.playerGui:FindFirstChild("Shop")))
		check(r.hero ~= nil and r.parts >= 15, "the hero stands in the preview with no character")
	end)

	for _, dev in DEVICES do
		test(
			"Gaps129 shops: Gizmo, the Weapon Rack and the Hero Pass show their items (" .. dev.name .. ")",
			function()
				local sim = boot(dev, true)
				frames(sim, 5)
				local Config = sim:require("Config")
				local ShopRules = sim:require("Shared.ShopRules")
				local Net = sim:require("Shared.Net")
				-- Gizmo: the pane, a mouse over wears the style, the first tap picks and the second buys
				local Hq = sim:require("Client.Ui.HqHud")
				Hq.open("gizmo")
				frames(sim, 3)
				local hq = sim.playerGui:FindFirstChild("HqHud")
				local vp = viewportIn(hq)
				check(vp ~= nil and vp.Parent.Visible, "Gizmo's bench shows a preview pane")
				local e = ShopRules.gizmo(Config)[1]
				local row
				for _, d in hq:GetDescendants() do
					if
						d.ClassName == "TextButton" and string.find(d.Text, e.row.name or "Style", 1, true)
					then
						row = d
					end
				end
				check(row ~= nil, "a style row is listed")
				if row then
					hover(sim, row)
					frames(sim, 2)
					check(read(vp).gear > 0, "a mouse over a style wears it")
					local sent = {}
					local was = Net.send
					Net.send = function(name: string)
						table.insert(sent, name)
					end
					sim:tap(row)
					frames(sim, 2)
					check(#sent == 0, "the first tap picks the style and buys nothing")
					for _, d in hq:GetDescendants() do
						if
							d.ClassName == "TextButton"
							and string.find(d.Text, e.row.name or "Style", 1, true)
						then
							row = d
						end
					end
					check(string.find(row.Text, "BUY", 1, true) ~= nil, "the picked row says BUY")
					sim:tap(row)
					frames(sim, 2)
					check(table.find(sent, "GizmoBuy") ~= nil, "the second tap buys")
					Net.send = was
				end
				Hq.close()
				-- the Weapon Rack: the carried weapon on open, a hovered card's weapon after
				local Rack = sim:require("Client.Ui.WeaponRack")
				Rack.open()
				frames(sim, 3)
				local rack = sim.playerGui:FindFirstChild("WeaponRack")
				local rvp = viewportIn(rack)
				local first = read(rvp)
				check(first.hero ~= nil and first.parts > 15, "the rack's pane holds the hero with a weapon")
				local list = cards(rack)
				check(#list > 10, "every weapon card answers a mouse over")
				local builds = 0
				for i = 1, math.min(#list, 6) do
					hover(sim, list[i])
					frames(sim, 2)
					local r = read(rvp)
					if r.hero and r.parts > 15 then
						builds += 1
					end
				end
				check(builds >= 6, "each hovered weapon is in the hand")
				Rack.close()
				-- the Hero Pass styles tab: a travel style's trail
				local Pass = sim:require("Client.Ui.PassHud")
				Pass.open("styles")
				frames(sim, 3)
				local pass = sim.playerGui:FindFirstChild("PassHud")
				local pvp = viewportIn(pass)
				check(pvp ~= nil and pvp.Parent.Visible, "the Hero Pass shows a preview pane")
				local hovered = false
				for _, d in pass:GetDescendants() do
					if
						d.ClassName == "TextButton"
						and string.find(d.Text, "·", 1, true)
						and d._signals.MouseEnter
					then
						if #d._signals.MouseEnter.handlers > 0 then
							hover(sim, d)
							frames(sim, 2)
							hovered = true
							break
						end
					end
				end
				check(hovered, "a travel style answers a mouse over")
				check(read(pvp).extras >= 4, "the travel style's trail shows")
				-- no new overlaps or off-screen items on the panes
				local bad = {}
				for _, i: string in sim:issues({}) do
					if string.find(i, "HeroPreview", 1, true) and string.find(i, "off screen", 1, true) then
						table.insert(bad, i)
					end
				end
				check(#bad == 0, "the panes sit on the screen: " .. table.concat(bad, "; "))
			end
		)
	end
end
