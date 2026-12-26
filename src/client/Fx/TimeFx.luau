-- TimeFx: the Time path's moments that are more than one cast's look (Mystic, 2026-11-21). CombatClient hands it
-- every Time result; CombatFx asks it how a robot's shot flies.
-- * drag zones: Dilation Dome and Zero Hour slow or stop the robots' shots inside them on the server (EnemySim); the
--   device keeps the same zones (centre, radius, end, speed share) from the cast's result and draws each shot along
--   Shared.TimeRules.shotKeys, so a shot crawls through a dome and hangs in the air in a stop, as it really does.
-- * Zero Hour's grey: every player standing inside a stop sees the world drain to grey for it (AbilityFx.grey, one
--   ColorCorrection: nothing in the world is recoloured, cheap on phones); the caster gets it as its screen moment.
-- * Rewind's ghost trail: see-through afterimages run back from where the hero was to where it came back (r.e),
--   sand pours along them, and a dial blinks at the arrival.
-- * a frozen moment breaking (Frozen Moment, Zero Hour's end: r.x = -2 on an END): a white still-frame flash,
--   brass gears burst out, and the caster's hit-stop (CombatClient).
-- Everything comes out of FxLib's budgets per preset and is part-built (PLACEHOLDER ART until the VFX pass).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local TimeRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TimeRules"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)

local TimeFx = {}

local A = Config.Abilities
local BRASS = Color3.fromRGB(179, 148, 94)
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.new(0, 1, 0)
local STASIS_MARK = -2 -- CombatService: an END record of a frozen moment breaking

local zones: { TimeRules.Zone } = {}
TimeFx.zones = zones

local function localPos(): Vector3?
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		return root.Position
	end
	local cam = Workspace.CurrentCamera
	return cam and cam.CFrame.Position
end

-- A drag zone the device now knows about (from a cast result)
function TimeFx.addZone(c: Vector3, r: number, dur: number, mult: number)
	TimeRules.sweep(zones, os.clock())
	if #zones >= 8 then
		table.remove(zones, 1) -- a handful at most on a device
	end
	table.insert(zones, { x = c.X, y = c.Y, z = c.Z, r = r, untilT = os.clock() + dur, mult = mult })
end

-- How a robot shot fired now from pos at vel flies for `life` s of flying time: nil when no zone is up (the normal
-- straight tween), else the keyframes { t, x, y, z } and the whole time it takes (it may wait in a stop)
function TimeFx.shotKeys(pos: Vector3, vel: Vector3, life: number): ({ { number } }?, number)
	local now = os.clock()
	TimeRules.sweep(zones, now)
	if #zones == 0 then
		return nil, life
	end
	local keys = TimeRules.shotKeys(zones, pos.X, pos.Y, pos.Z, vel.X, vel.Y, vel.Z, life, now, 1 / 20, 8)
	if #keys <= 2 then
		return nil, life -- it never met a zone
	end
	return keys, keys[#keys][1]
end

-- Fly a shot's part along its keys (chained linear tweens), facing its flight; it goes when the last one ends
function TimeFx.fly(p: BasePart, keys: { { number } }, vel: Vector3)
	local look = if vel.Magnitude > 1e-3 then vel.Unit else UP
	local function at(k: { number }): CFrame
		local v = Vector3.new(k[2], k[3], k[4])
		return CFrame.lookAt(v, v + look)
	end
	p.CFrame = at(keys[1])
	local i = 1
	local function nextLeg()
		i += 1
		local k = keys[i]
		if not k or not p.Parent then
			if p.Parent then
				p:Destroy()
			end
			return
		end
		local dt = math.max(0.01, k[1] - keys[i - 1][1])
		local tw = TweenService:Create(p, TweenInfo.new(dt, Enum.EasingStyle.Linear), { CFrame = at(k) })
		tw.Completed:Once(nextLeg)
		tw:Play()
	end
	nextLeg()
end

local function kit(): any
	return AbilityFx.kit()
end

-- Rewind: afterimages run back along the way the hero came, and a dial blinks where it lands
local function rewindTrail(from: Vector3, to: Vector3, color: Color3, accent: Color3)
	local K = kit()
	if not K then
		return
	end
	local n = FxLib.pieces(5)
	local flat = Vector3.new(from.X - to.X, 0, from.Z - to.Z)
	local look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	for i = 1, n do
		local t = i / (n + 1)
		local at = from:Lerp(to, t)
		local body = K.part(
			Vector3.new(1.8, 3.4, 0.9),
			CFrame.lookAt(at, at + look),
			if i % 2 == 0 then accent else color
		)
		body.Material = Enum.Material.ForceField
		body.Transparency = 0.2 + t * 0.4
		-- the latest afterimage fades first: time running back
		K.fade(body, 0.3, nil, 0.05 * (n - i))
	end
	FxLib.emit("sand", BRASS, from, 4, (to - from).Unit)
	FxLib.emit("sand", BRASS, to, 4, UP)
	K.disc(to - Vector3.new(0, 1.3, 0), UP, 4, accent, 0.4, 0.15)
	FxLib.emit("chime", accent, to + Vector3.new(0, 1, 0), 2)
end

-- A frozen moment breaks: a white still-frame flash, brass gears burst and a ring
local function momentBreaks(c: Vector3, r: number, accent: Color3, big: boolean)
	local K = kit()
	if not K then
		return
	end
	local flash = K.part(Vector3.one * (if big then 6 else 3), CFrame.new(c), WHITE, Enum.PartType.Ball)
	flash.Transparency = 0.2
	K.fade(flash, 0.2, { Size = Vector3.one * (if big then r * 1.2 else 7) })
	for i = 1, FxLib.pieces(if big then 6 else 3) do
		local d = Vector3.new(math.random() - 0.5, math.random() * 0.7, math.random() - 0.5)
		d = if d.Magnitude > 1e-3 then d.Unit else UP
		local g = K.PIECE.cog(if big then 2 else 1.1, if i % 2 == 0 then accent else BRASS)
		g.CFrame = CFrame.lookAt(c, c + d)
		local to = c + d * (if big then 18 else 7)
		K.fade(g, 0.45, { CFrame = CFrame.lookAt(to, to + d) * CFrame.Angles(math.rad(150), 0, 0) })
	end
	K.disc(c, UP, math.max(4, r), accent, 0.35, 0.2)
	FxLib.emit("chime", accent, c, if big then 4 else 2)
end

local function rowColors(set: string): (Color3, Color3)
	local c = A.setColor[set] or { 225, 190, 110 }
	local p = Config.Fx.paths[set]
	local a = p and p.accent or { 120, 230, 255 }
	return Color3.fromRGB(c[1], c[2], c[3]), Color3.fromRGB(a[1], a[2], a[3])
end

-- One Time result (CombatClient.onResult). kinds: Config CombatService.KIND numbers (1 cast, 6 end). Returns true
-- when a frozen moment broke (the caster's hit-stop).
function TimeFx.result(row: any, r: any, cast: number, ended: number): boolean
	if not row or row.set ~= "Time" then
		return false
	end
	local color, accent = rowColors(row.set)
	if r.k == cast then
		if row.drag ~= nil and r.c then
			TimeFx.addZone(r.c, r.r or row.radius or 16, r.dur or row.duration or 4, row.drag)
		end
		if row.id == "ZeroHour" and r.c and r.a ~= Players.LocalPlayer.UserId then
			-- standing inside someone's stop: your world goes grey too
			local p = localPos()
			if p and (p - r.c).Magnitude <= (r.r or row.radius or 32) then
				AbilityFx.grey(r.dur or row.duration or 4, accent)
			end
		end
		if row.rewind and r.e then
			rewindTrail(r.o, r.e, color, accent)
		end
	elseif r.k == ended and r.x == STASIS_MARK and r.c then
		momentBreaks(r.c, r.r or 6, accent, row.slot == "super")
		return r.a == Players.LocalPlayer.UserId
	end
	return false
end

return TimeFx
