--!strict
-- CaptureMode: a clean screen and cinematic cameras for recording 30-second clips (nate 2026-12-18: "good thumbnails
-- and ... 30 second clips of each game. the funnest part. so capeline would probably be the movement like leaping and
-- flying through buildings and fighting with the cool looking camera. it should be superhero vs superhero action").
-- Studio only: the Dev panel's CAPTURE button or F8 turns it on and off; it is never built in a live game.
-- * On: every screen, name plate, billboard and Roblox's own top bar hides, so only the city and the fight show.
-- * F9 steps the camera: GAME (the game's own duel camera: play the fight yourself), ORBIT (a slow circle round the
--   action), TRACK (a side-on tracking shot beside the lead fighter), LOW (a low angle looking up at the fight),
--   DRONE (a high pull back drifting over the rooftops) and SHOULDER (over your hero's shoulder at the fight).
-- * F10 steps the field of view (normal 70, narrow 45, wide 95); ] moves the focus to the next fight on screen.
--   (Function keys and ], so the game's own keys, Z X C V and the rest, still fight in the GAME camera.)
-- * The action is the two fighting robots nearest the camera (the Dev panel's staged scenes, Config.Duel.capture),
--   or your hero and the robot nearest it, so a scene keeps framed as it moves through the buildings.
-- The staged scenes themselves come from the server (DevService "scene n").

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local EnemyRenderer = require(script.Parent.EnemyRenderer)

local CaptureMode = {}

local MODES = { "GAME", "ORBIT", "TRACK", "LOW", "DRONE", "SHOULDER" }
local FOVS = { 70, 45, 95 }

local player = Players.LocalPlayer
local on = false
local mode = 1
local fovAt = 1
local pick = 0 -- which pair of fighters (B steps it)
local hidden: { Instance } = {}
local hint: ScreenGui? = nil
local hintLabel: TextLabel? = nil
local angle = 0
local smooth: Vector3? = nil
local oldFov = 70

local function root(): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The action: the midpoint of a pair of fighters near the camera, its lead fighter and the way the fight faces
local function action(): (Vector3?, Vector3?, Vector3?)
	local cam = Workspace.CurrentCamera
	local from = cam.CFrame.Position
	local list = {}
	for id, pos in EnemyRenderer.each() do
		local d = (pos - from).Magnitude
		if d < 260 then
			table.insert(list, { id = id, pos = pos, d = d })
		end
	end
	table.sort(list, function(a, b)
		return a.d < b.d
	end)
	local r = root()
	local a: Vector3?, b: Vector3? = nil, nil
	if #list >= 2 then
		local i = (pick * 2) % #list
		a, b = list[i + 1].pos, list[(i + 1) % #list + 1].pos
	elseif #list == 1 and r then
		a, b = list[1].pos, r.Position
	elseif r then
		a, b = r.Position, r.Position + r.CFrame.LookVector * 10
	end
	if not a or not b then
		return nil, nil, nil
	end
	local mid = (a + b) / 2
	local across = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	across = if across.Magnitude > 0.1 then across.Unit else Vector3.new(1, 0, 0)
	return mid, a, across
end

local function setHint(text: string)
	if hintLabel then
		hintLabel.Text = text
		hintLabel.TextTransparency = 0
		local seq = text
		task.delay(1.6, function()
			if hintLabel and hintLabel.Text == seq then
				hintLabel.TextTransparency = 1
			end
		end)
	end
end

local function stepCamera(dt: number)
	local cam = Workspace.CurrentCamera
	cam.FieldOfView = FOVS[fovAt]
	if MODES[mode] == "GAME" then
		if cam.CameraType == Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Custom
		end
		return
	end
	local mid, lead, across = action()
	if not mid or not lead or not across then
		return
	end
	cam.CameraType = Enum.CameraType.Scriptable
	-- the focus eases after the action, so a dash or a throw does not jerk the frame
	local k = math.min(1, dt * 3.5)
	smooth = if smooth then (smooth :: Vector3):Lerp(mid, k) else mid
	local focus = smooth :: Vector3
	angle += dt * 0.18
	local side = Vector3.new(-across.Z, 0, across.X)
	local m = MODES[mode]
	local eye: Vector3
	if m == "ORBIT" then
		eye = focus + Vector3.new(math.cos(angle) * 34, 9, math.sin(angle) * 34)
	elseif m == "TRACK" then
		eye = focus + side * 30 + Vector3.new(0, 4, 0)
	elseif m == "LOW" then
		eye = focus + side * 16 - across * 6 + Vector3.new(0, -2.5, 0)
		focus += Vector3.new(0, 4, 0)
	elseif m == "DRONE" then
		eye = focus + Vector3.new(math.cos(angle * 0.5) * 55, 48, math.sin(angle * 0.5) * 55)
	else
		local r = root()
		if not r then
			return
		end
		eye = r.Position + r.CFrame.RightVector * 2.5 + Vector3.new(0, 3, 0) - (focus - r.Position).Unit * 7
	end
	cam.CFrame = CFrame.lookAt(eye, focus)
end

local function hideAll()
	local pg = player:FindFirstChildOfClass("PlayerGui")
	if pg then
		for _, g in pg:GetDescendants() do
			if
				(g:IsA("ScreenGui") or g:IsA("BillboardGui") or g:IsA("SurfaceGui"))
				and g ~= hint
				and g.Enabled
			then
				g.Enabled = false
				table.insert(hidden, g)
			end
		end
	end
	for _, g in Workspace:GetDescendants() do
		if g:IsA("BillboardGui") and g.Enabled then
			g.Enabled = false -- name plates and markers over heads
			table.insert(hidden, g)
		end
	end
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
	end)
end

local function showAll()
	for _, g in hidden do
		if g.Parent then
			(g :: any).Enabled = true
		end
	end
	hidden = {}
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, true)
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false) -- gaps149: ours is the status card
	end)
end

function CaptureMode.active(): boolean
	return on
end

function CaptureMode.toggle()
	if not RunService:IsStudio() then
		return
	end
	on = not on
	local cam = Workspace.CurrentCamera
	if on then
		oldFov = cam.FieldOfView
		hideAll()
		RunService:BindToRenderStep("CapelineCapture", Enum.RenderPriority.Camera.Value + 4, stepCamera)
		setHint("CAPTURE ON   F9 camera   F10 lens   ] next fight   F8 off")
	else
		RunService:UnbindFromRenderStep("CapelineCapture")
		showAll()
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = oldFov
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
		smooth = nil
	end
end

function CaptureMode.nextCamera()
	mode = mode % #MODES + 1
	smooth = nil
	setHint("CAMERA: " .. MODES[mode])
end

function CaptureMode.init()
	if not RunService:IsStudio() then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "CaptureHint"
	g.DisplayOrder = 50
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, 28)
	l.Position = UDim2.new(0, 0, 1, -40)
	l.Font = Enum.Font.GothamBold
	l.TextSize = 16
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.4
	l.TextTransparency = 1
	l.Parent = g
	g.Parent = player:WaitForChild("PlayerGui")
	hint, hintLabel = g, l
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed and input.KeyCode ~= Enum.KeyCode.F8 then
			return
		end
		if input.KeyCode == Enum.KeyCode.F8 then
			CaptureMode.toggle()
		elseif on and input.KeyCode == Enum.KeyCode.F9 then
			CaptureMode.nextCamera()
		elseif on and input.KeyCode == Enum.KeyCode.F10 then
			fovAt = fovAt % #FOVS + 1
			setHint(string.format("LENS: %d", FOVS[fovAt]))
		elseif on and input.KeyCode == Enum.KeyCode.RightBracket then
			pick += 1
			smooth = nil
			setHint("NEXT FIGHT")
		end
	end)
end

return CaptureMode
