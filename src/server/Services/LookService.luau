-- LookService: the gear look on each hero (spec: Style collection: any unlocked style shows on its slot over
-- any gear). Built on the server so every player sees it. Each style's look is its Blender meshes (2026-11-19,
-- art/blender/gear.py: Config.GearArt, ReplicatedStorage.Art.Gear; one baked texture set a slot whose colour map
-- lets the style's own colour show through), worn only once every mesh of the look is there; until then (or with
-- Config.Gear.art.meshes off, or on an R6 body) a few small welded parts (the old blocks, balls, wedges and
-- cylinders, SHAPES below). Meshes and parts are massless and never collide, touch or block raycasts. Works on R15 and R6 bodies. GearService calls apply()
-- on join, on respawn and after every gear or style change. M9: the creator look (LookKit) is built first and
-- covers the head, chest, hands, feet and back gear styles unless a style was picked there.

-- Body sizes (hero creator plan: builds and heights are looks only): a shaped body's head and torso go in
-- the HeroShell collision group, which collides with nothing, and the standard-size HumanoidRootPart becomes
-- the collider, so a Titan fits through every door a Medium hero does. A standard body is left exactly as
-- it was (its own head and torso collide, as before).

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LookKit = require(Shared:WaitForChild("LookKit"))
local BodyShape = require(Shared:WaitForChild("BodyShape"))

local LookService = {}

local SHELL = "HeroShell"
local SOLID = { "Head", "UpperTorso", "LowerTorso" }
local shellReady = false
local function registerShell(): boolean
	if not shellReady then
		shellReady = pcall(function()
			if not PhysicsService:IsCollisionGroupRegistered(SHELL) then
				PhysicsService:RegisterCollisionGroup(SHELL)
			end
			for _, g in PhysicsService:GetRegisteredCollisionGroups() do
				PhysicsService:CollisionGroupSetCollidable(SHELL, g.name, false)
			end
		end)
	end
	return shellReady
end

-- One standard collider for every body: see the note at the top
function LookService.collider(char: Model, look: any)
	local shaped = not BodyShape.standard(look)
	if shaped and not registerShell() then
		return
	end
	for _, name in SOLID do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.CollisionGroup = if shaped then SHELL else "Default"
		end
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		root.CanCollide = shaped
	end
end

local GearLookKit = require(Shared:WaitForChild("GearLookKit")) -- gaps129: the builder, shared with the previews
LookService.SHAPES = GearLookKit.SHAPES
LookService._sideCrest = GearLookKit._sideCrest

-- fix-respawn (nate's playtest 2026-11-19: "i died and respawn and my gear didnt really fit me. Oh i just realized
-- my size reset"): a respawned character's look was built from HeroService.Spawned, which runs from
-- CharacterAdded, before Roblox has put the character in Workspace and run its own spawn steps; the Humanoid's
-- automatic scaling then put the parts back to their first size while the gear stayed welded where the shaped
-- body had been. HeroBody turns that scaling off on the hero body, GearService builds the look again once the
-- character is in Workspace, and this guard watches the shaped parts for the character's whole life: if anything
-- resizes one away from what LookKit.shapeBody set, the whole look (shape first, then every piece, gear and
-- weapon) is built again. LookService.onShapeLost (GearService) does the rebuild; at most `MAX_REBUILDS` a body.
LookService.onShapeLost = nil :: ((Player, Model) -> ())?
local MAX_REBUILDS = 6
local guarded: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function LookService.guardShape(player: Player, char: Model)
	if guarded[char] then
		return
	end
	guarded[char] = true
	local rebuilds = 0
	local queued = false
	local function check()
		queued = false
		if not char.Parent or player.Character ~= char or rebuilds >= MAX_REBUILDS then
			return
		end
		if LookKit.shapeLost(char) and LookService.onShapeLost then
			rebuilds += 1
			LookService.onShapeLost(player, char)
		end
	end
	for _, name in BodyShape.PARTS do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p:GetPropertyChangedSignal("Size"):Connect(function()
				if not queued then
					queued = true
					task.defer(check)
				end
			end)
		end
	end
end

-- Show the hero's creator look (M9) and these gear styles (one id per slot, 0 = nothing) on the player's
-- character. The avatar's own accessories and clothes come off first (a standard rig).
-- weapon: the carried weapon's look, shown in the hand only while held (key 2)
function LookService.apply(player: Player, styles: { number }, look: any?, weapon: any?, held: boolean?)
	local char = player.Character
	if not char then
		return
	end
	if look then
		LookKit.strip(char)
		LookKit.build(char, look, weapon)
		LookKit.showWeapon(char, held == true)
		LookService.collider(char, look)
		LookService.guardShape(player, char)
	end
	GearLookKit.apply(char, styles)
end

return LookService
