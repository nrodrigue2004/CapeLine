-- GadgetFx: the gadgets' looks on every screen (gap polish 2026-11-19; they were a plain disc or a pop and the
-- decoy had no body). GadgetClient calls one per use, for your own and everyone else's.
-- * Smoke Bomb: a real smoke cloud of effects-library puffs (FxLib "cloud") over the blinded radius, topped up
--   every Config.Fx.polish.smoke.puffEvery while the blind lasts (PolishPlan.smokePuffs/smokeSpots), a darker
--   rim, and a shockwave ring where it bursts (medium and high).
-- * Decoy: a hologram copy of the owner's real body and look (Preview.clone, the same copy the creator and HQ
--   use: their LookKit look with its catalog face and hair as the hero wears them, nothing of ours), frozen in
--   the pose they had, flickering (PolishPlan.flicker) with a blue glow on medium and high, then a pop of
--   sparks when it ends. No copy can be made (the owner is gone or streamed out): the old field disc.
-- * Shield Drone: a small drone (a body, a spinning rotor and a lamp; low draws the body only) circling
--   the owner (PolishPlan.droneAt) with a shield bubble round them while the shield lasts, then a pop. The body and
--   rotor are Blender meshes (art/blender/gadget.py, Art.Gadget) and the bubble Art.Guard's geodesic bubble
--   (list-combat 2026-11-20, Everything Left 383); plain parts while those sets are not imported.
-- One Heartbeat loop moves the decoys and drones while any is out (FrameProf "GadgetFx"); nothing else runs.
-- Budgets per device preset: Config.Fx.polish.presets. Looks only: the server's gadget rules are untouched.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeshFix = require(Shared:WaitForChild("MeshFix"))
local FrameProf = require(Shared:WaitForChild("FrameProf"))
local PolishPlan = require(Shared:WaitForChild("PolishPlan"))

local CombatFx = require(script.Parent.CombatFx)
local FxLib = require(script.Parent.FxLib)
local Preview = require(script.Parent.Parent.Ui.Preview)
local QualityController = require(script.Parent.Parent.Controllers.QualityController)

local GadgetFx = {}

local P = Config.Fx.polish
local G = Config.Gear.gadgets

local function rgb(t: { number }): Color3
	return Color3.fromRGB(t[1], t[2], t[3])
end

local function budget(): any
	return P.presets[QualityController.name] or P.presets.medium
end

local folder: Folder? = nil
local function holder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "GadgetFx"
	f.Parent = Workspace
	folder = f
	return f
end

local function bit(size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material
	if shape then
		p.Shape = shape
	end
	return p
end

---------------------------------------------------------------------------
-- the live decoys and drones (one loop while any is out)
---------------------------------------------------------------------------

type Live = {
	kind: string,
	start: number,
	dur: number,
	model: Model?,
	parts: { BasePart }?,
	owner: Player?,
	body: BasePart?,
	rotor: BasePart?,
	bubble: BasePart?,
	turns: { [string]: CFrame }?, -- a drone's meshes' import turns (body, rotor, bubble); nil for the parts
	at: Vector3,
	done: boolean,
	line: BasePart?, -- (polish pass 35) the Grappling Hook's line and its claw
	claw: BasePart?,
	miss: boolean?,
}
local live: { Live } = {}
local conn: RBXScriptConnection? = nil
local HOOK_OUT = 0.12 -- (polish pass 35) seconds the hook's claw takes to reach what it hooked

local function pop(at: Vector3, color: Color3)
	FxLib.emit("spark", color, at, 14)
	FxLib.emit("glow", color, at, 1)
	CombatFx.buffPop(at, "Comic", color)
end

local function finish(l: Live)
	l.done = true
	if l.kind == "decoy" then
		pop(l.at, rgb(P.decoy.popColor))
	elseif l.kind == "drone" then
		local b = l.body
		if b then
			FxLib.emit("spark", rgb(P.drone.color), b.Position, 8)
		end
	end
	if l.model then
		l.model:Destroy()
	end
end

local function rootOf(p: Player?): BasePart?
	local char = p and p.Character
	return char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function update()
	local now = os.clock()
	for i = #live, 1, -1 do
		local l = live[i]
		local t = now - l.start
		if t >= l.dur or not (l.model and l.model.Parent) then
			table.remove(live, i)
			if not l.done then
				finish(l)
			end
		elseif l.kind == "hook" then
			-- (polish pass 35) the line from the hand: out to the hooked point in HOOK_OUT s and held through the pull;
			-- a miss shoots out to the hook's reach and winds back
			local char = l.owner and l.owner.Character
			local hand = char
				and (char:FindFirstChild("RightHand") or char:FindFirstChild("HumanoidRootPart")) :: BasePart?
			if not hand then
				table.remove(live, i)
				finish(l)
			else
				local from = hand.Position
				local f = if l.miss
					then math.clamp(1 - math.abs(t / l.dur * 2 - 1), 0, 1)
					else math.clamp(t / HOOK_OUT, 0, 1)
				local tip = from + (l.at - from) * f
				local len = (tip - from).Magnitude
				local line, claw = l.line :: BasePart, l.claw :: BasePart
				if len > 0.05 then
					line.Size = Vector3.new(0.12, 0.12, len)
					line.CFrame = CFrame.lookAt((from + tip) / 2, tip)
				end
				claw.CFrame = CFrame.new(tip)
			end
		elseif l.kind == "decoy" then
			local a = PolishPlan.flicker(t, l.dur, P.decoy.flickerFrom)
			for _, part in l.parts :: { BasePart } do
				part.LocalTransparencyModifier = a
			end
		elseif l.kind == "drone" then
			local root = rootOf(l.owner)
			if not root then
				table.remove(live, i)
				finish(l)
			else
				local D = P.drone
				local x, y, z = PolishPlan.droneAt(t, D.radius, D.height, D.spin)
				local here = root.Position
				l.at = here
				local spot = here + Vector3.new(x, y, z)
				local body = l.body :: BasePart
				local turns = l.turns
				body.CFrame = CFrame.lookAt(spot, here + Vector3.new(0, D.height, 0))
					* (if turns then turns.body else CFrame.identity)
				local rotor = l.rotor
				if rotor and turns then
					rotor.CFrame = CFrame.new(spot + Vector3.new(0, 0.55, 0))
						* CFrame.Angles(0, t * 20, 0)
						* turns.rotor
				elseif rotor then
					rotor.CFrame = CFrame.new(spot + Vector3.new(0, 0.55, 0))
						* CFrame.Angles(0, t * 20, math.rad(90))
				end
				local bubble = l.bubble
				if bubble then
					local pulse = 1 + 0.03 * math.sin(t * 6)
					local fade = math.clamp((l.dur - t) / 0.5, 0, 1)
					bubble.CFrame = CFrame.new(here)
						* (if turns then CFrame.Angles(0, t * 0.8, 0) * turns.bubble else CFrame.identity)
					bubble.Size = Vector3.one * D.bubble * 2 * pulse * math.min(1, t * 5)
					bubble.Transparency = 1 - 0.45 * fade
				end
			end
		end
	end
	if #live == 0 and conn then
		conn:Disconnect()
		conn = nil
	end
end

local function add(l: Live)
	table.insert(live, l)
	if not conn then
		conn = RunService.Heartbeat:Connect(FrameProf.wrap("GadgetFx", update))
	end
end

---------------------------------------------------------------------------
-- the three gadgets
---------------------------------------------------------------------------

-- Smoke Bomb at `at` (the thrower's root): the cloud over the blinded radius while the blind lasts
function GadgetFx.smoke(at: Vector3, seed: number?)
	local row = G.SmokeBomb
	local S = P.smoke
	local b = budget()
	local base = at - Vector3.new(0, 1.5, 0)
	local color, edge = rgb(S.color), rgb(S.edge)
	if b.smokeRing > 0 then
		FxLib.shock(base - Vector3.new(0, 1, 0), row.radius, color)
	end
	FxLib.dust(base, row.radius * 0.6, color)
	local s = seed or math.floor(at.X * 7 + at.Z * 13)
	for k, t in PolishPlan.smokePuffs(row.blind, S.puffEvery) do
		task.delay(t, function()
			for i, spot in PolishPlan.smokeSpots(b.smoke, row.radius * 0.85, s + k * 101) do
				local rim = i % 3 == 0
				FxLib.emit(
					"cloud",
					if rim then edge else color,
					base + Vector3.new(spot[1], 1 + spot[3] * 2, spot[2]),
					1
				)
			end
		end)
	end
end

-- Decoy at `at`, a hologram of owner's body for dur seconds (false when no copy could be made)
function GadgetFx.decoy(owner: Player?, at: Vector3, dur: number): boolean
	local char = owner and owner.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then
		return false
	end
	local ok, copy = pcall(Preview.clone, char, true)
	if not ok or not copy then
		return false
	end
	local model = copy :: Model
	model.Name = "Decoy"
	local parts: { BasePart } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
			d.CastShadow = false
			if d.Name ~= "HumanoidRootPart" then
				table.insert(parts, d)
			end
		elseif d:IsA("Trail") or d:IsA("Highlight") then
			d:Destroy()
		end
	end
	local mroot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if mroot then
		model.PrimaryPart = mroot
	end
	model:PivotTo(CFrame.new(at) * root.CFrame.Rotation)
	if budget().decoyGlow then
		local h = Instance.new("Highlight")
		h.FillColor = rgb(P.decoy.color)
		h.FillTransparency = 0.72
		h.OutlineColor = rgb(P.decoy.color)
		h.OutlineTransparency = 0.15
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.Parent = model
	end
	model.Parent = holder()
	FxLib.emit("glow", rgb(P.decoy.color), at, 1)
	add({
		kind = "decoy",
		start = os.clock(),
		dur = dur,
		model = model,
		parts = parts,
		at = at,
		done = false,
	})
	return true
end

-- One of an Art set's meshes as a loose anchored piece (nil while the set is not imported)
local function artMesh(set: string, name: string, color: Color3, material: Enum.Material): MeshPart?
	local art = ReplicatedStorage:FindFirstChild("Art")
	local root = art and art:FindFirstChild(set)
	local src = root and root:FindFirstChild(name, true)
	if not (src and src:IsA("MeshPart")) then
		return nil
	end
	local p = MeshFix.clone(src)
	for _, c in p:GetChildren() do
		c:Destroy()
	end
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = color
	p.Material = material
	return p
end

-- Shield Drone: a little drone circling owner and a bubble round them for the shield's time
function GadgetFx.drone(owner: Player?, dur: number): boolean
	local root = rootOf(owner)
	if not root then
		return false
	end
	local D = P.drone
	local color = rgb(D.color)
	local model = Instance.new("Model")
	model.Name = "ShieldDrone"
	local A = Config.GadgetArt
	local white = Color3.fromRGB(235, 240, 248)
	local meshBody = artMesh("Gadget", "GadgetDroneBody", white, Enum.Material.SmoothPlastic)
	local meshRotor = meshBody
		and artMesh("Gadget", "GadgetRotor", Color3.fromRGB(60, 70, 90), Enum.Material.Metal)
	local turns: { [string]: CFrame }? = nil
	local body: BasePart
	if meshBody and meshRotor and A then
		local fit = A.GadgetDroneBody.size
		meshBody.Size = Vector3.new(fit[1], fit[2], fit[3])
		local rf = A.GadgetRotor.size
		meshRotor.Size = Vector3.new(rf[1], rf[2], rf[3])
		turns =
			{ body = MeshFix.turn("Gadget"), rotor = MeshFix.turn("Gadget"), bubble = MeshFix.turn("Guard") }
		meshBody.CFrame = MeshFix.turn("Gadget") -- the lamp's weld below is taken in the drawn frame
		body = meshBody
	else
		if meshBody then
			meshBody:Destroy()
		end
		if meshRotor then
			meshRotor:Destroy()
		end
		meshRotor = nil
		body = bit(Vector3.new(1.1, 0.8, 1.1), white, Enum.Material.SmoothPlastic)
	end
	body.Name = "Body"
	body.Parent = model
	local lamp = bit(Vector3.new(0.5, 0.3, 0.2), color, Enum.Material.Neon)
	lamp.Name = "Lamp"
	-- the lamp rides on the body (welded to it, so moving the body moves it)
	local rotor: BasePart? = nil
	if budget().droneBits then
		local r = meshRotor
			or bit(
				Vector3.new(0.12, 2.2, 2.2),
				Color3.fromRGB(60, 70, 90),
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
		r.Name = "Rotor"
		r.Transparency = if meshRotor then 0.1 else 0.35
		r.Parent = model
		rotor = r
		lamp.Anchored = false
		local w = Instance.new("WeldConstraint")
		if turns then
			-- the lamp glows in the pod's lens (the body is still in its drawn frame here)
			lamp.Shape = Enum.PartType.Ball
			lamp.Size = Vector3.one * 0.36
			lamp.CFrame = CFrame.new(0, 0, -0.5)
		else
			lamp.CFrame = body.CFrame * CFrame.new(0, 0, -0.55)
		end
		w.Part0 = body
		w.Part1 = lamp
		w.Parent = lamp
		lamp.Parent = model
	elseif meshRotor then
		meshRotor:Destroy() -- low: the body only
	end
	local bubble: BasePart = (
		if turns then artMesh("Guard", "GuardBubble", color, Enum.Material.ForceField) else nil
	) or bit(Vector3.one, color, Enum.Material.ForceField, Enum.PartType.Ball)
	if turns and not bubble:IsA("MeshPart") then
		turns.bubble = CFrame.identity
	end
	bubble.Name = "Bubble"
	bubble.Transparency = 1
	bubble.Parent = model
	model.Parent = holder()
	FxLib.emit("glow", color, root.Position, 1)
	add({
		kind = "drone",
		start = os.clock(),
		dur = dur,
		model = model,
		owner = owner,
		body = body,
		rotor = rotor,
		bubble = bubble,
		turns = turns,
		at = root.Position,
		done = false,
	})
	return true
end

-- (polish pass 35) Grappling Hook: a line from owner's hand to `at` for dur seconds (the pull's time), or, on a miss,
-- out to `at` (the hook's reach along the aim) and back, so a hook that found nothing still shows it went
local HOOK_COLOR = Color3.fromRGB(70, 75, 90)
function GadgetFx.hook(owner: Player?, at: Vector3, dur: number, miss: boolean?)
	if not rootOf(owner) then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Hook"
	local line = bit(Vector3.new(0.12, 0.12, 0.1), HOOK_COLOR, Enum.Material.SmoothPlastic)
	line.Parent = model
	local claw = bit(
		Vector3.new(0.7, 0.7, 0.7),
		Color3.fromRGB(200, 205, 215),
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	claw.Parent = model
	model.Parent = holder()
	add({
		kind = "hook",
		start = os.clock(),
		dur = math.max(0.2, dur),
		model = model,
		owner = owner,
		at = at,
		done = false,
		line = line,
		claw = claw,
		miss = miss,
	})
end

-- End a hero's drone early (its shield broke: your own, from State)
function GadgetFx.endDrone(owner: Player?)
	for i = #live, 1, -1 do
		local l = live[i]
		if l.kind == "drone" and l.owner == owner then
			table.remove(live, i)
			finish(l)
		end
	end
end

-- the decoy fallback (no body to copy): the old soft field disc
function GadgetFx.field(at: Vector3, dur: number, style: string)
	CombatFx.field(at, 4, dur, style, rgb(P.decoy.color), false)
end

return GadgetFx
