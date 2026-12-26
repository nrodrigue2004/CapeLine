-- AuraFx: what buffs and Awakening look like on every hero (theirs and others'). Reads the Aura bitmask and
-- the Awakened flag that HeroService puts on each player, so nothing extra crosses the network.
--   Awakened   a gold glow outline (Anime heroes get a white-hot core) and rising sparks
--   shield     a see-through bubble (Glacier Armor, Frost Shell)
--   Brace      an orange outline; Rally Roar red; Overcharge set-coloured; Parry Stance white
-- Art (Everything Left 387, 2026-11-20): the shield bubble is Art.Guard's geodesic bubble (a ForceField ball while
-- the mesh is missing) and the Awakened sparks rise as textured motes (Config.Fx.lib.textures spark and glow, the
-- uploaded sheets) with the old rings under them; the outlines stay Highlights (the readable buff colour).
--   Mythic     (2026-11-23) a hero wearing a Mythic piece (the Mythic attribute GearService sets) sheds red motes
--              and, with no buff showing, wears a red edge. Capped per preset (Config.Gear.mythic.aura through
--              GearMath.auraPick: the nearest few heroes in range). Drawn with the uploaded glow motes sheet like the other auras.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local MeshFix = require(Shared:WaitForChild("MeshFix"))
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local LookKit = require(Shared:WaitForChild("LookKit"))
local GearMath = require(Shared:WaitForChild("GearMath"))
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local CombatFx = require(script.Parent.CombatFx)
local FxLib = require(script.Parent.FxLib)
local PhaseClient = require(script.Parent.Parent.Controllers.PhaseClient) -- "Hide you fully" (nate, 2026-11-20)

local AuraFx = {}

local BIT = {
	shield = 1,
	mitigation = 2,
	attackSpeed = 4,
	power = 8,
	speed = 16,
	parry = 32,
	resist = 64,
	zeroG = 128,
	regen = 16384, -- Wild Mend (HeroService.AURA, 2026-11-21)
	bark = 32768, -- Heartwood Bloom's bark armour (Nature, 2026-11-21)
	mirror = 65536, -- Spectral Double (Soul, the rework 2026-11-21; the double itself is Fx.SoulFx's)
	harvest = 131072, -- Soul Harvest (Soul): ghost flames lick up off the reaper
}
local SOUL = Color3.fromRGB(147, 226, 209) -- Soul's ghost teal
local MEND = Color3.fromRGB(149, 207, 122)
local BARK = Color3.fromRGB(151, 113, 79) -- Heartwood Bloom: a bark-brown edge with pink blossoms, not Wild Mend's green
local BLOSSOM = Color3.fromRGB(218, 147, 181)
local GOLD = Color3.fromRGB(225, 201, 113)
local MA = Config.Gear.mythic.aura
local MYTHIC = Color3.fromRGB(MA.color[1], MA.color[2], MA.color[3])

type Rig = {
	highlight: Highlight,
	bubble: BasePart,
	motes: ParticleEmitter,
	mythic: ParticleEmitter, -- the Mythic aura's red motes (the uploaded glow sheet)
	char: Model,
	lastKey: string,
	nextSpark: number,
}

local function texOf(name: string): string
	local t = Config.Fx.lib.textures[name]
	if not t then
		return ""
	end
	return if t.id and t.id > 0 then "rbxassetid://" .. tostring(t.id) else t.builtin
end

-- the shield bubble: Art.Guard's geodesic bubble, else a ForceField ball
local function bubblePart(): BasePart
	local art = ReplicatedStorage:FindFirstChild("Art")
	local set = art and art:FindFirstChild("Guard")
	local src = set and set:FindFirstChild("GuardBubble", true)
	if src and src:IsA("MeshPart") then
		local p = MeshFix.clone(src)
		for _, c in p:GetChildren() do
			c:Destroy()
		end
		p:SetAttribute("Mesh", true)
		return p
	end
	local b = Instance.new("Part")
	b.Shape = Enum.PartType.Ball
	return b
end
AuraFx._bubblePart = bubblePart
local rigs: { [Player]: Rig } = {}

local function rigFor(player: Player): Rig?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then
		return nil
	end
	local rig = rigs[player]
	if rig and rig.char == char then
		return rig
	end
	if rig then
		rig.highlight:Destroy()
		rig.bubble:Destroy()
		rig.motes:Destroy()
		rig.mythic:Destroy()
	end
	local h = Instance.new("Highlight")
	h.FillTransparency = 1
	h.OutlineTransparency = 1
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = char
	h.Parent = char
	local b = bubblePart()
	b.Name = "ShieldBubble"
	b.Size = Vector3.one * 7
	b.Material = Enum.Material.ForceField
	b.Color = Color3.fromRGB(166, 204, 224)
	b.Transparency = 1
	b.CanCollide = false
	b.CanQuery = false
	b.CanTouch = false
	b.Massless = true
	b.CastShadow = false
	b.CFrame = root.CFrame * (if b:GetAttribute("Mesh") then MeshFix.turn("Guard") else CFrame.identity)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = b
	weld.Parent = b
	b.Parent = char
	-- the Awakened motes: textured sparks rising off the hero, on only while Awakened
	local e = Instance.new("ParticleEmitter")
	e.Name = "AwakenMotes"
	e.Texture = texOf("spark")
	e.Enabled = false
	e.Rate = 16
	e.Lifetime = NumberRange.new(0.6, 1.1)
	e.Speed = NumberRange.new(3, 6)
	e.Acceleration = Vector3.new(0, 4, 0)
	e.SpreadAngle = Vector2.new(25, 25)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-180, 180)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(0.3, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	e.Transparency = NumberSequence.new(0.1, 1)
	e.LightEmission = 0.9
	e.Shape = Enum.ParticleEmitterShape.Cylinder
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.Parent = root
	-- the Mythic aura: red motes curling up off the hero (the uploaded glow motes sheet), on only while drawn
	local m = Instance.new("ParticleEmitter")
	m.Name = "MythicMotes"
	m.Texture = texOf("glow")
	m.Enabled = false
	m.Rate = MA.rate.medium
	m.Color = ColorSequence.new(MYTHIC, Color3.fromRGB(214, 136, 116))
	m.Lifetime = NumberRange.new(0.8, 1.4)
	m.Speed = NumberRange.new(1, 2.5)
	m.Acceleration = Vector3.new(0, 3, 0)
	m.SpreadAngle = Vector2.new(180, 180)
	m.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.4, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	m.Transparency = NumberSequence.new(0.2, 1)
	m.LightEmission = 0.8
	m.Shape = Enum.ParticleEmitterShape.Cylinder
	m.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	m.Parent = root
	local r = { highlight = h, bubble = b, motes = e, mythic = m, char = char, lastKey = "", nextSpark = 0 }
	rigs[player] = r
	return r
end

-- (polish pass 17) the power-up form tier each Awakened hero has stepped up to (AuraFx.init's steps), and a token per
-- Awakening so an earlier one's late steps never land on the next
local formWant: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any
local formToken: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

local function update(player: Player, now: number, mythicRate: number?)
	local aura = player:GetAttribute("Aura") or 0
	local awake = player:GetAttribute("Awakened") == true
	local key = tostring(aura)
		.. (if awake then "A" else "")
		.. (if mythicRate then "M" .. mythicRate else "")
	local rig = rigFor(player)
	if not rig then
		return
	end
	if key ~= rig.lastKey then
		rig.lastKey = key
		local style = player:GetAttribute("FxStyle") or "Comic"
		local set = player:GetAttribute("PowerSet") or "Volt"
		local h = rig.highlight
		local color: Color3? = nil
		if awake then
			color = if style == "Anime" then Color3.new(1, 1, 1) else GOLD
			h.FillColor = GOLD
			h.FillTransparency = 0.8
		else
			h.FillTransparency = 1
			if bit32.band(aura, BIT.harvest) ~= 0 or bit32.band(aura, BIT.mirror) ~= 0 then
				color = SOUL -- Soul Harvest, Spectral Double: a ghost-teal edge
			elseif bit32.band(aura, BIT.bark) ~= 0 then
				color = BARK -- Heartwood Bloom: bark plates over the hero while the blossoms heal
			elseif bit32.band(aura, BIT.regen) ~= 0 then
				color = MEND -- Wild Mend: a green glow while the wounds close
			elseif bit32.band(aura, BIT.parry) ~= 0 then
				color = Color3.new(1, 1, 1)
			elseif bit32.band(aura, BIT.mitigation) ~= 0 then
				color = Color3.fromRGB(215, 143, 82)
			elseif bit32.band(aura, BIT.power) ~= 0 then
				color = Color3.fromRGB(205, 86, 79)
			elseif bit32.band(aura, BIT.attackSpeed) ~= 0 then
				color = CombatFx.colorOf(set)
			elseif bit32.band(aura, BIT.speed) ~= 0 then
				color = Color3.fromRGB(170, 136, 214)
			elseif mythicRate then
				color = MYTHIC -- the Mythic aura's edge shows only while no buff needs the outline
			end
		end
		rig.mythic.Enabled = mythicRate ~= nil and PhaseClient.seesPlayer(player)
		if mythicRate then
			rig.mythic.Rate = mythicRate
		end
		h.OutlineColor = color or Color3.new(1, 1, 1)
		h.OutlineTransparency = if color then 0.1 else 1
		rig.motes.Enabled = awake and PhaseClient.seesPlayer(player) -- (none for a hero in another phase)
		if awake then
			local mc = if style == "Anime" then Color3.new(1, 1, 1) else GOLD
			rig.motes.Color = ColorSequence.new(mc, GOLD)
		end
		rig.bubble.Transparency = if bit32.band(aura, BIT.shield) ~= 0 then 0.35 else 1
	end
	if bit32.band(aura, BIT.harvest) ~= 0 and not awake and now >= rig.nextSpark then
		-- Soul Harvest: cold ghost flames lick up off the reaper (through the effects budget)
		rig.nextSpark = now + 0.5
		local root = rig.char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and PhaseClient.seesPlayer(player) then
			FxLib.emit("soulfire", SOUL, root.Position - Vector3.new(0, 1.5, 0), 2, Vector3.new(0, 1, 0))
		end
	elseif bit32.band(aura, BIT.bark) ~= 0 and not awake and now >= rig.nextSpark then
		-- Heartwood Bloom: petals and pollen drift up round the bark-clad hero (through the effects budget)
		rig.nextSpark = now + 0.5
		local root = rig.char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and PhaseClient.seesPlayer(player) then
			FxLib.emit("petal", BLOSSOM, root.Position - Vector3.new(0, 1, 0), 2, Vector3.new(0, 1, 0))
			FxLib.emit("pollen", GOLD, root.Position, 1, Vector3.new(0, 1, 0))
		end
	elseif bit32.band(aura, BIT.regen) ~= 0 and not awake and now >= rig.nextSpark then
		-- Wild Mend: green motes and leaves rise off the healing hero (cartoon, no blood)
		rig.nextSpark = now + 0.5
		local root = rig.char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and PhaseClient.seesPlayer(player) then
			FxLib.emit("wisp", MEND, root.Position - Vector3.new(0, 1.5, 0), 3, Vector3.new(0, 1, 0))
			FxLib.emit("leaf", MEND, root.Position, 1, Vector3.new(0, 1, 0))
		end
	end
	-- (polish pass 17) Awakened with no form on the body: a respawn, a rebuilt look (it drops the FormLook folder) or a
	-- hero who was Awakened before this device saw them. The form comes back at the tier it had reached, silently.
	local want = formWant[player]
	if awake and want and want > 0 and not rig.char:FindFirstChild("FormLook") then
		AuraFx.form(rig.char, want, CombatFx.colorOf(player:GetAttribute("PowerSet"), player.UserId), false)
	end
	if awake and now >= rig.nextSpark then
		rig.nextSpark = now + 0.5
		local root = rig.char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local style = player:GetAttribute("FxStyle") or "Comic"
			local off = Vector3.new(math.random() * 4 - 2, -2, math.random() * 4 - 2)
			CombatFx.ring(
				root.Position + off,
				1.5,
				if style == "Anime" then Color3.new(1, 1, 1) else GOLD,
				0.4,
				0.15
			)
		end
	end
end

-- The power-up forms' LOOK (2026-11-21, Config.Creator.formLooks; the missions thread calls it from its form
-- trigger): dress a hero's character for an Awakening tier (1 to 3; 0 or nil takes the form off) in a colour (the
-- path colour; the hero's own accent when nil): the tier's aura layers and hair glow (LookKit's aura layer rows),
-- light motes at the catalog face's eyes, an outline and a light. Calls the tier's voice cue as a higher tier
-- starts (voice = false: silent). Everything lives in one "FormLook" folder on the character, so a rebuilt look or
-- a respawn drops it and calling again replaces it. Looks only, never a stat. Returns the folder (nil when off).
local formTier: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
-- the highest power-up form tier a hero of this level reaches (Config.Abilities.awakening.formAt)
function AuraFx.formTier(level: any): number
	local at = Config.Abilities.awakening.formAt or { 1 }
	local lv = tonumber(level) or 1
	local tier = 1
	for i, need in ipairs(at) do
		if lv >= need then
			tier = i
		end
	end
	return tier
end

function AuraFx.form(char: Model, tier: number?, color: Color3?, voice: boolean?): Folder?
	local old = char:FindFirstChild("FormLook")
	if old then
		old:Destroy()
	end
	local F = (Config :: any).Creator.formLooks
	local T = F and tier and F.tiers[tier]
	local before = formTier[char] or 0
	if not T then
		formTier[char] = nil
		return nil
	end
	local level = tier :: number
	formTier[char] = level
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local head = char:FindFirstChild("Head") :: BasePart?
	if not root then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "FormLook"
	local c = color or Color3.fromRGB(225, 201, 113)
	local colors: any = {
		a = c,
		p = c,
		s = c:Lerp(Color3.new(1, 1, 1), 0.4),
		white = Color3.fromRGB(240, 240, 245),
		dark = Color3.fromRGB(34, 38, 52),
		gold = GOLD,
		ice = Color3.fromRGB(192, 222, 229),
		glowRed = Color3.fromRGB(204, 85, 58),
	}
	LookKit.auraLayers(root, folder, T.layers, colors, head)
	-- the eyes: two small light motes over the catalog face's eyes (the face itself stays the catalog's)
	if head and T.eyeRate > 0 then
		for _, sx in { -1, 1 } do
			local att = Instance.new("Attachment")
			att.Name = "FormEye"
			att.Position = Vector3.new(sx * F.eyes.x, F.eyes.y, -F.eyes.front) * (head.Size.Y / 1.2)
			att.Parent = head
			local e = Instance.new("ParticleEmitter")
			e.Texture = texOf("glow")
			e.Rate = T.eyeRate
			e.Lifetime = NumberRange.new(0.25, 0.4)
			e.Speed = NumberRange.new(0, 0.3)
			e.Size = NumberSequence.new(0.35, 0.1)
			e.LightEmission = 1
			e.Color = ColorSequence.new(Color3.new(1, 1, 1), c)
			e.LockedToPart = true
			e.Parent = att
			local tag = Instance.new("ObjectValue")
			tag.Name = "FormRef"
			tag.Value = att
			tag.Parent = folder
		end
	end
	local light = Instance.new("PointLight")
	light.Color = c
	light.Range = T.light
	light.Brightness = 1.5
	light.Shadows = false
	light.Parent = root
	local lt = Instance.new("ObjectValue")
	lt.Name = "FormRef"
	lt.Value = light
	lt.Parent = folder
	local h = Instance.new("Highlight")
	h.FillTransparency = 1
	h.OutlineColor = c
	h.OutlineTransparency = T.outline
	h.DepthMode = Enum.HighlightDepthMode.Occluded
	h.Adornee = char
	h.Parent = folder
	-- the extra pieces made outside the folder go with it
	folder.Destroying:Connect(function()
		for _, ref in folder:GetChildren() do
			if ref:IsA("ObjectValue") and ref.Value then
				ref.Value:Destroy()
			end
		end
	end)
	folder.Parent = char
	if voice ~= false and T.voice and level > before then
		local p = Players:GetPlayerFromCharacter(char)
		if p then
			AudioController.voice(p.UserId, T.voice)
		end
	end
	return folder
end

function AuraFx.init()
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("AuraFx", function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = os.clock()
		-- the Mythic aura's cap: the nearest heroes wearing one, up to the preset's count (GearMath.auraPick)
		local camera = workspace.CurrentCamera
		local cam = camera and camera.CFrame.Position
		local wearers = {}
		for _, p in Players:GetPlayers() do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if typeof(p:GetAttribute("Mythic")) == "number" and root then
				local d = if p == Players.LocalPlayer or not cam then 0 else (root.Position - cam).Magnitude
				table.insert(wearers, { p.UserId, d })
			end
		end
		local drawn: { [number]: boolean } = {}
		local rate = 0
		if #wearers > 0 then
			local ids
			ids, rate = GearMath.auraPick(Config, QualityController.name, wearers)
			for _, id in ids do
				drawn[id] = true
			end
		end
		for _, p in Players:GetPlayers() do
			update(p, now, if drawn[p.UserId] then rate else nil)
		end
		for p in rigs do
			if p.Parent == nil then
				rigs[p] = nil
			end
		end
	end))
	-- the awakening burst for everyone nearby
	local function watch(p: Player)
		if p:GetAttribute("Awakened") == true then
			-- (polish pass 17) already Awakened when this device first sees them: the form at their cap (update puts it on)
			formWant[p] = AuraFx.formTier(p:GetAttribute("Level"))
		end
		p:GetAttributeChangedSignal("Awakened"):Connect(function()
			formToken[p] = (formToken[p] or 0) + 1
			if p:GetAttribute("Awakened") ~= true then
				formWant[p] = nil
				local gone = p.Character
				if gone then
					AuraFx.form(gone, 0)
				end
				return
			end
			-- the power-up form: tier 1 now, then one tier a formStep up to the hero's level cap (AuraFx.formTier)
			local cap = AuraFx.formTier(p:GetAttribute("Level"))
			local tint = CombatFx.colorOf(p:GetAttribute("PowerSet"), p.UserId)
			local token = formToken[p]
			for t = 1, cap do
				task.delay((t - 1) * (Config.Abilities.awakening.formStep or 1.2), function()
					local c = p.Character
					if c and p:GetAttribute("Awakened") == true and formToken[p] == token then
						formWant[p] = t
						AuraFx.form(c, t, tint, p == Players.LocalPlayer)
					end
				end)
			end
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local style = p:GetAttribute("FxStyle") or "Comic"
				CombatFx.awaken(
					root.Position,
					style,
					CombatFx.colorOf(p:GetAttribute("PowerSet"), p.UserId),
					p == Players.LocalPlayer
				)
			end
		end)
	end
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
end

return AuraFx
