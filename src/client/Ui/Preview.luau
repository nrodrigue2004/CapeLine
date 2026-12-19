-- Preview: a slowly turning copy of your own hero in a ViewportFrame, wearing any look (the creator, the
-- Robux shop's "a preview on the hero", the HQ mannequins). Built with LookKit, the same builder the server
-- uses, so what you see is what others see. Particles do not draw in a viewport, so auras show as a glow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local FrameProf =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("FrameProf"))

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LookKit = require(Shared:WaitForChild("LookKit"))
local LookCodec = require(Shared:WaitForChild("LookCodec"))
local NpcRig = require(Shared:WaitForChild("NpcRig"))
local RigMath = require(Shared:WaitForChild("RigMath"))
local BodyShape = require(Shared:WaitForChild("BodyShape"))
local GearLookKit = require(Shared:WaitForChild("GearLookKit"))
local Config = require(ReplicatedStorage:WaitForChild("Config"))

local Preview = {}

export type Handle = {
	frame: ViewportFrame,
	-- built at the end of the frame, the latest ask only (fix-respawn). extra (gaps129, the shops): { key = a name for
	-- the ask, styles = gear style ids by slot, pose = an EmotePoses id, glow = a Color3, trail = { Color3, ... } }
	set: (look: any, weapon: any?, extra: any?) -> (),
	flush: () -> (), -- build a waiting ask now
	builds: () -> number, -- how many builds ran (tests)
	-- the creator plan's camera per step: "full", "face" (eyes, makeup), "back" (capes, back bling), "weapon"
	focus: (kind: string) -> (),
	-- turn the hero by this many radians (the creator's turn buttons); dragging the hero turns it too
	turn: (radians: number) -> (),
	destroy: () -> (),
}

-- camera spots (from, to) per focus, the hero standing at the origin facing -z; spin: whether it turns
local FOCUS = {
	full = { Vector3.new(0, 1.2, -12), Vector3.new(0, 0.6, 0), true },
	face = { Vector3.new(0, 1.75, -4.6), Vector3.new(0, 1.65, 0), false },
	back = { Vector3.new(0, 1.4, 10), Vector3.new(0, 0.6, 0), false },
	weapon = { Vector3.new(-3.5, 1.0, -9), Vector3.new(0.5, 0.2, -1), false },
}

-- A still copy of your own hero (no scripts, sounds, gear look or name plate), root anchored. of: another
-- hero's body to copy instead (the Decoy gadget's hologram, GadgetFx); keepGear keeps its gear look too.
function Preview.clone(of: Model?, keepGear: boolean?): Model?
	local char = of or Players.LocalPlayer.Character
	if not char then
		return nil
	end
	local was = char.Archivable
	char.Archivable = true
	local copy = char:Clone()
	char.Archivable = was
	if not copy then
		return nil
	end
	for _, d in copy:GetDescendants() do
		if
			d:IsA("Script")
			or d:IsA("LocalScript")
			or d:IsA("ModuleScript")
			or d:IsA("Sound")
			or d:IsA("BillboardGui")
			or d:IsA("ProximityPrompt")
		then
			d:Destroy()
		end
	end
	local gear = copy:FindFirstChild("GearLook")
	if gear and not keepGear then
		gear:Destroy()
	end
	local hum = copy:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.PlatformStand = true
	end
	for _, p in copy:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = p.Name == "HumanoidRootPart"
		end
	end
	return copy
end

-- gaps129 (nate: "The shops arent showing the previews for anything"): the preview's own body for a look, built
-- the way every look is built (NpcRig on the look's body set and shape, then LookKit), not a copy of the live
-- character: the copy came out empty whenever there was no character to copy (the shop opened from the main menu,
-- before spawning, while Downed or respawning) and only ever wore the look it was first given a body for. Its
-- HumanoidRootPart is at the origin, the hero facing -z, as the camera spots expect.
local function bodyKey(look: any): string
	return string.format(
		"%s:%s:%s:%s",
		tostring(look.gender),
		tostring(look.build),
		tostring(look.height),
		tostring(look.skin)
	)
end

function Preview.body(look: any): Model?
	local ok, rig = pcall(function()
		local factors =
			BodyShape.factors(Config, { gender = look.gender, build = look.build, height = look.height })
		local layout = RigMath.layout(Config.HeroRig, factors, 1)
		local sk = Config.Creator.skins[look.skin] or Config.Creator.skins[1]
		local skin = Color3.fromRGB(sk[1], sk[2], sk[3])
		local colors = {}
		for _, n in BodyShape.PARTS do
			colors[n] = skin
		end
		local r = NpcRig.build(layout, "PreviewHero", colors, nil, nil, BodyShape.setKey(Config, look))
		NpcRig.face(r, "rbxasset://textures/face.png")
		return r
	end)
	if not ok or not rig then
		return nil
	end
	local m = rig.model
	m:PivotTo(CFrame.new())
	return m
end

-- gaps129 (the shops' previews): an item's own touch on the preview body. pose: an EmotePoses id held on the joints
-- (an emote, a landing pose); glow: an effect colour as a charged orb in the raised hand and a ring at the feet;
-- trail: a travel style's colours streaming behind a hero leaning into flight. Particles never draw in a viewport,
-- so the glow and trail are neon pieces.
local EmotePoses = require(Shared:WaitForChild("EmotePoses"))
local POSE_UP = { RightShoulder = { 150, 0, 20 }, RightElbow = { 30, 0, 0 } } -- the hand up with the orb

local function neon(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	alpha: number,
	shape: Enum.PartType?
)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = alpha
	p.Size = size
	if shape then
		p.Shape = shape
	end
	p.CFrame = cf
	p.Parent = parent
	return p
end

local function pose(model: Model, joints: { [string]: { number } }?)
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") then
			local a = joints and joints[d.Name]
			d.Transform = if a
				then CFrame.Angles(math.rad(a[1] or 0), math.rad(a[2] or 0), math.rad(a[3] or 0))
				else CFrame.identity
		end
	end
end

local function showExtra(model: Model, extra: any?)
	local old = model:FindFirstChild("PreviewExtra")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "PreviewExtra"
	folder.Parent = model
	local root = model.PrimaryPart
	if not extra or not root then
		pose(model, nil)
		return
	end
	if extra.pose then
		pose(model, EmotePoses.POSES[extra.pose])
	elseif extra.glow then
		pose(model, POSE_UP)
	elseif extra.trail then
		pose(model, { LeftShoulder = { 170, 0, 0 }, RightShoulder = { 10, 0, 0 } })
	else
		pose(model, nil)
	end
	local base = root.CFrame
	local feet = base * CFrame.new(0, -3, 0)
	if extra.glow then
		local c: Color3 = extra.glow
		local hand = model:FindFirstChild("RightHand", true)
		local at = if hand and hand:IsA("BasePart")
			then hand.Position + Vector3.new(0, 0.9, 0)
			else base.Position + Vector3.new(1.5, 2.5, 0)
		neon(folder, Vector3.one * 1.1, CFrame.new(at), c, 0.05, Enum.PartType.Ball)
		neon(folder, Vector3.one * 1.9, CFrame.new(at), c, 0.65, Enum.PartType.Ball)
		neon(
			folder,
			Vector3.new(0.12, 5.4, 5.4),
			feet * CFrame.Angles(0, 0, math.rad(90)),
			c,
			0.55,
			Enum.PartType.Cylinder
		)
	end
	if extra.trail then
		local cols: { Color3 } = extra.trail
		for i = 1, 6 do
			local c = cols[(i - 1) % #cols + 1]
			local w = 1.2 - i * 0.14
			neon(
				folder,
				Vector3.new(w, w * 0.6, 2.2),
				base * CFrame.new(0, -1.6 - i * 0.15, 1.4 + i * 1.9),
				c,
				0.1 + i * 0.12
			)
		end
	end
end

function Preview.new(parent: Instance, size: UDim2, position: UDim2): Handle
	local vp = Instance.new("ViewportFrame")
	vp.Name = "HeroPreview"
	vp.Size = size
	vp.Position = position
	vp.BackgroundTransparency = 1
	vp.Ambient = Color3.fromRGB(170, 170, 185)
	vp.LightColor = Color3.fromRGB(255, 245, 230)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = vp
	local cam = Instance.new("Camera")
	cam.FieldOfView = 32
	cam.Parent = vp
	vp.CurrentCamera = cam
	local model: Model? = nil
	local yaw = 0
	local lean = 0 -- (gaps129) degrees forward: a travel style's preview leans into flight
	local spin = true
	-- nate's playtest (2026-11-18): "allow me to rotate character". Drag the hero (mouse or finger) to turn it,
	-- the wheel zooms; once turned by hand it stays where it was left (no auto spin) until the camera moves to
	-- another focus. Turn buttons call handle.turn.
	local manual = false
	local zoom = 1
	local dragging: InputObject? = nil
	local lastX = 0
	local conns: { RBXScriptConnection } = {}
	local DRAG = 0.012 -- radians per pixel
	table.insert(
		conns,
		RunService.RenderStepped:Connect(FrameProf.wrap("Preview", function(dt)
			if model and vp.Visible and model.PrimaryPart then
				-- turned by hand: it stays where the player left it
				if not manual and spin then
					yaw += dt * 0.6
				elseif not manual then
					-- ease back to facing the camera
					yaw = yaw - math.sin(yaw) * math.min(1, dt * 6)
				end
				model:PivotTo(CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.rad(lean), 0, 0))
			end
		end))
	)
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
	end
	table.insert(
		conns,
		vp.InputBegan:Connect(function(input)
			if isPress(input) and not dragging then
				dragging = input
				lastX = input.Position.X
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputChanged:Connect(function(input)
			local d = dragging
			if not d then
				return
			end
			local moved = (d.UserInputType == Enum.UserInputType.Touch and input == d)
				or (
					d.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseMovement
				)
			if moved then
				local dx = input.Position.X - lastX
				lastX = input.Position.X
				if math.abs(dx) > 0 then
					manual = true
					yaw += dx * DRAG
				end
			end
		end)
	)
	table.insert(
		conns,
		UserInputService.InputEnded:Connect(function(input)
			if dragging and (input == dragging or input.UserInputType == dragging.UserInputType) then
				dragging = nil
			end
		end)
	)
	-- (gaps129) a narrow pane (the shop's tall column, a phone) steps the camera back so the arms stay in frame:
	-- the views were set for a pane about 3 wide to 4 tall
	local function narrow(): number
		local sz = vp.AbsoluteSize
		if sz.X <= 1 or sz.Y <= 1 then
			return 1
		end
		return math.max(1, 0.75 / (sz.X / sz.Y))
	end
	local function aim(kind: string)
		local f = FOCUS[kind] or FOCUS.full
		local to = f[2]
		local from = to + (f[1] - to) * zoom * (if kind == "full" or kind == "" then narrow() else 1)
		cam.CFrame = CFrame.lookAt(from, to)
		spin = f[3]
	end
	local focusKind = ""
	table.insert(
		conns,
		vp:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			if focusKind ~= "" then
				aim(focusKind)
			end
		end)
	)
	table.insert(
		conns,
		vp.InputChanged:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				zoom = math.clamp(zoom - input.Position.Z * 0.1, 0.55, 1.4)
				aim(focusKind)
			end
		end)
	)
	-- fix-respawn (nate, 2026-11-19: "Next button in character creator is still super unresponsive"): a build is
	-- a whole LookKit.build (dozens of meshes, the body set and shape). Every hover, hover end and redraw asked
	-- for one at once, so sweeping the mouse over the rows and tiles on the way to NEXT, and the redraw NEXT
	-- itself asks for, built the hero many times in one frame and the press felt dead. Now the latest ask is
	-- built once at the end of the frame, and never again while the look is the same.
	local wanted: { look: any, weapon: any?, extra: any? }? = nil
	local bodyFor = ""
	local queued = false
	local builtKey: string? = nil
	local builtCount = 0
	local function keyOf(look: any, weapon: any?): string
		local parts = { buffer.tostring(LookCodec.encode(look)) }
		if type(weapon) == "table" then
			local keys = {}
			for k in weapon do
				table.insert(keys, tostring(k))
			end
			table.sort(keys)
			for _, k in keys do
				table.insert(parts, k .. "=" .. tostring(weapon[k]))
			end
		end
		return table.concat(parts, "|")
	end
	local function build()
		queued = false
		local w = wanted
		wanted = nil
		if not w then
			return
		end
		local bk = bodyKey(w.look)
		if model and bk ~= bodyFor then
			model:Destroy()
			model = nil
		end
		if not model then
			model = Preview.body(w.look)
			bodyFor = bk
			builtKey = nil
			if model then
				model.PrimaryPart = model:FindFirstChild("HumanoidRootPart") :: BasePart?
				model.Parent = world
				if focusKind == "" then
					focusKind = "full"
				end
				aim(focusKind)
			end
		end
		if model then
			local ok, key = pcall(keyOf, w.look, w.weapon)
			key = (if ok then key else "?") .. "|" .. tostring(w.extra and w.extra.key)
			if key == builtKey then
				return -- the hero already wears it (a hover ended back on the current look, a redraw)
			end
			builtKey = key
			builtCount += 1
			LookKit.strip(model)
			pcall(LookKit.build, model, w.look, w.weapon)
			if w.weapon then
				pcall(LookKit.showWeapon, model, true)
			end
			-- gaps129: a shop item's own preview: gear styles (Gizmo), a pose (an emote or landing), a glow in an
			-- effect colour, a flight trail
			pcall(GearLookKit.apply, model, (w.extra and w.extra.styles) or {})
			lean = if w.extra and w.extra.trail then -35 else 0
			model:PivotTo(CFrame.new())
			showExtra(model, w.extra)
		end
	end
	local handle: Handle
	handle = {
		frame = vp,
		set = function(look: any, weapon: any?, extra: any?)
			wanted = { look = look, weapon = weapon, extra = extra }
			if not queued then
				queued = true
				task.defer(build)
			end
		end,
		flush = function()
			if wanted then
				build()
			end
		end,
		builds = function(): number
			return builtCount
		end,
		focus = function(kind: string)
			if kind ~= focusKind then
				-- a new camera spot: back to its own turn (auto spin on the full view)
				manual = false
				zoom = 1
				if kind ~= "full" then
					yaw = yaw % (2 * math.pi)
					if yaw > math.pi then
						yaw -= 2 * math.pi
					end
				end
			end
			focusKind = kind
			aim(kind)
		end,
		turn = function(radians: number)
			manual = true
			yaw += radians
		end,
		destroy = function()
			for _, c in conns do
				c:Disconnect()
			end
			vp:Destroy()
		end,
	}
	return handle
end

return Preview
