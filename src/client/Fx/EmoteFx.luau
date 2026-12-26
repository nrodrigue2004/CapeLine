-- EmoteFx: emotes and landing poses for everyone (spec: Robux Shop "Emotes"; Fame rank emotes; the landing
-- pose on a big fall). The server sets the player's Emote attribute (id x 1000 + a sequence) and every
-- device poses that hero for Config.Shop.emoteTime seconds.
-- * Poses are joint angles tweened onto the rig's Motor6D C0s (the Animator writes Transform, so walking
--   still blends underneath) and tweened back after. PLACEHOLDER ART: real animations in the M11 pass.
--   Emotes in EmotePoses.MOTION play captured motion instead (EL 214, Shared.NpcMocap), sampled every frame.
-- * EMOTE (H) opens a small picker of the emotes you own. A fall faster than LANDING_SPEED plays your
--   equipped landing pose.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared:WaitForChild("Net"))
local EmotePoses = require(Shared:WaitForChild("EmotePoses"))
local NpcAnim = require(Shared:WaitForChild("NpcAnim"))
local EmoteMotion = require(Shared:WaitForChild("EmoteMotion"))
local RigJoints = require(Shared:WaitForChild("RigJoints"))

local Kit = require(script.Parent.Parent.Ui.Kit)
local Thumb = require(script.Parent.Parent.Ui.Thumb)
local State = require(script.Parent.Parent.State)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local MoveController = require(script.Parent.Parent.Controllers.MoveController)
local HeroAnimator = require(script.Parent.Parent.Controllers.HeroAnimator)

local EmoteFx = {}

local S = Config.Shop
local T = Config.Ui.touchTarget
local LANDING_SPEED = 70 -- studs per second of fall that counts as a big landing

-- joint -> { x, y, z } degrees; the joints are the R15 Motor6D names (Shared.EmotePoses: the picture tiles render
-- the same table)
type Pose = EmotePoses.Pose
local POSES: { [number]: Pose } = EmotePoses.POSES

EmoteFx.PHOTO_POSES = EmotePoses.PHOTO_POSES
EmoteFx.POSE_NAMES = EmotePoses.POSE_NAMES

local playing: { [Model]: { seq: number, base: { [Motor6D]: CFrame } } } = {}
local picker: Frame

-- the rig's joints (Shared.RigJoints): Motor6Ds, or the AnimationConstraints of Roblox's Avatar Joint Upgrade,
-- whose C0 is read-only (fix-anims 2026-11-19), so those take the pose through HeroAnimator.emotePose
local function motors(char: Model): { [string]: any }
	return RigJoints.of(char)
end

local function play(char: Model, id: number, hold: number?)
	local pose = POSES[id]
	if not pose then
		return
	end
	local cur = playing[char]
	local seq = (cur and cur.seq or 0) + 1
	local base = if cur then cur.base else {}
	playing[char] = { seq = seq, base = base }
	local joints = motors(char)
	local clip = EmotePoses.MOTION[id] or EmoteMotion.BY_ID[id] -- captured, else keyed motion (EL 214)
	if clip and NpcAnim.CLIPS[clip] then
		-- (EL 214) a captured emote: the clip sampled every frame onto the joints, looped for the emote's time
		local dur = NpcAnim.CLIPS[clip].dur
		local t0 = os.clock()
		local p = Players:GetPlayerFromCharacter(char)
		local frame: { [string]: { number } } = {}
		local conn: RBXScriptConnection
		conn = RunService.Heartbeat:Connect(function()
			local now = playing[char]
			local t = os.clock() - t0
			if not now or now.seq ~= seq or t >= (hold or S.emoteTime) or not char.Parent then
				conn:Disconnect()
				return
			end
			-- a keyed clip (Shared.EmoteMotion) holds its last frame (Photo Mode holds a pose for longer); a
			-- captured one loops
			NpcAnim.sample(clip, if EmoteMotion.CLIPS[clip] then math.min(t, dur) else t % dur, frame)
			local pose: Pose = {}
			for name, a in frame do
				pose[name] = { a[1], a[2], a[3] }
			end
			local constraintsHere = false
			for name, m in joints do
				if not RigJoints.c0Writable(m) then
					constraintsHere = true
					continue
				end
				if not base[m] then
					base[m] = m.C0
				end
				local a = pose[name]
				m.C0 = if a
					then base[m] * CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
					else base[m]
			end
			if constraintsHere then
				HeroAnimator.emotePose(p, pose, 0.2)
			end
		end)
		task.delay(hold or S.emoteTime, function()
			local now = playing[char]
			if not now or now.seq ~= seq then
				return
			end
			for m, c0 in base do
				if m.Parent then
					TweenService:Create(m, TweenInfo.new(0.25), { C0 = c0 }):Play()
				end
			end
			playing[char] = nil
		end)
		return
	end
	local info = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	local constraints = false
	for name, m in joints do
		if not RigJoints.c0Writable(m) then
			constraints = true
			continue
		end
		if not base[m] then
			base[m] = m.C0
		end
		local a = pose[name]
		local goal = if a
			then base[m] * CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3]))
			else base[m]
		TweenService:Create(m, info, { C0 = goal }):Play()
	end
	if constraints then
		HeroAnimator.emotePose(Players:GetPlayerFromCharacter(char), pose, hold or S.emoteTime)
	end
	task.delay(hold or S.emoteTime, function()
		local now = playing[char]
		if not now or now.seq ~= seq then
			return
		end
		for m, c0 in base do
			if m.Parent then
				TweenService:Create(m, TweenInfo.new(0.25), { C0 = c0 }):Play()
			end
		end
		playing[char] = nil
	end)
end

local function watch(p: Player)
	p:GetAttributeChangedSignal("Emote"):Connect(function()
		local v = p:GetAttribute("Emote")
		local char = p.Character
		if typeof(v) == "number" and char then
			play(char, v // 1000)
			HeroAnimator.emote(p, S.emoteTime) -- it breathes and bounces under the held pose
		end
	end)
	p.CharacterRemoving:Connect(function(char)
		playing[char] = nil
	end)
end

local function owned(): { number }
	local out = {}
	for _, id in State.profile.emotes or {} do
		local row = S.emotes[id]
		if row and not row.landing then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- Photo Mode: your owned emotes (others see them) and the free photo poses (only on your screen)
function EmoteFx.ownedEmotes(): { number }
	return owned()
end

function EmoteFx.poseLocal(id: number, hold: number?)
	local char = Players.LocalPlayer.Character
	if char then
		play(char, id, hold)
	end
end

-- the picker's rows sit in a scroll (2026-11-19): on a phone (375 px tall) 5 or more emotes ran off the top
local rows: ScrollingFrame
local PICKER_BOTTOM = 160 -- the picker's bottom edge above the screen's bottom (the action buttons)
-- (gaps124, the UI audit) the picker's own X in a header row: it had no visible close (only the EMOTE key or
-- button again), and its top is kept under the top row of screen buttons (Kit.topReserve) on any screen
local HEAD = T - 14

local function fitPicker(count: number)
	local rowH = if count == 0 then 40 else count * (T - 10) + (count - 1) * 6
	local view = Kit.area().Y
	local most = math.max(T + 16 + HEAD, view - PICKER_BOTTOM - Kit.topReserve())
	picker.Size = UDim2.fromOffset(220, math.min(rowH + 16 + HEAD + 6, most))
	rows.CanvasSize = UDim2.fromOffset(0, rowH)
	rows.ScrollingEnabled = rowH + 16 > most
end

local function drawPicker()
	for _, c in rows:GetChildren() do
		if c:IsA("TextButton") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local list = owned()
	fitPicker(#list)
	if #list == 0 then
		local l = Kit.label({
			Text = "No emotes yet: earn them with Fame or find them in the SHOP",
			Size = UDim2.new(1, 0, 0, 40),
			TextColor3 = Kit.color.paper,
			Font = Kit.bodyFont,
			TextWrapped = true,
			maxText = 14,
		})
		l.Parent = rows
		return
	end
	for i, id in list do
		local b = Kit.button({
			Text = string.upper(S.emotes[id].name),
			Size = UDim2.new(1, 0, 0, T - 10),
			LayoutOrder = i,
			BackgroundColor3 = Kit.color.paper,
		}, function()
			picker.Visible = false
			Net.send("EmotePlay", id)
		end)
		-- the pose's picture at the left (2026-11-19), words only while its sheet is not uploaded
		Thumb.side(b, Thumb.emote(id), string.upper(S.emotes[id].name))
		b.Parent = rows
	end
end

function EmoteFx.toggle()
	picker.Visible = not picker.Visible
	if picker.Visible then
		drawPicker()
	end
end

function EmoteFx.init()
	local gui = Kit.screen("Emotes", 6)
	picker = Kit.frame({
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -160),
		Size = UDim2.fromOffset(220, 0),
		BackgroundColor3 = Kit.color.night,
		BackgroundTransparency = 0.15,
		Visible = false,
	})
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = picker
	local head = Kit.label({
		Name = "Title",
		Text = "EMOTES",
		Size = UDim2.new(1, -(HEAD + 12), 0, HEAD),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Kit.color.gold,
		maxText = 18,
	})
	head.Parent = picker
	local close = Kit.button({
		Name = "Close",
		Text = "X",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(HEAD + 6, HEAD),
		BackgroundColor3 = Kit.color.paper,
	}, function()
		picker.Visible = false
	end)
	close.Parent = picker
	rows = Instance.new("ScrollingFrame")
	rows.Name = "Rows"
	rows.Position = UDim2.fromOffset(0, HEAD + 6)
	rows.Size = UDim2.new(1, 0, 1, -(HEAD + 6))
	rows.BackgroundTransparency = 1
	rows.BorderSizePixel = 0
	rows.ScrollBarThickness = 4
	rows.ScrollingDirection = Enum.ScrollingDirection.Y
	rows.Parent = picker
	local list = Instance.new("UIListLayout")
	list.Padding = UDim.new(0, 6)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = rows
	picker.Parent = gui
	InputController.Pressed:Connect(function(action)
		if action == "Emote" then
			EmoteFx.toggle()
		end
	end)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	MoveController.Landed:Connect(function(_, fallSpeed, rolled)
		local landing = State.profile.landing or 0
		-- a feel-move landing roll keeps running (Config.Move.feel.roll): no landing pose over it
		if landing > 0 and not rolled and (fallSpeed or 0) >= LANDING_SPEED then
			Net.send("EmotePlay", landing)
		end
	end)
end

return EmoteFx
