-- InputController: one set of actions for keyboard and mouse, gamepad and touch (spec: Touch flight,
-- Accessibility: controller support). Touch buttons are drawn by the Hud and feed the same actions.
-- Actions: Leap (hold in the air to glide; climbs while flying), Fly (toggle), Boost (hold), Down (hold),
-- Basic (hold to keep firing), Skill1 to Skill4, Super, Awaken, Loadout (opens the loadout screen), Gear (the
-- gear screen), Gadget (the gadget slot's active), Map (the map and fast travel), HoldPower, HoldWeapon and
-- Swap (what M1 and the skills cast: the power or the carried weapon), Menu (gamepad Select: the top row).
-- H1: Block (hold): Q on PC since nate's playtest 2026-11-19 ("Alt to block doesn't seem to work": Windows
-- turns a lone Alt press into a menu key that eats the next key, Studio's camera takes Alt, and Alt+Shift
-- switches keyboard layouts; Decisions 2026-11-19), LB on a gamepad, the shield button on touch.
-- Lock-on (nate's playtest 2026-11-19; LockClient): Lock toggles the hard lock (middle mouse; a tap of R3 on a
-- gamepad, held R3 is the Gadget; the LOCK button on touch), LockCycle moves it to the next target (Tab; the
-- right stick flicked sideways while locked: InputController.Flick).
-- Phone pass (overhaul step 8): a HUD button's touch is let go wherever the finger lifts, and dragging a
-- held Basic, skill or super button turns the camera to aim (holdTouch).
-- M10 (spec: Accessibility "left-handed layout ... one-hand flight mode (right thumb only with auto-turn)"):
-- on touch, the left-handed layout and one-hand flight swap Roblox's left thumbstick for this module's own
-- stick on the right side (the HUD buttons move left for left-handed). In one-hand mode the stick's sideways
-- push turns the camera (auto-turn) and up and down fly forward and back. autoAim turns touch aim assist off.
-- Console (EL 890, 2026-11-23; Config.Input, Shared.PadScheme): the pad's play layer is Config.Input.pad.play (the
-- lines below say the same); holding VIEW (Select) and pressing a button is the quick layer (Map, Journal, Emote,
-- Photo, Powers, Gear, Squad, Settings, Shop, Task Force, Ping, Cloak), a tap of VIEW alone is Menu. While a
-- screen has the pad's selection the play buttons rest (A presses, the D-pad moves), B goes back (menuBack: Kit.back
-- closes the top screen) and LB / RB change tabs (menuTab). padHints follow the pad: Xbox or PlayStation glyphs
-- (InputController.platform), swapped live when the pad changes.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Config"))
local Signal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Signal"))
local PadScheme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("PadScheme"))
local TouchLayout = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TouchLayout"))

local InputController = {}

InputController.Pressed = Signal.new() -- (action)
InputController.Flick = Signal.new() -- (dir) the gamepad's right stick flicked right (1) or left (-1)
InputController.Released = Signal.new() -- (action)
InputController.DeviceChanged = Signal.new() -- (device)
InputController.device = "mouse" -- "mouse", "touch" or "gamepad"

local down: { [string]: boolean } = {}
local r3At, r3Down, r3Gadget = 0, false, false
local l3At, l3Down, l3Sneak = 0, false, false -- stealth: a tap of L3 swaps, a hold sneaks (Config.Stealth.keys)
local flickAt, flickOut = 0, false
-- the quick layer: VIEW (Config.Input.pad.mod) held; a chord pressed while it was; the quick actions held down
local modHeld, modChord = false, false
local quickDown: { [string]: string } = {} -- (by KeyCode name)
local MOD = (Enum.KeyCode :: any)[Config.Input.pad.mod]
local QUICK: { [string]: string } = Config.Input.pad.quick -- by KeyCode name
-- the menu layer's hooks (the Hud sets them from Kit): B goes back, LB / RB change tabs; each returns true when it
-- did something
InputController.menuBack = nil :: (() -> boolean)?
InputController.menuTab = nil :: ((dir: number) -> boolean)?
InputController.padLook = Vector2.zero -- the right stick (CameraController's camera speed)
InputController.padAssist = true -- Settings "padAssist": the pad's light aim assist (Config.Input.assist)
InputController.padSens = 1 -- Settings "padSens": the right stick's camera speed (1 = Roblox's own)

-- Is a screen holding the pad's selection (the play buttons rest)? A selection left on something no longer drawn
-- (a screen that hid without letting go) is let go here, so the pad never sticks in a menu that is not there.
function InputController.inMenu(): boolean
	local sel = GuiService.SelectedObject
	if not sel then
		return false
	end
	local n: Instance? = sel
	while n do
		if n:IsA("GuiObject") and not (n :: GuiObject).Visible then
			GuiService.SelectedObject = nil
			return false
		elseif n:IsA("LayerCollector") then
			if not (n :: any).Enabled then
				GuiService.SelectedObject = nil
				return false
			end
			return true
		end
		n = n.Parent
	end
	GuiService.SelectedObject = nil -- not under any screen (destroyed)
	return false
end

-- (polish pass 12) Is the player turning the camera themselves right now: a finger dragging the screen (not a HUD
-- button or the move stick), a held skill's aim drag, the right stick past its dead zone, or the right mouse button
-- dragging? The soft lock's camera ease waits for this to stop (it read only how far the camera turned in a frame, so a
-- slow thumb or stick turn under 0.3 degrees a frame counted as no turn and the ease pulled against it)
local lookAt = -math.huge
local camTouches: { [InputObject]: boolean } = {}
local function looked()
	lookAt = os.clock()
end
function InputController.looking(): boolean
	if os.clock() - lookAt < Config.Input.look.recent then
		return true
	end
	return InputController.device == "gamepad"
		and InputController.padLook.Magnitude >= Config.Input.camera.dead
end

-- Is VIEW held for the quick layer?
function InputController.modHeld(): boolean
	return modHeld
end

InputController.autoAim = true -- Settings: aim assist on touch
InputController.stickMode = "default" :: string -- "default", "left" (left-handed) or "oneHand"
InputController.StickChanged = Signal.new() -- (mode)
local stick = { id = nil :: InputObject?, origin = Vector2.zero, vec = Vector2.zero }
local STICK_RADIUS = 70

local KEYS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.Space] = "Leap",
	[Enum.KeyCode.F] = "Fly",
	[Enum.KeyCode.LeftShift] = "Boost",
	[Enum.KeyCode.LeftControl] = "Down",
	-- hero creator plan (nate, 2026-11-16): 1 holds the power, 2 the weapon; Z X C V (and Q E R T) cast the
	-- held one's four skills
	[Enum.KeyCode.One] = "HoldPower",
	[Enum.KeyCode.Two] = "HoldWeapon",
	[Enum.KeyCode.Z] = "Skill1",
	[Enum.KeyCode.X] = "Skill2",
	[Enum.KeyCode.C] = "Skill3",
	[Enum.KeyCode.V] = "Skill4",
	[Enum.KeyCode.E] = "Skill2",
	[Enum.KeyCode.R] = "Skill3",
	[Enum.KeyCode.T] = "Skill4",
	[Enum.KeyCode.G] = "Super",
	[Enum.KeyCode.Five] = "Super",
	[Enum.KeyCode.Y] = "Awaken",
	[Enum.KeyCode.L] = "Loadout",
	[Enum.KeyCode.I] = "Gear",
	[Enum.KeyCode.Three] = "Gadget",
	[Enum.KeyCode.M] = "Map",
	[Enum.KeyCode.J] = "Journal",
	[Enum.KeyCode.K] = "TaskForce", -- H4: the Task Force board (Photo Mode moved to N: PhotoMode.KEY)
	[Enum.KeyCode.B] = "Catch", -- the interact key (only the opening's catch step listens)
	[Enum.KeyCode.P] = "Shop",
	[Enum.KeyCode.H] = "Emote",
	-- H1 (Hero MMO features): hold to block. The spec's F stays Fly (Decisions 2026-11-17). Block was Alt until
	-- nate's playtest 2026-11-19 found it unreliable (Windows' menu key, Studio's camera, Alt+Shift), so it is Q
	-- (Z stays Skill 1; Q was only Skill 1's second key)
	[Enum.KeyCode.Q] = "Block",
	-- lock-on (nate's playtest 2026-11-19): Tab moves the lock to the next target (middle mouse toggles it)
	[Enum.KeyCode.Tab] = "LockCycle",
	-- stealth (2026-11-21, Config.Stealth.keys): Caps Lock toggles the sneak, 4 the Rogue's cloak (B, the interact
	-- key, takes a robot down when the prompt shows); on a gamepad a hold of L3 sneaks (a tap still swaps)
	[Enum.KeyCode.CapsLock] = "Sneak",
	[Enum.KeyCode.Four] = "Cloak",
	-- gamepad
	[Enum.KeyCode.ButtonA] = "Leap",
	[Enum.KeyCode.ButtonY] = "Fly",
	[Enum.KeyCode.ButtonL2] = "Boost",
	[Enum.KeyCode.ButtonL3] = "Swap", -- power or weapon
	[Enum.KeyCode.ButtonB] = "Down",
	[Enum.KeyCode.ButtonR2] = "Basic",
	[Enum.KeyCode.ButtonX] = "Skill1",
	[Enum.KeyCode.ButtonR1] = "Skill2",
	-- H1: LB holds Block (spec); Skill 3 and 4 move to the d-pad, and the POWERS screen opens from its HUD
	-- button (gamepad UI selection) instead of d-pad down
	[Enum.KeyCode.ButtonL1] = "Block",
	[Enum.KeyCode.DPadLeft] = "Skill3",
	[Enum.KeyCode.DPadDown] = "Skill4",
	[Enum.KeyCode.DPadUp] = "Super",
	[Enum.KeyCode.DPadRight] = "Awaken",
	-- phone pass: Select opens the top row and its MORE drawer for the D-pad (GEAR, MAP, JOURNAL, SHOP,
	-- POWERS; H1 moved d-pad down to Skill 4)
	[Enum.KeyCode.ButtonSelect] = "Menu",
	-- R3: a tap toggles the lock, a hold (Config.Combat.lock.padHold) is the Gadget (see init)
}

-- the pad's play layer from Config.Input (tunable there; tests/console_test keeps the lines above equal to it)
for code in table.clone(KEYS) do
	if string.sub(code.Name, 1, 6) == "Button" or string.sub(code.Name, 1, 4) == "DPad" then
		KEYS[code] = nil
	end
end
for name, action in Config.Input.pad.play do
	KEYS[(Enum.KeyCode :: any)[name]] = action
end

-- Gamepad keys that also fire a second action: X catches in the opening's catch step (StoryHud only
-- listens then), so a controller can finish the opening
local ALSO: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonX] = "Catch",
}

-- Button labels shown on the HUD for controller players (they follow KEYS: H1 moved Skill 3 and 4 to the
-- d-pad and gave LB to Block; POWERS has no pad button, it opens from the top row with Select)
InputController.padHints = {
	Leap = "A",
	Fly = "Y",
	Boost = "LT",
	Down = "B",
	Basic = "RT",
	Skill1 = "X",
	Skill2 = "RB",
	Skill3 = "◀",
	Skill4 = "▼",
	Super = "▲",
	Awaken = "▶",
	Swap = "LS",
	Gadget = "RS hold",
	Block = "LB",
	Lock = "RS",
	Catch = "X",
	Sneak = "LS hold",
	Cloak = "LS hold",
	Takedown = "X",
}

-- The pad's make ("xbox" or "ps": Shared.PadScheme.platform) and the prompts' words for it. PadChanged fires when
-- the hints change (a PlayStation pad plugged in): every prompt that shows a button reads them again.
InputController.platform = "xbox"
InputController.PadChanged = Signal.new() -- (platform)
local XBOX_HINTS = table.clone(InputController.padHints)
local function refreshPad()
	local platform = "xbox"
	pcall(function()
		local str = UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA)
		local img = UserInputService:GetImageForKeyCode(Enum.KeyCode.ButtonA)
		platform = PadScheme.platform(str, img)
	end)
	for action, hint in XBOX_HINTS do
		InputController.padHints[action] = PadScheme.translate(Config, hint, platform)
	end
	for action, hint in PadScheme.hints(Config, platform) do
		if not XBOX_HINTS[action] then
			InputController.padHints[action] = hint
		end
	end
	if platform ~= InputController.platform then
		InputController.platform = platform
		InputController.PadChanged:Fire(platform)
	end
end
refreshPad()

-- What a prompt shows for an action on the device in use: the key on PC, the pad's button, or nil on touch
function InputController.glyph(action: string): string?
	if InputController.device == "gamepad" then
		return InputController.padHints[action]
	elseif InputController.device == "mouse" then
		return InputController.hints[action]
	end
	return nil
end

-- The world prompts' key on this device (ProximityPrompts: B on PC, the pad's X or square, a tap on touch)
function InputController.promptKey(): string
	if InputController.device == "gamepad" then
		return PadScheme.glyph(Config, "ButtonX", InputController.platform)
	elseif InputController.device == "touch" then
		return "the button"
	end
	return "B"
end

-- The move cards' button words for a device (MoveActs.howTo): a pad's named for its make
function InputController.moveKeys(device: string): { [string]: string }?
	if device == "gamepad" then
		return PadScheme.moveKeys(Config, InputController.platform)
	end
	return nil
end

-- Key hints shown on the HUD buttons for keyboard players
InputController.hints = {
	Leap = "Space",
	Fly = "F",
	Boost = "Shift",
	Down = "Ctrl",
	Basic = "Click",
	Skill1 = "Z",
	Skill2 = "X",
	Skill3 = "C",
	Skill4 = "V",
	Super = "G",
	Awaken = "Y",
	HoldPower = "1",
	HoldWeapon = "2",
	Swap = "1 / 2",
	Loadout = "L",
	Gear = "I",
	Gadget = "3",
	Map = "M",
	Journal = "J",
	Catch = "B",
	Shop = "P",
	Emote = "H",
	Block = "Q",
	Lock = "MMB",
	LockCycle = "Tab",
	Sneak = "Caps",
	Cloak = "4",
	Takedown = "B",
}

-- PC key rebinds (list-combat, Everything Left 140; Settings > KEYS): the default keyboard keys, then each
-- rebound action moved to its new key (SettingsRules.binds); the HUD's key hints follow
local DEFAULT_KEYS: { [Enum.KeyCode]: string } = table.clone(KEYS)
local DEFAULT_HINTS = table.clone(InputController.hints)
function InputController.applyBinds(binds: { [string]: string })
	table.clear(KEYS)
	for k, a in DEFAULT_KEYS do
		KEYS[k] = a
	end
	for action, hint in DEFAULT_HINTS do
		InputController.hints[action] = hint
	end
	local labels = Config.Settings.bindLabels
	-- first free every rebound action's default key, then put each on its own (so two actions can swap)
	for _, b in Config.Settings.binds do
		if binds[b.action] and binds[b.action] ~= b.key then
			local old = (Enum.KeyCode :: any)[b.key]
			if KEYS[old] == b.action then
				KEYS[old] = nil
			end
		end
	end
	for _, b in Config.Settings.binds do
		local name = binds[b.action]
		if name and name ~= b.key then
			KEYS[(Enum.KeyCode :: any)[name]] = b.action
			InputController.hints[b.action] = labels[name] or name
		end
	end
end

-- The action a key or pad button is bound to, or nil (fix-flow, 2026-11-19: the prologue's quick-time prompts
-- read keys while the hero's controls rest)
function InputController.actionOf(key: Enum.KeyCode): string?
	return KEYS[key]
end

-- The second action a pad button also fires (X: Catch, the prologue's GRAB prompt; prologue-cine), or nil
function InputController.alsoOf(key: Enum.KeyCode): string?
	return ALSO[key]
end

function InputController.isDown(action: string): boolean
	return down[action] == true
end

-- Photo Mode holds the hero still: no moving and no actions until it closes
InputController.frozen = false

-- Touch buttons and anything else call this
function InputController.set(action: string, isDown: boolean)
	if (down[action] == true) == isDown then
		return
	end
	if isDown and InputController.frozen then
		return
	end
	down[action] = isDown or nil
	if isDown then
		InputController.Pressed:Fire(action)
	else
		InputController.Released:Fire(action)
	end
end

local function setDevice(d: string)
	if InputController.device ~= d then
		InputController.device = d
		InputController.DeviceChanged:Fire(d)
	end
end

-- Camera-relative move vector from the default control scripts (keyboard, thumbstick, gamepad)
local controls: any = nil
function InputController.moveVector(): Vector3
	if InputController.frozen then
		return Vector3.zero
	end
	if not controls then
		local ok, module = pcall(function()
			return require(
				Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule") :: any
			)
		end)
		if ok and module then
			controls = module:GetControls()
		end
	end
	if InputController.stickMode ~= "default" and InputController.device == "touch" then
		local v = stick.vec
		if InputController.stickMode == "oneHand" then
			return Vector3.new(0, 0, v.Y) -- sideways turns the camera instead (InputController.turnRate)
		end
		return Vector3.new(v.X, 0, v.Y)
	end
	if controls then
		local ok, v = pcall(function()
			return controls:GetMoveVector()
		end)
		if ok and v then
			return v
		end
	end
	return Vector3.zero
end

-- One-hand flight: how hard the stick pushes sideways (-1 to 1); CameraController turns by it
function InputController.turnRate(): number
	if InputController.stickMode == "oneHand" and InputController.device == "touch" then
		return stick.vec.X
	end
	return 0
end

-- The stick's touch area: the right 45% of the screen, lower 60%
local function inStickZone(pos: Vector2): boolean
	local v = Workspace.CurrentCamera.ViewportSize
	return pos.X >= v.X * 0.55 and pos.Y >= v.Y * 0.4
end

-- (polish pass 12) Hud's see-through pad over the right-side stick's zone (Active: it takes the stick's touches from
-- Roblox's camera). A touch starts the stick on it when the pad is the first thing that takes taps under the finger.
InputController.stickPad = nil :: GuiObject?
local function onStickPad(p: Vector2): boolean
	local pad = InputController.stickPad
	if not (pad and pad.Visible) then
		return false
	end
	local ok, list = pcall(function()
		return Players.LocalPlayer:WaitForChild("PlayerGui"):GetGuiObjectsAtPosition(p.X, p.Y)
	end)
	if not ok then
		return false
	end
	for _, o in list do
		if o == pad then
			return true
		elseif o.Active and o.Visible then
			return false -- a button over it took the tap
		end
	end
	return false
end

-- Use the right-side stick ("left" or "oneHand") or Roblox's own ("default")
function InputController.setStick(mode: string)
	if InputController.stickMode == mode then
		return
	end
	InputController.stickMode = mode
	stick.id, stick.vec = nil, Vector2.zero
	InputController.moveVector() -- loads the control module
	if controls then
		pcall(function()
			if mode == "default" then
				controls:Enable()
			elseif InputController.device == "touch" then
				controls:Disable()
			end
		end)
	end
	InputController.StickChanged:Fire(mode)
end

-- Hold the hero still (Photo Mode) or let go; the default controls follow the stick mode again after
function InputController.freeze(on: boolean)
	InputController.frozen = on
	InputController.moveVector() -- loads the control module
	if on then
		for action in down do
			InputController.set(action, false)
		end
	end
	if controls then
		pcall(function()
			if on then
				controls:Disable()
			elseif InputController.stickMode == "default" or InputController.device ~= "touch" then
				controls:Enable()
			end
		end)
	end
end

-- Where the stick is (for the HUD's ring): origin and push, or nil when not held
function InputController.stickState(): (Vector2?, Vector2)
	return if stick.id then stick.origin else nil, stick.vec
end

-- Phone pass: a touch that pressed a HUD button. Its action is let go when that finger lifts anywhere (a
-- thumb that slides off the button still releases it), and with aim on, dragging it turns the camera, so a
-- held skill aims by dragging its own button (the aim preview follows the screen centre).
local touchHolds: { [InputObject]: { action: string, last: Vector2, aim: boolean } } = {}
local aimYaw, aimPitch = 0, 0
-- (polish pass 26) the held travel buttons (Config.Move.touch.dragTurn: BOOST, LEAP, DOWN, a held SWING) turn the
-- camera by their drag too, so a boost, a glide, a dive or a swing goes where the thumb steers (a phone held BOOST
-- with the only thumb that could turn the camera)
function InputController.holdTouch(input: InputObject, action: string, aim: boolean)
	local turns = Config.Move.touch.dragTurn
	touchHolds[input] = {
		action = action,
		last = Vector2.new(input.Position.X, input.Position.Y),
		aim = aim or (turns ~= nil and turns[action] == true),
	}
end

-- A mouse click that pressed a HUD button: let go when the mouse button comes up anywhere (nate's playtest
-- 2026-11-19, "so many buttons are extremely unreliable"). The button's own InputEnded only comes when the
-- release is over it; POWERS, GEAR, MAP and the rest open their screen on the press, so the release landed on
-- that screen, the action stayed down, and the next click was no press at all (it only let go): every
-- other click did nothing.
local mouseHolds: { [string]: boolean } = {}
function InputController.holdMouse(action: string)
	mouseHolds[action] = true
end

-- Apply the drag to the camera before Roblox's camera runs (as CameraController's one-hand auto-turn does)
local function applyAimDrag()
	if aimYaw == 0 and aimPitch == 0 then
		return
	end
	local yaw, pitch = aimYaw, aimPitch
	aimYaw, aimPitch = 0, 0
	local cam = Workspace.CurrentCamera
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not (cam and root) then
		return
	end
	local A = Config.Ui.phone.aimDrag
	local pivot = root.Position
	local cf = CFrame.new(pivot) * CFrame.Angles(0, -yaw, 0) * CFrame.new(-pivot) * cam.CFrame
	-- pitch about the camera's right axis, kept inside maxPitch
	local look = cf.LookVector
	local now = math.asin(math.clamp(look.Y, -1, 1))
	local limit = math.rad(A.maxPitch)
	local want = math.clamp(now - pitch, -limit, limit)
	local d = want - now
	if math.abs(d) > 1e-4 then
		cf = CFrame.new(pivot) * CFrame.fromAxisAngle(cf.RightVector, d) * CFrame.new(-pivot) * cf
	end
	cam.CFrame = cf
end

-- Where the player is aiming: the mouse on PC, the crosshair on touch and gamepad. (polish pass 12) The crosshair
-- is drawn in the HUD's safe area (under Roblox's top bar), so the ray goes through its real centre (Hud sets
-- InputController.crosshair; GUI space is ScreenPointToRay's), else through TouchLayout.aimPoint's same spot.
InputController.crosshair = nil :: GuiObject?
function InputController.aimRay(): Ray
	local cam = Workspace.CurrentCamera
	if InputController.device == "mouse" then
		local m = UserInputService:GetMouseLocation()
		return cam:ViewportPointToRay(m.X, m.Y)
	end
	local c = InputController.crosshair
	if c and c.Parent and c.AbsoluteSize.X > 0 then
		local p = c.AbsolutePosition + c.AbsoluteSize / 2
		return cam:ScreenPointToRay(p.X, p.Y)
	end
	local v = cam.ViewportSize
	local inset = GuiService:GetGuiInset()
	local x, y = TouchLayout.aimPoint(Config, v.X, v.Y, inset.Y)
	return cam:ViewportPointToRay(x, y)
end

-- A pad button going down, before the play layer reads it: the quick layer (VIEW held) and the menu layer (a
-- screen has the selection). True when it was taken here.
function InputController.padBegan(key: Enum.KeyCode): boolean
	if key == MOD then
		modHeld, modChord = true, false
		return true -- a tap of it alone is Menu (on the release)
	end
	local quick = QUICK[key.Name]
	if modHeld and quick then
		modChord = true
		quickDown[key.Name] = quick
		InputController.set(quick, true)
		return true
	end
	if modHeld then
		modChord = true
		return true -- not a quick button: nothing while VIEW is held
	end
	if InputController.inMenu() then
		if key == Enum.KeyCode.ButtonB then
			if InputController.menuBack then
				InputController.menuBack()
			end
			return true
		elseif key == Enum.KeyCode.ButtonL1 or key == Enum.KeyCode.ButtonR1 then
			if InputController.menuTab then
				InputController.menuTab(if key == Enum.KeyCode.ButtonL1 then -1 else 1)
			end
			return true
		end
		return true -- A, the D-pad and the sticks are the screen's (Roblox's selection); no casting from a menu
	end
	if key == Enum.KeyCode.ButtonB and InputController.menuBack and InputController.menuBack() then
		return true -- a screen was open (no selection in it): B closed it instead of Down
	end
	return false
end

-- A pad button coming up: the quick layer's releases and VIEW's tap. True when it was taken here.
function InputController.padEnded(key: Enum.KeyCode): boolean
	if key == MOD then
		local tap = modHeld and not modChord
		modHeld, modChord = false, false
		if tap then
			InputController.set("Menu", true)
			InputController.set("Menu", false)
		end
		return true
	end
	local q = quickDown[key.Name]
	if q then
		quickDown[key.Name] = nil
		InputController.set(q, false)
		return true
	end
	return false
end

-- (polish pass 12) every gamepad slot is the pad: a controller that came back after a disconnect (or a second one)
-- reports as Gamepad2 and up, and its buttons then skipped the quick and menu layers (B in a screen was Down, VIEW
-- held did nothing) and never switched the HUD to the pad's hints
local function isPad(t: Enum.UserInputType): boolean
	return string.sub(t.Name, 1, 7) == "Gamepad" -- Gamepad1 to Gamepad8 (by name: an enum item is not a table key)
end
InputController.isPad = isPad

function InputController.init()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		InputController.device = "touch"
	elseif UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled then
		InputController.device = "gamepad"
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		local t = input.UserInputType
		if t == Enum.UserInputType.Touch then
			setDevice("touch")
			local p = Vector2.new(input.Position.X, input.Position.Y)
			if
				InputController.stickMode ~= "default"
				and not stick.id
				and ((not processed and inStickZone(p)) or (processed and onStickPad(p)))
			then
				stick.id, stick.origin, stick.vec = input, p, Vector2.zero
			elseif not processed and InputController.stickMode == "default" then
				-- a finger on the open screen outside Roblox's move stick turns the camera (InputController.looking)
				local v = Workspace.CurrentCamera.ViewportSize
				local zone = TouchLayout.stickZone(v.X, v.Y, "default")
				if not (p.X < zone.x + zone.w and p.Y >= zone.y) then
					camTouches[input] = true
				end
			end
			return -- touch actions come from the Hud buttons
		elseif isPad(t) then
			setDevice("gamepad")
			if InputController.padBegan(input.KeyCode) then
				return
			end
		elseif t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.MouseButton1 then
			setDevice("mouse")
		end
		if processed then
			return
		end
		if t == Enum.UserInputType.MouseButton1 then
			InputController.set("Basic", true)
			return
		elseif t == Enum.UserInputType.MouseButton3 then
			InputController.set("Lock", true)
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonL3 and KEYS[Enum.KeyCode.ButtonL3] == "Swap" then
			-- stealth: a tap swaps the power and weapon (on the release); held past padHold it sneaks
			l3At = os.clock()
			local at = l3At
			task.delay(Config.Stealth.keys.padHold, function()
				if l3At == at and l3Down then
					l3Sneak = true
					InputController.set("Sneak", true)
				end
			end)
			l3Down = true
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonR3 then
			-- a tap toggles the lock; held past padHold it is the Gadget (held until R3 lets go)
			r3At = os.clock()
			local at = r3At
			task.delay(Config.Combat.lock.padHold, function()
				if r3At == at and r3Down then
					r3Gadget = true
					InputController.set("Gadget", true)
				end
			end)
			r3Down = true
			return
		end
		local action = KEYS[input.KeyCode]
		if action then
			InputController.set(action, true)
		end
		local also = ALSO[input.KeyCode]
		if also then
			InputController.set(also, true)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			InputController.padLook = Vector2.new(input.Position.X, input.Position.Y)
			if InputController.padLook.Magnitude >= Config.Input.camera.dead then
				looked()
			end
			-- a sideways flick of the right stick (LockClient cycles the lock with it)
			local x = input.Position.X
			local L = Config.Combat.lock.hard
			if math.abs(x) >= L.flick and math.abs(input.Position.Y) < L.flick then
				local now = os.clock()
				if not flickOut and now - flickAt >= L.flickGap then
					flickOut, flickAt = true, now
					InputController.Flick:Fire(if x > 0 then 1 else -1)
				end
			elseif math.abs(x) < 0.3 then
				flickOut = false
			end
			return
		end
		if
			camTouches[input]
			or (
				input.UserInputType == Enum.UserInputType.MouseMovement
				and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			)
		then
			looked()
		end
		local hold = touchHolds[input]
		if hold then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			if hold.aim then
				local d = p - hold.last
				local A = Config.Ui.phone.aimDrag
				aimYaw += d.X * A.yaw
				aimPitch += d.Y * A.pitch
				if d.Magnitude > 0 then
					looked()
				end
			end
			hold.last = p
		end
		if stick.id == input then
			local d = Vector2.new(input.Position.X, input.Position.Y) - stick.origin
			if d.Magnitude > STICK_RADIUS then
				d = d.Unit * STICK_RADIUS
			end
			stick.vec = d / STICK_RADIUS
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isPad(input.UserInputType) and InputController.padEnded(input.KeyCode) then
			return
		end
		camTouches[input] = nil
		local hold = touchHolds[input]
		if hold then
			touchHolds[input] = nil
			InputController.set(hold.action, false)
		end
		if stick.id == input then
			stick.id, stick.vec = nil, Vector2.zero
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton3 then
			InputController.set("Lock", false)
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonL3 and l3Down then
			l3Down = false
			if l3Sneak then
				l3Sneak = false
				InputController.set("Sneak", false)
			else
				InputController.set("Swap", true)
				InputController.set("Swap", false)
			end
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonR3 then
			r3Down = false
			if r3Gadget then
				r3Gadget = false
				InputController.set("Gadget", false)
			else
				InputController.set("Lock", true)
				InputController.set("Lock", false)
			end
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			InputController.set("Basic", false)
			for action in mouseHolds do
				InputController.set(action, false)
			end
			table.clear(mouseHolds)
			return
		end
		local action = KEYS[input.KeyCode]
		if action then
			InputController.set(action, false)
		end
		local also = ALSO[input.KeyCode]
		if also then
			InputController.set(also, false)
		end
	end)
	-- VIEW is ours (the quick layer and the top row), not Roblox's own select-the-first-button toggle
	pcall(function()
		GuiService.AutoSelectGuiEnabled = false
	end)
	UserInputService.GamepadConnected:Connect(refreshPad)
	InputController.DeviceChanged:Connect(function(d: string)
		if d == "gamepad" then
			refreshPad()
		end
	end)
	RunService:BindToRenderStep("CapelineAimDrag", Enum.RenderPriority.Camera.Value - 2, applyAimDrag)
	-- WindowFocusReleased and (polish pass 16) Roblox's menu opening (Esc, a pad's Start) let go of all that is
	-- held: a key held as the menu opened was let go inside it, where the release may never reach us
	local function letGo()
		modHeld, modChord = false, false
		table.clear(quickDown)
		table.clear(touchHolds)
		table.clear(mouseHolds)
		-- (polish pass 12) and the stick clicks' tap-or-hold, the right-side touch stick and the right stick: a pad or
		-- finger held as the app lost focus left L3 or R3 counting as held (the next tap did nothing, or swapped and
		-- sneaked at once) and the one-hand stick pushing the hero on
		r3Down, r3Gadget, l3Down, l3Sneak = false, false, false, false
		r3At, l3At = 0, 0
		stick.id, stick.vec = nil, Vector2.zero
		InputController.padLook = Vector2.zero
		flickOut = false
		table.clear(camTouches)
		for action in down do
			InputController.set(action, false)
		end
	end
	UserInputService.WindowFocusReleased:Connect(letGo)
	GuiService.MenuOpened:Connect(letGo)
end

return InputController
