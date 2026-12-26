-- EnemyRenderer: draws the server's enemies from Enemy.Delta (10 Hz). Positions are buffered and drawn
-- 100 ms in the past, interpolated between snapshots, so 10 Hz looks smooth. Bodies are pooled and their
-- roots moved with one BulkMoveTo a frame; only the nearest `enemiesDrawn` (device preset) are shown.
-- Every enemy is a superhuman android (nate, 2026-11-16: "more humanoid, Terminator style") on the same
-- blocky R15 rig as the heroes (nate, 2026-11-16: "literally everyone should be r15. enemies too"; NpcRig):
-- the 15 R15 parts are its synthetic shell (uniform, cartoon skin, gloves and boots), with hair, a chest mark,
-- glowing eyes and a cape on elites, and inside them a metal endoskeleton fixed to the same parts (spine,
-- ribs, a glowing core, skull, jaw and eyes, bones, elbows and knees). The shell breaks off part by part with
-- chips and sparks as health drops (Shared.RobotDamage: limbs, hands and feet, then the torso, the head
-- last), the same on every device. Each robot's build (slim, normal, heavy) takes the creator's Small, Medium
-- or Large proportions (BodyShape), scaled to its height.
-- Robots on foot walk with Roblox's own R15 idle, walk and run animations (quality pass 2026-11-18, nate: "the
-- enemies dont move properly"; Controllers.NpcLoco, Shared.LocoMath, Config.Enemies.look.loco), blended by
-- speed so the feet keep pace with the ground; everything below goes on top of them, after the Animator, in
-- PreSimulation (NpcRig.over), and flyers, sentries, lunges, coils, tumbles and far robots keep the code walk.
-- The rig is posed in code on its R15 joints: walk cycles from speed, aiming arms while attacking, a raised
-- slam on a windup (a Sneak Bot's low coil before its lunge, WP6), a tumble when knocked up, a wobble when stunned, and see-through while cloaked. Far
-- robots pose every few frames. Status flags from the server tint and mark the body: ice blue when slowed or
-- rooted, a spinning ring when stunned, a bubble or a guard plate when shielded.
-- The nine newer kinds (Config.Enemies typeIds 10 to 18) add their own gear from their `body` flags: a riot
-- shield (knocked away with chips while the guard is broken), an officer's cap, a long rifle and a glowing
-- visor, a grenade bandolier and satchel, a medic's backpack (a green plus and a light that pulses while it
-- repairs), a small fast build that crouches and lunges, a Mimic's street clothes, swept jet wings, and a
-- hook launcher arm whose claw is gone while it flies. The second flags byte (EnemyBuffer `extra`,
-- EnemySim.EXTRA) drives the rest: a rallied robot glows gold with a chevron over its head, and a disguised
-- Mimic is drawn as a plain citizen (no robot gear, no health bar, left out of auto-aim) until it shows itself.
-- Art: the R15 parts use the hero meshes (ReplicatedStorage.Art.Hero) once imported; the endoskeleton and the
-- extras use the Blender robot meshes in ReplicatedStorage.Art.Robots (art/blender/robots.py, uploaded by
-- nate, art/models/Robots.rbxm mapped by Rojo), each a clone sized by Config.ArtFit; a piece with no mesh
-- stays a plain part. The ground walk is Roblox's own animations; the combat poses are still posed in code
-- (PLACEHOLDER until real R15 attack animations).
-- The famous fakes and the evil twin (nate's lore, build plan step 4; Config.Enemies `fake`, Shared.FakeRules)
-- wear a full hero look on the same rig (LookKit: suit, cape, hair, face, emblem, colours; a twin the look of
-- the player it copies, from EnemyIdentity) with a hero name plate (name and title, no robot tag). Once its
-- health falls to the crack its face cracks to show metal and a glowing eye (Config.NpcLooks.faces' cracked
-- image once uploaded, else a part-built crack overlay on the head; PLACEHOLDER ART), the plate reads FAKE in
-- red, and the rest of the shell breaks off over the health that is left, hero pieces with their body part.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local MeshFix = require(Shared:WaitForChild("MeshFix"))
local EnemyBuffer = require(Shared:WaitForChild("EnemyBuffer"))
local Status = require(Shared:WaitForChild("Status"))
local HitFeel = require(Shared:WaitForChild("HitFeel")) -- the hit feel pass (EL 839)
local Rng = require(Shared:WaitForChild("Rng"))
local RobotDamage = require(Shared:WaitForChild("RobotDamage"))
local MagnetRules = require(Shared:WaitForChild("MagnetRules")) -- Plate Ripper's stripped shells (2026-11-21)
local RigMath = require(Shared:WaitForChild("RigMath"))
local NpcRig = require(Shared:WaitForChild("NpcRig"))
local BodyShape = require(Shared:WaitForChild("BodyShape"))
local ClothesMap = require(Shared:WaitForChild("ClothesMap"))
local EnemySim = require(Shared:WaitForChild("EnemySim"))
local FakeRules = require(Shared:WaitForChild("FakeRules"))
local LookCodec = require(Shared:WaitForChild("LookCodec"))
local LookKit = require(Shared:WaitForChild("LookKit"))
local CreatorRules = require(Shared:WaitForChild("CreatorRules"))
local PeopleLooks = require(Shared:WaitForChild("PeopleLooks"))
local LocoMath = require(Shared:WaitForChild("LocoMath"))
local NpcAnim = require(Shared:WaitForChild("NpcAnim"))

local QualityController = require(script.Parent.QualityController)
local NpcLoco = require(script.Parent.NpcLoco)
local DebrisBudget = require(script.Parent.Parent.Fx.DebrisBudget)
local LimbFx = require(script.Parent.Parent.Fx.LimbFx) -- (2026-12-25) torn limbs
local FlopFx = require(script.Parent.Parent.Fx.FlopFx) -- (2026-12-25) loose limbs on a thrown body
local CripplePose = require(Shared:WaitForChild("CripplePose"))
local LimbRules = require(Shared:WaitForChild("LimbRules"))
local Kit = require(script.Parent.Parent.Ui.Kit)

local EnemyRenderer = {}

local DELAY = 0.1
local BITS = Status.BITS
local EXTRA = EnemySim.EXTRA
local GOLD = Color3.fromRGB(223, 189, 94) -- a Captain's rally
local CLASSIC_FACE = "rbxasset://textures/face.png" -- Roblox's built-in face, the one plain citizens wear
local ATTACK = 3
local snapshots: { { t: number, rows: { [number]: any } } } = {}
local lastSeq = 0
local frame = 0
-- (polish pass 6, perf) one table a frame, shared by every caller (the lock, stealth, the combat aim, the HUD and
-- the city each asked for their own copy, up to a dozen 60-robot tables a frame): rebuilt once the renderer has drawn
-- a new frame or a robot was taken away. Read only: callers never write to it.
local eachList: { [number]: Vector3 } = {}
local eachFrame = -1
local function eachDirty()
	-- a robot taken away mid-frame: a new table, so a caller still looping over this frame's one is never cut short
	eachFrame = -1
	eachList = {}
end

local byType: { [number]: any } = {}
local kindByType: { [number]: string } = {}
for _, kind in Config.Enemies.order do
	local cfg = Config.Enemies[kind]
	byType[cfg.typeId] = cfg
	kindByType[cfg.typeId] = kind
end

-- Which look robots wear (Config.NpcLooks.style; the Dev panel "Robots:" button cycles it to compare)
local NL = Config.NpcLooks
local WORN = NL.worn
local style: string = NL.style
local HAIR_SLOTS = 3 -- a Roblox-look robot carries up to this many of its kind's hairs and shows one
-- the shared faces that are uploaded: { human image, turned image } (a missing turned id keeps the human face)
-- nate's playtest (2026-11-19, "there are still npcs that don't look like Roblox avatars"): Roblox catalog faces
-- (Config.CatalogLooks) when there are any; a robot that turns shows glowing eyes over its face (EyeL, IrisL ...)
-- instead of a drawn "turned" face. The old drawn faces are only the fallback.
local upFaces: { { string } } = {}
for _, img in NpcRig.catalogFaces() do
	table.insert(upFaces, { img, img })
end
for _, fname in if #upFaces > 0 then {} else NL.faceOrder do
	local f = NL.faces[fname]
	if f and f.human ~= 0 then
		local human = "rbxassetid://" .. f.human
		table.insert(upFaces, { human, if f.turned ~= 0 then "rbxassetid://" .. f.turned else human })
	end
end

type Body = {
	who: string?, -- a side quest creature (NpcAnim.CREATURE) by its kind or its dress
	model: Model,
	rig: NpcRig.Rig,
	layout: RigMath.Layout,
	parts: { BasePart },
	names: { string },
	baseColors: { Color3 },
	baseTransparency: { number },
	byName: { [string]: BasePart },
	index: { [string]: number },
	bar: BillboardGui,
	fill: Frame,
	typeId: number,
	cfg: any,
	wear: number, -- how worn its uniform is, 0 to 1 by its id (wornTint)
	dye: { number }?, -- a villain's own cloth dye (Config.NpcLooks.worn: person, plain)
	dyePants: { number }?, -- its trousers' own (plain)
	metal: Color3,
	shell: { RobotDamage.Piece },
	sparks: ParticleEmitter,
	order: { string },
	broken: { [string]: boolean },
	brokenN: number,
	stripUntil: number?, -- Plate Ripper (Magnetism, 2026-11-21): every plate off until then (EnemyRenderer.strip)
	pos: Vector3,
	yaw: number,
	speed: number,
	phase: number,
	-- Roblox's own idle, walk and run on this rig (NpcLoco), loaded the first time it walks near the camera
	loco: NpcLoco.Loco?,
	locoTried: boolean,
	health: number,
	flags: number,
	state: number,
	flashUntil: number,
	lastFlags: number,
	swingUntil: number,
	-- the attack and hit clips (Shared.NpcAnim, pt-anims): the one-shot playing, when it started, and the
	-- joints any clip has written (set back when the clips stop)
	actClip: string?,
	actAt: number,
	actSpan: number?, -- (gaps129) a travel clip stretched over an enemy hero's whole move (s), nil: its own length
	wallLean: number?, -- (gaps129) how far it is laid back on a wall run (0..1)
	lastPY: number?, -- its height last frame (its climb speed)
	npcTouched: { [string]: boolean },
	-- weighty hits (Config.Combat.weight): held in place for the hit-stop, then a recoil away from the hit
	freezeUntil: number,
	freezePos: Vector3?,
	flinchAt: number,
	flinchDir: Vector3,
	flinchStuds: number,
	flinchTilt: number,
	-- hit feel (EL 839, Config.Combat.feel): the squash on a hit (share, when), a landing reaction's pose (splat,
	-- bounce, slide, down: when and along which way), the smoke under the shell at low health (made the first time)
	squash: number?,
	squashAt: number?,
	reactKind: string?,
	reactAt: number?,
	reactDir: Vector3?,
	smoke: ParticleEmitter?,
	tellUntil: number?,
	-- (Lane B, after polish pass 44) a sea robot's stall after a hit (EnemySim: cfg.fair.stagger, at most once each
	-- staggerEvery s) drawn dazed as a stun is: the server sends no flag for it, so the device mirrors the timing
	dazedUntil: number?,
	dazeReady: number?,
	look: string?,
	glow: Color3,
	turned: boolean,
	-- the Roblox look (Config.NpcLooks): "roblox", "shell" or "plain"; its clothes Textures by part, the face
	-- decal and its two images, and the hair handles it can show (one picked per robot)
	mode: string,
	clothes: { [string]: { Texture } }?,
	shown: number, -- how much of its clothes (and a Mimic's street clothes) is drawn: ClothesMap.level
	idleSince: number, -- when it went back to the pool (os.clock), for the pool trim
	faceDecal: Decal?,
	faces: { string }?,
	hairs: { string },
	-- the uniform images this kind can wear (each version repeated by its odds) and the one shown now
	outfits: { string },
	outfit: string?,
	-- the newer kinds: the second flags byte (EnemySim.EXTRA) and last frame's flags (for the edges, -1 = new)
	extra: number,
	prevFlags: number,
	riotUp: boolean,
	rally: BillboardGui,
	medLight: BasePart?,
	light: PointLight?,
	-- a Mimic's disguise: its street colours by part, the street clothes and their tints, and a citizen's face
	citizen: boolean,
	street: { [string]: Color3 },
	streetClothes: { [string]: { Texture } }?,
	-- real Shirt and Pants (NpcRig.realClothes): a Mimic's street pair, and which pair is on ("uniform", "street")
	streetPair: { string }?,
	wearing: string?,
	streetTint: { Color3 },
	streetFace: Decal?,
	-- a famous fake or an evil twin (lore step 4): its hero look's pieces with the body part each is fixed to,
	-- its plate, its face decal's human and cracked images, its path (for the attacks' look) and whom it copies
	fake: boolean,
	costumed: boolean, -- lore step 11, chain 2: a costumed villain's powered suit (never cracks or reads FAKE)
	creature: boolean, -- lore step 11, chain 4: a cartoon creature (no shell to break, bursts into light)
	kind: string,
	ident: { [string]: any }?,
	lookParts: { { p: BasePart, owner: string, t: number } },
	plate: BillboardGui?,
	plateName: TextLabel?,
	plateSub: TextLabel?,
	heroFace: Decal?,
	humanFace: string,
	crackFace: string?,
	unmasked: boolean,
	path: string?,
	userId: number?,
	-- (polish pass 4) when it dropped out of the robot packets: drawn still for a moment, so the killing blow's
	-- event (a reliable remote, which can arrive after the unreliable packet) still finds the body to throw
	goneAt: number?,
	hairlines: number?, -- a masked fake's hairline cracks shown (FakeRules.hairlines)
	-- (2026-12-25, Config.Brawl) the limbs it has lost and how it moves without them, its flop while it is thrown, the
	-- hits it has taken here (each peels a piece of its skin), when it was first drawn
	limbs: number?,
	gait: string?,
	rising: boolean?,
	flop: FlopFx.Flop?,
	hitsSeen: number?,
	bornAt: number?,
}

-- The citizens' uploaded street clothes and faces (as CitizenRenderer picks them), so a disguised Mimic wears
-- what the citizens around it wear; empty until nate uploads them
local function uploadedIds(map: { [string]: number }): { string }
	local out = {}
	for _, id in map do
		if id ~= 0 then
			table.insert(out, "rbxassetid://" .. id)
		end
	end
	table.sort(out)
	return out
end
local STREET_SHIRTS = uploadedIds(Config.Creator.clothes.shirts)
local STREET_PANTS = uploadedIds(Config.Creator.clothes.pants)
local STREET = Config.Creator.clothes.on and #STREET_SHIRTS > 0 and #STREET_PANTS > 0
local STREET_TINTS = Config.Destruction.citizens.clothesTints

-- A kind's uploaded uniform images, each version repeated by its odds (Config.NpcLooks.versionOdds), so a
-- robot's id picks Grunts most often and Elites rarely; empty until any version is uploaded
local function outfitsOf(recipe: any): { string }
	local list: { string } = {}
	if not recipe then
		return list
	end
	for _, v in NL.versions do
		local id = recipe.clothes[v]
		if id and id ~= 0 then
			for _ = 1, NL.versionOdds[v] or 1 do
				table.insert(list, "rbxassetid://" .. id)
			end
		end
	end
	return list
end

local live: { [number]: Body } = {}
-- (polish pass 4) robots killed or thrown here: a late packet from before their defeat never draws them again
local deadAt: { [number]: number } = {}
local LINGER = 0.35 -- s a robot missing from the packets stays drawn, still, waiting for its defeat event
local DEAD_HOLD = 1.5 -- s a defeated robot's id is ignored in the packets
local pool: { [number]: { Body } } = {}
local folder: Folder
local flashGlow: (model: Model, seconds: number) -> ()
local wearSmoke: (body: any, near: boolean) -> () -- (EL 839: defined with the shell code below)

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local LOOK = Config.Enemies.look
local LOCO = LOOK.loco
-- shell pieces that go with another piece (the eyes, mask and hair with the head, the chest mark with the
-- upper torso, the belt with the lower torso)
local TIES: { [string]: { string } } = {
	EyeL = { "Head" },
	EyeR = { "Head" },
	Hair1 = { "Head" },
	Hair2 = { "Head" },
	Hair3 = { "Head" },
	IrisL = { "Head" },
	IrisR = { "Head" },
	Mask = { "Head" },
	Hair = { "Head" },
	Emblem = { "UpperTorso" },
	Belt = { "LowerTorso" },
	-- a fake's crack overlay goes with its head
	CrackPlate = { "Head" },
	CrackEye = { "Head" },
	CrackLine1 = { "Head" },
	CrackLine2 = { "Head" },
	CrackLine3 = { "Head" },
	-- a Salt Dog's bandana is cloth on the head's shell: it goes with the head
	Bandana = { "Head" },
	BandanaKnot = { "Head" },
}
-- a side quest finale model's extras go with their R15 part (Config.FinaleArt, art/blender/finales.py)
for _, fa in Config.FinaleArt do
	for xname, x in fa.extras or {} do
		TIES[xname] = TIES[xname] or { x.parent }
	end
end
local CRACK = { CrackPlate = true, CrackEye = true, CrackLine1 = true, CrackLine2 = true, CrackLine3 = true }
local FAKE_RED = Color3.fromRGB(206, 76, 69)
-- who each evil twin copies (EnemyIdentity): { userId, words, path, name, title }; or a dressed side quest
-- finale villain's dress (lore step 11, chain 6: { words, name, title, dress, creature, body })
local idents: { [number]: { [string]: any } } = {}

-- The Blender robot meshes, found once. A piece takes the mesh named after it, else its unsided name (UpperL
-- uses Upper); Tank2 is a second Tank.
local ArtFit = Config.ArtFit
local artFolder = ReplicatedStorage:FindFirstChild("Art")
local robotArt = artFolder and artFolder:FindFirstChild("Robots")
local ALIAS: { [string]: string } = { Tank2 = "Tank" }
local meshCache: { [string]: MeshPart | false } = {}
-- the sea robots' gear from the Deep set (art/blender/deep.py, Art.Deep), sized to the same pieces
local deepArt = artFolder and artFolder:FindFirstChild("Deep")
local DEEP: { [string]: string } =
	{ Helmet = "DiverDome", HelmetFrame = "HelmetFrame", Tank = "DiverTank", Tank2 = "DiverTank" }
-- the newer robots' gear and the side quest foes' props (art/blender/foes.py, Art.Foes, Config.FoeArt; list-combat
-- 2026-11-20, Everything Left 223 and 229): each mesh fills the box of the part with its name; numbered and sided
-- pieces share one mesh
local foeArt = artFolder and artFolder:FindFirstChild("Foes")
local FOE_ALIAS: { [string]: string } = {
	Grenade1 = "Grenade",
	Grenade2 = "Grenade",
	Grenade3 = "Grenade",
	ClawA = "ClawFinger",
	ClawB = "ClawFinger",
	KeyBowL = "KeyBow",
	KeyBowR = "KeyBow",
	AnchorFlukeL = "AnchorFluke",
	AnchorFlukeR = "AnchorFluke",
	TridentProng1 = "TridentProng",
	TridentProng2 = "TridentProng",
	TridentProng3 = "TridentProng",
}

local function meshFor(name: string): MeshPart?
	local deep = DEEP[name] and deepArt and deepArt:FindFirstChild(DEEP[name], true)
	if deep and deep:IsA("MeshPart") then
		return deep
	end
	local foeName = FOE_ALIAS[name] or name
	if foeArt and Config.FoeArt[foeName] then
		local foe = foeArt:FindFirstChild(foeName, true)
		if foe and foe:IsA("MeshPart") then
			return foe
		end
	end
	if not robotArt then
		return nil
	end
	local cached = meshCache[name]
	if cached ~= nil then
		return cached or nil
	end
	local key = ALIAS[name] or name
	local found = robotArt:FindFirstChild(key, true)
	local base = string.match(key, "^(.-)[LR]$")
	if not (found and found:IsA("MeshPart")) and base then
		found = robotArt:FindFirstChild(base, true)
	end
	local mesh = if found and found:IsA("MeshPart") then found else nil
	meshCache[name] = mesh or false
	return mesh
end

-- Where meshed pieces sit differently from the plain parts: the hair stands on the head, the cape hangs clear
-- of the back
local HAIR = if meshFor("Hair") then ArtFit.hair else { 0.5, 0.03 }
local CAPE_BACK = if meshFor("Cape") then 0.2 else 0.08

-- the big pieces cast shadows (the shadow setting per preset turns them off on low); small parts never do
local SHADOWS = {
	UpperTorso = true,
	LowerTorso = true,
	Head = true,
	LeftUpperLeg = true,
	RightUpperLeg = true,
	LeftLowerLeg = true,
	RightLowerLeg = true,
	Cape = true,
}

local function newPart(
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): BasePart
	local mesh = meshFor(name)
	local p: BasePart
	if mesh then
		local fit = ArtFit.fit[mesh.Name]
		p = MeshFix.clone(mesh) -- NpcRig.fix turns it by its import's turn (Shared.MeshFix)
		p.Size = if fit then size * Vector3.new(fit[1], fit[2], fit[3]) else size
	else
		local part = Instance.new("Part")
		part.Size = size
		if shape then
			part.Shape = shape
		end
		p = part
	end
	p.Name = name
	p.Color = color
	p.Material = material
	p.CastShadow = SHADOWS[name] == true
	return p
end

-- A remade robot's extra pieces (the hair) from its shell set, Art[look], with textures
local function lookMesh(look: string, name: string): BasePart?
	local f = artFolder and artFolder:FindFirstChild(look)
	local found = f and f:FindFirstChild(name, true)
	if not (found and found:IsA("MeshPart")) then
		return nil
	end
	local p = MeshFix.clone(found)
	NpcRig.keepLook(p)
	return p
end

-- Each robot kind's rig: the creator build for its body build, scaled so the body is its height
local layouts: { [number]: RigMath.Layout } = {}
local function layoutFor(typeId: number, body: any): RigMath.Layout
	local cached = layouts[typeId]
	if cached then
		return cached
	end
	local factors =
		BodyShape.factors(Config, { gender = 1, build = LOOK.builds[body.build] or 2, height = 3 })
	local base = RigMath.layout(Config.HeroRig, factors, 1)
	local layout = RigMath.layout(Config.HeroRig, factors, body.height / base.height)
	layouts[typeId] = layout
	return layout
end

-- A fake's rig: its hero look's gender and build proportions, scaled so the body is its kind's height.
-- tall: an evil twin (Everything Left 695) also takes its hero's height step (shorter or taller than standard
-- by the same share as its hero)
local function fakeLayout(look: any, height: number, tall: boolean?): RigMath.Layout
	local factors = BodyShape.factors(Config, { gender = look.gender, build = look.build, height = 3 })
	local base = RigMath.layout(Config.HeroRig, factors, 1)
	if tall and type(look.height) == "number" and look.height ~= 3 then
		-- the same scale on the hero's own proportions: standard-height heroes keep the kind's height
		local own =
			BodyShape.factors(Config, { gender = look.gender, build = look.build, height = look.height })
		return RigMath.layout(Config.HeroRig, own, height / base.height)
	end
	return RigMath.layout(Config.HeroRig, factors, height / base.height)
end

local SIDES = { { "Left", "L", -1 }, { "Right", "R", 1 } }

-- One robot: the R15 rig as the superhuman shell (uniform, skin, gloves, boots, hair, chest mark, cape on
-- elites) that breaks off with damage, and inside it the metal endoskeleton (spine, ribs, glowing core,
-- skull and eyes, bones, joints). ident: who an evil twin copies (EnemyIdentity), when known.
local function makeRobot(typeId: number, ident: { [string]: any }?): Body
	local cfg = byType[typeId] or Config.Enemies.SparkDrone
	local kind = kindByType[typeId] or "SparkDrone"
	if cfg.twin then
		-- the path's fighting style (pose and moves), with its hero's pick and weapon (Everything Left 695)
		cfg = FakeRules.twinCfg(Config, ident and ident.path, ident and ident.mob, ident and ident.wfam)
	end
	-- a dress over a plain robot (lore step 11, the Underwater chain: Config.SideQuests.dress `robot`): drawn
	-- like a costumed villain (it never cracks or reads FAKE) in its dress's path look
	if ident and ident.dress and ident.robot and not cfg.fake then
		cfg = table.clone(cfg)
		cfg.fake = { costumed = true, path = ident.path }
	end
	local fake = cfg.fake ~= nil
	-- a fake's hero look: its fixed one, or the look of the player a twin copies
	local heroLook: any = nil
	if fake then
		heroLook = (ident and LookCodec.read(ident.words)) or FakeRules.look(Config, kind)
	end
	-- the 2026-11-18 art pass: a side quest finale's own model (Config.FinaleArt: ReplicatedStorage.Art.<Name>
	-- once nate imports art/export/finales/<Name>.fbx; until then today's look) and a finale villain's own
	-- outfit and face (Shared.PeopleLooks, once uploaded). Both PLACEHOLDER ART until nate approves them.
	-- (the dress's id, not its `dress = true` flag: missions lane sweep 2026-11-22, the Voidhound's model and the
	-- dressed villains' outfits were looked up under the robot kind before)
	local who = PeopleLooks.villain(ident and ident.dressId, kind)
	local artCfg = who and Config.FinaleArt[who]
	if artCfg and not NpcRig.meshes(nil, who) then
		artCfg = nil
	end
	local fit = if fake and not artCfg then PeopleLooks.outfit(Config, who) else nil
	local body = cfg.body
	if fake and ident and ident.dress and type(ident.body) == "table" then
		-- lore step 11, chain 6: a dressed finale villain's own robot colours (Shared.FakeRules.dress)
		body = table.clone(body)
		for _, k in FakeRules.DRESS_BODY do
			local c = ident.body[k]
			if type(c) == "table" and #c == 3 then
				body[k] = c
			end
		end
		-- lore step 11, the Underwater chain: the dress's height and the Tidewright's trident
		if type(ident.height) == "number" then
			body.height = ident.height
		end
		if ident.trident then
			body.trident = true
		end
	end
	local h = body.height
	local metal = rgb(LOOK.endo):Lerp(rgb(body.metal), 0.35)
	local dark = rgb(body.metal):Lerp(Color3.new(0, 0, 0), 0.45)
	local eye = rgb(body.eye)
	local suit = rgb(body.suit or body.metal)
	local trim = rgb(body.trim or body.eye)
	local skin = rgb(LOOK.skins[1])
	local layout = if heroLook
		then fakeLayout(heroLook, body.height, ident ~= nil and ident.userId ~= nil)
		else layoutFor(typeId, body)
	local M, N = Enum.Material.Metal, Enum.Material.Neon
	local SKIN = Enum.Material.SmoothPlastic
	-- the shell: suit on the torso, upper arms and thighs, trim for gloves and boots (skin and hair colours
	-- are picked per robot in assign)
	local colors: { [string]: Color3 } = { Head = skin, UpperTorso = suit, LowerTorso = suit }
	for _, side in SIDES do
		local s = side[1]
		colors[s .. "UpperArm"] = suit
		colors[s .. "LowerArm"] = trim
		colors[s .. "Hand"] = trim
		colors[s .. "UpperLeg"] = suit
		colors[s .. "LowerLeg"] = trim
		colors[s .. "Foot"] = trim
	end
	local set = if heroLook
		then BodyShape.setKey(Config, heroLook)
		else BodyShape.setKey(Config, { gender = 1, build = LOOK.builds[body.build] or 2 })
	-- the look (nate is trying both in game, 2026-11-17): "roblox" = a plain Roblox character in classic
	-- clothes with a Roblox face and catalog hair (Config.NpcLooks, once its images are uploaded); "shell" =
	-- the Blender superhero shell set (overhaul plan step 3: a face, a fitted suit with a chest emblem, gloves,
	-- boots and a belt baked in) once imported; else the plain look
	local recipe = NL.robots[kindByType[typeId] or ""]
	local outfits = outfitsOf(recipe)
	local hasRoblox = #outfits > 0 and #upFaces > 0
	local hasShell = body.art ~= nil and NpcRig.meshes(set, body.art) ~= nil
	local mode = if fake
		then "fake" -- a hero look, whatever the robots' style
		elseif artCfg and style ~= "plain" then "shell" -- a finale's own model wins over its clothes
		elseif style == "roblox" then (if hasRoblox then "roblox" else "plain")
		elseif style == "shell" then (if hasShell then "shell" else "plain")
		elseif style == "plain" then "plain"
		elseif hasRoblox then "roblox"
		elseif hasShell then "shell"
		else "plain"
	local look: string? = if artCfg then who elseif mode == "shell" then body.art else nil
	if artCfg then
		-- the model's colour map shows its own paint; its see-through parts take this one colour
		for pname in colors do
			colors[pname] = rgb(artCfg.tint)
		end
	elseif mode == "roblox" then
		-- skin everywhere: the clothes image covers the body, the skin shows on the head and where it is clear
		for pname in colors do
			colors[pname] = skin
		end
	end
	local rig = NpcRig.build(layout, cfg.name, colors, SKIN, nil, set, look)
	local model = rig.model
	-- a fake: the whole hero look, built before the endoskeleton so only the 15 body parts take its paint
	local lookParts: { { p: BasePart, owner: string, t: number } } = {}
	local heroFace: Decal? = nil
	local humanFace, crackFace = CLASSIC_FACE, nil
	local fakeClothes: { [string]: { Texture } }? = nil
	if heroLook and not artCfg then
		heroFace = NpcRig.face(rig, CLASSIC_FACE)
		-- a villain's own outfit draws the suit, shirt, pants and legs (PeopleLooks.strip)
		local built = if fit and fit.clothes then PeopleLooks.strip(heroLook, fit.keepFeet) else heroLook
		-- an evil twin carries its hero's weapon (Everything Left 695), out only while it fights with it
		local weapon = if ident and ident.userId and type(ident.weapon) == "table" then ident.weapon else nil
		local ok, err = pcall(LookKit.build, model, built, weapon)
		if not ok then
			warn("[EnemyRenderer] fake look", kind, err)
		elseif weapon then
			pcall(LookKit.showWeapon, model, ident and ident.held == true)
		end
		local hl = model:FindFirstChild("HeroLook")
		for _, d in if hl then hl:GetDescendants() else {} do
			if d:IsA("BasePart") then
				local w = d:FindFirstChildOfClass("WeldConstraint")
				local owner = if w and w.Part0 then w.Part0.Name else "UpperTorso"
				table.insert(lookParts, { p = d, owner = owner, t = d.Transparency })
			end
		end
		if fit then
			fakeClothes = NpcRig.wearOutfit(rig, fit, NL.offsetSign)
		end
		humanFace = (heroFace :: Decal).Texture
		-- the cracked face image for its visage (Config.NpcLooks.faces; 0 until nate uploads it), or the
		-- villain's own cracked face
		local vp = CreatorRules.piece(Config, "visage", heroLook.pieces.visage or 0)
		local fr = vp and NL.faces[vp.kit]
		if fit and fit.cracked then
			crackFace = fit.cracked
		elseif fr and (fr.cracked or 0) ~= 0 then
			crackFace = "rbxassetid://" .. fr.cracked
		elseif vp and string.sub(vp.kit, 1, 4) == "cat:" then
			-- a catalog face (the hair fit pass, 2026-11-19) has no cracked twin: a fake cracks to one of the
			-- shared cracked faces, picked by its face piece so each fake keeps its own
			local order = NL.faceOrder
			local f = NL.faces[order[(vp.index % #order) + 1]]
			if f and (f.cracked or 0) ~= 0 then
				crackFace = "rbxassetid://" .. f.cracked
			end
		end
	end
	local parts, names, cols, trans, byName, index = {}, {}, {}, {}, {}, {}
	local function register(name: string, p: BasePart)
		table.insert(parts, p)
		table.insert(names, name)
		table.insert(cols, p.Color)
		table.insert(trans, p.Transparency)
		byName[name] = p
		index[name] = #parts
	end
	for _, pname in BodyShape.PARTS do
		local p = rig.parts[pname]
		p.CastShadow = SHADOWS[pname] == true
		register(pname, p)
	end
	local function add(
		name: string,
		parent: string,
		c0: CFrame,
		size: Vector3,
		color: Color3,
		material: Enum.Material,
		shape: Enum.PartType?,
		transparency: number?,
		joint: string?,
		c1: CFrame?
	): BasePart
		local p = newPart(name, size, color, material, shape)
		p.Transparency = transparency or 0
		NpcRig.fix(rig, parent, p, c0, joint, c1)
		register(name, p)
		return p
	end
	local function size(part: string): Vector3
		return rig.parts[part].Size
	end
	local UT, LT, HD = size("UpperTorso"), size("LowerTorso"), size("Head")
	local I = CFrame.identity
	-- the endoskeleton (always there; seen as the shell breaks)
	add(
		"Ribs",
		"UpperTorso",
		CFrame.new(0, UT.Y * 0.05, 0),
		UT * Vector3.new(0.72, 0.78, 0.6),
		dark,
		Enum.Material.DiamondPlate
	)
	add(
		"Spine",
		"UpperTorso",
		CFrame.new(0, -UT.Y * 0.05, UT.Z * 0.32),
		Vector3.new(UT.Z * 0.22, UT.Y * 0.95, UT.Z * 0.22),
		metal,
		M
	)
	add(
		"Core",
		"UpperTorso",
		CFrame.new(0, UT.Y * 0.1, -UT.Z * 0.3 - 0.04),
		Vector3.new(UT.X * 0.26, UT.X * 0.26, 0.12),
		eye,
		N
	)
	add("Pelvis", "LowerTorso", I, LT * Vector3.new(0.8, 0.85, 0.8), dark, M)
	add("Skull", "Head", I, HD * 0.78, metal, M)
	add(
		"Jaw",
		"Head",
		CFrame.new(0, -HD.Y * 0.3, -HD.Z * 0.1),
		HD * Vector3.new(0.5, 0.16, 0.5),
		dark,
		M,
		nil,
		nil,
		"Jaw"
	)
	add(
		"Eyes",
		"Head",
		CFrame.new(0, HD.Y * 0.06, -HD.Z * 0.39 - 0.02),
		Vector3.new(HD.X * 0.55, HD.Y * 0.1, 0.06),
		eye,
		N
	)
	for _, side in SIDES do
		local s, sl = side[1], side[2]
		local ua, la, hand = size(s .. "UpperArm"), size(s .. "LowerArm"), size(s .. "Hand")
		local ul, ll, foot = size(s .. "UpperLeg"), size(s .. "LowerLeg"), size(s .. "Foot")
		add("Upper" .. sl, s .. "UpperArm", I, ua * Vector3.new(0.45, 0.94, 0.45), metal, M)
		add("Lower" .. sl, s .. "LowerArm", I, la * Vector3.new(0.42, 0.94, 0.42), metal, M)
		add(
			"Elbow" .. sl,
			s .. "LowerArm",
			CFrame.new(0, la.Y * 0.5, 0),
			Vector3.one * la.X * 0.6,
			dark,
			M,
			Enum.PartType.Ball
		)
		add("Hand" .. sl, s .. "Hand", I, hand * 0.7, metal, M)
		add("Thigh" .. sl, s .. "UpperLeg", I, ul * Vector3.new(0.5, 0.94, 0.5), metal, M)
		add("Shin" .. sl, s .. "LowerLeg", I, ll * Vector3.new(0.45, 0.94, 0.45), metal, M)
		add(
			"Knee" .. sl,
			s .. "LowerLeg",
			CFrame.new(0, ll.Y * 0.5, 0),
			Vector3.one * ll.X * 0.65,
			dark,
			M,
			Enum.PartType.Ball
		)
		add("Foot" .. sl, s .. "Foot", I, foot * 0.7, metal, M)
	end
	-- the shell's extras (the remade suit and the Roblox clothes have their own belt and chest emblem)
	if mode == "plain" then
		add(
			"Belt",
			"LowerTorso",
			CFrame.new(0, LT.Y * 0.3, 0),
			LT * Vector3.new(1.03, 0.45, 1.03),
			trim,
			SKIN
		)
		add(
			"Emblem",
			"UpperTorso",
			CFrame.new(0, UT.Y * 0.18, -UT.Z * 0.5 - 0.03) * CFrame.Angles(0, 0, math.rad(45)),
			Vector3.new(UT.X * 0.24, UT.X * 0.24, 0.06),
			trim,
			SKIN
		)
	end
	local glow = eye:Lerp(Color3.new(1, 1, 1), 0.35)
	-- the hair: a Roblox-look robot carries its kind's Roblox hairs (NpcLookService loads them; one shows per
	-- robot); a remade robot its swept hair mesh (Config.TrooperArt); else a plain cap
	local hairMesh = false
	local hairs: { string } = {}
	local hairFolder = ReplicatedStorage:FindFirstChild("NpcLooks")
	hairFolder = hairFolder and hairFolder:FindFirstChild("Hair")
	if mode == "roblox" and recipe and hairFolder then
		for _, hname in recipe.hair do
			local acc = hairFolder:FindFirstChild(hname)
			if acc and acc:IsA("Accessory") and #hairs < HAIR_SLOTS then
				local slot = "Hair" .. (#hairs + 1)
				local handle = NpcRig.wear(rig, acc, slot)
				if handle then
					register(slot, handle)
					table.insert(hairs, slot)
				end
			end
		end
		hairMesh = #hairs > 0
	end
	if look then
		for xname, x in if artCfg then artCfg.extras else Config.TrooperArt.extras do
			local p = lookMesh(look, xname)
			if p then
				local ps = size(x.parent)
				local o, sz = x.offset, x.size
				p.Name = xname
				p.Size = ps * Vector3.new(sz[1], sz[2], sz[3])
				p.Color = if artCfg then rgb(artCfg.tint) else rgb(LOOK.hair[1])
				p.Material = SKIN
				p.CastShadow = false
				NpcRig.fix(rig, x.parent, p, CFrame.new(ps * Vector3.new(o[1], o[2], o[3])))
				register(xname, p)
				hairMesh = hairMesh or xname == "Hair" or artCfg ~= nil
			end
		end
	end
	if not hairMesh and not fake then
		add(
			"Hair",
			"Head",
			CFrame.new(0, HD.Y * HAIR[1], HD.Z * HAIR[2]),
			HD * Vector3.new(1.06, 0.3, 1.06),
			rgb(LOOK.hair[1]),
			SKIN
		)
	end
	-- the face: a Roblox-look robot wears a face decal (swapped to the turned face in applyFlags); the others
	-- get human eyes (the remade face's brows sit just above them): the white and an iris that glows once the
	-- robot turns
	local clothes: { [string]: { Texture } }? = fakeClothes
	local faceDecal: Decal? = nil
	if mode == "roblox" and recipe then
		clothes = NpcRig.dress(rig, outfits[1], NL.offsetSign) -- assign picks this robot's uniform version
		faceDecal = NpcRig.face(rig, upFaces[1][1]) -- assign picks this robot's face
	end
	-- (a finale's own model has its face modelled and painted)
	-- a Roblox-look robot gets them too, hidden until it turns (applyFlags), so its catalog face stays a face
	local eyeSides: { any } = if fake or artCfg then {} else SIDES
	for _, side in eyeSides do
		local at = CFrame.new(side[3] * HD.X * 0.2, HD.Y * 0.06, -HD.Z * 0.5 - 0.02)
		add("Eye" .. side[2], "Head", at, Vector3.new(HD.X * 0.22, HD.Y * 0.09, 0.05), rgb(LOOK.sclera), SKIN)
		add(
			"Iris" .. side[2],
			"Head",
			at * CFrame.new(-side[3] * HD.X * 0.015, 0, -0.02),
			Vector3.new(HD.X * 0.09, HD.Y * 0.09, 0.05),
			rgb(LOOK.irises[1]),
			SKIN
		)
		if mode == "roblox" then
			trans[index["Eye" .. side[2]]] = 1
			trans[index["Iris" .. side[2]]] = 1
		end
	end
	-- a fake's face crack (PLACEHOLDER ART until the cracked face images are uploaded): one half of the face
	-- torn away to a metal plate with a glowing eye, and dark cracks across the rest; shown once unmasked
	if fake then
		local front = -HD.Z * 0.5 - 0.03
		add(
			"CrackPlate",
			"Head",
			CFrame.new(HD.X * 0.24, HD.Y * 0.02, front),
			Vector3.new(HD.X * 0.5, HD.Y * 0.86, 0.06),
			Color3.fromRGB(150, 156, 168),
			M,
			nil,
			1
		)
		add(
			"CrackEye",
			"Head",
			CFrame.new(HD.X * 0.2, HD.Y * 0.08, front - 0.04),
			Vector3.new(HD.X * 0.2, HD.X * 0.2, 0.08),
			Color3.fromRGB(203, 59, 52),
			N,
			Enum.PartType.Ball,
			1
		)
		local lines = {
			{ -0.02, 0.28, 34, 0.42 },
			{ -0.04, -0.12, -28, 0.36 },
			{ -0.18, 0.06, 70, 0.3 },
		}
		for k, l in lines do
			add(
				"CrackLine" .. k,
				"Head",
				CFrame.new(HD.X * l[1], HD.Y * l[2], front - 0.02) * CFrame.Angles(0, 0, math.rad(l[3])),
				Vector3.new(HD.X * l[4], HD.Y * 0.035, 0.04),
				Color3.fromRGB(25, 25, 30),
				SKIN,
				nil,
				1
			)
		end
	end
	if body.spear then
		-- Skylance's spear, held upright in the right hand (Art.Foes meshes once imported, else these parts)
		local hand = size("RightHand")
		local len = h * 1.15
		add(
			"Spear",
			"RightHand",
			CFrame.new(0, -hand.Y * 0.3, -hand.Z * 0.2),
			Vector3.new(0.18, len, 0.18),
			Color3.fromRGB(215, 220, 230),
			M
		)
		add(
			"SpearTip",
			"RightHand",
			CFrame.new(0, -hand.Y * 0.3 + len * 0.5 + 0.4, -hand.Z * 0.2) * CFrame.Angles(0, math.rad(45), 0),
			Vector3.new(0.35, 0.9, 0.35),
			trim,
			N
		)
	end
	if body.windKey and not artCfg then
		-- the Toymaker's toys (lore step 11, the Suburbs chain): a brass wind-up key in the back, its shaft out of
		-- the upper torso and two round bows across the top (Art.Foes meshes once imported, else these parts)
		local brass = Color3.fromRGB(188, 157, 87)
		local k = UT.X * 0.18
		add(
			"KeyShaft",
			"UpperTorso",
			CFrame.new(0, UT.Y * 0.1, UT.Z * 0.5 + k * 1.5),
			Vector3.new(k * 0.6, k * 0.6, k * 3),
			brass,
			M
		)
		for s = -1, 1, 2 do
			-- a disc facing back: a cylinder's axis is its X, turned to point along Z
			add(
				"KeyBow" .. (if s < 0 then "L" else "R"),
				"UpperTorso",
				CFrame.new(s * k * 1.1, UT.Y * 0.1, UT.Z * 0.5 + k * 3) * CFrame.Angles(0, math.rad(90), 0),
				Vector3.new(k * 0.4, k * 1.8, k * 1.8),
				brass,
				M,
				Enum.PartType.Cylinder
			)
		end
	end
	if body.hook then
		-- Captain Brine's Salt Dogs (lore step 11, the Coast chain): a steel hook for the left hand and a red
		-- bandana tied round the dome, its knot at the back (Art.Foes meshes once imported, else these parts)
		local hand = size("LeftHand")
		local steel = Color3.fromRGB(190, 195, 205)
		add(
			"HookShaft",
			"LeftHand",
			CFrame.new(0, -hand.Y * 0.9, 0),
			Vector3.new(0.22, hand.Y * 1.2, 0.22),
			steel,
			M
		)
		add(
			"HookCurve",
			"LeftHand",
			CFrame.new(0, -hand.Y * 1.5, -hand.Z * 0.35),
			Vector3.new(0.2, 0.2, hand.Z * 0.9),
			steel,
			M
		)
		add(
			"HookTip",
			"LeftHand",
			CFrame.new(0, -hand.Y * 1.3, -hand.Z * 0.8),
			Vector3.new(0.2, hand.Y * 0.5, 0.2),
			steel,
			M
		)
		local red = Color3.fromRGB(168, 52, 52)
		add("Bandana", "Head", CFrame.new(0, HD.Y * 0.3, 0), HD * Vector3.new(1.08, 0.2, 1.08), red, SKIN)
		add(
			"BandanaKnot",
			"Head",
			CFrame.new(0, HD.Y * 0.2, HD.Z * 0.6),
			HD * Vector3.new(0.2, 0.28, 0.14),
			red,
			SKIN
		)
	end
	if body.anchor then
		-- Captain Brine's anchor, swung in the right hand: the shank, the stock across its top and the two flukes
		-- at its foot (Art.Foes meshes once imported, else these parts)
		local hand = size("RightHand")
		local iron = Color3.fromRGB(70, 75, 85)
		local len = h * 0.55
		add("AnchorShank", "RightHand", CFrame.new(0, -len * 0.35, 0), Vector3.new(0.5, len, 0.5), iron, M)
		add(
			"AnchorStock",
			"RightHand",
			CFrame.new(0, len * 0.1, 0),
			Vector3.new(len * 0.45, 0.4, 0.4),
			iron,
			M
		)
		for s = -1, 1, 2 do
			add(
				"AnchorFluke" .. (if s < 0 then "L" else "R"),
				"RightHand",
				CFrame.new(s * len * 0.2, -len * 0.8, 0) * CFrame.Angles(0, 0, math.rad(s * 40)),
				Vector3.new(0.5, len * 0.35, 0.5),
				iron,
				M
			)
		end
		add(
			"AnchorRing",
			"RightHand",
			CFrame.new(0, len * 0.22, 0),
			Vector3.new(0.3, hand.X * 1.2, hand.X * 1.2),
			iron,
			M,
			Enum.PartType.Cylinder
		)
	end
	if body.trident then
		-- the Tidewright's trident, held upright in the right hand: a bronze shaft, a crossbar and three prongs
		-- (Art.Foes meshes once imported, else these parts)
		local bronze = rgb(body.trim or body.metal)
		local len = h * 0.7
		add(
			"TridentShaft",
			"RightHand",
			CFrame.new(0, len * 0.15, 0),
			Vector3.new(0.45, len, 0.45),
			bronze,
			M
		)
		add(
			"TridentBar",
			"RightHand",
			CFrame.new(0, len * 0.62, 0),
			Vector3.new(len * 0.32, 0.4, 0.4),
			bronze,
			M
		)
		for s = -1, 1 do
			add(
				"TridentProng" .. (s + 2),
				"RightHand",
				CFrame.new(s * len * 0.14, len * (if s == 0 then 0.8 else 0.74), 0),
				Vector3.new(0.35, len * (if s == 0 then 0.32 else 0.22), 0.35),
				bronze,
				M
			)
		end
		add("TridentGlow", "RightHand", CFrame.new(0, len * 0.62, -0.25), Vector3.new(0.5, 0.5, 0.1), eye, N)
	end
	if body.cape then
		local capeH = (UT.Y + LT.Y) * 1.25
		add(
			"Cape",
			"UpperTorso",
			CFrame.new(0, UT.Y * 0.5, UT.Z * 0.5 + CAPE_BACK),
			Vector3.new(UT.X * 0.95, capeH, 0.12),
			rgb(body.cape),
			Enum.Material.Fabric,
			nil,
			nil,
			"Cape",
			CFrame.new(0, capeH * 0.5, 0)
		)
	end
	if body.jets then
		local jet = if body.jetColor then rgb(body.jetColor) else Color3.fromRGB(219, 159, 90)
		for _, side in SIDES do
			local foot = size(side[1] .. "Foot")
			local jh = size(side[1] .. "LowerLeg").X * 0.9
			add(
				"Jet" .. side[2],
				side[1] .. "Foot",
				CFrame.new(0, -foot.Y * 0.5 - jh * 0.5, 0),
				Vector3.new(foot.X * 0.6, jh, foot.Z * 0.6),
				jet,
				N
			)
		end
	end
	-- sea robots: a glass diving helmet and an air tank (the Deep set's meshes once imported, else parts)
	if body.helmet then
		add(
			"Helmet",
			"Head",
			I,
			Vector3.one * HD.Y * 1.45,
			Color3.fromRGB(182, 210, 227),
			Enum.Material.Glass,
			Enum.PartType.Ball,
			0.55
		)
		add("Collar", "Head", CFrame.new(0, -HD.Y * 0.55, 0), HD * Vector3.new(1.25, 0.18, 1.25), trim, M)
		if meshFor("HelmetFrame") then -- the Deep set's brass frame over the glass dome
			add("HelmetFrame", "Head", I, Vector3.one * HD.Y * 1.45, trim, M)
		end
	end
	if body.tank then
		local tw = UT.X * 0.16
		for k, name in { "Tank", "Tank2" } do
			add(
				name,
				"UpperTorso",
				CFrame.new((if k == 1 then -1 else 1) * UT.X * 0.2, 0, UT.Z * 0.5 + tw * 0.5),
				Vector3.new(tw, UT.Y * 0.85, tw),
				trim:Lerp(dark, 0.3),
				M
			)
		end
	end
	if body.mask then
		add(
			"Mask",
			"Head",
			CFrame.new(0, HD.Y * 0.08, 0),
			HD * Vector3.new(1.05, 0.32, 1.05),
			Color3.fromRGB(25, 25, 30),
			SKIN
		)
		add(
			"Bag",
			"UpperTorso",
			CFrame.new(0, 0, UT.Z * 0.85),
			UT * Vector3.new(0.6, 0.75, 0.7),
			Color3.fromRGB(105, 84, 56),
			Enum.Material.Fabric
		)
	end
	if body.planted then
		local la = size("RightLowerArm")
		local down = CFrame.Angles(math.rad(-90), 0, 0)
		add(
			"Cannon",
			"RightLowerArm",
			CFrame.new(0, -la.Y * 0.4, 0) * down,
			Vector3.new(la.X * 1.5, la.X * 1.5, la.Y * 1.8),
			dark,
			M
		)
		add(
			"Muzzle",
			"RightLowerArm",
			CFrame.new(0, -la.Y * 1.3, 0) * down,
			Vector3.new(la.X * 0.9, la.X * 0.9, 0.3),
			eye,
			N
		)
		add(
			"Base",
			"HumanoidRootPart",
			CFrame.new(0, -layout.ground + 0.3, 0),
			Vector3.new(UT.X * 1.6, 0.6, UT.X * 1.6),
			dark,
			Enum.Material.DiamondPlate
		)
		add(
			"Bubble",
			"UpperTorso",
			I,
			Vector3.one * h * 1.2,
			Color3.fromRGB(127, 197, 221),
			Enum.Material.ForceField,
			Enum.PartType.Ball,
			1
		)
	end
	if body.shield then
		local la = size("LeftLowerArm")
		add(
			"Guard",
			"LeftLowerArm",
			CFrame.new(0, -la.Y * 0.2, -la.Z) * CFrame.Angles(math.rad(90), 0, 0),
			Vector3.new(UT.X * 1.1, UT.Y * 1.4, 0.35),
			Color3.fromRGB(200, 210, 230),
			N,
			nil,
			0.25
		)
	end
	-- The newer kinds' gear: Blender meshes from Art.Foes over these boxes once imported (meshFor), else the plain parts
	if body.riot then
		-- a riot shield on the left forearm: held out in front (the forearm points forward in the guard pose,
		-- so the plate stands across the body), with a window near the top and a trim stripe
		local la, hand = size("LeftLowerArm"), size("LeftHand")
		local sh = h * 0.5
		local plate = CFrame.new(UT.X * 0.3, -(la.Y * 0.5 + hand.Y + 0.25), sh * 0.3)
			* CFrame.Angles(math.rad(-90), 0, 0)
		add("Riot", "LeftLowerArm", plate, Vector3.new(UT.X * 1.25, sh, 0.25), suit:Lerp(dark, 0.4), M)
		add(
			"RiotWin",
			"LeftLowerArm",
			plate * CFrame.new(0, sh * 0.3, -0.14),
			Vector3.new(UT.X * 0.9, sh * 0.16, 0.06),
			Color3.fromRGB(163, 191, 209),
			Enum.Material.Glass,
			nil,
			0.3
		)
		add(
			"RiotBar",
			"LeftLowerArm",
			plate * CFrame.new(0, -sh * 0.15, -0.14),
			Vector3.new(UT.X * 1.1, sh * 0.08, 0.05),
			trim,
			SKIN
		)
	end
	if body.cap then
		-- a peaked officer's cap: the round crown over the hair, a dark peak and a gold badge
		add(
			"Cap",
			"Head",
			CFrame.new(0, HD.Y * 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Vector3.new(HD.Y * 0.32, HD.X * 1.15, HD.X * 1.15),
			suit:Lerp(dark, 0.3),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		add(
			"CapPeak",
			"Head",
			CFrame.new(0, HD.Y * 0.42, -HD.Z * 0.62) * CFrame.Angles(math.rad(-12), 0, 0),
			Vector3.new(HD.X * 0.85, 0.08, HD.Z * 0.45),
			Color3.fromRGB(25, 25, 30),
			SKIN
		)
		add(
			"CapBadge",
			"Head",
			CFrame.new(0, HD.Y * 0.56, -HD.X * 0.58),
			Vector3.new(HD.X * 0.22, HD.Y * 0.16, 0.06),
			trim,
			M
		)
	end
	if body.rifle then
		-- a long rifle in the right hand (the left hand holds the barrel in the aim and carry poses): stock
		-- behind the hand, a scope on top, a red tip the aim laser starts from
		local len, w = h * 0.55, HD.X * 0.14
		local grip = CFrame.new(0, -len * 0.25, 0) * CFrame.Angles(math.rad(90), 0, 0)
		add("Rifle", "RightHand", grip, Vector3.new(w, w * 1.3, len), dark, M)
		add(
			"Scope",
			"RightHand",
			grip * CFrame.new(0, -w * 1.1, -len * 0.05),
			Vector3.new(w * 0.8, w * 0.8, len * 0.3),
			metal,
			M
		)
		add(
			"RifleTip",
			"RightHand",
			grip * CFrame.new(0, 0, len * 0.5 + 0.05),
			Vector3.new(w * 0.7, w * 0.7, 0.12),
			eye,
			N
		)
	end
	if body.visor then
		add(
			"Visor",
			"Head",
			CFrame.new(0, HD.Y * 0.06, -HD.Z * 0.5 - 0.04),
			Vector3.new(HD.X * 0.92, HD.Y * 0.16, 0.08),
			eye,
			N
		)
	end
	if body.bandolier then
		-- a strap across the chest with three grenades on it, and a satchel on the right hip
		local strapLen = math.sqrt(UT.X * UT.X + UT.Y * UT.Y)
		local strap = CFrame.new(0, 0, -UT.Z * 0.5 - 0.05) * CFrame.Angles(0, 0, math.rad(40))
		add(
			"Strap",
			"UpperTorso",
			strap,
			Vector3.new(UT.X * 0.2, strapLen, 0.1),
			Color3.fromRGB(70, 55, 35),
			Enum.Material.Fabric
		)
		for k = 1, 3 do
			add(
				"Grenade" .. k,
				"UpperTorso",
				strap * CFrame.new(0, (k - 2) * strapLen * 0.28, -0.12),
				Vector3.one * UT.X * 0.17,
				Color3.fromRGB(70, 85, 45),
				M,
				Enum.PartType.Ball
			)
		end
		add(
			"Satchel",
			"LowerTorso",
			CFrame.new(LT.X * 0.55, -LT.Y * 0.1, LT.Z * 0.1),
			Vector3.new(LT.X * 0.25, LT.Y * 0.9, LT.Z * 0.7),
			Color3.fromRGB(96, 79, 54),
			Enum.Material.Fabric
		)
	end
	local medLight: BasePart? = nil
	local light: PointLight? = nil
	if body.medpack then
		-- a backpack with a green plus (never a red cross) and a green light on top that pulses while it mends
		local depth = UT.Z * 0.55
		local back = UT.Z * 0.5 + depth * 0.5
		local green = Color3.fromRGB(86, 198, 121)
		add(
			"Medpack",
			"UpperTorso",
			CFrame.new(0, 0, back),
			Vector3.new(UT.X * 0.75, UT.Y * 0.85, depth),
			suit,
			SKIN
		)
		local plus = CFrame.new(0, 0, back + depth * 0.5 + 0.02)
		add("PlusH", "UpperTorso", plus, Vector3.new(UT.X * 0.4, UT.X * 0.12, 0.05), green, N)
		add("PlusV", "UpperTorso", plus, Vector3.new(UT.X * 0.12, UT.X * 0.4, 0.05), green, N)
		medLight = add(
			"MedLight",
			"UpperTorso",
			CFrame.new(0, UT.Y * 0.425 + UT.X * 0.06, back),
			Vector3.new(UT.X * 0.14, UT.X * 0.12, UT.X * 0.14),
			green,
			N
		)
		local pl = Instance.new("PointLight")
		pl.Color = green
		pl.Range = 8
		pl.Brightness = 0
		pl.Enabled = false
		pl.Parent = medLight
		light = pl
	end
	if body.wings then
		-- swept jet wings on the back, tips glowing in the jet colour
		local span, chord = UT.X * 1.0, UT.Y * 0.5
		local tip = if body.jetColor then rgb(body.jetColor) else eye
		for _, side in SIDES do
			local sign = side[3]
			local sweep = math.rad(25)
			local wing = CFrame.new(
				sign * (UT.X * 0.4 + span * 0.45 * math.cos(sweep)),
				UT.Y * 0.2,
				UT.Z * 0.55 + span * 0.45 * math.sin(sweep)
			) * CFrame.Angles(0, -sign * sweep, sign * math.rad(8))
			add("Wing" .. side[2], "UpperTorso", wing, Vector3.new(span, 0.12, chord), metal, M)
			add(
				"WingTip" .. side[2],
				"UpperTorso",
				wing * CFrame.new(sign * span * 0.5, 0, 0),
				Vector3.new(0.15, 0.14, chord * 0.8),
				tip,
				N
			)
		end
	end
	if body.hookArm then
		-- the right forearm is a hook launcher with a claw (the claw is gone while it flies on its cable)
		local la = size("RightLowerArm")
		local down = CFrame.Angles(math.rad(-90), 0, 0)
		add(
			"Launcher",
			"RightLowerArm",
			CFrame.new(0, -la.Y * 0.3, 0) * down,
			Vector3.new(la.X * 1.9, la.X * 1.9, la.Y * 1.6),
			dark,
			M
		)
		add(
			"Claw",
			"RightLowerArm",
			CFrame.new(0, -la.Y * 1.15, 0),
			Vector3.new(la.X * 1.2, la.X * 0.6, la.X * 1.2),
			trim,
			M
		)
		for k, sign in { -1, 1 } do
			add(
				if k == 1 then "ClawA" else "ClawB",
				"RightLowerArm",
				CFrame.new(sign * la.X * 0.45, -la.Y * 1.35, 0) * CFrame.Angles(0, 0, sign * math.rad(20)),
				Vector3.new(la.X * 0.25, la.X * 0.9, la.X * 0.4),
				metal,
				M
			)
		end
	end
	add(
		"Stun",
		"Head",
		CFrame.new(0, HD.Y * 0.9, 0),
		Vector3.new(0.15, HD.Y * 1.6, HD.Y * 1.6),
		Color3.fromRGB(227, 210, 112),
		N,
		Enum.PartType.Cylinder,
		1,
		"Stun",
		CFrame.Angles(0, 0, math.rad(-90))
	)
	-- the exposed core sparks when the robot is nearly beaten
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "CoreSparks"
	sparks.Color = ColorSequence.new(Color3.fromRGB(227, 202, 132), Color3.fromRGB(215, 134, 71))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.12, 0)
	sparks.Lifetime = NumberRange.new(0.2, 0.45)
	sparks.Speed = NumberRange.new(6, 14)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Rate = 10
	sparks.Enabled = false
	sparks.Parent = byName.Core

	-- the shell pieces this body has, by break tier
	local shell = {}
	for name, tier in LOOK.tiers do
		if byName[name] then
			table.insert(shell, { name = name, tier = tier })
		end
	end
	table.sort(shell, function(x, y)
		return x.name < y.name
	end)

	local head = rig.parts.Head
	local bar = Instance.new("BillboardGui")
	-- (polish pass 4, phones) studs wide and tall plus a few pixels: a robot 60+ studs off on a phone kept a bar a
	-- pixel or two tall (unreadable); the pixels keep it a readable sliver at any range, near it is as before
	bar.Size = UDim2.new(math.max(3, UT.X * 1.6), 26, 0.35, 4)
	bar.StudsOffset = Vector3.new(0, HD.Y + 0.6, 0)
	bar.AlwaysOnTop = true
	bar.Enabled = false
	bar.Adornee = head
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(20, 20, 28)
	back.BorderSizePixel = 0
	back.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = if cfg.elite then Color3.fromRGB(224, 192, 88) else Color3.fromRGB(212, 118, 83)
	fill.BorderSizePixel = 0
	fill.Parent = back
	bar.Parent = head
	-- a fake's name plate: its hero name big and its title under it like a real hero's (no robot tag), then
	-- FAKE in red once unmasked (FakeRules.plate); the health bar stays under it
	local plate: BillboardGui? = nil
	local plateName: TextLabel? = nil
	local plateSub: TextLabel? = nil
	if fake then
		local pl = Instance.new("BillboardGui")
		pl.Name = "Plate"
		pl.Adornee = head
		pl.Size = UDim2.fromOffset(190, 44)
		pl.StudsOffset = Vector3.new(0, HD.Y + 1.6, 0)
		pl.MaxDistance = Config.Enemies.fakes.plateRange
		pl.AlwaysOnTop = true
		pl.LightInfluence = 0
		local text = FakeRules.plate(Config, kind, false, ident)
		local nm = Kit.label({
			Text = text.name,
			Size = UDim2.new(1, 0, 0, 26),
			TextColor3 = Kit.color.paper,
			TextStrokeTransparency = 0.2,
			maxText = 22,
		})
		nm.Parent = pl
		local sub = Kit.label({
			Text = text.sub,
			Size = UDim2.new(1, 0, 0, 16),
			Position = UDim2.fromOffset(0, 26),
			TextColor3 = Kit.color.paper,
			TextStrokeTransparency = 0.3,
			Font = Kit.bodyFont,
			maxText = 24,
		})
		sub.Parent = pl
		pl.Parent = head
		plate, plateName, plateSub = pl, nm, sub
	end
	-- the rally chevron over the head (a billboard, so it reads from every side)
	local rally = Instance.new("BillboardGui")
	rally.Name = "Rally"
	-- (polish pass 4, phones) plus a few pixels, like the health bar: a far Captain's rally stayed readable
	rally.Size = UDim2.new(math.max(1, HD.X * 0.9), 14, math.max(0.6, HD.X * 0.55), 9)
	rally.StudsOffset = Vector3.new(0, HD.Y + 1.2, 0)
	rally.AlwaysOnTop = true
	rally.LightInfluence = 0
	rally.MaxDistance = 200
	rally.Enabled = false
	rally.Adornee = head
	for _, k in { -1, 1 } do
		local bar2 = Instance.new("Frame")
		bar2.AnchorPoint = Vector2.new(0.5, 0.5)
		bar2.Position = UDim2.fromScale(0.5 + k * 0.18, 0.5)
		bar2.Size = UDim2.fromScale(0.5, 0.22)
		bar2.Rotation = k * 35
		bar2.BackgroundColor3 = GOLD
		bar2.BorderSizePixel = 0
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(90, 60, 10)
		stroke.Thickness = 1.5
		stroke.Parent = bar2
		bar2.Parent = rally
	end
	rally.Parent = head
	-- a Mimic's disguise: the citizens' uploaded street clothes when there are any (assign picks them), and a
	-- citizen's face over the robot's eyes in the plain look
	local streetClothes: { [string]: { Texture } }? = nil
	local streetFace: Decal? = nil
	if body.citizen then
		if STREET then
			streetClothes = NpcRig.dressPair(rig, STREET_SHIRTS[1], STREET_PANTS[1], NL.offsetSign)
		end
		if not faceDecal then
			local d = NpcRig.face(rig, CLASSIC_FACE)
			d.Name = "street"
			d.Transparency = 1
			streetFace = d
		end
	end
	return {
		model = model,
		rig = rig,
		layout = layout,
		parts = parts,
		names = names,
		baseColors = cols,
		baseTransparency = trans,
		byName = byName,
		index = index,
		bar = bar,
		fill = fill,
		typeId = typeId,
		wear = 0,
		dye = if fit and fit.shirt then fit.dye else who and WORN.person[who],
		dyePants = if fit then fit.dyePants else nil,
		cfg = cfg,
		metal = metal,
		shell = shell,
		sparks = sparks,
		order = {},
		broken = {},
		brokenN = 0,
		pos = Vector3.zero,
		yaw = 0,
		speed = 0,
		phase = 0,
		loco = nil,
		locoTried = false,
		health = 1,
		flags = 0,
		state = 1,
		flashUntil = 0,
		lastFlags = -1,
		swingUntil = 0,
		actClip = nil,
		actAt = 0,
		npcTouched = {},
		freezeUntil = 0,
		freezePos = nil,
		flinchAt = -1,
		flinchDir = Vector3.new(0, 0, -1),
		flinchStuds = 0,
		flinchTilt = 0,
		look = look,
		glow = glow,
		turned = false,
		mode = mode,
		clothes = clothes,
		shown = 2,
		idleSince = 0,
		faceDecal = faceDecal,
		faces = nil,
		hairs = hairs,
		outfits = outfits,
		outfit = if mode == "roblox" then outfits[1] else nil,
		extra = 0,
		prevFlags = -1,
		riotUp = false,
		rally = rally,
		medLight = medLight,
		light = light,
		citizen = body.citizen == true,
		street = {},
		streetClothes = streetClothes,
		streetTint = { Color3.new(1, 1, 1), Color3.new(1, 1, 1) },
		streetFace = streetFace,
		fake = fake,
		costumed = fake and cfg.fake.costumed == true,
		-- a dressed finale villain (lore step 11, chain 6) is a creature only if its dress says so
		creature = fake
			and (if ident and ident.dress then ident.creature == true else cfg.fake.creature == true),
		kind = kind,
		who = who, -- a side quest creature's own clips (NpcAnim.CREATURE; Everything Left 217)
		ident = ident,
		lookParts = lookParts,
		plate = plate,
		plateName = plateName,
		plateSub = plateSub,
		heroFace = heroFace,
		humanFace = humanFace,
		crackFace = crackFace,
		unmasked = false,
		path = if fake then cfg.fake.path else nil,
		userId = ident and ident.userId,
	}
end

-- A colour near `c`, picked by `h` (a Mimic's street clothes: its kind's suit and trim, varied per robot)
local function vary(c: Color3, h: number): Color3
	local hue, sat, val = c:ToHSV()
	hue = (hue + ((h % 21) - 10) / 100) % 1
	sat = math.clamp(sat * (0.75 + ((h // 21) % 11) / 20), 0, 1)
	val = math.clamp(val * (0.8 + ((h // 231) % 9) / 20), 0.08, 1)
	return Color3.fromHSV(hue, sat, val)
end

-- The uniform's dye (Config.NpcLooks.worn): a dusty field wash for its kind, a little darker on some robots by id
local function wornTint(body: Body): Color3
	local c = if body.cfg.fake then body.dye or WORN.fake else WORN[kindByType[body.typeId]] or WORN.default
	local k = if body.cfg.fake then 1 else 1 - WORN.vary * body.wear
	return Color3.fromRGB(c[1] * k, c[2] * k, c[3] * k)
end

-- A Mimic's disguise for one robot id: a citizen's colours on the 15 body parts (a shirt on the torso and
-- upper arms, skin on the forearms, hands and head, trousers and darker shoes), or the citizens' own uploaded
-- shirt and pants tinted like theirs (CitizenRenderer.dress) with skin under them, and a citizen's face
local function disguiseFor(body: Body, id: number, skin: Color3)
	local h = Rng.hash(id, 6011)
	local shirt = vary(rgb(body.cfg.body.suit or body.cfg.body.metal), h)
	local pants = vary(rgb(body.cfg.body.trim or body.cfg.body.metal), h // 2401)
	local street: { [string]: Color3 } = { Head = skin, UpperTorso = shirt, LowerTorso = pants }
	for _, side in SIDES do
		local s = side[1]
		street[s .. "UpperArm"] = shirt
		street[s .. "LowerArm"] = skin
		street[s .. "Hand"] = skin
		street[s .. "UpperLeg"] = pants
		street[s .. "LowerLeg"] = pants
		street[s .. "Foot"] = pants:Lerp(Color3.new(0, 0, 0), 0.5)
	end
	local clothes = body.streetClothes
	if clothes then
		for pname in street do
			street[pname] = skin
		end
		local top = STREET_SHIRTS[h % #STREET_SHIRTS + 1]
		local bottom = STREET_PANTS[(h // 13) % #STREET_PANTS + 1]
		body.streetTint = {
			rgb(STREET_TINTS.shirts[(h // 211) % #STREET_TINTS.shirts + 1]),
			rgb(STREET_TINTS.pants[(h // 4099) % #STREET_TINTS.pants + 1]),
		}
		body.streetPair = { top, bottom }
		if not NpcRig.realClothes(body.rig) then
			NpcRig.redressPair(body.rig, clothes, top, bottom)
		end
	end
	body.street = street
	if body.streetFace then
		body.streetFace.Texture = if STREET and #upFaces > 0
			then upFaces[(h // 77777) % #upFaces + 1][1]
			else CLASSIC_FACE
	end
end

-- Give a pooled body to one robot id: its break order, skin and hair (the same on every device)
local function assign(body: Body, id: number)
	body.order = RobotDamage.order(id, body.shell, LOOK.spread)
	body.broken = {}
	body.brokenN = -1 -- set without chips on the first frame (a robot can arrive already hurt)
	body.hitsSeen, body.bornAt = 0, os.clock()
	body.limbs, body.gait, body.rising, body.flop = 0, nil, false, nil
	body.turned = false
	body.sparks.Enabled = false
	body.unmasked = false
	if body.fake then
		-- a fake keeps its hero look's own skin, hair and face (the same on every device)
		NpcRig.rest(body.rig)
		body.lastFlags = -1
		body.prevFlags = -1
		body.extra = 0
		body.riotUp = false
		if body.plateName and body.plateSub then
			local text = FakeRules.plate(Config, body.kind, false, body.ident)
			body.plateName.Text = text.name
			body.plateName.TextColor3 = Kit.color.paper
			body.plateSub.Text = text.sub
		end
		return
	end
	local h = Rng.hash(id, 3301)
	body.wear = (h // 5) % 5 / 4
	local skin = rgb(LOOK.skins[h % #LOOK.skins + 1])
	local hair = rgb(LOOK.hair[(h // 7) % #LOOK.hair + 1])
	local iris = rgb(LOOK.irises[(h // 49) % #LOOK.irises + 1])
	local paint: { [string]: Color3 } = { Head = skin, Hair = hair, IrisL = iris, IrisR = iris }
	if body.mode == "roblox" then
		for _, pname in BodyShape.PARTS do
			paint[pname] = skin
		end
		-- one of the shared faces and one of its Roblox hairs, picked by the id like the skin
		if #upFaces > 0 then
			body.faces = upFaces[(h // 2401) % #upFaces + 1]
		end
		-- the uniform's version (Grunt, Veteran or Elite at Config.NpcLooks.versionOdds)
		local outfit = if #body.outfits > 0 then body.outfits[(h // 16807) % #body.outfits + 1] else nil
		if outfit and outfit ~= body.outfit and body.clothes then
			body.outfit = outfit
			NpcRig.redress(body.rig, body.clothes, outfit)
		end
		body.wearing = nil -- applyFlags puts the right real clothes on (the uniform, or a Mimic's street clothes)
		local pick = if #body.hairs > 0 then body.hairs[(h // 343) % #body.hairs + 1] else nil
		for _, slot in body.hairs do
			local i = body.index[slot]
			body.baseTransparency[i] = if slot == pick then 0 else 1
		end
	end
	for name, color in paint do
		local i = body.index[name]
		if i then
			body.baseColors[i] = color
			body.parts[i].Color = color
		end
	end
	if body.citizen then
		disguiseFor(body, id, skin)
	end
	NpcRig.rest(body.rig)
	body.lastFlags = -1
	body.prevFlags = -1
	body.extra = 0
	body.riotUp = false
end

local function acquire(typeId: number, id: number): Body
	local base = byType[typeId]
	local body: Body
	if (base and base.twin) or (base and base.fake and idents[id]) or (idents[id] and idents[id].robot) then
		-- an evil twin wears its own hero's look, a dressed finale villain its dress (lore step 11, chain 6; the
		-- Underwater chain: a dress over a sea robot too): never pooled
		body = makeRobot(typeId, idents[id])
	else
		local list = pool[typeId]
		body = (list and table.remove(list)) or makeRobot(typeId)
	end
	body.lastFlags = -1
	body.model.Parent = folder
	return body
end

local function release(body: Body)
	if body.ident or (byType[body.typeId] and byType[body.typeId].twin) then
		body.model:Destroy()
		return
	end
	if body.loco then
		NpcLoco.stop(body.loco)
		NpcRig.overDone(body.rig)
	end
	body.model.Parent = nil
	body.bar.Enabled = false
	body.rally.Enabled = false
	body.sparks.Enabled = false
	body.reactKind = nil
	body.squash = nil
	LimbFx.clear(body)
	body.limbs, body.gait, body.rising, body.flop = 0, nil, false, nil
	-- (polish pass 4) a pooled body comes back fresh: no clip, strip, tell, freeze or old speed from its last robot
	body.goneAt = nil
	body.actClip = nil
	body.actSpan = nil
	body.stripUntil = nil
	body.tellUntil = nil
	body.freezeUntil = 0
	body.swingUntil = 0
	body.flinchAt = -1
	body.speed = 0
	body.hairlines = nil
	if body.smoke then
		body.smoke.Enabled = false
	end
	if body.light then
		body.light.Enabled = false
	end
	body.idleSince = os.clock()
	pool[body.typeId] = pool[body.typeId] or {}
	table.insert(pool[body.typeId], body)
end

-- Perf pass (2026-11-18): the pool kept every body it was ever given (a busy fight leaves dozens of rigs of a
-- kind, each about 90 parts and up to 66 clothes Textures, in memory for the whole session). Every few seconds
-- each kind keeps its newest few (Config.Presets <preset>.enemyPool.keep) and destroys the rest once they have
-- been idle that long (.idle seconds). The oldest are at the front: release appends.
local lastTrim = 0
local function trimPool(now: number)
	if now - lastTrim < 5 then
		return
	end
	lastTrim = now
	local P = QualityController.preset.enemyPool or Config.Presets.low.enemyPool
	for _, list in pool do
		while #list > P.keep and now - list[1].idleSince >= P.idle do
			table.remove(list, 1).model:Destroy()
		end
	end
end

local ICE = Color3.fromRGB(166, 204, 225)
local NEON_KEEP = {
	Eyes = true,
	IrisL = true,
	IrisR = true,
	Core = true,
	JetL = true,
	JetR = true,
	Muzzle = true,
	Guard = true,
	Stun = true,
	Bubble = true,
	RifleTip = true,
	Visor = true,
	PlusH = true,
	PlusV = true,
	MedLight = true,
	WingTipL = true,
	WingTipR = true,
}

-- what a disguised Mimic shows: the person (body, hair, eyes); every robot piece is hidden
local PERSON: { [string]: boolean } = { Hair = true, Hair1 = true, Hair2 = true, Hair3 = true }
local EYE_PARTS: { [string]: boolean } = { EyeL = true, EyeR = true, IrisL = true, IrisR = true }
for _, pname in BodyShape.PARTS do
	PERSON[pname] = true
end
local RIOT = { Riot = true, RiotWin = true, RiotBar = true }
local CLAW = { Claw = true, ClawA = true, ClawB = true }

local function gone(body: Body, name: string): boolean
	if body.broken[name] then
		return true
	end
	local ties = TIES[name]
	if ties then
		for _, t in ties do
			if body.broken[t] then
				return true
			end
		end
	end
	return false
end

-- The flags as drawn: a stalled sea robot (see Body.dazedUntil) reads stunned while its stall lasts
local function drawnFlags(body: Body, now: number): number
	local f = body.flags
	if (body.dazedUntil or 0) > now and bit32.band(f, BITS.stun) == 0 then
		f += BITS.stun
	end
	return f
end

-- Colours and transparency change only when the flags, the extra byte or the broken shell change (cheap)
local function applyFlags(body: Body)
	local f = drawnFlags(body, os.clock())
	local x = body.extra
	local key = f + x * 256
	if body.flashUntil > 0 or key == body.lastFlags then
		return -- unchanged, or the white hit flash is showing
	end
	body.lastFlags = key
	local cold = bit32.band(f, BITS.slow + BITS.root) ~= 0
	local cloak = bit32.band(f, BITS.cloak) ~= 0
	local shield = bit32.band(f, BITS.shield) ~= 0
	local stun = bit32.band(f, BITS.stun) ~= 0
	local windup = bit32.band(f, BITS.windup) ~= 0
	local disguised = body.citizen and bit32.band(x, EXTRA.disguise) ~= 0
	local rally = bit32.band(x, EXTRA.rally) ~= 0
	local hooked = bit32.band(x, EXTRA.hooked) ~= 0
	local mending = bit32.band(x, EXTRA.mend) ~= 0
	body.riotUp = shield and bit32.band(f, BITS.guardBroken) == 0
	-- the robot turns (and stays turned) the first time it winds up an attack or its shell starts to break; a
	-- Mimic stays human-eyed while disguised and is turned from the moment it shows itself
	if not disguised then
		body.turned = body.turned or windup or body.brokenN > 0 or body.citizen
	end
	local turned = body.turned and not disguised
	local glow = if rally then GOLD else body.glow
	for i, p in body.parts do
		local name = body.names[i]
		local color = body.baseColors[i]
		local t = body.baseTransparency[i]
		if disguised then
			-- a plain citizen: street colours on the body and hair, a citizen's face decal (the robot's eyes are
			-- hidden under it), no robot gear
			if PERSON[name] then
				color = body.street[name] or color
			else
				t = 1
			end
			p.Color = color
			p.Transparency = t
		else
			if cold and not NEON_KEEP[name] then
				color = color:Lerp(ICE, 0.6)
			end
			if body.mode == "roblox" and EYE_PARTS[name] then
				t = if turned then 0 else 1 -- glowing eyes over the catalog face once it turns
			end
			if name == "IrisL" or name == "IrisR" then
				if turned then
					color = if windup then Color3.fromRGB(201, 51, 51) else glow
				end
				p.Material = if turned then Enum.Material.Neon else Enum.Material.SmoothPlastic
			elseif name == "EyeL" or name == "EyeR" then
				if turned then
					color = rgb(LOOK.turnedSclera)
				end
			elseif windup and (name == "Eyes" or name == "Visor") then
				color = Color3.fromRGB(201, 51, 51)
			elseif rally and (name == "Eyes" or name == "Core" or name == "Visor") then
				color = GOLD
			end
			if name == "Stun" then
				t = if stun then 0.2 else 1
			elseif name == "Bubble" then
				t = if shield then 0.55 else 1
			elseif name == "Guard" then
				t = if shield then 0.25 else 1
			elseif
				(RIOT[name] and not body.riotUp) -- knocked aside while the guard is broken
				or (CLAW[name] and hooked) -- the claw is out on its cable
				or gone(body, name)
			then
				t = 1
			elseif cloak then
				t = if name == "Eyes" or name == "IrisL" or name == "IrisR" then 0.6 else 0.92
			end
			p.Color = color
			p.Transparency = t
		end
		local tex = body.clothes and body.clothes[name]
		if tex then
			for _, c in tex do
				c.Transparency = if disguised then 1 else t
				c.Color3 = if cold then ICE else Color3.new(1, 1, 1)
			end
		end
		local street = body.streetClothes and body.streetClothes[name]
		if street then
			local tint = body.streetTint[if ClothesMap.half(name) == 0 then 1 else 2]
			for _, c in street do
				c.Transparency = if disguised then t else 1
				c.Color3 = tint
			end
		end
		if name == "Head" and body.faceDecal and body.faces then
			local d = body.faceDecal
			d.Texture = if turned then body.faces[2] else body.faces[1]
			d.Transparency = t
			d.Color3 = if windup then Color3.fromRGB(212, 111, 111) else Color3.new(1, 1, 1)
		end
	end
	if body.streetFace then
		body.streetFace.Transparency = if disguised then 0 else 1
	end
	-- real Shirt and Pants (Roblox's own body): one pair a model, so a Mimic swaps between its uniform and the
	-- street clothes; ice tints them; a cloak fades them with the parts they are on
	if NpcRig.realClothes(body.rig) and (body.clothes or body.streetClothes) then
		local pair = body.streetPair
		local wear = if disguised and pair then "street" elseif body.outfit then "uniform" else nil
		if wear and wear ~= body.wearing then
			body.wearing = wear
			if wear == "street" and pair then
				NpcRig.setClothes(body.rig, pair[1], pair[2])
			elseif body.outfit then
				NpcRig.redress(body.rig, nil, body.outfit)
			end
		end
		if wear == "street" then
			NpcRig.tintClothes(body.rig, body.streetTint[1], body.streetTint[2])
		else
			local p = body.dyePants
			NpcRig.tintClothes(
				body.rig,
				if cold then ICE else wornTint(body),
				if p and not cold then Color3.fromRGB(p[1], p[2], p[3]) else nil
			)
		end
	end
	if body.light then
		-- the light's glow on the ground is skipped on the Low preset (the neon light still pulses)
		body.light.Enabled = mending and not cloak and QualityController.name ~= "low"
	end
	body.rally.Enabled = rally and not disguised and not cloak
	body.bar.Enabled = body.health < 0.999 and not cloak and not disguised
	if body.fake then
		-- the hero look's pieces go with their body part (and fade with a cloak); the face cracks once unmasked
		local unmasked = bit32.band(x, EXTRA.unmasked) ~= 0
		for _, lp in body.lookParts do
			lp.p.Transparency = if gone(body, lp.owner) then 1 elseif cloak then 0.92 else lp.t
		end
		local headGone = gone(body, "Head")
		for name in CRACK do
			local i = body.index[name]
			if i then
				-- (polish pass 4) before the crack, its hairlines (CrackLine1..n) show as it is hurt
				local line = tonumber(string.match(name, "^CrackLine(%d)$"))
				local hairline = line ~= nil and not unmasked and line <= (body.hairlines or 0)
				body.parts[i].Transparency = if (hairline or (unmasked and not body.crackFace))
						and not headGone
						and not cloak
					then 0
					else 1
			end
		end
		if body.heroFace then
			body.heroFace.Texture = if unmasked and body.crackFace then body.crackFace else body.humanFace
			body.heroFace.Transparency = if headGone or cloak then 1 else 0
		end
		if body.plate then
			body.plate.Enabled = not cloak
		end
		if unmasked ~= body.unmasked and body.plateName and body.plateSub then
			body.unmasked = unmasked
			local text = FakeRules.plate(Config, body.kind, unmasked, body.ident)
			body.plateName.Text = text.name
			body.plateName.TextColor3 = if text.red then FAKE_RED else Kit.color.paper
			body.plateSub.Text = text.sub
		end
	end
end

-- A shell piece breaks off: two or three chips of it fly and sparks pop (local, inside the debris budget)
local function chip(body: Body, name: string)
	local src = body.byName[name]
	if not src then
		return
	end
	local n = DebrisBudget.lease(4, 1.4)
	local cf = src.CFrame
	for k = 1, n do
		local p = Instance.new("Part")
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		local out = (math.random() - 0.5) * 2
		if k == n then
			-- a spark
			p.Material = Enum.Material.Neon
			p.Color = Color3.fromRGB(223, 185, 108)
			p.Size = Vector3.new(0.15, 0.15, 0.7)
		else
			p.Material = src.Material
			p.Color = body.baseColors[body.index[name]]
			p.Size = src.Size * Vector3.new(0.4 + math.random() * 0.2, 0.3 + math.random() * 0.2, 0.5)
		end
		p.CFrame = cf * CFrame.new(out * src.Size.X * 0.3, (math.random() - 0.5) * src.Size.Y * 0.5, 0)
		p.AssemblyLinearVelocity = (cf.RightVector * out + Vector3.new(0, 0.8 + math.random() * 0.5, 0))
			* (14 + math.random() * 10)
		p.AssemblyAngularVelocity = Vector3.new(math.random(), math.random(), math.random()) * 8
		p.Parent = folder
		task.delay(1.4, function()
			p:Destroy()
		end)
	end
end

-- What changes on one frame's flags: the riot shield knocked away with a burst of chips the moment the
-- guard breaks (only near the camera, like the shell chips)
local function edges(body: Body, near: boolean)
	local was = body.prevFlags
	local f = body.flags
	body.prevFlags = f
	if was < 0 then
		return -- new this frame
	end
	local broke = bit32.band(f, BITS.guardBroken) ~= 0 and bit32.band(was, BITS.guardBroken) == 0
	if broke and near and body.byName.Riot then
		chip(body, "Riot")
		chip(body, "RiotBar")
	end
end

-- A Medic Unit's backpack light pulses while it repairs
local GREEN_DIM = Color3.fromRGB(39, 95, 60)
local function pulse(body: Body, now: number)
	local p, pl = body.medLight, body.light
	if not p or body.flashUntil > 0 or bit32.band(body.flags, BITS.cloak) ~= 0 then
		return
	end
	local k = 0.5 + 0.5 * math.sin(now * 9)
	local i = body.index.MedLight
	p.Color = GREEN_DIM:Lerp(body.baseColors[i], k)
	if pl and pl.Enabled then
		pl.Brightness = 0.5 + k * 2
	end
end

-- Break or restore shell pieces to match the robot's health
local function updateShell(body: Body, near: boolean)
	local spark = body.health < LOOK.sparksBelow and bit32.band(body.flags, BITS.cloak) == 0
	if body.sparks.Enabled ~= spark then
		body.sparks.Enabled = spark
	end
	-- a fake's shell stays whole until its face cracks, then breaks off over the health that is left (a
	-- costumed villain's suit, lore step 11: never cracks, so its costume tears off from the crack's health on)
	local shellHealth = if body.fake
		then FakeRules.shellHealth(
			Config,
			body.health,
			body.costumed or bit32.band(body.extra, EXTRA.unmasked) ~= 0
		)
		else body.health
	if body.creature then
		-- a creature (lore step 11, chain 4) has no metal inside: its body stays whole and never sparks
		shellHealth = 1
		if body.sparks.Enabled then
			body.sparks.Enabled = false
		end
	elseif body.fake then
		local fakeSpark = shellHealth < LOOK.sparksBelow and bit32.band(body.flags, BITS.cloak) == 0
		if body.sparks.Enabled ~= fakeSpark then
			body.sparks.Enabled = fakeSpark
		end
	end
	if body.stripUntil and not body.creature then
		-- Plate Ripper: the plates are torn off while the strip lasts, then they clank back as far as its health allows
		local on = os.clock() < body.stripUntil
		shellHealth = MagnetRules.stripHealth(shellHealth, on, LOOK.stripBy)
		if not on then
			body.stripUntil = nil
		end
	end
	if body.fake and not body.costumed and not body.creature then
		-- (polish pass 4; nate: Skylance "didn't show damage") a masked fake is no longer spotless until its face
		-- cracks at half health: hairline cracks run across its face one by one as it is hurt, each with a chip
		local hl = FakeRules.hairlines(Config, body.health, bit32.band(body.extra, EXTRA.unmasked) ~= 0)
		if hl ~= body.hairlines then
			if body.hairlines and hl > body.hairlines and near then
				chip(body, "Head")
			end
			body.hairlines = hl
			body.lastFlags = -1
		end
	end
	-- (2026-12-25) every hit peels a piece as well as the health it took (a fake keeps its face: its cracks tell it)
	local n = if body.fake or body.creature
		then RobotDamage.count(shellHealth, #body.order, LOOK.stripBy)
		else RobotDamage.peel(
			shellHealth,
			#body.order,
			LOOK.stripBy,
			body.hitsSeen or 0,
			Config.Brawl.limbs.peel.perHit,
			Config.Brawl.limbs.peel.keep
		)
	if n == body.brokenN then
		return
	end
	local first = body.brokenN < 0
	local was = math.max(body.brokenN, 0)
	for i, name in body.order do
		local now = i <= n
		if now and not body.broken[name] and not first and near and i > was then
			chip(body, name)
		end
		(body.broken :: any)[name] = if now then true else nil
	end
	body.brokenN = n
	body.lastFlags = -1
end

-- A badly hurt robot smokes from under its shell (EL 839, Config.Combat.feel.wear; never on the low preset, only near
-- the camera, never a creature or a cloaked robot): one emitter a body, made the first time it is needed
local SMOKE = Color3.fromRGB(70, 70, 76)
wearSmoke = function(body: Body, near: boolean)
	local on, _ = HitFeel.wear(Config.Combat.feel, body.health, QualityController.name == "low")
	on = on and near and not body.creature and bit32.band(body.flags, BITS.cloak) == 0
	local sm = body.smoke
	if not sm then
		if not on then
			return
		end
		local at = body.byName.Core or (body.rig and body.rig.parts.UpperTorso)
		if not at then
			return
		end
		sm = Instance.new("ParticleEmitter")
		sm.Name = "WearSmoke"
		sm.Texture = "rbxasset://textures/particles/smoke_main.dds"
		sm.Color = ColorSequence.new(SMOKE)
		sm.Transparency = NumberSequence.new(0.45, 1)
		sm.Size = NumberSequence.new(0.6, 1.8)
		sm.Lifetime = NumberRange.new(0.8, 1.3)
		sm.Speed = NumberRange.new(2, 4)
		sm.SpreadAngle = Vector2.new(25, 25)
		sm.EmissionDirection = Enum.NormalId.Top
		sm.Rate = 5
		sm.Parent = at
		body.smoke = sm
	end
	if sm.Enabled ~= on then
		sm.Enabled = on
	end
end

-- The white hit flash over real Shirt and Pants (they hide the part colour): a few pooled Highlights, each
-- on one robot for the flash (Roblox draws at most 31 at once, so the pool stays small)
local glows: { Highlight } = {}
local glowAt = 0
flashGlow = function(model: Model, seconds: number)
	glowAt = glowAt % 6 + 1
	local g = glows[glowAt]
	if not g then
		g = Instance.new("Highlight")
		g.Name = "HitFlash"
		g.FillColor = Color3.new(1, 1, 1)
		g.FillTransparency = 0.15
		g.OutlineTransparency = 1
		g.DepthMode = Enum.HighlightDepthMode.Occluded
		g.Parent = folder
		glows[glowAt] = g
	end
	g.Adornee = model
	g.Enabled = true
	local mine = g
	task.delay(seconds, function()
		if mine.Adornee == model then
			mine.Enabled = false
			mine.Adornee = nil
		end
	end)
end

local function disguised(body: Body): boolean
	return body.citizen and bit32.band(body.extra, EXTRA.disguise) ~= 0
end

function EnemyRenderer.flash(id: number)
	local body = live[id]
	if body and not disguised(body) then
		body.flashUntil = os.clock() + Config.Fx.hitFlash
		if NpcRig.realClothes(body.rig) then
			flashGlow(body.model, Config.Fx.hitFlash) -- real clothes cover the part colour: a white glow instead
		end
		for i, p in body.parts do
			if body.baseTransparency[i] < 1 and not gone(body, body.names[i]) then
				p.Color = Color3.new(1, 1, 1)
				local tex = body.clothes and body.clothes[body.names[i]]
				if tex then
					for _, x in tex do
						x.Transparency = 0.85 -- the white flash shows through the clothes (weighty hits: nearly pure white)
					end
				end
			end
		end
	end
end

-- Weighty hits (Config.Combat.weight): robot `id` holds still for `freeze` seconds (your hit-stop; 0 for
-- other players' hits), then recoils along `dir` (from the hit into the robot), more when `heavy`
function EnemyRenderer.impact(id: number, dir: Vector3, heavy: boolean, freeze: number, squash: number?)
	local body = live[id]
	if not body or disguised(body) then
		return
	end
	local W = Config.Combat.weight
	local now = os.clock()
	body.hitsSeen = (body.hitsSeen or 0) + 1 -- (2026-12-25) each hit peels a piece of its skin (updateShell)
	local fair = body.cfg.fair
	if fair and body.cfg.sea and now >= (body.dazeReady or 0) then
		-- (Lane B, after polish pass 44) a Diver stalls in the water on a hit: it reads dazed (the stun's reel and ring)
		body.dazedUntil = now + freeze + fair.stagger
		body.dazeReady = now + fair.staggerEvery
	end
	if squash and squash > 0 then
		-- hit feel (EL 839): it squashes down on the blow and springs back (after the freeze)
		body.squash, body.squashAt = squash, now + freeze
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if freeze > 0 then
		body.freezeUntil = now + freeze
		body.freezePos = body.pos
	end
	body.flinchAt = now + freeze
	body.flinchDir = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	body.flinchStuds = if heavy then W.flinchHeavy else W.flinchStuds
	body.flinchTilt = if heavy then W.flinchTilt * 2 else W.flinchTilt
	-- the hit react on the joints (NpcAnim): a heavy hit always shows; a light one never cuts an attack
	local playing = body.actClip
	local busy = playing ~= nil
		and playing ~= NpcAnim.robotClip(body.cfg.ai, "hit", body.who)
		and playing ~= NpcAnim.robotClip(body.cfg.ai, "hitHeavy", body.who)
		and now - body.actAt < (NpcAnim.CLIPS[playing] :: any).dur
	if heavy or not busy then
		body.actClip = NpcAnim.robotClip(body.cfg.ai, if heavy then "hitHeavy" else "hit", body.who)
		body.actAt = now + freeze
		body.actSpan = nil
	end
end

-- An attack event's clip on robot `id` (pt-anims, Shared.NpcAnim): "swing", "shot", "hook", "slam", "lob",
-- "rally", "pull" or "mend", by the robot's AI kind
function EnemyRenderer.act(id: number, event: string)
	local body = live[id]
	if not body or disguised(body) then
		return
	end
	local clip = NpcAnim.robotClip(body.cfg.ai, event, body.who)
	if clip then
		body.actClip = clip
		body.actAt = os.clock()
		body.actSpan = nil
	end
end

-- (gaps129) An enemy hero's mobility move (CombatClient, Shared.DuelMoves): its travel clip ("travel_leap", ...)
-- held over the whole move, `span` s, with no walk cycle under it; nil ends it (it landed)
function EnemyRenderer.travel(id: number, event: string?, span: number)
	local body = live[id]
	if not body or disguised(body) then
		return
	end
	if not event then
		if body.actSpan then
			body.actClip, body.actSpan = nil, nil
		end
		return
	end
	local clip = NpcAnim.robotClip(body.cfg.ai, event, body.who)
	if clip then
		body.actClip = clip
		body.actAt = os.clock()
		body.actSpan = math.max(0.2, span)
	end
end

-- Hit feel (EL 839, Config.Combat.feel.land): a thrown robot's landing reaction from the server (EnemySim "react"):
-- "splat" (flat against the wall that stopped it, sliding down it), "bounce" (a flip off the ground), "slide" (on its
-- back skidding along the ground) or "down" (lying knocked down, then getting up). dir: the way it was thrown
local REACT_TIME = { splat = 0.8, bounce = 0.35, slide = 0.4 }
local GET_UP = 0.35
local function reactTime(kind: string): number
	if kind == "rise" then
		return CripplePose.RISE
	end
	if kind == "down" then
		return Config.Combat.feel.land.down.time + GET_UP
	end
	return REACT_TIME[kind] or 0.4
end
function EnemyRenderer.react(id: number, kind: string, dir: Vector3)
	local body = live[id]
	if not body or disguised(body) or body.creature or body.cfg.ai == "flyer" then
		return
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	body.reactKind, body.reactAt = kind, os.clock()
	body.reactDir = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	if kind == "splat" or kind == "down" then
		body.squash, body.squashAt = Config.Combat.feel.classes.heavy.squash, os.clock()
	end
end

-- The robot's own pieces burst off on its defeat (EL 839, Config.Combat.feel.finisher.parts by preset): its head,
-- arms and chest plates fly away from the blow (machines only: metal pieces, never anything else), inside the
-- debris budget; nothing for a creature
local PIECE_ORDER = {
	"Head",
	"LeftUpperArm",
	"RightUpperArm",
	"UpperTorso",
	"LeftLowerArm",
	"RightLowerArm",
	"LeftUpperLeg",
	"RightUpperLeg",
}
local KEEP_CHILD = { SpecialMesh = true, Decal = true, Texture = true, SurfaceAppearance = true }
local function pieces(body: Body, dir: Vector3)
	if body.creature or not body.rig then
		return
	end
	local F = Config.Combat.feel
	local want = HitFeel.parts(F, QualityController.name, 8)
	local n = DebrisBudget.lease(want, 1.6)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zero
	local made = 0
	for _, name in PIECE_ORDER do
		if made >= n then
			break
		end
		local src = body.rig.parts[name]
		if src and src:IsA("BasePart") and src.Transparency < 1 and src.LocalTransparencyModifier < 1 then
			made += 1
			local p = MeshFix.clone(src)
			for _, c in p:GetChildren() do
				if not KEEP_CHILD[c.ClassName] then
					c:Destroy()
				end
			end
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.CFrame = src.CFrame
			p.AssemblyLinearVelocity = (
				flat * (0.8 + math.random() * 0.6)
				+ Vector3.new(
					(math.random() - 0.5) * 0.9,
					0.9 + math.random() * 0.6,
					(math.random() - 0.5) * 0.9
				)
			) * 34
			p.AssemblyAngularVelocity = Vector3.new(
				math.random() - 0.5,
				math.random() - 0.5,
				math.random() - 0.5
			) * 18
			p.Parent = folder
			task.delay(1.6, function()
				p:Destroy()
			end)
		end
	end
	if made < n then
		DebrisBudget.give(n - made)
	end
end

-- A plain strike's tell (EL 839, Config.Enemies.melee.tell): its wind-up pose for `t` s and, when `glint` (the blow is
-- coming at you), a white glint at its eyes so you can read it and dodge
function EnemyRenderer.tell(id: number, t: number, glint: boolean)
	local body = live[id]
	if not body or disguised(body) then
		return
	end
	body.tellUntil = os.clock() + t
	local head = body.rig and body.rig.parts.Head
	if not glint or not head or DebrisBudget.lease(1, t) < 1 then
		return
	end
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(232, 225, 201)
	p.Size = Vector3.one * 0.4
	p.CFrame = head.CFrame * CFrame.new(0, 0.1, -head.Size.Z * 0.55)
	p.Parent = folder
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.one * 1.6,
		Transparency = 1,
	}):Play()
	task.delay(t, function()
		p:Destroy()
	end)
end

-- A melee swing pose (Sneak stab, Sentinel sweep) for 0.3 s
function EnemyRenderer.swing(id: number, event: string?)
	local body = live[id]
	if body then
		body.swingUntil = os.clock() + 0.3
	end
	EnemyRenderer.act(id, event or "swing")
end

-- Remove at once (death); returns the last drawn position, the body colour for the burst and whether it was
-- a cartoon creature (lore step 11, chain 4: it bursts into light, never into metal parts)
function EnemyRenderer.kill(id: number, dir: Vector3?): (Vector3?, Color3?, boolean)
	deadAt[id] = os.clock() -- (polish pass 4) a late packet from before the defeat never brings it back
	local body = live[id]
	if not body then
		return nil, nil, false
	end
	live[id] = nil
	eachDirty()
	if dir and body.model.Parent then
		pieces(body, dir) -- (EL 839) its own pieces fly off along the blow
	end
	local pos = body.pos
	local color = body.metal
	local creature = body.creature
	release(body)
	for _, snap in snapshots do
		snap.rows[id] = nil
	end
	return pos, color, creature
end

-- The killing blow throws the robot (2026-11-23, nate: "I want to FEEL like a superhero"; Config.Fx.robots.fling):
-- your own kill launches the body along a long arc away from you, tumbling, and it bursts where it comes down
-- (onDone gets that spot). Not for creatures (they burst into light), not on the low preset, at most `max` at once;
-- false: nothing was flung (the caller bursts it at once, as before).
local flung: { { body: Body, t: number, from: CFrame, vel: Vector3, spin: Vector3, onDone: (Vector3, Color3?) -> () } } =
	{}
EnemyRenderer.timeScale = 1 -- (FinisherFx's slow-mo: a flung body slows with it)
function EnemyRenderer.fling(id: number, dir: Vector3, onDone: (Vector3, Color3?) -> ()): boolean
	local FL = Config.Fx.robots.fling
	local body = live[id]
	if not FL or not body or body.creature or QualityController.name == "low" or #flung >= FL.max then
		return false
	end
	local root = body.rig and body.rig.root
	if not root then
		return false
	end
	live[id] = nil
	eachDirty()
	deadAt[id] = os.clock() -- (polish pass 4) a late packet never brings it back
	body.goneAt = nil
	for _, snap in snapshots do
		snap.rows[id] = nil
	end
	if body.loco then
		NpcLoco.stop(body.loco)
		NpcRig.overDone(body.rig)
	end
	body.bar.Enabled = false
	local flat = Vector3.new(dir.X, 0, dir.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local r = math.random()
	table.insert(flung, {
		body = body,
		t = 0,
		from = root.CFrame,
		vel = flat * (FL.out[1] + (FL.out[2] - FL.out[1]) * r) + Vector3.new(0, FL.up, 0),
		spin = Vector3.new(FL.spin * (0.6 + r), FL.spin * (r - 0.5), FL.spin * 0.4 * (0.5 - r)),
		onDone = onDone,
	})
	return true
end

-- (polish pass 4) the arc stops on what it meets: before, a flung robot flew on through walls and sank 6 studs into
-- the street before it burst (a body half under the floor); now it bursts on the wall or the ground it hits
local flingRay = RaycastParams.new()
flingRay.FilterType = Enum.RaycastFilterType.Exclude
flingRay.IgnoreWater = true
local function flingSkip(): { Instance }
	local skip: { Instance } = { folder }
	for _, name in { "Fx", "MoveFx", "AbilityParts", "WorldFx" } do
		local inst = Workspace:FindFirstChild(name)
		if inst then
			table.insert(skip, inst)
		end
	end
	for _, pl in game:GetService("Players"):GetPlayers() do
		if pl.Character then
			table.insert(skip, pl.Character)
		end
	end
	return skip
end
local function stepFlung(dt: number)
	if #flung == 0 then
		return
	end
	local FL = Config.Fx.robots.fling
	flingRay.FilterDescendantsInstances = flingSkip()
	for i = #flung, 1, -1 do
		local f = flung[i]
		local t0 = f.t
		f.t += dt * EnemyRenderer.timeScale
		local t = f.t
		local root = f.body.rig.root
		local function at(u: number): Vector3
			return f.from.Position + f.vel * u + Vector3.new(0, -0.5 * FL.gravity * u * u, 0)
		end
		local p = at(t)
		local stop = false
		local prev = at(t0)
		local step = p - prev
		if t0 > 0.05 and step.Magnitude > 1e-3 then
			-- the body's middle reaches a surface half its height early (its feet or back touch first)
			local lead = step.Unit * (f.body.layout.height * 0.35)
			local hit = Workspace:Raycast(prev, step + lead, flingRay)
			if hit then
				p = hit.Position + hit.Normal * (f.body.layout.height * 0.3)
				stop = true
			end
		end
		root.CFrame = CFrame.new(p)
			* f.from.Rotation
			* CFrame.Angles(f.spin.X * t, f.spin.Y * t, f.spin.Z * t)
		if FlopFx.allow((p - Workspace.CurrentCamera.CFrame.Position).Magnitude) then
			local flop = f.body.flop or FlopFx.new()
			f.body.flop = flop
			FlopFx.step(flop, root.CFrame, dt * EnemyRenderer.timeScale)
			FlopFx.write(flop, function(joint: string, cf: CFrame)
				NpcRig.turn(f.body.rig, joint, cf)
			end)
		end
		if stop or t >= FL.life or (t > 0.25 and p.Y < f.from.Position.Y - 6) then
			table.remove(flung, i)
			local metal = f.body.metal
			pieces(f.body, f.vel) -- (EL 839) it bursts into its own pieces where it comes down
			release(f.body)
			f.onDone(p, metal)
		end
	end
end

-- (polish pass 4, 2026-11-23; nate: mission bosses "felt flat") a mini boss's or famous fake's defeat is a moment, not
-- a grunt's: it is never thrown across the street. It sinks to its knees where it stands, topples over away from the
-- blow and lies a beat (Config.Fx.robots.topple), then bursts into its pieces (light for a creature). Not for fliers
-- (they keep the throw or the burst); false: nothing was done (the caller bursts it at once, as before).
local toppling: {
	{
		body: Body,
		t: number,
		from: CFrame,
		axis: Vector3,
		dir: Vector3,
		onDone: (Vector3, Color3?, boolean) -> (),
	}
} =
	{}
function EnemyRenderer.topple(id: number, dir: Vector3, onDone: (Vector3, Color3?, boolean) -> ()): boolean
	local TP = Config.Fx.robots.topple
	local body = live[id]
	deadAt[id] = os.clock()
	if not TP or not body or body.cfg.ai == "flyer" or not (body.rig and body.rig.root) then
		return false
	end
	live[id] = nil
	eachDirty()
	body.goneAt = nil
	for _, snap in snapshots do
		snap.rows[id] = nil
	end
	if body.loco then
		NpcLoco.stop(body.loco)
		NpcRig.overDone(body.rig)
	end
	body.bar.Enabled = false
	if body.plate then
		body.plate.Enabled = false
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(math.sin(body.yaw), 0, math.cos(body.yaw)) -- backward when nobody's blow says which way
	table.insert(toppling, {
		body = body,
		t = 0,
		from = body.rig.root.CFrame,
		axis = Vector3.yAxis:Cross(flat).Unit,
		dir = flat,
		onDone = onDone,
	})
	return true
end

local function stepTopple(dt: number)
	if #toppling == 0 then
		return
	end
	local TP = Config.Fx.robots.topple
	for i = #toppling, 1, -1 do
		local f = toppling[i]
		f.t += dt * EnemyRenderer.timeScale
		local h = f.body.layout.height
		local k = math.clamp(f.t / TP.kneel, 0, 1)
		k = k * k * (3 - 2 * k)
		local g = math.clamp((f.t - TP.kneel) / TP.fall, 0, 1)
		g = g * g -- it goes over slowly, then slams down
		local sink = h * (TP.sink * k + TP.lie * g)
		local cf = CFrame.new(f.from.Position - Vector3.new(0, sink, 0))
			* CFrame.fromAxisAngle(f.axis, math.rad(88) * g)
			* f.from.Rotation
		f.body.rig.root.CFrame = cf
		if f.t >= TP.kneel + TP.fall + TP.hold then
			table.remove(toppling, i)
			local metal, creature = f.body.metal, f.body.creature
			pieces(f.body, f.dir + Vector3.new(0, 0.5, 0))
			release(f.body)
			f.onDone(cf.Position, metal, creature)
		end
	end
end

-- A cartoon creature's defeat (nate's rule: creatures burst into light, never blood): a bright flash and a
-- swirl of glowing motes in its light colour that drift up and fade, inside the debris budget, and one seed
-- of light left on the ground for a moment (the Bramblebeast shrinks back into a seed)
function EnemyRenderer.lightBurst(pos: Vector3, color: Color3?)
	local c = color or Color3.fromRGB(227, 202, 132)
	local function mote(size: number, cf: CFrame, shape: Enum.PartType): Part
		local p = Instance.new("Part")
		p.Shape = shape
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = c
		p.Size = Vector3.one * size
		p.CFrame = cf
		p.Parent = folder
		return p
	end
	local flash = mote(4, CFrame.new(pos), Enum.PartType.Ball)
	flash.Transparency = 0.2
	TweenService:Create(flash, TweenInfo.new(0.45), { Size = Vector3.one * 16, Transparency = 1 }):Play()
	task.delay(0.5, function()
		flash:Destroy()
	end)
	local n = DebrisBudget.lease(14, 1.6)
	for k = 1, n do
		local a = (k / math.max(n, 1)) * math.pi * 2
		local r = 2 + math.random() * 3
		local p = mote(
			0.5 + math.random() * 0.6,
			CFrame.new(pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)),
			Enum.PartType.Ball
		)
		local rise = Vector3.new(
			math.cos(a) * (4 + math.random() * 4),
			8 + math.random() * 8,
			math.sin(a) * (4 + math.random() * 4)
		)
		TweenService:Create(
			p,
			TweenInfo.new(1.2 + math.random() * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = p.CFrame + rise, Transparency = 1, Size = Vector3.one * 0.1 }
		):Play()
		task.delay(1.6, function()
			p:Destroy()
		end)
	end
	local ground = Workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -40, 0))
	local seedAt = if ground then ground.Position + Vector3.new(0, 0.6, 0) else pos
	local seed = mote(1.2, CFrame.new(seedAt), Enum.PartType.Ball)
	TweenService
		:Create(
			seed,
			TweenInfo.new(2.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Transparency = 1 }
		)
		:Play()
	task.delay(2.6, function()
		seed:Destroy()
	end)
end

-- Switch the look every robot wears ("auto", "roblox", "shell", "plain"; the Dev panel compares them):
-- every drawn and pooled body is rebuilt in the new look on the next frame. Returns the style.
function EnemyRenderer.setStyle(s: string): string
	style = s
	for id, body in live do
		body.model:Destroy()
		live[id] = nil
		eachDirty()
	end
	for _, list in pool do
		for _, body in list do
			body.model:Destroy()
		end
	end
	table.clear(pool)
	return style
end

-- A drawn robot's health fraction (0 to 1, from Enemy.Delta), nil when it is not drawn (FakeBossHud's bar)
function EnemyRenderer.healthOf(id: number): number?
	local body = live[id]
	return body and body.health
end

function EnemyRenderer.position(id: number): Vector3?
	local body = live[id]
	return body and body.pos
end

-- A live robot's metal tint (its chips on a big hit), nil for creatures or a gone body
function EnemyRenderer.metalOf(id: number): Color3?
	local body = live[id]
	return if body and not body.creature then body.metal else nil
end

-- A famous fake's or an evil twin's power path (its attacks take that path's look), else nil; and, for a twin,
-- the player it copies (their effect tint)
function EnemyRenderer.pathOf(id: number): (string?, number?)
	local body = live[id]
	if body then
		return body.path, body.userId
	end
	local ident = idents[id]
	return if ident then ident.path else nil, if ident then ident.userId else nil
end

-- Where a drawn robot faces (flat), or nil
function EnemyRenderer.facing(id: number): Vector3?
	local body = live[id]
	return body and Vector3.new(-math.sin(body.yaw), 0, -math.cos(body.yaw))
end

-- Where one of a drawn robot's pieces is now (the rifle tip, the hook launcher's claw, a hand), or nil
function EnemyRenderer.point(id: number, piece: string): Vector3?
	local body = live[id]
	local p = body and body.byName[piece]
	return p and p.Position
end

-- Drawn enemies for aiming and the target hint; cloaked Sneak Bots and disguised Mimics are left out of
-- auto-aim
-- Draw only the robots this says yes to (the prologue's quiet world: only its own story's robots; nil: all)
EnemyRenderer.only = nil :: ((id: number) -> boolean)?

function EnemyRenderer.each(): { [number]: Vector3 }
	if eachFrame == frame then
		return eachList
	end
	eachFrame = frame
	table.clear(eachList) -- (a new frame: nobody is looping over the last one)
	for id, body in live do
		if bit32.band(body.flags, BITS.cloak) == 0 and not disguised(body) then
			eachList[id] = body.pos
		end
	end
	return eachList
end

-- A drawn robot's position for the lock-on (nil: not drawn, cloaked or still disguised), no table made
function EnemyRenderer.lockable(id: number): Vector3?
	local body = live[id]
	if body and bit32.band(body.flags, BITS.cloak) == 0 and not disguised(body) then
		return body.pos
	end
	return nil
end

-- A drawn robot's row in Config.Enemies (the grab-a-robot prompt checks ThrowMath.canHoldRobot), or nil
function EnemyRenderer.cfgOf(id: number): any
	local body = live[id]
	return body and body.cfg
end

function EnemyRenderer.flags(id: number): number
	local body = live[id]
	return if body then body.flags else 0
end

-- The second flags byte (EnemySim.EXTRA) of a drawn robot, 0 when it is not drawn
function EnemyRenderer.extra(id: number): number
	local body = live[id]
	return if body then body.extra else 0
end

-- the limbs it has lost (LimbRules bits; 0: whole or not drawn)
function EnemyRenderer.limbsOf(id: number): number
	local body = live[id]
	return if body then body.limbs or 0 else 0
end

-- A drawn robot's state on the wire (EnemySim: 1 Patrol, 2 Chase, 3 Attack, 4 Flee, 5 Dead), 0 when not drawn
-- (stealth, 2026-11-21: StealthClient offers a takedown only on an unaware one)
function EnemyRenderer.stateOf(id: number): number
	local body = live[id]
	return if body and body.state then body.state else 0
end

-- The model a drawn robot's head is in, for the "?" and "!" over it (StealthFx), or nil
function EnemyRenderer.headOf(id: number): BasePart?
	local body = live[id]
	return body and (body.byName.Head or body.model.PrimaryPart)
end

-- (polish pass 6, perf) a dropped snapshot's table, map and rows are used again for the next packet (each packet made
-- a snapshot, a map and up to 65 row tables: 660 tables a second for the collector on a phone)
local spareRows: { any } = {}
local spareSnap: { t: number, rows: { [number]: any } }? = nil
local function onDelta(b: buffer)
	if buffer.len(b) < 4 then
		return
	end
	local head = buffer.readu32(b, 0)
	if head <= lastSeq and lastSeq - head < 1000 then
		return -- old or duplicate packet
	end
	local snap = spareSnap or { t = 0, rows = {} }
	spareSnap = nil
	local seq, t = EnemyBuffer.decodeInto(b, snap.rows, spareRows)
	lastSeq = seq
	snap.t = t
	table.insert(snapshots, snap)
	while #snapshots > 4 do
		local old = table.remove(snapshots, 1) :: any
		for _, r in old.rows do
			table.insert(spareRows, r)
		end
		table.clear(old.rows)
		spareSnap = old
	end
end

local function lerpAngle(a: number, b: number, t: number): number
	local d = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + d * t
end

-- A robot that walks with Roblox's own animations now (NpcLoco): on its feet, not a flyer or a sentry, not
-- tumbling, lunging or coiled for a lunge (those keep their code poses)
local function onFoot(body: Body): boolean
	local ai = body.cfg.ai
	if ai == "flyer" or ai == "sentry" then
		return false
	end
	local flags = body.flags
	if bit32.band(flags, BITS.lifted) ~= 0 then
		return false
	end
	if body.gait == "crawl" or body.gait == "hop" then
		return false -- (2026-12-25) dragging itself or hopping: no walk cycle for that
	end
	if body.reactKind then
		return false -- (polish pass 4) splatted, skidding on its back or knocked flat: no walk cycle under it
	end
	if body.actSpan and os.clock() - body.actAt < body.actSpan then
		return false -- (gaps129) an enemy hero on a move (a leap, a swing, a wall run): its clip, no walk under it
	end
	local sneak = ai == "sneak"
	if (sneak or body.cfg.body.small == true) and bit32.band(body.extra, EXTRA.lunge) ~= 0 then
		return false
	end
	return not (sneak and bit32.band(flags, BITS.windup) ~= 0)
end

-- Pose one robot: its root goes on the BulkMoveTo lists; its R15 joints turn when `joints` is true (near
-- robots every frame, far ones every few frames). `animated`: Roblox's walk plays on it (NpcLoco), so only
-- the poses that differ from a plain walk are written, over the Animator, every frame.
-- The NpcAnim layer over a robot's pose (pt-anims): an attack's or a hit's one-shot, the stagger while
-- stunned, or its kind's wind-up while the windup flag is up, blended over what the code (or Roblox's walk)
-- set this frame. Legs only while it stands (a walking robot keeps its stride). When the clips stop, the
-- joints only they move go back to rest.
local NPC_LEGS = {
	LeftHip = true,
	RightHip = true,
	LeftKnee = true,
	RightKnee = true,
	LeftAnkle = true,
	RightAnkle = true,
}
local NPC_OWN = { Neck = true, LeftWrist = true, RightWrist = true } -- joints the code pose never writes
local npcScratch: { [string]: { number } } = {}
local crippleScratch: { [string]: { number } } = {}
local RADS = math.rad
local function npcLayer(
	body: Body,
	put: (any, string, CFrame) -> (),
	animated: boolean,
	clip: string?,
	t: number,
	w: number,
	legs: boolean
)
	local rig = body.rig
	if not clip or w <= 0 then
		if next(body.npcTouched) then
			for joint in body.npcTouched do
				if animated then
					NpcRig.over(rig, joint, NpcRig.animBase(rig, joint))
				elseif NPC_OWN[joint] then
					NpcRig.turn(rig, joint, CFrame.identity)
				end
			end
			table.clear(body.npcTouched)
		end
		return
	end
	local pose = NpcAnim.sample(clip, t, npcScratch)
	for joint, a in pose do
		local m = rig.motors[joint]
		if m and (legs or not NPC_LEGS[joint]) then
			local base = if animated then NpcRig.animBase(rig, joint) else m.Transform
			put(rig, joint, base:Lerp(CFrame.Angles(RADS(a[1]), RADS(a[2]), RADS(a[3])), w))
			body.npcTouched[joint] = true
		end
	end
end

local function pose(
	body: Body,
	id: number,
	now: number,
	dt: number,
	roots: { BasePart },
	cframes: { CFrame },
	joints: boolean,
	animated: boolean
)
	local L = body.layout
	local rig = body.rig
	local cfg = body.cfg
	local flags = drawnFlags(body, now)
	local flyer = cfg.ai == "flyer"
	local lifted = bit32.band(flags, BITS.lifted) ~= 0
	local stunned = bit32.band(flags, BITS.stun) ~= 0
	-- (EL 839) a plain strike's tell holds its wind-up pose too
	local windup = bit32.band(flags, BITS.windup) ~= 0 or now < (body.tellUntil or 0)
	local attacking = body.state == ATTACK
	local swinging = now < body.swingUntil
	local speed = body.speed
	local look = cfg.body
	local extra = body.extra
	local small = look.small == true
	local sneak = cfg.ai == "sneak"
	-- a Swarmer's lunge, or a Sneak Bot's (WP6); a Sneak Bot's wind-up is a low coil, arms swept back
	local lunging = (small or sneak) and bit32.band(extra, EXTRA.lunge) ~= 0
	local coiled = sneak and windup and not lunging
	-- the code walk's stride keeps pace with the ground (LocoMath.phaseRate; before, the feet skated at about
	-- 40% of the speed); a Swarmer's short legs patter faster, and it runs crouched, leaning into it
	local legLen = L.ground - L.hip
	local swingMax = math.clamp(speed / 20, 0, 1) * math.rad(if small then 55 else 40)
	body.phase += dt * LocoMath.phaseRate(math.clamp(speed, 0, 40), legLen, swingMax)
	local lean = if small then math.clamp(speed / 25, 0, 1) else 0
	-- e.y is the body centre for ground robots (the soles half its height below) and the hips for flyers
	local root = CFrame.new(body.pos) * CFrame.Angles(0, body.yaw, 0)
	if flyer then
		-- (gaps129) a flyer leans into its flight with its speed (Config.Move.flight.pitchMax at its boost), so a fast
		-- flying enemy hero reads as flying, not sliding
		local F = Config.Move.flight
		local tilt = if cfg.fake
			then 12 + math.clamp((speed - 12) / math.max(1, F.boost), 0, 1) * (F.pitchMax - 12) * 0.7
			else 12
		root *= CFrame.new(0, math.sin(now * 3 + id) * 0.35, 0) * CFrame.Angles(math.rad(-tilt), 0, 0)
	end
	-- (gaps129) an enemy hero's wall run: laid back off the face while it climbs, so its feet run up the wall
	if body.actSpan and body.actClip == "twinWallRun" then
		local vy = if dt > 0 then (body.pos.Y - (body.lastPY or body.pos.Y)) / dt else 0
		local want = if vy > 8 then 1 else 0
		body.wallLean = (body.wallLean or 0) + (want - (body.wallLean or 0)) * math.min(1, dt * 10)
		if (body.wallLean or 0) > 0.01 then
			root *= CFrame.Angles(math.rad(65 * (body.wallLean :: number)), 0, 0)
		end
	elseif body.wallLean then
		body.wallLean = nil
	end
	body.lastPY = body.pos.Y
	if lunging then
		root *= CFrame.Angles(math.rad(if small then -55 else -38), 0, 0) -- a lunge: flat out, reaching
	elseif coiled then
		root *= CFrame.new(0, -L.height * 0.12, 0) -- sunk low on bent knees, ready to spring
	elseif lean > 0 then
		root *= CFrame.Angles(math.rad(-16 * lean), 0, 0)
	end
	-- a hit's recoil (EnemyRenderer.impact): a jolt away from the hit that springs back, rocking the top back
	local W = Config.Combat.weight
	local ft = (now - body.flinchAt) / W.flinch
	if ft >= 0 and ft < 1 then
		local k = math.sin(ft * math.pi) * (1 - ft * 0.5)
		local d = body.flinchDir
		local axis = Vector3.yAxis:Cross(d)
		root = CFrame.new(root.Position + d * body.flinchStuds * k)
			* CFrame.fromAxisAngle(
				if axis.Magnitude > 1e-3 then axis.Unit else Vector3.xAxis,
				math.rad(body.flinchTilt * k)
			)
			* root.Rotation
	end
	-- hit feel (EL 839, Config.Combat.feel): the squash on a hit (it dips into the blow and springs back), the limp of a
	-- badly hurt robot, and a landing reaction's pose (splat, bounce, slide, knocked down) over the tumble
	local HF = Config.Combat.feel
	if body.squash and body.squashAt then
		local st = (now - body.squashAt) / 0.18
		if st >= 1 then
			body.squash = nil
		elseif st >= 0 then
			root *= CFrame.new(0, -L.height * body.squash * 0.3 * math.sin(st * math.pi) * (1 - st * 0.4), 0)
		end
	end
	local _, limp = HitFeel.wear(HF, body.health, true)
	if limp > 0 and not flyer and speed > 2 then
		local b = math.sin(body.phase)
		root *= CFrame.new(0, -math.max(0, b) * HF.wear.dip * limp * L.height * 0.2, 0) * CFrame.Angles(
			0,
			0,
			math.rad(7 * limp * b)
		)
	end
	local react = body.reactKind
	local rt = if react then now - (body.reactAt or now) else 0
	if react and (rt >= reactTime(react) or flyer) then
		body.reactKind = nil
		react = nil
	end
	-- held by a hero (fix-carry): drawn in the carrier's hands, not tumbling (heldAt, set by ThrowClient; placed
	-- again after physics by placeHeld so it never trails the hands)
	local held = EnemyRenderer.heldAt and EnemyRenderer.heldAt(id, L.height)
	if held then
		root = held
		react = nil
	elseif react then
		-- facing back the way the blow came, so it lands on its back, its back against the wall
		local d = body.reactDir or Vector3.new(0, 0, -1)
		local base = CFrame.lookAt(body.pos, body.pos - d)
		if react == "splat" then
			local k = math.clamp(rt / 0.08, 0, 1)
			local down = math.clamp((rt - 0.25) / 0.55, 0, 1)
			down = down * down * (3 - 2 * down)
			root = base * CFrame.new(0, -L.height * 0.35 * down, 0) * CFrame.Angles(math.rad(12 * k), 0, 0)
		elseif react == "bounce" then
			root = base * CFrame.Angles(math.pi * 2 * math.clamp(rt / reactTime(react), 0, 1), 0, 0)
		else
			local total = reactTime(react)
			local fall = math.clamp(rt / 0.15, 0, 1)
			local up = if react == "down" then math.clamp((rt - (total - GET_UP)) / GET_UP, 0, 1) else 0
			if react == "rise" then
				fall, up = 1, math.clamp(rt / total, 0, 1) -- (2026-12-25) pushing itself back up
			end
			local lie = fall * (1 - up * up * (3 - 2 * up))
			root = base * CFrame.new(0, -L.height * 0.4 * lie, 0) * CFrame.Angles(math.rad(85 * lie), 0, 0)
		end
	elseif lifted then
		root *= CFrame.Angles(math.rad((now * 540) % 360), 0, math.rad(25)) -- tumble
	elseif body.gait then
		-- (2026-12-25) torn, and still coming: crawling, hopping, reeling blind (Shared.CripplePose)
		local dy, pitch, roll = CripplePose.body(body.gait, body.phase, now + id * 0.61, L.height)
		root *= CFrame.new(0, dy, 0) * CFrame.Angles(math.rad(pitch), 0, math.rad(roll))
		if stunned then
			root *= CFrame.Angles(0, math.sin(now * 3 + id) * math.rad(20), 0)
		end
	elseif stunned then
		-- dazed: it reels round on its feet (EL 839: the stun spin) as well as the wobble
		root *= CFrame.Angles(0, math.sin(now * 3 + id) * math.rad(25), math.rad(math.sin(now * 14) * 10))
	end
	local up = if flyer and not held then L.hip else L.ground - L.height * 0.5
	table.insert(roots, rig.root)
	table.insert(cframes, root * CFrame.new(0, up, 0))
	-- (2026-12-25) thrown, tumbling or in someone's hands: its limbs flop, the nearest few by the preset
	local loose = (lifted or held ~= nil or react == "splat" or react == "slide")
		and not body.creature
		and FlopFx.allow((body.pos - Workspace.CurrentCamera.CFrame.Position).Magnitude)
	if loose then
		local flop = body.flop or FlopFx.new()
		body.flop = flop
		FlopFx.step(flop, root, dt, react ~= nil)
		FlopFx.write(flop, function(joint: string, cf: CFrame)
			NpcRig.turn(rig, joint, cf)
		end)
		return
	elseif body.flop then
		body.flop = nil
		NpcRig.rest(rig) -- (the joints no walk or clip writes go back to where they belong)
	end
	if not joints then
		return
	end
	-- (polish pass 4) a thrown robot's landing pose (splat, slide, knocked down) keeps its legs still: before, the
	-- skid's speed ran its legs as if it walked on its back
	local swingA = if flyer or lifted or react then 0 else swingMax
	local s = math.sin(body.phase)
	-- over Roblox's walk every changed joint is written each frame (the Animator rewrites the ones it plays)
	local put = if animated then NpcRig.over else NpcRig.turn
	local waist: CFrame? = nil
	if coiled then
		waist = CFrame.Angles(math.rad(-38), 0, 0) -- coiled over its knees, head down toward its hero
	elseif sneak and not attacking then
		waist = CFrame.Angles(math.rad(-18), 0, 0) -- crouched creep
	elseif small and not lunging then
		waist = CFrame.Angles(math.rad(-10 - 14 * lean), 0, 0) -- a Swarmer's crouched scuttle
	elseif look.riot and body.riotUp then
		waist = CFrame.Angles(math.rad(-8), 0, 0) -- braced behind the shield
	end
	if animated then
		if waist then
			NpcRig.over(rig, "Waist", NpcRig.animBase(rig, "Waist") * waist) -- a lean on top of the walk's own
		end
	else
		NpcRig.turn(rig, "Waist", waist or CFrame.identity)
	end
	put(rig, "Jaw", CFrame.new(0, if attacking or windup then -L.parts.Head.size[2] * 0.06 else 0, 0))
	-- the cape sways with speed
	put(
		rig,
		"Cape",
		CFrame.Angles(math.rad(8 + math.clamp(speed, 0, 20) * 1.6 + math.sin(now * 2.2 + id) * 3), 0, 0)
	)
	if stunned then
		put(rig, "Stun", CFrame.Angles(0, now * math.rad(HF.wear.spin), 0))
	end
	local aiming = look.rifle and (attacking or bit32.band(extra, EXTRA.aim) ~= 0)
	local mending = look.medpack and bit32.band(extra, EXTRA.mend) ~= 0
	local launching = look.hookArm and (attacking or bit32.band(extra, EXTRA.hooked) ~= 0)
	for _, side in SIDES do
		local name, sign = side[1], side[3]
		-- arms: aiming forward when attacking, raised overhead on a windup; elbows bend forward. yawA swings a
		-- forward arm in toward the middle (both hands on a rifle)
		local upperA, elbowA, yawA = -s * sign * swingA * 0.8, math.rad(15), 0
		local held = true -- an arm pose of its own (false: the plain walk swing, Roblox's walk when animated)
		if look.riot and body.riotUp and sign < 0 then
			upperA, elbowA = math.rad(75), math.rad(15) -- the shield arm held out in front
		elseif look.rifle and not lifted then
			-- the rifle in both hands: shouldered and level while it aims, held low across the body otherwise
			if aiming then
				upperA, elbowA = math.rad(if sign > 0 then 90 else 85), math.rad(if sign > 0 then 0 else 15)
			else
				upperA, elbowA = math.rad(if sign > 0 then 25 else 35), math.rad(if sign > 0 then 65 else 60)
			end
			yawA = if sign < 0 then math.rad(-30) else math.rad(8)
		elseif react and react ~= "bounce" then
			upperA, elbowA = math.rad(165), math.rad(25) -- (EL 839) arms flung up: splatted, skidding or flat out
		elseif lunging then
			upperA, elbowA = math.rad(150), math.rad(10) -- reaching out ahead
		elseif coiled then
			upperA, elbowA = math.rad(-55), math.rad(35) -- blades swept back for the spring
		elseif windup then
			upperA, elbowA = math.rad(160), math.rad(20)
		elseif swinging then
			upperA, elbowA = math.rad(if sign > 0 then -95 else 30), 0
		elseif sign > 0 and (launching or mending) then
			upperA, elbowA = math.rad(if mending then 80 else 90), 0 -- the hook launcher aimed, or the repair hand out
		elseif attacking and (flyer or cfg.ai == "thief" or cfg.ai == "sentry") and sign > 0 then
			upperA, elbowA = math.rad(90), 0 -- gun arm up
		elseif flyer then
			upperA, elbowA = math.rad(-20), math.rad(25)
		elseif small then
			upperA, elbowA = math.rad(-35) - s * sign * swingA * 0.5, math.rad(40) -- arms swept back as it runs
		else
			held = false
		end
		if held or not animated then
			put(
				rig,
				name .. "Shoulder",
				if yawA ~= 0
					then CFrame.Angles(0, yawA, 0) * CFrame.Angles(upperA, 0, 0)
					else CFrame.Angles(upperA, 0, 0)
			)
			put(rig, name .. "Elbow", CFrame.Angles(elbowA, 0, 0))
		end
		if animated then
			-- the legs are Roblox's walk; a Swarmer runs crouched on top of it
			if small then
				NpcRig.over(
					rig,
					name .. "Hip",
					NpcRig.animBase(rig, name .. "Hip") * CFrame.Angles(math.rad(20), 0, 0)
				)
				NpcRig.over(
					rig,
					name .. "Knee",
					NpcRig.animBase(rig, name .. "Knee") * CFrame.Angles(math.rad(-25), 0, 0)
				)
			end
			continue
		end
		-- legs: knees bend back (a limping robot drags its right leg: EL 839)
		local thighA = s * sign * swingA * (if sign > 0 then 1 - limp else 1)
		local kneeA = math.max(0, -math.cos(body.phase) * sign) * swingA
		if flyer then
			thighA, kneeA = math.rad(-10), math.rad(35)
		elseif cfg.ai == "sentry" then
			thighA, kneeA = math.rad(-20 * sign), math.rad(20)
		elseif lunging then
			thighA, kneeA = math.rad(-35 + 10 * sign), math.rad(15) -- legs stretched out behind
		elseif coiled then
			thighA, kneeA = math.rad(50 + 12 * sign), math.rad(80) -- deep in the knees
		elseif small then
			thighA, kneeA = thighA + math.rad(20), kneeA + math.rad(25) -- crouched
		end
		NpcRig.turn(rig, name .. "Hip", CFrame.Angles(thighA, 0, 0))
		NpcRig.turn(rig, name .. "Knee", CFrame.Angles(-kneeA, 0, 0))
	end
	if body.gait and not (lifted or react) then
		for joint, a in
			CripplePose.joints(
				body.gait,
				body.phase,
				now + id * 0.61,
				body.limbs or 0,
				swinging,
				crippleScratch
			)
		do
			put(rig, joint, CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3])))
		end
		if body.gait == "crawl" or swinging then
			return -- the clips are for a standing robot
		end
	end
	-- the attack, hit, stagger and wind-up clips (NpcAnim) over it all; a lunge, its coil and a tumble keep
	-- their code poses
	local clip, t, w = nil, 0, 0
	local span = body.actSpan
	if not (lunging or coiled or lifted or react) then
		local act = body.actClip
		local c = act and NpcAnim.CLIPS[act]
		if c and span and now - body.actAt < span then
			-- (gaps129) a travel clip stretched over the whole move
			-- (a looping clip, the wall run's stride, keeps its own pace; the rest stretch over the move)
			local u = math.max(0, now - body.actAt) / span
			clip, t = act, if c.loop then (now - body.actAt) % c.dur else u * c.dur
			w = NpcAnim.weight(u * span, span, 0.08)
		elseif c and not span and now - body.actAt < c.dur then
			clip, t = act, math.max(0, now - body.actAt)
			w = NpcAnim.weight(t, c.dur, 0.08)
		elseif stunned then
			clip, t, w = NpcAnim.robotClip(cfg.ai, "stagger", body.who), now + id * 0.37, 1
		elseif windup and not sneak then
			clip, t, w = NpcAnim.robotClip(cfg.ai, "windup", body.who), now, 1
		end
		if act and not c or (c and now - body.actAt >= (span or c.dur)) then
			body.actClip = nil
			body.actSpan = nil
		end
	end
	-- (a travel clip moves the legs too: tucked in a leap, together in a swoop, along the wall in a wall run)
	npcLayer(body, put, animated, clip, t, w, (not flyer and speed < 3) or (span ~= nil and clip ~= nil))
end

-- Scratch kept across frames (perf pass 2026-11-18: render made about 130 tables a frame): the ids in
-- reach with their distances, the ones drawn, and the BulkMoveTo lists
local scratchIds: { number } = {}
local scratchDist: { [number]: number } = {}
local scratchKeep: { [number]: boolean } = {}
local scratchRoots: { BasePart } = {}
local scratchFrames: { CFrame } = {}
local function nearer(x: number, y: number): boolean
	return scratchDist[x] < scratchDist[y]
end

local lastRender = os.clock()
local function render()
	local now = os.clock()
	local dt = math.min(0.1, now - lastRender)
	lastRender = now
	frame += 1
	trimPool(now)
	local n = #snapshots
	if n == 0 then
		return
	end
	local renderT = Workspace:GetServerTimeNow() - DELAY
	local a, b = snapshots[1], snapshots[n]
	for i = n - 1, 1, -1 do
		if snapshots[i].t <= renderT then
			a, b = snapshots[i], snapshots[i + 1]
			break
		end
	end
	local alpha = if b.t > a.t then math.clamp((renderT - a.t) / (b.t - a.t), 0, 1.2) else 1
	local newest = snapshots[n].rows
	local cam = Workspace.CurrentCamera.CFrame.Position
	local Q = QualityController.preset
	local limit = Q.enemiesDrawn
	-- robot poses and clothes by preset (phones pose fewer every frame; Config.Presets)
	local poseNear = Q.enemyPoseNear or LOOK.poseNear
	local poseEvery = Q.enemyPoseEvery or LOOK.poseEvery
	local clothesNear, clothesFar = Q.clothesNear or 25, Q.clothesFar or 80
	local animNear = Q.enemyAnimNear or LOCO.near

	-- pick the nearest `limit` ids from the newest snapshot
	local ids, dists, keep = scratchIds, scratchDist, scratchKeep
	table.clear(ids)
	table.clear(dists)
	table.clear(keep)
	local only = EnemyRenderer.only
	for id, d in deadAt do
		if now - d > DEAD_HOLD then
			deadAt[id] = nil
		end
	end
	for id, r in newest do
		if (not only or only(id)) and not deadAt[id] then
			dists[id] = (Vector3.new(r.x, r.y, r.z) - cam).Magnitude
			table.insert(ids, id)
		end
	end
	if #ids > limit then
		table.sort(ids, nearer)
	end
	for i = 1, math.min(#ids, limit) do
		keep[ids[i]] = true
	end
	for id, body in live do
		if not keep[id] then
			-- (polish pass 4) gone from the packets (not just out of the drawn count): it holds still a moment, so a
			-- defeat event arriving after the packet (another remote) still throws it or bursts its pieces, never a
			-- robot that just vanishes
			local missing = newest[id] == nil and not deadAt[id]
			if missing and not body.goneAt then
				body.goneAt = now
				if body.loco and body.loco.on then
					NpcLoco.drive(body.loco, 0, true, LOCO)
				end
			elseif not missing or now - (body.goneAt or now) >= LINGER then
				release(body)
				live[id] = nil
			end
		elseif body.goneAt then
			body.goneAt = nil
		end
	end

	local roots, cframes = scratchRoots, scratchFrames
	FlopFx.frame()
	table.clear(roots)
	table.clear(cframes)
	for id in keep do
		local rb = b.rows[id] or newest[id]
		local ra = a.rows[id] or rb
		local pa = Vector3.new(ra.x, ra.y, ra.z)
		local pb = Vector3.new(rb.x, rb.y, rb.z)
		local pos = pa:Lerp(pb, alpha)
		local body = live[id]
		if not body then
			body = acquire(rb.typeId, id)
			assign(body, id)
			live[id] = body
			body.pos = pos
			body.yaw = rb.yaw
		end
		local bodyDt = dt
		if now < body.freezeUntil and body.freezePos then
			pos = body.freezePos -- the hit-stop: it holds still with you (limbs too), then catches up
			bodyDt = 0
		end
		-- its speed from the two snapshots it is drawn between (steady across the 10 Hz packets; the drawn
		-- position's own frame-to-frame steps jumped at each packet), else from how far it was drawn to move
		local span = b.t - a.t
		local seen = if span > 1e-3 and ra ~= rb
			then Vector3.new(rb.x - ra.x, 0, rb.z - ra.z).Magnitude / span
			else Vector3.new(pos.X - body.pos.X, 0, pos.Z - body.pos.Z).Magnitude / math.max(dt, 1e-3)
		if bodyDt == 0 then
			seen = 0
		end
		body.speed = body.speed + (math.min(seen, 60) - body.speed) * math.min(1, dt * 10)
		body.pos = pos
		body.yaw =
			lerpAngle(body.yaw, lerpAngle(ra.yaw, rb.yaw, math.clamp(alpha, 0, 1)), math.min(1, dt * 12))
		if rb.health ~= body.health then
			body.fill.Size = UDim2.fromScale(rb.health, 1) -- the bar only when the health moves (every frame before)
		end
		body.health = rb.health
		body.state = rb.state
		body.flags = rb.flags
		body.extra = rb.extra or 0
		-- (2026-12-25) what it has lost, and is it getting up (Shared.EnemyBuffer's trailer)
		local lb = rb.limbs or 0
		local limbs, rising = bit32.band(lb, 31), bit32.band(lb, 32) ~= 0
		if limbs ~= body.limbs then
			LimbFx.set(
				body,
				id,
				limbs,
				now - (body.bornAt or 0) > 0.3 and (pos - cam).Magnitude < Config.Brawl.limbs.piece.near,
				folder
			)
			body.limbs = limbs
			body.gait = LimbRules.gait(limbs)
			body.lastFlags = -1
		end
		if rising ~= body.rising then
			body.rising = rising
			if rising and not body.reactKind and body.cfg.ai ~= "flyer" and body.gait ~= "crawl" then
				body.reactKind, body.reactAt = "rise", now
				body.reactDir = -Vector3.new(-math.sin(rb.yaw), 0, -math.cos(rb.yaw))
			end
		end
		if body.flashUntil > 0 and now >= body.flashUntil then
			body.flashUntil = 0
			body.lastFlags = -1
		end
		local dist = (pos - cam).Magnitude
		if body.clothes or body.streetClothes then
			local level = ClothesMap.level(dist, clothesNear, clothesFar, body.shown)
			if level ~= body.shown then
				body.shown = level
				NpcRig.showClothes(body.rig, body.clothes, level)
				NpcRig.showClothes(body.rig, body.streetClothes, level)
			end
		end
		updateShell(body, dist < LOOK.chipRange)
		wearSmoke(body, dist < LOOK.chipRange)
		applyFlags(body)
		edges(body, dist < LOOK.chipRange)
		if body.medLight and bit32.band(body.extra, EXTRA.mend) ~= 0 and dist < poseNear then
			pulse(body, now)
		end
		-- Roblox's own walk near the camera (NpcLoco); the code walk farther out and for the poses it has none for
		local wantWalk = LOCO.on and dist < animNear and onFoot(body)
		if wantWalk and not body.loco and not body.locoTried then
			body.locoTried = true
			body.loco = NpcLoco.new(body.model, body.layout.ground, body.layout.hip, LOCO)
		end
		local animated = false
		local loco = body.loco
		if loco then
			if wantWalk and (loco.on or NpcLoco.ready(loco)) then
				NpcLoco.drive(loco, body.speed, bodyDt == 0, LOCO)
				animated = true
			elseif loco.on then
				NpcLoco.stop(loco)
				NpcRig.overDone(body.rig)
			end
		end
		pose(
			body,
			id,
			now,
			bodyDt,
			roots,
			cframes,
			animated or dist < poseNear or (frame + id) % poseEvery == 0,
			animated
		)
	end
	stepFlung(math.min(dt, 0.1)) -- killing blows' tumbling arcs (EnemyRenderer.fling)
	stepTopple(math.min(dt, 0.1)) -- (polish pass 4) mini bosses falling where they stand (EnemyRenderer.topple)
	if #roots > 0 then
		Workspace:BulkMoveTo(roots, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- A held robot's middle in the world, by its id and drawn height (ThrowClient sets it: the carrier's hands or
-- the telekinesis float); nil when nobody holds it
EnemyRenderer.heldAt = nil :: ((number, number) -> CFrame?)?

-- A robot of a kind drawn on its own, outside the fight (the intro film, Fx.IntroFilm): its rig dressed as a
-- live one with the look picked by `seed`, eyes lit (turned), whole shell. The caller places it (NpcRig.place),
-- poses it and destroys the model.
function EnemyRenderer.figure(kind: string, seed: number, parent: Instance): (Model, NpcRig.Rig)
	local cfg = Config.Enemies[kind] or Config.Enemies.SparkDrone
	local body = makeRobot(cfg.typeId)
	assign(body, seed)
	body.flags, body.extra = 0, 0
	body.turned = true
	applyFlags(body)
	body.bar.Enabled = false
	if body.clothes then
		NpcRig.showClothes(body.rig, body.clothes, 2)
	end
	body.model.Parent = parent
	return body.model, body.rig
end

-- The drawn model of a robot (nil when it is not drawn here)
-- Plate Ripper (Magnetism, 2026-11-21): robot `id` shows its endoskeleton for `dur` s (every plate flies off with
-- its chip and sparks near the camera; the server's strip mark is the same length)
function EnemyRenderer.strip(id: number, dur: number)
	local body = live[id]
	if body then
		body.stripUntil = math.max(body.stripUntil or 0, os.clock() + dur)
	end
end

function EnemyRenderer.modelOf(id: number): Model?
	local body = live[id]
	return body and body.model
end

-- After physics: held robots go to their carriers' hands as solved this frame, so they never lag a step behind
-- (the render reads this state; PreSimulation's pose used the hands of the frame before)
local heldRoots: { BasePart } = {}
local heldFrames: { CFrame } = {}
local function placeHeld()
	local at = EnemyRenderer.heldAt
	if not at then
		return
	end
	table.clear(heldRoots)
	table.clear(heldFrames)
	for id, body in live do
		local cf = at(id, body.layout.height)
		if cf then
			table.insert(heldRoots, body.rig.root)
			table.insert(heldFrames, cf * CFrame.new(0, body.layout.ground - body.layout.height * 0.5, 0))
		end
	end
	if #heldRoots > 0 then
		Workspace:BulkMoveTo(heldRoots, heldFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function EnemyRenderer.init()
	folder = Instance.new("Folder")
	folder.Name = "Enemies"
	folder.Parent = Workspace
	Net.listen("EnemyDelta", onDelta)
	if LOCO.on then
		NpcLoco.preload(LOCO)
	end
	-- who an evil twin copies; a twin already drawn is rebuilt in its hero's look on the next frame
	Net.listen("EnemyIdentity", function(msg: any)
		if type(msg) ~= "table" or type(msg.id) ~= "number" then
			return
		end
		idents[msg.id] = if msg.words then msg else nil
		local body = live[msg.id]
		if body and msg.words then
			live[msg.id] = nil
			release(body)
		end
	end)

	-- PreSimulation, after the Animator, so the poses written over Roblox's walk show (NpcLoco, like HeroAnimator)
	RunService.PreSimulation:Connect(FrameProf.wrap("EnemyRenderer", render))
	RunService.PostSimulation:Connect(FrameProf.wrap("EnemyHeld", placeHeld))
end

return EnemyRenderer
