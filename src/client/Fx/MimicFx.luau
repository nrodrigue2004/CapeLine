-- MimicFx: the Mimic path's moments that are more than one cast's look (Shapeshifter, 2026-11-21; nate picked Mix for
-- the paths plan: Size, Morph, Mimic). CombatClient hands it every Mimic result; init runs the skin and guise looks.
-- * Material Skin: a hero in a skin (the server's "Skin" player attribute) is drawn in it: a cheap Material, Color
--   and Transparency swap on the character's own parts, restored after (no extra parts). Its slap splashes in the
--   skin's colour; Shed Skin's burst shakes the camera.
-- * Robot Guise: a hero in a guise (the "Guise" attribute, the robot kind) is drawn in that robot's own body colours
--   (Config.Enemies[kind].body) with one visor part on the head; players still see the hero (robots do not).
--   Its first attack (r.ab, the ambush) breaks the visor in red shards with a hit-stop.
-- * Echo Shot: the family it echoed (r.ef) and an ally's path colour (r.es) colour the shot's flash at the hand.
-- * Blade Arms at a full charge (r.hm): the hammers' slam, a camera shake and a hit-stop.
-- * Grand Mimicry: a giant quicksilver copy of the strongest robot in range (r.mk, its typeId; 0 a plain chrome
--   giant) rises out of the pool, smashes every Config.Mimic.giant.every s, and melts at the end with a hit-stop.
-- Only the nearest heroes' skins and guises are drawn (MimicRules.drawSet, Config.Mimic.draw per preset), your own
-- always; the giant's parts are capped per preset (Config.Fx.mimic.giantParts). PLACEHOLDER ART until the VFX pass.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))
local MimicRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MimicRules"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)
local Juice = require(script.Parent.Juice) -- each move's own sound rows (Config.Audio.moves), capped at moveCap
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local MimicFx = {}

local M = Config.Mimic
local MF = Config.Fx.mimic
local A = Config.Abilities
local CHROME = Color3.fromRGB(205, 214, 230)
local CYAN = Color3.fromRGB(86, 208, 219)
local EYE = Color3.fromRGB(205, 86, 72)
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.new(0, 1, 0)
local player = Players.LocalPlayer

local function rgb(t: { number }?, fallback: Color3): Color3
	return if t then Color3.fromRGB(t[1], t[2], t[3]) else fallback
end

-- the robot kinds by their wire id (r.mk)
local KIND_BY_TYPE: { [number]: string } = {}
for kind, e in Config.Enemies do
	if type(e) == "table" and type(e.typeId) == "number" then
		KIND_BY_TYPE[e.typeId] = kind
	end
end

local function myPos(): Vector3?
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local cam = Workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

local function rootOf(userId: number?): BasePart?
	local p = userId and Players:GetPlayerByUserId(userId)
	local char = p and p.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- the camera shake for a Mimic moment at `at`, fading out with distance (CameraController drops it with Reduce motion)
local function shakeAt(at: Vector3, big: boolean)
	local me = myPos()
	if not me then
		return
	end
	local k = 1 - math.clamp((at - me).Magnitude / 90, 0, 1)
	if k > 0 then
		CameraController.shake(if big then 0.3 else 0.15, (if big then 0.9 else 0.4) * k)
	end
end

---------------------------------------------------------------------------
-- Skins and guises on heroes: a recolour of the character's own parts, saved and put back
---------------------------------------------------------------------------
type Saved = { [BasePart]: { Material: Enum.Material, Color: Color3, Transparency: number } }
local worn: { [Player]: { key: string, char: Model, saved: Saved, visor: BasePart? } } = {}

local function restore(p: Player)
	local w = worn[p]
	if not w then
		return
	end
	for part, was in w.saved do
		if part.Parent then
			part.Material, part.Color, part.Transparency = was.Material, was.Color, was.Transparency
		end
	end
	if w.visor then
		w.visor:Destroy()
	end
	worn[p] = nil
end

-- the colours a look paints: a skin's own (Config.Mimic.skins) or a robot's body (metal on limbs, suit on the torso)
local function paint(char: Model, skin: string?, kind: string?): (Saved, BasePart?)
	local saved: Saved = {}
	local s = skin and M.skins[skin]
	local body = kind and Config.Enemies[kind] and Config.Enemies[kind].body
	local metal = rgb(body and body.metal, CHROME)
	local suit = rgb(body and body.suit, metal)
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Transparency < 1 then
			saved[d] = { Material = d.Material, Color = d.Color, Transparency = d.Transparency }
			if s then
				d.Material = (Enum.Material :: any)[s.material] or Enum.Material.Foil
				d.Color = rgb(s.color, CHROME)
				if s.transparency then
					d.Transparency = math.max(d.Transparency, s.transparency)
				end
			else
				local torso = string.find(d.Name, "Torso", 1, true) ~= nil
				d.Material = Enum.Material.Metal
				d.Color = if torso then suit else metal
			end
		end
	end
	local visor: BasePart? = nil
	local head = char:FindFirstChild("Head") :: BasePart?
	if kind and head then
		-- the copied robot's eyes: one visor part welded on the face
		local V = M.guise.visor
		local v = Instance.new("Part")
		v.Name = "MimicVisor"
		v.Size = Vector3.new(V[1], V[2], V[3])
		v.Material = Enum.Material.Neon
		v.Color = rgb(body and body.eye, EYE)
		v.CanCollide, v.CanQuery, v.CanTouch, v.Massless, v.CastShadow = false, false, false, true, false
		v.CFrame = head.CFrame * CFrame.new(0, 0.1, -head.Size.Z / 2 - V[3] / 2)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = head, v
		w.Parent = v
		v.Parent = char
		visor = v
	end
	return saved, visor
end

local function refresh()
	local cam = Workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	local list = {}
	for _, p in Players:GetPlayers() do
		local skin = p:GetAttribute("Skin")
		local guise = p:GetAttribute("Guise")
		local root = rootOf(p.UserId)
		if (MimicRules.isSkin(M, skin) or type(guise) == "string") and root then
			table.insert(list, { p, (root.Position - camPos).Magnitude ^ 2, p == player })
		end
	end
	local draw = MimicRules.drawSet(M, QualityController.name, list)
	for _, p in Players:GetPlayers() do
		local skin = p:GetAttribute("Skin")
		local guise = p:GetAttribute("Guise")
		local key = if draw[p] then tostring(skin) .. "|" .. tostring(guise) else nil
		local w = worn[p]
		local char = p.Character
		if w and (w.key ~= key or w.char ~= char) then
			restore(p)
			w = nil
		end
		if key and not w and char then
			-- a guise wins over a skin while both hold (the robot's look is the disguise)
			local kind = if type(guise) == "string" then guise else nil
			local saved, visor = paint(char, if kind then nil else skin :: string, kind)
			worn[p] = { key = key, char = char, saved = saved, visor = visor }
		end
	end
	for p in worn do
		if p.Parent == nil then
			worn[p] = nil
		end
	end
end

---------------------------------------------------------------------------
-- Grand Mimicry's giant copy
---------------------------------------------------------------------------
local giants: { [number]: { parts: { BasePart }, conn: RBXScriptConnection? } } = {}

-- the copy's parts: { size, offset from the foot, colour key, shape? }, the most important first (cut per preset)
local GIANT = {
	{ Vector3.new(2.4, 2.6, 1.4), CFrame.new(0, 4.2, 0), "suit" }, -- torso
	{ Vector3.new(1.4, 1.2, 1.2), CFrame.new(0, 6.2, 0), "metal" }, -- head
	{ Vector3.new(1.1, 0.3, 0.1), CFrame.new(0, 6.3, -0.62), "eye" }, -- visor
	{ Vector3.new(0.8, 2.6, 0.8), CFrame.new(-1.7, 4, 0), "metal" }, -- left arm
	{ Vector3.new(0.8, 2.6, 0.8), CFrame.new(1.7, 4, 0), "metal" }, -- right arm
	{ Vector3.new(0.9, 2.8, 0.9), CFrame.new(-0.6, 1.4, 0), "metal" }, -- left leg
	{ Vector3.new(0.9, 2.8, 0.9), CFrame.new(0.6, 1.4, 0), "metal" }, -- right leg
	{ Vector3.new(1.1, 1.1, 1.1), CFrame.new(-1.7, 2.4, 0), "trim", Enum.PartType.Ball }, -- left fist
	{ Vector3.new(1.1, 1.1, 1.1), CFrame.new(1.7, 2.4, 0), "trim", Enum.PartType.Ball }, -- right fist
	{ Vector3.new(1, 0.6, 1.2), CFrame.new(-1.6, 5.4, 0), "trim" }, -- left shoulder
	{ Vector3.new(1, 0.6, 1.2), CFrame.new(1.6, 5.4, 0), "trim" }, -- right shoulder
	{ Vector3.new(0.15, 1, 0.15), CFrame.new(0, 7.3, 0), "eye" }, -- antenna
}

local function endGiant(caster: number, melt: boolean)
	local g = giants[caster]
	if not g then
		return
	end
	giants[caster] = nil
	if g.conn then
		g.conn:Disconnect()
	end
	local K = AbilityFx.kit()
	for _, p in g.parts do
		if p.Parent then
			if melt and K then
				K.fade(p, 0.5, { CFrame = p.CFrame - UP * 8, Size = p.Size * Vector3.new(1.4, 0.2, 1.4) })
			else
				p:Destroy()
			end
		end
	end
end

local function giant(caster: number, at: Vector3, look: Vector3, typeId: number?, dur: number, style: string?)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	endGiant(caster, false)
	local kind = typeId and KIND_BY_TYPE[typeId]
	local body = kind and Config.Enemies[kind].body
	local an = style == "Anime"
	local tones = {
		metal = CHROME:Lerp(rgb(body and body.metal, CHROME), 0.35),
		suit = CHROME:Lerp(rgb(body and body.suit, CHROME), 0.45),
		trim = CHROME:Lerp(rgb(body and body.trim, CYAN), 0.4),
		eye = if an then WHITE else rgb(body and body.eye, CYAN),
	}
	local S = M.giant.scale
	local f = Vector3.new(look.X, 0, look.Z)
	f = if f.Magnitude > 1e-3 then f.Unit else Vector3.new(0, 0, -1)
	local foot = at - UP * 2.6
	local base = CFrame.lookAt(foot, foot + f)
	local n = math.min(#GIANT, FxLib.pieces(MF.giantParts[QualityController.name] or MF.giantParts.medium))
	local parts: { BasePart } = {}
	local rel: { CFrame } = {}
	for i = 1, n do
		local spec = GIANT[i]
		local off = CFrame.new(spec[2].Position * S)
		local p = K.part(spec[1] * S, base * off - UP * 30, tones[spec[3]], spec[4])
		if spec[3] ~= "eye" then
			p.Material = Enum.Material.Foil
			p.Reflectance = 0.3
		end
		parts[i], rel[i] = p, off
	end
	-- it pours up out of the pool over the shimmer's time
	local start = os.clock()
	local every = M.giant.every
	local nextSmash = MF.shimmer + every
	local side = 1
	local g = { parts = parts, conn = nil :: RBXScriptConnection? }
	giants[caster] = g
	g.conn = RunService.RenderStepped:Connect(FrameProf.wrap("MimicFx", function()
		local t = os.clock() - start
		if t >= dur + 0.3 then
			endGiant(caster, true)
			return
		end
		local rise = math.clamp(t / MF.shimmer, 0, 1)
		local sink = (1 - rise) * 8 * S
		for i, p in parts do
			if p.Parent then
				local swing = CFrame.identity
				-- the smash: an arm (4 or 5, with its fist 8 or 9) chops down, then comes back
				local phase = (t - (nextSmash - every)) / every
				local arm = if side > 0 then 5 else 4
				if (i == arm or i == arm + 4) and phase >= 0 and phase < 1 then
					swing = CFrame.Angles(-math.sin(phase * math.pi) * 1.6, 0, 0)
				end
				local shoulder = CFrame.new(0, (if i == arm + 4 then 3 else 1.3) * S, 0)
				p.CFrame = base
					* CFrame.new(0, -sink, 0)
					* (
						if swing ~= CFrame.identity
							then rel[i] * shoulder * swing * shoulder:Inverse()
							else rel[i]
					)
			end
		end
		if t >= nextSmash and t < dur then
			nextSmash += every
			side = -side
			local hit = foot + f * 3 * S + base.RightVector * side * 1.7 * S
			K.disc(hit + UP * 0.3, UP, 3 * S, if an then WHITE else CYAN, 0.35, 0.3)
			FxLib.emit("quickdrop", CHROME, hit + UP, 3, UP)
			shakeAt(hit, false)
		end
	end))
end

---------------------------------------------------------------------------
-- One Mimic result (CombatClient): K the kinds (CAST, TICK, END...), pos the robots' drawn positions. True when the
-- caller should hit-stop (the hammers, an ambush, the giant's melt).
---------------------------------------------------------------------------
function MimicFx.result(row: any, r: any, K: { [string]: number }, pos: (number) -> Vector3?): boolean
	if not row or row.set ~= "Mimic" then
		return false
	end
	local Kit = AbilityFx.kit()
	local hits = r.h or {}
	local at = r.c or r.o
	local stop = false
	if r.k == K.CAST then
		if row.mimicGiant and at then
			giant(r.a, at, r.d or Vector3.new(0, 0, -1), r.mk, r.dur or row.duration or 6, nil)
			shakeAt(at, true)
		end
		if r.hm and at then
			-- Blade Arms at a full charge: the hammers slam the street
			local h1 = hits[1]
			local where = (h1 and pos(h1[1])) or (at + (r.d or Vector3.zero) * 6)
			if Kit then
				Kit.disc(where - UP * 2, UP, 6, CHROME, 0.35, 0.4)
			end
			shakeAt(where, true)
			stop = true
		end
		if r.ab and at then
			-- out of the guise: the copied visor shatters in red as the hero strikes
			if Kit then
				for i = 1, FxLib.pieces(4) do
					local shard = Kit.part(Vector3.new(0.4, 0.15, 0.08), CFrame.new(at + UP * 1.6), EYE)
					local out = Vector3.new(math.cos(i * 1.9), 0.6, math.sin(i * 1.9)).Unit
					Kit.fade(
						shard,
						0.35,
						{ CFrame = CFrame.new(at + UP * 1.6 + out * 3) * CFrame.Angles(i, i, 0) }
					)
				end
			end
			stop = true
		end
		if r.ef and at and Kit then
			-- Echo Shot: the echoed family's flash at the hand (an ally's path colour when it was theirs)
			local fam = MimicRules.familyOf(M, r.ef)
			local set = r.es and A.sets[r.es]
			local c = if set and A.setColor[set] then rgb(A.setColor[set], CYAN) else CYAN
			local d = r.d or Vector3.new(0, 0, -1)
			if fam == "blast" then
				Kit.disc(at + d * 2, d, 3, c, 0.3, 0.2)
			elseif fam == "slam" then
				Kit.disc(at - UP * 2.4, UP, 4, c, 0.3, 0.2)
			elseif fam == "shot" then
				Kit.beam(at + d, at + d * 5, 0.25, c, 0.15)
			end
		end
	elseif r.k == K.END and at then
		if row.mimicGiant then
			endGiant(r.a, true)
			shakeAt(at, true)
			Juice.move(row.id, "done", at) -- the copy melts in one crash
			stop = true
		elseif row.skin then
			local skin = MimicRules.skinOf(M, r.sk)
			local s = skin and M.skins[skin]
			local c = rgb(s and s.color, CHROME)
			if r.sh then
				-- Shed Skin: the old skin bursts off in a spray of what it was made of
				shakeAt(at, false)
				Juice.move(row.id, "done", at)
				if Kit then
					Kit.disc(at, UP, (r.r or 6) + 2, WHITE, 0.3, 0.2)
				end
				FxLib.emit("quickdrop", c, at, 4)
				stop = true
			elseif Kit then
				-- the slap: a splash in the new skin's colour round the hand
				Kit.disc(at + UP * 0.2, UP, r.r or row.radius or 8, c, 0.35, 0.15)
			end
		end
	end
	return stop
end

function MimicFx.init()
	-- the skins and guises: a few times a second is enough for a recolour (cheap on phones)
	local acc = 0
	RunService.Heartbeat:Connect(FrameProf.wrap("MimicFx", function(dt: number)
		acc += dt
		if acc < 0.2 then
			return
		end
		acc = 0
		refresh()
	end))
	Players.PlayerRemoving:Connect(function(p)
		restore(p)
	end)
end

return MimicFx
