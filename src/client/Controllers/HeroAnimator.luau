--!strict
-- HeroAnimator: plays Shared.HeroAnim's clips on every hero near you (overhaul plan step 2; the animation pass
-- 2026-11-19, nate: "Animation for EVERYTHING. Every attack, power, mobility, every button."). Layers on top of
-- the Animator (Roblox's default Animate keeps the ground walk, run, idle and jump):
-- * mode: the movement pose (fly, boost, dive, hover, glide, leap crouch, dash, arc, swing, wall run,
--   ride by path, water run, swim, sprint, Downed and Give Up), crossfaded on a change. Your own mode comes from
--   MoveController (plus the arc and swim display modes); other heroes' from their "Move" attribute (you send
--   yours with MoveMode, the server sets it) and their speed.
-- * transitions: a mode change plays its one-shot (take-off, landings by fall speed, the leap spring, wall
--   kicks and grabs, swing catch and release, glide open, flight stop) and a mid-air jump flips; every device
--   sees them, since they come from the mode and the hero's velocity.
-- * stance: while the weapon is held (the Held attribute) and the hero stands, runs or jumps, the arms take
--   the weapon's ready stance (HeroAnim.holdClip, by the WeaponId on the look's Weapon folder), faded in and
--   out, over the Animator's arm swing; an action plays over it. With an uploaded clip it is a track too
--   (Everything Left 199, 2026-11-23): arms only, at Action2 over the mode track and the run, under states and
--   actions, at HeroAnim.holdWeightFor's weight (a one-handed stance gives some arm swing back while running; a
--   two-handed one is held at 1 so the off hand never leaves the grip).
-- * state: held poses from attributes every device has (Blocking: the guard; Carrying: the lift over the
--   head; Charging: the charge-up crouch; Reviving: the kneel over an ally), your own held prompt and emotes.
--   Their edges play one-shots too: lift and heave when a carry starts and ends, the Awakening burst.
-- * action: one-shots (every cast, each weapon's combo and moves, windups, channels, gadgets, interact, catch,
--   block hits and parries, guard breaks, the flinch). Soft ones (transitions, flinches) never cut a cast.
--   A clip moves only the joints it lists, so a cast in the air keeps the flight legs; a hero running on the
--   ground keeps most of the Animator's stride under a cast that moves the legs.
-- Poses are written to each joint's Transform (Motor6D or AnimationConstraint, Shared.RigJoints) in
-- PreSimulation, after the Animator, blended from what the Animator
-- set (or from rest where it set nothing). Transform is local to each device, so every device animates
-- everyone it can see; heroes past HeroAnim.range are left alone, past nearRange they update every other frame.
-- * tracks (Everything Left 204, 205, 206, 2026-11-23): a clip with an uploaded Animation (Config.AnimIds, Shared
--   .AnimTracks) plays through your hero's Animator instead of its code pose: the mode pose as a full-body track, a
--   held state or an action on the upper body (the legs and the Root stay the code layer so the stride and the
--   flight pitch carry on). Your tracks replicate to every device, which spots them by id and skips that layer's code
--   pose; until a track has loaded (or when it never does, or the id is 0) the code pose plays, as before.
-- PLACEHOLDER ANIMATION: hand-keyed poses (HeroAnim, HeroMoves), baked and polished into the uploaded tracks.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local HeroAnim = require(Shared:WaitForChild("HeroAnim"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local RigJoints = require(Shared:WaitForChild("RigJoints"))
local CarryPose = require(Shared:WaitForChild("CarryPose"))
local StealthAnim = require(Shared:WaitForChild("StealthAnim"))
local EyeBeams = require(Shared:WaitForChild("EyeBeams"))
local AnimTracks = require(Shared:WaitForChild("AnimTracks"))
local MoveController = require(script.Parent.MoveController)
local InputController = require(script.Parent.InputController)
local QualityController = require(script.Parent.QualityController)

local HeroAnimator = {}

local player = Players.LocalPlayer
local IDENTITY = CFrame.identity
local RAD = math.rad

-- the uploaded tracks (Shared.AnimTracks): ids by clip, each clip's mask, and clip by id for others' tracks
local ANIM_IDS: { [string]: number } = (Config.AnimIds and Config.AnimIds.ids) or {}
local MASKS = AnimTracks.masks(HeroAnim)
local BY_ID = AnimTracks.byId(ANIM_IDS)
local TRACKS_ON = AnimTracks.any(ANIM_IDS)
local UPPER = AnimTracks.UPPER

type Action = {
	clip: string,
	start: number,
	dur: number,
	holdUntil: number?,
	holdT: number?,
	soft: boolean?,
}
type Rig = {
	char: Model,
	root: BasePart,
	hum: Humanoid?,
	motors: { [string]: Motor6D },
	jointN: number,
	scanAt: number,
	written: { [Motor6D]: CFrame },
	modeFrom: string?,
	modeTo: string?,
	modeAt: number,
	modeFromAt: number?,
	action: Action?,
	frame: number,
	-- the held weapon's ready stance (HeroAnim.holdClip): the clip, how much of it shows, the carried weapon's id
	holdClip: string?,
	holdW: number,
	holdLast: number,
	weaponId: number?,
	weaponAt: number,
	-- the animation pass: the raw mode for transitions, the fall speed for landings, the held state pose
	rawMode: string?,
	fall: number,
	lastVy: number,
	stateClip: string?,
	stateW: number,
	carrying: boolean,
	awake: boolean,
	blocking: boolean,
	basicN: number,
	basicAt: number,
	emoteUntil: number,
	promptUntil: number,
	-- an emote's held pose on joints whose C0 cannot be tweened (AnimationConstraints): EmoteFx.play's angles,
	-- premultiplied onto Transform (C0 * R * Transform), faded in and out
	posed: { [string]: { number } }?,
	posedUntil: number,
	posedW: number,
	-- the uploaded tracks: yours (loaded through your Animator) or, on another hero, the clips its replicated
	-- tracks play now (present)
	tracks: { [string]: any },
	trackUsed: { [string]: number }, -- when each loaded track was last asked for (the cap lets the oldest idle go)
	trackN: number,
	modeTrack: AnimationTrack?,
	modeFromLive: boolean,
	stateTrack: AnimationTrack?,
	stateTrackClip: string?,
	actTrack: AnimationTrack?,
	actTrackFor: Action?,
	actFading: boolean,
	stateFading: boolean,
	-- the weapon stance's track (yours): its clip, whether it fades out, the weight it plays at
	holdTrack: AnimationTrack?,
	holdTrackClip: string?,
	holdFading: boolean,
	holdTrackW: number,
	present: { [string]: boolean },
	presentAt: number, -- when the replicated tracks were last looked up (every Config.Fx.animTracks.scanGap s)
}

local rigs: { [Player]: Rig } = {}
local spawnedAt = os.clock()

-- the joints by R15 name: Motor6Ds, or the AnimationConstraints Roblox's Avatar Joint Upgrade spawns player
-- characters with (fix-anims 2026-11-19: only Motor6Ds were looked for, so on an upgraded character every
-- clip silently did nothing). Both take Transform the same way.
local function motorsOf(char: Model): { [string]: Motor6D }
	return RigJoints.of(char) :: any
end

local function rigOf(p: Player): Rig?
	local char = p.Character
	if not char then
		rigs[p] = nil
		return nil
	end
	local r = rigs[p]
	if r and r.char == char and r.root.Parent then
		-- a joint that streamed in late or was rebuilt (a look refit): look again, at most once a second
		local waist = r.motors.Waist
		if (r.jointN < 15 or not (waist and waist.Parent)) and os.clock() - r.scanAt > 1 then
			r.scanAt = os.clock()
			r.motors = motorsOf(char :: Model)
			r.jointN = 0
			for _ in r.motors do
				r.jointN += 1
			end
		end
		return r
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not (root and root:IsA("BasePart")) then
		return nil
	end
	local motors = motorsOf(char :: Model)
	if not motors.Waist then
		-- not an R15 rig (yet); said once per spawn if your own hero still has no joints after 5 s
		if p == player and char:GetAttribute("AnimWarned") == nil and os.clock() - spawnedAt > 5 then
			char:SetAttribute("AnimWarned", true)
			warn(
				"[HeroAnimator] your hero has no R15 Waist joint (Motor6D or AnimationConstraint): no clips play"
			)
		end
		return nil
	end
	r = {
		char = char :: Model,
		root = root :: BasePart,
		hum = (char :: Model):FindFirstChildOfClass("Humanoid"),
		motors = motors,
		jointN = 0,
		scanAt = os.clock(),
		written = {},
		modeFrom = nil,
		modeTo = nil,
		modeAt = 0,
		action = nil,
		frame = 0,
		holdClip = nil,
		holdW = 0,
		holdLast = 0,
		weaponId = nil,
		weaponAt = -1,
		rawMode = nil,
		fall = 0,
		lastVy = 0,
		stateClip = nil,
		stateW = 0,
		-- what the hero is doing when first seen counts as already started (no lift or burst replayed)
		carrying = p:GetAttribute("Carrying") ~= nil,
		awake = p:GetAttribute("Awakened") == true,
		blocking = p:GetAttribute("Blocking") == true,
		basicN = 0,
		basicAt = 0,
		emoteUntil = 0,
		promptUntil = 0,
		posed = nil,
		posedUntil = 0,
		posedW = 0,
		tracks = {},
		trackUsed = {},
		trackN = 0,
		presentAt = -math.huge,
		modeTrack = nil,
		modeFromLive = false,
		stateTrack = nil,
		stateTrackClip = nil,
		actTrack = nil,
		actTrackFor = nil,
		actFading = false,
		stateFading = false,
		holdTrack = nil,
		holdTrackClip = nil,
		holdFading = false,
		holdTrackW = 1,
		present = {},
	}
	local kinds = {}
	for _, j in motors do
		r.jointN += 1
		kinds[j.ClassName] = true
	end
	rigs[p] = r
	if p == player then
		-- one line per spawn for the Studio check (fix-anims): how many joints were found and of what kind
		local names = {}
		for k in kinds do
			table.insert(names, k)
		end
		print(string.format("[HeroAnimator] your hero: %d joints (%s)", r.jointN, table.concat(names, ", ")))
	end
	return r
end

local function toCFrame(a: { number }): CFrame
	local cf = CFrame.Angles(RAD(a[1]), RAD(a[2]), RAD(a[3]))
	if a[4] ~= 0 then
		cf = CFrame.new(0, a[4], 0) * cf
	end
	return cf
end

-- Your hero's track for a clip in a layer ("mode", "state", "action"), loaded once through the Animator; nil when the
-- clip has no id, its mask does not fit the layer, the hero is someone else's (their own device plays theirs) or the
-- load failed (the code pose plays)
local function trackFor(r: Rig, p: Player, layer: string, clip: string?): AnimationTrack?
	if not TRACKS_ON or p ~= player or not clip then
		return nil
	end
	local id = AnimTracks.use(ANIM_IDS, MASKS, layer, clip)
	if id == 0 then
		return nil
	end
	local key = layer .. ":" .. clip
	local have = r.tracks[key]
	if have ~= nil then
		if have ~= false then
			r.trackUsed[key] = os.clock()
		end
		return if have == false then nil else have
	end
	-- (the missions lane's phone pass, 2026-11-23) at the cap, the least recently used idle track is let go first
	local AT = Config.Fx.animTracks
	while r.trackN >= AT.maxLoaded do
		local oldKey, oldAt = nil, math.huge
		for k, t in r.tracks do
			if
				t ~= false
				and t ~= r.modeTrack
				and t ~= r.stateTrack
				and t ~= r.actTrack
				and t ~= r.holdTrack
				and not t.IsPlaying
				and (r.trackUsed[k] or 0) < oldAt
			then
				oldKey, oldAt = k, r.trackUsed[k] or 0
			end
		end
		if not oldKey then
			break
		end
		local old = r.tracks[oldKey]
		r.tracks[oldKey], r.trackUsed[oldKey] = nil, nil
		r.trackN -= 1
		pcall(function()
			old:Destroy()
		end)
	end
	local animator = r.hum and r.hum:FindFirstChildOfClass("Animator")
	if not animator then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = "rbxassetid://" .. id
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(anim)
	end)
	if not ok or not track then
		r.tracks[key] = false
		return nil
	end
	local prio = (Enum.AnimationPriority :: any)[AnimTracks.PRIORITY[layer]]
	pcall(function()
		track.Priority = prio
		track.Looped = HeroAnim.loops(clip)
	end)
	r.tracks[key] = track
	r.trackUsed[key] = os.clock()
	r.trackN += 1
	return track
end

-- a track that has loaded (an Animation that never loads keeps a length of 0: the code pose stays)
local function loaded(t: AnimationTrack?): boolean
	return t ~= nil and t.Length > 0
end

-- a loaded track still on (playing, or fading out because we stopped it): one that ran out by itself (a slow frame
-- past a one-shot's end) hands back to the code pose, which holds the clip's last key
local function driving(t: AnimationTrack?, fading: boolean): boolean
	return loaded(t) and ((t :: AnimationTrack).IsPlaying or fading)
end

local function stopTrack(t: AnimationTrack?, fade: number)
	if t then
		pcall(function()
			t:Stop(fade)
		end)
	end
end

local function playTrack(t: AnimationTrack?, fade: number)
	if t then
		pcall(function()
			t:Play(fade, 1, HeroAnimator.timeScale)
		end)
	end
end

-- a track's speed: the slow-mo finisher's, 0 while held (a hit-stop) or once a one-shot reaches its end (it holds the
-- last frame like the code clip does, for a windup or a held state longer than the clip)
local function pace(t: AnimationTrack?, held: boolean)
	if not t or t.Length <= 0 then
		return
	end
	local want = HeroAnimator.timeScale
	if held or (not t.Looped and t.TimePosition >= t.Length - 0.04) then
		want = 0
	end
	if t.Speed ~= want then
		t:AdjustSpeed(want)
	end
end

-- another hero's replicated tracks: the clips they play now (their device loaded them; nothing loads here)
local function scanPresent(r: Rig)
	local now = os.clock()
	if now - r.presentAt < Config.Fx.animTracks.scanGap then
		return -- looked up a moment ago (a list per hero per frame is a lot for a phone)
	end
	r.presentAt = now
	table.clear(r.present)
	local animator = r.hum and r.hum:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	for _, t in (animator :: Animator):GetPlayingAnimationTracks() do
		local anim = t.Animation
		local clip = anim and BY_ID[AnimTracks.parseId(anim.AnimationId)]
		if clip and t.Length > 0 then
			r.present[clip] = true
		end
	end
end

-- your display mode: MoveController's, with a zip or launch arc and swimming told apart (the MoveMode you send)
local function displayMode(): string
	local mode = MoveController.mode
	if mode == "dash" and MoveController.arcing() then
		return "arc"
	end
	if MoveController.rolling() ~= 0 then
		return "barrelRoll" -- Flight rank 5's Barrel Roll (2026-11-23)
	end
	if mode == "air" and os.clock() < MoveController.vaultUntil then
		return "climbVault" -- over the top of a Hulk climb (move-2)
	end
	-- the feel moves (Shared.FeelAnim): a wall kick-jump, a dolphin leap or a pound bounce shown over the air mode;
	-- the pole swing mirrored when the pole is on the left
	if mode == "air" and os.clock() < MoveController.feelPoseUntil and MoveController.feelPose ~= "" then
		return MoveController.feelPose
	end
	if mode == "poleSwing" and MoveController.poleLeft then
		return "poleSwingL"
	end
	-- the hero carry (EL 879, Controllers.RideClient): flying with a squadmate held under the arms
	if mode == "fly" and MoveController.carrying then
		return "carrying"
	end
	if mode == "ground" then
		local r = rigs[player]
		local hum = r and r.hum
		if hum and hum:GetState() == Enum.HumanoidStateType.Swimming then
			return "swim"
		end
	end
	return mode
end

local function modeOf(p: Player): string?
	if p == player then
		return displayMode()
	end
	local n = p:GetAttribute("Move")
	return if type(n) == "number" then HeroAnim.MODES[n] else nil
end

local function busy(r: Rig, now: number): boolean
	local a = r.action
	return a ~= nil and not a.soft and now - a.start < a.dur
end

-- start an action clip on a hero (dur overrides the clip's length: channels, windups). soft: a transition or a
-- reaction that never cuts a cast in progress (and any cast cuts it)
function HeroAnimator.play(p: Player?, clip: string, dur: number?, soft: boolean?)
	if not p or not HeroAnim.CLIPS[clip] then
		return
	end
	local r = rigOf(p :: Player)
	if not r then
		return
	end
	local now = os.clock()
	if soft and busy(r, now) then
		return
	end
	local a: Action = { clip = clip, start = now, dur = dur or HeroAnim.CLIPS[clip].dur, soft = soft }
	r.action = a
	-- its uploaded track (yours): the last one fades out, this one in
	if TRACKS_ON and p == player then
		stopTrack(r.actTrack, HeroAnim.fadeOut)
		local t = trackFor(r, p :: Player, "action", clip)
		r.actTrack, r.actTrackFor = t, if t then a else nil
		r.actFading = false
		if t then
			pcall(function()
				t.TimePosition = 0
			end)
			playTrack(t, HeroAnim.fadeIn)
		end
	end
end

-- the action a hero plays now (TetherFx swings the whip, yo-yo and rope dart lines along it): clip, time, length
function HeroAnimator.actionOf(p: Player): (string?, number, number)
	local r = rigs[p]
	local a = r and r.action
	if not a then
		return nil, 0, 0
	end
	return a.clip, os.clock() - a.start, a.dur
end

-- the carried weapon's id on a hero's look (LookKit puts it on the look's Weapon folder; re-read twice a second)
local function weaponOf(r: Rig, now: number): number?
	if now - r.weaponAt > 0.5 then
		r.weaponAt = now
		local look = r.char:FindFirstChild("HeroLook")
		local wf = look and look:FindFirstChild("Weapon")
		local id = wf and wf:GetAttribute("WeaponId")
		r.weaponId = if type(id) == "number" then id else nil
	end
	return r.weaponId
end

local function familyOfId(id: number?): string?
	local w = id and Config.Weapons.list[id]
	return if w then w[2] else nil
end

-- the weapon stance to show now (nil: none): the weapon held, standing, running or jumping
local function stanceOf(r: Rig, p: Player, now: number): string?
	if p:GetAttribute("Held") ~= "weapon" or not HeroAnim.holdsIn(r.modeTo) then
		return nil
	end
	local id = weaponOf(r, now)
	local fam = familyOfId(id)
	return if fam then HeroAnim.holdClip(id, fam) else nil
end

-- the held state pose (nil: none), by priority
local CARRY_CLIP: { [string]: string } = CarryPose.CLIP
local function stateOf(r: Rig, p: Player, now: number): string?
	if p:GetAttribute("Downed") == true then
		return nil
	end
	if p:GetAttribute("Reviving") ~= nil then
		return "revive"
	elseif p:GetAttribute("Carrying") ~= nil then
		-- the hold pose by ThrowService's grip (fix-carry, Shared.CarryPose.CLIP): overhead on both fists, up on the
		-- right fist, both hands raised to a floated thing; "club" (an older grip) keeps pt-anims' robot hold
		local grip = p:GetAttribute("CarryGrip")
		if grip == "club" then
			return "robotHold"
		end
		return CARRY_CLIP[grip :: any] or "carry"
	elseif p:GetAttribute("Blocking") == true then
		local shield = p:GetAttribute("Held") == "weapon" and familyOfId(weaponOf(r, now)) == "shield"
		return if shield then "guardShield" else "guard"
	elseif p:GetAttribute("Charging") ~= nil and p ~= player then
		return "powerCharge" -- yours shows the cast's own wind-up (CombatClient)
	elseif p:GetAttribute("Sneaking") == true and r.modeTo == nil then
		-- stealth (2026-11-21): the sneak crouch on the ground, walking or still (Shared.StealthAnim)
		local v = r.root.AssemblyLinearVelocity
		local moving = v.X * v.X + v.Z * v.Z > StealthAnim.walkSpeed * StealthAnim.walkSpeed
		return if moving then "sneakWalk" else "sneakIdle"
	elseif now < r.promptUntil then
		return "interactHold"
	elseif now < r.emoteUntil then
		return "emoteBob"
	end
	return nil
end

local function familyOf(row: any): string?
	return familyOfId(row.weapon)
end

-- an ability cast: its clip from the row and the combo step (a basic with no combo alternates on its own count)
function HeroAnimator.cast(p: Player?, row: any, step: number?)
	if not row or not p then
		return
	end
	local s = step
	if row.slot == "basic" and not row.hits then
		local r = rigOf(p :: Player)
		if r then
			local now = os.clock()
			r.basicN = if now - r.basicAt < 1.2 then r.basicN + 1 else 1
			r.basicAt = now
			s = r.basicN
		end
	end
	local clip = HeroAnim.castClip(row, familyOf(row), s)
	if EyeBeams.uses(Config, p:GetAttribute("BeamFrom"), row) and not row.sweep then
		clip = EyeBeams.clip(row) -- eye beams (2026-11-21): the head-forward stare, not the hand pose
	end
	local dur = nil
	if row.channel and HeroAnim.loops(clip) then
		dur = (row.channel or 1) * (row.tick or 0.25)
	elseif row.sweep and HeroAnim.loops(clip) then
		dur = row.hold or 3 -- a held beam or breath (2026-11-23): held until it stops (HeroAnimator.stopAction)
	end
	HeroAnimator.play(p, clip, dur)
end

-- End the action clip a hero plays now (a held beam or breath stopped early), back to the travel pose
function HeroAnimator.stopAction(p: Player?)
	local r = p and rigs[p]
	if r then
		r.action = nil
		stopTrack(r.actTrack, HeroAnim.fadeOut)
		r.actTrack, r.actTrackFor = nil, nil
	end
end

-- a grabbed robot swung as a weapon (pt-combat): step 1, 2, 3... alternates the swing and the backhand;
-- slam brings it down overhead. Every device calls it from the swing's event.
function HeroAnimator.robotSwing(p: Player?, step: number?, slam: boolean?)
	local clip = if slam then "robotSlam" elseif (step or 1) % 2 == 0 then "robotSwingBack" else "robotSwing"
	HeroAnimator.play(p, clip)
end

-- a cast time or a charge-up: the pose for the row (both hands, heavy, or aimed), held for `seconds`
function HeroAnimator.windup(p: Player?, seconds: number, row: any?)
	local clip = HeroAnim.windupClip(row, if row then familyOf(row) else nil)
	if p and EyeBeams.uses(Config, p:GetAttribute("BeamFrom"), row) then
		clip = EyeBeams.clip(row, true) -- eye beams: fingers to the temples while the eyes charge
	end
	HeroAnimator.play(p, clip, math.max(0.2, seconds))
end

-- a flinch when hit, unless the hero is mid-cast (the cast wins); a heavy hit staggers, others twist away
local flinchN = 0
function HeroAnimator.hit(p: Player?, heavy: boolean?)
	if not p then
		return
	end
	local r = rigOf(p :: Player)
	if r and p:GetAttribute("Blocking") == true then
		return -- the guard takes it (GuardFx plays the block hit)
	end
	flinchN += 1
	local pick = if heavy then "flinchHeavy" else ({ "flinch", "flinchL", "flinchR" })[flinchN % 3 + 1]
	HeroAnimator.play(p, pick, nil, true)
end

-- the hit-stop: your own action clip holds still for a moment (CombatClient pauses the Animator too)
function HeroAnimator.freeze(seconds: number)
	local r = rigs[player]
	local a = r and r.action
	if a then
		local now = os.clock()
		a.holdT = a.holdT or (now - a.start)
		-- (first-30) the longer hold wins: an impact frame's cut never shortens the hit stop it lands with
		a.holdUntil = math.max(a.holdUntil or 0, now + seconds)
	end
end

function HeroAnimator.byUserId(id: number?): Player?
	return if id then Players:GetPlayerByUserId(id) else nil
end

-- every button's own move (gadgets, catch, interact, block reactions): a one-shot on that hero
function HeroAnimator.gadget(p: Player?, kind: string)
	local clip = HeroAnim.GADGET_CLIPS[kind]
	if clip then
		HeroAnimator.play(p, clip)
	end
end

-- GuardEvent (GuardFx): a hit on the guard, a perfect block, a broken guard
function HeroAnimator.guardEvent(p: Player?, kind: string)
	if not p then
		return
	end
	local r = rigOf(p :: Player)
	if kind == "block" then
		HeroAnimator.play(p, "blockHit", nil, true)
	elseif kind == "perfect" then
		HeroAnimator.play(p, "parry")
	elseif kind == "shatter" and r and (r.blocking or p:GetAttribute("Blocking") == true) then
		HeroAnimator.play(p, "guardBreak")
	end
end

-- the emote's bounce under EmoteFx's held pose (every device: EmoteFx plays it from the Emote attribute)
function HeroAnimator.emote(p: Player?, seconds: number)
	local r = p and rigOf(p :: Player)
	if r then
		r.emoteUntil = os.clock() + seconds
	end
end

-- an emote or photo pose (EmoteFx) on a rig whose joints are AnimationConstraints: joint -> { x, y, z } degrees,
-- held for `seconds` (EmoteFx tweens a Motor6D's C0 itself)
function HeroAnimator.emotePose(p: Player?, pose: { [string]: { number } }, seconds: number)
	local r = p and rigOf(p :: Player)
	if r then
		r.posed = pose
		r.posedUntil = os.clock() + seconds
	end
end

-- The slow-mo finisher (lore step 7, FinisherFx): every hero's clips run at this speed on this device only
-- (the server is never slowed). The mode clips' clock lags behind by `modeLag`; action clips start later.
HeroAnimator.timeScale = 1
-- prologue-cine (2026-11-20): the local hero's pose during a directed move (Fx.PrologueQte: sprint, arc, wall,
-- leapCrouch, brace, powerCharge...), in place of its mode's; nil: the mode's own
HeroAnimator.cineMode = nil :: string?
local modeLag = 0
local lastUpdate = 0

local LEG = HeroAnim.LEGS
local AIR = { air = true, glide = true }

-- (2026-12-25, RagdollClient) a beaten hero's loose limbs: true when it wrote this hero's joints (then no clip does)
HeroAnimator.limpPose = nil :: ((Player, BasePart, number, (string, CFrame) -> ()) -> boolean)?

local function step(r: Rig, p: Player, now: number, dt: number)
	local limp = HeroAnimator.limpPose
	if
		limp
		and limp(p, r.root, dt, function(joint: string, cf: CFrame)
			local m = r.motors[joint]
			if m then
				m.Transform = cf
				r.written[m] = cf
			end
		end)
	then
		return
	end
	local vel = r.root.AssemblyLinearVelocity
	local speed = vel.Magnitude
	local flat = Vector3.new(vel.X, 0, vel.Z).Magnitude
	-- the fall speed just before a landing (it decays, so a landing reads the last moments of the fall)
	r.fall = math.max(-vel.Y, r.fall - dt * 160, 0)
	local mode = modeOf(p)
	local downed = p:GetAttribute("Downed") == true
	-- a mode change plays its transition (a take-off, a landing...); an air jump flips
	if mode ~= r.rawMode then
		local tr = if downed then nil else HeroAnim.transition(r.rawMode, mode, r.fall, flat)
		if tr == "landHard" and p:GetAttribute("Landing") ~= nil then
			tr = "land" -- an equipped landing pose (EmoteFx) is the big landing
		end
		r.rawMode = mode
		if tr then
			HeroAnimator.play(p, tr, nil, true)
		end
	elseif mode and AIR[mode] and vel.Y - r.lastVy > HeroAnim.jumpKick and vel.Y > 12 then
		HeroAnimator.play(p, "airFlip", nil, true)
	end
	r.lastVy = vel.Y
	-- attribute edges: a lift and a heave around a carry, the Awakening burst
	local carrying = p:GetAttribute("Carrying") ~= nil
	if carrying ~= r.carrying then
		r.carrying = carrying
		-- a floated thing (telekinesis) rises without the squat
		if not carrying or p:GetAttribute("CarryGrip") ~= "mind" then
			HeroAnimator.play(p, if carrying then "lift" else "heave")
		end
	end
	local awake = p:GetAttribute("Awakened") == true
	if awake ~= r.awake then
		r.awake = awake
		if awake then
			HeroAnimator.play(p, "awaken")
		end
	end
	r.blocking = p:GetAttribute("Blocking") == true

	-- how much of the flat move is backwards from where the body faces (flyBack: the omni lean back, 2026-11-21)
	-- and to the side (+ right: the on-foot side-step, omni ground 2026-11-23)
	local back, side = 0, 0
	if speed > 1 then
		local lk = r.root.CFrame.LookVector
		local fl = Vector3.new(lk.X, 0, lk.Z)
		local fv = Vector3.new(vel.X, 0, vel.Z)
		if fl.Magnitude > 1e-3 and fv.Magnitude > 1 then
			back = math.max(0, -fv.Unit:Dot(fl.Unit))
			local rt = Vector3.new(-fl.Z, 0, fl.X).Unit -- the flat right of the look
			side = fv.Unit:Dot(rt)
		end
	end
	local ctx = {
		vy = vel.Y,
		giveUp = p:GetAttribute("GiveUp") == true,
		ride = p:GetAttribute("PowerSet") :: any,
		back = back,
		side = side,
	}
	local want = HeroAnim.modeClip(mode, speed, downed, r.modeTo, ctx)
	if p == player and HeroAnimator.cineMode and HeroAnim.CLIPS[HeroAnimator.cineMode :: string] then
		want = HeroAnimator.cineMode -- the prologue's directed move (prologue-cine): its own pose, not the mode's
	end
	local own = TRACKS_ON and p == player
	if TRACKS_ON and not own then
		scanPresent(r)
	end
	if want ~= r.modeTo then
		local wasLive = if own then loaded(r.modeTrack) else (r.modeTo ~= nil and r.present[r.modeTo] == true)
		r.modeFrom, r.modeTo, r.modeFromAt, r.modeAt = r.modeTo, want, r.modeAt, now
		r.modeFromLive = wasLive
		if own then
			stopTrack(r.modeTrack, HeroAnim.modeBlend)
			r.modeTrack = trackFor(r, p, "mode", want)
			playTrack(r.modeTrack, HeroAnim.modeBlend)
		end
	end
	-- which layers a track drives now (their code poses are skipped; nil clip names never are)
	local toLive = r.modeTo ~= nil
		and (if own then driving(r.modeTrack, false) else TRACKS_ON and r.present[r.modeTo :: string] == true)
	local fromLive = r.modeFrom ~= nil and r.modeFromLive
	local wTo = math.clamp((now - r.modeAt) / HeroAnim.modeBlend, 0, 1)
	if wTo >= 1 then
		r.modeFrom = nil
	end
	local clipNow = now - modeLag
	-- a one-shot mode clip (the flip, the vault, a bound) plays from its own start; a looping one runs on the clock
	-- (2026-11-23, nate: "the ctrl flip isnt even a flip": the flip was read at the clock's time, always past its end,
	-- so it showed its last key, a whole turn back to upright, and never turned at all)
	local from = if r.modeFrom and not fromLive
		then HeroAnim.sample(r.modeFrom, HeroAnim.modeTime(r.modeFrom, clipNow, now - (r.modeFromAt or 0)))
		else nil
	local to = if r.modeTo and not toLive
		then HeroAnim.sample(r.modeTo, HeroAnim.modeTime(r.modeTo, clipNow, now - r.modeAt))
		else nil
	-- the held state (guard, carry, charge-up, revive...) fades in and out like the stance, and hides it
	local dtHold = math.clamp(now - r.holdLast, 0, 0.1)
	r.holdLast = now
	local fade = dtHold / HeroAnim.holdBlend
	local stateWant = stateOf(r, p, now)
	if stateWant then
		r.stateClip = stateWant
	end
	r.stateW = if stateWant then math.min(1, r.stateW + fade) else math.max(0, r.stateW - fade)
	if own then
		local st = r.stateTrack
		if stateWant and (stateWant ~= r.stateTrackClip or r.stateFading) then
			-- a new held state (or the same again): the last one fades out, this one in
			stopTrack(st, HeroAnim.holdBlend)
			r.stateTrackClip = stateWant
			r.stateTrack = trackFor(r, p, "state", stateWant)
			r.stateFading = false
			if r.stateTrack then
				pcall(function()
					(r.stateTrack :: AnimationTrack).TimePosition = 0
				end)
			end
			playTrack(r.stateTrack, HeroAnim.holdBlend)
		elseif not stateWant and st and not r.stateFading then
			-- the state ends: its track fades out with the code fade (the clip name stays for the fade)
			stopTrack(st, HeroAnim.holdBlend)
			r.stateFading = true
		end
	end
	local stLive = r.stateClip ~= nil
		and (
			if own
				then r.stateTrackClip == r.stateClip and driving(r.stateTrack, r.stateFading)
				else TRACKS_ON and r.present[r.stateClip :: string] == true
		)
	local state = if r.stateW > 0 and r.stateClip
		then HeroAnim.sample(r.stateClip :: string, clipNow)
		else nil
	-- the weapon stance fades in and out (holdBlend), over the mode pose and under any action
	local stance = if stateWant then nil else stanceOf(r, p, now)
	if stance then
		r.holdClip = stance
	end
	r.holdW = if stance then math.min(1, r.holdW + fade) else math.max(0, r.holdW - fade)
	-- its uploaded track (yours, Everything Left 199): arms only at Action2, at the stance's weight; the last stance
	-- fades out as the new one fades in, and a weight change (starting or stopping a run) eases over 0.2 s
	local holdWt = HeroAnim.holdWeightFor(r.weaponId, flat)
	if own then
		local ht = r.holdTrack
		if stance and (stance ~= r.holdTrackClip or r.holdFading) then
			stopTrack(ht, HeroAnim.holdBlend)
			r.holdTrackClip = stance
			r.holdTrack = trackFor(r, p, "stance", stance)
			r.holdFading = false
			r.holdTrackW = holdWt
			local nt = r.holdTrack
			if nt then
				pcall(function()
					nt:Play(HeroAnim.holdBlend, holdWt, HeroAnimator.timeScale)
				end)
			end
		elseif not stance and ht and not r.holdFading then
			stopTrack(ht, HeroAnim.holdBlend)
			r.holdFading = true
		elseif stance and ht and math.abs(holdWt - r.holdTrackW) > 1e-3 then
			r.holdTrackW = holdWt
			pcall(function()
				ht:AdjustWeight(holdWt, 0.2)
			end)
		end
		pace(r.holdTrack, false)
	end
	local hdLive = r.holdClip ~= nil
		and r.holdW > 0
		and (
			if own
				then r.holdTrackClip == r.holdClip and driving(r.holdTrack, r.holdFading)
				else TRACKS_ON and r.present[r.holdClip :: string] == true
		)
	local hdJoints = if hdLive and r.holdClip then HeroAnim.CLIPS[r.holdClip :: string].joints else nil
	local hold = if r.holdW > 0
			and r.holdClip
			and not hdLive
		then HeroAnim.sample(r.holdClip :: string, clipNow)
		else nil
	local wHold = r.holdW * holdWt
	local act, wAct = nil, 0
	local a = r.action
	if a then
		if a.holdUntil then
			if now < a.holdUntil then
				a.start = now - (a.holdT or 0) -- held: the clip's clock stops
			else
				a.holdUntil, a.holdT = nil, nil
			end
		end
		local t = now - a.start
		wAct = HeroAnim.actionWeight(t, a.dur)
		if wAct <= 0 and t >= a.dur then
			r.action = nil
			if own and r.actTrackFor == a then
				stopTrack(r.actTrack, 0)
				r.actTrack, r.actTrackFor = nil, nil
			end
		else
			act = HeroAnim.sample(a.clip, t)
			if own and r.actTrackFor == a then
				-- the track ends with the action's fade out (a channel or windup longer than the clip loops or holds)
				if
					t >= a.dur - HeroAnim.fadeOut
					and not r.actFading
					and r.actTrack
					and r.actTrack.IsPlaying
				then
					stopTrack(r.actTrack, HeroAnim.fadeOut)
					r.actFading = true
				end
				pace(r.actTrack, a.holdUntil ~= nil and now < a.holdUntil)
			end
		end
	end
	if own then
		pace(r.modeTrack, false)
		pace(r.stateTrack, false)
	end
	local acLive = act ~= nil
		and a ~= nil
		and (
			if own
				then r.actTrackFor == a and driving(r.actTrack, r.actFading)
				else TRACKS_ON and r.present[(a :: Action).clip] == true
		)
	local actJoints = if acLive and a then HeroAnim.CLIPS[a.clip].joints else nil
	local stJoints = if stLive and r.stateClip then HeroAnim.CLIPS[r.stateClip :: string].joints else nil
	-- a cast that leaves the legs alone, cast standing still: the feet set and the knees bend under it, so the
	-- whole body moves (a running hero keeps the Animator's stride)
	local brace = if act
			and not r.modeTo
			and speed < 4
			and not HeroAnim.movesLegs((a :: Action).clip)
		then HeroAnim.sample("brace", 0)
		else nil
	-- the upper-body layer (HeroAnim.layer): running on the ground a cast shows only a little of its legs, so
	-- the stride carries on; flying, falling, gliding, swimming or riding it shows none of them and only the
	-- Root's turn, so the travel pose keeps its legs and pitch
	local legW, upper = HeroAnim.layer(r.modeTo, flat)
	local posedOn = r.posed ~= nil and now < r.posedUntil
	r.posedW = if posedOn
		then math.min(1, r.posedW + dtHold / 0.18)
		else math.max(0, r.posedW - dtHold / 0.25)
	if r.posedW <= 0 and not posedOn then
		r.posed = nil
	end
	local posed = r.posed
	for name, motor in r.motors do
		local f = from and from[name]
		local tt = to and to[name]
		local ac = act and act[name]
		local hd = hold and hold[name]
		local st = state and state[name]
		local br = brace and brace[name]
		local ep = posed and posed[name]
		-- this joint's action or state comes from its track (the Animator set it: base below)
		local acT = actJoints ~= nil and UPPER[name] == true and actJoints[name] ~= nil
		local stT = stJoints ~= nil and r.stateW > 0 and UPPER[name] == true and stJoints[name] ~= nil
		local hdT = hdJoints ~= nil and UPPER[name] == true and hdJoints[name] ~= nil
		local last = r.written[motor]
		if f or tt or ac or hd or st or br or ep or acT or stT or hdT then
			-- what the Animator set this frame, or rest if it left our last pose in place
			local base = motor.Transform
			if last and base == last then
				base = IDENTITY
			end
			local out = base
			if f then
				out = out:Lerp(toCFrame(f), if tt then 1 else 1 - wTo)
			end
			if tt then
				out = out:Lerp(toCFrame(tt), wTo)
			end
			if hdT then
				out = out:Lerp(base, wHold) -- the stance's track, over a code mode pose under it
			elseif hd then
				out = out:Lerp(toCFrame(hd), wHold)
			end
			local lw = if LEG[name] then legW else 1
			if upper and name == "Root" then
				st = st and HeroAnim.upperRoot(st)
				ac = ac and HeroAnim.upperRoot(ac)
			end
			if stT then
				out = out:Lerp(base, r.stateW) -- the state's track, over the code layers under it
			elseif st and lw > 0 then
				out = out:Lerp(toCFrame(st), r.stateW * lw)
			end
			if br then
				out = out:Lerp(toCFrame(br), wAct)
			end
			if acT then
				out = out:Lerp(base, wAct) -- the action's track
			elseif ac and lw > 0 then
				out = out:Lerp(toCFrame(ac), wAct * lw)
			end
			if ep then
				local w = r.posedW
				out = CFrame.Angles(RAD(ep[1] * w), RAD(ep[2] * w), RAD(ep[3] * w)) * out
			end
			motor.Transform = out
			r.written[motor] = out
		elseif last then
			if motor.Transform == last then
				motor.Transform = IDENTITY -- nothing animates this joint now: back to rest
			end
			r.written[motor] = nil
		end
	end
end

-- your mode to the server (at most every 0.15 s; the latest one wins), so other devices pose you
local sentMode = 0
local sentAt = 0
local function sendMode(now: number)
	local n = HeroAnim.modeIndex[displayMode()] or 1
	if n ~= sentMode and now - sentAt >= 0.15 then
		sentMode, sentAt = n, now
		Net.send("MoveMode", n)
	end
end

local function update()
	local now = os.clock()
	local dt = math.min(0.1, now - lastUpdate)
	lastUpdate = now
	local slow = HeroAnimator.timeScale
	if slow < 1 then
		local held = dt * (1 - slow)
		modeLag += held
		for _, r in rigs do
			local a = r.action
			if a and not a.holdUntil then
				a.start += held -- the action clip's clock runs at the slow speed
			end
		end
	end
	sendMode(now)
	local cam = Workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or Vector3.zero
	for _, p in Players:GetPlayers() do
		local r = rigOf(p)
		if r then
			local d = (r.root.Position - eye).Magnitude
			if d <= HeroAnim.range then
				r.frame += 1
				if p == player or d <= HeroAnim.nearRange or r.frame % 2 == 0 then
					step(r, p, now, if p == player or d <= HeroAnim.nearRange then dt else dt * 2)
				end
			end
		end
	end
end

-- fetch every uploaded Animation in the background once, so a first cast or take-off plays its track, not the code
-- pose while it loads
local function preload()
	if not TRACKS_ON then
		return
	end
	task.delay(4, function()
		local list = {}
		-- low: only the travel poses ahead of time (the rest load the first time they play)
		local all = Config.Fx.animTracks.preloadAll[QualityController.name] ~= false
		for clip, id in ANIM_IDS do
			if type(id) == "number" and id > 0 and (all or MASKS[clip] == "full") then
				local anim = Instance.new("Animation")
				anim.AnimationId = "rbxassetid://" .. id
				table.insert(list, anim)
			end
		end
		pcall(function()
			game:GetService("ContentProvider"):PreloadAsync(list)
		end)
	end)
end

function HeroAnimator.init()
	RunService.PreSimulation:Connect(FrameProf.wrap("HeroAnimator", update))
	preload()
	-- the two-handed weapon copies (HeroAnim.warm): one solved a frame after load, so no first swing waits
	local warming: RBXScriptConnection? = nil
	warming = RunService.Heartbeat:Connect(function()
		if not HeroAnim.warm() and warming then
			warming:Disconnect()
			warming = nil
		end
	end)
	Players.PlayerRemoving:Connect(function(p)
		rigs[p] = nil
	end)
	player.CharacterAdded:Connect(function()
		sentMode = 0
		spawnedAt = os.clock()
	end)
	-- interact: a terminal, a door, a quest giver (ProximityPrompts fire only for you; others see their result)
	ProximityPromptService.PromptTriggered:Connect(function(_prompt, who)
		if who == player then
			local r = rigs[player]
			if r then
				r.promptUntil = 0
			end
			HeroAnimator.play(player, "interact", nil, true)
		end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(_prompt, who)
		local r = who == player and rigOf(player)
		if r then
			r.promptUntil = os.clock() + 30
		end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(function(_prompt, who)
		local r = who == player and rigs[player]
		if r then
			r.promptUntil = 0
		end
	end)
	-- the interact key (Catch): reach out and pull in (a grab then shows the lift, from Carrying)
	InputController.Pressed:Connect(function(action)
		if action == "Catch" then
			HeroAnimator.play(player, "catch", nil, true)
		end
	end)
end

return HeroAnimator
