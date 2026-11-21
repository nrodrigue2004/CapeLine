-- SoundFx: the Sound path's moments that are more than one cast's look (Elemental, 2026-11-21; nate: "I feel like we
-- are missing shapeshifting, sound, energy, magnetism", the Mix pick). CombatClient hands it every Sound result and
-- every robot hit on a hero.
-- * every Sound hit: a sound-wave ring stands on the robot and the camera shakes, strong up close and fading with
--   distance (Shared.SoundRules.shake, Config.Fx.sound.shake); CameraController drops every shake with Reduce motion
--   or Camera motion Off.
-- * Echo Pulse: the ping's ring races out to its whole radius, and on the caster's and its squad mates' devices
--   every robot it found is outlined through walls (a Highlight, AlwaysOnTop) for the reveal time; at most the
--   preset's cap at once (Config.Fx.sound.reveal), the nearest first (SoundRules.revealPick).
-- * Sonic Shield: a ringing dome rides on the hero for its time and pulses; a robot shot that lands on it bounces
--   back: a deflect flash where it hit and a ring of air flying back to the robot (the server sends the damage back:
--   HeroService.Reflected).
-- * Resonance: the hum's shiver bands climb round the spot every beat until it shatters (the END record).
-- * Bassquake's rings shake the camera one beat after another, harder at the last.
-- Everything comes out of FxLib's budgets per preset and is part-built (PLACEHOLDER ART until the VFX pass).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))
local SoundRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("SoundRules"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)
local Juice = require(script.Parent.Juice) -- each move's own sound rows (Config.Audio.moves), capped at moveCap
local CameraController = require(script.Parent.Parent.Controllers.CameraController)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local SquadClient = require(script.Parent.Parent.Controllers.SquadClient)

local SoundFx = {}

local A = Config.Abilities
local SF = Config.Fx.sound
local UP = Vector3.new(0, 1, 0)
local WHITE = Color3.new(1, 1, 1)
local player = Players.LocalPlayer

local function colors(): (Color3, Color3)
	local c = A.setColor.Sound
	local a = Config.Fx.paths.Sound.accent
	return Color3.fromRGB(c[1], c[2], c[3]), Color3.fromRGB(a[1], a[2], a[3])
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

local function charOf(userId: number): Model?
	local p = Players:GetPlayerByUserId(userId)
	return p and p.Character
end

-- the camera shake for a Sound hit at `at` (big: a super's ring, a shatter)
local function shakeAt(at: Vector3, big: boolean)
	local me = myPos()
	if not me then
		return
	end
	local t, amount = SoundRules.shake(SF.shake, (at - me).Magnitude, big)
	if amount > 0 then
		CameraController.shake(t, amount)
	end
end
SoundFx.shakeAt = shakeAt

-- a sound-wave ring standing on a hit, facing the camera
local function waveRing(at: Vector3, color: Color3, big: boolean?)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local cf = K.facing(at)
	K.disc(at, cf.LookVector, SF.ring.size * (if big then 2.2 else 1), color, SF.ring.life, 0.1)
	FxLib.emit("ripple", color, at, 1)
end

---------------------------------------------------------------------------
-- Echo Pulse: outlines through walls (a small pool of Highlights, never near Roblox's 31)
---------------------------------------------------------------------------
local pool: { Highlight } = {}
local busy: { [Highlight]: number } = {}
local folder: Folder? = nil

local function highlight(): Highlight?
	local cap = SF.reveal[QualityController.name] or SF.reveal.medium
	local now = os.clock()
	for _, h in pool do
		if (busy[h] or 0) <= now then
			return h
		end
	end
	if #pool >= cap then
		return nil
	end
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "SoundEchoes"
		f.Parent = Workspace
		folder = f
	end
	local _, accent = colors()
	local h = Instance.new("Highlight")
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.FillColor = accent
	h.FillTransparency = 0.75
	h.OutlineColor = accent
	h.OutlineTransparency = 0
	h.Enabled = false
	h.Parent = folder
	table.insert(pool, h)
	return h
end

local function reveal(ids: { number }, dur: number, modelOf: (number) -> Model?)
	local now = os.clock()
	for _, id in ids do
		local m = modelOf(id)
		local h = m and highlight()
		if h and m then
			h.Adornee = m
			h.Enabled = true
			busy[h] = now + dur
			task.delay(dur, function()
				if (busy[h] or 0) <= os.clock() + 0.05 then
					h.Enabled = false
					h.Adornee = nil
				end
			end)
		end
	end
end

local function mates(): { [number]: boolean }
	local out = {}
	for _, p in Players:GetPlayers() do
		if p ~= player and SquadClient.isMate(p) then
			out[p.UserId] = true
		end
	end
	return out
end

---------------------------------------------------------------------------
-- Sonic Shield: the dome on the hero, and the shots it throws back
---------------------------------------------------------------------------
local shields: { [number]: number } = {} -- userId -> until

local function shieldDome(userId: number, dur: number, color: Color3, accent: Color3)
	local char = charOf(userId)
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local K = AbilityFx.kit()
	if not root or not K then
		return
	end
	local dome = K.part(Vector3.one * SF.shield.radius * 2, root.CFrame, color, Enum.PartType.Ball)
	dome.Material = Enum.Material.ForceField
	dome.Transparency = 0.35
	local start = os.clock()
	local nextPulse = start
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("SoundFx", function()
		local now = os.clock()
		if now - start >= dur or not dome.Parent or not root.Parent then
			conn:Disconnect()
			if dome.Parent then
				K.fade(dome, 0.2, { Size = Vector3.one * SF.shield.radius * 2.6 })
			end
			return
		end
		dome.CFrame = root.CFrame
		if now >= nextPulse then
			nextPulse = now + SF.shield.pulse
			K.disc(root.Position, UP, SF.shield.radius * 1.1, accent, 0.3, 0.06)
		end
	end))
	task.delay(dur + 0.5, function()
		if dome.Parent then
			dome:Destroy()
		end
	end)
end

-- A robot's hit landed on hero `userId` at `at` (from the robot's spot): a shielded hero's dome throws it back
function SoundFx.heroHit(userId: number, at: Vector3, from: Vector3?)
	local untilT = shields[userId]
	if not untilT or os.clock() > untilT then
		return
	end
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local color, accent = colors()
	waveRing(at, accent, false)
	if from then
		-- the bounced shot: a ring of air flies back down the shot's line to the robot
		local t = math.clamp((from - at).Magnitude / 200, 0.06, 0.3)
		for k = 0, 1 do
			local r = K.part(
				Vector3.new(0.15, 2 - k * 0.6, 2 - k * 0.6),
				CFrame.new(at),
				if k == 0 then color else accent,
				Enum.PartType.Cylinder
			)
			r.Transparency = 0.15
			local look = (from - at).Unit
			r.CFrame = CFrame.lookAt(at, at + look) * CFrame.Angles(0, math.rad(90), 0)
			TweenService:Create(
				r,
				TweenInfo.new(t, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, k * 0.03),
				{
					CFrame = CFrame.lookAt(from, from + look) * CFrame.Angles(0, math.rad(90), 0),
				}
			):Play()
			K.fade(r, 0.1, nil, t + k * 0.03)
		end
		task.delay(t, function()
			waveRing(from, color, false)
		end)
	end
	if userId == player.UserId then
		shakeAt(at, false)
	end
end

---------------------------------------------------------------------------
-- Resonance: the hum's shiver bands climb round the spot until it shatters
---------------------------------------------------------------------------
local function hum(c: Vector3, radius: number, dur: number, color: Color3, accent: Color3)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local bands = SF.hum.bands[QualityController.name] or SF.hum.bands.medium
	local steps = math.floor(dur / SF.hum.every)
	for k = 0, steps - 1 do
		task.delay(k * SF.hum.every, function()
			-- the shiver grows as the hum nears its peak
			local grow = 0.5 + 0.5 * k / math.max(1, steps - 1)
			for b = 1, FxLib.pieces(bands) do
				local y = (b - 0.5) * 3
				local ring = K.part(
					Vector3.new(0.12, radius * 2 * grow, radius * 2 * grow),
					CFrame.new(c + Vector3.new(0, y, 0)) * CFrame.Angles(0, 0, math.rad(90)),
					if b % 2 == 0 then accent else color,
					Enum.PartType.Cylinder
				)
				ring.Material = Enum.Material.ForceField
				K.fade(ring, SF.hum.every * 1.2, {
					CFrame = CFrame.new(c + Vector3.new(0, y + 1.2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				})
			end
			if k % 2 == 0 then
				FxLib.emit("dust", Color3.fromRGB(160, 150, 140), c + Vector3.new(0, 8, 0), 2)
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Results
---------------------------------------------------------------------------

-- One Sound result (CombatClient): K the kinds (CAST, TICK, END...), pos the robots' drawn positions, modelOf their
-- models (for the outlines)
function SoundFx.result(
	row: any,
	r: any,
	K: { [string]: number },
	pos: (number) -> Vector3?,
	modelOf: (number) -> Model?
): boolean
	if not row or row.set ~= "Sound" then
		return false
	end
	local color, accent = colors()
	local big = row.slot == "super" or r.k == K.END
	-- every hit: a sound-wave ring on the robot and a shake (the first few rings only, so a crowd stays readable)
	local hits = r.h or {}
	for i, h in hits do
		if i > 4 then
			break
		end
		local at = pos(h[1]) or Vector3.new(h[5], h[6], h[7])
		waveRing(at, if i % 2 == 0 then accent else color, big)
	end
	if #hits > 0 then
		local h1 = hits[1]
		shakeAt(pos(h1[1]) or Vector3.new(h1[5], h1[6], h1[7]), big)
	end
	if r.k == K.CAST then
		if row.reveal then
			-- Echo Pulse: the ping races out to its whole radius
			local Kit = AbilityFx.kit()
			if Kit and r.o then
				Kit.disc(r.o, UP, row.radius or 60, accent, 0.6, 0.15)
				Kit.disc(r.o, UP, (row.radius or 60) * 0.6, WHITE, 0.45, 0.1)
			end
			if r.a and SoundRules.seesReveal(r.a, player.UserId, mates()) then
				local o = r.o or Vector3.zero
				local cap = SF.reveal[QualityController.name] or SF.reveal.medium
				reveal(SoundRules.revealPick(hits, o.X, o.Y, o.Z, cap), r.dur or row.reveal, modelOf)
			end
		elseif row.reflect and r.a then
			local dur = r.dur or row.duration or 5
			shields[r.a] = os.clock() + dur
			shieldDome(r.a, dur, color, accent)
		elseif row.structAtEnd and r.c then
			hum(r.c, r.r or row.radius or 14, row.duration or 3, color, accent)
		elseif row.rings and r.o then
			-- Bassquake: every ring's beat shakes the camera, harder as they come
			local dur = row.duration or 3.2
			for k = 1, row.rings do
				task.delay(0.25 + (k - 1) * dur / row.rings, function()
					shakeAt(r.c or r.o, k == row.rings)
					Juice.move(row.id, "ring", r.c or r.o) -- a bass thump on every beat (ducks the music a moment)
				end)
			end
		end
	elseif r.k == K.END and r.c then
		-- the hum peaks and the spot shatters, or the last beat of the drop lands
		waveRing(r.c, WHITE, true)
		shakeAt(r.c, true)
		Juice.move(row.id, "done", r.c) -- Resonance's shatter, Bassquake's last drop
		local Kit = AbilityFx.kit()
		if Kit then
			Kit.disc(r.c - Vector3.new(0, 1.5, 0), UP, (r.r or 14) + 3, accent, 0.4, 0.3)
		end
		return true
	end
	-- a big impact (the caller's hit-stop): Bass Drop's stun and Shatter Shriek's blast when they land
	return r.k == K.CAST and #hits > 0 and (row.stun ~= nil or row.cone ~= nil)
end

-- Test hooks: what the module draws with (tests read the source too)
SoundFx.shields = shields

return SoundFx
