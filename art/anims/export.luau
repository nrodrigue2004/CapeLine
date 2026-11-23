-- art/anims/export.luau: every Shared.HeroAnim clip as a Roblox KeyframeSequence (Everything Left 204, 205, 206,
-- 2026-11-23). Bakes each clip with art/anims/bake.luau (30 frames a second plus the polish pass), keys only the joints
-- its track drives (Shared.AnimTracks: a mode pose every joint, an action or held state the upper body) and writes
-- art/export/anim/<clip>.rbxm with the R15 Pose tree (HumanoidRootPart > LowerTorso > UpperTorso > ...; the Pose
-- names are the hero rig's Motor6D Part1 names, and its CFrame the joint's Transform), plus art/export/anim/index.json
-- (clip -> mask, length, loop, frames, signature) for art/anims/upload.py.
-- Run from the repo root: lune run art/anims/export.luau [clip ...]
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local HeroAnim = require("../../src/shared/HeroAnim")
local AnimTracks = require("../../src/shared/AnimTracks")
local Bake = require("./bake")

local Instance, CFrame, Enum = roblox.Instance, roblox.CFrame, roblox.Enum
local OUT = "art/export/anim"

-- the part each joint moves, and its parent part (the Pose tree)
local PART = {
	Root = "LowerTorso",
	Waist = "UpperTorso",
	Neck = "Head",
	LeftShoulder = "LeftUpperArm",
	LeftElbow = "LeftLowerArm",
	LeftWrist = "LeftHand",
	RightShoulder = "RightUpperArm",
	RightElbow = "RightLowerArm",
	RightWrist = "RightHand",
	LeftHip = "LeftUpperLeg",
	LeftKnee = "LeftLowerLeg",
	LeftAnkle = "LeftFoot",
	RightHip = "RightUpperLeg",
	RightKnee = "RightLowerLeg",
	RightAnkle = "RightFoot",
}
local PARENT = {
	LowerTorso = "HumanoidRootPart",
	UpperTorso = "LowerTorso",
	Head = "UpperTorso",
	LeftUpperArm = "UpperTorso",
	LeftLowerArm = "LeftUpperArm",
	LeftHand = "LeftLowerArm",
	RightUpperArm = "UpperTorso",
	RightLowerArm = "RightUpperArm",
	RightHand = "RightLowerArm",
	LeftUpperLeg = "LowerTorso",
	LeftLowerLeg = "LeftUpperLeg",
	LeftFoot = "LeftLowerLeg",
	RightUpperLeg = "LowerTorso",
	RightLowerLeg = "RightUpperLeg",
	RightFoot = "RightLowerLeg",
}

local RAD = math.rad
local function toCFrame(a: { number }): any
	local cf = CFrame.Angles(RAD(a[1]), RAD(a[2]), RAD(a[3]))
	if a[4] ~= 0 then
		cf = CFrame.new(0, a[4], 0) * cf
	end
	return cf
end

-- one Keyframe: the keyed parts' Poses (Weight 1) under their parents (Weight 0: in the tree, not driven)
local function keyframe(f: any, joints: { string }): any
	local kf = Instance.new("Keyframe")
	kf.Time = f.t
	local poses: { [string]: any } = {}
	local function pose(part: string): any
		local p = poses[part]
		if p then
			return p
		end
		p = Instance.new("Pose")
		p.Name = part
		p.Weight = 0
		p.EasingStyle = Enum.PoseEasingStyle.Linear
		p.EasingDirection = Enum.PoseEasingDirection.In
		poses[part] = p
		local up = PARENT[part]
		p.Parent = if up then pose(up) else kf
		return p
	end
	for _, j in joints do
		local p = pose(PART[j])
		p.CFrame = toCFrame(f.joints[j])
		p.Weight = 1
	end
	return kf
end

local masks = AnimTracks.masks(HeroAnim)
local names = {}
local only = {}
for _, a in process.args do
	only[a] = true
end
for name in HeroAnim.CLIPS do
	if next(only) == nil or only[name] then
		table.insert(names, name)
	end
end
table.sort(names)

if not fs.isDir(OUT) then
	fs.writeDir(OUT)
end
local indexPath = OUT .. "/index.json"
local index = if fs.isFile(indexPath) and next(only) ~= nil
	then serde.decode("json", fs.readFile(indexPath))
	else {}
local bytes = 0
for _, name in names do
	local clip = HeroAnim.CLIPS[name]
	local mask = masks[name]
	local keyed = AnimTracks.keyed(clip, mask)
	if #keyed == 0 then
		-- an action that only moves the legs or the Root: nothing for a track to drive, it stays code
		index[name] = { mask = "none", dur = clip.dur, loop = clip.loop == true, frames = 0, joints = {} }
		continue
	end
	local b = Bake.clip(HeroAnim, name, keyed)
	local seq = Instance.new("KeyframeSequence")
	seq.Name = name
	seq.Loop = b.loop
	seq.Priority = if mask == "full" then Enum.AnimationPriority.Action else Enum.AnimationPriority.Action3
	for _, f in b.frames do
		keyframe(f, keyed).Parent = seq
	end
	local data = roblox.serializeModel({ seq })
	fs.writeFile(OUT .. "/" .. Bake.fileName(name), data)
	bytes += #data
	index[name] = {
		mask = mask,
		dur = b.dur,
		loop = b.loop,
		frames = #b.frames,
		joints = keyed,
		sig = Bake.signature(b),
		file = Bake.fileName(name),
	}
end
fs.writeFile(indexPath, serde.encode("json", index, true))
print(string.format("exported %d clips (%.1f MB) into %s", #names, bytes / 1e6, OUT))
