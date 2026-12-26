-- MorphFx: the Morph path's bodies on every device (Shapeshifter, 2026-11-21; Config.Morph, Shared.MorphRules).
-- * Forms: a player whose Form attribute is a Morph form (the server's HeroService.setForm: one string a player, so
--   a form costs the network almost nothing) wears that creature's shell: its Blender meshes (Config.MorphArt,
--   art/blender/morph.py, ReplicatedStorage.Art.Morph; nate 2026-11-22: "the animals dont look good") painted the
--   hero's Morph colour under their baked overlay maps, once every mesh of that form is imported (all or nothing,
--   MorphRules.artReady), else Config.Morph's few welded parts (PLACEHOLDER ART fallback), and the hero's own body is
--   hidden on this device only
--   (LocalTransparencyModifier). The shells walk (legs swing with the speed), flap, sway and wave a little each
--   frame; no shadows, no collision, no queries. Your own form always draws; other players' nearest
--   Config.Morph.draw[preset] do (QualityController), the rest show the hero as it is.
-- * Many Arms: while a player's Aura carries the arms bit, the extra tendril arms sprout out of its back (2 a pair of
--   the buff's value) and jab in turn.
-- * The morph burst: every change of form, in or out, pops in a cartoon puff of the Morph colours with a spiral twist
--   (and its sound) where the hero stands, so a shift always reads.
-- * result (CombatClient): Tendril Grab's snatch of a car or prop draws the tendril to it, a swing with the extra arms
--   pops their punches, and the big landings (the Prowler's pounce, the Ramhorn's charge, the Chimera's slam) ask
--   for a beat of hit-stop. Per-frame work is under FrameProf "MorphFx".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local MorphRules = require(Shared:WaitForChild("MorphRules"))
local MeshFix = require(Shared:WaitForChild("MeshFix"))

local AudioController = require(script.Parent.Parent.Controllers.AudioController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local State = require(script.Parent.Parent.State)
local AbilityFx = require(script.Parent.AbilityFx)
local CombatFx = require(script.Parent.CombatFx)
local FxLib = require(script.Parent.FxLib)

local MorphFx = {}

local M = Config.Morph
local ART = Config.MorphArt
local ARMS_BIT = 524288 -- HeroService.AURA.arms
local UP = Vector3.new(0, 1, 0)
local REFRESH = 0.5 -- seconds between the body-hiding and scale checks

type Piece = {
	part: BasePart,
	weld: Weld,
	rest: CFrame,
	anim: string?,
	size: Vector3,
	at: Vector3,
	pivot: Vector3?,
}
type Shell = {
	form: string?,
	arms: number,
	char: Model,
	scale: number,
	pieces: { Piece },
	hidden: { Instance },
	phase: number,
	check: number,
}
local shells: { [Player]: Shell } = {}
local lastForm: { [Player]: string } = {}
local folder: Folder? = nil

local function shellFolder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local made = Instance.new("Folder")
	made.Name = "MorphShells"
	made.Parent = Workspace
	folder = made
	return made
end

local function colors(p: Player): { [string]: Color3 }
	local main = CombatFx.colorOf("Morph", p.UserId)
	local a = Config.Fx.paths.Morph.accent
	local T = M.tones
	return {
		main = main,
		dark = main:Lerp(Color3.new(0, 0, 0), T.dark),
		belly = main:Lerp(Color3.new(1, 1, 1), T.belly),
		accent = Color3.fromRGB(a[1], a[2], a[3]),
		eye = Color3.fromRGB(T.eye[1], T.eye[2], T.eye[3]),
		horn = Color3.fromRGB(T.horn[1], T.horn[2], T.horn[3]),
	}
end

local function bodyScale(char: Model): number
	local ok, s = pcall(function()
		return char:GetScale()
	end)
	return if ok and type(s) == "number" then s else 1
end

local function hide(list: { Instance }, on: boolean)
	for _, d in list do
		if d.Parent then
			(d :: any).LocalTransparencyModifier = if on then 1 else 0
		end
	end
end

local function hideable(char: Model): { Instance }
	local out = {}
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(out, d)
		end
	end
	return out
end

local function addPieces(
	out: { Piece },
	rows: { any },
	anchor: BasePart,
	k: number,
	tones: { [string]: Color3 },
	limit: number?
)
	for i, row in rows do
		if limit and i > limit then
			break
		end
		local shape, size, at, rot, tone, anim = row[1], row[2], row[3], row[4], row[5], row[6]
		local p: BasePart
		if shape == "Wedge" then
			p = Instance.new("WedgePart")
		else
			local q = Instance.new("Part")
			q.Shape = if shape == "Ball"
				then Enum.PartType.Ball
				elseif shape == "Cylinder" then Enum.PartType.Cylinder
				else Enum.PartType.Block
			p = q
		end
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false -- phones: a shell never adds shadows
		p.Material = if tone == "eye" then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Color = tones[tone] or tones.main
		local sz = Vector3.new(size[1], size[2], size[3]) * k
		p.Size = sz
		local pos = Vector3.new(at[1], at[2], at[3]) * k
		local rest = CFrame.new(pos)
		if rot then
			rest *= CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
		end
		p.Name = "Morph_" .. (anim or tone)
		p.CFrame = anchor.CFrame * rest
		local w = Instance.new("Weld")
		w.Part0 = anchor
		w.Part1 = p
		w.C0 = rest
		w.Parent = p
		p.Parent = shellFolder()
		table.insert(out, { part = p, weld = w, rest = rest, anim = anim, size = sz, at = pos })
	end
end

-- the imported creature meshes (ReplicatedStorage.Art.Morph), found once each
local found: { [string]: MeshPart } = {}
local function source(name: string): MeshPart?
	local hit = found[name]
	if hit and hit.Parent then
		return hit
	end
	local art = ReplicatedStorage:FindFirstChild("Art")
	local set = art and art:FindFirstChild(ART.set)
	local src = set and set:FindFirstChild(name, true)
	if src and src:IsA("MeshPart") then
		found[name] = src
		return src
	end
	return nil
end

local function hasMesh(name: string): boolean
	return source(name) ~= nil
end

-- A form's (or the arms') Blender meshes welded to the anchor, painted the hero's colour: each keeps its baked
-- SurfaceAppearance as an overlay (the map's alpha shows the part colour below, so any tint gets the same stripes,
-- belly, eyes and horns). The first `limit` rows only (the arms by the buff).
local function addMeshes(
	out: { Piece },
	rows: { any },
	anchor: BasePart,
	k: number,
	tint: Color3,
	limit: number?
)
	local turn = MeshFix.turn(ART.set)
	for i, m in rows do
		if limit and i > limit then
			break
		end
		local src = source(m.name)
		if not src then
			continue
		end
		local p = MeshFix.clone(src)
		for _, c in p:GetChildren() do
			if c:IsA("SurfaceAppearance") then
				pcall(function()
					c.AlphaMode = Enum.AlphaMode.Overlay
				end)
			else
				c:Destroy()
			end
		end
		p.Anchored = false
		p.Massless = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false -- phones: a shell never adds shadows
		p.Material = Enum.Material.SmoothPlastic
		p.Color = tint
		local sz = Vector3.new(m.size[1], m.size[2], m.size[3]) * k
		p.Size = sz
		local pos = Vector3.new(m.offset[1], m.offset[2], m.offset[3]) * k
		local rest = CFrame.new(pos) * turn
		p.Name = "Morph_" .. m.name
		p.CFrame = anchor.CFrame * rest
		local w = Instance.new("Weld")
		w.Part0 = anchor
		w.Part1 = p
		w.C0 = rest
		w.Parent = p
		p.Parent = shellFolder()
		local pv = m.pivot and Vector3.new(m.pivot[1], m.pivot[2], m.pivot[3]) * k
		table.insert(out, { part = p, weld = w, rest = rest, anim = m.anim, size = sz, at = pos, pivot = pv })
	end
end

local function drop(p: Player)
	local s = shells[p]
	shells[p] = nil
	if s then
		hide(s.hidden, false)
		for _, pc in s.pieces do
			pc.part:Destroy()
		end
	end
end

local function build(p: Player, form: string?, arms: number): Shell?
	local char = p.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not char or not root or not root:IsA("BasePart") then
		return nil
	end
	local k = bodyScale(char)
	local tones = colors(p)
	local s: Shell = {
		form = form,
		arms = arms,
		char = char,
		scale = k,
		pieces = {},
		hidden = {},
		phase = 0,
		check = os.clock() + REFRESH,
	}
	local f = form and M.forms[form]
	if f then
		if MorphRules.artReady(ART, form, hasMesh) then
			addMeshes(s.pieces, ART.forms[form :: string], root, k, tones.main)
		else
			addPieces(s.pieces, f.shell, root, k, tones)
		end
		s.hidden = hideable(char)
		hide(s.hidden, true)
	end
	local torso = char:FindFirstChild("UpperTorso")
	if arms > 0 and not f and torso and torso:IsA("BasePart") then
		-- the extra arms ride on the hero's own body (a form's shell already is the body)
		if MorphRules.artReady(ART, "arms", hasMesh) then
			addMeshes(s.pieces, ART.forms.arms, torso, k, tones.main, MorphRules.artCount(ART, "arms", arms))
		else
			addPieces(s.pieces, M.armShell, torso, k, tones, math.min(#M.armShell, arms * 4))
		end
	end
	shells[p] = s
	return s
end

-- a cartoon puff of the Morph colours with a spiral twist and a pop where the hero changed shape
local function burst(p: Player, at: Vector3, big: number)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local cam = Workspace.CurrentCamera
	if cam and (cam.CFrame.Position - at).Magnitude > M.burst.range then
		return
	end
	local B = M.burst
	local tones = colors(p)
	local r = B.radius * big
	local n = FxLib.pieces(B.puffs)
	for i = 1, n do
		local a = i / n * math.pi * 2
		local off = Vector3.new(math.cos(a), 0.3 + (i % 2) * 0.5, math.sin(a)) * r * 0.5
		local puff = K.part(
			Vector3.one * 1.2 * big,
			CFrame.new(at + off),
			if i % 2 == 0 then tones.accent else tones.belly,
			Enum.PartType.Ball
		)
		puff.Material = Enum.Material.SmoothPlastic
		TweenService:Create(puff, TweenInfo.new(B.time * 0.6, Enum.EasingStyle.Quint), {
			Size = Vector3.one * 2.6 * big,
			CFrame = CFrame.new(at + off * 1.6 + Vector3.new(0, 0.6, 0)),
		}):Play()
		K.fade(puff, B.time, { Size = Vector3.one * 0.4 }, B.time * 0.6)
	end
	-- the spiral: two thin bands twisting up round the body
	for k = 0, 1 do
		local band = K.part(
			Vector3.new(0.25, 0.25, r * 1.6),
			CFrame.new(at) * CFrame.Angles(0, k * math.pi, 0),
			tones.main
		)
		TweenService:Create(band, TweenInfo.new(B.time, Enum.EasingStyle.Quad), {
			CFrame = CFrame.new(at + Vector3.new(0, 2.4 * big, 0))
				* CFrame.Angles(0, k * math.pi + math.pi * 1.5, 0.4),
		}):Play()
		K.fade(band, B.time * 0.5, nil, B.time * 0.6)
	end
	K.disc(at - Vector3.new(0, 2.6 * big, 0), UP, r, tones.accent, 0.3, 0.12)
	FxLib.emit("puff", tones.belly, at, 3)
	FxLib.emit("fur", tones.main, at, 2)
	AudioController.playSpec(Config.Audio.paths.Morph.cast, at)
end

-- one frame of a drawn shell's motion
local function animate(s: Shell, root: BasePart, dt: number, now: number)
	local v = root.AssemblyLinearVelocity
	local flat = Vector3.new(v.X, 0, v.Z).Magnitude
	local walk = math.clamp(flat / 14, 0, 1)
	s.phase += dt * (4 + flat * 0.35)
	local swing = math.sin(s.phase) * math.rad(32) * walk
	local flap = math.sin(now * (if flat > 4 then 11 else 6)) * math.rad(30)
	local sway = math.sin(now * 3) * math.rad(14)
	for _, pc in s.pieces do
		local a = pc.anim
		if not a then
			continue
		end
		local c = pc.rest
		if string.sub(a, 1, 3) == "leg" then
			local n = tonumber(string.sub(a, 4)) or 1
			local sign = if n == 1 or n == 4 then 1 else -1 -- diagonal pairs step together
			local pivot = CFrame.new(pc.pivot or (pc.at + Vector3.new(0, pc.size.Y / 2, 0)))
			c = pivot * CFrame.Angles(swing * sign, 0, 0) * pivot:Inverse() * pc.rest
		elseif a == "wingL" or a == "wingR" then
			local sign = if a == "wingL" then 1 else -1
			local pivot = CFrame.new(pc.pivot or Vector3.new(sign * -0.9 * s.scale, pc.at.Y, pc.at.Z))
			c = pivot * CFrame.Angles(0, 0, flap * sign) * pivot:Inverse() * pc.rest
		elseif a == "tail" then
			local pivot = CFrame.new(pc.pivot or Vector3.new(0, pc.at.Y, pc.at.Z - pc.size.Z / 2))
			c = pivot * CFrame.Angles(0, sway, 0) * pivot:Inverse() * pc.rest
		elseif string.sub(a, 1, 3) == "seg" then
			local n = tonumber(string.sub(a, 4)) or 1
			c = CFrame.new(math.sin(now * 5 - n * 0.9) * 0.35 * n * s.scale * 0.5, 0, 0) * pc.rest
		elseif string.sub(a, 1, 3) == "arm" then
			local n = tonumber(string.sub(a, 4)) or 1
			local jab = math.max(0, math.sin(now * 7 + n * 1.7)) * 0.8 * s.scale
			c = CFrame.new(0, 0, -jab) * pc.rest
		end
		pc.weld.C0 = c
	end
end

local function step(dt: number)
	local now = os.clock()
	local cam = Workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else Vector3.zero
	local me = Players.LocalPlayer
	local list = {}
	local wants: { [Player]: { form: string?, arms: number } } = {}
	for _, p in Players:GetPlayers() do
		local raw = p:GetAttribute("Form")
		local form = if MorphRules.isForm(M, raw) then raw :: string else nil
		-- the morph burst on every change of a Morph form, in or out
		local key = if type(raw) == "string" then raw else ""
		local was = lastForm[p]
		if was ~= nil and was ~= key and (MorphRules.isForm(M, was) or form ~= nil) then
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				burst(p, root.Position, if key == "chimera" or was == "chimera" then 2 else 1)
			end
		end
		lastForm[p] = key
		local aura = p:GetAttribute("Aura")
		local arms = 0
		if type(aura) == "number" and bit32.band(aura, ARMS_BIT) ~= 0 then
			arms = if p == me then math.floor(State.buff("arms") + 0.5) else 2
			arms = math.max(1, arms)
		end
		if form or arms > 0 then
			local char = p.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local d = root.Position - eye
				table.insert(list, { p, d:Dot(d), p == me })
				wants[p] = { form = form, arms = arms }
			end
		end
	end
	local draw = MorphRules.drawSet(M, QualityController.name, list)
	for p in shells do
		if not draw[p] then
			drop(p)
		end
	end
	for p in draw do
		local w = wants[p]
		local s = shells[p]
		if s and (s.form ~= w.form or s.arms ~= w.arms or s.char ~= p.Character) then
			drop(p)
			s = nil
		end
		if s and now >= s.check then
			-- the server's scale lands after the attribute (the Chimera grows), and new accessories come on: rebuild
			-- or hide them now and then, never every frame
			s.check = now + REFRESH
			if math.abs(bodyScale(s.char) - s.scale) > 0.05 then
				drop(p)
				s = nil
			elseif s.form then
				s.hidden = hideable(s.char)
				hide(s.hidden, true)
			end
		end
		if not s then
			s = build(p, w.form, w.arms)
		end
		local root = s and s.char:FindFirstChild("HumanoidRootPart")
		if s and root and root:IsA("BasePart") then
			animate(s, root, dt, now)
		end
	end
end

-- One Morph result (CombatClient.onResult). Returns true when the caster's big landing wants a beat of hit-stop.
function MorphFx.result(row: any, r: any, K: any): boolean
	if not row then
		return false
	end
	local kit = AbilityFx.kit()
	if r.ar and r.c and kit then
		-- a swing with the extra arms: their fists pop round the swing (Many Arms: hold and punch at once)
		local tones = colors(Players:GetPlayerByUserId(r.a) or Players.LocalPlayer)
		for i = 1, FxLib.pieces(math.min(6, r.ar * 2)) do
			local a = i * 2.1
			local at = r.c + Vector3.new(math.cos(a) * 2.5, 1 + (i % 2), math.sin(a) * 2.5)
			local fist = kit.part(Vector3.one * 0.9, CFrame.new(at), tones.accent, Enum.PartType.Ball)
			fist.Material = Enum.Material.SmoothPlastic
			kit.fade(fist, 0.18, { Size = Vector3.one * 1.6 }, i * 0.04)
		end
	end
	if row.set ~= "Morph" then
		return false
	end
	if r.k == K.CAST and r.yk == 1 and r.e and r.o and kit then
		-- Tendril Grab's snatch: the tendril stretches to the car or prop it hauls in (ThrowFly flies the thing)
		local tones = colors(Players:GetPlayerByUserId(r.a) or Players.LocalPlayer)
		kit.beam(r.o, r.e, 0.5, tones.main, 0.45)
		kit.beam(r.o, r.e, 0.18, tones.accent, 0.45)
		return false
	end
	if row.id == "ProwlerShift" and r.k == K.LAND then
		return #(r.h or {}) > 0
	elseif row.id == "RamhornCharge" and r.k == K.CAST then
		return #(r.h or {}) > 0
	elseif row.slot == "super" and r.k == K.END then
		return true
	end
	return false
end

function MorphFx.init()
	Players.PlayerRemoving:Connect(function(p)
		drop(p)
		lastForm[p] = nil
	end)
	RunService.Heartbeat:Connect(FrameProf.wrap("MorphFx", step))
end

return MorphFx
