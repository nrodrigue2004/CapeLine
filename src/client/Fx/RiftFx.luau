-- RiftFx: the Space path's moments that are more than one cast's look (id Pulse, shown as Space since the rework,
-- 2026-11-21). CombatClient hands it every Space result:
-- * Portal Gate: the two portals stand upright for their time (r.e at the hero's feet, r.c where the aim landed),
--   each a ring of night with a bright rim, turning slowly and shedding stardust, facing each other so you can see
--   where it goes. They snap shut at the end. A robot shot that comes back out of one (an ECHO record from it) is a
--   star bolt from the far portal with a flare at its mouth.
-- * Pocket Dimension: a sphere of night swallows the robot and rides it up into the sky (following the robot's drawn
--   position) for the hold, then cracks open and the robot drops; its landing (the END record) flashes a crack ring.
-- Everything comes out of FxLib's budgets per preset and is part-built (PLACEHOLDER ART until the VFX pass).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local FrameProf = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("FrameProf"))

local AbilityFx = require(script.Parent.AbilityFx)
local FxLib = require(script.Parent.FxLib)

local RiftFx = {}

local A = Config.Abilities
local UP = Vector3.new(0, 1, 0)
local WHITE = Color3.new(1, 1, 1)
local VOID = Color3.fromRGB(16, 14, 40)

local function colors(): (Color3, Color3)
	local c = A.setColor.Pulse
	local a = Config.Fx.paths.Pulse.accent
	return Color3.fromRGB(c[1], c[2], c[3]), Color3.fromRGB(a[1], a[2], a[3])
end

-- one upright portal at `at` facing `toward`, open for `dur` s
local function portal(
	at: Vector3,
	toward: Vector3,
	radius: number,
	dur: number,
	color: Color3,
	accent: Color3
)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local flat = Vector3.new(toward.X - at.X, 0, toward.Z - at.Z)
	local look = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local centre = at + Vector3.new(0, radius * 0.6 + 0.5, 0)
	local cf = CFrame.lookAt(centre, centre + look) * CFrame.Angles(0, math.rad(90), 0)
	local d = radius * 2.2
	local hole = K.part(Vector3.new(0.15, 0.4, 0.4), cf, VOID, Enum.PartType.Cylinder)
	hole.Transparency = 0.05
	local rim =
		K.part(Vector3.new(0.25, 0.5, 0.5), cf * CFrame.new(0.05, 0, 0), color, Enum.PartType.Cylinder)
	rim.Material = Enum.Material.Neon
	rim.Transparency = 0.2
	local grow = TweenInfo.new(0.25, Enum.EasingStyle.Quint)
	TweenService:Create(hole, grow, { Size = Vector3.new(0.15, d, d) }):Play()
	TweenService:Create(rim, grow, { Size = Vector3.new(0.25, d * 1.12, d * 1.12) }):Play()
	-- a star inside that turns the whole time, and stardust shed every half second
	local st = K.PIECE.star(radius * 0.5, accent)
	st.CFrame = CFrame.lookAt(centre, centre + look)
	local start = os.clock()
	local nextDust = 0
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("RiftFx", function()
		local t = os.clock() - start
		if t >= dur or not hole.Parent then
			conn:Disconnect()
			for _, p in { hole, rim, st } do
				if p.Parent then
					K.fade(p, 0.2, { Size = Vector3.new(0.05, 0.1, 0.1) })
				end
			end
			return
		end
		st.CFrame = CFrame.lookAt(centre, centre + look) * CFrame.Angles(0, 0, t * 2)
		if t >= nextDust then
			nextDust = t + 0.5
			FxLib.emit("stardust", accent, centre, 2)
		end
	end))
	K.disc(at + Vector3.new(0, 0.2, 0), UP, radius, color, 0.4, 0.12)
	FxLib.emit("stardust", WHITE, centre, 4)
end

-- Pocket Dimension: a sphere of night swallows robot `id` and rides it up for `hold` s, then cracks open
local function pocket(
	id: number,
	at: Vector3,
	hold: number,
	pos: (number) -> Vector3?,
	color: Color3,
	accent: Color3
)
	local K = AbilityFx.kit()
	if not K then
		return
	end
	local orb = K.part(Vector3.one * 8, CFrame.new(at), VOID, Enum.PartType.Ball)
	orb.Material = Enum.Material.Glass
	orb.Transparency = 0.2
	local rim = K.part(
		Vector3.new(0.3, 9, 9),
		CFrame.new(at) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.PartType.Cylinder
	)
	rim.Material = Enum.Material.Neon
	rim.Transparency = 0.4
	TweenService:Create(orb, TweenInfo.new(0.15, Enum.EasingStyle.Quint), { Size = Vector3.one * 5.5 }):Play()
	-- the tear it left in the street closes behind it
	K.disc(at - Vector3.new(0, 2, 0), UP, 3, accent, 0.5, 0.15)
	local start = os.clock()
	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(FrameProf.wrap("RiftFx", function()
		local t = os.clock() - start
		local p = pos(id)
		if t >= hold or not orb.Parent or not p then
			conn:Disconnect()
			local c = if orb.Parent then orb.Position else at
			for _, q in { orb, rim } do
				if q.Parent then
					K.fade(q, 0.12, { Size = q.Size * 1.6 })
				end
			end
			FxLib.emit("stardust", WHITE, c, 6)
			return
		end
		orb.CFrame = CFrame.new(p)
		rim.CFrame = CFrame.new(p) * CFrame.Angles(0, t * 3, math.rad(90))
	end))
end

-- One Space result (CombatClient.onResult). kinds: CombatService.KIND numbers. pos: a robot's drawn position.
function RiftFx.result(row: any, r: any, K: { [string]: number }, pos: (number) -> Vector3?)
	if not row or row.set ~= "Pulse" then
		return
	end
	local color, accent = colors()
	if r.k == K.CAST then
		if row.portal and r.c and r.e then
			local dur = r.dur or row.duration or 8
			local radius = row.portalRadius or 4
			portal(r.e, r.c, radius, dur, color, accent)
			portal(r.c, r.e, radius, dur, color, accent)
		elseif row.pocketLift and r.h then
			for i, h in r.h do
				if i > 2 then
					break
				end
				local at = pos(h[1]) or Vector3.new(h[5], h[6], h[7])
				pocket(h[1], at, row.statusDur or 2.5, pos, color, accent)
			end
		end
	elseif r.k == K.ECHO and row.portal and r.o then
		-- a swallowed shot flies back out of the far portal: a flare at its mouth
		local Kit = AbilityFx.kit()
		if Kit then
			Kit.disc(r.o, UP, 2.5, WHITE, 0.25, 0.1)
		end
		FxLib.emit("stardust", accent, r.o, 4)
	elseif r.k == K.END and row.pocketLift and r.c then
		local Kit = AbilityFx.kit()
		if Kit then
			Kit.disc(r.c - Vector3.new(0, 1.5, 0), UP, (r.r or 6) + 2, accent, 0.4, 0.3)
		end
		FxLib.dust(r.c - Vector3.new(0, 2, 0), 4, Color3.fromRGB(150, 140, 130))
	end
end

return RiftFx
