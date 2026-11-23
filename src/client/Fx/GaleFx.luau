-- GaleFx: the Gale path's moments that are more than one cast's look (Elemental, 2026-11-23; Hero Pass season 2's
-- free path, Update 2: "a new power set each season"). CombatClient hands it every Gale result.
-- * Calm Eye: a cyclone of wind streaks turns round the hero while it lasts (the nearest Config.Fx.gale.eyes heroes
--   per preset, your own always, eyeStreaks streaks each); the eye's burst at the end shakes the camera.
-- * Howling Funnel: pieces of street whirl round the travelling funnel (debris per preset) on GaleRules.orbitSpot,
--   centred where GaleRules.driftAt puts the server's field, so every device's funnel stands where it hits; each tick
--   rumbles, the collapse shakes hard and hit-stops.
-- * Low Pressure: streaks of air rush into the pocket while it pulls (inrush per preset); the air rushing back thumps.
-- * Updraft's slam and Pressure Front's wall shake the camera.
-- Everything comes out of FxLib's budgets per preset and is part-built (PLACEHOLDER ART until the VFX pass). One
-- RenderStepped step moves the live pieces; with nothing live it returns at once.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local GaleRules = require(Shared:WaitForChild("GaleRules"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)
local Juice = require(script.Parent.Juice) -- each move's own sound rows (Config.Audio.moves), capped at moveCap
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local GaleFx = {}

local GF = Config.Fx.gale
local AIR = Color3.fromRGB(GF.air[1], GF.air[2], GF.air[3])
local SKY = Color3.fromRGB(GF.sky[1], GF.sky[2], GF.sky[3])
local GRIT = Color3.fromRGB(150, 140, 125)
local UP = Vector3.new(0, 1, 0)
local player = Players.LocalPlayer

local function cap(t: { [string]: number }): number
	return t[QualityController.name] or t.medium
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

-- the camera shake for a Gale moment at `at`, fading with distance (CameraController drops it with Reduce motion or
-- Camera motion Off)
local function shakeAt(at: Vector3, big: boolean)
	local me = myPos()
	if not me then
		return
	end
	local k = 1 - math.clamp((at - me).Magnitude / 110, 0, 1)
	if k > 0 then
		CameraController.shake(
			GF.shake[1] * (if big then 1.5 else 0.7),
			GF.shake[2] * k * (if big then 1.6 else 0.6)
		)
	end
end

---------------------------------------------------------------------------
-- Live pieces: Calm Eye cyclones on heroes, the funnel's debris, Low Pressure's inrush
---------------------------------------------------------------------------
type Live = {
	kind: string, -- "eye", "funnel", "inrush"
	parts: { BasePart },
	born: number,
	untilT: number,
	userId: number?,
	c: Vector3, -- the centre where it started
	dx: number,
	dz: number,
	radius: number,
}
local live: { Live } = {}

local function eyesShown(): number
	local n = 0
	for _, l in live do
		if l.kind == "eye" then
			n += 1
		end
	end
	return n
end

local function drop(l: Live)
	for _, p in l.parts do
		p:Destroy()
	end
	table.clear(l.parts)
end

local function rootOf(userId: number?): BasePart?
	local p = userId and Players:GetPlayerByUserId(userId)
	local char = p and p.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function make(n: number, size: Vector3, color: Color3): { BasePart }
	local Kit = AbilityFx.kit()
	local out = {}
	if not Kit then
		return out
	end
	for i = 1, FxLib.pieces(n) do
		local p = Kit.part(size, CFrame.new(), if i % 2 == 0 then SKY else color)
		p.Transparency = 0.3
		table.insert(out, p)
	end
	return out
end

local function step()
	if #live == 0 then
		return
	end
	local now = os.clock()
	local i = 1
	while i <= #live do
		local l = live[i]
		if now >= l.untilT then
			drop(l)
			table.remove(live, i)
			continue
		end
		local t = now - l.born
		local n = #l.parts
		if l.kind == "eye" then
			local root = rootOf(l.userId)
			if not root then
				drop(l)
				table.remove(live, i)
				continue
			end
			local feet = root.Position - Vector3.new(0, 2.6, 0)
			for k, p in l.parts do
				local ox, oy, oz = GaleRules.orbitSpot(k, n, l.radius, 6, t, 1.6)
				local at = feet + Vector3.new(ox, oy, oz)
				p.CFrame = CFrame.lookAt(at, feet + Vector3.new(0, oy, 0)) * CFrame.Angles(0, math.rad(90), 0)
			end
		elseif l.kind == "funnel" then
			local row = Config.Abilities.list.HowlingFunnel
			local x, z = GaleRules.driftAt(l.c.X, l.c.Z, l.dx, l.dz, row.drift or 0, row.driftMax or 0, t)
			local foot = Vector3.new(x, l.c.Y, z)
			for k, p in l.parts do
				local ox, oy, oz = GaleRules.orbitSpot(k, n, l.radius, GF.funnelHeight * 0.8, t, GF.spin)
				p.CFrame = CFrame.new(foot + Vector3.new(ox, oy, oz)) * CFrame.Angles(t * 3 + k, t * 2, k)
			end
		else -- inrush: streaks fall into the pocket again and again
			for k, p in l.parts do
				local a = k / math.max(1, n) * math.pi * 2 + t
				local s = 1 - ((t * 1.6 + k / math.max(1, n)) % 1)
				local at = l.c
					+ Vector3.new(math.cos(a), 0.4 + math.sin(a * 2) * 0.3, math.sin(a)) * l.radius * s
				p.CFrame = CFrame.lookAt(at, l.c)
			end
		end
		i += 1
	end
end

local function add(l: Live)
	if #l.parts == 0 then
		return
	end
	table.insert(live, l)
end

---------------------------------------------------------------------------
-- One Gale result (CombatClient): K the kinds. True when the caller should hit-stop (a big impact).
---------------------------------------------------------------------------
function GaleFx.result(row: any, r: any, K: { [string]: number }, _pos: (number) -> Vector3?): boolean
	if not row or row.set ~= "Gale" then
		return false
	end
	local hits = r.h or {}
	local now = os.clock()
	if r.k == K.CAST then
		if row.swirl then
			-- Calm Eye: a cyclone round the hero for the field's life (the nearest few per preset, your own always)
			local root = rootOf(r.a)
			local me = myPos()
			local near = root and me and (root.Position - me).Magnitude < 160
			if root and (r.a == player.UserId or (near and eyesShown() < cap(GF.eyes))) then
				add({
					kind = "eye",
					parts = make(cap(GF.eyeStreaks), Vector3.new(0.12, 0.12, 2.4), AIR),
					born = now,
					untilT = now + (r.dur or row.duration or 5),
					userId = r.a,
					c = root.Position,
					dx = 0,
					dz = -1,
					radius = (row.radius or 11) * 0.75,
				})
			end
		elseif row.drift and r.c then
			-- Howling Funnel: street debris whirls round the funnel as it travels (the server's own cars and props
			-- fly on their own; these are the grit, signs and bricks drawn on every device)
			local d = r.d or Vector3.new(0, 0, -1)
			local dx, dz = GaleRules.flat(d.X, d.Z)
			add({
				kind = "funnel",
				parts = make(cap(GF.debris), Vector3.new(0.9, 0.6, 1.1), GRIT),
				born = now,
				untilT = now + (r.dur or row.duration or 4),
				c = r.c,
				dx = dx,
				dz = dz,
				radius = (r.r or row.radius or 22) * 0.45,
			})
		elseif row.status == "pull" and r.c then
			-- Low Pressure: the air is torn into the pocket while it pulls
			add({
				kind = "inrush",
				parts = make(cap(GF.inrush), Vector3.new(0.1, 0.1, 2), AIR),
				born = now,
				untilT = now + (r.dur or row.duration or 2),
				c = r.c + UP,
				dx = 0,
				dz = -1,
				radius = r.r or row.radius or 14,
			})
		elseif row.shape == "line" and #hits > 0 then
			-- Pressure Front's wall lands: a shake and a hit-stop
			local h1 = hits[1]
			shakeAt(Vector3.new(h1[5], h1[6], h1[7]), false)
			return true
		end
	elseif r.k == K.TICK and row.slot == "super" and r.c then
		shakeAt(r.c, false) -- the funnel howls past
	elseif r.k == K.END and r.c then
		if row.slot == "super" then
			shakeAt(r.c, true)
			Juice.move(row.id, "done", r.c) -- the funnel's collapse
			FxLib.emit("swirlmote", GRIT, r.c, 6)
			return true
		elseif row.status == "pull" then
			shakeAt(r.c, false)
			Juice.move(row.id, "done", r.c) -- the air rushing back
			return #hits > 0
		elseif row.status == "knockup" then
			shakeAt(r.c, false) -- Updraft's robots crash down
			return #hits > 0
		elseif row.swirl then
			shakeAt(r.c, false) -- Eye Burst
		end
	end
	return false
end

function GaleFx.init()
	Players.PlayerRemoving:Connect(function(p)
		for k = #live, 1, -1 do
			if live[k].userId == p.UserId then
				drop(live[k])
				table.remove(live, k)
			end
		end
	end)
	RunService.RenderStepped:Connect(FrameProf.wrap("GaleFx", step))
end

return GaleFx
