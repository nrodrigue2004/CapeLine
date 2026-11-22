-- MirrorCopyFx: Mirror Double drawn as a true copy of its hero (nate 2026-11-22: "mimic ability should have some sort
-- of ability that creates a copy of player"; Config.Mimic.copy, Shared.MirrorCopy, MinionService). MinionFx hands it
-- every mirror minion it draws; this makes the body and moves it:
--   * the body: the hero's own live character cloned on this device (Ui.Preview.clone, the copy the Decoy gadget,
--     the creator and the HQ mannequins use), so it wears exactly the body, LookKit look, clothes and gear everyone
--     sees on the hero. Scripts, sounds, plates, particles, trails and lights are taken off; on a phone the small
--     extras go first past the preset's part cap (MirrorCopy.trim: the 16 rig parts are never trimmed). No body to
--     copy (the hero streamed out, a bot hero): MinionFx keeps the old chrome stand-in.
--   * the moves: HeroAnim clips written to its joints' Transform (Shared.RigJoints, like HeroAnimator): the sprint
--     stride while it runs, the copied move's own cast clip when it attacks, a flinch when it is hit; it rises out of
--     the mirror pane fading in
--   * the shimmer: one Highlight in the path's copy-scan cyan breathing softly over it (cartoon, never a ghost). Fair
--     in PvP: past Config.Mimic.copy.reveal s its outline and a mirror diamond over its head show on every device
--     (its own hero sees them at once)
--   * its attacks: the copied move's shape in the move's own colours from its hand (CombatFx.bolt or FxLib.burst)
--   * its end: popped (no health) it bursts into glass shards in the hero's colours; timed out it melts away in beads
-- PLACEHOLDER ART: the shards and the melt are part-built until the VFX pass (Tasks.md).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HeroAnim = require(Shared:WaitForChild("HeroAnim"))
local MirrorCopy = require(Shared:WaitForChild("MirrorCopy"))
local RigJoints = require(Shared:WaitForChild("RigJoints"))

local QualityController = require(script.Parent.Parent.Controllers.QualityController)
local Preview = require(script.Parent.Parent.Ui.Preview)
local CombatFx = require(script.Parent.CombatFx)
local FxLib = require(script.Parent.FxLib)
local Juice = require(script.Parent.Juice)

local MirrorCopyFx = {}

local MC = Config.Mimic.copy
local SHIMMER = Color3.fromRGB(MC.shimmer[1], MC.shimmer[2], MC.shimmer[3])
local GLASS = Color3.fromRGB(190, 240, 255)
local CHROME = Color3.fromRGB(205, 214, 230)
local RAD = math.rad
local IDENTITY = CFrame.identity
local STRIP =
	{ "ParticleEmitter", "Trail", "Beam", "Light", "Fire", "Smoke", "Sparkles", "Highlight", "ForceField" }

export type Copy = {
	model: Model,
	root: BasePart,
	motors: { [string]: any },
	parts: { BasePart },
	colors: { Color3 },
	hl: Highlight?,
	marker: BillboardGui?,
	hip: number,
	mine: boolean,
	owner: number,
	born: number,
	phase: number,
}

local live = 0

local function stripped(model: Model)
	for _, d in model:GetDescendants() do
		for _, cls in STRIP do
			if d:IsA(cls) then
				d:Destroy()
				break
			end
		end
	end
end

-- the small extras past the preset's part cap go (MirrorCopy.trim); the rig's own parts stay
local function trimmed(model: Model)
	local list: { BasePart } = {}
	local rows = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(list, d)
			local s = d.Size
			local body = d.Parent == model
				and (RigJoints.BY_PART[d.Name] ~= nil or d.Name == "HumanoidRootPart")
			table.insert(rows, { s.X * s.Y * s.Z, body })
		end
	end
	local cap = MC.parts[QualityController.name] or MC.parts.medium
	for _, i in MirrorCopy.trim(rows, cap) do
		list[i]:Destroy()
	end
end

local function markerOn(head: BasePart): BillboardGui
	-- a small mirror diamond over the head (a shape, no text): it says "copy" to enemies once revealed
	local gui = Instance.new("BillboardGui")
	gui.Name = "CopyMark"
	gui.Size = UDim2.fromOffset(18, 18)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2.6, 0)
	gui.MaxDistance = 140
	gui.LightInfluence = 0
	gui.Enabled = false
	gui.Adornee = head
	local f = Instance.new("Frame")
	f.Size = UDim2.fromScale(0.72, 0.72)
	f.Position = UDim2.fromScale(0.14, 0.14)
	f.Rotation = 45
	f.BackgroundColor3 = SHIMMER
	f.BorderSizePixel = 0
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0.05, 0.08, 0.12)
	stroke.Thickness = 2
	stroke.Parent = f
	f.Parent = gui
	gui.Parent = head
	return gui
end

-- A copy of `ownerId`'s hero under `parent`, or nil (no body here, or this preset already draws its cap of copies)
function MirrorCopyFx.make(ownerId: number, parent: Instance): Copy?
	if live >= MirrorCopy.drawCap(MC, QualityController.name) then
		return nil
	end
	local p = Players:GetPlayerByUserId(ownerId)
	local char = p and p.Character
	local src = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not src then
		return nil
	end
	local ok, made = pcall(Preview.clone, char, true)
	if not ok or not made then
		return nil
	end
	local model = made :: Model
	model.Name = "MirrorCopy"
	stripped(model)
	trimmed(model)
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = root
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hip = 3
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		hum.BreakJointsOnDeath = false
		hum.EvaluateStateMachine = false
		if hum.HipHeight > 0 then
			hip = hum.HipHeight + root.Size.Y / 2
		end
	end
	local parts: { BasePart } = {}
	local colors: { Color3 } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			d.Massless = true
			if d ~= root then
				d.LocalTransparencyModifier = 1
				table.insert(parts, d)
				if d.Transparency < 0.5 and #colors < 8 then
					table.insert(colors, d.Color)
				end
			end
		end
	end
	root.Transparency = 1
	local hl = Instance.new("Highlight")
	hl.FillColor = SHIMMER
	hl.FillTransparency = 0.8
	hl.OutlineColor = SHIMMER
	hl.OutlineTransparency = 1
	hl.DepthMode = Enum.HighlightDepthMode.Occluded
	hl.Adornee = model
	hl.Parent = model
	local head = model:FindFirstChild("Head") :: BasePart?
	model.Parent = parent
	live += 1
	return {
		model = model,
		root = root,
		motors = RigJoints.of(model),
		parts = parts,
		colors = if #colors > 0 then colors else { CHROME },
		hl = hl,
		marker = if head then markerOn(head) else nil,
		hip = hip,
		mine = ownerId == Players.LocalPlayer.UserId,
		owner = ownerId,
		born = os.clock(),
		phase = math.random() * 6,
	}
end

local function toCFrame(a: { number }): CFrame
	local cf = CFrame.Angles(RAD(a[1] or 0), RAD(a[2] or 0), RAD(a[3] or 0))
	local py = a[4] or 0
	if py ~= 0 then
		cf = CFrame.new(0, py, 0) * cf
	end
	return cf
end

local function weightOf(name: string?, t: number): number
	local clip = name and HeroAnim.CLIPS[name]
	if not clip then
		return 0
	end
	return HeroAnim.actionWeight(t, clip.dur)
end

-- One frame: its feet at (x, y, z) facing yaw; state the minion's; row the copied move of its latest attack, step
-- that attack's count, since the seconds since it, hurtSince the seconds since it was last hit; rise its rise time
function MirrorCopyFx.pose(
	c: Copy,
	x: number,
	y: number,
	z: number,
	yaw: number,
	now: number,
	state: number,
	row: any?,
	step: number,
	since: number,
	hurtSince: number,
	rise: number,
	walkState: number
)
	local age = now - c.born
	local f = math.clamp(age / math.max(0.05, rise + 0.15), 0, 1)
	local up = -(1 - f) ^ 2 * 2.5 -- it steps up out of the mirror pane
	c.root.CFrame = CFrame.new(x, y + c.hip + up, z) * CFrame.Angles(0, yaw, 0)
	if f < 1 or age < rise + 0.3 then
		for _, p in c.parts do
			p.LocalTransparencyModifier = 1 - f
		end
	end
	local base, action = MirrorCopy.clip(state, row, step, since, hurtSince, walkState)
	local a = if base then HeroAnim.sample(base, now + c.phase) else nil
	local actT = if action == "flinch" then hurtSince else since
	local b = if action then HeroAnim.sample(action, actT) else nil
	local w = weightOf(action, actT)
	for name, motor in c.motors do
		local out = IDENTITY
		local ja = a and a[name]
		local jb = b and b[name]
		if ja then
			out = toCFrame(ja)
		end
		if jb and w > 0 then
			out = out:Lerp(toCFrame(jb), w)
		end
		motor.Transform = out
	end
	local hl = c.hl
	if hl then
		hl.FillTransparency = 0.8 + 0.07 * math.sin(now * 4 + c.phase) -- the mirror shimmer breathes
		local shown = MirrorCopy.revealed(age, MC, c.mine)
		hl.OutlineTransparency = if shown then 0.15 else 1
		if c.marker then
			c.marker.Enabled = shown
		end
	end
end

-- Its copied move: the move's shape in the move's own colours, from its hand to `to`
function MirrorCopyFx.cast(c: Copy, row: any, to: Vector3)
	local hand = c.model:FindFirstChild("RightHand") :: BasePart?
	local from = if hand then hand.Position else c.root.Position + Vector3.new(0, 0.5, 0)
	local set = CombatFx.setOf(row)
	local color = CombatFx.colorOf(set, c.owner)
	local prev = CombatFx.begin(row.id, false)
	local r = MirrorCopy.area(row, MC)
	if r > 0 then
		CombatFx.bolt(from, to, "Comic", color, set)
		FxLib.burst(to, r, set, color)
	else
		CombatFx.bolt(from, to, "Comic", color, set)
	end
	CombatFx.finish(prev)
	FxLib.emit("mirrorglint", SHIMMER, from, 1) -- a mirror glint at the hand: a copy's cast
end

-- A hit on it: a glint off the glass
function MirrorCopyFx.hurt(c: Copy)
	FxLib.emit("mirrorglint", SHIMMER, c.root.Position + Vector3.new(0, 1, 0), 1)
end

-- Its end. popped: it ran out of health and bursts into glass shards; else it melts back into quicksilver beads
function MirrorCopyFx.drop(c: Copy, popped: boolean, quiet: boolean?)
	live = math.max(0, live - 1)
	local at = c.root.Position
	if quiet then
		c.model:Destroy()
		return
	end
	if popped then
		local n = MirrorCopy.shards(MC, QualityController.name)
		local folder = c.model.Parent
		for i = 1, n do
			local src = c.parts[(i - 1) % math.max(1, #c.parts) + 1]
			local from = if src then src.Position else at
			local shard = Instance.new("Part")
			shard.Anchored = true
			shard.CanCollide = false
			shard.CanQuery = false
			shard.CanTouch = false
			shard.CastShadow = false
			shard.Material = Enum.Material.Glass
			shard.Reflectance = 0.45
			shard.Color = c.colors[(i - 1) % #c.colors + 1]:Lerp(GLASS, 0.35)
			shard.Size = Vector3.new(0.45, 0.7, 0.06) * (0.8 + (i % 3) * 0.2)
			shard.CFrame = CFrame.new(from) * CFrame.Angles(i, i * 1.3, i * 0.7)
			shard.Parent = folder
			local a = i * 2.4
			local out = Vector3.new(math.cos(a), 0.6 + (i % 4) * 0.25, math.sin(a)) * (3 + (i % 3))
			TweenService:Create(
				shard,
				TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ CFrame = CFrame.new(from + out) * CFrame.Angles(i * 3, i * 2, i), Transparency = 1 }
			):Play()
			task.delay(0.6, function()
				shard:Destroy()
			end)
		end
		FxLib.emit("shard", GLASS, at + Vector3.new(0, 0.5, 0), math.ceil(n / 2), Vector3.yAxis)
		FxLib.emit("mirrorglint", SHIMMER, at + Vector3.new(0, 1, 0), 1)
		Juice.path("Mimic", "hit", at)
		c.model:Destroy()
		return
	end
	FxLib.emit("quickdrop", CHROME, at, 3, Vector3.new(0, -1, 0))
	for _, p in c.parts do
		TweenService:Create(p, TweenInfo.new(0.35), { Transparency = 1 }):Play()
	end
	task.delay(0.4, function()
		c.model:Destroy()
	end)
end

-- How many copies this device draws now (the dev panel and tests)
function MirrorCopyFx.count(): number
	return live
end

return MirrorCopyFx
