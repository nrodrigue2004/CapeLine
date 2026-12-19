-- gaps129 (nate 2026-12-19, Dex the Firefighter: "the clothes aren't on him correctly either", "this is a common
-- issue throughout the game"): an automated outfit check. With the game's own code (tests/uisim.luau stand-ins, as
-- model_fit_test does) it dresses every look the game puts on a body and flags anything that would not sit on it:
-- * every people outfit (givers, helpers, finale villains, famous fakes) on Roblox's own body: real Shirt and Pants
--   when its halves are uploaded, else its own plain colours, never the side by side image stretched over the
--   body's faces (the slabs on Dex); an outfit waiting on its halves is listed and must be in the upload package;
-- * every robot uniform has its own Shirt and Pants;
-- * every giver with a fixed look: each piece joined to a body part and sitting on it;
-- * every creator kit and cape on all 8 body sets at the shortest, middle and tallest heights: each piece joined to
--   a body part (directly or through the piece it hangs from) and sitting on it, never left at the origin.
-- "Sitting on it": the piece's bounding sphere reaches the body part's (a gap of 0.6 stud or less). ONLY="Gaps129
-- outfits"
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Color3 = roblox.Color3

return function(env: any)
	local test, check, Config = env.test, env.check, env.Config
	local placePath: string? = env.placePath
	if not placePath or not fs.isFile(placePath) then
		test("Gaps129 outfits: the place checks (needs the built place)", function()
			check(false, "run with build/Capeline.rbxl")
		end)
		return
	end
	local UiSim = require("./uisim")
	local place = roblox.deserializePlace(fs.readFile(placePath :: string))
	local sim: any = nil
	local function boot(): any
		if sim then
			return sim
		end
		local trees = UiSim.load(place)
		sim = UiSim.new(trees, { name = "PC", w = 1920, h = 1080, top = 36, left = 0, right = 0, bottom = 0 })
		-- Roblox's own body as HeroBody publishes it at boot
		local RigMath = sim:require("Shared.RigMath")
		local rb = UiSim.newInstance("Folder")
		rb.Name = "RobloxBody"
		for _, j in RigMath.JOINTS do
			local m = UiSim.newInstance("MeshPart")
			m.Name = j[3]
			m.MeshId = "rbxassetid://1" .. j[3]
			m.Parent = rb
		end
		rb.Parent = sim.place.ReplicatedStorage
		return sim
	end

	local BODY = {
		HumanoidRootPart = true,
		Head = true,
		UpperTorso = true,
		LowerTorso = true,
	}
	for _, side in { "Left", "Right" } do
		for _, n in { "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" } do
			BODY[side .. n] = true
		end
	end
	-- the body part a piece is joined to: through welds, weld constraints and motors, piece to piece
	local function joins(model: any): { [any]: { any } }
		local links: { [any]: { any } } = {}
		local function link(a: any, b: any)
			if a and b then
				links[a] = links[a] or {}
				links[b] = links[b] or {}
				table.insert(links[a], b)
				table.insert(links[b], a)
			end
		end
		for _, d in model:GetDescendants() do
			local c = d.ClassName
			if c == "WeldConstraint" or c == "Weld" or c == "Motor6D" or c == "ManualWeld" then
				link(d.Part0, d.Part1)
			end
		end
		return links
	end
	local function bodyOf(piece: any, links: { [any]: { any } }): any
		local seen = { [piece] = true }
		local queue = { piece }
		local i = 1
		while queue[i] do
			local p = queue[i]
			i += 1
			for _, q in links[p] or {} do
				if not seen[q] then
					if BODY[q.Name] and q.Parent and not q.Parent:IsA("Folder") then
						return q
					end
					seen[q] = true
					table.insert(queue, q)
				end
			end
		end
		return nil
	end
	local function radius(p: any): number
		return p.Size.Magnitude / 2
	end
	-- every non-body part of a dressed model: joined to a body part and on it. Returns the problems.
	local function audit(model: any, label: string): ({ string }, number)
		local bad, n = {}, 0
		local links = joins(model)
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and not (BODY[d.Name] and d.Parent == model) and d.Transparency < 1 then
				n += 1
				local anchoredOk = d.Anchored and d.Parent and d.Parent.Name == "PreviewExtra"
				if not anchoredOk then
					local b = bodyOf(d, links)
					if not b then
						table.insert(bad, string.format("%s %s: joined to no body part", label, d.Name))
					else
						local gap = (d.CFrame.Position - b.CFrame.Position).Magnitude - radius(d) - radius(b)
						if gap > 0.6 then
							table.insert(
								bad,
								string.format("%s %s: %.1f studs off its %s", label, d.Name, gap, b.Name)
							)
						end
					end
				end
			end
		end
		return bad, n
	end
	local function verdict(what: string, bad: { string }, n: number, least: number)
		print(string.format("  [outfits] %-34s %5d pieces, %d off", what, n, #bad))
		check(n >= least, string.format("%s: %d pieces dressed (want %d or more)", what, n, least))
		check(
			#bad == 0,
			what
				.. ": every piece on the body"
				.. (if #bad > 0 then ":\n    " .. table.concat(bad, "\n    ", 1, math.min(#bad, 10)) else "")
		)
	end

	-- the check itself catches a loose piece and one sitting off the body
	test("Gaps129 outfits: the check flags a loose piece and one far off its body part", function()
		local s = boot()
		local NpcRig = s:require("Shared.NpcRig")
		local RigMath = s:require("Shared.RigMath")
		local rig = NpcRig.build(RigMath.layout(Config.HeroRig, nil, 1), "Probe", {}, nil, nil, nil)
		local f = UiSim.newInstance("Folder")
		f.Parent = rig.model
		local loose = UiSim.newInstance("Part")
		loose.Name = "Loose"
		loose.Size = roblox.Vector3.new(1, 1, 1)
		loose.CFrame = roblox.CFrame.new(40, 0, 0)
		loose.Parent = f
		local far = UiSim.newInstance("Part")
		far.Name = "Far"
		far.Size = roblox.Vector3.new(1, 1, 1)
		far.CFrame = rig.parts.Head.CFrame * roblox.CFrame.new(0, 8, 0)
		far.Parent = f
		local w = UiSim.newInstance("WeldConstraint")
		w.Part0 = rig.parts.Head
		w.Part1 = far
		w.Parent = far
		local on = UiSim.newInstance("Part")
		on.Name = "On"
		on.Size = roblox.Vector3.new(1, 1, 1)
		on.CFrame = rig.parts.Head.CFrame
		on.Parent = f
		local w2 = UiSim.newInstance("WeldConstraint")
		w2.Part0 = rig.parts.Head
		w2.Part1 = on
		w2.Parent = on
		local bad = audit(rig.model, "probe")
		local text = table.concat(bad, "; ")
		check(string.find(text, "Loose: joined to no body part", 1, true) ~= nil, "a loose piece is flagged")
		check(string.find(text, "Far:", 1, true) ~= nil, "a piece far off its part is flagged")
		check(string.find(text, "On:", 1, true) == nil, "a piece on its part passes")
	end)

	test("Gaps129 outfits: every people outfit on Roblox's own body wears clothes that fit", function()
		local s = boot()
		local NpcRig = s:require("Shared.NpcRig")
		local RigMath = s:require("Shared.RigMath")
		local PeopleLooks = s:require("Shared.PeopleLooks")
		local layout = RigMath.layout(Config.HeroRig, nil, 1)
		local split, plain, waiting = 0, 0, {}
		local manifest = "/mnt/project-files/capeline/upload-gaps129/manifest.json"
		local queued = if fs.isFile(manifest) then fs.readFile(manifest) else ""
		for id in Config.NpcLooks.people do
			local fit = PeopleLooks.outfit(Config, id)
			if fit and fit.clothes then
				local skin = Color3.fromRGB(235, 200, 160)
				local colors = {}
				for n in BODY do
					colors[n] = skin
				end
				local rig = NpcRig.build(layout, "P" .. id, colors, nil, nil, nil)
				check(rig.humanoid ~= nil, id .. ": on Roblox's own body")
				NpcRig.wearOutfit(rig, fit, Config.NpcLooks.offsetSign)
				local slabs = 0
				for _, d in rig.model:GetDescendants() do
					if d.ClassName == "Texture" and d.Name == "Clothes" then
						slabs += 1
					end
				end
				check(
					slabs == 0,
					id .. ": no clothes image stretched over the body's faces (" .. slabs .. ")"
				)
				local shirt = rig.model:FindFirstChild("NpcShirt")
				if shirt and rig.model:FindFirstChild("NpcPants") then
					split += 1
				else
					plain += 1
					table.insert(waiting, id)
					local torso = rig.parts.UpperTorso
					check(torso.Color ~= skin, id .. ": its own shirt colour until the halves are uploaded")
					check(
						fs.isFile("art/export/clothes/people/" .. id .. "_Shirt.png")
							and fs.isFile("art/export/clothes/people/" .. id .. "_Pants.png"),
						id .. ": its Shirt and Pants halves are drawn"
					)
					if queued ~= "" then
						check(
							string.find(queued, id .. "_Shirt", 1, true) ~= nil,
							id .. ": its halves are in the upload package"
						)
					end
				end
			end
		end
		table.sort(waiting)
		print(
			string.format(
				"  [outfits] people: %d in real Shirt and Pants, %d in plain colours until uploaded",
				split,
				plain
			)
		)
		check(split + plain >= 150, string.format("%d people outfits dressed", split + plain))
	end)

	test("Gaps129 outfits: every robot uniform has its own Shirt and Pants", function()
		local n, missing = 0, {}
		for kind, row in Config.NpcLooks.robots do
			for version, cid in (type(row) == "table" and row.clothes) or {} do
				if type(cid) == "number" and cid > 0 then
					n += 1
					if not Config.ClothesSplit[cid] then
						table.insert(missing, kind .. " " .. tostring(version))
					end
				end
			end
		end
		check(n >= 40, n .. " robot uniforms")
		check(#missing == 0, "uniforms without Shirt and Pants: " .. table.concat(missing, ", "))
	end)

	test("Gaps129 outfits: every giver's fixed look sits on the body", function()
		local s = boot()
		local NpcRig = s:require("Shared.NpcRig")
		local RigMath = s:require("Shared.RigMath")
		local LookKit = s:require("Shared.LookKit")
		local BodyShape = s:require("Shared.BodyShape")
		local FakeRules = s:require("Shared.FakeRules")
		local PeopleLooks = s:require("Shared.PeopleLooks")
		local bad, n, givers = {}, 0, 0
		for id, gv in Config.SideQuests.givers do
			if gv.look then
				givers += 1
				local look = FakeRules.lookFrom(Config, gv.look, id)
				local fit = PeopleLooks.outfit(Config, id)
				if fit and fit.clothes then
					look = PeopleLooks.strip(look, fit.keepFeet)
				end
				local factors = BodyShape.factors(
					Config,
					{ gender = look.gender, build = look.build, height = look.height }
				)
				local layout = RigMath.layout(Config.HeroRig, factors, 1)
				local rig = NpcRig.build(layout, "G" .. id, {}, nil, nil, BodyShape.setKey(Config, look))
				local ok, err = pcall(LookKit.build, rig.model, look)
				check(ok, id .. ": the look builds: " .. tostring(err))
				if fit then
					NpcRig.wearOutfit(rig, fit, Config.NpcLooks.offsetSign)
				end
				local b, k = audit(rig.model, id)
				n += k
				for _, line in b do
					table.insert(bad, line)
				end
			end
		end
		check(givers >= 10, givers .. " givers with a look")
		verdict("givers' looks", bad, n, 20)
	end)

	test("Gaps129 outfits: every creator kit and cape on all 8 body sets, short to tall", function()
		local s = boot()
		local NpcRig = s:require("Shared.NpcRig")
		local RigMath = s:require("Shared.RigMath")
		local LookKit = s:require("Shared.LookKit")
		local BodyShape = s:require("Shared.BodyShape")
		local libs = {
			head = "HeadArt",
			hands = "GloveArt",
			feet = "BootArt",
			back = "CoatArt",
			belt = "BeltArt",
			shoulders = "ShoulderArt",
			backpack = "BackArt",
			hat = "HatArt",
			hair = "HairArt",
			eyes = "EyeArt",
			ears = "EarArt",
			neck = "NeckArt",
			wrist = "WristArt",
			arms = "ArmArt",
		}
		local colors = { p = Color3.new(1, 0, 0), s = Color3.new(0, 1, 0), a = Color3.new(0, 0, 1) }
		local bad, n, bodies = {}, 0, 0
		local heights = { 1, 3, #Config.Creator.body.heights }
		for g = 1, 2 do
			for b = 1, 4 do
				for _, h in heights do
					local look = { gender = g, build = b, height = h }
					local key = BodyShape.setKey(Config, look) .. " h" .. h
					local factors = BodyShape.factors(Config, look)
					local layout = RigMath.layout(Config.HeroRig, factors, 1)
					local rig = NpcRig.build(layout, "B", {}, nil, nil, BodyShape.setKey(Config, look))
					bodies += 1
					local f = UiSim.newInstance("Folder")
					f.Name = "Kits"
					f.Parent = rig.model
					for tab, cfgName in libs do
						for kit, fit in Config[cfgName] do
							if type(fit) == "table" and fit.pieces then
								local sub = UiSim.newInstance("Folder")
								sub.Parent = f
								pcall(LookKit._pieceMeshes, rig.model, sub, tab, kit, colors, nil, nil)
							end
						end
					end
					for style, fit in Config.CapeArt do
						if type(fit) == "table" and fit.pieces then
							local sub = UiSim.newInstance("Folder")
							sub.Parent = f
							pcall(LookKit._capeMeshes, rig.model, sub, "cape:" .. style, colors, nil)
						end
					end
					local bb, k = audit(rig.model, key)
					n += k
					for _, line in bb do
						table.insert(bad, line)
					end
				end
			end
		end
		check(bodies == 8 * #heights, bodies .. " bodies dressed")
		verdict("creator kits on every body", bad, n, 8 * 3 * 500)
	end)
end
