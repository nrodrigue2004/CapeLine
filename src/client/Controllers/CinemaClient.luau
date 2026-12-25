-- CinemaClient: the one cutscene player (nate's lore, build plan step 7; Shared.CinemaPlan, Config.Cinema).
-- Every camera beat in the game plays through it: the prologue's (PrologueFx), the missions' (StoryFx) and the
-- device-started scenes (the Dev panel's samples: an in-engine scene and a comic-panel flashback page).
-- * A scene: shots (cut, dolly, orbit, look), its length, optional subtitles (CinemaHud feeds the guide line
--   box, Ui.GuideHud), and for a server beat its clock (the server times the beat), whether SKIP may show and
--   what SKIP does. The camera goes Scriptable for the scene and the hero holds still on this device (the
--   server still moves it); both come back when it ends.
-- * Skippable only once the save has seen that scene (profile.seen; CinemaPlan.canSkip), and never in its
--   first moment. A device-started scene that ends (or is skipped) sends SceneSeen.
-- * Never while a fight would leave you defenceless: server beats are safe by design (the prologue's camera
--   beats, a mission pocket's scene step); a device-started scene waits for a quiet moment (CinemaPlan.safe)
--   and stops at once if the hero is hit.
-- * The camera step makes no new tables (one shared buffer); only the CFrame it writes is new.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local Signal = require(Shared:WaitForChild("Util"):WaitForChild("Signal"))
local CinemaPlan = require(Shared:WaitForChild("CinemaPlan"))

local State = require(script.Parent.Parent.State)
local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local QualityController = require(script.Parent.QualityController)
local CamClear = require(script.Parent.CamClear)
local Lighting = game:GetService("Lighting")

local CinemaClient = {}

export type Scene = {
	owner: string, -- "prologue", "mission" or "client"
	key: any, -- which beat (a new key restarts the scene)
	id: string?, -- Config.Cinema.scenes id (client scenes)
	bit: number?,
	shots: { CinemaPlan.Shot },
	seconds: number,
	lines: { any }?,
	comic: string?, -- a comic-panel page (CinemaHud draws it; the camera stays as it is)
	beat: boolean?, -- a server beat (safe by design, timed by the server)
	clock: (() -> number)?, -- seconds in (server beats)
	bars: (() -> boolean)?, -- letterbox shows (default: always)
	canSkip: (() -> boolean)?,
	skip: (() -> ())?,
	startedAt: number?,
	-- fix-flow (2026-11-19, the prologue's rooftop chase): a live camera instead of shots (it writes the camera's
	-- position and look point each frame), and `free`: the hero is not held still (it moves in the scene)
	follow: ((dt: number) -> (Vector3, Vector3))?,
	free: boolean?,
	hard: boolean?, -- (tone pass, nate 2026-12-24) a fight follows: it cuts to gameplay mid-punch (Cinema.camera.hard)
	offset: number?, -- (polish pass 5) seconds already in when it starts (a squadmate's side quest step)
}

CinemaClient.Changed = Signal.new() -- (scene?) a scene started or ended
CinemaClient.current = nil :: Scene?
CinemaClient.lastHit = 0 -- os.clock() of the last hit taken (CombatClient)
-- (set at boot) the safe-moment facts for a device-started scene: { hitAgo, enemy, downed, pvp, boss }
CinemaClient.context = nil :: (() -> { [string]: any })?

local player = Players.LocalPlayer
local camOn = false
local anchored: BasePart? = nil
local buf = table.create(6, 0)
-- (first-30 polish round 2) the shot last drawn and its camera, for easing across jump cuts
local lastShot: any = nil
local lastCf: CFrame? = nil
local easeFrom: CFrame? = nil
local pull = CamClear.newPull() -- (nate's playtest 2026-11-21) the shot's camera kept in front of walls
local lensOn = false
-- Told where a scene's camera is each frame it runs, and nil once it stops (init.client: CityLife and
-- CitizenRenderer keep cars and people out of the lens, CamClear fades anything else moving right at it)
CinemaClient.onLens = nil :: ((at: Vector3?) -> ())?

local function lens(at: Vector3?)
	if at == nil and not lensOn then
		return
	end
	lensOn = at ~= nil
	local f = CinemaClient.onLens
	if f then
		f(at)
	end
end
local easeAt = 0
local localSeen: { [number]: boolean } = {}
local waiting: { scene: Scene, untilT: number }? = nil

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Has this save seen the scene with this bit?
function CinemaClient.seen(bit: number?): boolean
	if bit == nil then
		return false
	end
	local b: number = bit
	return localSeen[b] == true or CinemaPlan.seen(State.profile.seen, b)
end

-- (tone pass) `hard`: the scene ends on a blow, so the follow camera is there at once instead of easing in
local function setCamera(on: boolean, free: boolean?, hard: boolean?)
	local cam = Workspace.CurrentCamera
	if not cam or on == camOn then
		return
	end
	camOn = on
	local CCam = Config.Cinema.camera
	if on then
		CameraController.fovOverride = CCam.fov
		cam.CameraType = Enum.CameraType.Scriptable
		local r = root()
		if r and not free then
			r.Anchored = true -- the hero holds still for the scene (on this device only)
			anchored = r
		end
	else
		CameraController.fovOverride = nil
		local last = cam.CFrame
		cam.CameraType = Enum.CameraType.Custom
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
			-- first-30 polish: ease from the last shot to the follow camera, no snap behind the hero
			CameraController.blendFrom(last, if hard then CCam.hard.blend else CCam.blendOut)
		end
		if anchored then
			anchored.Anchored = false
			anchored = nil
		end
	end
end

-- Seconds into the scene playing
function CinemaClient.time(): number
	local s = CinemaClient.current
	if not s then
		return 0
	end
	if s.clock then
		return s.clock()
	end
	return os.clock() - (s.startedAt or os.clock())
end

function CinemaClient.playing(): boolean
	return CinemaClient.current ~= nil
end

-- Is the letterbox up?
function CinemaClient.letterboxed(): boolean
	local s = CinemaClient.current
	if not s or s.comic then
		return false
	end
	return if s.bars then s.bars() else true
end

-- Does the scene playing carry its own subtitles (a device-started scene)?
function CinemaClient.ownLines(): boolean
	local s = CinemaClient.current
	return s ~= nil and s.lines ~= nil
end

-- May SKIP show now?
function CinemaClient.skippable(): boolean
	local s = CinemaClient.current
	if not s then
		return false
	end
	if s.canSkip then
		return s.canSkip()
	end
	return CinemaClient.seen(s.bit) and CinemaClient.time() >= Config.Cinema.skipDelay
end

-- The blow a hard scene ends on: the hit's own sound, a shake and a push in, and you are playing (Cinema.camera.hard)
local function hardCut()
	local H = Config.Cinema.camera.hard
	AudioController.playSpec(Config.Audio.impact.heavy)
	AudioController.playSpec(Config.Audio.impact.crunch)
	CameraController.shake(H.kick[1], H.kick[2])
	CameraController.punch(H.push)
end

local function finish(markSeen: boolean, keepCamera: boolean?)
	local s = CinemaClient.current
	if not s then
		return
	end
	CinemaClient.current = nil
	-- played out to its last moment (not skipped, not stopped by a hit): it lands
	local landed = s.hard == true and s.seconds > 0 and (markSeen or s.beat == true)
	if not keepCamera then
		setCamera(false, nil, landed)
	end
	if landed and not keepCamera then
		hardCut()
	end
	if markSeen and s.owner == "client" and s.bit then
		localSeen[s.bit] = true
		Net.send("SceneSeen", s.bit)
	end
	CinemaClient.Changed:Fire(nil)
end

-- Play a scene. A server beat starts at once; a device-started one waits for a safe moment (up to
-- Config.Cinema.safe.waitSeconds). Returns whether it started now, and why not.
-- (EL 891, nate 2026-11-23: "cutscenes dont show characters a good bit of the time") the world streams round the
-- hero, not the camera, so a shot of a speaker, a giver or a villain past the streaming radius showed an empty
-- street. Each shot's look point and camera spot further than `near` studs from the hero is asked to stream in
-- (at most `max` a scene; Config.Cinema.stream)
local function streamShots(scene: Scene)
	local C = Config.Cinema.stream
	local r = root()
	local lp = Players.LocalPlayer
	if not C or not r or not lp then
		return
	end
	local here = r.Position
	local asked: { Vector3 } = {}
	local function want(p: { number }?)
		if not p or #asked >= C.max then
			return
		end
		local v = Vector3.new(p[1], p[2], p[3])
		if (v - here).Magnitude < C.near then
			return
		end
		for _, a in asked do
			if (a - v).Magnitude < C.near * 0.5 then
				return
			end
		end
		table.insert(asked, v)
		task.spawn(pcall, lp.RequestStreamAroundAsync, lp, v, C.timeout)
	end
	for _, shot in scene.shots do
		want(shot.at)
		want(shot.center)
		want(shot.at2)
		want(shot.from)
	end
end

function CinemaClient.play(scene: Scene): (boolean, string?)
	local cur = CinemaClient.current
	if cur and cur.owner == scene.owner and cur.key == scene.key then
		return true, nil -- already playing
	end
	if not scene.beat then
		if cur and cur.beat then
			return false, "beat" -- a story beat is on
		end
		local ctx = if CinemaClient.context then CinemaClient.context() else {}
		local ok, why = CinemaPlan.safe(Config, ctx)
		if not ok then
			if not waiting or waiting.scene ~= scene then
				waiting = { scene = scene, untilT = os.clock() + Config.Cinema.safe.waitSeconds }
			end
			return false, why
		end
	end
	local wantsCam = #scene.shots > 0 or scene.follow ~= nil
	if cur then
		-- one beat cuts straight to the next (a held hero let go for a free scene)
		finish(false, wantsCam and (cur.free == true) == (scene.free == true))
	end
	waiting = nil
	lastShot, lastCf, easeFrom = nil, nil, nil
	scene.startedAt = os.clock() - (scene.offset or 0) -- (polish pass 5) a joiner starts at the group's moment
	CinemaClient.current = scene
	setCamera(wantsCam, scene.free)
	streamShots(scene)
	CinemaClient.Changed:Fire(scene)
	return true, nil
end

-- Stop the scene an owner is playing (nil: any)
function CinemaClient.stop(owner: string?)
	local s = CinemaClient.current
	if s and (owner == nil or s.owner == owner) then
		if s.beat and CinemaClient.time() < s.seconds - 0.6 then
			s.hard = nil -- skipped or abandoned: no blow
		end
		finish(false)
	end
	if waiting and (owner == nil or waiting.scene.owner == owner) then
		waiting = nil
	end
end

-- SKIP: a server beat asks the server; a device-started scene ends here (and counts as seen)
function CinemaClient.skip()
	local s = CinemaClient.current
	if not s or not CinemaClient.skippable() then
		return
	end
	if s.skip then
		s.skip()
	else
		s.hard = nil
		finish(true)
	end
end

-- The hero took a hit: a device-started scene ends at once (never defenceless)
function CinemaClient.hurt()
	CinemaClient.lastHit = os.clock()
	local s = CinemaClient.current
	if s and not s.beat then
		finish(false)
	end
end

-- A device-started scene from Config.Cinema.scenes, its shots placed round the hero, or round opts.at (scene actors,
-- missions lane 2026-11-23: a side quest finale's scene goes round its villain's spot, where the server holds it)
-- opts.quiet (EL 894, nate 2026-11-23: "again dialogue isnt synced"): the caller says its own lines over the shots
-- (a side quest step's), so the scene's own subtitles stay out and never cut over them
function CinemaClient.playScene(
	id: string,
	opts: {
		quiet: boolean?,
		at: { number }?,
		t: number?,
		hard: boolean?,
		cues: { { at: number, who: string? } }?,
	}?
): (boolean, string?)
	local at = opts and opts.at
	local def = Config.Cinema.scenes[id]
	local r = root()
	if not def or not def.client or not r then
		return false, "none"
	end
	local p = if at then Vector3.new(at[1], at[2], at[3]) else r.Position
	local shots = if def.shots then CinemaPlan.around(def.shots, p.X, p.Y, p.Z) else {}
	-- gaps144 (nate: the cutscenes "aren't cinematic enough ... throughout the game"): a scene with shots is cut
	-- like a mission's beat (CinemaPlan.beat): a crane in, then a new shot on each line, the speaker close when
	-- they stand near (a giver "Giver<id>", a helper or person by their id); the authored shots stay if it fails
	if def.shots and Config.Cinema.beat.scenes then
		pcall(function()
			local cues = (opts and opts.cues) or {}
			if #cues == 0 then
				for _, l in def.lines or {} do
					if type(l.at) == "number" then
						table.insert(cues, { at = l.at, who = l.who })
					end
				end
			end
			local speakers: { [string]: { number } } = {}
			for _, c in cues do
				local who = c.who
				if type(who) == "string" and not speakers[who] then
					local m = Workspace:FindFirstChild("Giver" .. who, true)
						or Workspace:FindFirstChild(who, true)
					local hrp = m and m:IsA("Model") and m.PrimaryPart
					if hrp and (hrp.Position - r.Position).Magnitude < Config.Cinema.beat.speakerRange then
						local feet = hrp.Position - Vector3.new(0, hrp.Size.Y / 2 + 2, 0)
						speakers[who] = { feet.X, feet.Y, feet.Z }
					end
				end
			end
			local look = def.shots[1].at or { 0, 3, 0 }
			local planned = CinemaPlan.beat(Config, {
				hero = { r.Position.X, r.Position.Y, r.Position.Z },
				focus = if at or (p - r.Position).Magnitude > 1
					then { p.X + look[1], p.Y + look[2] - 3, p.Z + look[3] }
					else nil,
				seconds = CinemaPlan.length(def),
				cues = cues,
				speakers = speakers,
				seed = def.bit or 0,
			})
			if #planned > 0 then
				shots = planned
			end
		end)
	end
	return CinemaClient.play({
		owner = "client",
		key = id,
		id = id,
		bit = def.bit,
		shots = shots,
		seconds = CinemaPlan.length(def),
		lines = if opts and opts.quiet then nil else def.lines,
		comic = def.comic,
		hard = opts ~= nil and opts.hard == true and not def.comic,
		offset = opts and opts.t or nil,
	})
end

-- (first-30 polish round 2) a filmic depth of field while a scene's shots play: the subject sharp, the far city
-- softly blurred (Config.Cinema.camera.dof); never on the low preset; eased in and out
local dof: DepthOfFieldEffect? = nil
local dofK = 0
local dofWant = false
local function focusOn(distance: number, dt: number)
	local D = Config.Cinema.camera.dof
	dofWant = D.on and QualityController.name ~= "low"
	if not dofWant then
		return
	end
	if not dof then
		local e = Instance.new("DepthOfFieldEffect")
		e.Name = "CinemaFocus"
		e.NearIntensity = 0
		e.FarIntensity = 0
		e.Enabled = false
		e.Parent = Lighting
		dof = e
	end
	local e = dof :: DepthOfFieldEffect
	e.FocusDistance = math.clamp(distance, 4, 200)
	e.InFocusRadius = math.clamp(distance * D.radius, 8, 60)
	dofK = math.min(1, dofK + dt / D.ease)
	e.FarIntensity = D.far * dofK
	e.Enabled = true
end

local function focusOff(dt: number)
	local e = dof
	if not e or not e.Enabled then
		return
	end
	dofK = math.max(0, dofK - dt / Config.Cinema.camera.dof.ease)
	e.FarIntensity = Config.Cinema.camera.dof.far * dofK
	if dofK <= 0 then
		e.Enabled = false
	end
end

-- (tone pass, nate 2026-12-24) a scene's own grade: colder, harder and darker while its shots play, eased in and out
local cineGrade: ColorCorrectionEffect? = nil
local gradeK = 0
local function gradeStep(on: boolean, dt: number)
	local G = Config.Cinema.camera.grade
	local want = if on then 1 else 0
	if gradeK == want and not (on and not cineGrade) then
		return
	end
	gradeK = if on then math.min(1, gradeK + dt / G.ease) else math.max(0, gradeK - dt / G.ease)
	local e = cineGrade
	if gradeK <= 0 then
		if e then
			e.Enabled = false
		end
		return
	end
	if not e then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "CineGrade"
		made.Parent = Lighting
		cineGrade = made
		e = made
	end
	local c = e :: ColorCorrectionEffect
	c.Enabled = true
	c.Saturation = G.saturation * gradeK
	c.Contrast = G.contrast * gradeK
	c.Brightness = G.brightness * gradeK
	c.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(G.tint[1], G.tint[2], G.tint[3]), gradeK)
end

local function step(dt: number)
	gradeStep(CinemaClient.current ~= nil and camOn and #(CinemaClient.current :: Scene).shots > 0, dt)
	if not (CinemaClient.current and camOn and #(CinemaClient.current :: Scene).shots > 0) then
		focusOff(dt)
	end
	local w = waiting
	if w and os.clock() > w.untilT then
		waiting = nil
	end
	local s = CinemaClient.current
	if not s then
		lens(nil)
		return
	end
	local t = CinemaClient.time()
	if s.owner == "client" and t >= s.seconds then
		finish(true)
		return
	end
	if not camOn then
		lens(nil)
		return
	end
	local cam = Workspace.CurrentCamera
	if s.follow and cam then
		local at, look = s.follow(dt)
		at = CamClear.ease(pull, look, at, dt)
		cam.CFrame = CFrame.lookAt(at, look)
		lens(at)
		return
	end
	local shot, k = CinemaPlan.at(s.shots, t)
	if shot and cam then
		CinemaPlan.sample(shot, k, buf)
		local at = Vector3.new(buf[1], buf[2], buf[3])
		local look = Vector3.new(buf[4], buf[5], buf[6])
		-- (first-30 polish round 2) no shot is dead still: a slow push toward the subject over the shot and a
		-- faint breathing sway, like a real camera operator (Config.Cinema.camera.drift)
		local D = Config.Cinema.camera.drift
		local toLook = look - at
		if toLook.Magnitude > 1 then
			at += toLook * (D.push * k)
			-- (tone pass) a hard scene's last beat: the camera lunges at the subject as the blow comes in
			local H = Config.Cinema.camera.hard
			local left = s.seconds - t
			if s.hard and left < H.lunge then
				local j = 1 - math.max(0, left) / H.lunge
				at += toLook * (H.reach * j * j)
			end
			local tt = os.clock() * D.rate * math.pi * 2
			local right = toLook.Unit:Cross(Vector3.yAxis)
			if right.Magnitude > 1e-3 then
				at += right.Unit * (math.sin(tt) * D.sway) + Vector3.yAxis * (math.sin(tt * 0.7 + 1.3) * D.sway * 0.6)
			end
		end
		-- (nate's playtest 2026-11-21) never through a wall: a camera a building stands in front of is pulled
		-- in front of it (cars, people and small props never count; CamClear)
		if shot ~= lastShot then
			pull.dist = nil
		end
		at = CamClear.ease(pull, look, at, dt)
		toLook = look - at
		if toLook.Magnitude > 1e-3 and math.abs(toLook.Unit.Y) > 0.985 then
			-- straight up or down: lookAt would spin; lean the look a hair off the vertical
			look += Vector3.new(0.05 * toLook.Magnitude, 0, 0)
		end
		local cf = CFrame.lookAt(at, look)
		-- a jump cut (the next shot starts close to where the last one ended, looking nearly the same way) reads
		-- as a glitch: ease across it instead of cutting
		if shot ~= lastShot then
			local prev = lastCf
			lastShot = shot
			if
				prev
				and (prev.Position - cf.Position).Magnitude < D.jumpCut.dist
				and prev.LookVector:Dot(cf.LookVector) > math.cos(math.rad(D.jumpCut.angle))
			then
				easeFrom, easeAt = prev, os.clock()
			else
				easeFrom = nil
			end
		end
		if easeFrom then
			local e = (os.clock() - easeAt) / D.jumpCut.ease
			if e >= 1 then
				easeFrom = nil
			else
				cf = (easeFrom :: CFrame):Lerp(cf, CinemaPlan.ease(e))
			end
		end
		lastCf = cf
		cam.CFrame = cf
		lens(cf.Position)
		focusOn((look - at).Magnitude, dt)
	end
end

function CinemaClient.init()
	RunService:BindToRenderStep(
		"CapelineCinema",
		Enum.RenderPriority.Camera.Value, -- before CameraController's step, so its shakes land on the shot
		FrameProf.wrap("CinemaClient", step)
	)
	-- a waiting device-started scene tries again once a second
	task.spawn(function()
		while true do
			task.wait(1)
			local w = waiting
			if w and not CinemaClient.current then
				CinemaClient.play(w.scene)
			end
		end
	end)
	player.CharacterAdded:Connect(function()
		anchored = nil
		-- (polish pass 16) a device-started scene (a talk, a giver's shot) ends with the body it framed: it kept the
		-- camera Scriptable on the old spot after a respawn, the new hero walking off screen. A story beat's owner
		-- (the server's step) ends its own.
		local s = CinemaClient.current
		if s and not s.beat then
			finish(false)
		end
		if waiting and not waiting.scene.beat then
			waiting = nil
		end
	end)
end

return CinemaClient
