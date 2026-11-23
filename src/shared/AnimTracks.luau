--!strict
-- AnimTracks: which of Shared.HeroAnim's clips play as real uploaded Animations through the Animator (Everything Left
-- 204, 205, 206, 2026-11-23; nate: real animations, not code poses). art/anims/export.luau bakes every clip into a
-- KeyframeSequence (art/export/anim/<clip>.rbxm, polished by art/anims/bake.luau: anticipation, overshoot,
-- follow-through, breathing on held poses), art/anims/upload.py uploads them and writes Config.AnimIds. A clip whose
-- id is 0 keeps the code pose (HeroAnimator writing Motor6D.Transform), and so does one whose Animation fails to
-- load (its track never gets a length): the code poses stay the fallback everywhere.
-- The masks follow HeroAnimator's layers:
-- * "full": a mode pose (fly, hover, glide, dash, wall run, swing, swim, rides, the Downed kneel...): every joint,
--   played at Action priority under everything else;
-- * "upper": an action, a held state or a weapon stance (casts, every weapon's combo and skills, transitions,
--   flinches, revive, guard, carry, the 36 weapons' ready stances and their two-handed copies): the torso, head and
--   arms only (a stance keys only the arms). The legs and the Root stay HeroAnimator's code layer, because
--   it shows only part of an action's legs while running and only the Root's turn while flying
--   (HeroAnim.layer), which one Animation track cannot do per joint.
-- Your own hero's tracks replicate to everyone (Roblox replicates the local character's Animator), so other
-- devices never load them again: they spot the playing track by its id (AnimTracks.clipOfId) and skip the code
-- pose for that layer, else keep the code pose. Phones and PCs see the same.
-- Pure: no Roblox types, so Lune tests it.

local AnimTracks = {}

-- the clips HeroAnim.modeClip can return (the travel poses), plus every MODES name that is a clip
local MODE_EXTRA = {
	"downed",
	"downedMove",
	"giveUp",
	"runBack",
	"strafeR",
	"strafeL",
	"sprint",
	"runFast",
	"dive",
	"hover",
	"flyBack",
	"flyFast",
	"fly",
	"barrelRoll",
	"barrelRollL",
	"leapCrouch",
	"waterRun",
	"air",
	"ride",
}

-- the joints an "upper" track keys (the rest stay code)
AnimTracks.UPPER = {
	Waist = true,
	Neck = true,
	RightShoulder = true,
	RightElbow = true,
	RightWrist = true,
	LeftShoulder = true,
	LeftElbow = true,
	LeftWrist = true,
} :: { [string]: boolean }

-- each layer's Animator priority name (Enum.AnimationPriority): actions over states over weapon stances over modes,
-- all over Animate's walk and run (Core and Movement). The stance (Everything Left 199, 2026-11-23) keys the arms
-- only and plays at HeroAnim.holdWeightFor's weight, so the rest of that weight shows the run's arm swing and the
-- legs and chest under it are the run's. Set on each track as it loads (the uploaded sequences' own priority is
-- not used), so no clip needs a re-upload for it.
AnimTracks.PRIORITY = {
	mode = "Action",
	stance = "Action2",
	state = "Action3",
	action = "Action4",
} :: { [string]: string }

-- the clip name -> "full" | "upper" for every clip of HeroAnim (built once from its tables)
function AnimTracks.masks(HeroAnim: any): { [string]: string }
	local full: { [string]: boolean } = {}
	for _, m in HeroAnim.MODES do
		full[m] = true
	end
	for _, m in MODE_EXTRA do
		full[m] = true
	end
	for _, m in HeroAnim.RIDE_CLIPS do
		full[m] = true
	end
	local out: { [string]: string } = {}
	for name in HeroAnim.CLIPS do
		out[name] = if full[name] then "full" else "upper"
	end
	return out
end

-- the joints a clip's track keys: a full clip every joint it lists, an upper one only its upper-body joints
function AnimTracks.keyed(clip: any, mask: string): { string }
	local out = {}
	for joint in clip.joints do
		if mask == "full" or AnimTracks.UPPER[joint] then
			table.insert(out, joint)
		end
	end
	table.sort(out)
	return out
end

-- the uploaded id of a clip (0: keep the code pose)
function AnimTracks.id(ids: { [string]: number }?, name: string?): number
	local n = ids and name and ids[name]
	return if type(n) == "number" and n > 0 and n == math.floor(n) then n else 0
end

-- true when a layer ("mode", "stance", "state", "action") may play this clip as a track: it has an id and its mask
-- fits the layer (a mode pose needs every joint; a stance, an action or a state only the upper body)
function AnimTracks.fits(layer: string, mask: string?): boolean
	if layer == "mode" then
		return mask == "full"
	end
	-- nil: a clip HeroAnim builds on first use (a two-handed "@" copy), always an upper one
	return mask == "upper" or mask == nil
end

function AnimTracks.use(
	ids: { [string]: number }?,
	masks: { [string]: string },
	layer: string,
	name: string?
): number
	if not name then
		return 0
	end
	local id = AnimTracks.id(ids, name)
	if id == 0 or not AnimTracks.fits(layer, masks[name]) then
		return 0
	end
	return id
end

-- "rbxassetid://123" (or "http://www.roblox.com/asset/?id=123") -> 123
function AnimTracks.parseId(s: string?): number
	if type(s) ~= "string" then
		return 0
	end
	local n = tonumber(string.match(s, "(%d+)%s*$") or "")
	return n or 0
end

-- id -> clip name (another hero's replicated track tells its clip by its id)
function AnimTracks.byId(ids: { [string]: number }?): { [number]: string }
	local out: { [number]: string } = {}
	local list: { [string]: number } = ids or {}
	for name, id in list do
		if type(id) == "number" and id > 0 then
			out[id] = name
		end
	end
	return out
end

-- true when any clip has an id (nothing touches the Animator otherwise)
function AnimTracks.any(ids: { [string]: number }?): boolean
	return next(AnimTracks.byId(ids)) ~= nil
end

return AnimTracks
