-- CitizenRenderer: draws the server's citizens from Citizen.Delta (4 Hz, unreliable; CitizenBuffer). Packets
-- are buffered by arrival time and drawn 0.3 s in the past, interpolated, so 4 Hz walks smoothly. Every
-- citizen is on the same blocky R15 rig as the heroes (nate, 2026-11-16: "literally everyone should be r15";
-- NpcRig): pooled by its 6 colour sets (shirt on the torso and sleeves, skin on the forearms, hands and head
-- with the classic face, pants and darker shoes), with blocky hair picked from its id, posed on its R15
-- joints in code: a walk swing, a standing idle, and a run with arms up when fleeing. Far citizens pose every
-- few frames. Citizens are never hurt or shown hurt (spec: Destruction); a hidden citizen (safe in a shelter)
-- is simply not sent. The device preset (QualityController) sets how many are drawn (the nearest) and how
-- often far ones pose (phone pass: low draws 30 of the 60, so half the bodies and clothes Textures).
-- Motion (2026-11-19, as the robots since 2026-11-18): the nearest citizens play Roblox's own R15 idle, walk and
-- run (Controllers.NpcLoco, Shared.LocoMath, Config.Destruction.citizens.loco), speed-matched to their drawn
-- motion, each with its own idle; the flee is the run with the arms thrown up, and the lore step 12 cheers and
-- flinches are arms written over the clips (NpcRig.over, so the feet keep walking). Only the nearest few per
-- preset animate (citizenAnimNear, citizenAnimMax; phones 8); farther ones keep the code poses below, stepped
-- every few frames. Drawn in PreSimulation, after the Animator, so the poses written over the clips show.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local CitizenBuffer = require(Shared:WaitForChild("CitizenBuffer"))
local Rng = require(Shared:WaitForChild("Rng"))
local RigMath = require(Shared:WaitForChild("RigMath"))
local BodyShape = require(Shared:WaitForChild("BodyShape"))
local NpcRig = require(Shared:WaitForChild("NpcRig"))
local ClothesMap = require(Shared:WaitForChild("ClothesMap"))
local QualityRules = require(Shared:WaitForChild("QualityRules"))
local NpcAnim = require(Shared:WaitForChild("NpcAnim")) -- pt-anims: idle gestures
local RepTiers = require(Shared:WaitForChild("RepTiers")) -- lore step 12: citizens cheer or flinch
local Players = game:GetService("Players")

local LocoMath = require(Shared:WaitForChild("LocoMath"))

local QualityController = require(script.Parent.QualityController)
local NpcLoco = require(script.Parent.NpcLoco)
local LifePlan = require(Shared:WaitForChild("LifePlan")) -- the living world: point, photo, cheer
local PhaseClient = require(script.Parent.PhaseClient) -- "Hide you fully" (nate, 2026-11-20)

local CitizenRenderer = {}
CitizenRenderer.hidden = false -- PrologueFx: true while the hero is in the prologue
-- CinemaClient (nate's playtest 2026-11-21): while a scene runs, no citizen is drawn within this many studs of
-- the camera, so a shot never looks out from inside a person walking by; nil: no gap
CitizenRenderer.clearAt = nil :: Vector3?
CitizenRenderer.clearRadius = 0

local C = Config.Destruction.citizens
local LOCO = C.loco
local FLEE, PAUSE = 2, 1
local SIDES = { { "Left", -1 }, { "Right", 1 } }
-- one rig layout per body (C.bodies: gender and build), each in its body set's shape
local layouts: { [number]: RigMath.Layout } = {}
local function bodyLook(i: number): any
	local b = C.bodies[i] or C.bodies[1]
	return { gender = b[1], build = b[2], height = 3 }
end
local function layoutOf(i: number): RigMath.Layout
	local l = layouts[i]
	if not l then
		local factors = BodyShape.factors(Config, bodyLook(i))
		l = RigMath.layout(Config.HeroRig, factors, 1)
		layouts[i] = l
	end
	return l
end

-- The Roblox look (once the heroes' clothes are uploaded): the uploaded shirts, pants and faces citizens pick
-- from by their id
local function uploaded(map: { [string]: number }): { string }
	local out = {}
	for _, id in map do
		if id ~= 0 then
			table.insert(out, "rbxassetid://" .. id)
		end
	end
	table.sort(out) -- the same order on every device, so a citizen looks the same to everyone
	return out
end
local SHIRTS = uploaded(Config.Creator.clothes.shirts)
local PANTS = uploaded(Config.Creator.clothes.pants)
-- Roblox catalog faces (nate, 2026-11-19: NPCs should look like Roblox avatars); the old drawn faces only if none
local FACES: { string } = NpcRig.catalogFaces()
for _, fname in if #FACES > 0 then {} else Config.NpcLooks.faceOrder do
	local f = Config.NpcLooks.faces[fname]
	if f and f.human ~= 0 then
		table.insert(FACES, "rbxassetid://" .. f.human)
	end
end
local ROBLOX = Config.Creator.clothes.on and #SHIRTS > 0 and #PANTS > 0
local TINTS = C.clothesTints

type Body = {
	model: Model,
	rig: NpcRig.Rig,
	hair: BasePart,
	group: number, -- its hair group (keyOf)
	clothes: { [string]: { Texture } }?, -- the Roblox look's Textures by part
	shown: number, -- how much of them is drawn (ClothesMap.level)
	face: Decal?,
	color: number,
	key: number,
	pos: Vector3,
	yaw: number,
	phase: number,
	gait: number?, -- (Lane B polish 2026-11-23) cycles of its motion-captured gait walked so far
	speed: number,
	state: number,
	-- Roblox's own idle, walk and run on this body (NpcLoco), loaded the first time it is near enough
	loco: NpcLoco.Loco?,
	locoTried: boolean,
	animated: boolean, -- the clips play on it this frame
	bag: BasePart?, -- the shopping bag in its right hand (Everything Left 275)
	sit: boolean, -- sits on a street bench (Everything Left 275)
	act: number?, -- (2026-12-25) films a hero 1, cheers one 2, knocked over 3 (Shared.CrowdMood, CitizenBuffer)
	downAt: number?,
	upAt: number?, -- getting up since
}

local snapshots: { { t: number, rows: { [number]: CitizenBuffer.Row } } } = {}
local lastSeq = 0
local live: { [number]: Body } = {}
local pool: { [number]: { Body } } = {}
local folder: Folder
local frame = 0

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

-- A pool key: the colour set, the body and the hair group (a pooled body only goes back to a citizen with all
-- three the same). Each hair group's rigs wear the same few catalog hairs (NpcRig.showHair), so a citizen's
-- hair is the same on every device.
local HAIR_GROUPS = 6
local function keyOf(color: number, bodyIndex: number, group: number): number
	return (color * 16 + bodyIndex) * HAIR_GROUPS + group
end

local function newBody(color: number, bodyIndex: number, group: number): Body
	local set = C.colors[color] or C.colors[1]
	local rig = NpcRig.person(
		layoutOf(bodyIndex),
		"Citizen" .. group,
		rgb(set[1]),
		rgb(set[2]),
		rgb(set[3]),
		rgb(C.hair[1]),
		BodyShape.setKey(Config, bodyLook(bodyIndex))
	)
	rig.model.Parent = folder
	local clothes: { [string]: { Texture } }? = nil
	if ROBLOX then
		-- skin under the clothes (short sleeves, shorts and the hands show it); assign picks the outfit
		for _, p in rig.parts do
			p.Color = rgb(set[3])
		end
		clothes = NpcRig.dressPair(rig, SHIRTS[1], PANTS[1], Config.NpcLooks.offsetSign)
	end
	return {
		model = rig.model,
		rig = rig,
		hair = rig.model:FindFirstChild("Hair") :: BasePart,
		clothes = clothes,
		face = rig.parts.Head:FindFirstChild("face") :: Decal?,
		color = color,
		key = keyOf(color, bodyIndex, group),
		group = group,
		pos = Vector3.zero,
		yaw = 0,
		phase = 0,
		speed = 0,
		state = 0,
		shown = 2,
		loco = nil,
		locoTried = false,
		animated = false,
		sit = false,
	}
end

local function acquire(color: number, bodyIndex: number, group: number): Body
	local list = pool[keyOf(color, bodyIndex, group)]
	local body = list and table.remove(list)
	if body then
		body.model.Parent = folder
		return body
	end
	return newBody(color, bodyIndex, group)
end

-- Back to the code poses: the clips stop and every joint is written again
local function unanimate(body: Body)
	if body.loco then
		NpcLoco.stop(body.loco)
	end
	if body.animated then
		body.animated = false
		NpcRig.overDone(body.rig)
		NpcRig.rest(body.rig)
	end
end

-- A shopping bag in the right hand (a citizen out of a shop, Everything Left 275): a paper bag in one of the
-- shops' colours with a folded top and two rope handles, hanging under the hand; nil takes it away
local function setBag(body: Body, id: number?)
	if body.bag then
		body.bag:Destroy()
		body.bag = nil
	end
	local hand = body.rig.parts and body.rig.parts.RightHand
	if not id or not hand then
		return
	end
	local cols = Config.Life.citizens.bagColors
	local c = cols[Rng.hash(id, 7717) % #cols + 1]
	local function piece(name: string, size: Vector3, off: CFrame, color: Color3, parent: Instance): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Massless = true
		p.Anchored = false
		p.CFrame = hand.CFrame * off
		local w = Instance.new("WeldConstraint")
		w.Part0 = hand
		w.Part1 = p
		w.Parent = p
		p.Parent = parent
		return p
	end
	local bag = piece("ShopBag", Vector3.new(1.0, 1.1, 0.45), CFrame.new(0, -1.05, 0), rgb(c), body.model)
	local fold = rgb(c):Lerp(Color3.new(1, 1, 1), 0.35)
	piece("Fold", Vector3.new(1.02, 0.14, 0.47), CFrame.new(0, -0.55, 0), fold, bag)
	local rope = Color3.fromRGB(240, 236, 226)
	for _, x in { -0.22, 0.22 } do
		piece(
			"Handle",
			Vector3.new(0.06, 0.4, 0.06),
			CFrame.new(x, -0.3, 0) * CFrame.Angles(0, 0, x * -1.2),
			rope,
			bag
		)
	end
	body.bag = bag
end

local function release(body: Body)
	setBag(body, nil)
	unanimate(body)
	body.act, body.downAt, body.upAt = nil, nil, nil
	body.model.Parent = nil
	pool[body.key] = pool[body.key] or {}
	table.insert(pool[body.key], body)
end

-- The Roblox look: this citizen's shirt, pants, their colours and its face, all from its id
local function dress(body: Body, id: number, topTint: Color3?, bottomTint: Color3?)
	local clothes = body.clothes
	if not clothes then
		return
	end
	local h = Rng.hash(id, 6007)
	local shirt = SHIRTS[h % #SHIRTS + 1]
	local pants = PANTS[(h // 13) % #PANTS + 1]
	local top = topTint or rgb(TINTS.shirts[(h // 211) % #TINTS.shirts + 1])
	local bottom = bottomTint or rgb(TINTS.pants[(h // 4099) % #TINTS.pants + 1])
	NpcRig.redressPair(body.rig, clothes, shirt, pants, top, bottom)
	if body.face and #FACES > 0 then
		body.face.Texture = FACES[(h // 77777) % #FACES + 1]
	end
end

-- Its face and catalog hair, from its id (with or without the Roblox clothes)
local function looks(body: Body, id: number)
	local h = Rng.hash(id, 6007)
	if body.face and #FACES > 0 then
		body.face.Texture = FACES[(h // 77777) % #FACES + 1]
	end
	NpcRig.showHair(body.rig, body.group * 131, h // 1171)
end

-- The park's people (2026-11-20, Fx.ParkLife): a pooled citizen body for a jogger, a walker, a picnic or a busker,
-- dressed from its id like any citizen (catalog face and hair, the uploaded clothes); giveBack returns it to the pool.
-- The park poses and places it itself (this module's render never touches a borrowed body).
function CitizenRenderer.borrow(id: number): Body
	local h = Rng.hash(id, 4243)
	local color = h % #C.colors + 1
	local bodyIndex = (h // 7) % #C.bodies + 1
	local group = (h // 61) % HAIR_GROUPS
	local body = acquire(color, bodyIndex, group)
	dress(body, id)
	looks(body, id)
	return body
end

function CitizenRenderer.giveBack(body: Body)
	release(body)
end

-- Another scene's person dressed like a citizen (Everything Left 406: the prologue's crowd and the intro film's
-- citizens, Fx.PrologueFx): skin under the uploaded shirt and pants with their tints, a catalog face and catalog
-- hair, all picked from `id` the same way on every device; the rig's plain colours stay while the clothes are off.
-- top / bottom: the shirt's and pants' tints instead of the picked ones (the prologue's kid in yellow, the shover in red)
function CitizenRenderer.dressRig(rig: NpcRig.Rig, id: number, skin: Color3, top: Color3?, bottom: Color3?)
	local clothes: { [string]: { Texture } }? = nil
	if ROBLOX then
		for _, p in rig.parts do
			p.Color = skin
		end
		clothes = NpcRig.dressPair(rig, SHIRTS[1], PANTS[1], Config.NpcLooks.offsetSign)
	end
	local body = {
		rig = rig,
		clothes = clothes,
		face = rig.parts.Head:FindFirstChild("face") :: Decal?,
		group = id % HAIR_GROUPS,
	} :: any
	dress(body, id, top, bottom)
	looks(body, id)
end

local function lerpAngle(a: number, b: number, t: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * t
end

-- Lore step 12 (the city remembers): heroes near enough with a reputation tier (their RepTier attribute) get a
-- reaction from walking and standing citizens: a cheer for the Vigil, a flinch for the Syndicate (Shared.RepTiers
-- .reaction). The heroes are scanned a few times a second; only citizens posed this frame react.
local R = Config.Remembers.citizens
local reactors: { { pos: Vector3, side: string, tier: number } } = {}
local lastScan = 0
-- the living world (2026-11-19): every hero near enough gets looked at (LifePlan.react: a point at one flying or
-- racing by, a phone held up at one standing near, a cheer after a big hit), Config.Life.citizens
local LC = Config.Life.citizens
local watched: { { pos: Vector3, speed: number, air: boolean } } = {}
local lastBang: () -> (Vector3, number) = function()
	return Vector3.zero, -math.huge
end
function CitizenRenderer.setBang(fn: () -> (Vector3, number))
	lastBang = fn
end
local function scanReactors(now: number)
	if now - lastScan < R.every then
		return
	end
	lastScan = now
	table.clear(reactors)
	table.clear(watched)
	for _, p in Players:GetPlayers() do
		local ch = p.Character
		local root = ch and ch:FindFirstChild("HumanoidRootPart") :: BasePart?
		-- (citizens never react to a hero this device cannot see: "Hide you fully", nate 2026-11-20)
		if root and PhaseClient.seesPlayer(p) then
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			table.insert(watched, {
				pos = root.Position,
				speed = root.AssemblyLinearVelocity.Magnitude,
				air = hum ~= nil and hum.FloorMaterial == Enum.Material.Air,
			})
		end
	end
	for _, p in Players:GetPlayers() do
		local tier = p:GetAttribute("RepTier")
		local ch = p.Character
		local root = ch and ch.PrimaryPart
		if type(tier) == "number" and tier >= R.minTier and root and PhaseClient.seesPlayer(p) then
			local side = p:GetAttribute("Side")
			table.insert(reactors, {
				pos = root.Position,
				side = if side == "villain" then "villain" else "hero",
				tier = tier,
			})
		end
	end
end

local function lookAt(pos: Vector3, key: number): string?
	local best, bestD = nil, math.huge
	for _, w in watched do
		local d = (w.pos - pos).Magnitude
		if d < bestD then
			best, bestD = w, d
		end
	end
	local at, when = lastBang()
	local since = if (at - pos).Magnitude <= LC.cheer then os.clock() - when else math.huge
	if not best then
		return if since <= LC.cheerFor then "cheer" else nil
	end
	return LifePlan.react(LC, bestD, best.speed, best.air, since, key)
end

local function reactionAt(pos: Vector3, fleeing: boolean, key: number?): string?
	if fleeing then
		return nil
	end
	if #reactors == 0 then
		return lookAt(pos, key or 0)
	end
	local best, bestD = nil, math.huge
	for _, r in reactors do
		local d = (r.pos - pos).Magnitude
		if d < bestD then
			best, bestD = r, d
		end
	end
	return (best and RepTiers.reaction(Config, best.side, best.tier, bestD, fleeing)) or lookAt(pos, key or 0)
end

-- (2026-12-25) what a citizen watching a hero does (CitizenBuffer's act)
local ACT: { [number]: string } = { [1] = "photo", [2] = "cheer" }

-- The living world's point and photo poses over a walk or a clip (`over`: write over Roblox's clips)
local flashAt: { [any]: number } = {}
local function lifePose(body: any, react: string, over: boolean)
	local rig = body.rig
	local set = if over then NpcRig.over else NpcRig.turn
	if react == "point" then
		-- (2026-12-25: a positive turn swings an arm forward, as in Shared.NpcAnim; it pointed out behind them)
		set(rig, "RightShoulder", CFrame.Angles(math.rad(100), 0, math.rad(8)))
		set(rig, "RightElbow", CFrame.Angles(math.rad(5), 0, 0))
	elseif react == "photo" then
		-- both hands up in front of the face, a phone between them; a flash now and then
		for _, side in SIDES do
			local name, sign = side[1], side[2]
			-- (2026-12-25: out in front, hands together at the eyes; they were held out behind the back)
			set(rig, name .. "Shoulder", CFrame.Angles(0, sign * 0.55, 0) * CFrame.Angles(math.rad(78), 0, 0))
			set(rig, name .. "Elbow", CFrame.Angles(math.rad(42), 0, 0))
		end
		local now = os.clock()
		local hand = rig.parts and rig.parts.RightHand
		if hand and now >= (flashAt[body] or 0) then
			flashAt[body] = now + LC.flashEvery * (0.7 + (body.key % 7) * 0.1)
			local f = Instance.new("Part")
			f.Name = "PhotoFlash"
			f.Anchored = true
			f.CanCollide = false
			f.CanQuery = false
			f.CanTouch = false
			f.CastShadow = false
			f.Material = Enum.Material.Neon
			f.Color = Color3.new(1, 1, 1)
			f.Shape = Enum.PartType.Ball
			f.Size = Vector3.new(0.5, 0.5, 0.5)
			f.CFrame = hand.CFrame * CFrame.new(0, 0.4, -0.5)
			f.Parent = Workspace
			task.delay(0.08, function()
				f:Destroy()
			end)
		end
	end
end

-- A standing citizen's idle gesture (pt-anims, Shared.NpcAnim): every GESTURE_EVERY seconds, on its own beat
-- (from its key), one of the people clips plays over Roblox's idle on the upper body: a look round, a check of
-- the time, a bit of talk, a shrug, a point. Stateless: the beat and the pick come from the clock and the key.
local GESTURE_EVERY = 8
local gestureScratch: { [string]: { number } } = {}
local gaitScratch: { [string]: { number } } = {}
local function gesture(body: Body)
	local now = os.clock() + (body.key % 97) * 0.83
	local cycle = math.floor(now / GESTURE_EVERY)
	local t = now - cycle * GESTURE_EVERY
	local r = ((body.key * 0.618 + cycle * 0.371) % 1)
	if r > 0.7 then
		return -- a beat with no gesture now and then, so a crowd is never all moving at once
	end
	local clip = NpcAnim.pick(NpcAnim.PEOPLE.citizen.idle, r / 0.7)
	local c = NpcAnim.CLIPS[clip]
	if t >= c.dur then
		return
	end
	local w = NpcAnim.weight(t, c.dur, NpcAnim.people.fade, false)
	local rig = body.rig
	for joint, a in NpcAnim.sample(clip, t, gestureScratch) do
		NpcRig.over(
			rig,
			joint,
			NpcRig.animBase(rig, joint):Lerp(CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3])), w)
		)
	end
end

-- Over Roblox's clips (an animated citizen): only what differs from a plain idle, walk or run, written every
-- frame after the Animator: the flee's arms thrown up, or a cheer's or flinch's arms (the legs keep the clip)
local function overClips(body: Body, react: string?)
	local rig = body.rig
	if body.state == FLEE then
		-- EL 900: one held hands-up shape over the run (Config.Destruction ... loco.flee): no scissoring, no twist
		local F = LOCO.flee
		local flail = math.sin(os.clock() * F.flailSpeed + (body.key % 97) * 0.7) * F.flail
		NpcRig.over(rig, "Waist", CFrame.Angles(F.lean, 0, 0))
		for _, side in SIDES do
			local name, sign = side[1], side[2]
			NpcRig.over(rig, name .. "Shoulder", CFrame.Angles(LOCO.fleeArms + flail, 0, sign * F.spread))
			NpcRig.over(rig, name .. "Elbow", CFrame.Angles(F.elbow, 0, 0))
			NpcRig.over(rig, name .. "Wrist", CFrame.identity)
		end
	elseif react == "cheer" and NpcAnim.CLIPS.mocapCheer then
		-- the motion-captured cheer (EL 212: real motion instead of held arm angles), each citizen at its own beat;
		-- the waist stays the walk's so the legs and hips keep moving
		local c = NpcAnim.CLIPS.mocapCheer
		local t = (os.clock() + (body.key % 97) * 0.37) % c.dur
		for joint, a in NpcAnim.sample("mocapCheer", t, gestureScratch) do
			if joint ~= "Waist" then
				NpcRig.over(rig, joint, CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3])))
			end
		end
	elseif react == "cheer" then
		local wave = math.sin(os.clock() * 9) * 0.35
		for _, side in SIDES do
			local name, sign = side[1], side[2]
			NpcRig.over(rig, name .. "Shoulder", CFrame.Angles(math.rad(-160) + wave * sign, 0, sign * 0.25))
			NpcRig.over(rig, name .. "Elbow", CFrame.Angles(math.rad(15), 0, 0))
		end
	elseif react == "flinch" then
		-- (EL 212) a moving cower, not a held one: ducking deeper and coming back up in a nervous rhythm, the
		-- arms shaking over the head, each citizen at its own beat
		local now = os.clock() + (body.key % 97) * 0.41
		local duck = 0.5 + 0.5 * math.sin(now * 3.1)
		local shake = math.sin(now * 27) * 0.06
		NpcRig.over(
			rig,
			"Waist",
			NpcRig.animBase(rig, "Waist") * CFrame.Angles(math.rad(8 + 12 * duck), 0, 0)
		)
		local scared = NpcAnim.CLIPS.mocapScared
		if scared then
			-- (Lane B 2026-11-23) the arms and head on captured fear (CMU 79_73 "scared": hands up by the face,
			-- peeking side to side), each citizen at its own beat; the duck above stays
			for joint, ang in NpcAnim.sample("mocapScared", now % scared.dur, gestureScratch) do
				if joint ~= "Waist" then
					NpcRig.over(
						rig,
						joint,
						CFrame.Angles(math.rad(ang[1]), math.rad(ang[2]), math.rad(ang[3]))
					)
				end
			end
			return
		end
		NpcRig.over(rig, "Neck", CFrame.Angles(math.rad(-6 - 10 * duck), math.sin(now * 1.7) * 0.25, 0))
		for _, side in SIDES do
			local name, sign = side[1], side[2]
			NpcRig.over(rig, name .. "Shoulder", CFrame.Angles(math.rad(-85) + shake, 0, -sign * 0.35))
			NpcRig.over(rig, name .. "Elbow", CFrame.Angles(math.rad(95) - shake * sign, 0, 0))
		end
	elseif react == "point" or react == "photo" then
		lifePose(body, react, true)
	elseif body.state == PAUSE and body.speed <= 0.8 then
		gesture(body)
	end
end

-- Pose one citizen (pos is the feet): the root goes on the BulkMoveTo lists, the R15 joints turn when
-- `joints` is true. `animated`: Roblox's clips play on it (NpcLoco), so only the root and overClips.
local function pose(
	body: Body,
	dt: number,
	roots: { BasePart },
	cframes: { CFrame },
	joints: boolean,
	animated: boolean
)
	if body.sit then
		-- on a street bench (Everything Left 275): hips on the seat, knees bent, hands in the lap; the code pose
		-- even near the camera (Roblox's clips would stand it up)
		local L = body.rig.layout
		table.insert(roots, body.rig.root)
		table.insert(
			cframes,
			CFrame.new(body.pos + Vector3.new(0, LC.seat + L.ground * LC.sitDrop, 0))
				* CFrame.Angles(0, body.yaw, 0)
		)
		if joints then
			local rig = body.rig
			local breathe = math.sin(os.clock() * 1.2 + body.key) * 0.04
			NpcRig.turn(rig, "Waist", CFrame.Angles(math.rad(4) + breathe, 0, 0))
			for _, side in SIDES do
				local name, sign = side[1], side[2]
				NpcRig.turn(rig, name .. "Hip", CFrame.Angles(math.rad(88), 0, -sign * 0.1))
				NpcRig.turn(rig, name .. "Knee", CFrame.Angles(math.rad(-85), 0, 0))
				NpcRig.turn(rig, name .. "Shoulder", CFrame.Angles(math.rad(25) - breathe, 0, -sign * 0.12))
				NpcRig.turn(rig, name .. "Elbow", CFrame.Angles(math.rad(45), 0, 0))
			end
		end
		return
	end
	-- (2026-12-25, nate's overhaul doc 3D and 3E) knocked over: flat on their back, then up on their own
	local lie = 0
	if body.act == 3 then
		lie = math.clamp((os.clock() - (body.downAt or 0)) / 0.18, 0, 1)
	elseif body.upAt then
		local u = (os.clock() - body.upAt) / 0.6
		if u >= 1 then
			body.upAt = nil
			NpcRig.rest(body.rig)
		else
			lie = 1 - u * u * (3 - 2 * u)
		end
	end
	if lie > 0 then
		local L = body.rig.layout
		table.insert(roots, body.rig.root)
		table.insert(
			cframes,
			CFrame.new(body.pos + Vector3.new(0, L.ground * (1 - lie) + 0.7 * lie, 0))
				* CFrame.Angles(0, body.yaw, 0)
				* CFrame.Angles(math.rad(86 * lie), 0, 0)
		)
		if joints then
			for _, side in SIDES do
				local name, sign = side[1], side[2]
				NpcRig.turn(
					body.rig,
					name .. "Shoulder",
					CFrame.Angles(math.rad(40 * lie), 0, sign * 0.9 * lie)
				)
				NpcRig.turn(body.rig, name .. "Elbow", CFrame.Angles(math.rad(25 * lie), 0, 0))
				NpcRig.turn(body.rig, name .. "Hip", CFrame.Angles(math.rad((14 + 12 * sign) * lie), 0, 0))
				NpcRig.turn(body.rig, name .. "Knee", CFrame.Angles(math.rad(-(24 + 14 * sign) * lie), 0, 0))
			end
		end
		return
	end
	local moving = body.speed > 0.8
	local fleeing = body.state == FLEE
	local react = if joints or animated
		then ACT[body.act or 0] or reactionAt(body.pos, fleeing, body.key)
		else nil
	body.phase += dt * (if fleeing then 14 else 8) * (if moving then 1 else 0)
	-- (Lane B polish 2026-11-23) a posed body's step bob comes from its motion-captured gait (the Root's lift)
	local bob = if moving and not animated and not joints then math.abs(math.sin(body.phase)) * 0.15 else 0
	if react == "cheer" then
		bob += math.abs(math.sin(os.clock() * 7)) * 0.35 -- little hops
	end
	table.insert(roots, body.rig.root)
	table.insert(
		cframes,
		CFrame.new(body.pos + Vector3.new(0, body.rig.layout.ground + bob, 0)) * CFrame.Angles(0, body.yaw, 0)
	)
	if animated then
		overClips(body, react)
		return
	end
	if not joints then
		return
	end
	local rig = body.rig
	-- (Lane B polish 2026-11-23, nate: "civilians running away get glitchy", "The animations are shit") a moving
	-- citizen walks or runs on real motion capture (Shared.NpcGait through NpcAnim.gaitRate, its pace matched to its
	-- speed); a fleeing one holds its arms up over the run's legs
	if moving then
		local name, rate = NpcAnim.gaitRate(body.speed)
		body.gait = (body.gait or (body.key % 97) / 97) + dt * rate
		local clip = NpcAnim.CLIPS[name]
		for joint, a in NpcAnim.sample(name, body.gait * clip.dur, gaitScratch) do
			local cf = CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
			NpcRig.turn(rig, joint, if (a[4] or 0) ~= 0 then CFrame.new(0, a[4], 0) * cf else cf)
		end
		if fleeing then
			local F = LOCO.flee
			NpcRig.turn(rig, "Waist", CFrame.Angles(F.lean, 0, 0))
			for _, side in SIDES do
				local name2, sign = side[1], side[2]
				NpcRig.turn(rig, name2 .. "Shoulder", CFrame.Angles(LOCO.fleeArms, 0, sign * F.spread))
				NpcRig.turn(rig, name2 .. "Elbow", CFrame.Angles(F.elbow, 0, 0))
				NpcRig.turn(rig, name2 .. "Wrist", CFrame.identity)
			end
		end
	end
	local swing = 0
	if not moving then
		-- EL 900: the code pose's flee leans a little forward like the clip one (it leaned back before)
		NpcRig.turn(rig, "Waist", if fleeing then CFrame.Angles(LOCO.flee.lean, 0, 0) else CFrame.identity)
		NpcRig.turn(rig, "Root", CFrame.identity)
		local armUp = if fleeing then LOCO.fleeArms else 0
		local idle = if body.state == PAUSE then math.sin(os.clock() * 1.5) * 0.05 else 0
		for _, side in SIDES do
			local name, sign = side[1], side[2]
			NpcRig.turn(rig, name .. "Hip", CFrame.Angles(swing * sign, 0, 0))
			NpcRig.turn(rig, name .. "Knee", CFrame.Angles(-math.max(0, swing * sign) * 0.6, 0, 0))
			if fleeing then
				-- EL 900: raised arms hold still over the run (swinging them from overhead read as contortion)
				NpcRig.turn(rig, name .. "Shoulder", CFrame.Angles(armUp, 0, sign * LOCO.flee.spread))
				NpcRig.turn(rig, name .. "Elbow", CFrame.Angles(LOCO.flee.elbow, 0, 0))
			else
				NpcRig.turn(
					rig,
					name .. "Shoulder",
					CFrame.Angles(armUp - swing * sign * 0.8 - idle * sign, 0, 0)
				)
				NpcRig.turn(
					rig,
					name .. "Elbow",
					CFrame.Angles(if moving then math.rad(20) else math.rad(5), 0, 0)
				)
			end
		end
	end
	-- lore step 12: the reaction over the walk (arms only, so the feet keep walking)
	if react == "cheer" then
		local wave = math.sin(os.clock() * 9) * 0.35
		for _, side in SIDES do
			local name, sign = side[1], side[2]
			NpcRig.turn(rig, name .. "Shoulder", CFrame.Angles(math.rad(-160) + wave * sign, 0, sign * 0.25))
			NpcRig.turn(rig, name .. "Elbow", CFrame.Angles(math.rad(15), 0, 0))
		end
	elseif react == "flinch" then
		NpcRig.turn(rig, "Waist", CFrame.Angles(math.rad(14), 0, 0))
		for _, side in SIDES do
			local name, sign = side[1], side[2]
			NpcRig.turn(rig, name .. "Shoulder", CFrame.Angles(math.rad(-85), 0, -sign * 0.35))
			NpcRig.turn(rig, name .. "Elbow", CFrame.Angles(math.rad(95), 0, 0))
		end
	elseif react == "point" or react == "photo" then
		lifePose(body, react, false)
	end
end

local lastRender = os.clock()
local function render()
	local now = os.clock()
	local dt = math.min(0.1, now - lastRender)
	lastRender = now
	local n = #snapshots
	if n == 0 then
		return
	end
	scanReactors(now)
	local renderT = now - C.drawDelay
	local a, b = snapshots[1], snapshots[n]
	for i = n - 1, 1, -1 do
		if snapshots[i].t <= renderT then
			a, b = snapshots[i], snapshots[i + 1]
			break
		end
	end
	local alpha = if b.t > a.t then math.clamp((renderT - a.t) / (b.t - a.t), 0, 1) else 1
	local newest = snapshots[n].rows
	local cam = Workspace.CurrentCamera.CFrame.Position
	local Q = QualityController.preset
	-- the prologue's quiet world (PrologueFx): its own crowd only, no city citizens wandering through the story
	local most = if CitizenRenderer.hidden then 0 else Q.citizensDrawn or C.max
	local drawn = QualityRules.nearest(newest, cam.X, cam.Z, most, live)
	local gapAt = CitizenRenderer.clearAt
	if gapAt then
		local r2 = CitizenRenderer.clearRadius * CitizenRenderer.clearRadius
		local near = {} -- a copy: nearest() may hand back the snapshot's own rows
		for id, rb in drawn do
			local dx, dy, dz = rb.x - gapAt.X, rb.y - gapAt.Y, rb.z - gapAt.Z
			if dx * dx + dy * dy + dz * dz >= r2 then
				near[id] = rb
			end
		end
		drawn = near
	end
	for id, body in live do
		local row = drawn[id]
		if not row or row.color ~= body.color then
			release(body)
			live[id] = nil
		end
	end
	local roots, cframes = {}, {}
	frame += 1
	-- the nearest few play Roblox's own clips (LocoMath.pickAnimated: a phone 8 within 50 studs)
	local animNear = if LOCO.on then Q.citizenAnimNear or LOCO.near else 0
	local rows = {}
	for id, rb in drawn do
		local dx, dz = rb.x - cam.X, rb.z - cam.Z
		table.insert(rows, { id = id, dist = math.sqrt(dx * dx + dz * dz) })
	end
	local current = {}
	for id, body in live do
		if body.animated then
			current[id] = true
		end
	end
	local anim = LocoMath.pickAnimated(rows, current, animNear, Q.citizenAnimMax or LOCO.max, LOCO.keep)
	-- chat partners (Everything Left 275): stopped citizens pair with the nearest other stopped one in reach
	local stopped = {}
	for id, rb in drawn do
		if rb.state == PAUSE and not rb.sit then
			table.insert(stopped, { id = id, x = rb.x, z = rb.z })
		end
	end
	local partner: { [number]: number } = {}
	local reach = (LC.chat or 0) * (LC.chat or 0)
	for i, s0 in stopped do
		local best, bestD = nil, reach
		for j, s1 in stopped do
			if i ~= j then
				local dx, dz = s1.x - s0.x, s1.z - s0.z
				local d = dx * dx + dz * dz
				if d < bestD and d > 0.25 then
					best, bestD = j, d
				end
			end
		end
		if best then
			-- facing: the yaw whose look (-sin, -cos) points at the partner
			partner[s0.id] = math.atan2(-(stopped[best].x - s0.x), -(stopped[best].z - s0.z))
		end
	end
	for id, rb in drawn do
		local ra = a.rows[id] or b.rows[id] or rb
		local rbb = b.rows[id] or rb
		local pos = Vector3.new(ra.x, ra.y, ra.z):Lerp(Vector3.new(rbb.x, rbb.y, rbb.z), alpha)
		local body = live[id]
		if not body then
			body = acquire(rb.color, Rng.hash(id, 5113) % #C.bodies + 1, Rng.hash(id, 8761) % HAIR_GROUPS)
			body.hair.Color = rgb(C.hair[Rng.hash(id, 4409) % #C.hair + 1])
			dress(body, id)
			looks(body, id)
			NpcRig.rest(body.rig)
			live[id] = body
			body.pos = pos
			body.yaw = rb.yaw
		end
		local moved = Vector3.new(pos.X - body.pos.X, 0, pos.Z - body.pos.Z)
		body.speed += (moved.Magnitude / math.max(dt, 1e-3) - body.speed) * math.min(1, dt * 8)
		body.pos = pos
		if rb.act ~= body.act then
			if rb.act == 3 then
				body.downAt = now
			elseif body.act == 3 then
				body.upAt = now
			end
			body.act = rb.act
		end
		local chatYaw = if rb.act then nil else partner[id]
		body.yaw = if chatYaw
			then lerpAngle(body.yaw, chatYaw, math.min(1, dt * 4))
			else lerpAngle(body.yaw, rbb.yaw, math.min(1, dt * 10))
		body.state = rb.state
		if rb.sit ~= body.sit then
			body.sit = rb.sit == true
			NpcRig.rest(body.rig)
			if body.sit then
				body.yaw = rbb.yaw -- straight onto the bench, no swing round
			end
		end
		if (rb.bag == true) ~= (body.bag ~= nil) then
			setBag(body, if rb.bag then id else nil)
		end
		local dist = (pos - cam).Magnitude
		if body.clothes then
			local level = ClothesMap.level(dist, Q.clothesNear or 25, Q.clothesFar or 80, body.shown)
			if level ~= body.shown then
				body.shown = level
				NpcRig.showClothes(body.rig, body.clothes, level)
			end
		end
		local animated = false
		if body.act == 3 or body.upAt then
			anim[id] = nil -- (2026-12-25) knocked over: no clip stands it up
		end
		if anim[id] and not body.sit then
			if not body.loco and not body.locoTried then
				body.locoTried = true
				local pick, rate, offset = LocoMath.idlePick(Rng.hash(id, 3301), LOCO.idles, LOCO.idleRate)
				local L = body.rig.layout
				body.loco = NpcLoco.new(body.model, L.ground, L.hip, LOCO, LOCO.idles[pick][1], rate, offset)
			end
			local loco = body.loco
			if loco and (loco.on or NpcLoco.ready(loco)) then
				NpcLoco.drive(loco, body.speed, false, LOCO)
				animated = true
			end
		end
		if not animated and body.animated then
			unanimate(body)
		end
		body.animated = animated
		local near = dist < (Q.citizenPoseNear or C.poseNear)
		pose(
			body,
			dt,
			roots,
			cframes,
			near or (frame + id) % (Q.citizenPoseEvery or C.poseEvery) == 0,
			animated
		)
	end
	if #roots > 0 then
		Workspace:BulkMoveTo(roots, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- A calm citizen (walking, standing or sitting, never fleeing) between `near` and `range` studs of pos, nearest
-- first, and the part its head is on: who says the city's remembered lines (Fx.PickVoices, 2026-11-24)
function CitizenRenderer.calmNear(pos: Vector3, range: number, near: number): BasePart?
	local best, bestD = nil, math.huge
	for _, body in live do
		local d = (body.pos - pos).Magnitude
		if body.state ~= FLEE and d >= near and d <= range and d < bestD then
			local head = body.rig.parts.Head
			if head and head.Parent then
				best, bestD = head, d
			end
		end
	end
	return best
end

function CitizenRenderer.count(): number
	local n = 0
	for _ in live do
		n += 1
	end
	return n
end

function CitizenRenderer.init()
	folder = Instance.new("Folder")
	folder.Name = "Citizens"
	folder.Parent = Workspace
	Net.listen("CitizenDelta", function(b: buffer)
		if type(b) ~= "buffer" then
			return
		end
		local seq, rows = CitizenBuffer.decode(b)
		if seq <= lastSeq then
			return -- unreliable: late packets are dropped
		end
		lastSeq = seq
		local byId = {}
		for _, r in rows do
			byId[r.id] = r
		end
		table.insert(snapshots, { t = os.clock(), rows = byId })
		while #snapshots > 6 do
			table.remove(snapshots, 1)
		end
	end)
	if LOCO.on then
		for _, e in LOCO.idles do
			NpcLoco.preload({ idle = e[1], walk = LOCO.walk, run = LOCO.run })
		end
	end
	-- PreSimulation, after the Animator, so the arms written over Roblox's clips show (NpcLoco, like the robots)
	RunService.PreSimulation:Connect(FrameProf.wrap("CitizenRenderer", render))
end

return CitizenRenderer
